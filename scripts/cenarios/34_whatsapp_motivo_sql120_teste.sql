-- Teste do sql/120 (DEC-257): a rx_central_whatsapp_gravar preenche central_whatsapp.motivo a partir da marca precisa_ler
-- da vigia do 23 (estado_workflows, '23_conexao').
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as clínicas são inventadas.
-- Confere: fora do ar com a marca, motivo 'whatsapp'; fora do ar sem a marca, vazio; no ar com a marca (ainda não
-- zerada pela vigia), vazio; o motivo volta a vazio quando a clínica reconecta.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/34_whatsapp_motivo_sql120_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM central_whatsapp;
DELETE FROM estado_workflows WHERE workflow = '23_conexao' AND chave IN ('CLI-W01', 'CLI-W02', 'CLI-W03');
INSERT INTO estado_workflows (workflow, chave, valor) VALUES
  ('23_conexao', 'CLI-W01', '{"falhas": 1, "precisa_ler": true}'),
  ('23_conexao', 'CLI-W03', '{"falhas": 0, "precisa_ler": true}');
SELECT pg_temp.ok(rx_central_whatsapp_gravar('[{"cliente_id":"CLI-W01","estado":"close"},{"cliente_id":"CLI-W02","estado":"close"},{"cliente_id":"CLI-W03","estado":"open"}]') = 3, 'grava as 3 clínicas');
SELECT pg_temp.ok((SELECT motivo FROM central_whatsapp WHERE cliente_id = 'CLI-W01') = 'whatsapp', 'fora do ar com a marca precisa_ler: motivo whatsapp');
SELECT pg_temp.ok((SELECT motivo FROM central_whatsapp WHERE cliente_id = 'CLI-W02') = '', 'fora do ar sem a marca: motivo vazio');
SELECT pg_temp.ok((SELECT motivo FROM central_whatsapp WHERE cliente_id = 'CLI-W03') = '', 'no ar com a marca antiga: motivo vazio');
SELECT rx_central_whatsapp_gravar('[{"cliente_id":"CLI-W01","estado":"open"}]');
SELECT pg_temp.ok((SELECT motivo FROM central_whatsapp WHERE cliente_id = 'CLI-W01') = '', 'reconectou: o motivo volta a vazio');
ROLLBACK;
