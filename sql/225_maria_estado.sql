SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/225 · A Maria pergunta à RXSync o estado de uma clínica ou de um lead (DEC-410; o plano de 16/12/2026,
--   docs/planos/2026-12-16-api-da-rxsync-para-a-maria.md, aprovado pelo Jean).
-- O que é:
--   1) a chave de leitura da Maria, separada da de escrita (Q-API-2): só o SHA-256 na config_segredos
--      (maria_estado_chave_sha256); rx_maria_estado_chave_nova() cria (ou troca) e mostra a chave uma vez. A chave de
--      escrita (maria_saida_chave_sha256, a do 46 e do 48) não lê, e a de leitura não grava: o 46 e o 48 só conferem a
--      deles;
--   2) a chave maria_estado da central_config (vazio = desligada, tudo recebe 503; SIM = liga; só por SQL num PR);
--   3) a tabela maria_estado_registro: cada chamada que passou pela chave (a hora, o tipo, o código perguntado e o resultado; nunca
--      a resposta), por 90 dias;
--   4) rx_maria_estado(tipo, ref): a leitura, só SELECT (STABLE, SECURITY DEFINER, sem EXECUTE para PUBLIC), com a lista
--      fixa de campos; nula para quem a Maria não conhece (não passou pela maria_saida, foi bloqueado pelo "pare" ou é
--      uma clínica que não conta nos totais, como a interna). Nunca dado de paciente, nome, telefone, e-mail, documento,
--      endereço, texto de conversa, chave nem valor em dinheiro (da cobrança, só "em dia" ou "atrasada há N dias",
--      Q-API-3);
--   5) rx_maria_estado_pedido(chave, corpo): a entrada do workflow 49 (POST /webhook/maria/estado): confere a ligação, a
--      chave, o corpo (só "tipo" e "ref"; "marca" ou outro campo é 400), o limite (60 por minuto; a mesma clínica ou o
--      mesmo lead, 1 a cada 10 segundos) e devolve o código HTTP e o corpo (200, 400, 401, 404, 429 ou 503);
--   6) a limpeza de todo dia (rx_limpeza_prazos, o 03): o registro sai em 90 dias.
-- Quem usa: o workflow 49 (Site - Estado para a Maria); o 03 (a limpeza).
-- Pode rodar de novo: sim (IF NOT EXISTS, ON CONFLICT DO NOTHING, CREATE OR REPLACE; a troca da limpeza é pulada quando
--   já foi feita). Apaga dado: só o registro com mais de 90 dias.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) a chave de leitura
CREATE OR REPLACE FUNCTION rx_maria_estado_chave_nova() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := encode(gen_random_bytes(32), 'hex');
BEGIN
  INSERT INTO config_segredos (nome, valor) VALUES ('maria_estado_chave_sha256', encode(sha256(convert_to(v, 'UTF8')), 'hex'))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
  RETURN v;
END $$;
COMMENT ON FUNCTION rx_maria_estado_chave_nova() IS 'Cria (ou troca) a chave de leitura da Maria (sql/225, DEC-410): guarda só o SHA-256 (maria_estado_chave_sha256) e devolve a chave uma vez, para o Jean guardar no n8n da Maria. Separada da de escrita (rx_maria_saida_chave_nova).';
REVOKE EXECUTE ON FUNCTION rx_maria_estado_chave_nova() FROM PUBLIC;

