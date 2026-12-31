SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/155 · A medição do cadastro progressivo em Central › Crescimento (o CP-7, DEC-304; o plano
-- docs/planos/2026-12-05-cadastro-progressivo.md, seção 6), por coorte de semana.
-- O que é:
--   1) cadastro_marcos: a primeira vez que cada clínica passa por um marco, com a hora: a conta criada (`conta`), o
--      WhatsApp conectado (`whatsapp`: o go-live do 23, que só acontece com o WhatsApp conectado), o plano escolhido
--      (`plano`: o "Escolher o plano" do painel), o primeiro pagamento (`pago`) e a primeira resposta real da assistente
--      (`resposta`: a primeira mensagem enviada a um paciente depois do go-live, pela uso_mensagens). Sem dado pessoal:
--      só o código da clínica e a hora. Gravada por dois gatilhos (o cadastro e a uso_mensagens), só na primeira vez;
--      sai em 25 meses, como os indicadores da Central;
--   2) uma vez: os marcos de quem já existe, pelo que o cadastro guarda (a conta pela data_aceite; o WhatsApp e a
--      primeira resposta só com o dia, marcados como `aproximado`); o plano e o pagamento de antes ficam sem marco;
--   3) rx_central_cadastro_medicao(p_semanas): por semana (segunda a domingo, Brasília) em que a pessoa pediu o primeiro
--      código do e-mail (a conta_codigos, que guarda 90 dias, por isso no máximo 12 semanas): começou, conta criada,
--      WhatsApp conectado em 24 horas, primeira resposta em 7 dias, a mediana em horas da conta à primeira resposta,
--      plano escolhido, pagou, a mediana em dias até o pagamento, os códigos pedidos e usados, e os parados que
--      receberam a retomada (sql/153) e voltaram para criar a conta; e o resumo das 4 últimas semanas fechadas com as
--      metas da seção 6;
--   4) rx_central_tela_funil (cópia da do sql/124): o Crescimento de 30 dias leva também o `cadastro`.
-- O que não dá para medir ainda (fica para um PR com o 24): o QR mostrado e lido e o "Escolher o plano" aberto sem
-- concluir; e o tempo por campo do formulário (seria o Google Analytics, com o aceite dos cookies).
-- Quem usa: o 04 (a tela "funil", pela rx_central_tela_funil); os gatilhos, quem grava o cadastro e a uso_mensagens.
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE, ON CONFLICT DO NOTHING).
-- =====================================================================================================================

-- ============================================================ 1) os marcos
CREATE TABLE IF NOT EXISTS cadastro_marcos (
  cliente_id  text        NOT NULL,                       -- a clínica (o código, sem dado pessoal)
  marco       text        NOT NULL CHECK (marco IN ('conta', 'whatsapp', 'plano', 'pago', 'resposta')),  -- o marco
  em          timestamptz NOT NULL,                       -- a primeira vez que a clínica passou por ele
  aproximado  boolean     NOT NULL DEFAULT false,         -- sim nos marcos de antes do sql/155, que só têm o dia
  PRIMARY KEY (cliente_id, marco)
);
CREATE INDEX IF NOT EXISTS cadastro_marcos_em_ix ON cadastro_marcos (em);
COMMENT ON TABLE cadastro_marcos IS 'A primeira vez que cada clínica passa por um marco do cadastro progressivo (sql/155, DEC-304): conta, whatsapp (o go-live), plano, pago e resposta (a primeira mensagem enviada a um paciente depois do go-live). Para a medição em Central › Crescimento. Sem dado pessoal; sai em 25 meses.';
COMMENT ON COLUMN cadastro_marcos.cliente_id IS 'O código da clínica (cadastro.cliente_id).';
COMMENT ON COLUMN cadastro_marcos.marco IS 'conta (a conta criada, o aceite), whatsapp (o go-live do 23, com o WhatsApp conectado), plano (o plano escolhido no painel), pago (o primeiro pagamento, pelo Asaas ou combinado fora dele) ou resposta (a primeira resposta da assistente a um paciente depois do go-live).';
COMMENT ON COLUMN cadastro_marcos.em IS 'Quando foi a primeira vez (a hora do gatilho; nos marcos de antes do sql/155, o começo do dia).';
COMMENT ON COLUMN cadastro_marcos.aproximado IS 'Sim nos marcos gravados uma vez pelo sql/155 com o que o cadastro guardava (só o dia).';

