-- Teste do sql/235 (DEC-426): Central › Avisos, o "Lido" de um aviso em "Pede ação" (aviso_lido). Marca só aquele aviso
-- como lido, sem apagar (vai para o Histórico); o "Desfazer" volta para "Pede ação" só o que foi lido há até 15 minutos;
-- sem a sessão da Central, nada muda. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos
-- cenários serve). Tudo roda numa transação desfeita no fim; as clínicas e os textos são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_aviso_lido_sql235_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
-- a sessão de teste da Central (repeat('1', 64)) vem do 04_central_dados.sql
CREATE FUNCTION pg_temp.lido(p jsonb) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_central_aviso_lido(repeat('1', 64), p) -> 'resposta' $$;
CREATE FUNCTION pg_temp.ver() RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_central_extra('avisos_ver', repeat('1', 64), '{}', '', '') -> 'resposta' $$;
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_avisos';
DELETE FROM central_avisos;
SELECT rx_central_aviso_gravar('alertas', 'aviso_equipe_nao_chegou', 'CLI-901', 'Aviso inventado A', '');
SELECT rx_central_aviso_gravar('suporte', 'ajuda_agenda', 'CLI-902', 'Aviso inventado B', '');
CREATE TEMP TABLE ids AS SELECT (SELECT id FROM central_avisos WHERE texto = 'Aviso inventado A') AS a, (SELECT id FROM central_avisos WHERE texto = 'Aviso inventado B') AS b;

-- 1) o "Lido" de um aviso
SELECT pg_temp.ok((pg_temp.lido(jsonb_build_object('id', (SELECT a FROM ids)::text)) ->> 'ok')::boolean, 'Lido: ok');
SELECT pg_temp.ok((SELECT lido_em IS NOT NULL FROM central_avisos WHERE id = (SELECT a FROM ids)), 'Lido: o aviso fica lido');
SELECT pg_temp.ok((SELECT lido_em IS NULL FROM central_avisos WHERE id = (SELECT b FROM ids)), 'Lido: o outro aviso continua em "Pede ação"');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos) = 2, 'Lido: nada é apagado');
SELECT pg_temp.ok((pg_temp.ver() ->> 'total_nao_lidos')::int = 1, 'Lido: sai da conta do que pede ação');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(pg_temp.ver() -> 'avisos') x WHERE x ->> 'texto' = 'Aviso inventado A'), 'Lido: sai da lista de "Pede ação"');
SELECT pg_temp.ok(pg_temp.lido(jsonb_build_object('id', (SELECT a FROM ids)::text)) ->> 'mensagem' = 'Este aviso já estava lido.', 'Lido de novo: avisa, sem erro');
SELECT pg_temp.ok(pg_temp.lido('{"id": "999999999"}') ->> 'mensagem' = 'Aviso não encontrado.', 'aviso que não existe');
SELECT pg_temp.ok(NOT (pg_temp.lido('{"id": "1 OR 1=1"}') ->> 'ok')::boolean AND (SELECT lido_em IS NULL FROM central_avisos WHERE id = (SELECT b FROM ids)), 'id com letra não marca nada');
SELECT pg_temp.ok(NOT (pg_temp.lido('{}') ->> 'ok')::boolean AND (SELECT lido_em IS NULL FROM central_avisos WHERE id = (SELECT b FROM ids)), 'sem id não marca todos');

-- 2) o "Desfazer"
SELECT pg_temp.ok((pg_temp.lido(jsonb_build_object('id', (SELECT a FROM ids)::text, 'desfazer', true)) ->> 'ok')::boolean, 'Desfazer: ok');
SELECT pg_temp.ok((SELECT lido_em IS NULL FROM central_avisos WHERE id = (SELECT a FROM ids)), 'Desfazer: volta para "Pede ação"');
UPDATE central_avisos SET lido_em = now() - interval '20 minutes' WHERE id = (SELECT a FROM ids);
SELECT pg_temp.ok(NOT (pg_temp.lido(jsonb_build_object('id', (SELECT a FROM ids)::text, 'desfazer', true)) ->> 'ok')::boolean
  AND (SELECT lido_em IS NOT NULL FROM central_avisos WHERE id = (SELECT a FROM ids)), 'Desfazer: o lido há mais de 15 minutos fica no Histórico');

-- 3) sem a sessão da Central
SELECT pg_temp.ok((rx_central_aviso_lido(repeat('2', 64), jsonb_build_object('id', (SELECT b FROM ids)::text)) -> 'resposta' ->> 'sair')::boolean
  AND (SELECT lido_em IS NULL FROM central_avisos WHERE id = (SELECT b FROM ids)), 'sem sessão: pede para entrar e nada muda');
ROLLBACK;
