SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/235 · O registro do painel só com o que gravou e mudou, e o "Lido" de cada aviso da Central (DEC-426).
-- O que é:
--   1) rx_jsonb_seguro(texto): o texto vira jsonb sem nunca dar erro. O \u0000 (o caractere nulo, que o jsonb não aceita)
--      sai antes; o que ainda não for JSON vira nulo. O workflow 24 grava o "salvar" por ela: um \u0000 no texto não
--      quebra mais o cast e a linha do registro não se perde;
--   2) rx_painel_acao (copiada do sql/231): o "salvar" que gravou sem mudar nenhum valor leva "sem_mudanca". O 24 passa a
--      registrar o "salvar" só depois que o cadastro gravou (o recusado não entra mais como "Mudou em") e só com os campos
--      que mudaram de valor (o assistente e a API podem mandar um valor igual ao de antes);
--   3) rx_painel_acessos (copiada do sql/231): a linha "sem_mudanca" diz "Salvou sem mudar nada";
--   4) rx_central_aviso_lido(sessão, dados): Central › Avisos, o "Lido" de um aviso em "Pede ação": o aviso vai para o
--      Histórico sem ser apagado (o "Apagar" continua apagando de vez); com "desfazer", volta para "Pede ação" se foi
--      lido há até 15 minutos (o "Desfazer" da mensagem rápida).
-- Quem usa: o workflow 24 ("Registrar salvar (painel)"); o 12, o 13, o 23 e o 32 (as mesmas chamadas de antes); o 29 e a
-- Central (Acessos recentes); o workflow 04 (aviso_lido).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================

-- ============================================================ 1) o texto que vira jsonb sem erro
CREATE OR REPLACE FUNCTION rx_jsonb_seguro(p_texto text) RETURNS jsonb LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  IF p_texto IS NULL OR btrim(p_texto) = '' THEN RETURN NULL; END IF;
  BEGIN
    RETURN p_texto::jsonb;
  EXCEPTION WHEN others THEN
    -- O \u0000 escrito no JSON (sem uma barra antes que o escape, como em \\u0000): sai; o resto fica como veio.
    BEGIN
      RETURN regexp_replace(p_texto, '(^|[^\\])((\\\\)*)\\u0000', '\1\2', 'g')::jsonb;
    EXCEPTION WHEN others THEN
      RETURN NULL;
    END;
  END;
END $$;
COMMENT ON FUNCTION rx_jsonb_seguro(text) IS 'O texto como jsonb, sem nunca dar erro (sql/235, DEC-426): tira o \u0000 escrito no JSON, que o jsonb não aceita; o que não for JSON vira nulo. Quem usa: workflow 24 (Registrar salvar (painel)).';

