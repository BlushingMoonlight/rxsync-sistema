-- Teste do sql/243 (DEC-434): o áudio no gpt-transcribe. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados
-- (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os números são inventados.
-- Confere: o gpt-transcribe custa pelo minuto; o whisper-1 de antes continua com o preço dele; rodar de novo não muda um
-- preço salvo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/78_audio_gpt_transcribe_sql243_teste.sql
BEGIN;
SET client_min_messages = warning;
UPDATE central_config SET valor = '5' WHERE chave = 'ia_dolar';
DELETE FROM ia_uso;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.reais(m text) RETURNS numeric LANGUAGE sql AS $$
  SELECT (e->>'reais')::numeric FROM jsonb_array_elements(rx_ia_custo_mes()->'por_modelo') e WHERE e->>'modelo' = m $$;
-- 1 hora de áudio: 60 x 0,0045 = 0,27 dólar; no whisper-1, 60 x 0,006 = 0,36
SELECT rx_ia_uso_registrar('{"origem":"10","provedor":"openai","modelo":"gpt-transcribe","ok":true,"audio_segundos":3600}');
SELECT rx_ia_uso_registrar('{"origem":"10","provedor":"openai","modelo":"whisper-1","ok":true,"audio_segundos":3600}');
SELECT pg_temp.ok(pg_temp.reais('gpt-transcribe') = 1.35, 'o gpt-transcribe pelo minuto');
SELECT pg_temp.ok(pg_temp.reais('whisper-1') = 1.80, 'o whisper-1 de antes com o preço de antes');
SELECT pg_temp.ok(rx_ia_custo_mes()->'sem_preco' = '[]'::jsonb, 'nenhum modelo sem preço');
UPDATE central_config SET valor = '0.01' WHERE chave = 'ia_preco_gpt-transcribe_minuto';
\i sql/243_audio_gpt_transcribe.sql
SELECT pg_temp.ok(rx_ia_preco('gpt-transcribe', 'minuto') = 0.01, 'rodar de novo não desfaz um preço mudado na Central');
ROLLBACK;
