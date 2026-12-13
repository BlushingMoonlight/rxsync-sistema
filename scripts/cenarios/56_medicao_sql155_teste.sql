-- Teste do sql/155 (a medição do cadastro progressivo em Central › Crescimento, o CP-7, DEC-304). Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no
-- fim; os dados são inventados.
-- Confere: os gatilhos gravam cada marco só na primeira vez (a conta, o WhatsApp, o plano, o pagamento e a primeira
-- resposta depois do go-live), nunca da clínica interna; a coorte é a semana do primeiro código pedido (fora quem já
-- tinha conta); começou, conta, WhatsApp em 24 horas, resposta em 7 dias, a mediana, plano, pagou, os códigos e os
-- parados que voltaram depois da retomada; o resumo só com as semanas fechadas; e o Crescimento leva o `cadastro`.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/56_medicao_sql155_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.marco(p_cli text, p_marco text) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT em FROM cadastro_marcos WHERE cliente_id = p_cli AND marco = p_marco $$;
DELETE FROM conta_codigos; DELETE FROM cadastro_marcos; DELETE FROM retomada_envios;

-- 1) Os gatilhos.
INSERT INTO cadastro (cliente_id, email, status, ativo, data_aceite, plano, interna)
VALUES ('CLI-T155-G', 'g@clinica-t155.test', 'Em teste', 'SIM', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'), '', ''),
       ('CLI-T155-I', 'i@clinica-t155.test', 'Em teste', 'SIM', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'), '', 'SIM');
SELECT pg_temp.ok(pg_temp.marco('CLI-T155-G', 'conta') IS NOT NULL, 'a conta criada grava o marco conta');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM cadastro_marcos WHERE cliente_id = 'CLI-T155-I'), 'a clínica interna não grava marco');
INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas) VALUES ('CLI-T155-G', current_date, 1, 1);
SELECT pg_temp.ok(pg_temp.marco('CLI-T155-G', 'resposta') IS NULL, 'mensagem antes do go-live (o teste) não conta como primeira resposta');
UPDATE cadastro SET data_golive = to_char(current_date, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T155-G';
SELECT pg_temp.ok(pg_temp.marco('CLI-T155-G', 'whatsapp') IS NOT NULL, 'o go-live grava o marco whatsapp');
UPDATE uso_mensagens SET enviadas = 2 WHERE cliente_id = 'CLI-T155-G' AND dia = current_date;
SELECT pg_temp.ok(pg_temp.marco('CLI-T155-G', 'resposta') IS NOT NULL, 'a mensagem enviada depois do go-live grava a primeira resposta');
UPDATE cadastro SET plano = 'Essencial' WHERE cliente_id = 'CLI-T155-G';
UPDATE cadastro SET asaas_ultimo_pagamento = to_char(current_date, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T155-G';
SELECT pg_temp.ok(pg_temp.marco('CLI-T155-G', 'plano') IS NOT NULL AND pg_temp.marco('CLI-T155-G', 'pago') IS NOT NULL, 'o plano escolhido e o primeiro pagamento gravam os marcos');
UPDATE cadastro_marcos SET em = '2026-01-01' WHERE cliente_id = 'CLI-T155-G' AND marco = 'pago';
UPDATE cadastro SET asaas_ultimo_pagamento = '' WHERE cliente_id = 'CLI-T155-G';
UPDATE cadastro SET asaas_ultimo_pagamento = to_char(current_date, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T155-G';
SELECT pg_temp.ok(pg_temp.marco('CLI-T155-G', 'pago') = '2026-01-01', 'o marco fica com a primeira vez');
DELETE FROM cadastro_marcos;

-- 2) A coorte de uma semana fechada (3 semanas atrás, quarta-feira 10h): 5 começaram (A a E) e 1 já tinha conta (X, fora).
CREATE TEMP TABLE sem AS SELECT ((date_trunc('week', now() AT TIME ZONE 'America/Sao_Paulo') - interval '3 weeks' + interval '2 days 10 hours') AT TIME ZONE 'America/Sao_Paulo') AS t;
INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, fim)
SELECT h, c, 'x', (SELECT t FROM sem) + d, (SELECT t FROM sem) + d + interval '15 minutes', f FROM (VALUES
  ('ha', 'CLI-T155-A', interval '0', 'trocado'), ('ha', 'CLI-T155-A', interval '5 minutes', 'usado'),
  ('hb', 'CLI-T155-B', interval '1 hour', 'usado'), ('hc', 'CLI-T155-C', interval '2 hours', 'usado'),
  ('hd', 'CLI-T155-D', interval '3 hours', 'nao_enviado'), ('he', 'CLI-T155-E', interval '4 hours', ''),
  ('hx', '', interval '5 hours', 'ja_tem_conta')) v(h, c, d, f);
-- A: conta, WhatsApp em 3 horas, resposta em 10 horas, plano e pagou no 7º dia. B: conta, WhatsApp em 2 dias, resposta no
-- 5º dia. C: conta, nada mais. E: lead, recebeu a retomada e não voltou. D: recebeu a retomada e voltou (outra conta
-- criada depois, em outra semana não conta aqui).
INSERT INTO cadastro_marcos (cliente_id, marco, em) SELECT c, m, (SELECT t FROM sem) + d FROM (VALUES
  ('CLI-T155-A', 'conta', interval '10 minutes'), ('CLI-T155-A', 'whatsapp', interval '3 hours'), ('CLI-T155-A', 'resposta', interval '10 hours'),
  ('CLI-T155-A', 'plano', interval '6 days'), ('CLI-T155-A', 'pago', interval '7 days'),
  ('CLI-T155-B', 'conta', interval '1 hour'), ('CLI-T155-B', 'whatsapp', interval '2 days'), ('CLI-T155-B', 'resposta', interval '5 days'),
  ('CLI-T155-C', 'conta', interval '2 hours')) v(c, m, d);
INSERT INTO retomada_envios (cliente_id, fase, n, etapa, antigo, resultado, criado_em)
SELECT c, 'lead', 1, 'conta', false, 'enviado', (SELECT t FROM sem) + d FROM (VALUES ('CLI-T155-E', interval '5 hours'), ('CLI-T155-B', interval '30 minutes')) v(c, d);
-- Uma semana aberta (esta): 1 começou, sem conta.
INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, fim) VALUES ('hn', 'CLI-T155-N', 'x', now(), now() + interval '15 minutes', '');

