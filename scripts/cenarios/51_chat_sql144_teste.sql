-- Teste do sql/144 (DEC-291): o chat do site ligado do lado da RXSync. Num banco LOCAL com instalacao/, sql/historico/ e
-- sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório (o \i). Tudo roda numa transação
-- desfeita no fim; a URL e a chave da Maria são de mentira.
-- Confere: o chat.iniciado entra na maria_eventos no fim, sem tirar os outros tipos e sem repetir (rodando de novo); a
-- lista vazia vira só o chat.iniciado; a descrição da chave lista os tipos de hoje; com a Maria configurada, o chat fica
-- no ar e, sem a URL e a chave, fora.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/51_chat_sql144_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.lista() RETURNS text[] LANGUAGE sql AS $$
  SELECT string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',') FROM central_config WHERE chave = 'maria_eventos' $$;
DELETE FROM maria_saida; DELETE FROM chat_pedidos;
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave');

-- 1) No banco-modelo (todos os sql/, com o 144), o chat já está na lista.
SELECT pg_temp.ok('chat.iniciado' = ANY (pg_temp.lista()), 'no banco-modelo, o chat.iniciado já está na maria_eventos');

-- 2) Ligar: entra no fim, sem tirar os outros e sem repetir.
UPDATE central_config SET valor = 'ficha.iniciada, ficha.concluida,mini_teste.concluido,formulario.enviado,cliente.golive' WHERE chave = 'maria_eventos';
\i sql/144_chat_ligar.sql
SELECT pg_temp.ok(pg_temp.lista() = ARRAY['ficha.iniciada', 'ficha.concluida', 'mini_teste.concluido', 'formulario.enviado', 'cliente.golive', 'chat.iniciado'],
                  'o chat.iniciado entra no fim, os outros tipos ficam na mesma ordem');
\i sql/144_chat_ligar.sql
SELECT pg_temp.ok((SELECT count(*) FROM unnest(pg_temp.lista()) t WHERE t = 'chat.iniciado') = 1, 'rodando de novo, não repete');
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
\i sql/144_chat_ligar.sql
SELECT pg_temp.ok(pg_temp.lista() = ARRAY['chat.iniciado'], 'a lista vazia vira só o chat.iniciado');

-- 3) A descrição com os tipos de hoje.
SELECT pg_temp.ok((SELECT bool_and(descricao LIKE '%' || t || '%') FROM central_config,
                          unnest(ARRAY['ficha.iniciada', 'ficha.concluida', 'mini_teste.concluido', 'formulario.enviado', 'chat.iniciado',
                                       'onboarding.parado', 'teste.acabando', 'whatsapp.caiu', 'whatsapp.voltou', 'cliente.golive',
                                       'cliente.cancelamento', 'cliente.parou', 'cobranca.atrasada']) t
                    WHERE chave = 'maria_eventos'), 'a descrição da maria_eventos lista os 13 tipos de hoje');

-- 4) O estado: ligado, sem a URL e a chave da Maria, fora; com elas, no ar; e o pedido vai à Maria.
SELECT pg_temp.ok(NOT (rx_chat_estado()->>'maria')::boolean, 'ligado, mas sem a URL e a chave da Maria: fora do ar');
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.invalid'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
SELECT pg_temp.ok((rx_chat_estado()->>'maria')::boolean, 'ligado e com a Maria configurada: no ar');
SELECT pg_temp.ok(rx_chat_pedido_gravar(jsonb_build_object('nome', 'Pessoa Chat', 'telefone', '48900014401', 'duvida', 'Quanto custa?',
                    'pagina', '/'))->>'rota' = 'maria', 'o pedido vai à Maria (rota maria)');
SELECT pg_temp.ok((SELECT corpo->'consentimento'->>'base_legal' = 'pedido_do_titular' FROM maria_saida WHERE tipo = 'chat.iniciado'),
                  'com a base legal do pedido do titular');

ROLLBACK;
