-- Teste do sql/224 (DEC-407): os Leads da Central com o funil inteiro, do lead ao teste e à contratação.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, as clínicas, os telefones e os e-mails são inventados.
-- Confere: o lead sem clínica fica em Sem resposta; a clínica que aceitou os Termos e está no teste em curso vai a Em
-- teste com a situação da Central, com ou sem lead antes (antes sumia ou ia a Encerrados); a contratada vai a
-- Contratou; o teste encerrado e a cancelada vão a Encerrados com o motivo; a clínica interna, a marcada como teste e o
-- lead ligado só a elas ficam fora de tudo (também do número do Hoje); as contagens; o lead aberto leva a etapa.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/72_leads_funil_sql224_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_leads(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
DELETE FROM uso_mensagens; DELETE FROM cadastro;
CREATE FUNCTION pg_temp.ac(p interval) RETURNS text LANGUAGE sql AS $$ SELECT to_char(now() AT TIME ZONE 'America/Sao_Paulo' - p, 'YYYY-MM-DD HH24:MI:SS') $$;

-- O lead sem clínica (só o pedido).
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa L', 'Clínica L', 'l@exemplo.com.br', '48900002240', now() - interval '2 hours');
-- O lead que virou clínica e está no teste (o pedido antes, o mesmo e-mail).
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa T', 'Clínica T', 't@exemplo.com.br', '48900002241', now() - interval '5 days');
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite, trial_fim) VALUES
  ('CLI-T224', 'Clínica T', 'Pessoa T', 't@exemplo.com.br', '48900002241', 'Ativo', 'teste', 'SIM', '', pg_temp.ac('3 days'), '2026-12-30'),
  -- a clínica que foi direto ao aceite, sem lead, no teste (o caso que sumia)
  ('CLI-D224', 'Clínica D', 'Pessoa D', 'd@exemplo.com.br', '48900002242', 'Em teste', 'teste', 'NAO', '', pg_temp.ac('1 day'), ''),
  ('CLI-P224', 'Clínica P', 'Pessoa P', 'p@exemplo.com.br', '48900002243', 'Ativo', 'contratado', 'SIM', '', pg_temp.ac('40 days'), ''),
  ('CLI-F224', 'Clínica F', 'Pessoa F', 'f@exemplo.com.br', '48900002244', 'Teste encerrado', 'teste', 'NAO', '', pg_temp.ac('20 days'), ''),
  ('CLI-C224', 'Clínica C', 'Pessoa C', 'c@exemplo.com.br', '48900002245', 'Cancelado', 'contratado', 'NAO', '', pg_temp.ac('90 days'), ''),
  -- a interna e a marcada como teste, com um pedido do mesmo telefone da interna
  ('CLI-000', 'RXSync', 'Equipe', 'i@exemplo.com.br', '48900002246', 'Ativo', 'contratado', 'SIM', '', pg_temp.ac('200 days'), ''),
  ('CLI-X224', 'Clínica X', 'Pessoa X', 'x@exemplo.com.br', '48900002247', 'Em teste', 'teste', 'SIM', 'SIM', pg_temp.ac('2 days'), '');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Equipe', 'RXSync', 'outro@exemplo.com.br', '48900002246', now() - interval '1 hour');

CREATE TEMP TABLE f AS SELECT * FROM rx_leads_funil();
SELECT pg_temp.ok((SELECT etapa = 'sem_resposta' AND cliente_id IS NULL FROM f WHERE nome = 'Pessoa L'), 'o lead sem clínica fica em Sem resposta');
SELECT pg_temp.ok((SELECT etapa = 'teste' AND situacao = 'Em teste até 30/12/2026' AND fontes = ARRAY['pedido'] FROM f WHERE cliente_id = 'CLI-T224'),
                  'o lead que virou clínica no teste: Em teste, com a situação da Central (antes ia a Encerrados)');
SELECT pg_temp.ok((SELECT etapa = 'teste' AND lead = 'c-CLI-D224' AND fontes = '{}' AND clinica = 'Clínica D' FROM f WHERE cliente_id = 'CLI-D224'),
                  'a clínica que foi direto ao aceite: Em teste (antes sumia dos Leads)');
SELECT pg_temp.ok((SELECT etapa = 'contratou' AND situacao = 'Ativo' FROM f WHERE cliente_id = 'CLI-P224'), 'a contratada: Contratou');
SELECT pg_temp.ok((SELECT etapa = 'encerrado' AND motivo = 'teste_encerrado' FROM f WHERE cliente_id = 'CLI-F224'), 'o teste encerrado: Encerrados');
SELECT pg_temp.ok((SELECT etapa = 'encerrado' AND motivo = 'cancelou' FROM f WHERE cliente_id = 'CLI-C224'), 'a cancelada: Encerrados');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM f WHERE cliente_id IN ('CLI-000', 'CLI-X224') OR telefone = '48900002246'),
                  'a interna, a marcada como teste e o lead ligado só a elas ficam fora');
SELECT pg_temp.ok((SELECT count(*) FROM f) = 6, 'seis no funil, cada um numa etapa só');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_leads() WHERE telefone = '48900002246'), 'o lead da interna sai também da rx_leads (o número do Hoje)');

-- A Central.
SELECT pg_temp.ok((SELECT r->'dados'->'contagem' = '{"sem_resposta": 1, "sem_resposta_24h": 0, "conversa": 0, "teste": 2, "contratou": 1, "encerrados": 2}'::jsonb
                     FROM pg_temp.c('leads', '{}') r), 'as contagens das cinco etapas');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'leads') = 2 AND r->'dados'->>'visao' = 'teste'
                          AND (SELECT bool_and(x->>'etapa' = 'teste' AND x->>'situacao' LIKE 'Em teste%') FROM jsonb_array_elements(r->'dados'->'leads') x)
                     FROM pg_temp.c('leads', '{"visao": "teste"}') r), 'a etapa Em teste lista as duas, com a situação');
SELECT pg_temp.ok((SELECT r->'dados'->'leads'->0->>'cliente_id' = 'CLI-P224' FROM pg_temp.c('leads', '{"visao": "contratou"}') r), 'a etapa Contratou');
SELECT pg_temp.ok((SELECT r->'dados'->>'visao' = 'sem_resposta' FROM pg_temp.c('leads', '{"visao": "outra"}') r), 'visão desconhecida volta a Sem resposta');
SELECT pg_temp.ok((SELECT r->'dados'->>'etapa' = 'teste' AND r->'dados'->>'cliente_id' = 'CLI-T224'
                     FROM pg_temp.c('lead', jsonb_build_object('id', (SELECT lead FROM f WHERE cliente_id = 'CLI-T224'))) r), 'o lead aberto leva a etapa');
ROLLBACK;
