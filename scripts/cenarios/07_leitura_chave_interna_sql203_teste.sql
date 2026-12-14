-- Teste do sql/203 (DEC-376, o Pacote C da #265): a coluna cadastro.token_autoedicao passa a chave_interna. Num banco
-- LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do
-- repositório. Tudo roda numa transação desfeita no fim (o usuário rx_leitura também); a clínica e a chave são inventadas.
-- Confere: o nome novo da coluna e do índice, nenhuma função com o nome antigo, a chave secreta pelo nome novo na leitura
-- do orquestrador (rx_leitura não lê a coluna nem a recebe na rx_leitura_clinica) e na IA da Central, e o sql/203 rodado
-- de novo sem erro e sem mudar a chave de ninguém.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/07_leitura_chave_interna_sql203_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.recusa(p_sql text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN false;
EXCEPTION WHEN insufficient_privilege OR read_only_sql_transaction THEN RETURN true; END $$;
GRANT EXECUTE ON FUNCTION pg_temp.ok(boolean, text), pg_temp.recusa(text) TO PUBLIC;

-- 1) O nome novo
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'cadastro' AND column_name = 'chave_interna')
  AND NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'cadastro' AND column_name = 'token_autoedicao'),
  'a coluna se chama chave_interna');
SELECT pg_temp.ok(to_regclass('public.cadastro_chave_interna_idx') IS NOT NULL AND to_regclass('public.cadastro_token_autoedicao_idx') IS NULL,
  'o índice também');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
                               WHERE n.nspname = 'public' AND p.prosrc LIKE '%token_autoedicao%'), 'nenhuma função cita o nome antigo');

-- 2) Rodar de novo não muda a chave
INSERT INTO cadastro (cliente_id, status, plano, nome_exibicao, chave_interna)
  VALUES ('CLI-203', 'Ativo', 'Essencial', 'Clínica Inventada 203', 'C203abcdefghijkmnopqrstuvwx');
\i sql/203_chave_interna.sql
SET client_min_messages = warning;
SELECT pg_temp.ok((SELECT chave_interna FROM cadastro WHERE cliente_id = 'CLI-203') = 'C203abcdefghijkmnopqrstuvwx',
  'o sql/203 roda de novo sem mudar a chave');
SELECT pg_temp.ok(rx_painel_aberto('CLI-203'), 'a clínica com a chave segue com o painel aberto');

-- 3) A chave continua secreta
SELECT pg_temp.ok(rx_leitura_coluna_secreta('cadastro', 'chave_interna'), 'fora da leitura do orquestrador');
SELECT pg_temp.ok(rx_central_ia_fora('chave_interna'), 'fora da IA da Central');
CREATE ROLE rx_leitura NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE;
DO $$ BEGIN EXECUTE format('GRANT USAGE ON SCHEMA %s TO rx_leitura', pg_my_temp_schema()::regnamespace); END $$;
SELECT pg_temp.ok(rx_leitura_liberar() LIKE 'rx_leitura lê %', 'a liberação roda');
SELECT pg_temp.ok(NOT has_column_privilege('rx_leitura', 'cadastro', 'chave_interna', 'SELECT')
  AND has_column_privilege('rx_leitura', 'cadastro', 'nome_exibicao', 'SELECT'), 'rx_leitura não lê a chave (e lê o resto)');
SET LOCAL ROLE rx_leitura;
SELECT pg_temp.ok(pg_temp.recusa('SELECT chave_interna FROM cadastro'), 'o SELECT da chave é recusado');
SELECT pg_temp.ok((rx_leitura_clinica('CLI-203')->'cadastro'->>'nome_exibicao') = 'Clínica Inventada 203'
  AND NOT (rx_leitura_clinica('CLI-203')->'cadastro') ? 'chave_interna', 'a clínica pela leitura, sem a chave');
RESET ROLE;

ROLLBACK;