-- O gatilho do cadastro: grava o marco na primeira vez que o campo dele fica preenchido (fora a clínica interna).
CREATE OR REPLACE FUNCTION rx_cadastro_marcos() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF upper(btrim(COALESCE(NEW.interna, ''))) = 'SIM' OR btrim(COALESCE(NEW.cliente_id, '')) = '' THEN RETURN NULL; END IF;
  IF btrim(COALESCE(NEW.data_aceite, '')) <> '' AND (TG_OP = 'INSERT' OR btrim(COALESCE(OLD.data_aceite, '')) = '') THEN
    INSERT INTO cadastro_marcos (cliente_id, marco, em) VALUES (NEW.cliente_id, 'conta', COALESCE(rx_lead_quando(NEW.data_aceite), now()))
      ON CONFLICT DO NOTHING;
    DELETE FROM cadastro_marcos WHERE em < now() - interval '25 months';   -- a limpeza, a cada conta nova
  END IF;
  IF btrim(COALESCE(NEW.data_golive, '')) <> '' AND (TG_OP = 'INSERT' OR btrim(COALESCE(OLD.data_golive, '')) = '') THEN
    INSERT INTO cadastro_marcos (cliente_id, marco, em) VALUES (NEW.cliente_id, 'whatsapp', now()) ON CONFLICT DO NOTHING;
  END IF;
  IF btrim(COALESCE(NEW.plano, '')) <> '' AND TG_OP = 'UPDATE' AND btrim(COALESCE(OLD.plano, '')) = '' THEN
    INSERT INTO cadastro_marcos (cliente_id, marco, em) VALUES (NEW.cliente_id, 'plano', now()) ON CONFLICT DO NOTHING;
  END IF;
  IF (btrim(COALESCE(NEW.asaas_ultimo_pagamento, '')) <> '' AND (TG_OP = 'INSERT' OR btrim(COALESCE(OLD.asaas_ultimo_pagamento, '')) = ''))
     OR (upper(btrim(COALESCE(NEW.pagamento_fora_asaas, ''))) = 'SIM' AND (TG_OP = 'INSERT' OR upper(btrim(COALESCE(OLD.pagamento_fora_asaas, ''))) <> 'SIM')) THEN
    INSERT INTO cadastro_marcos (cliente_id, marco, em) VALUES (NEW.cliente_id, 'pago', now()) ON CONFLICT DO NOTHING;
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_cadastro_marcos() IS 'O gatilho do cadastro que grava os marcos conta, whatsapp, plano e pago na primeira vez (sql/155, DEC-304).';
DROP TRIGGER IF EXISTS cadastro_marcos_gatilho ON cadastro;
CREATE TRIGGER cadastro_marcos_gatilho AFTER INSERT OR UPDATE OF data_aceite, data_golive, plano, asaas_ultimo_pagamento, pagamento_fora_asaas
  ON cadastro FOR EACH ROW EXECUTE FUNCTION rx_cadastro_marcos();

-- O gatilho da uso_mensagens: a primeira resposta real é a primeira mensagem enviada depois do go-live.
CREATE OR REPLACE FUNCTION rx_uso_marco_resposta() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(NEW.enviadas, 0) > 0
     AND EXISTS (SELECT 1 FROM cadastro_marcos m WHERE m.cliente_id = NEW.cliente_id AND m.marco = 'whatsapp')
     AND NOT EXISTS (SELECT 1 FROM cadastro_marcos m WHERE m.cliente_id = NEW.cliente_id AND m.marco = 'resposta') THEN
    INSERT INTO cadastro_marcos (cliente_id, marco, em) VALUES (NEW.cliente_id, 'resposta', now()) ON CONFLICT DO NOTHING;
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_uso_marco_resposta() IS 'O gatilho da uso_mensagens que grava o marco resposta (a primeira mensagem enviada depois do go-live; sql/155, DEC-304).';
DROP TRIGGER IF EXISTS uso_marco_resposta_gatilho ON uso_mensagens;
CREATE TRIGGER uso_marco_resposta_gatilho AFTER INSERT OR UPDATE OF enviadas ON uso_mensagens
  FOR EACH ROW EXECUTE FUNCTION rx_uso_marco_resposta();