-- ============================================================ 2) a chave de ligar
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('maria_estado', '', 'A consulta do estado pela Maria (workflow 49, POST /webhook/maria/estado): vazio = desligada (tudo recebe 503); SIM = liga, depois da chave de leitura criada (rx_maria_estado_chave_nova) e do lado da Maria pronto. Muda por SQL num PR (sql/225, DEC-410)', 2, true)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 3) o registro
CREATE TABLE IF NOT EXISTS maria_estado_registro (
  id          bigserial   PRIMARY KEY,
  chamado_em  timestamptz NOT NULL DEFAULT now(),
  tipo        text,
  ref_externa text,
  resultado   integer     NOT NULL
);
COMMENT ON TABLE maria_estado_registro IS 'Cada consulta do estado que a Maria fez com a chave de leitura certa (sql/225, DEC-410): a hora, o tipo, o código e o resultado; nunca a resposta. Sai em 90 dias (o 03). É também a conta do limite.';
COMMENT ON COLUMN maria_estado_registro.id IS 'O número da chamada.';
COMMENT ON COLUMN maria_estado_registro.chamado_em IS 'Quando a Maria perguntou; a linha sai em 90 dias.';
COMMENT ON COLUMN maria_estado_registro.tipo IS 'clinica ou lead (nulo quando o corpo veio errado).';
COMMENT ON COLUMN maria_estado_registro.ref_externa IS 'O código perguntado (CLI-NNN, o número do mini teste ou do pedido, CHAT-NNN), até 100 letras; nulo quando o corpo veio errado.';
COMMENT ON COLUMN maria_estado_registro.resultado IS 'O código HTTP devolvido: 200, 400, 404, 429 ou 503 (a resposta passaria de 1 KB).';
CREATE INDEX IF NOT EXISTS maria_estado_registro_chamado_ix ON maria_estado_registro (chamado_em);
CREATE INDEX IF NOT EXISTS maria_estado_registro_ref_ix ON maria_estado_registro (ref_externa, chamado_em);

