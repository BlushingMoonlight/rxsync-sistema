-- Teste do sql/131 (DEC-275, AF-24): o Hoje da Central conta os avisos não lidos (o mesmo total da tela Avisos), e conta
-- zero com a tela Avisos desligada. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos
-- cenários serve). Tudo roda numa transação desfeita no fim; os avisos são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_avisos_sql131_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.n() RETURNS int LANGUAGE sql AS $$ SELECT (rx_central_tela_inicio()->'pendencias'->>'avisos_nao_lidos')::int $$;
DELETE FROM central_avisos;
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_avisos';
SELECT pg_temp.ok(pg_temp.n() = 0, 'sem aviso, zero');
INSERT INTO central_avisos (categoria, tipo, texto) VALUES ('sistema', 'chat_fora', 'Aviso inventado 1'), ('sistema', 'copia_banco', 'Aviso inventado 2');
INSERT INTO central_avisos (categoria, tipo, texto, lido_em) VALUES ('sistema', 'no_ar', 'Aviso inventado 3, já lido', now());
SELECT pg_temp.ok(pg_temp.n() = 2, 'dois não lidos contam 2 (o lido não conta)');
SELECT pg_temp.ok(pg_temp.n() = (SELECT count(*)::int FROM central_avisos WHERE lido_em IS NULL), 'o mesmo total dos avisos não lidos');
UPDATE central_config SET valor = 'NAO' WHERE chave = 'tela_avisos';
SELECT pg_temp.ok(pg_temp.n() = 0, 'com a tela Avisos desligada, zero');
SELECT pg_temp.ok(rx_central_tela_inicio()->'pendencias' ? 'leads_sem_resposta', 'os leads continuam no Hoje');
ROLLBACK;
