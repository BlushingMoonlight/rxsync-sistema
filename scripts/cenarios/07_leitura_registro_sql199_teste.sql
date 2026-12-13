-- Teste do sql/199 (DEC-357): o registro e o limite da leitura do orquestrador. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório. Tudo roda numa
-- transação desfeita no fim (o usuário rx_leitura também); os números e as consultas são inventados.
-- Confere: grava a consulta com as sequências de 8 ou mais dígitos (também com espaço, ponto, hífen, barra ou parênteses no meio) trocadas por ########; grava quantas linhas voltaram
-- (nunca o resultado); ferramenta desconhecida não grava; passadas 30 consultas na hora, a 31a é barrada (com a hora da
-- próxima vaga) e a barrada não conta no limite; a consulta velha deixa de contar; a limpeza apaga só o que passa de 30
-- dias; o rx_leitura lê o registro mas não grava nele, nem pelas funções.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/07_leitura_registro_sql199_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.recusa(p_sql text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN false;
EXCEPTION WHEN insufficient_privilege OR read_only_sql_transaction THEN RETURN true; END $$;
-- Registra e devolve o que ficou gravado na coluna consulta (a leitura em outro comando, depois do registro).
CREATE FUNCTION pg_temp.guardado(p_f text, p_q text DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_id bigint; v text;
BEGIN v_id := (rx_leitura_registrar(p_f, p_q)->>'id')::bigint; SELECT consulta INTO v FROM leitura_registro WHERE id = v_id; RETURN COALESCE(v, '<vazio>'); END $$;
GRANT EXECUTE ON FUNCTION pg_temp.ok(boolean, text), pg_temp.recusa(text), pg_temp.guardado(text, text) TO PUBLIC;
CREATE ROLE rx_leitura NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE;
DO $$ BEGIN EXECUTE format('GRANT USAGE ON SCHEMA %s TO rx_leitura', pg_my_temp_schema()::regnamespace); END $$;
SELECT rx_leitura_liberar();
DELETE FROM leitura_registro;

-- 1) A consulta entra sem os números longos
CREATE TEMP TABLE t1 AS SELECT rx_leitura_registrar('consultar', 'SELECT * FROM cadastro WHERE telefone = ''5548900001234'' AND cliente_id = ''CLI-914''') AS r;
SELECT pg_temp.ok((SELECT (r->>'ok')::boolean FROM t1), 'a primeira consulta tem vaga');
SELECT pg_temp.ok((SELECT consulta FROM leitura_registro WHERE id = (SELECT (r->>'id')::bigint FROM t1)) = 'SELECT * FROM cadastro WHERE telefone = ''########'' AND cliente_id = ''CLI-914''', 'o número de 13 dígitos sai da consulta e o código da clínica fica');
SELECT pg_temp.ok((SELECT consulta FROM leitura_registro WHERE id = (SELECT (r->>'id')::bigint FROM t1)) NOT LIKE '%5548900001234%', 'o telefone não fica no registro');
SELECT pg_temp.ok(pg_temp.guardado('clinica', '1234567') = '1234567', '7 dígitos ficam (não é número longo)');
SELECT pg_temp.ok(pg_temp.guardado('clinica', '12345678') = '########', '8 dígitos viram ########');
SELECT pg_temp.ok(pg_temp.guardado('consultar', 'cpf 123.456.789-01 fim') = 'cpf ######## fim', 'o CPF com pontos e hífen é trocado');
SELECT pg_temp.ok(pg_temp.guardado('consultar', 'tel (48) 99000-1234 fim') = 'tel ######## fim', 'o telefone com parênteses, espaço e hífen é trocado');
SELECT pg_temp.ok(pg_temp.guardado('consultar', 'tel 48 99000 1234 fim') = 'tel ######## fim', 'o telefone só com espaços é trocado');
SELECT pg_temp.ok(pg_temp.guardado('consultar', 'cnpj 12.345.678/0001-90 fim') = 'cnpj ######## fim', 'o CNPJ com pontos, barra e hífen é trocado');
SELECT pg_temp.ok(pg_temp.guardado('consultar', 'a 12 b 34 c 56') = 'a 12 b 34 c 56', 'números curtos separados por letras ficam');
SELECT pg_temp.ok(pg_temp.guardado('consultar', 'LIMIT 1234567') = 'LIMIT 1234567', '7 dígitos seguidos ficam');
SELECT pg_temp.ok(pg_temp.guardado('whatsapp') = '<vazio>', 'a ferramenta sem parâmetro grava a consulta vazia');
SELECT pg_temp.ok(length(pg_temp.guardado('consultar', repeat('a', 5000))) = 2000, 'a consulta é cortada em 2.000 letras');
SELECT pg_temp.ok(NOT (rx_leitura_registrar('apagar_tudo', 'x')->>'ok')::boolean, 'ferramenta desconhecida não tem vaga');
SELECT pg_temp.ok((SELECT count(*) FROM leitura_registro WHERE ferramenta = 'apagar_tudo') = 0, 'ferramenta desconhecida não grava');

-- 2) As linhas que voltaram
SELECT rx_leitura_registrar_linhas((SELECT (r->>'id')::bigint FROM t1), 7);
SELECT pg_temp.ok((SELECT linhas FROM leitura_registro WHERE id = (SELECT (r->>'id')::bigint FROM t1)) = 7, 'grava quantas linhas voltaram');
SELECT rx_leitura_registrar_linhas((SELECT (r->>'id')::bigint FROM t1), -3);
SELECT pg_temp.ok((SELECT linhas FROM leitura_registro WHERE id = (SELECT (r->>'id')::bigint FROM t1)) = 0, 'número negativo vira zero');
SELECT rx_leitura_registrar_linhas((SELECT (r->>'id')::bigint FROM t1), NULL);
SELECT pg_temp.ok((SELECT linhas IS NULL FROM leitura_registro WHERE id = (SELECT (r->>'id')::bigint FROM t1)), 'a leitura que falhou grava as linhas vazias (NULL), não zero');
SELECT pg_temp.ok((SELECT array_agg(column_name::text ORDER BY ordinal_position) FROM information_schema.columns WHERE table_name = 'leitura_registro')
                  = ARRAY['id', 'quando', 'ferramenta', 'consulta', 'linhas', 'barrada'], 'o registro guarda só quando, ferramenta, consulta, linhas e barrada (nunca o resultado)');

