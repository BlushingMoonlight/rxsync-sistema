-- Teste do sql/312 (quem pede o código enquanto a limpeza apaga o cadastro dela, DEC-536), num banco LOCAL só deste teste, com tudo aplicado (uma cópia do
-- banco-modelo dos cenários). Grava de verdade: a segunda sessão, pelo dblink, só vê o que foi gravado. Só dados inventados.
-- Confere, com duas sessões: o pedido espera a limpeza, e a pessoa ganha um cadastro novo e cria a conta; na ordem contrária, a limpeza espera o pedido e não
-- apaga; e, com uma só: o e-mail preso numa linha apagada se solta; quem teve conta segue ouvindo que já tem cadastro; e a apagada sem a data é reaproveitada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/98_pedir_codigo_na_limpeza_sql312_teste.sql
SET client_min_messages = notice;
CREATE EXTENSION IF NOT EXISTS dblink;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.pedido(p_email text, p_tel text) RETURNS text LANGUAGE sql AS $$
  SELECT format('SELECT rx_conta_pedir(%L::jsonb, %L, %L)::text', jsonb_build_object('nome', 'Ana Inventada', 'email', p_email, 'whatsapp', p_tel, 'aceite', true), '9.9.9.' || right(p_tel, 1), 'teste') $$;
CREATE FUNCTION pg_temp.pedir(p_email text, p_tel text) RETURNS jsonb LANGUAGE plpgsql AS $$ DECLARE r text; BEGIN EXECUTE pg_temp.pedido(p_email, p_tel) INTO r; RETURN r::jsonb; END $$;
CREATE FUNCTION pg_temp.confirmar(p_email text, p_pedido jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta_confirmar(jsonb_build_object('email', p_email, 'codigo', substring(p_pedido::text FROM 'Seu código: (\d{6})')), '9.9.8.1', 'teste')->'resposta' $$;
INSERT INTO cadastro (cliente_id, email, telefone, representante_nome, status, ativo, atualizado_em, data_aceite, expurgo_em, modalidade) VALUES
  ('CLI-801', 'a@clinica-t312.test', '41999980001', 'Ana Inventada', 'Lead sem aceite', 'NAO', '2025-01-10', '', '', ''),
  ('CLI-802', 'b@clinica-t312.test', '41999980002', 'Bia Inventada', 'Lead sem aceite', 'NAO', '2025-01-10', '', '', ''),
  ('CLI-803', 'c@clinica-t312.test', '41999980003', 'Caio Inventado', 'Dados apagados', 'NAO', '2026-01-10', '', '2026-01-10', ''),
  ('CLI-804', 'd@clinica-t312.test', '41999980004', 'Davi Inventado', 'Dados apagados', 'NAO', '2026-01-10', '2025-10-01', '2026-01-10', 'teste'),
  ('CLI-805', 'e@clinica-t312.test', '41999980005', 'Eva Inventada', 'Dados apagados', 'NAO', '2026-01-10', '', '', '');
SELECT dblink_connect('outra', format('host=%s port=%s dbname=%s user=%s', split_part(current_setting('unix_socket_directories'), ',', 1), current_setting('port'), current_database(), current_user));

-- 1) A limpeza está apagando, e a pessoa pede o código.
UPDATE cadastro SET atualizado_em = to_char(now(), 'YYYY-MM-DD') WHERE cliente_id = 'CLI-802';
BEGIN;
SELECT pg_temp.ok(rx_cadastro_parado_doze_meses() = 1, 'a limpeza apaga a linha da Ana, ainda sem gravar');
SELECT dblink_send_query('outra', pg_temp.pedido('a@clinica-t312.test', '41999980001'));
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 1, 'o pedido espera a limpeza terminar');
COMMIT;
CREATE TEMP TABLE r1 AS SELECT r::jsonb AS r FROM dblink_get_result('outra') t(r text);
SELECT * FROM dblink_get_result('outra') t(r text);
SELECT pg_temp.ok((SELECT concat(email, telefone, representante_nome) = '' AND status = 'Dados apagados' FROM cadastro WHERE cliente_id = 'CLI-801'), 'a linha apagada continua sem nenhum dado');
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(cliente_id <> 'CLI-801' AND status = 'Lead sem aceite' AND telefone = '41999980001' AND expurgo_em = '') FROM cadastro WHERE email = 'a@clinica-t312.test'), 'ela ganha um cadastro novo');
SELECT pg_temp.ok((pg_temp.confirmar('a@clinica-t312.test', r)->>'ok')::boolean, 'e cria a conta com o código') FROM r1;

