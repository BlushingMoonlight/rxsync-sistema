-- Teste do sql/115 (DEC-237): os Termos v10 e a chave termos_v10 da Central, num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere:
--   1) com as chaves desligadas, a v10 vale nos contratos novos, e quem contratou na v9 ou na v10 cria a senha do painel
--      e não fica pendente nem ganha o aceite tácito de uma versão mais velha;
--   2) ligar a termos_v10 sem confirmar, com o nome errado ou com a senha velha é recusado; com o nível 3 grava a data
--      uma vez; desligar e religar não mudam a data;
--   3) os 30 dias de quem já é cliente (em qualquer versão anterior, sem ligar a termos_v9) e, depois deles, só a v10;
--   4) ligada a termos_v9 antes, a v10 também passa por cima.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_termos_v10_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- Ponto de partida: a v7 ligada há 31 dias (a vigente de quem já é cliente) e as chaves da v8, da v9 e da v10 desligadas.
DELETE FROM estado_workflows WHERE workflow = 'termos';
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v7_ligada_em', jsonb_build_object('em', now() - interval '31 days'));
UPDATE central_config SET valor = 'NAO' WHERE chave IN ('termos_v8', 'termos_v9', 'termos_v10');
DELETE FROM aceites_documentos WHERE cliente_id IN ('CLI-T10-V9', 'CLI-T10-V10', 'CLI-T10-V7');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent) VALUES
  ('CLI-T10-V9', 'termos', '2026-11-v9', 'contratacao', '10.0.0.1', 'teste'),
  ('CLI-T10-V10', 'termos', '2026-12-v10', 'contratacao', '10.0.0.1', 'teste'),
  ('CLI-T10-V7', 'termos', '2026-10-v7', 'contratacao', '10.0.0.1', 'teste');

