SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/220 · Os avisos da Central: o que pede ação fica, o que é registro vira histórico (DEC-404; a proposta de
--   docs/planos/2026-12-15-avisos-da-central.md, aprovada pelo Jean em 15/12/2026, 19h00).
-- O que é, na ordem da seção 3 da proposta:
--   1) rx_aviso_pede_acao(tipo): a regra única dos dois grupos. "Registro" é a lista fechada abaixo; todo o resto, e todo
--      tipo novo, "Pede ação" (nada some por engano). O "e-mail recebido" pede ação (a resposta do Jean);
--   2) o registro nasce lido (o gatilho rx_central_aviso_chegou, antes de gravar): vai direto para o Histórico dos Avisos
--      (e para a linha do tempo da ficha), sem contar no número "sem ler" (o Hoje, o botão Avisos e o do aparelho contam
--      os não lidos, sem mudança no código deles);
--   3) os repetidos viram um só: o aviso que pede ação com a mesma chave de um ainda não lido (o tipo, a clínica e a
--      falha; sem clínica e sem falha, também o mesmo texto) leva as vezes dele e o mais antigo vai para o Histórico
--      (fica lido; nada é apagado). Coluna nova central_avisos.vezes;
--   4) o que tem par fecha sozinho: "WhatsApp reconectado" leva para o Histórico o "WhatsApp desconectado" da mesma
--      clínica; "Pagou o atraso", o "Pagamento atrasado" da mesma clínica; "Voltou a funcionar", os avisos da mesma falha;
--   5) rx_central_aviso_gravar (5 argumentos) grava a falha junto, para o gatilho já ver de que falha é o aviso;
--   6) rx_central_extra (cópia da do sql/217): o avisos_ver mostra os não lidos ("Avisos") ou, com historico, os lidos
--      ("Histórico"), cada um com as vezes; o mesmo limite de 300 e os mesmos 90 dias de hoje;
--   7) a limpeza de hoje: o par que já chegou fecha o aviso antigo, todo registro não lido fica lido e os repetidos não
--      lidos viram um só com "N vezes" (os outros ficam lidos). Nada é apagado.
-- Quem usa: o workflow 02 (grava pela rx_central_aviso_gravar), os SQL que gravam direto pela mesma função (indicação,
--   go-live parado, número reservado, a Maria calada, o Asaas) e o workflow 04 (avisos_ver, a Central).
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE e a limpeza, que não acha nada na segunda vez). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) a regra única dos dois grupos
CREATE OR REPLACE FUNCTION rx_aviso_pede_acao(p_tipo text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(p_tipo, '') NOT IN (
    -- Registro (a lista da proposta, seção 1): o que só conta o que aconteceu; nada a fazer.
    'cadastro_teste', 'contratacao_nova', 'mini_teste_comecou', 'mini_teste_terminou', 'onboarding_enviado', 'onboarding_concluido',
    'no_ar', 'teste_ambiente_criado', 'teste_fim_proximo', 'teste_encerrado', 'teste_encerrado_pelo_cliente', 'teste_virou_contrato',
    'pago_na_implantacao', 'whatsapp_voltou', 'cobranca_criada', 'pagamento_confirmado', 'mensalidade_recebida', 'taxa_recebida',
    'reativado_apos_atraso', 'reativado', 'valor_atualizado', 'resumo_do_dia', 'troca_de_plano', 'cancelamento_agendado',
    'cancelamento_desfeito', 'painel_movimento', 'exclusao_amanha', 'dados_apagados', 'conversas_enviadas', 'falha_voltou',
    'recancelado', 'franquia_80', 'aviso_suspensao', 'suspenso', 'contrato_encerrado', 'contatos_antigos')
$$;
COMMENT ON FUNCTION rx_aviso_pede_acao(text) IS 'A regra única dos avisos da Central (DEC-404, sql/220): falso para os tipos de registro (lista fechada), verdadeiro para todo o resto, inclusive tipo novo. O registro nasce lido e vai para o Histórico.';

-- ============================================================ 3) as vezes do aviso
ALTER TABLE central_avisos ADD COLUMN IF NOT EXISTS vezes int NOT NULL DEFAULT 1;
COMMENT ON COLUMN central_avisos.vezes IS 'Quantas vezes o mesmo aviso que pede ação chegou enquanto não lido (o tipo, a clínica e a falha; DEC-404, sql/220). Os mais antigos ficam lidos, no Histórico.';

