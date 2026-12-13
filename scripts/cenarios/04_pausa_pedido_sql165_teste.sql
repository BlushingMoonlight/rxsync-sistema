-- Teste do sql/165 (DEC-317, a pausa a pedido), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o
-- banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: "Pausar a pedido da clínica" (situacao_pausar) da Central grava a pausa_pedido_em; a rx_painel_pode_retomar
-- deixa o painel retomar a pausa do painel e a pausa a pedido, e nunca a suspensão (pela equipe ou por cobrança), o
-- congelamento, o fim do teste, o cancelamento, o contrato encerrado hoje ou a parada sem marca; o cancelamento agendado
-- para depois não impede; o gatilho limpa as três marcas quando a assistente volta a atender, por qualquer caminho (a
-- Central retoma); o aviso de Alertas diz o caminho certo em cada caso.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_pausa_pedido_sql165_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.c(p_cli text) RETURNS cadastro LANGUAGE sql AS $$
  SELECT * FROM cadastro WHERE cliente_id = p_cli ORDER BY row_number LIMIT 1 $$;
CREATE FUNCTION pg_temp.pode(p_cli text) RETURNS boolean LANGUAGE sql AS $$ SELECT rx_painel_pode_retomar(pg_temp.c(p_cli)) $$;
CREATE FUNCTION pg_temp.aviso(p_cli text) RETURNS text LANGUAGE sql AS $$
  SELECT texto FROM central_avisos WHERE cliente_id = p_cli AND tipo = 'calada_inativa' ORDER BY id DESC LIMIT 1 $$;

UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_situacao';   -- a edição da situação ligada, como na Central
INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, inbox_id, inbox_id_whatsapp, instancia_evolution, token_autoedicao)
VALUES ('CLI-T165A', 'Clínica Pedido', 'Essencial', 'Ativo', 'SIM', '9951', '9951', 'cli-t165a', 'T165aabcdefghijkmnopqrstuvw');

-- a Central pausa a pedido: a marca fica, o painel pode retomar
SELECT pg_temp.ok((rx_central_cliente('situacao_pausar', '{"cliente_id":"CLI-T165A","confirmacao":"CONFIRMAR"}', NULL, '10.0.0.1', 'teste') -> 'resposta' ->> 'ok')::boolean, 'Central: pausa a pedido');
SELECT pg_temp.ok((pg_temp.c('CLI-T165A')).ativo = 'NAO' AND (pg_temp.c('CLI-T165A')).pausa_pedido_em ~ '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$', 'a pausa a pedido grava quando (AAAA-MM-DD HH:MM)');
SELECT pg_temp.ok(pg_temp.pode('CLI-T165A'), 'a pausa a pedido: o painel retoma');
SELECT pg_temp.ok((SELECT detalhe #>> '{depois,pausa_pedido_em}' FROM central_registro WHERE evento = 'situacao_pausar' ORDER BY id DESC LIMIT 1) <> '', 'o registro da Central guarda a marca');
SELECT pg_temp.ok(rx_calada_avisar('9951', '', '') AND pg_temp.aviso('CLI-T165A') LIKE '%a pedido da clínica em%"Retomar a assistente"%', 'o aviso de Alertas diz a pausa a pedido e o caminho do painel');

-- as paradas da RXSync: nunca pelo painel, mesmo com a marca de antes
UPDATE cadastro SET status = 'Suspenso', suspensao_motivo = 'equipe' WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(NOT pg_temp.pode('CLI-T165A'), 'suspensa pela equipe: não');
UPDATE cadastro SET suspensao_motivo = 'inadimplencia' WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(NOT pg_temp.pode('CLI-T165A'), 'suspensa por cobrança: não');
UPDATE cadastro SET status = 'Congelado', suspensao_motivo = '' WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(NOT pg_temp.pode('CLI-T165A'), 'congelada: não');
UPDATE cadastro SET status = 'Teste encerrado' WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(NOT pg_temp.pode('CLI-T165A'), 'teste encerrado: não');
UPDATE cadastro SET status = 'Cancelado' WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(NOT pg_temp.pode('CLI-T165A'), 'cancelada: não');
UPDATE cadastro SET status = 'Ativo', cancelar_em = rx_central_hoje()::text WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(NOT pg_temp.pode('CLI-T165A'), 'contrato encerrado hoje (ainda Ativo até o 31): não');
DELETE FROM central_avisos WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(rx_calada_avisar('9951', '', '') AND pg_temp.aviso('CLI-T165A') LIKE '%Não foi pausada pelo painel nem a pedido%"Retomar o atendimento"%', 'encerrado hoje: o aviso não manda ao painel');
UPDATE cadastro SET cancelar_em = (rx_central_hoje() + 20)::text WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(pg_temp.pode('CLI-T165A'), 'cancelamento agendado para depois: retoma');
UPDATE cadastro SET cancelar_em = '' WHERE cliente_id = 'CLI-T165A';
-- o teste grátis que venceu durante a pausa (o 25 só encerra com a assistente no ar): só a RXSync
UPDATE cadastro SET modalidade = 'teste', trial_fim = (rx_central_hoje() - 1)::text WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(NOT pg_temp.pode('CLI-T165A'), 'teste grátis vencido ontem, ainda Ativo: não');
UPDATE cadastro SET trial_fim = rx_central_hoje()::text WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(pg_temp.pode('CLI-T165A'), 'teste grátis no último dia: retoma');
UPDATE cadastro SET modalidade = '', trial_fim = '' WHERE cliente_id = 'CLI-T165A';

-- a Central retoma: o gatilho limpa a marca; uma parada depois, sem marca, não volta pelo painel
SELECT pg_temp.ok((rx_central_cliente('situacao_retomar', '{"cliente_id":"CLI-T165A","confirmacao":"CONFIRMAR"}', NULL, '10.0.0.1', 'teste') -> 'resposta' ->> 'ok')::boolean, 'Central: retoma');
SELECT pg_temp.ok((pg_temp.c('CLI-T165A')).ativo = 'SIM' AND (pg_temp.c('CLI-T165A')).pausa_pedido_em = '' AND (pg_temp.c('CLI-T165A')).pausa_painel_em = '', 'o gatilho limpou as marcas');
UPDATE cadastro SET ativo = 'NAO' WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(NOT pg_temp.pode('CLI-T165A'), 'parada sem marca: não');

-- a pausa do painel continua igual (sql/060)
UPDATE cadastro SET pausa_painel_em = '2026-12-07 22:06', pausa_painel_por = '1' WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok(pg_temp.pode('CLI-T165A'), 'a pausa do painel: o painel retoma');
UPDATE cadastro SET ativo = 'SIM' WHERE cliente_id = 'CLI-T165A';
SELECT pg_temp.ok((pg_temp.c('CLI-T165A')).pausa_painel_em = '' AND (pg_temp.c('CLI-T165A')).pausa_painel_por = '', 'voltou a atender por fora: a marca do painel sai');
ROLLBACK;
