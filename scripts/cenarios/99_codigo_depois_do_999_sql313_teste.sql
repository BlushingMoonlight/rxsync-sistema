-- Teste do sql/313 (o código da clínica passa do CLI-999, DEC-537), num banco LOCAL só deste teste, com tudo aplicado (uma cópia do banco-modelo dos cenários).
-- Grava de verdade: a segunda sessão, pelo dblink, só vê o que foi gravado. Só dados inventados.
-- Confere: os 3 algarismos de sempre no começo; de CLI-998 a CLI-1002 com buracos e códigos fora do formato no meio; duas sessões criando ao mesmo tempo,
-- uma de cada lado do 999; e o que lê o código não confunde a CLI-100 com a CLI-1000 (a FAQ, a leitura do orquestrador, o cadastro pelo código e a Central).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/99_codigo_depois_do_999_sql313_teste.sql
SET client_min_messages = notice;
CREATE EXTENSION IF NOT EXISTS dblink;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.novo(p text) RETURNS text LANGUAGE sql AS $$ SELECT rx_cadastro_novo(jsonb_build_object('email', p || '@clinica-t313.test', 'status', 'Lead sem aceite', 'ativo', 'NAO'))->>'cliente_id' $$;
DELETE FROM cadastro;
SELECT pg_temp.ok(pg_temp.novo('um') = 'CLI-001', 'a primeira: CLI-001, com os 3 algarismos');
INSERT INTO cadastro (cliente_id) VALUES ('CLI-009'), ('CLI-T9999'), ('CLI-5000-X'), ('RX-TESTE');
SELECT pg_temp.ok(pg_temp.novo('dez') = 'CLI-010', 'o próximo é o maior mais um, e o código fora do formato não conta');
INSERT INTO cadastro (cliente_id) VALUES ('CLI-100'), ('CLI-997');
SELECT pg_temp.ok(pg_temp.novo('n998') = 'CLI-998', 'CLI-998, com o buraco de antes');

-- Duas sessões ao mesmo tempo, na passagem do 999 para o 1000.
SELECT dblink_connect('outra', format('host=%s port=%s dbname=%s user=%s', split_part(current_setting('unix_socket_directories'), ',', 1), current_setting('port'), current_database(), current_user));
BEGIN;
SELECT pg_temp.ok(pg_temp.novo('n999') = 'CLI-999', 'CLI-999, ainda sem gravar');
SELECT dblink_send_query('outra', $$SELECT rx_cadastro_novo('{"email": "n1000@clinica-t313.test", "status": "Lead sem aceite", "ativo": "NAO"}')->>'cliente_id'$$);
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 1, 'a outra sessão espera a vez');
COMMIT;
SELECT pg_temp.ok((SELECT r = 'CLI-1000' FROM dblink_get_result('outra') t(r text)), 'e recebe CLI-1000: nenhum código repetido nem cortado');
SELECT * FROM dblink_get_result('outra') t(r text);
SELECT dblink_disconnect('outra');
DELETE FROM cadastro WHERE cliente_id = 'CLI-999';
SELECT pg_temp.ok(pg_temp.novo('n1001') = 'CLI-1001', 'CLI-1001, com o buraco do 999: o maior é pelo número, não pelo texto');
SELECT pg_temp.ok(pg_temp.novo('n1001') = 'CLI-1001', 'o mesmo e-mail devolve a mesma linha');
CREATE TEMP TABLE pedido AS SELECT rx_conta_pedir('{"nome": "Ana Inventada", "email": "ana@clinica-t313.test", "whatsapp": "41999313002", "aceite": true}', '9.9.3.1', 'teste') AS r;
SELECT pg_temp.ok((SELECT cliente_id = 'CLI-1002' FROM cadastro WHERE email = 'ana@clinica-t313.test'), 'CLI-1002, pelo "Criar a conta" do site');
SELECT pg_temp.ok((rx_conta_confirmar(jsonb_build_object('email', 'ana@clinica-t313.test', 'codigo', substring(r::text FROM 'Seu código: (\d{6})')), '9.9.3.1', 'teste')->'resposta'->>'ok')::boolean, 'e a conta nasce com o código de 4 algarismos') FROM pedido;

-- A CLI-100 e a CLI-1000 não se misturam.
INSERT INTO faq (categoria, pergunta, resposta, ativo) VALUES ('onb-CLI-100-1', 'P100', 'R', 'SIM'), ('onb-CLI-1000-1', 'P1000', 'R', 'SIM');
SELECT pg_temp.ok(rx_faq_painel('CLI-100')::text LIKE '%P100"%' AND rx_faq_painel('CLI-100')::text NOT LIKE '%P1000%' AND rx_faq_painel('CLI-1000')::text NOT LIKE '%P100"%', 'cada uma vê só as próprias perguntas');
SELECT pg_temp.ok(rx_leitura_codigo('1000') = 'CLI-1000' AND rx_leitura_codigo('cli-1002') = 'CLI-1002' AND rx_leitura_clinica('1002')->>'cliente_id' = 'CLI-1002', 'a leitura do orquestrador acha pelo número');
SELECT pg_temp.ok(rx_central_tela_cliente_ind('CLI-1002') #>> '{cliente,cliente_id}' = 'CLI-1002', 'a ficha da Central abre');

BEGIN;
\ir ../../sql/313_codigo_da_clinica_depois_do_999.sql
COMMIT;
SELECT pg_temp.ok((SELECT (length(prosrc) - length(replace(prosrc, 'sql/313', ''))) / 7 FROM pg_proc WHERE proname = 'rx_cadastro_novo') = 1, 'pode rodar de novo');