-- ============================================================ 2) uma vez: os marcos de quem já existe
INSERT INTO cadastro_marcos (cliente_id, marco, em, aproximado)
SELECT c.cliente_id, 'conta', rx_lead_quando(c.data_aceite), length(btrim(c.data_aceite)) <= 10
  FROM cadastro c
 WHERE upper(btrim(COALESCE(c.interna, ''))) <> 'SIM' AND btrim(COALESCE(c.cliente_id, '')) <> '' AND rx_lead_quando(c.data_aceite) IS NOT NULL
ON CONFLICT DO NOTHING;
INSERT INTO cadastro_marcos (cliente_id, marco, em, aproximado)
SELECT c.cliente_id, 'whatsapp', rx_lead_quando(c.data_golive), true
  FROM cadastro c
 WHERE upper(btrim(COALESCE(c.interna, ''))) <> 'SIM' AND btrim(COALESCE(c.cliente_id, '')) <> '' AND rx_lead_quando(c.data_golive) IS NOT NULL
ON CONFLICT DO NOTHING;
INSERT INTO cadastro_marcos (cliente_id, marco, em, aproximado)
SELECT m.cliente_id, 'resposta', (min(u.dia::date)::timestamp AT TIME ZONE 'America/Sao_Paulo'), true
  FROM cadastro_marcos m JOIN uso_mensagens u ON u.cliente_id = m.cliente_id AND COALESCE(u.enviadas, 0) > 0
 WHERE m.marco = 'whatsapp' AND u.dia::date >= (m.em AT TIME ZONE 'America/Sao_Paulo')::date
 GROUP BY m.cliente_id
ON CONFLICT DO NOTHING;

