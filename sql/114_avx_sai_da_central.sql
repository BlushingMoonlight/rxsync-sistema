-- sql/114: os avisos da AVX saem da Central (DEC-229, ADR 0011). APAGA DADO EM PRODUÇÃO: precisa do ok do Jean e do
-- snapshot da Hostinger do dia antes do Merge (DEC-222).
-- O que é: o formulário do site da AVX saiu do RXSync (o 41 e o 02 não recebem mais nada dela, DEC-229). Ficaram na
--   Central › Avisos os avisos antigos da AVX (categoria avx), com nome, e-mail, telefone e mensagem de quem escreveu no
--   site da AVX. Nesta ordem:
--   1) os avisos da categoria avx saem da central_avisos (sem exportar), e também um contato da AVX que tenha caído
--      em Sistema no intervalo da publicação da DEC-229;
--   2) o assunto avx sai das preferências de notificação no aparelho (central_push.assuntos); o aparelho que só recebia
--      a AVX perde a inscrição (a lista vazia quer dizer "todos", e ele passaria a receber tudo);
--   3) a rx_central_extra é recriada sem o assunto avx na lista dos assuntos (cópia da versão em vigor, a do sql/110;
--      só essa linha muda);
--   4) a conferência: nada com a categoria ou o assunto avx sobra, e nenhuma função cita 'avx'.
--   Os prazos das cópias: o snapshot da Hostinger do dia vence em 20 dias e as cópias semanais se renovam em até 2
--   semanas; depois disso, esses contatos não existem mais em lugar nenhum do RXSync.
-- Quem usa: a Central (Avisos e notificações no aparelho, workflow 04) e o 02 (que já não grava a categoria avx).
-- Pode rodar de novo: DELETE, UPDATE e CREATE OR REPLACE dão o mesmo resultado; a conferência vale nas duas vezes.
-- Revert: não tem (os avisos não voltam).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) os avisos da AVX
-- Também um contato da AVX que tenha chegado ao 02 no intervalo da publicação da DEC-229 e caído em Sistema (a categoria avx saiu
-- do 02): o texto contém o mesmo título do 41 antigo.
DELETE FROM central_avisos WHERE categoria = 'avx' OR (categoria = 'sistema' AND texto LIKE '%AVX · Novo contato pelo site%');

-- ============================================================ 2) o assunto avx nas notificações do aparelho
-- A lista vazia quer dizer "todos os assuntos": o aparelho que só recebia a AVX não passa a receber tudo; a inscrição sai.
DELETE FROM central_push WHERE cardinality(assuntos) > 0 AND assuntos <@ ARRAY['avx']::text[];   -- só avx (mesmo repetido)
UPDATE central_push SET assuntos = array_remove(assuntos, 'avx') WHERE 'avx' = ANY (assuntos);

