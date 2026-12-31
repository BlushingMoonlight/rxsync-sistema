-- Teste do sql/314 (uma conta de teste por WhatsApp, também no mesmo instante, DEC-538), num banco LOCAL só deste teste, com tudo aplicado (uma cópia do
-- banco-modelo dos cenários). Grava de verdade: a segunda sessão, pelo dblink, só vê o que foi gravado. Só dados inventados.
-- Confere, com duas sessões: a segunda confirmação do mesmo número (com e sem o 9) espera e é recusada; números diferentes não se esperam; e nenhum impasse
-- com o pedido do código, o "pare" e a limpeza, nas duas ordens.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/99_uma_conta_por_whatsapp_sql314_teste.sql
SET client_min_messages = notice;
CREATE EXTENSION IF NOT EXISTS dblink;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE TEMP TABLE p (quem text PRIMARY KEY, tel text, r jsonb);
CREATE FUNCTION pg_temp.email(p text) RETURNS text LANGUAGE sql AS $$ SELECT lower(p) || '@clinica-t314.test' $$;
CREATE FUNCTION pg_temp.pedido(p text, t text) RETURNS text LANGUAGE sql AS $$
  SELECT format('SELECT rx_conta_pedir(%L::jsonb, %L, %L)::text', jsonb_build_object('nome', 'Ana Inventada', 'email', pg_temp.email(p), 'whatsapp', t, 'aceite', true), '9.9.4.' || ascii(p), 'teste') $$;
CREATE FUNCTION pg_temp.pedir(p text, t text) RETURNS void LANGUAGE plpgsql AS $$ DECLARE r text; BEGIN EXECUTE pg_temp.pedido(p, t) INTO r; INSERT INTO p VALUES (p, t, r::jsonb); END $$;
CREATE FUNCTION pg_temp.confirma(q text) RETURNS text LANGUAGE sql AS $$
  SELECT format('SELECT (rx_conta_confirmar(%L::jsonb, %L, %L)->%L)::text', jsonb_build_object('email', pg_temp.email(q), 'codigo', substring(r::text FROM 'Seu código: (\d{6})')), '9.9.5.' || ascii(q), 'teste', 'resposta') FROM p WHERE quem = q $$;
CREATE FUNCTION pg_temp.aqui(q text) RETURNS jsonb LANGUAGE plpgsql AS $$ DECLARE r text; BEGIN EXECUTE pg_temp.confirma(q) INTO r; RETURN r::jsonb; END $$;
CREATE FUNCTION pg_temp.la() RETURNS text LANGUAGE plpgsql AS $$ DECLARE v text; BEGIN SELECT r INTO v FROM dblink_get_result('outra') t(r text); PERFORM * FROM dblink_get_result('outra') t(r text); RETURN v; END $$;
CREATE FUNCTION pg_temp.st(q text) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(status, ',') FROM cadastro WHERE email = pg_temp.email(q) $$;
SELECT dblink_connect('outra', format('host=%s port=%s dbname=%s user=%s', split_part(current_setting('unix_socket_directories'), ',', 1), current_setting('port'), current_database(), current_user));
UPDATE central_config SET valor = 'SIM' WHERE chave = 'crm_maria';

-- 1) O mesmo WhatsApp, com e sem o 9, em dois e-mails, no mesmo instante.
SELECT pg_temp.pedir('A', '41999314001'), pg_temp.pedir('B', '4199314001'), pg_temp.pedir('C', '41999314003');
BEGIN;
SELECT pg_temp.ok((pg_temp.aqui('A')->>'ok')::boolean, 'a primeira confirma, ainda sem gravar');
SELECT dblink_send_query('outra', pg_temp.confirma('B'));
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 1, 'a segunda, do mesmo número, espera');
COMMIT;
SELECT pg_temp.ok((SELECT (r->>'ok') = 'false' AND (r->>'whatsapp_repetido')::boolean FROM (SELECT pg_temp.la()::jsonb AS r) x), 'e é recusada, com o texto de sempre');
SELECT pg_temp.ok(pg_temp.st('A') = 'Em teste' AND pg_temp.st('B') = 'Lead sem aceite' AND NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE email = pg_temp.email('B')), 'uma conta só');

-- 2) Outro número não espera.
SELECT pg_temp.pedir('D', '41999314004');
BEGIN;
SELECT pg_temp.ok((pg_temp.aqui('C')->>'ok')::boolean, 'uma confirma');
SELECT dblink_send_query('outra', pg_temp.confirma('D'));
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 0, 'a de outro número não espera');
SELECT pg_temp.ok((pg_temp.la()::jsonb->>'ok')::boolean, 'e cria a conta dela');
COMMIT;