-- 3) O limite de 30 por hora, somando as ferramentas
DELETE FROM leitura_registro;
INSERT INTO leitura_registro (quando, ferramenta) SELECT now() - interval '50 minutes' + g * interval '10 seconds', (ARRAY['clinica', 'whatsapp', 'testes', 'falhas', 'leads', 'cadastros_parados', 'dicionario', 'consultar'])[1 + g % 8] FROM generate_series(1, 29) g;
SELECT pg_temp.ok((rx_leitura_registrar('consultar', 'SELECT 1')->>'ok')::boolean, 'a 30a consulta da hora ainda passa');
CREATE TEMP TABLE t31 AS SELECT rx_leitura_registrar('whatsapp') AS r;
SELECT pg_temp.ok(NOT (SELECT (r->>'ok')::boolean FROM t31), 'a 31a consulta da hora é barrada');
SELECT pg_temp.ok((SELECT r->>'erro' FROM t31) LIKE 'o limite da hora acabou: 30 consultas por hora%' AND (SELECT r->>'erro' FROM t31) ~ 'abre às [0-2][0-9]:[0-5][0-9] ', 'a resposta diz que o limite acabou e a hora da próxima vaga');
SELECT pg_temp.ok((SELECT count(*) FROM leitura_registro WHERE barrada) = 1 AND (SELECT ferramenta FROM leitura_registro WHERE barrada) = 'whatsapp', 'a barrada fica no registro');
SELECT pg_temp.ok(NOT (rx_leitura_registrar('leads', '30')->>'ok')::boolean, 'a ferramenta é outra, o limite é um só: continua barrada');
SELECT pg_temp.ok((SELECT count(*) FROM leitura_registro WHERE NOT barrada) = 30, 'a barrada não conta no limite (seguem 30 passadas)');
-- a mais velha sai da janela de 1 hora: abre uma vaga
UPDATE leitura_registro SET quando = now() - interval '61 minutes' WHERE id = (SELECT min(id) FROM leitura_registro WHERE NOT barrada);
SELECT pg_temp.ok((rx_leitura_registrar('testes')->>'ok')::boolean, 'quando a mais velha passa de 1 hora, abre uma vaga');
SELECT pg_temp.ok(NOT (rx_leitura_registrar('testes')->>'ok')::boolean, 'e a vaga seguinte já está fechada de novo');
SELECT rx_leitura_registrar_linhas((SELECT id FROM leitura_registro WHERE barrada ORDER BY id LIMIT 1), 5);
SELECT pg_temp.ok((SELECT linhas IS NULL FROM leitura_registro WHERE barrada ORDER BY id LIMIT 1), 'a barrada nunca recebe linhas (nada foi lido)');

