-- Teste do sql/105 (DEC-219): os Termos v9 e a chave termos_v9 da Central, num banco LOCAL com instalacao/, sql/historico/ e
-- sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere:
--   1) com as chaves desligadas, a v9 vale nos contratos novos, e quem contratou na v8 ou na v9 cria a senha do painel e
--      não fica pendente nem ganha o aceite tácito de uma versão mais velha (o conserto; sem o sql/105, falha);
--   2) ligar a termos_v9 sem confirmar, com o nome errado ou com a senha velha é recusado; com o nível 3 grava a data uma
--      vez; desligar e religar não mudam a data;
--   3) os 30 dias de quem já é cliente e, depois deles, só a v9.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_termos_v9_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- Ponto de partida: a v7 ligada há 31 dias (a vigente de quem já é cliente) e as chaves da v8 e da v9 desligadas.
DELETE FROM estado_workflows WHERE workflow = 'termos';
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v7_ligada_em', jsonb_build_object('em', now() - interval '31 days'));
UPDATE central_config SET valor = 'NAO' WHERE chave IN ('termos_v8', 'termos_v9');
DELETE FROM aceites_documentos WHERE cliente_id IN ('CLI-T9-V8', 'CLI-T9-V9', 'CLI-T9-V7');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent) VALUES
  ('CLI-T9-V8', 'termos', '2026-11-v8', 'contratacao', '10.0.0.1', 'teste'),
  ('CLI-T9-V9', 'termos', '2026-11-v9', 'contratacao', '10.0.0.1', 'teste'),
  ('CLI-T9-V7', 'termos', '2026-10-v7', 'contratacao', '10.0.0.1', 'teste');

-- 1) chaves desligadas
SELECT pg_temp.ok(rx_termos_vigente_v10()->>'versao' = '2026-10-v7', 'com as chaves desligadas, quem já é cliente segue na v7');
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas_contrato' ? '2026-11-v9', 'a v9 vale nos contratos novos desde já');
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas' @> '["2026-11-v8", "2026-11-v9"]', 'a senha do painel aceita a v8 e a v9 de quem contratou nelas');
SELECT pg_temp.ok((rx_painel_termos('CLI-T9-V9', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE, 'quem contratou na v9 não fica pendente nem ganha o aceite tácito da v7: sem pendência');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-T9-V9' AND versao = '2026-10-v7'), 'quem contratou na v9 não fica pendente nem ganha o aceite tácito da v7: sem o aceite tácito da v7');
SELECT pg_temp.ok((rx_painel_termos('CLI-T9-V8', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE, 'quem contratou na v8 também não: sem pendência');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-T9-V8' AND versao = '2026-10-v7'), 'quem contratou na v8 também não: sem o aceite tácito da v7');
SELECT pg_temp.ok((rx_painel_termos('CLI-T9-V7', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE, 'quem está na v7 segue sem pendência');

-- 2) a chave
CREATE FUNCTION pg_temp.chave(p_valor text, p_conf text, p_nome text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_termos_v9('ligar_chave', repeat('1', 64),
    jsonb_build_object('chave', 'termos_v9', 'valor', p_valor, 'confirmacao', p_conf, 'confirmacao_nome', p_nome), '10.0.0.1', 'iPad · Safari') -> 'resposta' $$;
CREATE FUNCTION pg_temp.data() RETURNS timestamptz LANGUAGE sql AS $$
  SELECT (valor->>'em')::timestamptz FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v9_ligada_em' $$;
SELECT pg_temp.ok((pg_temp.chave('SIM', '', '')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar sem confirmar é recusado');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v8')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar com o nome errado é recusado');
UPDATE central_sessoes SET senha_em = now() - interval '13 hours';
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v9')->>'pedir_senha')::boolean IS TRUE AND pg_temp.data() IS NULL, 'senha velha: pede a senha de novo');
UPDATE central_sessoes SET senha_em = now();
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'termos V9')->>'ok')::boolean AND pg_temp.data() IS NOT NULL, 'ligar com o nível 3 grava a data');
SELECT pg_temp.ok(rx_termos_vigente_v10()->>'versao' = '2026-11-v9' AND rx_termos_vigente_v10()->'aceitas_contrato' = '["2026-11-v9", "2026-12-v10"]', 'depois de ligar, a v9 vale e o contrato novo só aceita a v9 (e a v10, que vale nos contratos novos desde o sql/115)');
CREATE TEMP TABLE t_data AS SELECT pg_temp.data() AS em;
SELECT pg_temp.ok((pg_temp.chave('NAO', '', '')->>'ok')::boolean AND pg_temp.data() = (SELECT em FROM t_data) AND rx_termos_vigente_v10()->>'versao' = '2026-11-v9', 'desligar não muda a data nem volta a versão anterior');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v9')->>'ok')::boolean AND pg_temp.data() = (SELECT em FROM t_data), 'religar não muda a data');
SELECT pg_temp.ok((rx_central_termos_v9('ligar_chave', repeat('1', 64), '{"chave": "termos_v8", "valor": "SIM"}', '', '')->'resposta'->>'ok')::boolean IS FALSE, 'só a termos_v9 passa por aqui');

-- 3) os 30 dias de quem já é cliente
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas' @> '["2026-10-v7", "2026-11-v8", "2026-11-v9"]', 'nos 30 dias, quem já é cliente pode estar na v7, na v8 ou na v9');
SELECT pg_temp.ok((rx_painel_termos('CLI-T9-V7', '10.0.0.1', 'teste')->>'pendente')::boolean IS TRUE, 'nos 30 dias, quem está na v7 vê a faixa dos Termos v9');
UPDATE estado_workflows SET valor = jsonb_build_object('em', now() - interval '31 days') WHERE workflow = 'termos' AND chave = 'v9_ligada_em';
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas' = '["2026-11-v9", "2026-12-v10"]', 'dia 31: só a v9 (e a v10 de quem contratou nela, sql/115)');
SELECT pg_temp.ok((rx_painel_termos('CLI-T9-V7', '10.0.0.1', 'teste')->>'tacito')::boolean IS TRUE, 'dia 31: quem está na v7 passa à v9 pelo uso');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-T9-V7' AND versao = '2026-11-v9' AND contexto = 'uso_apos_vigencia'), 'dia 31: o aceite tácito gravado é o da v9');

DO $$ BEGIN RAISE NOTICE 'sql/105: conferências ok'; END $$;
ROLLBACK;