-- ============================================================ 2) a ação, com o salvar sem mudança
-- rx_painel_acao copiada do sql/231. Mudança (sql/235): "sem_mudanca" no salvar que gravou sem mudar nenhum valor.
CREATE OR REPLACE FUNCTION rx_painel_acao(p_cliente text, p_sessao text, p_acao text, p_via text, p_ip text, p_nav text, p_dados jsonb DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_usuario bigint; v_papel text := ''; v_via text := CASE WHEN p_via IN ('sessao', 'assistente', 'api') THEN p_via ELSE 'sessao' END;
        v_cat jsonb := rx_painel_campos(); v_campos jsonb := '[]'; v_telas text[] := '{}'; v_tela text := ''; v_outros int := 0; k text; c jsonb; v_valor text; item jsonb;
BEGIN
  IF COALESCE(btrim(p_cliente), '') = '' OR COALESCE(p_acao, '') !~ '^[a-z_]{1,40}$' THEN RETURN; END IF;
  IF COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN
    SELECT s.usuario_id, u.papel INTO v_usuario, v_papel FROM painel_sessoes s LEFT JOIN painel_usuarios u ON u.id = s.usuario_id
     WHERE s.token_hash = rx_central_sha(p_sessao) AND s.cliente_id = btrim(p_cliente);
  END IF;
  -- sql/231: no "salvar", os campos que vieram (até 80), com a tela de cada um; o valor só nos ajustes que não são dado
  -- pessoal (v no catálogo) e só se for curto e simples. Chave que o catálogo não conhece não entra pelo nome (um nome
  -- de chave pode carregar dígitos de telefone): só a contagem, em "outros_campos".
  IF p_acao = 'salvar' AND jsonb_typeof(p_dados) = 'object' THEN
    FOR k IN SELECT x FROM jsonb_object_keys(p_dados) x ORDER BY x LOOP
      c := v_cat->k;
      IF c IS NULL OR jsonb_array_length(v_campos) >= 80 THEN v_outros := v_outros + 1; CONTINUE; END IF;
      item := jsonb_build_object('campo', k, 'nome', c->>'n');
      IF COALESCE(c->>'l', '') <> '' AND NOT (c->>'l') = ANY(v_telas) THEN v_telas := v_telas || (c->>'l'); END IF;
      IF c ? 'v' AND jsonb_typeof(p_dados->k) IN ('string', 'number', 'boolean', 'null') THEN
        v_valor := COALESCE(p_dados->>k, '');
        IF c->>'v' = 'chave' THEN
          item := item || jsonb_build_object('valor', CASE WHEN upper(v_valor) IN ('SIM', 'TRUE') THEN 'ligou' ELSE 'desligou' END);
        ELSIF v_valor ~ '^[A-Za-z0-9_:,./ -]{0,40}$' THEN
          item := item || jsonb_build_object('valor', v_valor);
        END IF;
      END IF;
      v_campos := v_campos || jsonb_build_array(item);
    END LOOP;
    v_tela := array_to_string(v_telas, '; ');
  ELSE
    v_tela := rx_painel_acao_tela(p_acao);
  END IF;
  PERFORM rx_painel_registrar('acao',
    jsonb_build_object('acao', p_acao, 'via', v_via, 'papel', COALESCE(v_papel, ''))   -- sql/051: papel
      || CASE WHEN v_tela <> '' THEN jsonb_build_object('tela', v_tela) ELSE '{}'::jsonb END   -- sql/231
      || CASE WHEN jsonb_array_length(v_campos) > 0 THEN jsonb_build_object('campos', v_campos) ELSE '{}'::jsonb END   -- sql/231
      || CASE WHEN v_outros > 0 THEN jsonb_build_object('outros_campos', v_outros) ELSE '{}'::jsonb END   -- sql/231: só a contagem
      -- sql/235 (DEC-426): o salvar que gravou sem mudar nenhum valor (o 24 manda só o que mudou)
      || CASE WHEN p_acao = 'salvar' AND jsonb_typeof(p_dados) = 'object' AND jsonb_array_length(v_campos) = 0 AND v_outros = 0
              THEN jsonb_build_object('sem_mudanca', true) ELSE '{}'::jsonb END,
    v_usuario, btrim(p_cliente), p_ip, p_nav);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_painel_acao: %', SQLERRM;
END $$;
COMMENT ON FUNCTION rx_painel_acao(text, text, text, text, text, text, jsonb) IS 'Grava a ação do painel no painel_registro (#102, sql/045): a ação, por onde veio, o papel (sql/051), a clínica, a pessoa, o IP e o navegador; desde o sql/231 (DEC-419), a tela e, no "salvar", os campos (o nome; o valor só nos ajustes que não são dado pessoal); desde o sql/235 (DEC-426), o 24 manda o "salvar" só depois que gravou e só com os campos que mudaram, e o que gravou sem mudar nada leva "sem_mudanca". Nada do que foi digitado nem de paciente. Nunca dá erro. Quem usa: os workflows 12, 13, 23, 24 e 32.';

-- ============================================================ 3) Acessos recentes com o salvar sem mudança
-- rx_painel_acessos copiada do sql/231. Mudança (sql/235): a linha "sem_mudanca" diz "Salvou sem mudar nada".
CREATE OR REPLACE FUNCTION rx_painel_acessos(p_cliente text, p_ip boolean) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('quando', r.quando, 'evento', r.evento,
           'o_que', CASE r.evento
             WHEN 'entrada' THEN 'Entrou' WHEN 'saida' THEN 'Saiu' WHEN 'entrada_errada' THEN 'Tentativa de entrada errada'
             WHEN 'bloqueio' THEN 'Entrada bloqueada por tentativas' WHEN 'codigo_pedido' THEN 'Pediu um código por e-mail'
             WHEN 'senha_criada' THEN 'Criou a senha' WHEN 'senha_trocada' THEN 'Trocou a senha' WHEN 'aparelho_copia' THEN 'Aparelho lembrado bloqueado' WHEN 'aparelho_lembrado' THEN 'Lembrou um aparelho'
             WHEN 'assistente_pausada' THEN 'Pausou a assistente' WHEN 'assistente_retomada' THEN 'Retomou a assistente'
             WHEN 'equipe_convite' THEN 'Convidou para a equipe' WHEN 'equipe_removida' THEN 'Tirou da equipe'
             WHEN 'dados_exportados' THEN 'Baixou os dados' WHEN 'termos_aceitos' THEN 'Aceitou os Termos' WHEN 'termos_ciente' THEN 'Leu os Termos'
             WHEN 'conta_exclusao_pedida' THEN 'Pediu a exclusão da conta' WHEN 'conta_exclusao_confirmada' THEN 'Confirmou a exclusão da conta'
             WHEN 'acao' THEN
               CASE WHEN r.detalhe->>'sem_mudanca' = 'true' THEN 'Salvou sem mudar nada'   -- sql/235
                    WHEN COALESCE(r.detalhe->>'tela', '') <> '' THEN   -- sql/231
                 'Mudou em ' || (r.detalhe->>'tela') || ': '
                 || COALESCE(NULLIF(concat_ws(', ',
                      (SELECT string_agg(COALESCE(e->>'nome', 'um campo') || CASE WHEN e ? 'valor' THEN ' (' || (e->>'valor') || ')' ELSE '' END, ', ')
                         FROM jsonb_array_elements(CASE WHEN jsonb_typeof(r.detalhe->'campos') = 'array' THEN r.detalhe->'campos' ELSE '[]'::jsonb END) e),
                      CASE WHEN COALESCE(r.detalhe->>'outros_campos', '') ~ '^\d+$' THEN 'outros campos: ' || (r.detalhe->>'outros_campos') END), ''),
                    rx_painel_acao_rotulo(r.detalhe->>'acao'))
               ELSE 'Mudou: ' || COALESCE(r.detalhe->>'acao', '?') END
                  || CASE WHEN r.detalhe->>'via' = 'assistente' THEN ' (pelo assistente de gestão)' ELSE '' END   -- sql/094
             ELSE r.evento END,
           'quem', CASE WHEN u.id IS NULL THEN '' WHEN u.desativado_em IS NOT NULL THEN 'pessoa que saiu da equipe'
                        ELSE u.papel || ' · ' || rx_painel_mascarar(u.email) END,
           'aparelho', r.navegador)
         || CASE WHEN p_ip THEN jsonb_build_object('ip', r.ip, 'quem_email', COALESCE(u.email, '')) ELSE '{}'::jsonb END
         ORDER BY r.id DESC), '[]')
    FROM (SELECT * FROM painel_registro WHERE cliente_id = p_cliente ORDER BY id DESC LIMIT 100) r
    LEFT JOIN painel_usuarios u ON u.id = r.usuario_id;