-- ============================================================ 4) a leitura (só SELECT, campos fixos)
CREATE OR REPLACE FUNCTION rx_maria_estado(p_tipo text, p_ref text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_ref text := btrim(COALESCE(p_ref, '')); c cadastro; l record; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
  v_etapa text; v_aviso date; v_susp date; v_cob text := 'em_dia'; v_dias int; v_canc date; v_ult date; w record; m record;
  v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00';
BEGIN
  IF v_ref = '' OR length(v_ref) > 100 OR p_tipo NOT IN ('clinica', 'lead') THEN RETURN NULL; END IF;
  -- Só quem a Maria já conhece (Q-API-4): o código passou pela maria_saida e a pessoa não pediu para parar.
  IF NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.ref_externa = v_ref)
     OR rx_maria_bloqueado(v_ref, rx_maria_ref_telefone(v_ref))
     OR EXISTS (SELECT 1 FROM maria_saida s WHERE s.ref_externa = v_ref AND rx_maria_bloqueado(NULL, s.corpo #>> '{pessoa,telefone}')) THEN
    RETURN NULL;
  END IF;

  IF p_tipo = 'clinica' THEN
    SELECT * INTO c FROM cadastro x WHERE x.cliente_id = v_ref ORDER BY x.row_number LIMIT 1;
    IF NOT FOUND OR NOT rx_clinica_nos_totais(c) THEN RETURN NULL; END IF;
    v_etapa := CASE
      WHEN btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN 'Dados apagados'
      WHEN btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Excluir agora') THEN 'Cancelada'
      WHEN btrim(COALESCE(c.status, '')) = 'Teste encerrado' THEN 'Teste encerrado'
      WHEN btrim(COALESCE(c.status, '')) = 'Suspenso' THEN 'Suspensa'
      WHEN btrim(COALESCE(c.status, '')) = 'Congelado' THEN 'Congelada'
      WHEN btrim(COALESCE(c.status, '')) IN ('Lead sem aceite', 'Aguardando dados', 'Aceite registrado') THEN 'Aguardando dados'
      WHEN rx_teste_em_curso(c) THEN 'Em teste'
      WHEN btrim(COALESCE(c.data_golive, '')) <> '' THEN 'No ar'
      ELSE 'Em implantação' END;
    IF v_etapa = 'Dados apagados' THEN
      RETURN jsonb_build_object('tipo', 'clinica', 'ref', v_ref, 'etapa', v_etapa, 'consultado_em', v_agora);
    END IF;
    -- A cobrança (Q-API-3): só o estado e os dias, nunca o valor nem o link. O atraso conta do aviso de atraso que o 31
    -- grava no 5º dia (Cláusula 11.7) e some quando a clínica paga; a suspensão por atraso, do 10º dia.
    v_aviso := rx_maria_data(c.inadimplencia_aviso);
    v_susp := CASE WHEN btrim(COALESCE(c.status, '')) = 'Suspenso' AND lower(btrim(COALESCE(c.suspensao_motivo, ''))) IN ('', 'inadimplencia')
                   THEN rx_maria_data(c.suspenso_em) END;
    IF lower(btrim(COALESCE(c.modalidade, ''))) <> 'contratado' AND v_aviso IS NULL AND v_susp IS NULL THEN
      v_cob := 'sem_cobranca';
    ELSIF v_aviso IS NOT NULL THEN
      v_cob := 'atrasada'; v_dias := GREATEST(5, v_hoje - v_aviso + 5);
    ELSIF v_susp IS NOT NULL THEN
      v_cob := 'atrasada'; v_dias := GREATEST(10, v_hoje - v_susp + 10);
    END IF;
    -- O cancelamento: o agendado (cancelar_em) ou o confirmado pelo painel e não anulado.
    v_canc := COALESCE(rx_maria_data(c.cancelar_em),
                       (SELECT (max(x.confirmado_em) AT TIME ZONE 'America/Sao_Paulo')::date FROM conta_exclusoes x
                         WHERE x.cliente_id = v_ref AND x.confirmado_em IS NOT NULL AND x.anulado_em IS NULL));
    SELECT u.dia INTO v_ult FROM uso_mensagens u WHERE u.cliente_id = v_ref AND COALESCE(u.recebidas, 0) > 0 ORDER BY u.dia DESC LIMIT 1;
    SELECT x.estado, x.desde INTO w FROM central_whatsapp x WHERE x.cliente_id = v_ref;
    RETURN jsonb_build_object(
      'tipo', 'clinica', 'ref', v_ref, 'etapa', v_etapa,
      'plano', rx_central_plano(c),
      'teste_fim', CASE WHEN lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' THEN to_char(rx_maria_data(c.trial_fim), 'YYYY-MM-DD') END,
      'whatsapp_conectado', COALESCE(w.estado = 'open', false),
      'whatsapp_desde', CASE WHEN w.estado IS NOT NULL THEN to_char(w.desde AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD') END,
      'no_ar_desde', to_char(rx_maria_data(c.data_golive), 'YYYY-MM-DD'),
      'cobranca', v_cob,
      'cobranca_dias_atraso', v_dias,
      'cancelamento_pedido', v_canc IS NOT NULL,
      'cancelamento_em', to_char(v_canc, 'YYYY-MM-DD'),
      'ultima_mensagem_ha_dias', v_hoje - v_ult,
      'consultado_em', v_agora);
  END IF;

  -- O lead: a etapa do funil da Central (rx_leads_funil, DEC-407), o que a Maria registrou por último, se tem conta e se
  -- parou. As refs do funil levam o prefixo da fonte (p-, t-, c- ou h-).
  SELECT f.etapa, f.motivo, f.cliente_id INTO l FROM rx_leads_funil() f
   WHERE EXISTS (SELECT 1 FROM unnest(f.refs) r WHERE substr(r, 3) = v_ref) LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  SELECT e.situacao, e.ocorrido_em INTO m FROM maria_lead_eventos e WHERE e.ref_externa = v_ref ORDER BY e.ocorrido_em DESC LIMIT 1;
  RETURN jsonb_build_object(
    'tipo', 'lead', 'ref', v_ref, 'etapa', l.etapa,
    'maria_ultimo', m.situacao,
    'maria_ultimo_em', to_char(m.ocorrido_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || CASE WHEN m.ocorrido_em IS NOT NULL THEN '-03:00' END,
    'tem_conta', l.cliente_id IS NOT NULL,
    'parou', COALESCE(l.motivo = 'parou', false),
    'consultado_em', v_agora);
END $$;
COMMENT ON FUNCTION rx_maria_estado(text, text) IS 'O estado de uma clínica ou de um lead para a Maria (sql/225, DEC-410), só leitura e com a lista fixa de campos; nula para quem ela não conhece (fora da maria_saida, bloqueado ou clínica que não conta nos totais). Sem paciente, contato, documento, conversa, chave nem valor. Quem usa: rx_maria_estado_pedido (o 49).';
REVOKE EXECUTE ON FUNCTION rx_maria_estado(text, text) FROM PUBLIC;

-- ============================================================ 5) a entrada do 49
CREATE OR REPLACE FUNCTION rx_maria_estado_pedido(p_chave text, p_corpo jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_sha text; v_tipo text; v_ref text; k text; r jsonb; v_cod int;
  r_campo constant jsonb := '{"erro": "campo"}';
BEGIN
  -- Desligado: a chave de ligar vazia, sem o SHA-256 da chave de leitura, ou ele igual ao da escrita (as duas têm de ser
  -- diferentes, Q-API-2). A Maria tenta de novo depois.
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_estado_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$'
     OR v_sha = COALESCE((SELECT valor FROM config_segredos WHERE nome = 'maria_saida_chave_sha256'), '')
     OR COALESCE((SELECT upper(btrim(valor)) FROM central_config WHERE chave = 'maria_estado'), '') <> 'SIM' THEN
    RETURN jsonb_build_object('codigo', 503, 'corpo', '{"erro": "desligado"}'::jsonb);
  END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN
    RETURN jsonb_build_object('codigo', 401, 'corpo', '{"erro": "chave"}'::jsonb);
  END IF;
  -- O limite da chave: 60 por minuto.
  IF (SELECT count(*) FROM maria_estado_registro WHERE chamado_em > now() - interval '1 minute') >= 60 THEN
    INSERT INTO maria_estado_registro (resultado) VALUES (429);
    RETURN jsonb_build_object('codigo', 429, 'corpo', '{"erro": "limite", "tente_depois_s": 60}'::jsonb);
  END IF;
  -- O corpo: até 2 KB, só "tipo" e "ref" (a marca vem da chave: "marca" no corpo é recusada, trava 71 da Maria).
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 2048 THEN
    INSERT INTO maria_estado_registro (resultado) VALUES (400);
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "corpo"}');
  END IF;
  FOR k IN SELECT jsonb_object_keys(p_corpo) ORDER BY 1 LOOP
    IF k NOT IN ('tipo', 'ref') THEN
      INSERT INTO maria_estado_registro (resultado) VALUES (400);
      RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', left(k, 40)));
    END IF;
  END LOOP;
  IF jsonb_typeof(p_corpo->'tipo') IS DISTINCT FROM 'string' OR p_corpo->>'tipo' NOT IN ('clinica', 'lead') THEN
    INSERT INTO maria_estado_registro (resultado) VALUES (400);
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "tipo"}');
  END IF;
  v_tipo := p_corpo->>'tipo';
  v_ref := btrim(COALESCE(p_corpo->>'ref', ''));
  IF jsonb_typeof(p_corpo->'ref') IS DISTINCT FROM 'string' OR v_ref = '' OR length(v_ref) > 100 THEN
    INSERT INTO maria_estado_registro (tipo, resultado) VALUES (v_tipo, 400);
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ref"}');
  END IF;
  -- A mesma clínica ou o mesmo lead: 1 a cada 10 segundos.
  IF EXISTS (SELECT 1 FROM maria_estado_registro WHERE ref_externa = v_ref AND chamado_em > now() - interval '10 seconds') THEN
    INSERT INTO maria_estado_registro (tipo, ref_externa, resultado) VALUES (v_tipo, v_ref, 429);
    RETURN jsonb_build_object('codigo', 429, 'corpo', '{"erro": "limite", "tente_depois_s": 10}'::jsonb);
  END IF;
  r := rx_maria_estado(v_tipo, v_ref);
  -- 404 igual para "não existe" e "não é seu" (Q-API-4). A resposta nunca passa de 1 KB.
  v_cod := CASE WHEN r IS NULL THEN 404 WHEN octet_length(r::text) > 1024 THEN 503 ELSE 200 END;
  INSERT INTO maria_estado_registro (tipo, ref_externa, resultado) VALUES (v_tipo, v_ref, v_cod);
  RETURN jsonb_build_object('codigo', v_cod, 'corpo', CASE v_cod WHEN 200 THEN r WHEN 404 THEN '{"erro": "desconhecido"}'::jsonb
                                                                 ELSE '{"erro": "indisponivel"}'::jsonb END);
END $$;
COMMENT ON FUNCTION rx_maria_estado_pedido(text, jsonb) IS 'A entrada da consulta do estado pela Maria (sql/225, DEC-410): confere a ligação (maria_estado), a chave de leitura (só o SHA-256), o limite (60 por minuto; 1 por código a cada 10 segundos) e o corpo (só tipo e ref), chama a rx_maria_estado e registra a chamada (sem a resposta). Devolve o código HTTP e o corpo. O workflow 49 chama.';
REVOKE EXECUTE ON FUNCTION rx_maria_estado_pedido(text, jsonb) FROM PUBLIC;

-- ============================================================ 6) a limpeza de todo dia (o 03)
-- Como o sql/218: a função é lida do banco e, depois da contagem do sql/182, entra a linha nova; na segunda vez, é pulada.
DO $$
DECLARE v_def text; v_n int;
  v_de constant text := 'GET DIAGNOSTICS v_maria = ROW_COUNT;';
  v_para constant text := 'GET DIAGNOSTICS v_maria = ROW_COUNT;' || E'\n'
    || '  -- sql/225 (DEC-410): o registro das consultas do estado pela Maria fica 90 dias.' || E'\n'
    || '  DELETE FROM maria_estado_registro WHERE chamado_em < now() - interval ''90 days'';';
BEGIN
  v_def := pg_get_functiondef('rx_limpeza_prazos()'::regprocedure);
  IF position('maria_estado_registro' IN v_def) > 0 THEN RETURN; END IF;
  v_n := (length(v_def) - length(replace(v_def, v_de, ''))) / length(v_de);
  IF v_n <> 1 THEN RAISE EXCEPTION 'sql/225: rx_limpeza_prazos tem o trecho % vezes (esperava 1); nada foi mudado', v_n; END IF;
  EXECUTE replace(v_def, v_de, v_para);
END $$;
COMMENT ON FUNCTION rx_limpeza_prazos() IS 'Prazos do sistema que o workflow 03 apaga todo dia: exclusões do titular (5 anos), pedidos de envio das conversas (12 meses), mini teste (90 dias), cadastro 5 anos depois do fim, cadastro parado há 12 meses (sql/121), chamados de "Precisam de você" (30 dias), as marcas dos leads (12 meses ou sem o lead, sql/124), o pedido do chat da Maria (a dúvida e o nome quando entregues ou em 30 dias, a linha em 6 meses, sql/125), o pedido do código de criar a conta (90 dias, sql/138), o que a integração de agenda guarda (rx_integracao_limpar, sql/167), o que a Maria fez com cada lead (90 dias, sql/182) e o registro das consultas do estado pela Maria (90 dias, sql/225). sql/059, 062, 065, 067, 107, 121, 124, 125, 138, 167, 182 e 225.';

-- A leitura do orquestrador (DEC-355): a tabela nova entra no que o rx_leitura lê.
SELECT rx_leitura_liberar();
