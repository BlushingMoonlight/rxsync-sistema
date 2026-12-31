-- Teste do sql/126 (DEC-266): a letra h- do chat nas marcas dos leads e o teto de 30 pedidos do chat por hora no total.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, os telefones e as dúvidas são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/40_chat_sql126_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.g(p_tel text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_chat_pedido_gravar(jsonb_build_object('nome', 'Pessoa Chat', 'telefone', p_tel, 'duvida', 'Funciona com o Reservio?',
    'aceite_whatsapp', 'true', 'pagina', '/')) $$;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM chat_pedidos; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
UPDATE cadastro SET status = 'Teste antigo' WHERE btrim(COALESCE(status, '')) = 'Lead sem aceite';

-- A letra de cada fonte.
SELECT pg_temp.ok(rx_lead_fref('pedido', '7') = 'p-7' AND rx_lead_fref('teste', '9') = 't-9'
                  AND rx_lead_fref('cadastro', 'CLI-001') = 'c-CLI-001' AND rx_lead_fref('chat', 'CHAT-001') = 'h-CHAT-001',
                  'p-, t-, c- e h- (o chat não é mais c-)');

-- O lead do chat leva a referência h- e a marca "Já respondi" grava h-.
SELECT pg_temp.g('48900000601');
SELECT pg_temp.ok((SELECT 'h-' || codigo FROM chat_pedidos) = ANY ((SELECT refs FROM rx_leads() LIMIT 1)::text[]), 'o lead do chat tem a referência h-CHAT-');
SELECT pg_temp.ok(rx_lead_resolver('h-' || (SELECT codigo FROM chat_pedidos)) = (SELECT lead FROM rx_leads() LIMIT 1),
                  'o link h- do e-mail abre o mesmo lead');

-- Uma marca antiga com c-CHAT- (o que o sql/125 gravava) vira h-CHAT- com o UPDATE do sql/126, e o lead fica "Em conversa".
INSERT INTO leads_marcas (lead, estado, por, fontes)
  SELECT lead, 'conversa', 'teste', ARRAY['c-' || (SELECT codigo FROM chat_pedidos)] FROM rx_leads() LIMIT 1;
UPDATE leads_marcas
   SET fontes = ARRAY(SELECT CASE WHEN x LIKE 'c-CHAT-%' THEN 'h-' || substr(x, 3) ELSE x END FROM unnest(fontes) x)
 WHERE EXISTS (SELECT 1 FROM unnest(fontes) x WHERE x LIKE 'c-CHAT-%');
SELECT pg_temp.ok((SELECT fontes[1] LIKE 'h-CHAT-%' FROM leads_marcas), 'a marca antiga passa a h-CHAT-');
SELECT pg_temp.ok((SELECT estado FROM rx_leads() LIMIT 1) = 'conversa', 'o lead do chat fica Em conversa com a marca');
SELECT pg_temp.ok(rx_leads_marcas_limpar() = 0, 'a limpeza não apaga a marca do chat que ainda tem o pedido');

-- O teto geral: 30 pedidos por hora no total, de WhatsApps diferentes.
DELETE FROM leads_marcas; DELETE FROM chat_pedidos;
SELECT pg_temp.g('489000007' || lpad(i::text, 2, '0')) FROM generate_series(1, 30) i;
SELECT pg_temp.ok((SELECT count(*) FROM chat_pedidos) = 30, '30 pedidos na hora passam');
SELECT pg_temp.ok(pg_temp.g('48900000799')->>'motivo' = 'ocupado', 'o 31º na mesma hora, de outro WhatsApp, motivo ocupado');
SELECT pg_temp.ok((SELECT count(*) FROM chat_pedidos) = 30, 'o 31º não foi gravado');
UPDATE chat_pedidos SET criado_em = now() - interval '61 minutes';
SELECT pg_temp.ok(pg_temp.g('48900000799')->>'ok' = 'true', 'uma hora depois, passa de novo');
ROLLBACK;
