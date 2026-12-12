-- Teste do sql/195 (DEC-352): a mensagem que chega pela caixa do teste de uma clínica nunca gera o aviso "calada" da
-- DEC-316, nem com a assistente parada pela desconexão; a caixa do WhatsApp dela, parada, continua gerando. Num banco LOCAL
-- com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo numa transação desfeita.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/10_teste_sem_calada_sql195_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.avisos() RETURNS int LANGUAGE sql AS $$
  SELECT count(*)::int FROM central_avisos WHERE cliente_id = 'CLI-T195S' AND tipo LIKE 'calada_%' $$;

INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, data_golive, inbox_id, inbox_id_whatsapp, inbox_id_teste, instancia_evolution, token_autoedicao, pausa_conexao_em)
VALUES ('CLI-T195S', 'Clínica Parada Testando', 'Essencial', 'Ativo', 'NAO', '2026-12-01', '9981', '9981', '9982', 'cli-t195s', 'T195sabcdefghijkmnopqrstuvw', '2026-12-11 18:00');

SELECT rx_mensagem_reservar('9982', 'cw:900001', '7001', 'Channel::WebWidget');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'a mensagem na caixa do teste, com a assistente parada: sem o aviso "calada"');
SELECT rx_mensagem_reservar('9981', 'WAID-T195S-1', '7002', 'Channel::Api');
SELECT pg_temp.ok(pg_temp.avisos() = 1, 'a mensagem na caixa do WhatsApp, com a assistente parada: o aviso "calada" continua');
ROLLBACK;
