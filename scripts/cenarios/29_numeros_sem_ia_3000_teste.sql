-- Teste do sql/106 (DEC-220): o limite de "Números que ela não responde" na Central, num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: 200 números (2.399 letras) passam e saem só com dígitos; mais de 3.000 letras são recusadas; os outros limites não mudam.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/29_numeros_sem_ia_3000_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE TEMP TABLE t_lista AS SELECT string_agg('479' || lpad((88000000 + i * 37)::text, 8, '0'), ',' ORDER BY i) AS l FROM generate_series(0, 199) i;
CREATE TEMP TABLE t_c AS SELECT c FROM cadastro c ORDER BY row_number LIMIT 1;

SELECT pg_temp.ok(rx_central_limite_campo('numeros_sem_ia') = 3000, 'o limite é 3000');
SELECT pg_temp.ok(rx_central_limite_campo('servicos') = 3000 AND rx_central_limite_campo('restricoes') = 1500 AND rx_central_limite_campo('link_avaliacao_google') = 300, 'os outros limites não mudam');
SELECT pg_temp.ok(length((SELECT l FROM t_lista)) = 2399, 'a lista de teste tem 200 números e 2.399 letras');
SELECT pg_temp.ok((rx_central_validar('numeros_sem_ia', (SELECT l FROM t_lista), (SELECT c FROM t_c), '{}'::jsonb) ->> 'ok')::boolean
  AND rx_central_validar('numeros_sem_ia', (SELECT l FROM t_lista), (SELECT c FROM t_c), '{}'::jsonb) ->> 'valor' = (SELECT l FROM t_lista), '200 números passam, só com dígitos');
SELECT pg_temp.ok((rx_central_validar('numeros_sem_ia', '(47) 98800-0000, (47) 98800-0037', (SELECT c FROM t_c), '{}'::jsonb) ->> 'valor') = '47988000000,47988000037', 'os números saem só com dígitos');
SELECT pg_temp.ok((rx_central_validar('numeros_sem_ia', repeat('4798800000,', 273), (SELECT c FROM t_c), '{}'::jsonb) ->> 'ok')::boolean IS FALSE, 'mais de 3000 letras é recusado');

DO $$ BEGIN RAISE NOTICE 'sql/106: conferências ok'; END $$;
ROLLBACK;
