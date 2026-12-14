-- Teste do sql/207 (DEC-391), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos
-- cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: apagar a clínica que é a de teste da cobrança deixa a central_config.cobranca_teste_cliente vazia, com a
-- linha no registro da Central (o "antes" e o motivo); apagar outra clínica não mexe na chave; a chave já vazia fica
-- vazia, sem linha nova no registro. Clínicas inventadas (CLI-T207-A e CLI-T207-B).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/25_cobranca_teste_apagar_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.registros() RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM central_registro WHERE evento = 'cobranca_teste_cliente' $$;

INSERT INTO central_config (chave, valor, descricao) VALUES ('cobranca_teste_cliente', '', 'teste')
  ON CONFLICT (chave) DO NOTHING;
UPDATE central_config SET valor = 'CLI-T207-A' WHERE chave = 'cobranca_teste_cliente';
CREATE TEMP TABLE antes AS SELECT pg_temp.registros() AS n;

-- 1) outra clínica: a chave fica
SELECT pg_temp.ok((rx_clinica_apagar('CLI-T207-B')::jsonb ->> 'cobranca_teste_limpa') = 'false', 'outra clínica: devolve cobranca_teste_limpa = false');
SELECT pg_temp.ok(rx_central_cfg('cobranca_teste_cliente') = 'CLI-T207-A', 'outra clínica: a chave continua apontando para a de teste');
SELECT pg_temp.ok(pg_temp.registros() = (SELECT n FROM antes), 'outra clínica: nada novo no registro da Central');

-- 2) a própria clínica de teste da cobrança: a chave volta a vazio, com a linha no registro
SELECT pg_temp.ok((rx_clinica_apagar('CLI-T207-A')::jsonb ->> 'cobranca_teste_limpa') = 'true', 'a de teste: devolve cobranca_teste_limpa = true');
SELECT pg_temp.ok(rx_central_cfg('cobranca_teste_cliente') = '', 'a de teste: a chave volta a vazio');
SELECT pg_temp.ok(pg_temp.registros() = (SELECT n FROM antes) + 1, 'a de teste: uma linha no registro da Central');
SELECT pg_temp.ok((SELECT detalhe ->> 'antes' = 'CLI-T207-A' AND detalhe ->> 'cliente_id' = '' AND detalhe ->> 'motivo' LIKE '%sql/207%'
                     FROM central_registro WHERE evento = 'cobranca_teste_cliente' ORDER BY id DESC LIMIT 1),
  'a de teste: o registro leva o "antes" e o motivo');

-- 3) de novo, com a chave já vazia: nada muda
SELECT pg_temp.ok((rx_clinica_apagar('CLI-T207-A')::jsonb ->> 'cobranca_teste_limpa') = 'false', 'de novo: nada a limpar');
SELECT pg_temp.ok(pg_temp.registros() = (SELECT n FROM antes) + 1, 'de novo: nenhuma linha nova no registro');

ROLLBACK;