-- 1) chaves desligadas
SELECT pg_temp.ok((SELECT valor FROM central_config WHERE chave = 'termos_v10') = 'NAO', 'a chave termos_v10 existe e começa desligada');
SELECT pg_temp.ok(rx_termos_vigente_v10()->>'versao' = '2026-10-v7', 'com as chaves desligadas, quem já é cliente segue na v7');
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas_contrato' = '["2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10"]', 'a v10 vale nos contratos novos desde já (e as que já valiam)');
SELECT pg_temp.ok(rx_termos_vigente_v10()->'novas' = '["2026-11-v8", "2026-11-v9", "2026-12-v10"]', 'a v10 entra nas novas');
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas' @> '["2026-11-v9", "2026-12-v10"]', 'a senha do painel aceita a v9 e a v10 de quem contratou nelas');
SELECT pg_temp.ok((rx_painel_termos('CLI-T10-V10', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE, 'quem contratou na v10 não fica pendente');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-T10-V10' AND versao = '2026-10-v7'), 'quem contratou na v10 não ganha o aceite tácito da v7');
SELECT pg_temp.ok((rx_painel_termos('CLI-T10-V9', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE, 'quem contratou na v9 também não fica pendente');

-- 2) a chave
CREATE FUNCTION pg_temp.chave(p_valor text, p_conf text, p_nome text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_termos_v10('ligar_chave', repeat('1', 64),
    jsonb_build_object('chave', 'termos_v10', 'valor', p_valor, 'confirmacao', p_conf, 'confirmacao_nome', p_nome), '10.0.0.1', 'iPad · Safari') -> 'resposta' $$;
CREATE FUNCTION pg_temp.data() RETURNS timestamptz LANGUAGE sql AS $$
  SELECT (valor->>'em')::timestamptz FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v10_ligada_em' $$;
SELECT pg_temp.ok((pg_temp.chave('SIM', '', '')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar sem confirmar é recusado');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v9')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar com o nome errado é recusado');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v1')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar com o nome pela metade é recusado');
UPDATE central_sessoes SET senha_em = now() - interval '13 hours';
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v10')->>'pedir_senha')::boolean IS TRUE AND pg_temp.data() IS NULL, 'senha velha: pede a senha de novo');
UPDATE central_sessoes SET senha_em = now();
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'termos V10')->>'ok')::boolean AND pg_temp.data() IS NOT NULL, 'ligar com o nível 3 grava a data');
SELECT pg_temp.ok(rx_termos_vigente_v10()->>'versao' = '2026-12-v10' AND rx_termos_vigente_v10()->'aceitas_contrato' = '["2026-12-v10"]', 'depois de ligar, a v10 vale e o contrato novo só aceita a v10');
SELECT pg_temp.ok(rx_termos_vigente_v10()->'recusadas_contrato' = '["2026-10-v6", "2026-10-v7", "2026-11-v8", "2026-11-v9"]', 'o contrato novo recusa da v6 à v9');
CREATE TEMP TABLE t_data AS SELECT pg_temp.data() AS em;
SELECT pg_temp.ok((pg_temp.chave('NAO', '', '')->>'ok')::boolean AND pg_temp.data() = (SELECT em FROM t_data) AND rx_termos_vigente_v10()->>'versao' = '2026-12-v10', 'desligar não muda a data nem volta a versão anterior');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v10')->>'ok')::boolean AND pg_temp.data() = (SELECT em FROM t_data), 'religar não muda a data');
SELECT pg_temp.ok((rx_central_termos_v10('ligar_chave', repeat('1', 64), '{"chave": "termos_v9", "valor": "SIM"}', '', '')->'resposta'->>'ok')::boolean IS FALSE, 'só a termos_v10 passa por aqui');

-- 3) os 30 dias de quem já é cliente (a termos_v9 nunca foi ligada)
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas' @> '["2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10"]', 'nos 30 dias, quem já é cliente pode estar na v7, na v8, na v9 ou na v10');
SELECT pg_temp.ok((rx_painel_termos('CLI-T10-V7', '10.0.0.1', 'teste')->>'pendente')::boolean IS TRUE, 'nos 30 dias, quem está na v7 vê a faixa dos Termos v10');
SELECT pg_temp.ok(rx_painel_termos('CLI-T10-V7', '10.0.0.1', 'teste')->>'link' = 'https://rxsync.com.br/termos/2026-12-v10.html', 'a faixa aponta para a página da v10');
UPDATE estado_workflows SET valor = jsonb_build_object('em', now() - interval '31 days') WHERE workflow = 'termos' AND chave = 'v10_ligada_em';
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas' = '["2026-12-v10"]', 'dia 31: só a v10');
SELECT pg_temp.ok((rx_painel_termos('CLI-T10-V7', '10.0.0.1', 'teste')->>'tacito')::boolean IS TRUE, 'dia 31: quem está na v7 passa à v10 pelo uso');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-T10-V7' AND versao = '2026-12-v10' AND contexto = 'uso_apos_vigencia'), 'dia 31: o aceite tácito gravado é o da v10');

-- 4) a termos_v9 ligada antes da v10 (o caminho de quem ligou as duas)
DELETE FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v10_ligada_em';
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v9_ligada_em', jsonb_build_object('em', now() - interval '40 days'));
SELECT pg_temp.ok(rx_termos_vigente_v10()->>'versao' = '2026-11-v9' AND rx_termos_vigente_v10()->'aceitas_contrato' = '["2026-11-v9", "2026-12-v10"]', 'só a v9 ligada: a v9 vale, e a v10 nos contratos novos');
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v10_ligada_em', jsonb_build_object('em', now()));
SELECT pg_temp.ok(rx_termos_vigente_v10()->>'versao' = '2026-12-v10' AND rx_termos_vigente_v10()->'aceitas' = '["2026-11-v9", "2026-12-v10"]', 'as duas ligadas: a v10 vale, com a v9 nos 30 dias');

DO $$ BEGIN RAISE NOTICE 'sql/115: conferências ok'; END $$;
ROLLBACK;