$$;
COMMENT ON FUNCTION rx_painel_acessos(text, boolean) IS 'Os 100 eventos mais recentes do painel_registro de uma clínica (DEC-136): quando, o quê, quem e o aparelho; com p_ip, também o IP e o e-mail (só a Central). O "salvar" e as outras ações dizem a tela e os campos desde o sql/231 (DEC-419); o salvar que gravou sem mudar nada, "Salvou sem mudar nada" (sql/235, DEC-426); o que veio pelo assistente, "(pelo assistente de gestão)" (sql/094). Quem usa: o 29 (Conta › Acessos recentes) e a Central (ficha › Acessos recentes).';

-- ============================================================ 4) o "Lido" de um aviso da Central
CREATE OR REPLACE FUNCTION rx_central_aviso_lido(p_sessao text, p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_id bigint; n int;
BEGIN
  IF rx_central_sessao(p_sessao) IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  v_id := CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
  IF COALESCE(d->>'desfazer', '') = 'true' THEN
    -- O "Desfazer" da mensagem rápida: só o que foi lido há pouco volta para "Pede ação".
    UPDATE central_avisos SET lido_em = NULL WHERE id = v_id AND lido_em > now() - interval '15 minutes';
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', n = 1,
      'mensagem', CASE WHEN n = 1 THEN 'O aviso voltou para "Pede ação".' ELSE 'Não dá mais para desfazer: o aviso está no Histórico.' END));
  END IF;
  UPDATE central_avisos SET lido_em = now() WHERE id = v_id AND lido_em IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  IF n = 1 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Aviso lido. Ele fica no Histórico.'));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
    'mensagem', CASE WHEN EXISTS (SELECT 1 FROM central_avisos WHERE id = v_id) THEN 'Este aviso já estava lido.' ELSE 'Aviso não encontrado.' END));
END $$;
COMMENT ON FUNCTION rx_central_aviso_lido(text, jsonb) IS 'Central › Avisos, o "Lido" de um aviso em "Pede ação" (aviso_lido, sql/235, DEC-426): marca só aquele aviso como lido, sem apagar (vai para o Histórico); com desfazer, volta para "Pede ação" se foi lido há até 15 minutos. Pede a sessão da Central. Quem usa: workflow 04.';
