-- Teste do sql/188 (DEC-344): o chat que vem do "Fale com o suporte" chega à Maria com a origem.canal "suporte". Num banco
-- LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do
-- repositório. Tudo roda numa transação desfeita no fim; as pessoas, os telefones e as dúvidas são inventados e a URL e a
-- chave da Maria são de mentira.
-- Confere: o pedido com a origem "suporte" grava a origem e manda o canal "suporte"; o pedido sem origem segue com o canal
-- "chat"; outra origem qualquer não passa (fica o canal "chat"); a base legal do pedido do titular não muda.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/62_chat_suporte_sql188_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.g(p_tel text, p_extra jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_chat_pedido_gravar(jsonb_build_object('nome', 'Pessoa Suporte', 'telefone', p_tel, 'duvida', 'Como mudo o horário da agenda?',
    'pagina', '/') || p_extra) $$;
DELETE FROM maria_saida; DELETE FROM chat_pedidos;
UPDATE central_config SET valor = 'chat.iniciado' WHERE chave = 'maria_eventos';
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.invalid'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;

-- 1) Do suporte: a origem gravada e o canal "suporte".
SELECT pg_temp.ok((pg_temp.g('48900000801', '{"origem": "suporte"}')->>'rota') = 'maria', 'o pedido do suporte vai à Maria');
SELECT pg_temp.ok((SELECT origem FROM chat_pedidos WHERE telefone = '48900000801') = 'suporte', 'a origem suporte gravada');
SELECT pg_temp.ok((SELECT s.corpo->'origem'->>'canal' FROM maria_saida s JOIN chat_pedidos h ON h.codigo = s.ref_externa
                   WHERE h.telefone = '48900000801') = 'suporte', 'o chat.iniciado com o canal suporte');
SELECT pg_temp.ok((SELECT s.corpo->'consentimento'->>'base_legal' FROM maria_saida s JOIN chat_pedidos h ON h.codigo = s.ref_externa
                   WHERE h.telefone = '48900000801') = 'pedido_do_titular', 'a base legal não muda');

-- 2) O chat comum: sem origem, o canal "chat".
SELECT pg_temp.g('48900000802');
SELECT pg_temp.ok((SELECT origem IS NULL FROM chat_pedidos WHERE telefone = '48900000802'), 'o chat comum sem origem');
SELECT pg_temp.ok((SELECT s.corpo->'origem'->>'canal' FROM maria_saida s JOIN chat_pedidos h ON h.codigo = s.ref_externa
                   WHERE h.telefone = '48900000802') = 'chat', 'o chat comum com o canal chat');

-- 3) Outra origem qualquer não passa.
SELECT pg_temp.g('48900000803', '{"origem": "venda"}');
SELECT pg_temp.ok((SELECT origem IS NULL FROM chat_pedidos WHERE telefone = '48900000803'), 'outra origem não é gravada');
SELECT pg_temp.ok((SELECT s.corpo->'origem'->>'canal' FROM maria_saida s JOIN chat_pedidos h ON h.codigo = s.ref_externa
                   WHERE h.telefone = '48900000803') = 'chat', 'outra origem fica com o canal chat');
ROLLBACK;
