-- Teste do sql/242 (DEC-432): os modelos atuais da OpenAI. Num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os números são inventados.
-- Confere: a reserva e o "na dúvida" vão ao gpt-6-luna, sem mexer no Claude; o gpt-6-luna e o gpt-transcribe têm preço e a
-- conta bate; as linhas dos modelos de antes continuam com o preço delas; rodar o sql/242 de novo não muda um preço salvo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/78_modelos_openai_sql242_teste.sql
BEGIN;
SET client_min_messages = warning;
UPDATE central_config SET valor = '5' WHERE chave = 'ia_dolar';
DELETE FROM ia_uso;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.reais(m text) RETURNS numeric LANGUAGE sql AS $$
  SELECT (e->>'reais')::numeric FROM jsonb_array_elements(rx_ia_custo_mes()->'por_modelo') e WHERE e->>'modelo' = m $$;

-- quem responde
UPDATE central_config SET valor = 'NAO' WHERE chave IN ('ia_claude_interna', 'ia_claude_todas');
SELECT pg_temp.ok(rx_ia_escolher('CLI-X', '10') = '{"provedor": "openai", "modelo": "gpt-6-luna", "esforco": "none", "reserva": false}'::jsonb, 'sem o Claude: o gpt-6-luna');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'ia_claude_todas';
SELECT pg_temp.ok(rx_ia_escolher('CLI-X', '10')->>'modelo' = 'claude-sonnet-5-6' AND rx_ia_escolher('CLI-X', '06')->>'esforco' = 'medium', 'com a chave: o Claude Sonnet 5.6, como no sql/241');

-- os preços: 1 milhão de cada tipo (0,10 + 0,50 + 0,01 + 0,125 = 0,735 dólar) e 1 hora de áudio (60 x 0,0045 = 0,27 dólar)
SELECT rx_ia_uso_registrar('{"origem":"10","provedor":"openai","modelo":"gpt-6-luna","ok":true,"entrada":1000000,"saida":1000000,"cache_leitura":1000000,"cache_escrita":1000000}');
SELECT rx_ia_uso_registrar('{"origem":"10","provedor":"openai","modelo":"gpt-transcribe","ok":true,"audio_segundos":3600}');
SELECT pg_temp.ok(pg_temp.reais('gpt-6-luna') = round(0.735 * 5, 2), 'o gpt-6-luna pelo seu preço');
SELECT pg_temp.ok(pg_temp.reais('gpt-transcribe') = 1.35, 'o gpt-transcribe pelo minuto');
-- as linhas de antes da troca
SELECT rx_ia_uso_registrar('{"origem":"10","provedor":"openai","modelo":"whisper-1","ok":true,"audio_segundos":3600}');
SELECT rx_ia_uso_registrar('{"origem":"10","provedor":"openai","modelo":"gpt-4o-mini","ok":true,"entrada":1000000}');
SELECT rx_ia_uso_registrar('{"origem":"40","provedor":"openai","modelo":"gpt-5.6-luna","ok":true,"entrada":1000000}');
SELECT pg_temp.ok(pg_temp.reais('whisper-1') = 1.80 AND pg_temp.reais('gpt-4o-mini') = 0.75 AND pg_temp.reais('gpt-5.6-luna') = 1.00, 'os modelos de antes com o preço de antes');
SELECT pg_temp.ok(rx_ia_custo_mes()->'sem_preco' = '[]'::jsonb, 'nenhum modelo sem preço');
-- rodar de novo
UPDATE central_config SET valor = '0.2' WHERE chave = 'ia_preco_gpt-6-luna_entrada';
\i sql/242_modelos_openai.sql
SELECT pg_temp.ok(rx_ia_preco('gpt-6-luna', 'entrada') = 0.2, 'rodar de novo não desfaz um preço mudado na Central');
ROLLBACK;
