-- Teste do sql/240 (DEC-430): o que não passa pelo 08 entra no custo da IA (o áudio por minuto, o documento, o mini teste e a
-- volta da reserva). Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve).
-- Tudo roda numa transação desfeita no fim; os números são inventados.
-- Confere: a origem 40 e a 09 são aceitas (e uma origem desconhecida continua recusada); o áudio soma os segundos (arredondados
-- para cima) e custa pelo preço por minuto; o gpt-4o-mini e o Haiku 5.5 têm preço; Métricas tem as 5 origens com o áudio e
-- o aviso sem o "fica de fora"; o "Mudar o preço" aceita o minuto; a função nunca dá erro com dado torto.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/78_custo_ia_sql240_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_metricas';
UPDATE central_config SET valor = '5' WHERE chave = 'ia_dolar';
DELETE FROM ia_uso;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.reg(p text) RETURNS boolean LANGUAGE sql AS $$ SELECT rx_ia_uso_registrar(p::jsonb) $$;
CREATE FUNCTION pg_temp.origem(o text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT e FROM jsonb_array_elements(rx_ia_custo_mes()->'por_origem') e WHERE e->>'origem' = o $$;

-- o áudio: 2 áudios de 30,2 s e 29,5 s = 31 + 30 = 61 s; 10 minutos = 600 s no outro dia do mesmo mês não é preciso
SELECT pg_temp.ok(pg_temp.reg('{"origem":"10","provedor":"openai","modelo":"whisper-1","ok":true,"audio_segundos":30.2}'), 'o áudio é aceito');
SELECT pg_temp.reg('{"origem":"10","provedor":"openai","modelo":"whisper-1","ok":true,"audio_segundos":29.5}');
SELECT pg_temp.ok((SELECT audio_segundos FROM ia_uso WHERE modelo = 'whisper-1') = 61, 'os segundos somam, arredondados para cima');
-- 61 s a 0,006 por minuto = 0,0061 dólar; 1 milhão de entrada do gpt-4o-mini (0,15) e 1 milhão de saída (0,60)
SELECT pg_temp.reg('{"origem":"10","provedor":"openai","modelo":"gpt-4o-mini","ok":true,"entrada":1000000,"saida":1000000}');
SELECT pg_temp.ok((pg_temp.origem('10')->>'reais')::numeric = round((61 * 0.006 / 60 + 0.75) * 5, 2) AND (pg_temp.origem('10')->>'audio_segundos')::int = 61,
  'o atendimento: o áudio pelo minuto e o documento pelo token');
-- o mini teste (gpt-5.6-luna: 1 milhão de saída = 1,20) e a volta da reserva (Haiku 5.5: 1 milhão de entrada = 0,10)
SELECT pg_temp.ok(pg_temp.reg('{"origem":"40","provedor":"openai","modelo":"gpt-5.6-luna","ok":true,"saida":1000000}'), 'a origem 40 é aceita');
SELECT pg_temp.ok(pg_temp.reg('{"origem":"09","provedor":"claude","modelo":"claude-haiku-5-5","ok":false,"entrada":1000000}'), 'a origem 09 é aceita (a falha conta)');
SELECT pg_temp.ok(NOT pg_temp.reg('{"origem":"41","provedor":"openai","modelo":"gpt-5.6-luna","ok":true}'), 'uma origem desconhecida continua recusada');
SELECT pg_temp.ok((pg_temp.origem('40')->>'reais')::numeric = 6.00 AND (pg_temp.origem('09')->>'reais')::numeric = 0.50, 'o 40 e o 09, cada um pelo seu preço');
SELECT pg_temp.ok(pg_temp.origem('40')->>'nome' = 'Mini teste do site' AND pg_temp.origem('09')->>'nome' = 'Volta da reserva', 'os nomes das origens novas');
SELECT pg_temp.ok(rx_ia_custo_mes()->'sem_preco' = '[]'::jsonb AND (rx_ia_custo_mes()->>'preco_preenchido')::boolean, 'todos os modelos novos têm preço');
SELECT pg_temp.ok((SELECT falhas FROM ia_uso WHERE origem = '09') = 1, 'a falha do 09 conta como falha');
-- Métricas
SELECT pg_temp.ok(rx_central_metricas()#>>'{custo_ia_mes,aviso}' LIKE 'Entra toda a IA%', 'Métricas: o aviso sem o "fica de fora"');
SELECT pg_temp.ok(jsonb_array_length(rx_central_metricas()#>'{custo_ia_mes,por_origem}') = 5, 'Métricas: as 5 origens');
-- um modelo de áudio sem o preço por minuto fica fora da soma e na lista
SELECT pg_temp.reg('{"origem":"10","provedor":"openai","modelo":"audio-inventado","ok":true,"audio_segundos":60}');
SELECT pg_temp.ok(rx_ia_custo_mes()->'sem_preco' = '["audio-inventado"]'::jsonb, 'o áudio sem preço por minuto aparece em "sem preço"');
-- o "Mudar o preço" aceita o minuto
SELECT pg_temp.ok((rx_central('custo_ia_preco_salvar', repeat('1', 64), '{"itens":[{"tipo":"ia_preco_audio-inventado_minuto","valor":"0.01"}]}'::jsonb,
  '10.0.0.1', 'iPad · Safari')#>>'{resposta,ok}')::boolean, 'o "Mudar o preço" aceita o preço por minuto');
SELECT pg_temp.ok(rx_ia_preco('audio-inventado', 'minuto') = 0.01, 'o preço por minuto ficou salvo');
SELECT pg_temp.ok(rx_ia_custo_mes()->'sem_preco' = '[]'::jsonb, 'com o preço, o áudio novo entra na soma');
-- nunca dá erro
SELECT pg_temp.ok(NOT pg_temp.reg('{"origem":"10","provedor":"openai","modelo":"whisper-1","ok":true,"audio_segundos":"torto"}'), 'dado torto: false, sem erro');
ROLLBACK;