-- ============================================================ 3) a rx_central_extra sem o assunto avx
-- (cópia da versão em vigor, a do sql/110; sql/114: só a lista v_cats muda)
CREATE OR REPLACE FUNCTION rx_central_extra(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        a central_acesso; r jsonb; seg bytea; v_b32 text; v_cods text[] := '{}'; v_c text; i int; n int; ep text := COALESCE(d->>'endpoint', '');
        v_cats text[] := ARRAY['vendas', 'clientes', 'financeiro', 'alertas', 'suporte', 'painel', 'sistema', 'entradas', 'falhas'];   -- sql/114 (DEC-229): sem o assunto avx
BEGIN
  -- O aparelho pergunta o que há de novo (o service worker, sem sessão): só com a chave da inscrição; só números.
  IF p_acao = 'push_resumo' THEN
    IF NOT EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep AND chave_hash = rx_central_sha(COALESCE(d->>'chave', ''))) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL AND recebido_em > now() - interval '7 days'),
      'por_assunto', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos
                       WHERE lido_em IS NULL AND recebido_em > now() - interval '1 day' GROUP BY 1) t)));
  END IF;
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  -- ---- os Termos v8 para quem já é cliente (sql/083, como a termos_v7 do sql/063): ligar é nível 3 e não tem volta.
  IF p_acao = 'ligar_chave' AND d->>'chave' = 'termos_v8' THEN
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    IF d->>'valor' = 'SIM' AND rx_central_cfg('termos_v8') <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_termos_v8', d, 3);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF NOT rx_central_senha_recente(v_sessao) THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true, 'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
    END IF;
    r := jsonb_build_object('antes', rx_central_cfg('termos_v8'), 'depois', d->>'valor');
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'termos_v8';
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'termos_v8') || r, v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'termos_v8') || r, 'aviso_equipe', '🎚️ Central RXSync: chave "termos_v8" de ' || (r->>'antes') || ' para ' || (r->>'depois') || '.');
  END IF;
  -- ---- a central de avisos (DEC-179)
  IF p_acao = 'avisos_ver' THEN
    IF rx_central_cfg('tela_avisos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_avisos', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', x.id, 'recebido_em', x.recebido_em, 'categoria', x.categoria, 'tipo', x.tipo,
                   'cliente_id', x.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = x.cliente_id LIMIT 1),
                   'texto', x.texto, 'lido', x.lido_em IS NOT NULL) ORDER BY x.recebido_em DESC), '[]')
                 FROM (SELECT * FROM central_avisos
                        WHERE (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria')
                          AND (COALESCE((d->>'nao_lidos')::boolean, false) IS FALSE OR lido_em IS NULL)
                          AND (COALESCE(d->>'busca', '') = '' OR rx_texto_busca(texto || ' ' || tipo) LIKE '%' || rx_texto_busca(d->>'busca') || '%')
                        ORDER BY recebido_em DESC LIMIT 300) x),
      'nao_lidos', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos WHERE lido_em IS NULL GROUP BY 1) t),
      'total_nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL)));
  ELSIF p_acao = 'avisos_lidos' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL
       AND (jsonb_typeof(d->'ids') IS DISTINCT FROM 'array' OR id IN (SELECT x::bigint FROM jsonb_array_elements_text(d->'ids') x WHERE x ~ '^\d{1,18}$'))
       AND (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria');
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'marcados', n));
  ELSIF p_acao = 'aviso_apagar' THEN
    DELETE FROM central_avisos WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', n = 1, 'mensagem', CASE WHEN n = 1 THEN 'Aviso apagado.' ELSE 'Aviso não encontrado.' END));
  ELSIF p_acao = 'avisos_apagar_lidos' THEN
    r := rx_central_conferir_nivel('avisos_apagar_lidos', d, 2);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    DELETE FROM central_avisos WHERE lido_em IS NOT NULL;
    GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM rx_central_registrar('avisos_apagados', jsonb_build_object('quantos', n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'apagados', n, 'mensagem', n || CASE WHEN n = 1 THEN ' aviso apagado.' ELSE ' avisos apagados.' END));
  ELSIF p_acao = 'aviso_teste' THEN
    -- "Mandar alerta de teste": o 04 manda ao 02 como um alerta de verdade (Central, notificação e e-mail dos urgentes).
    PERFORM rx_central_registrar('aviso_teste', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Alerta de teste enviado. Ele chega em Avisos, como notificação e por e-mail.'),
      'aviso_categoria', 'alertas', 'aviso_equipe', '🧪 Alerta de teste da Central (pedido em ' || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') || '). Pode apagar.');

  -- ---- o app autenticador saiu (DEC-186): o código de entrada vai para o e-mail de cadastro.
  ELSIF p_acao IN ('totp_estado', 'totp_iniciar', 'totp_codigos_novos', 'totp_ativar') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'ativo', false,
      'mensagem', 'A Central não usa mais app autenticador: o código de entrada chega no e-mail de cadastro.'));
  ELSE
    -- ---- notificações no aparelho (DEC-181)
    IF p_acao = 'push_chave' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', rx_central_cfg('push_vapid_publica') <> '', 'publica', rx_central_cfg('push_vapid_publica'),
        'inscrito', EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep), 'assuntos', (SELECT to_jsonb(assuntos) FROM central_push WHERE endpoint = ep),
        'mensagem', CASE WHEN rx_central_cfg('push_vapid_publica') = '' THEN 'As notificações ficam prontas em até 1 hora (o servidor prepara a chave). Tente de novo depois.' END));
    ELSIF p_acao = 'push_inscrever' THEN
      IF NOT rx_push_endpoint_ok(ep) OR COALESCE(d->>'chave', '') !~ '^[A-Za-z0-9_-]{32,64}$' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este aparelho não aceita notificações daqui.'));
      END IF;
      INSERT INTO central_push (endpoint, chave_hash, aparelho, assuntos, sessao_id)
      VALUES (ep, rx_central_sha(d->>'chave'), v_nav,
              ARRAY(SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'assuntos') = 'array' THEN d->'assuntos' ELSE '[]' END) x WHERE x = ANY (v_cats)), v_sessao)
      ON CONFLICT (endpoint) DO UPDATE SET chave_hash = EXCLUDED.chave_hash, aparelho = EXCLUDED.aparelho, assuntos = EXCLUDED.assuntos, sessao_id = EXCLUDED.sessao_id, falhas = 0;
      PERFORM rx_central_registrar('notificacoes_ligadas', jsonb_build_object('aparelho', v_nav), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações ligadas neste aparelho.'));
    ELSIF p_acao = 'push_sair' THEN
      DELETE FROM central_push WHERE endpoint = ep;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações desligadas neste aparelho.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
END $$;

-- ============================================================ 4) conferência (desfaz tudo se falhar)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM central_avisos WHERE categoria = 'avx' OR (categoria = 'sistema' AND texto LIKE '%AVX · Novo contato pelo site%')) THEN
    RAISE EXCEPTION 'sql/114: sobrou aviso da AVX na central_avisos. Nada foi aplicado.';
  END IF;
  IF EXISTS (SELECT 1 FROM central_push WHERE 'avx' = ANY (assuntos)) THEN
    RAISE EXCEPTION 'sql/114: sobrou o assunto avx numa preferência de notificação. Nada foi aplicado.';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND p.prosrc ~ '''avx''') THEN
    RAISE EXCEPTION 'sql/114: uma função ainda cita o assunto avx. Nada foi aplicado.';
  END IF;
END $$;
