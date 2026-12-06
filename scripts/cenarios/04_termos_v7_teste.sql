-- Teste do sql/063 (DEC-150): a chave termos_v7 da Central, num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: ligar sem confirmação e com o nome errado é recusado; ligar com o nível 3 grava a data uma vez; desligar não
-- muda a data nem volta a v6; religar não muda a data; com a senha de mais de 12 horas, pede a senha de novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_termos_v7_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql

CREATE FUNCTION pg_temp.chave(p_valor text, p_conf text, p_nome text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central('ligar_chave', repeat('1', 64),
    jsonb_build_object('chave', 'termos_v7', 'valor', p_valor, 'confirmacao', p_conf, 'confirmacao_nome', p_nome), '10.0.0.1', 'iPad · Safari') -> 'resposta' $$;
CREATE FUNCTION pg_temp.data() RETURNS timestamptz LANGUAGE sql AS $$
  SELECT (valor->>'em')::timestamptz FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v7_ligada_em' $$;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

DELETE FROM estado_workflows WHERE workflow = 'termos';
UPDATE central_config SET valor = 'NAO' WHERE chave = 'termos_v7';
SELECT pg_temp.ok(rx_termos_vigente_v10()->>'versao' = '2026-10-v6', 'antes de ligar, a vigente é a v6');

-- 1) sem confirmação e com o nome errado: recusado, nada gravado
SELECT pg_temp.ok((pg_temp.chave('SIM', '', '')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar sem confirmar é recusado');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v6')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar com o nome errado é recusado');

-- 2) senha de mais de 12 horas: pede a senha de novo
UPDATE central_sessoes SET senha_em = now() - interval '13 hours';
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v7')->>'pedir_senha')::boolean IS TRUE AND pg_temp.data() IS NULL, 'senha velha: pede a senha de novo');
UPDATE central_sessoes SET senha_em = now();

-- 3) ligar com o nível 3: grava a data e a v7 vale
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'termos V7')->>'ok')::boolean AND pg_temp.data() IS NOT NULL, 'ligar com o nível 3 grava a data');
SELECT pg_temp.ok(rx_termos_vigente_v10()->>'versao' = '2026-10-v7' AND rx_termos_vigente_v10()->'aceitas_contrato' = '["2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10"]', 'depois de ligar, contrato novo só a v7 (e a v8, a v9 e a v10, que valem nos contratos novos desde o sql/083, o sql/105 e o sql/115)');
CREATE TEMP TABLE t_data AS SELECT pg_temp.data() AS em;

-- 4) desligar: a data fica e a v7 continua valendo
SELECT pg_temp.ok((pg_temp.chave('NAO', '', '')->>'ok')::boolean, 'desligar é aceito');
SELECT pg_temp.ok(pg_temp.data() = (SELECT em FROM t_data) AND rx_termos_vigente_v10()->>'versao' = '2026-10-v7', 'desligar não muda a data nem volta a v6');

-- 5) religar: a data não muda
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v7')->>'ok')::boolean AND pg_temp.data() = (SELECT em FROM t_data), 'religar não muda a data');

-- 6) os 30 dias de quem já é cliente
UPDATE estado_workflows SET valor = jsonb_build_object('em', now() - interval '10 days') WHERE workflow = 'termos' AND chave = 'v7_ligada_em';
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas' = '["2026-10-v6", "2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10"]', 'dia 10: quem já é cliente ainda pode estar na v6 (e quem contratou na v8, na v9 ou na v10 segue nelas, sql/105 e sql/115)');
UPDATE estado_workflows SET valor = jsonb_build_object('em', now() - interval '31 days') WHERE workflow = 'termos' AND chave = 'v7_ligada_em';
SELECT pg_temp.ok(rx_termos_vigente_v10()->'aceitas' = '["2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10"]', 'dia 31: só a v7 (e a v8, a v9 e a v10 de quem contratou nelas, sql/105 e sql/115)');

DO $$ BEGIN RAISE NOTICE 'sql/063: conferências ok'; END $$;
ROLLBACK;
