-- Teste do sql/320 (DEC-553): o WhatsApp fora do ar na Central e os "Números que ela não responde", num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/93_central_diz_a_verdade_sql320_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.estado(p text) RETURNS void LANGUAGE sql AS $$
  SELECT rx_central_whatsapp_gravar(jsonb_build_array(jsonb_build_object('cliente_id', 'CLI-T320', 'estado', p))); $$;
CREATE FUNCTION pg_temp.desde_antigo() RETURNS boolean LANGUAGE sql AS $$
  SELECT desde < now() - interval '2 days' FROM central_whatsapp WHERE cliente_id = 'CLI-T320'; $$;
CREATE FUNCTION pg_temp.na_central() RETURNS boolean LANGUAGE sql AS $$
  SELECT rx_central_tela_inicio() #> '{pendencias,whatsapp_fora}' @> '[{"cliente_id": "CLI-T320"}]'; $$;
CREATE FUNCTION pg_temp.numeros(p text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_validar('numeros_sem_ia', p, c, '{}'::jsonb) FROM cadastro c WHERE cliente_id = 'CLI-T320'; $$;
INSERT INTO cadastro (cliente_id, nome_exibicao, ativo, status, modalidade, data_golive, instancia_evolution)
VALUES ('CLI-T320', 'Clínica Modelo', 'SIM', 'Ativo', 'contratado', '2026-11-01', 't320');

-- 1) o "desde"
SELECT pg_temp.estado('close');
UPDATE central_whatsapp SET desde = now() - interval '3 days' WHERE cliente_id = 'CLI-T320';
SELECT pg_temp.estado('connecting');
SELECT pg_temp.ok(pg_temp.desde_antigo(), 'de "close" para "connecting", o desde da queda fica');
SELECT pg_temp.estado('erro');
SELECT pg_temp.ok(pg_temp.desde_antigo(), 'uma leitura com erro não recomeça a queda');
SELECT pg_temp.ok(pg_temp.na_central(), 'fora do ar, aparece no Hoje');

-- 2) a vigia para a assistente (DEC-331), e a pendência fica
SELECT pg_temp.ok(rx_assistente_conexao('CLI-T320', false) = 'parou', 'a queda confirmada para a assistente');
SELECT pg_temp.ok(pg_temp.na_central(), 'parada pela queda, continua no Hoje');
UPDATE cadastro SET pausa_conexao_em = '', pausa_pedido_em = '2026-12-01 10:00' WHERE cliente_id = 'CLI-T320';
SELECT pg_temp.ok(NOT pg_temp.na_central(), 'a pausada a pedido não é pendência de WhatsApp');
SELECT pg_temp.estado('open');
SELECT pg_temp.ok(NOT pg_temp.desde_antigo() AND NOT pg_temp.na_central(), 'voltou: o desde recomeça e a pendência sai');
UPDATE central_whatsapp SET desde = now() - interval '3 days' WHERE cliente_id = 'CLI-T320';
SELECT pg_temp.estado('close');
SELECT pg_temp.ok(NOT pg_temp.desde_antigo(), 'caiu de novo: o desde recomeça');

-- 3) os números
SELECT pg_temp.ok(pg_temp.numeros(E'(48) 90000-0001\n(48) 90000-0002; (48) 90000-0003 / 48 90000-0004, 5548900000005') ->> 'valor'
  = '48900000001,48900000002,48900000003,48900000004,5548900000005', 'linha, ponto e vírgula e barra também separam');
SELECT pg_temp.ok((pg_temp.numeros('48900000001 48900000002') ->> 'ok')::boolean IS FALSE, 'dois números colados são recusados');
SELECT pg_temp.ok((pg_temp.numeros('90000-0001') ->> 'ok')::boolean IS FALSE, 'número sem DDD é recusado');
SELECT pg_temp.ok((pg_temp.numeros('') ->> 'ok')::boolean AND pg_temp.numeros('') ->> 'valor' = '', 'vazio continua valendo');
DO $$ BEGIN RAISE NOTICE 'sql/320: conferências ok'; END $$;
ROLLBACK;
