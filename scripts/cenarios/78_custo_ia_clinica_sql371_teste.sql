-- Teste do sql/371 (DEC-611): o custo da IA por clínica e a gravação de 1 hora pelo preço dela. Num banco LOCAL (o banco-modelo
-- dos cenários serve). Tudo roda numa transação desfeita no fim; os números são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/78_custo_ia_clinica_sql371_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = '5' WHERE chave = 'ia_dolar';
DELETE FROM ia_uso;
DELETE FROM ia_uso_clinica;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.reg(p jsonb) RETURNS boolean LANGUAGE sql AS $$ SELECT rx_ia_uso_registrar(p) $$;
CREATE TEMP TABLE alvo AS SELECT cliente_id FROM cadastro WHERE cliente_id <> 'CLI-000' ORDER BY row_number LIMIT 1;
UPDATE cadastro SET inbox_id = '987654' WHERE cliente_id = (SELECT cliente_id FROM alvo);

-- 1 milhão gravado por 1 hora (2x a entrada = 4) e 1 milhão por 5 minutos (2,50) = US$ 6,50
SELECT pg_temp.ok(pg_temp.reg(jsonb_build_object('origem', '10', 'cliente_id', (SELECT cliente_id FROM alvo), 'provedor', 'claude', 'modelo', 'claude-sonnet-5-6',
  'ok', true, 'cache_escrita', 2000000, 'cache_escrita_1h', 1000000)), 'a chamada é registrada');
SELECT pg_temp.ok((rx_ia_custo_mes()->>'total_dolares')::numeric = 6.50, 'o mês: a gravação de 1 hora custa 2x a entrada, e a de 5 minutos, o preço de sempre');
SELECT pg_temp.ok((SELECT chamadas = 1 AND cache_escrita = 2000000 AND cache_escrita_1h = 1000000 FROM ia_uso_clinica WHERE cliente_id = (SELECT cliente_id FROM alvo)), 'a mesma soma fica na clínica');
-- o áudio chega só com a caixa
SELECT pg_temp.reg('{"origem":"10","caixa":"987654","provedor":"openai","modelo":"whisper-1","ok":true,"audio_segundos":60}');
SELECT pg_temp.ok((SELECT cliente_id = (SELECT cliente_id FROM alvo) FROM ia_uso_clinica WHERE modelo = 'whisper-1'), 'o áudio acha a clínica pela caixa');
-- sem clínica (a Central) ou com clínica desconhecida: só a soma geral
SELECT pg_temp.reg('{"origem":"06","cliente_id":"","provedor":"claude","modelo":"claude-sonnet-5-6","ok":true,"saida":10}');
SELECT pg_temp.reg('{"origem":"10","cliente_id":"CLI-NAO-EXISTE","provedor":"claude","modelo":"claude-sonnet-5-6","ok":true,"saida":10}');
SELECT pg_temp.ok((SELECT count(*) FROM ia_uso_clinica) = 2 AND (SELECT sum(chamadas) FROM ia_uso) = 4, 'sem clínica conhecida, só a soma geral');
-- a parte de 1 hora nunca passa do total
SELECT pg_temp.reg('{"origem":"13","provedor":"claude","modelo":"claude-sonnet-5-6","ok":true,"cache_escrita":5,"cache_escrita_1h":9}');
SELECT pg_temp.ok((SELECT cache_escrita_1h = 5 FROM ia_uso WHERE origem = '13'), 'a parte de 1 hora nunca passa do total gravado');
-- apagar a clínica apaga o consumo dela
SELECT rx_clinica_apagar((SELECT cliente_id FROM alvo));
SELECT pg_temp.ok((SELECT count(*) FROM ia_uso_clinica) = 0, 'apagar a clínica apaga o consumo dela');
ROLLBACK;
