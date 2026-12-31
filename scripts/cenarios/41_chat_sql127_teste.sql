-- Teste do sql/127 (DEC-269): o teto geral do chat avisa uma vez por hora (o 45 manda ao 02), nada vai à fila da Maria, e o
-- índice da contagem por hora existe. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos
-- cenários serve). Tudo roda numa transação desfeita no fim; os telefones são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/41_chat_sql127_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.g(p_tel text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_chat_pedido_gravar(jsonb_build_object('nome', 'Pessoa Chat', 'telefone', p_tel, 'duvida', 'Funciona com o Reservio?',
    'aceite_whatsapp', 'true', 'pagina', '/')) $$;
DELETE FROM maria_saida; DELETE FROM chat_pedidos;
UPDATE estado_workflows SET valor = '{}' WHERE workflow = '45_teto';
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';

SELECT pg_temp.ok(EXISTS (SELECT 1 FROM pg_indexes WHERE indexname = 'chat_pedidos_criado_ix'), 'o índice da contagem por hora existe');

SELECT pg_temp.g('489000009' || lpad(i::text, 2, '0')) FROM generate_series(1, 30) i;
SELECT pg_temp.ok((pg_temp.g('48900000931')->>'avisar')::boolean, 'o primeiro "ocupado" da hora avisa');
SELECT pg_temp.ok(NOT (pg_temp.g('48900000932')->>'avisar')::boolean AND pg_temp.g('48900000933')->>'motivo' = 'ocupado', 'o segundo da mesma hora não avisa');

-- Na hora seguinte (simulada), avisa de novo; sem a linha 45_teto, o aviso a recria.
UPDATE estado_workflows SET valor = jsonb_build_object('hora', '2000-01-01T00') WHERE workflow = '45_teto';
SELECT pg_temp.ok((pg_temp.g('48900000934')->>'avisar')::boolean, 'na hora seguinte, avisa de novo');
DELETE FROM estado_workflows WHERE workflow = '45_teto';
SELECT pg_temp.ok((pg_temp.g('48900000935')->>'avisar')::boolean, 'sem a linha 45_teto, avisa e a recria');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '45_teto' AND chave = 'ultimo'), 'a linha 45_teto voltou');

SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_saida), 'nada vai à fila da Maria (DEC-269)');
SELECT pg_temp.ok((SELECT count(*) FROM chat_pedidos) = 30, 'nenhum pedido acima do teto foi gravado');
ROLLBACK;