-- 4) A limpeza de 30 dias
DELETE FROM leitura_registro;
INSERT INTO leitura_registro (quando, ferramenta) VALUES (now() - interval '31 days', 'clinica'), (now() - interval '29 days', 'clinica'), (now(), 'falhas');
SELECT pg_temp.ok(rx_leitura_registro_limpar() = 1, 'a limpeza apaga só a de 31 dias');
SELECT pg_temp.ok((SELECT count(*) FROM leitura_registro) = 2, 'ficam a de 29 dias e a de hoje');

-- 5) O rx_leitura lê o registro, mas não grava (nem pelas funções)
SELECT pg_temp.ok(has_column_privilege('rx_leitura', 'public.leitura_registro', 'consulta', 'SELECT'), 'a liberação deu ao rx_leitura o SELECT do registro');
SELECT pg_temp.ok(NOT has_table_privilege('rx_leitura', 'public.leitura_registro', 'INSERT') AND NOT has_table_privilege('rx_leitura', 'public.leitura_registro', 'UPDATE') AND NOT has_table_privilege('rx_leitura', 'public.leitura_registro', 'DELETE'), 'o rx_leitura não tem escrita no registro');
SET LOCAL ROLE rx_leitura;
SELECT pg_temp.ok((SELECT count(*) FROM leitura_registro) = 2, 'o rx_leitura lê o registro');
SELECT pg_temp.ok(pg_temp.recusa('INSERT INTO leitura_registro (ferramenta) VALUES (''clinica'')'), 'o INSERT direto do rx_leitura é recusado');
SELECT pg_temp.ok(pg_temp.recusa('SELECT rx_leitura_registrar(''clinica'', ''x'')'), 'o rx_leitura não grava pela rx_leitura_registrar');
SELECT pg_temp.ok(pg_temp.recusa('SELECT rx_leitura_registro_limpar()'), 'o rx_leitura não apaga pela limpeza');
SELECT pg_temp.ok(pg_temp.recusa('SELECT rx_leitura_registrar_linhas(1, 1)'), 'o rx_leitura não altera pelas linhas');
RESET ROLE;
SELECT pg_temp.ok(NOT has_function_privilege('rx_leitura', 'rx_leitura_registrar(text, text)', 'EXECUTE')
              AND NOT has_function_privilege('rx_leitura', 'rx_leitura_registrar_linhas(bigint, int)', 'EXECUTE')
              AND NOT has_function_privilege('rx_leitura', 'rx_leitura_registro_limpar()', 'EXECUTE'), 'o rx_leitura não tem EXECUTE nas três funções do registro (o PUBLIC foi tirado)');
ROLLBACK;