-- 3) O pedido do código no meio: do mesmo número, noutro e-mail, não espera; do mesmo e-mail, espera e não perde nada.
SELECT pg_temp.pedir('E', '41999314005');
UPDATE conta_codigos SET criado_em = now() - interval '2 minutes' WHERE email_hash = rx_central_sha(pg_temp.email('E'));
BEGIN;
SELECT pg_temp.ok((pg_temp.aqui('E')->>'ok')::boolean, 'uma confirma');
SELECT dblink_send_query('outra', pg_temp.pedido('F', '41999314005'));
SELECT pg_temp.ok(pg_temp.la() LIKE '%Seu código%', 'o pedido de outro e-mail com o mesmo número passa');
SELECT dblink_send_query('outra', pg_temp.pedido('E', '41999314015'));
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 1, 'o pedido do mesmo e-mail espera');
COMMIT;
SELECT pg_temp.ok(pg_temp.la() LIKE '%Este e-mail já tem cadastro na RXSync%' AND pg_temp.st('E') = 'Em teste', 'nenhum impasse com o pedido, e a conta fica');

-- 4) O "pare", nas duas ordens. O CRM precisa ter o lead.
SELECT pg_temp.pedir('G', '41999314007'), pg_temp.pedir('H', '41999314008'), pg_temp.pedir('I', '41999314009');
INSERT INTO crm_leads (chave, refs, do_site, origem, base_legal, veio_sozinha) SELECT rx_lead_chave(c.telefone, NULL), ARRAY['c-' || c.cliente_id], true, 'cadastro', 'pedido_do_titular', true
  FROM cadastro c WHERE c.email IN (pg_temp.email('G'), pg_temp.email('H'), pg_temp.email('I')) ON CONFLICT DO NOTHING;
CREATE FUNCTION pg_temp.pare(q text) RETURNS text LANGUAGE sql AS $$ SELECT format('SELECT rx_crm_saiu_pela_maria(%L, %L, %L, NULL)::text', c.cliente_id, c.telefone, 'pare') FROM cadastro c WHERE c.email = pg_temp.email(q) $$;
BEGIN;
SELECT pg_temp.ok((pg_temp.aqui('G')->>'ok')::boolean, 'uma confirma');
SELECT dblink_send_query('outra', pg_temp.pare('G'));
SELECT pg_sleep(1);
COMMIT;
SELECT pg_temp.ok(pg_temp.la() IS NOT NULL AND pg_temp.st('G') = 'Em teste', 'o "pare" que chega no meio espera, termina, e não apaga quem já tem conta');
SELECT pg_temp.pare('H') AS pare_h \gset
SELECT pg_temp.confirma('H') AS conf_h \gset
BEGIN;
:pare_h;
SELECT dblink_send_query('outra', :'conf_h');
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 1, 'a confirmação espera o "pare"');
COMMIT;
SELECT pg_temp.ok(pg_temp.la()::jsonb->>'ok' = 'false' AND pg_temp.st('H') IS NULL, 'e não cria conta para quem acabou de ser esquecido');
-- A ordem das travas: quem apaga pega o cadastro e só depois o pedido de código. A confirmação no meio não pode segurar o pedido.
SELECT pg_temp.confirma('I') AS conf_i \gset
BEGIN;
UPDATE cadastro SET representante_nome = representante_nome WHERE email = pg_temp.email('I');
SELECT dblink_send_query('outra', :'conf_i');
SELECT pg_sleep(1);
UPDATE conta_codigos SET ip = ip WHERE email_hash = rx_central_sha(pg_temp.email('I'));
COMMIT;
SELECT pg_temp.ok((pg_temp.la()::jsonb->>'ok')::boolean, 'nenhum impasse: quem apaga termina, e a confirmação segue');

-- 5) A limpeza no meio.
SELECT pg_temp.pedir('J', '41999314010');
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, atualizado_em) VALUES ('CLI-890', 'velho@clinica-t314.test', '41999314010', 'Lead sem aceite', 'NAO', '2025-01-10');
BEGIN;
SELECT pg_temp.ok((pg_temp.aqui('J')->>'ok')::boolean, 'uma confirma');
SELECT dblink_send_query('outra', 'SELECT rx_cadastro_parado_doze_meses()::text');
COMMIT;
SELECT pg_temp.ok(pg_temp.la() = '1' AND pg_temp.st('J') = 'Em teste', 'a limpeza apaga o parado do mesmo número, e a conta fica');
SELECT dblink_disconnect('outra');

BEGIN;
\ir ../../sql/314_uma_conta_por_whatsapp.sql
COMMIT;
SELECT pg_temp.ok((SELECT (length(prosrc) - length(replace(prosrc, 'sql/314', ''))) / 7 FROM pg_proc WHERE proname = 'rx_conta_confirmar_ind') = 2, 'pode rodar de novo');
