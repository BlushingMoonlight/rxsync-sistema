-- Teste do sql/125 (DEC-266): o chat da Maria no site. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados
-- (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; as pessoas, os telefones e as dúvidas são
-- inventados e a URL e a chave da Maria são de mentira.
-- Confere (com o sql/143 por cima: sem a caixa, DEC-291): campos que faltam; desligado, o pedido vai à equipe e nada entra na fila; o limite
-- de 3 por WhatsApp por hora; ligado, o chat.iniciado entra na maria_saida com a dúvida e sem e-mail; a entrega apaga a
-- dúvida e o nome; o chat.iniciado parado há 10 minutos manda o próximo à equipe e o 44 avisa uma vez; o pedido vira lead
-- na Central (h-); a limpeza (30 dias e 6 meses).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/39_chat_sql125_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.g(p_tel text, p_extra jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_chat_pedido_gravar(jsonb_build_object('nome', 'Pessoa Chat', 'telefone', p_tel, 'duvida', 'Funciona com o Reservio?',
    'aceite_whatsapp', 'true', 'pagina', '/contratar.html?t=segredo', 'utm_campaign', 'verao') || p_extra) $$;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave');
DELETE FROM maria_saida; DELETE FROM chat_pedidos; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
UPDATE cadastro SET status = 'Teste antigo' WHERE btrim(COALESCE(status, '')) = 'Lead sem aceite';

-- Com campos faltando, nada é gravado (a caixa saiu no sql/143, DEC-291: o teste 50 confere).
SELECT pg_temp.ok(pg_temp.g('4890000', '{}')->>'motivo' = 'campos', 'WhatsApp curto, motivo campos');
SELECT pg_temp.ok(pg_temp.g('48900000501', '{"duvida": "  "}')->>'motivo' = 'campos', 'sem a dúvida, motivo campos');
SELECT pg_temp.ok(pg_temp.g('48900000501', '{"pagina": "https://outro.site/"}')->>'motivo' = 'campos', 'página que não é do site, motivo campos');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM chat_pedidos), 'nada gravado');

-- Desligado: a reserva.
SELECT pg_temp.ok(NOT (rx_chat_estado()->>'maria')::boolean, 'desligado, a janela abre na reserva');
SELECT pg_temp.ok((SELECT x->>'ok' = 'true' AND x->>'rota' = 'equipe' AND x->>'final' = '0501' AND x->>'codigo' ~ '^CHAT-\d{3,}$'
                     FROM (SELECT pg_temp.g('5548900000501') x) t), 'gravado com o 55, rota equipe, final 0501');
