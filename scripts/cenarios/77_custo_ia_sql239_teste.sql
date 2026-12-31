-- Teste do sql/239 (DEC-429): o custo da IA em reais, cada provedor pelo seu preço, e o aviso dos R$ 300 uma vez por mês.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; os números são inventados.
-- Confere: o Claude e a OpenAI, cada um pelo preço dele (com o cache); o modelo sem preço fica fora da soma e na lista; as
-- origens em Métricas (as cinco desde o sql/240), com a do assistente da Central no campo "central" de antes; abaixo de R$ 300 não avisa; acima,
-- um aviso só no mês (em "Pede ação", com os reais no jeito brasileiro); nada é cortado (a chamada segue registrada); o
-- "Mudar o preço" de Métricas salva o dólar e o preço de um modelo novo, e recusa uma chave que não é de preço.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/77_custo_ia_sql239_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_metricas';
DELETE FROM ia_uso;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.reg(p text) RETURNS boolean LANGUAGE sql AS $$ SELECT rx_ia_uso_registrar(p::jsonb) $$;
CREATE FUNCTION pg_temp.avisos() RETURNS bigint LANGUAGE sql AS $$ SELECT count(*) FROM central_avisos WHERE tipo = 'ia_custo_mes' $$;

-- Claude: 1 milhão de entrada (2), 1 milhão de saída (10), 1 milhão lido do cache (0,10), 1 milhão gravado (2,50) = US$ 14,60
SELECT pg_temp.reg('{"origem":"10","provedor":"claude","modelo":"claude-sonnet-5-5","ok":true,"entrada":1000000,"saida":1000000,"cache_leitura":1000000,"cache_escrita":1000000}');
-- OpenAI no assistente da Central: 1 milhão de entrada (0,20) e 1 milhão de saída (1,20) = US$ 1,40
SELECT pg_temp.reg('{"origem":"06","provedor":"openai","modelo":"gpt-5.6-luna","ok":true,"entrada":1000000,"saida":1000000}');
-- um modelo sem preço, no assistente de gestão
SELECT pg_temp.reg('{"origem":"13","provedor":"openai","modelo":"modelo-inventado","ok":true,"entrada":5000}');

SELECT pg_temp.ok((rx_ia_custo_mes()->>'total_dolares')::numeric = 16.00, 'o total em dólar: cada provedor pelo seu preço, com o cache');
SELECT pg_temp.ok((rx_ia_custo_mes()->>'total_reais')::numeric = round(16.00 * 5.59, 2), 'o total em reais pelo ia_dolar');
SELECT pg_temp.ok(rx_ia_custo_mes()->'sem_preco' = '["modelo-inventado"]'::jsonb AND NOT (rx_ia_custo_mes()->>'preco_preenchido')::boolean,
  'o modelo sem preço fica fora da soma e aparece na lista');
SELECT pg_temp.ok((SELECT string_agg(e->>'origem', ',') FROM jsonb_array_elements(rx_central_metricas()#>'{custo_ia_mes,por_origem}') e) = '10,13,06,40,09',
  'Métricas: as origens (com o 40 e o 09 do sql/240), o atendimento primeiro');
SELECT pg_temp.ok((rx_central_metricas()#>>'{custo_ia_mes,central,reais}')::numeric = round(1.40 * 5.59, 2),
  'Métricas: o assistente da Central pelo preço da OpenAI, no campo "central" de antes');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'abaixo de R$ 300: sem aviso');

-- 20 milhões de saída no Claude: US$ 200, passa de R$ 300
SELECT pg_temp.ok(pg_temp.reg('{"origem":"10","provedor":"claude","modelo":"claude-sonnet-5-5","ok":true,"saida":20000000}'), 'a chamada segue registrada (nada é cortado)');
SELECT pg_temp.ok(pg_temp.avisos() = 1, 'acima de R$ 300: um aviso');
SELECT pg_temp.ok((SELECT NOT rx_aviso_pede_acao(tipo) AND lido_em IS NOT NULL AND categoria = 'financeiro' AND texto LIKE 'O custo da IA passou de R$ 300,00 neste mês: R$ 1.20%'
                     FROM central_avisos WHERE tipo = 'ia_custo_mes'), 'o aviso fica guardado (sql/298), em Financeiro, com os reais no jeito brasileiro');
SELECT pg_temp.reg('{"origem":"10","provedor":"claude","modelo":"claude-sonnet-5-5","ok":true,"saida":20000000}');
SELECT pg_temp.ok(pg_temp.avisos() = 1, 'o mesmo mês: o aviso não se repete');

-- o "Mudar o preço" de Métricas
SELECT pg_temp.ok((rx_central('custo_ia_preco_salvar', repeat('1', 64),
  '{"itens":[{"tipo":"ia_dolar","valor":"5.40"},{"tipo":"ia_preco_modelo-inventado_entrada","valor":"1"},{"tipo":"ia_preco_modelo-inventado_saida","valor":"2"},
             {"tipo":"ia_preco_modelo-inventado_cache_leitura","valor":"0.1"},{"tipo":"ia_preco_modelo-inventado_cache_escrita","valor":"1"}]}'::jsonb,
  '10.0.0.1', 'iPad · Safari')#>>'{resposta,ok}')::boolean, 'salva o dólar e o preço de um modelo novo');
SELECT pg_temp.ok(rx_central_cfg('ia_dolar') = '5.40' AND rx_ia_preco('modelo-inventado', 'saida') = 2
                  AND (rx_ia_custo_mes()->>'preco_preenchido')::boolean, 'o dólar e o modelo novo valem na conta');
SELECT pg_temp.ok(NOT (rx_central('custo_ia_preco_salvar', repeat('1', 64), '{"itens":[{"tipo":"tela_metricas","valor":"1"}]}'::jsonb,
  '10.0.0.1', 'iPad · Safari')#>>'{resposta,ok}')::boolean AND rx_central_cfg('tela_metricas') = 'SIM', 'recusa uma chave que não é de preço');
ROLLBACK;
