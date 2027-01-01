-- Teste do sql/333 (DEC-570), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve).
-- Tudo roda numa transação desfeita no fim. Confere: bloquear tira quem está dentro, desativa os aparelhos lembrados, anula os códigos e recusa a
-- entrada pelo e-mail e pela senha; nada se apaga, nenhum e-mail vai à clínica e as outras clínicas não mudam; liberar deixa entrar de novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_bloquear_entrada_sql333_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql
\i scripts/cenarios/04_clientes_dados.sql
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.x(p_acao text, p_dados jsonb, p_sessao text DEFAULT repeat('1', 64)) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_entrada(p_acao, p_sessao, p_dados, '10.0.0.1', 'iPad · Safari') $$;
CREATE FUNCTION pg_temp.entrar(p_email text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_painel_preparar('entrar_email', jsonb_build_object('email', p_email), '10.0.0.9', 'iPad · Safari') $$;

UPDATE cadastro SET chave_interna = 'chave-teste-' || cliente_id WHERE cliente_id IN ('CLI-TESTE-ESS', 'CLI-TESTE-PAGO');
INSERT INTO painel_usuarios (cliente_id, email, papel, senha_hash) VALUES ('CLI-TESTE-ESS', 'dono-ess@exemplo.com', 'dono', crypt('senha-de-teste', gen_salt('bf', 4))),
  ('CLI-TESTE-ESS', 'equipe-ess@exemplo.com', 'equipe', crypt('senha-de-teste', gen_salt('bf', 4))), ('CLI-TESTE-PAGO', 'dono-pago@exemplo.com', 'dono', NULL);
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em)
  SELECT rx_central_sha(CASE cliente_id WHEN 'CLI-TESTE-ESS' THEN repeat('a', 64) ELSE repeat('b', 64) END), id, cliente_id, now() + interval '8 hours' FROM painel_usuarios WHERE papel = 'dono' AND email LIKE 'dono-%@exemplo.com';
SELECT rx_painel_lembrar((SELECT id FROM painel_usuarios WHERE email = 'dono-ess@exemplo.com'), '10.0.0.9', 'iPad · Safari');