-- ============================================================ 2, 3 e 4) o gatilho de cada aviso novo
CREATE OR REPLACE FUNCTION rx_central_aviso_chegou() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_antes int;
BEGIN
  -- 4) o par fecha o aviso aberto da mesma clínica ou da mesma falha (vai para o Histórico; nada é apagado).
  IF NEW.tipo = 'whatsapp_voltou' AND NEW.cliente_id <> '' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL AND tipo = 'whatsapp_caiu' AND cliente_id = NEW.cliente_id;
  ELSIF NEW.tipo = 'reativado_apos_atraso' AND NEW.cliente_id <> '' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL AND tipo = 'pagamento_atrasado' AND cliente_id = NEW.cliente_id;
  ELSIF NEW.tipo = 'falha_voltou' AND NEW.falha_id IS NOT NULL THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL AND tipo IN ('falha_nova', 'falha_continua') AND falha_id = NEW.falha_id;
  END IF;
  IF NOT rx_aviso_pede_acao(NEW.tipo) THEN
    -- 2) o registro nasce lido: Histórico, sem contador.
    NEW.lido_em := COALESCE(NEW.lido_em, now());
  ELSIF NEW.lido_em IS NULL THEN
    -- 3) o repetido ainda não lido: o novo leva as vezes dele, e o antigo vai para o Histórico.
    -- A trava pela chave: dois avisos iguais ao mesmo tempo entram um depois do outro, e o segundo vê o primeiro.
    PERFORM pg_advisory_xact_lock(hashtext('central_avisos:' || COALESCE(NEW.tipo, '') || ':' || COALESCE(NEW.cliente_id, '') || ':' || COALESCE(NEW.falha_id::text, '')));
    WITH juntados AS (
      UPDATE central_avisos SET lido_em = now()
       WHERE lido_em IS NULL AND tipo = NEW.tipo AND cliente_id = NEW.cliente_id AND falha_id IS NOT DISTINCT FROM NEW.falha_id
         AND (NEW.cliente_id <> '' OR NEW.falha_id IS NOT NULL OR texto = NEW.texto)
      RETURNING vezes)
    SELECT COALESCE(sum(vezes), 0)::int INTO v_antes FROM juntados;
    NEW.vezes := COALESCE(NEW.vezes, 1) + v_antes;
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_central_aviso_chegou() IS 'Antes de gravar cada aviso da Central (DEC-404, sql/220): o par fecha o aberto (WhatsApp, atraso, falha), o registro nasce lido e o repetido não lido vira um só com as vezes somadas (o antigo fica lido, no Histórico).';
DROP TRIGGER IF EXISTS central_avisos_chegou ON central_avisos;
CREATE TRIGGER central_avisos_chegou BEFORE INSERT ON central_avisos FOR EACH ROW EXECUTE FUNCTION rx_central_aviso_chegou();

-- ============================================================ 5) a falha gravada junto com o aviso
-- A do sql/189 gravava o aviso e só depois a falha; o gatilho precisa dela na hora de gravar (o repetido e o par são da
-- mesma falha). Os mesmos argumentos, o mesmo retorno e a mesma conferência: a falha tem de existir.
CREATE OR REPLACE FUNCTION rx_central_aviso_gravar(p_categoria text, p_tipo text, p_cliente text, p_texto text, p_falha text) RETURNS bigint LANGUAGE sql AS $$
  INSERT INTO central_avisos (categoria, tipo, cliente_id, texto, falha_id)
  VALUES (left(COALESCE(NULLIF(p_categoria, ''), 'sistema'), 20), left(COALESCE(NULLIF(p_tipo, ''), 'outro'), 60), left(COALESCE(p_cliente, ''), 40),
          left(COALESCE(p_texto, ''), 4000),
          (SELECT f.id FROM central_falhas_estado f WHERE f.id = CASE WHEN COALESCE(p_falha, '') ~ '^\d{1,18}$' THEN p_falha::bigint END))
  RETURNING id;
$$;
COMMENT ON FUNCTION rx_central_aviso_gravar(text, text, text, text, text) IS 'Grava um aviso na Central e, nos de Falhas, o número da falha, no mesmo passo (DEC-346, sql/189; DEC-404, sql/220). Quem usa: workflow 02.';