CREATE TEMP TABLE m AS SELECT rx_central_cadastro_medicao(12) AS j;
CREATE TEMP TABLE w AS SELECT x FROM m, jsonb_array_elements(m.j->'semanas') x WHERE (x->>'semana')::date = (date_trunc('week', now() AT TIME ZONE 'America/Sao_Paulo') - interval '3 weeks')::date;
SELECT pg_temp.ok((SELECT (x->>'comecaram')::int = 5 AND (x->>'contas')::int = 3 FROM w), 'começaram 5 (quem já tinha conta fica fora), 3 contas');
SELECT pg_temp.ok((SELECT (x->>'whatsapp_24h')::int = 1 AND (x->>'resposta_7d')::int = 2 FROM w), 'WhatsApp em 24 horas: 1; resposta em 7 dias: 2');
SELECT pg_temp.ok((SELECT (x->>'mediana_resposta_h')::numeric = 64.4 FROM w), 'a mediana da conta à primeira resposta, em horas (9h50 e 119h)');
SELECT pg_temp.ok((SELECT (x->>'plano')::int = 1 AND (x->>'pagaram')::int = 1 AND (x->>'mediana_pago_dias')::numeric = 7.0 FROM w), 'plano 1, pagou 1, no 7º dia');
SELECT pg_temp.ok((SELECT (x->>'codigos_pedidos')::int = 6 AND (x->>'codigos_usados')::int = 3 FROM w), 'os códigos pedidos e usados');
SELECT pg_temp.ok((SELECT (x->>'retomados')::int = 2 AND (x->>'retomados_voltaram')::int = 1 AND (x->>'fechada')::boolean FROM w), 'a retomada: 2 receberam, 1 voltou e criou a conta; a semana está fechada');
SELECT pg_temp.ok((SELECT jsonb_array_length(j->'semanas') = 2 FROM m) AND (SELECT NOT (x->>'fechada')::boolean FROM m, jsonb_array_elements(m.j->'semanas') x WHERE (x->>'comecaram')::int = 1),
  'a semana desta, aberta, aparece e fica marcada como aberta');
SELECT pg_temp.ok((SELECT (j->'resumo'->>'semanas')::int = 1 AND (j->'resumo'->'indicadores'->0->>'parte')::int = 3 AND (j->'resumo'->'indicadores'->0->>'total')::int = 5
                     AND (j->'resumo'->'indicadores'->0->>'meta')::int = 60 FROM m), 'o resumo só com as semanas fechadas, com a meta');
SELECT pg_temp.ok((SELECT (j->'resumo'->>'mediana_resposta_h')::numeric = 64.4 FROM m), 'a mediana do resumo');
SELECT pg_temp.ok(rx_central_tela_funil() ? 'cadastro' AND rx_central_tela_funil() ? 'leads', 'o Crescimento leva a medição junto dos leads');
ROLLBACK;