SELECT pg_temp.ok(rx_painel_sessao_cliente(repeat('a', 64)) = 'CLI-TESTE-ESS', 'antes: a sessão da clínica vale');
SELECT pg_temp.ok(pg_temp.entrar('dono-ess@exemplo.com') ? 'email_codigo', 'antes: o e-mail recebe o código');
SELECT pg_temp.ok((rx_central_niveis() #>> '{acoes,cliente_bloquear}') = '2' AND (rx_central_niveis() #>> '{acoes,cliente_desbloquear}') = '2', 'as duas ações são nível 2');
SELECT pg_temp.ok(NOT (rx_central_ia_acoes() && ARRAY['cliente_bloquear', 'cliente_desbloquear']), 'ficam fora do assistente da Central');

SELECT pg_temp.ok((pg_temp.x('cliente_bloquear', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR"}', repeat('f', 64)) -> 'resposta' ->> 'sair') = 'true', 'sem sessão da Central: recusa');
SELECT pg_temp.ok((pg_temp.x('cliente_bloquear', '{"cliente_id": "CLI-TESTE-ESS"}') -> 'resposta' ->> 'nivel') = '2' AND rx_painel_aberto('CLI-TESTE-ESS'), 'sem confirmar: nada muda');
SELECT pg_temp.ok((pg_temp.x('cliente_bloquear', '{"cliente_id": "CLI-NAO-EXISTE", "confirmacao": "CONFIRMAR"}') -> 'resposta' ->> 'ok') = 'false', 'clínica que não existe: recusa');
SELECT pg_temp.ok((pg_temp.x('cliente_desbloquear', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR"}') -> 'resposta' ->> 'ok') = 'false', 'liberar quem já está liberada: diz que já está');

CREATE TEMP TABLE antes AS SELECT to_jsonb(c) - 'entrada_bloqueada_em' - 'atualizado_em' AS j FROM cadastro c WHERE cliente_id = 'CLI-TESTE-ESS';
CREATE TEMP TABLE b AS SELECT pg_temp.x('cliente_bloquear', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR", "motivo": "Exemplo"}') AS r;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'ok' = 'true' AND NOT r ? 'email_clinica' AND r ->> 'aviso_equipe' LIKE '%bloqueada%' FROM b), 'bloquear: ok, o aviso vai à Central e nenhum e-mail à clínica');
SELECT pg_temp.ok((SELECT j FROM antes) = (SELECT to_jsonb(c) - 'entrada_bloqueada_em' - 'atualizado_em' FROM cadastro c WHERE cliente_id = 'CLI-TESTE-ESS')
  AND (SELECT count(*) FROM painel_usuarios WHERE cliente_id = 'CLI-TESTE-ESS') = 2, 'bloquear: o cadastro e as pessoas ficam como estavam');
SELECT pg_temp.ok((SELECT encerrada_em IS NOT NULL AND motivo_fim = 'central' FROM painel_sessoes WHERE token_hash = rx_central_sha(repeat('a', 64)))
  AND rx_painel_sessao_cliente(repeat('a', 64)) IS NULL, 'bloquear: quem estava dentro saiu');
SELECT pg_temp.ok((SELECT count(*) > 0 AND bool_and(a.desativado_em IS NOT NULL) FROM painel_aparelhos a JOIN painel_usuarios u ON u.id = a.usuario_id WHERE u.cliente_id = 'CLI-TESTE-ESS'), 'bloquear: o aparelho lembrado não vale mais');
SELECT pg_temp.ok((SELECT count(*) > 0 AND bool_and(z.usado_em IS NOT NULL) FROM painel_desafios z JOIN painel_usuarios u ON u.id = z.usuario_id WHERE u.cliente_id = 'CLI-TESTE-ESS'), 'bloquear: o código já pedido não vale mais');
DELETE FROM painel_registro WHERE evento = 'codigo_pedido';   -- sem isto, quem recusaria seria o intervalo entre dois códigos
SELECT pg_temp.ok(NOT pg_temp.entrar('dono-ess@exemplo.com') ? 'email_codigo', 'bloqueada: o dono não recebe código');
SELECT pg_temp.ok(NOT pg_temp.entrar('equipe-ess@exemplo.com') ? 'email_codigo', 'bloqueada: a equipe não recebe código');
SELECT pg_temp.ok(NOT rx_painel_preparar('entrar', '{"email": "dono-ess@exemplo.com", "senha": "senha-de-teste"}', '10.0.0.8', 'iPad · Safari') ? 'email_codigo', 'bloqueada: a senha certa também não entra');
SELECT pg_temp.ok(NOT rx_painel_preparar('senha_pedir', '{"email": "dono-ess@exemplo.com"}', '10.0.0.7', 'iPad · Safari') ? 'email_codigo', 'bloqueada: "Esqueci a senha" não manda código');
SELECT pg_temp.ok(rx_painel_sessao_cliente(repeat('b', 64)) = 'CLI-TESTE-PAGO' AND rx_painel_aberto('CLI-TESTE-PAGO'), 'a outra clínica continua dentro');
SELECT pg_temp.ok((rx_central_tela_cliente_ind('CLI-TESTE-ESS') #>> '{cliente,entrada_bloqueada_em}') IS NOT NULL, 'a ficha diz que está bloqueada');
SELECT pg_temp.ok((pg_temp.x('cliente_bloquear', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR"}') -> 'resposta' ->> 'ok') = 'false', 'bloquear de novo: diz que já está');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_registro WHERE evento = 'entrada_bloqueada' AND detalhe ->> 'cliente_id' = 'CLI-TESTE-ESS' AND detalhe ->> 'motivo' = 'Exemplo'), 'fica no registro, com o motivo');

SELECT pg_temp.ok((pg_temp.x('cliente_desbloquear', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR"}') -> 'resposta' ->> 'ok') = 'true', 'liberar: ok');
SELECT pg_temp.ok(rx_painel_sessao_cliente(repeat('a', 64)) IS NULL, 'liberada: a sessão antiga não volta');
-- o intervalo entre dois códigos conta do relógio da transação: o código de antes sai daqui
DELETE FROM painel_desafios;
DELETE FROM painel_registro WHERE ip = '10.0.0.9';
SELECT pg_temp.ok(pg_temp.entrar('dono-ess@exemplo.com') ? 'email_codigo', 'liberada: o e-mail recebe o código de novo');
ROLLBACK;