-- ============================================================ 6) a Central: Avisos (os não lidos) e Histórico (os lidos)
-- rx_central_extra copiada do sql/217. Mudança (sql/220, DEC-404): no avisos_ver, os não lidos ("Avisos") ou, com historico,
-- os lidos ("Histórico"), e as vezes do aviso (os trechos marcados).
CREATE OR REPLACE FUNCTION public.rx_central_extra(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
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

  -- ---- a central de avisos (DEC-179)
  IF p_acao = 'avisos_ver' THEN
    IF rx_central_cfg('tela_avisos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_avisos', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', x.id, 'recebido_em', x.recebido_em, 'categoria', x.categoria, 'tipo', x.tipo,
                   'cliente_id', x.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = x.cliente_id LIMIT 1),
                   'texto', x.texto, 'lido', x.lido_em IS NOT NULL,
                   -- sql/189 (DEC-346) e sql/192 (DEC-349): o estado da falha em palavra na tela: "aberta", "voltou" (3 rodadas com
                   -- sucesso seguidas) ou "fechada" (a que o sql/189 fechou por 6 horas sem repetir); vazio nos outros avisos.
                   'estado', (SELECT CASE WHEN f.resolvida_em IS NULL THEN 'aberta' WHEN f.sucessos >= 3 THEN 'voltou' ELSE 'fechada' END FROM central_falhas_estado f WHERE f.id = x.falha_id),
                   -- sql/220 (DEC-404): as vezes da falha, nos de Falhas; nos outros, as do próprio aviso (os repetidos juntos).
                   'vezes', COALESCE((SELECT f.vezes FROM central_falhas_estado f WHERE f.id = x.falha_id), x.vezes),
                   -- sql/217 (DEC-401): a falha aberta do e-mail de cobrança que não foi ao Asaas fecha à mão ("Já troquei no Asaas").
                   'fecha_a_mao', (SELECT rx_central_falha_fecha_a_mao(f) FROM central_falhas_estado f WHERE f.id = x.falha_id)) ORDER BY x.recebido_em DESC), '[]')
                 FROM (SELECT * FROM central_avisos
                        WHERE (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria')
                          -- sql/220 (DEC-404): "Avisos" mostra só os não lidos (o que pede ação); "Histórico" (historico), os lidos.
                          AND (CASE WHEN COALESCE(d->>'historico', '') = 'true' THEN lido_em IS NOT NULL ELSE lido_em IS NULL END)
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
END $function$;

COMMENT ON FUNCTION rx_central_extra(text, text, jsonb, text, text) IS 'Ações novas da Central (sql/082, #225): avisos com texto (DEC-179), app autenticador (DEC-180) e notificações no aparelho (DEC-181); a chave termos_v8 saiu no sql/142 (DEC-290); o estado da falha no avisos_ver, sql/189 (DEC-346); aberta, voltou ou fechada, sql/192 (DEC-349); a falha que fecha à mão (fecha_a_mao), sql/217 (DEC-401); os não lidos ou o Histórico (historico) e as vezes do aviso, sql/220 (DEC-404). Quem usa: workflow 04.';

-- ============================================================ 7) a limpeza de hoje (nada é apagado)
-- a) o par que já chegou depois fecha o aviso aberto (WhatsApp, atraso, falha);
UPDATE central_avisos a SET lido_em = now()
 WHERE a.lido_em IS NULL AND (
       (a.tipo = 'whatsapp_caiu' AND a.cliente_id <> '' AND EXISTS (SELECT 1 FROM central_avisos p WHERE p.tipo = 'whatsapp_voltou' AND p.cliente_id = a.cliente_id AND p.recebido_em > a.recebido_em))
    OR (a.tipo = 'pagamento_atrasado' AND a.cliente_id <> '' AND EXISTS (SELECT 1 FROM central_avisos p WHERE p.tipo = 'reativado_apos_atraso' AND p.cliente_id = a.cliente_id AND p.recebido_em > a.recebido_em))
    OR (a.tipo IN ('falha_nova', 'falha_continua') AND a.falha_id IS NOT NULL AND EXISTS (SELECT 1 FROM central_avisos p WHERE p.tipo = 'falha_voltou' AND p.falha_id = a.falha_id AND p.recebido_em > a.recebido_em)));
-- b) todo registro não lido fica lido (vai para o Histórico);
UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL AND NOT rx_aviso_pede_acao(tipo);
-- c) os repetidos não lidos viram um só: o mais novo leva a soma das vezes, e os outros ficam lidos.
WITH grupos AS (
  SELECT id, first_value(id) OVER g AS novo, sum(vezes) OVER (PARTITION BY tipo, cliente_id, falha_id, CASE WHEN cliente_id = '' AND falha_id IS NULL THEN texto END) AS total
    FROM central_avisos WHERE lido_em IS NULL
  WINDOW g AS (PARTITION BY tipo, cliente_id, falha_id, CASE WHEN cliente_id = '' AND falha_id IS NULL THEN texto END ORDER BY recebido_em DESC, id DESC))
UPDATE central_avisos a SET vezes = CASE WHEN g.id = g.novo THEN g.total::int ELSE a.vezes END, lido_em = CASE WHEN g.id = g.novo THEN NULL ELSE now() END
  FROM grupos g WHERE a.id = g.id AND g.total > a.vezes;

SELECT rx_leitura_liberar();