-- 2) A ordem contrária: o pedido em andamento, e a limpeza chega.
UPDATE cadastro SET atualizado_em = '2025-01-10' WHERE cliente_id = 'CLI-802';
BEGIN;
CREATE TEMP TABLE r2 AS SELECT pg_temp.pedir('b@clinica-t312.test', '41999980002') AS r;
SELECT dblink_send_query('outra', 'SELECT rx_cadastro_parado_doze_meses()::text');
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 1, 'a limpeza espera o pedido terminar');
COMMIT;
SELECT pg_temp.ok((SELECT r = '0' FROM dblink_get_result('outra') t(r text)), 'e não apaga quem acabou de pedir');
SELECT * FROM dblink_get_result('outra') t(r text);
SELECT pg_temp.ok((pg_temp.confirmar('b@clinica-t312.test', r)->>'ok')::boolean, 'e ela cria a conta com o código') FROM r2;
SELECT pg_temp.ok((SELECT status = 'Em teste' FROM cadastro WHERE cliente_id = 'CLI-802'), 'no mesmo cadastro');

-- 3) O e-mail que já estava preso numa linha apagada.
CREATE TEMP TABLE r3 AS SELECT pg_temp.pedir('c@clinica-t312.test', '41999980003') AS r;
SELECT pg_temp.ok((SELECT concat(email, telefone, representante_nome) = '' AND expurgo_em = '2026-01-10' FROM cadastro WHERE cliente_id = 'CLI-803'), 'o que estava preso sai da linha apagada');
SELECT pg_temp.ok((pg_temp.confirmar('c@clinica-t312.test', r)->>'ok')::boolean AND (SELECT count(*) = 1 FROM cadastro WHERE email = 'c@clinica-t312.test' AND cliente_id <> 'CLI-803'), 'e a pessoa cria a conta num cadastro novo') FROM r3;

-- 4) O que não muda.
SELECT pg_temp.ok(pg_temp.pedir('d@clinica-t312.test', '41999980014')::text LIKE '%Este e-mail já tem cadastro na RXSync%' AND (SELECT email = 'd@clinica-t312.test' FROM cadastro WHERE cliente_id = 'CLI-804'), 'quem teve conta continua ouvindo que já tem cadastro, e a linha não é tocada');
CREATE TEMP TABLE r5 AS SELECT pg_temp.pedir('e@clinica-t312.test', '41999980005') AS r;
SELECT pg_temp.ok((pg_temp.confirmar('e@clinica-t312.test', r)->>'ok')::boolean, 'a linha apagada sem a data: a conta nasce') FROM r5;
SELECT pg_temp.ok((SELECT status = 'Em teste' FROM cadastro WHERE cliente_id = 'CLI-805'), 'na mesma linha, como antes');
SELECT dblink_disconnect('outra');
BEGIN;
\ir ../../sql/312_pedir_codigo_espera_a_limpeza.sql
SET client_min_messages = notice;
COMMIT;
SELECT pg_temp.ok((SELECT (length(prosrc) - length(replace(prosrc, 'sql/312', ''))) / 7 FROM pg_proc WHERE proname = 'rx_conta_pedir_ind') = 1, 'pode rodar de novo');
