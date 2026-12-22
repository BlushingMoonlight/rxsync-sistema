-- Teste do sql/244 (DEC-435): a leitura de foto e PDF no gpt-6-luna. Num banco LOCAL com instalacao/, sql/historico/ e
-- sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os números são inventados.
-- Confere: o gpt-6-luna custa pelos 4 preços; o gpt-4o-mini de antes continua com o preço dele; rodar de novo não muda um
-- preço salvo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/78_documento_gpt_6_luna_sql244_teste.sql
BEGIN;
SET client_min_messages = warning;
UPDATE central_config SET valor = '5' WHERE chave = 'ia_dolar';
DELETE FROM ia_uso;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.reais(m text) RETURNS numeric LANGUAGE sql AS $$
  SELECT (e->>'reais')::numeric FROM jsonb_array_elements(rx_ia_custo_mes()->'por_modelo') e WHERE e->>'modelo' = m $$;
-- 1 milhão de cada tipo: 0,10 + 0,50 + 0,01 + 0,125 = 0,735 dólar
SELECT rx_ia_uso_registrar('{"origem":"10","provedor":"openai","modelo":"gpt-6-luna","ok":true,"entrada":1000000,"saida":1000000,"cache_leitura":1000000,"cache_escrita":1000000}');
SELECT rx_ia_uso_registrar('{"origem":"10","provedor":"openai","modelo":"gpt-4o-mini","ok":true,"entrada":1000000}');
SELECT pg_temp.ok(pg_temp.reais('gpt-6-luna') = round(0.735 * 5, 2), 'o gpt-6-luna pelos 4 preços');
SELECT pg_temp.ok(pg_temp.reais('gpt-4o-mini') = 0.75, 'o gpt-4o-mini de antes com o preço de antes');
SELECT pg_temp.ok(rx_ia_custo_mes()->'sem_preco' = '[]'::jsonb, 'nenhum modelo sem preço');
UPDATE central_config SET valor = '0.2' WHERE chave = 'ia_preco_gpt-6-luna_entrada';
\i sql/244_documento_gpt_6_luna.sql
SELECT pg_temp.ok(rx_ia_preco('gpt-6-luna', 'entrada') = 0.2, 'rodar de novo não desfaz um preço mudado na Central');
ROLLBACK;
