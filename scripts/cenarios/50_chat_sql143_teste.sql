-- Teste do sql/143 (DEC-291): o chat do site ligado do lado da RXSync, sem a caixa do WhatsApp. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório (o \i).
-- Tudo roda numa transação desfeita no fim; as pessoas, os telefones e as dúvidas são inventados e a URL e a chave da
-- Maria são de mentira.
-- Confere: o chat.iniciado entra na maria_eventos sem tirar os outros tipos e sem repetir (rodando de novo); o pedido sem a
-- caixa é gravado com a base legal do pedido do titular e a frase; o chat.iniciado vai à Maria com whatsapp: true, a base
-- legal, a versão da frase e a hora do pedido; o pedido de antes (com a caixa) segue como era; o "fora do ar" não muda.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/50_chat_sql143_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.g(p_tel text, p_extra jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_chat_pedido_gravar(jsonb_build_object('nome', 'Pessoa Chat', 'telefone', p_tel, 'duvida', 'Funciona com o Reservio?',
    'pagina', '/contratar.html', 'utm_campaign', 'verao') || p_extra) $$;
CREATE FUNCTION pg_temp.lista() RETURNS text[] LANGUAGE sql AS $$
  SELECT string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',') FROM central_config WHERE chave = 'maria_eventos' $$;
DELETE FROM maria_saida; DELETE FROM chat_pedidos;
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave');

-- 1) Ligar: o chat.iniciado entra sem tirar os outros e sem repetir.
SELECT pg_temp.ok('chat.iniciado' = ANY (pg_temp.lista()), 'no banco-modelo, o chat.iniciado já está na maria_eventos');
UPDATE central_config SET valor = 'ficha.iniciada, ficha.concluida,mini_teste.concluido,formulario.enviado' WHERE chave = 'maria_eventos';
\i sql/143_chat_ligado_sem_caixa.sql
SELECT pg_temp.ok(pg_temp.lista() = ARRAY['ficha.iniciada', 'ficha.concluida', 'mini_teste.concluido', 'formulario.enviado', 'chat.iniciado'],
                  'o chat.iniciado entra no fim, os 4 tipos ficam');
\i sql/143_chat_ligado_sem_caixa.sql
SELECT pg_temp.ok((SELECT count(*) FROM unnest(pg_temp.lista()) t WHERE t = 'chat.iniciado') = 1, 'rodando de novo, não repete');
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
\i sql/143_chat_ligado_sem_caixa.sql
SELECT pg_temp.ok(pg_temp.lista() = ARRAY['chat.iniciado'], 'a lista vazia vira só o chat.iniciado');

-- 2) O "fora do ar" não muda: sem a URL e a chave da Maria, fora; com elas, atendendo; um pedido parado há 10 minutos, fora.
SELECT pg_temp.ok(NOT (rx_chat_estado()->>'maria')::boolean, 'ligado, mas sem a URL e a chave da Maria: fora do ar');

-- 3) Sem a caixa: gravado com a base legal do pedido do titular e a frase (na reserva, sem nada na fila).
SELECT pg_temp.ok(pg_temp.g('48900014301')->>'rota' = 'equipe', 'sem a caixa, gravado (rota equipe, fora do ar)');
SELECT pg_temp.ok(pg_temp.g('48900014302', '{"aceite_whatsapp": "false"}')->>'ok' = 'true', 'o aceite_whatsapp da página antiga é ignorado');
SELECT pg_temp.ok((SELECT bool_and(NOT aceite_whatsapp AND aceite_whatsapp_em IS NULL AND aceite_whatsapp_texto IS NULL
                     AND base_legal = 'pedido_do_titular' AND base_legal_texto = 'Vamos continuar pelo WhatsApp.') FROM chat_pedidos),
                  'a base legal e a frase gravadas; as colunas da caixa vazias');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_saida), 'fora do ar, nada na fila da Maria');
SELECT pg_temp.ok(pg_temp.g('4890001', '{}')->>'motivo' = 'campos', 'os campos continuam conferidos');

-- 4) Com a Maria: o chat.iniciado com a base legal verdadeira.
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.invalid'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
SELECT pg_temp.ok((rx_chat_estado()->>'maria')::boolean, 'ligado e com a Maria configurada: atendendo');
SELECT pg_temp.ok(pg_temp.g('48900014303')->>'rota' = 'maria', 'rota maria');
SELECT pg_temp.ok((SELECT s.corpo->'consentimento' = jsonb_build_object('whatsapp', true, 'base_legal', 'pedido_do_titular',
                       'texto_versao', 'pedido-chat-2026-12-v1',
                       'marcado_em', to_char(h.criado_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00')
                       AND s.corpo->'dados'->>'duvida' = 'Funciona com o Reservio?' AND s.corpo->'origem'->>'canal' = 'chat'
                     FROM maria_saida s JOIN chat_pedidos h ON h.codigo = s.ref_externa WHERE s.tipo = 'chat.iniciado'),
                  'o consentimento: whatsapp true, a base legal do pedido do titular, a versão da frase e a hora do pedido');

-- 5) O pedido de antes, com a caixa: segue como era (sem base_legal no envelope).
INSERT INTO chat_pedidos (codigo, telefone, nome, duvida, aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto, base_legal, base_legal_texto, rota)
VALUES ('CHAT-T143A', '48900014304', 'Pessoa Antiga', 'Quanto custa?', true, now(), 'Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela.',
        'consentimento', 'Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela.', 'maria');
SELECT pg_temp.ok(rx_maria_evento('chat.iniciado', 'CHAT-T143A') IS NOT NULL, 'o pedido de antes vai à Maria');
SELECT pg_temp.ok((SELECT corpo->'consentimento'->>'texto_versao' = '2026-12-v1' AND NOT (corpo->'consentimento' ? 'base_legal')
                     FROM maria_saida WHERE ref_externa = 'CHAT-T143A'), 'com o consentimento de antes, sem base_legal');
-- Um pedido sem caixa e sem base legal (não existe pelo 45) não vai.
INSERT INTO chat_pedidos (codigo, telefone, nome, duvida, rota) VALUES ('CHAT-T143B', '48900014305', 'Pessoa B', 'Oi?', 'maria');
SELECT pg_temp.ok(rx_maria_evento('chat.iniciado', 'CHAT-T143B') IS NULL, 'sem caixa e sem base legal, nada vai à Maria');

-- 6) Fora do ar de verdade: um chat.iniciado sem entrega há mais de 10 minutos (a IA que a Maria usa não conta).
UPDATE maria_saida SET criado_em = now() - interval '11 minutes' WHERE tipo = 'chat.iniciado' AND estado = 'pendente';
SELECT pg_temp.ok(NOT (rx_chat_estado()->>'maria')::boolean, 'um pedido sem entrega há 11 minutos: fora do ar');

ROLLBACK;