-- ============================================================ 3) a medição por coorte de semana
CREATE OR REPLACE FUNCTION rx_central_cadastro_medicao(p_semanas int DEFAULT 12) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH comeco AS (   -- cada e-mail que pediu um código (fora quem já tinha conta), com o primeiro pedido e o cadastro
    SELECT k.email_hash, min(k.criado_em) AS em,
           (array_agg(NULLIF(k.cliente_id, '') ORDER BY (k.fim = 'usado') DESC, k.criado_em DESC))[1] AS cliente_id,
           bool_or(k.fim = 'usado') AS conta, count(*) AS codigos, count(*) FILTER (WHERE k.fim = 'usado') AS usados
      FROM conta_codigos k
     WHERE k.fim NOT IN ('ja_tem_conta', 'whatsapp_repetido')
     GROUP BY k.email_hash
  ), p AS (
    SELECT date_trunc('week', (c.em AT TIME ZONE 'America/Sao_Paulo'))::date AS semana, c.*,
           (SELECT m.em FROM cadastro_marcos m WHERE m.cliente_id = c.cliente_id AND m.marco = 'conta') AS m_conta,
           (SELECT m.em FROM cadastro_marcos m WHERE m.cliente_id = c.cliente_id AND m.marco = 'whatsapp') AS m_whatsapp,
           (SELECT m.em FROM cadastro_marcos m WHERE m.cliente_id = c.cliente_id AND m.marco = 'resposta') AS m_resposta,
           (SELECT m.em FROM cadastro_marcos m WHERE m.cliente_id = c.cliente_id AND m.marco = 'plano') AS m_plano,
           (SELECT m.em FROM cadastro_marcos m WHERE m.cliente_id = c.cliente_id AND m.marco = 'pago') AS m_pago,
           (SELECT min(r.criado_em) FROM retomada_envios r WHERE r.cliente_id = c.cliente_id AND r.fase = 'lead' AND r.resultado = 'enviado') AS m_retomada
      FROM comeco c
     WHERE c.em >= (date_trunc('week', (now() AT TIME ZONE 'America/Sao_Paulo')) - (GREATEST(p_semanas, 1) - 1) * interval '1 week') AT TIME ZONE 'America/Sao_Paulo'
  ), s AS (
    SELECT semana,
           count(*) AS comecaram,
           count(*) FILTER (WHERE conta) AS contas,
           count(*) FILTER (WHERE conta AND m_whatsapp IS NOT NULL AND m_whatsapp <= COALESCE(m_conta, em) + interval '24 hours') AS whatsapp_24h,
           count(*) FILTER (WHERE conta AND m_resposta IS NOT NULL AND m_resposta <= COALESCE(m_conta, em) + interval '7 days') AS resposta_7d,
           round((extract(epoch FROM percentile_cont(0.5) WITHIN GROUP (ORDER BY m_resposta - COALESCE(m_conta, em)) FILTER (WHERE conta AND m_resposta IS NOT NULL)) / 3600)::numeric, 1) AS mediana_resposta_h,
           count(*) FILTER (WHERE conta AND m_plano IS NOT NULL) AS plano,
           count(*) FILTER (WHERE conta AND m_pago IS NOT NULL) AS pagaram,
           round((extract(epoch FROM percentile_cont(0.5) WITHIN GROUP (ORDER BY m_pago - COALESCE(m_conta, em)) FILTER (WHERE conta AND m_pago IS NOT NULL)) / 86400)::numeric, 1) AS mediana_pago_dias,
           sum(codigos)::int AS codigos_pedidos, sum(usados)::int AS codigos_usados,
           count(*) FILTER (WHERE m_retomada IS NOT NULL) AS retomados,
           count(*) FILTER (WHERE m_retomada IS NOT NULL AND conta AND COALESCE(m_conta, em) > m_retomada) AS retomados_voltaram
      FROM p GROUP BY semana
  ), fechadas AS (   -- as 4 últimas semanas fechadas há pelo menos 7 dias (a primeira resposta tem 7 dias para acontecer)
    SELECT * FROM s WHERE semana + 14 <= (now() AT TIME ZONE 'America/Sao_Paulo')::date ORDER BY semana DESC LIMIT 4
  ), r AS (
    SELECT COALESCE(sum(comecaram), 0) AS comecaram, COALESCE(sum(contas), 0) AS contas, COALESCE(sum(whatsapp_24h), 0) AS whatsapp_24h,
           COALESCE(sum(resposta_7d), 0) AS resposta_7d, COALESCE(sum(pagaram), 0) AS pagaram, COALESCE(sum(retomados), 0) AS retomados,
           COALESCE(sum(retomados_voltaram), 0) AS retomados_voltaram, count(*) AS semanas, min(semana) AS de, max(semana) AS ate
      FROM fechadas
  )
  SELECT jsonb_build_object(
    'semanas', COALESCE((SELECT jsonb_agg(jsonb_build_object('semana', semana, 'comecaram', comecaram, 'contas', contas, 'whatsapp_24h', whatsapp_24h,
                 'resposta_7d', resposta_7d, 'mediana_resposta_h', mediana_resposta_h, 'plano', plano, 'pagaram', pagaram,
                 'mediana_pago_dias', mediana_pago_dias, 'codigos_pedidos', codigos_pedidos, 'codigos_usados', codigos_usados,
                 'retomados', retomados, 'retomados_voltaram', retomados_voltaram,
                 'fechada', semana + 14 <= (now() AT TIME ZONE 'America/Sao_Paulo')::date) ORDER BY semana DESC) FROM s), '[]'::jsonb),
    'resumo', (SELECT jsonb_build_object('semanas', r.semanas, 'de', r.de, 'ate', r.ate,
                 'indicadores', jsonb_build_array(
                   jsonb_build_object('id', 'conta', 'nome', 'Começou → conta criada', 'parte', r.contas, 'total', r.comecaram, 'meta', 60),
                   jsonb_build_object('id', 'whatsapp', 'nome', 'Conta → WhatsApp em 24 horas', 'parte', r.whatsapp_24h, 'total', r.contas, 'meta', 50),
                   jsonb_build_object('id', 'resposta', 'nome', 'Primeira resposta em 7 dias', 'parte', r.resposta_7d, 'total', r.contas, 'meta', 35),
                   jsonb_build_object('id', 'pago', 'nome', 'Conta → pagou', 'parte', r.pagaram, 'total', r.contas, 'meta', 6),
                   jsonb_build_object('id', 'retomada', 'nome', 'Parados que voltaram', 'parte', r.retomados_voltaram, 'total', r.retomados, 'meta', 10)),
                 'mediana_resposta_h', (SELECT round((extract(epoch FROM percentile_cont(0.5) WITHIN GROUP (ORDER BY p.m_resposta - COALESCE(p.m_conta, p.em))) / 3600)::numeric, 1)
                                          FROM p WHERE p.conta AND p.m_resposta IS NOT NULL AND p.semana BETWEEN r.de AND r.ate),
                 'meta_resposta_h', 24)
                 FROM r),
    'desde', (SELECT min(k.criado_em) FROM conta_codigos k));
