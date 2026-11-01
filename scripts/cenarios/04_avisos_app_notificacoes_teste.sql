-- Teste do sql/082 (#225, itens 26 a 28; DEC-179 a DEC-181), num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: o código do app bate com o vetor da RFC 6238; ativar o app pede a senha e o primeiro código; depois de ativo,
-- "entrar" não sorteia código para o Telegram (o desafio é do app), o código certo entra, o mesmo código não vale duas
-- vezes e um código de recuperação vale uma vez só; os avisos com texto (ver, marcar como lidos, apagar, apagar os
-- lidos com confirmação); as notificações (endereço desconhecido recusado, inscrição, resumo só com a chave certa e só
-- números; 410 apaga a inscrição); o painel (inscrição pela sessão e o resumo com o número de chamados).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_avisos_app_notificacoes_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.x(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_extra(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari') $$;
CREATE FUNCTION pg_temp.agora(p_pend boolean) RETURNS text LANGUAGE sql AS $$
  SELECT rx_totp_codigo(rx_central_totp_abrir(CASE WHEN p_pend THEN totp_pendente ELSE totp_segredo END), floor(extract(epoch FROM now()) / 30)::bigint) FROM central_acesso WHERE id = 1 $$;

SELECT pg_temp.ok(rx_totp_codigo(convert_to('12345678901234567890', 'UTF8'), 59 / 30) = '287082', 'o código do app bate com a RFC 6238');
SELECT pg_temp.ok(NOT rx_central_totp_ativo(), 'antes: sem app, a entrada é pelo Telegram');
SELECT pg_temp.ok((rx_central_preparar('entrar', '', '{"email": "jean@rxsync.com.br", "senha": "senha-de-teste-123"}', '10.0.0.1', 'iPad') ->> 'codigo_telegram') IS NOT NULL, 'antes: entrar ainda manda o código pelo Telegram');
-- ativar
SELECT pg_temp.ok((pg_temp.x('totp_iniciar', '{"senha": "errada-123456"}') -> 'resposta' ->> 'ok') = 'false', 'ativar pede a senha certa');
CREATE TEMP TABLE ini AS SELECT pg_temp.x('totp_iniciar', '{"senha": "senha-de-teste-123"}') -> 'resposta' AS r;
SELECT pg_temp.ok((SELECT r ->> 'otpauth' LIKE 'otpauth://totp/RXSync%20Central:jean%40rxsync.com.br?secret=%' FROM ini), 'o link do app (otpauth) com o segredo');
SELECT pg_temp.ok((pg_temp.x('totp_ativar', '{"codigo": "000000"}') -> 'resposta' ->> 'ok') = 'false' OR pg_temp.agora(true) = '000000', 'código errado não ativa');
CREATE TEMP TABLE atv AS SELECT pg_temp.x('totp_ativar', jsonb_build_object('codigo', pg_temp.agora(true))) AS r;
SELECT pg_temp.ok((SELECT jsonb_array_length(r -> 'resposta' -> 'codigos') = 10 FROM atv) AND rx_central_totp_ativo(), 'ativado, com 10 códigos de recuperação');
-- entrar com o app
CREATE TEMP TABLE ent AS SELECT rx_central_preparar('entrar', '', '{"email": "jean@rxsync.com.br", "senha": "senha-de-teste-123"}', '10.0.0.1', 'iPad') AS r;
SELECT pg_temp.ok((SELECT r ->> 'codigo_telegram' IS NULL AND r -> 'resposta' ->> 'app' = 'true' FROM ent), 'depois: entrar não manda nada ao Telegram; o desafio é do app');
UPDATE central_acesso SET ultimo_passo_totp = 0;
SELECT pg_temp.ok(rx_central_codigo_conferir('entrar', (SELECT r -> 'resposta' ->> 'desafio' FROM ent), pg_temp.agora(false), '10.0.0.1', 'iPad') IS NULL, 'o código do app entra');
CREATE TEMP TABLE ent2 AS SELECT rx_central_preparar('entrar', '', '{"email": "jean@rxsync.com.br", "senha": "senha-de-teste-123"}', '10.0.0.1', 'iPad') AS r;
SELECT pg_temp.ok(rx_central_codigo_conferir('entrar', (SELECT r -> 'resposta' ->> 'desafio' FROM ent2), pg_temp.agora(false), '10.0.0.1', 'iPad') IS NOT NULL, 'o mesmo código não vale duas vezes');
CREATE TEMP TABLE ent3 AS SELECT rx_central_preparar('entrar', '', '{"email": "jean@rxsync.com.br", "senha": "senha-de-teste-123"}', '10.0.0.1', 'iPad') AS r;
SELECT pg_temp.ok(rx_central_codigo_conferir('entrar', (SELECT r -> 'resposta' ->> 'desafio' FROM ent3), (SELECT r -> 'resposta' -> 'codigos' ->> 0 FROM atv), '10.0.0.1', 'iPad') IS NULL, 'um código de recuperação entra');
CREATE TEMP TABLE ent4 AS SELECT rx_central_preparar('entrar', '', '{"email": "jean@rxsync.com.br", "senha": "senha-de-teste-123"}', '10.0.0.1', 'iPad') AS r;
SELECT pg_temp.ok(rx_central_codigo_conferir('entrar', (SELECT r -> 'resposta' ->> 'desafio' FROM ent4), (SELECT r -> 'resposta' -> 'codigos' ->> 0 FROM atv), '10.0.0.1', 'iPad') IS NOT NULL, 'o código de recuperação vale uma vez só');
-- avisos com texto
DELETE FROM central_avisos;
SELECT rx_central_aviso_gravar('clientes', 'contratacao_nova', 'CLI-1', '🆕 Contratação nova: Clínica Um');
SELECT rx_central_aviso_gravar('alertas', 'outro', '', '⚠️ Algo falhou');
SELECT pg_temp.ok((pg_temp.x('avisos_ver', '{}') -> 'resposta' ->> 'total_nao_lidos') = '2', 'Avisos: 2 não lidos, com o texto');
SELECT pg_temp.ok((pg_temp.x('avisos_ver', '{"busca": "contratacao"}') -> 'resposta' -> 'avisos' -> 0 ->> 'texto') LIKE '%Contratação nova%', 'Avisos: a busca acha pelo texto');
SELECT pg_temp.x('avisos_lidos', '{"categoria": "clientes"}');
SELECT pg_temp.ok((pg_temp.x('avisos_ver', '{}') -> 'resposta' ->> 'total_nao_lidos') = '1', 'marcar como lidos por assunto');
SELECT pg_temp.ok((pg_temp.x('avisos_apagar_lidos', '{}') -> 'resposta' ->> 'ok') = 'false', 'apagar os lidos pede confirmação');
SELECT pg_temp.ok((pg_temp.x('avisos_apagar_lidos', '{"confirmacao": "CONFIRMAR"}') -> 'resposta' ->> 'apagados') = '1', 'apagar os lidos com confirmação');
-- notificações
SELECT pg_temp.ok((pg_temp.x('push_inscrever', '{"endpoint": "https://exemplo.test/abc12345", "chave": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}') -> 'resposta' ->> 'ok') = 'false', 'endereço de notificação desconhecido é recusado');
SELECT pg_temp.ok((pg_temp.x('push_inscrever', '{"endpoint": "https://web.push.apple.com/QGuQyav-XutnMPa", "chave": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "assuntos": ["alertas"]}') -> 'resposta' ->> 'ok') = 'true', 'inscrição do iPad');
SELECT pg_temp.ok((rx_central_extra('push_resumo', '', '{"endpoint": "https://web.push.apple.com/QGuQyav-XutnMPa", "chave": "errada-errada-errada-errada-errada-x"}', '', '') -> 'resposta' ->> 'ok') = 'false', 'resumo com a chave errada: nada');
SELECT pg_temp.ok((rx_central_extra('push_resumo', '', '{"endpoint": "https://web.push.apple.com/QGuQyav-XutnMPa", "chave": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}', '', '') -> 'resposta' ->> 'nao_lidos') = '1', 'resumo com a chave certa: só o número');
SELECT pg_temp.ok(jsonb_array_length(rx_push_destinos('alertas', '') -> 'destinos') = 1 AND jsonb_array_length(rx_push_destinos('vendas', '') -> 'destinos') = 0, 'só os assuntos escolhidos notificam');
SELECT rx_push_anotar(jsonb_build_array(jsonb_build_object('tipo', 'central', 'id', (SELECT id FROM central_push LIMIT 1), 'status', 410)));
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_push), '410: a inscrição sai');
SELECT pg_temp.ok(rx_push_publica_gravar('B' || repeat('A', 85)) AND NOT COALESCE(rx_push_publica_gravar('x'), false), 'a chave pública só no formato certo');
-- painel
\i scripts/cenarios/29_painel_dados.sql
SELECT pg_temp.ok((rx_painel_push('push_inscrever', repeat('ab', 32), '{"endpoint": "https://fcm.googleapis.com/fcm/send/abcdefgh", "chave": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}') -> 'resposta' ->> 'ok') = 'true', 'painel: inscrição pela sessão');
INSERT INTO atendimento_chamados (cliente_id, motivo) VALUES ('CLI-PNL-A', 'Quer falar com alguém');
SELECT pg_temp.ok((rx_painel_push('push_resumo', '', '{"endpoint": "https://fcm.googleapis.com/fcm/send/abcdefgh", "chave": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}') -> 'resposta' ->> 'chamados') = '1', 'painel: o resumo só com o número de chamados');
SELECT pg_temp.ok(jsonb_array_length(rx_push_destinos('painel_chamado', 'CLI-PNL-A') -> 'destinos') = 1, 'painel: "Precisam de você" vai aos aparelhos da clínica');
SELECT pg_temp.ok(rx_painel_acao_nivel('push_resumo') = 'todos', 'painel: as ações das notificações valem para todos');
ROLLBACK;