SELECT pg_temp.ok((SELECT telefone = '48900000501' AND pagina = '/contratar.html' AND base_legal_texto = 'Vamos continuar pelo WhatsApp.'
                     AND utm_campaign = 'verao' FROM chat_pedidos), 'o telefone sem o 55, a página sem o ?t= e a frase do servidor (sql/143)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_saida), 'na reserva, nada na fila da Maria');

-- O limite: 3 por WhatsApp por hora; outro WhatsApp passa.
SELECT pg_temp.g('48900000501'); SELECT pg_temp.g('48900000501');
SELECT pg_temp.ok(pg_temp.g('48900000501')->>'motivo' = 'limite', 'o quarto na mesma hora, motivo limite');
SELECT pg_temp.ok(pg_temp.g('48900000502')->>'ok' = 'true', 'outro WhatsApp passa');
UPDATE chat_pedidos SET criado_em = now() - interval '61 minutes' WHERE telefone = '48900000501';
SELECT pg_temp.ok(pg_temp.g('48900000501')->>'ok' = 'true', 'depois de uma hora, passa de novo');
DELETE FROM chat_pedidos;

-- Ligado: a Maria atende.
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.invalid'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
SELECT pg_temp.ok(NOT (rx_chat_estado()->>'maria')::boolean, 'com a Maria configurada mas sem o chat.iniciado na lista, ainda a reserva');
UPDATE central_config SET valor = 'ficha.concluida, chat.iniciado' WHERE chave = 'maria_eventos';
SELECT pg_temp.ok((rx_chat_estado()->>'maria')::boolean, 'com o chat.iniciado na lista, a Maria atende');
SELECT pg_temp.ok(pg_temp.g('48900000601')->>'rota' = 'maria', 'rota maria');
SELECT pg_temp.ok((SELECT corpo->'dados'->>'duvida' = 'Funciona com o Reservio?' AND corpo->'pessoa'->>'telefone' = '5548900000601'
                     AND corpo->'pessoa'->'email' = 'null'::jsonb AND corpo->'origem'->>'canal' = 'chat'
                     AND (corpo->'consentimento'->>'whatsapp')::boolean
                     FROM maria_saida WHERE tipo = 'chat.iniciado'), 'o chat.iniciado na fila, com a dúvida, o telefone com o 55, sem e-mail');

-- A entrega apaga a dúvida e o nome.
SELECT rx_maria_saida_resultado((SELECT evento_id FROM maria_saida WHERE tipo = 'chat.iniciado'), 202, true);
SELECT pg_temp.ok((SELECT entregue_em IS NOT NULL AND duvida IS NULL AND nome IS NULL FROM chat_pedidos WHERE telefone = '48900000601'),
                  'entregue, a dúvida e o nome saem');

-- O chat.iniciado parado: o próximo vai à equipe e o 44 avisa uma vez. Desde o sql/145 (DEC-293), um pedido só derruba
-- o chat com mais de 30 minutos (com 11, segue no ar; o teste 52 cobre a regra inteira).
SELECT pg_temp.g('48900000602');
UPDATE maria_saida SET criado_em = now() - interval '11 minutes' WHERE tipo = 'chat.iniciado' AND estado = 'pendente';
SELECT pg_temp.ok((rx_chat_estado()->>'maria')::boolean, 'com um pedido parado há 11 minutos, ainda no ar (sql/145)');
UPDATE maria_saida SET criado_em = now() - interval '31 minutes' WHERE tipo = 'chat.iniciado' AND estado = 'pendente';
SELECT pg_temp.ok(NOT (rx_chat_estado()->>'maria')::boolean, 'com um pedido parado há 31 minutos, a reserva');
SELECT pg_temp.ok(pg_temp.g('48900000603')->>'rota' = 'equipe', 'o pedido seguinte vai à equipe');
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(duvida = 'Funciona com o Reservio?') FROM rx_chat_atrasados()), 'o 44 acha o atrasado, com a dúvida');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_chat_atrasados()), 'e avisa uma vez só');

-- O pedido vira lead na Central.
SELECT pg_temp.ok((SELECT count(*) FROM rx_leads_fontes() WHERE fonte = 'chat') = 3, 'os três pedidos do chat são fontes de lead');
SELECT pg_temp.ok((SELECT detalhe->>'duvida' = 'Funciona com o Reservio?' AND maria_tipo = 'chat.iniciado' AND origem = 'campanha verao (/contratar.html)'
                     FROM rx_leads_fontes() WHERE fonte = 'chat' AND telefone = '48900000603'), 'o lead mostra a dúvida e a origem');
SELECT pg_temp.ok(rx_lead_resolver('h-' || (SELECT codigo FROM chat_pedidos WHERE telefone = '48900000603')) =
                  (SELECT lead FROM rx_leads_fontes() WHERE fonte = 'chat' AND telefone = '48900000603'), 'o h-CHAT-NNN leva ao lead');

-- A limpeza: a dúvida em 30 dias na reserva, a linha em 6 meses.
UPDATE chat_pedidos SET criado_em = now() - interval '31 days' WHERE telefone = '48900000603';
UPDATE chat_pedidos SET criado_em = now() - interval '7 months' WHERE telefone = '48900000602';
SELECT pg_temp.ok((SELECT (x->>'chat_textos')::int >= 1 AND (x->>'chat_pedidos')::int = 1 FROM (SELECT rx_limpeza_prazos() x) t), 'a limpeza diária conta o chat');
SELECT pg_temp.ok((SELECT duvida IS NULL AND nome IS NULL AND telefone IS NOT NULL FROM chat_pedidos WHERE telefone = '48900000603'), 'em 30 dias, a dúvida e o nome saem e o telefone fica');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM chat_pedidos WHERE telefone = '48900000602'), 'em 6 meses, a linha sai');

ROLLBACK;
