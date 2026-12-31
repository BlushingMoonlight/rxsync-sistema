-- Teste do sql/280 (DEC-490): saem as duas colunas da chave da contratação antiga, e mais nada muda no cadastro. Num banco LOCAL
-- com tudo aplicado (o banco-modelo dos cenários), rodado da raiz do repositório (o \i). Desfeito no fim; só dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/88_sai_chave_da_contratacao_sql280_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.retrato() RETURNS text LANGUAGE sql AS $$
  SELECT md5(string_agg((to_jsonb(c) - 'contratacao_chave_hash' - 'contratacao_chave_ate')::text, '|' ORDER BY c.cliente_id)) FROM cadastro c $$;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND p.prosrc ~* 'contratacao_chave'), 'nenhuma função (nem de gatilho) cita as colunas');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_views WHERE definition ~* 'contratacao_chave') AND NOT EXISTS (SELECT 1 FROM pg_matviews WHERE definition ~* 'contratacao_chave')
  AND NOT EXISTS (SELECT 1 FROM pg_trigger WHERE pg_get_triggerdef(oid) ~* 'contratacao_chave') AND NOT EXISTS (SELECT 1 FROM pg_indexes WHERE indexdef ~* 'contratacao_chave'), 'nem visão, gatilho ou índice');
-- Como estava antes: as colunas de volta, com uma chave vencida.
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS contratacao_chave_hash text NOT NULL DEFAULT '', ADD COLUMN IF NOT EXISTS contratacao_chave_ate timestamptz;
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, valor_mensal, data_aceite, telefone, email, _nome_fantasia, contratacao_chave_hash, contratacao_chave_ate)
VALUES ('CLI-T280', 'Ativo', 'SIM', 'contratado', 'Essencial', '299', '2026-11-01', '00900000510', 'a@exemplo.com.br', 'Monte Claro', repeat('a', 64), '2026-11-01');
CREATE TEMP TABLE antes AS SELECT pg_temp.retrato() AS r, rx_maria_estado('clinica', 'CLI-T280') - 'consultado_em' AS e, (SELECT rx_clinica_etapa_codigo(c) FROM cadastro c WHERE cliente_id = 'CLI-T280') AS cod;
\i sql/280_sai_chave_da_contratacao.sql
\i sql/280_sai_chave_da_contratacao.sql
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND column_name ~ '^contratacao_chave'), 'as duas colunas saem, e o SQL roda de novo sem erro');
SELECT pg_temp.ok((SELECT r FROM antes) = pg_temp.retrato(), 'todas as outras colunas de todas as linhas ficam iguais');
SELECT pg_temp.ok((SELECT e FROM antes) IS NOT DISTINCT FROM rx_maria_estado('clinica', 'CLI-T280') - 'consultado_em' AND (SELECT cod FROM antes) = (SELECT rx_clinica_etapa_codigo(c) FROM cadastro c WHERE cliente_id = 'CLI-T280'), 'na mesma conexão, as funções que leem a linha inteira seguem respondendo igual');
UPDATE cadastro SET telefone = '00900000511', plano = 'Gestao' WHERE cliente_id = 'CLI-T280';
SELECT pg_temp.ok((SELECT telefone FROM cadastro WHERE cliente_id = 'CLI-T280') = '00900000511', 'e o cadastro continua gravando, com os gatilhos');
ROLLBACK;
