-- Teste do sql/082 (#225, itens 26 a 28; DEC-179 a DEC-181), num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: a entrada pelo e-mail (sql/083, DEC-186: o app autenticador saiu, "entrar" e "Esqueci a senha" mandam o código
-- para o e-mail de cadastro, o código certo entra e não vale duas vezes); os avisos com texto (ver, marcar como lidos, apagar, apagar os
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
CREATE FUNCTION pg_temp.cod(r jsonb) RETURNS text LANGUAGE sql AS $$ SELECT substring(r -> 'codigo_email' ->> 'assunto' from '(\d{6})$') $$;

SELECT pg_temp.ok(rx_totp_codigo(convert_to('12345678901234567890', 'UTF8'), 59 / 30) = '287082', 'a função do código (RFC 6238) continua certa, sem uso');
-- a entrada pelo e-mail (sql/083, DEC-186): sem app autenticador
SELECT pg_temp.ok(NOT rx_central_totp_ativo(), 'o app autenticador saiu');
SELECT pg_temp.ok((pg_temp.x('totp_iniciar', '{"senha": "senha-de-teste-123"}') -> 'resposta' ->> 'ok') = 'false', 'ativar o app é recusado');
CREATE TEMP TABLE ent AS SELECT rx_central_preparar('entrar', '', '{"email": "jean@rxsync.com.br", "senha": "senha-de-teste-123"}', '10.0.0.1', 'iPad') AS r;
SELECT pg_temp.ok((SELECT position(pg_temp.cod(r) IN COALESCE(r ->> 'aviso_equipe', '')) = 0 AND r -> 'codigo_email' ->> 'para' = 'jean@rxsync.com.br' AND pg_temp.cod(r) IS NOT NULL FROM ent), 'entrar: o código vai para o e-mail de cadastro, nunca no aviso interno');
SELECT pg_temp.ok((SELECT r -> 'codigo_email' ->> 'html' LIKE '%max-width:600px%' || pg_temp.cod(r) || '%' FROM ent), 'o e-mail tem a moldura e o código');
SELECT pg_temp.ok(rx_central_codigo_conferir('entrar', (SELECT r ->> 'desafio' FROM ent), (SELECT pg_temp.cod(r) FROM ent), '10.0.0.1', 'iPad') IS NULL, 'o código do e-mail entra');
SELECT pg_temp.ok(rx_central_codigo_conferir('entrar', (SELECT r ->> 'desafio' FROM ent), (SELECT pg_temp.cod(r) FROM ent), '10.0.0.1', 'iPad') IS NOT NULL, 'o mesmo código não vale duas vezes');
CREATE TEMP TABLE sen AS SELECT rx_central_preparar('senha_pedir', '', '{"email": "jean@rxsync.com.br"}', '10.0.0.1', 'iPad') AS r;
SELECT pg_temp.ok((SELECT r -> 'codigo_email' ->> 'assunto' LIKE 'Código para trocar a senha da Central: %' FROM sen), '"Esqueci a senha": o código para trocar a senha vai para o mesmo e-mail');
-- avisos com texto
DELETE FROM central_avisos;
-- um aviso que pede ação: a contratação nova é registro e nasce lida desde o sql/220 (DEC-404)
SELECT rx_central_aviso_gravar('clientes', 'pedido_cancelamento', 'CLI-1', 'Pedido de cancelamento: Clínica Um (contratacao inventada)');
SELECT rx_central_aviso_gravar('alertas', 'outro', '', '⚠️ Algo falhou');
SELECT pg_temp.ok((pg_temp.x('avisos_ver', '{}') -> 'resposta' ->> 'total_nao_lidos') = '2', 'Avisos: 2 não lidos, com o texto');
SELECT pg_temp.ok((pg_temp.x('avisos_ver', '{"busca": "contratacao"}') -> 'resposta' -> 'avisos' -> 0 ->> 'texto') LIKE '%Pedido de cancelamento%', 'Avisos: a busca acha pelo texto');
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
-- Chave pública de verdade: a que o vapidPublica() do 02 calcula da chave privada de teste da RFC 6979 (P-256,
-- c9afa9d8...0f6721): 65 bytes, 87 letras em base64url. O vapid_teste.mjs confere a mesma regra com chaves sorteadas.
SELECT pg_temp.ok(rx_push_publica_gravar('BGD-1LolWp0xyWHrdMY1bWjASbiSO2H6bOZpYi5g8p-2eQP-EAi4vJmkGunpVii8ZPLxsgwtfp9Rd6PClNRGIpk'), 'a chave pública de verdade (87 letras) é aceita');
SELECT pg_temp.ok(rx_central_cfg('push_vapid_publica') = 'BGD-1LolWp0xyWHrdMY1bWjASbiSO2H6bOZpYi5g8p-2eQP-EAi4vJmkGunpVii8ZPLxsgwtfp9Rd6PClNRGIpk'
  AND (pg_temp.x('push_chave', '{"endpoint": "https://web.push.apple.com/x"}') -> 'resposta' ->> 'ok') = 'true', 'e fica gravada: a Central entrega a chave (push_chave ok), sem o "ficam prontas em até 1 hora"');
SELECT pg_temp.ok(NOT COALESCE(rx_push_publica_gravar('B' || repeat('A', 85)), false) AND NOT COALESCE(rx_push_publica_gravar('x'), false)
  AND NOT COALESCE(rx_push_publica_gravar('B' || repeat('A', 87)), false), 'chave com o tamanho errado (86 ou 88 letras) é recusada');
-- painel
\i scripts/cenarios/29_painel_dados.sql
SELECT pg_temp.ok((rx_painel_push('push_inscrever', repeat('ab', 32), '{"endpoint": "https://fcm.googleapis.com/fcm/send/abcdefgh", "chave": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}') -> 'resposta' ->> 'ok') = 'true', 'painel: inscrição pela sessão');
INSERT INTO atendimento_chamados (cliente_id, motivo) VALUES ('CLI-PNL-A', 'Quer falar com alguém');
SELECT pg_temp.ok((rx_painel_push('push_resumo', '', '{"endpoint": "https://fcm.googleapis.com/fcm/send/abcdefgh", "chave": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}') -> 'resposta' ->> 'chamados') = '1', 'painel: o resumo só com o número de chamados');
SELECT pg_temp.ok(jsonb_array_length(rx_push_destinos('painel_chamado', 'CLI-PNL-A') -> 'destinos') = 1, 'painel: "Precisa de você" vai aos aparelhos da clínica');
SELECT pg_temp.ok(rx_painel_acao_nivel('push_resumo') = 'todos', 'painel: as ações das notificações valem para todos');
ROLLBACK;