$$;
COMMENT ON FUNCTION rx_central_cadastro_medicao(int) IS 'A medição do cadastro progressivo por coorte de semana (sql/155, DEC-304; o plano, seção 6): começou (o primeiro código pedido), conta, WhatsApp em 24 horas, primeira resposta em 7 dias, plano, pagou, os códigos e a retomada; e o resumo das 4 últimas semanas fechadas com as metas. Quem usa: rx_central_tela_funil.';

-- ============================================================ 4) o Crescimento de 30 dias com a medição
-- (cópia da versão valendo, do sql/124, com o `cadastro` a mais)
CREATE OR REPLACE FUNCTION rx_central_tela_funil()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  -- A medição dos leads (Q-LD-6): os que chegaram em 30 dias, os respondidos em 24 horas, a mediana até a primeira marca
  -- do Jean, os que viraram cliente e as origens. E a medição do cadastro progressivo por semana (sql/155, DEC-304).
  WITH l AS (
    SELECT x.*, (SELECT min(m.criado_em) FROM leads_marcas m WHERE m.fontes && x.refs AND m.desfeito_em IS NULL) AS resp
      FROM rx_leads() x WHERE x.primeiro > now() - interval '30 days'
  )
  SELECT rx_central_funil_dias(30) || jsonb_build_object('leads', jsonb_build_object(
    'total', (SELECT count(*) FROM l),
    'pedidos', (SELECT count(*) FROM l WHERE 'pedido' = ANY (l.fontes)),
    'testes', (SELECT count(*) FROM l WHERE 'teste' = ANY (l.fontes)),
    'cadastros', (SELECT count(*) FROM l WHERE 'cadastro' = ANY (l.fontes)),
    'respondidos_24h', (SELECT count(*) FROM l WHERE l.resp IS NOT NULL AND l.resp <= l.primeiro + interval '24 hours'),
    'mediana_min', (SELECT round(extract(epoch FROM percentile_cont(0.5) WITHIN GROUP (ORDER BY l.resp - l.primeiro)) / 60)::int FROM l WHERE l.resp IS NOT NULL),
    'clientes', (SELECT count(*) FROM l WHERE l.motivo = 'cliente'),
    'por_origem', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'leads', n) ORDER BY n DESC, o), '[]')
                     FROM (SELECT COALESCE(l.origem, 'direto') AS o, count(*) AS n FROM l GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 8) t)),
    'cadastro', rx_central_cadastro_medicao(12));
$$;
COMMENT ON FUNCTION rx_central_tela_funil() IS 'Crescimento, 30 dias: os números, o por dia, a medição dos leads (sql/124, DEC-264) e a do cadastro progressivo por semana (sql/155, DEC-304).';
