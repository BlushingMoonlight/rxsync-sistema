-- Teste do sql/177 (DEC-331, conectou, responde), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o
-- banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: desconectar para (ativo NAO, com a marca da conexão); reconectar volta sozinho, sem botão; a clínica pausada
-- de propósito (a Central a pedido, o painel, a pausa da RXSync, a suspensão, o fim do teste, o contrato encerrado)
-- nunca liga com a reconexão; a falha geral do nosso lado e a oscilação não param ninguém; a marca do Merge deixa
-- parada a clínica conectada que já estava parada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/23_conectou_responde_sql177_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.ativo(p_cli text) RETURNS text LANGUAGE sql AS $$
  SELECT ativo FROM cadastro WHERE cliente_id = p_cli ORDER BY row_number LIMIT 1 $$;
CREATE FUNCTION pg_temp.lote(p_cli text, p_estado jsonb, p_geral boolean DEFAULT false) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_assistente_conexao_lote(jsonb_build_object(p_cli, p_estado), p_geral) $$;

UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_situacao';
INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, data_golive, inbox_id, inbox_id_whatsapp, instancia_evolution, token_autoedicao)
VALUES ('CLI-T177A', 'Clínica Conecta', 'Essencial', 'Ativo', 'SIM', '2026-12-01', '9971', '9971', 'cli-t177a', 'T177aabcdefghijkmnopqrstuvw'),
       ('CLI-T177B', 'Clínica Parada', 'Essencial', 'Ativo', 'NAO', '2026-12-01', '9972', '9972', 'cli-t177b', 'T177babcdefghijkmnopqrstuvw');

-- desconectar para
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":1,"estado":"close","avisado":false}') ->> 'parou' = '0' AND pg_temp.ativo('CLI-T177A') = 'SIM', 'oscilação (queda ainda não confirmada): não para');
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":3,"estado":"close","avisado":true}', true) ->> 'parou' = '0' AND pg_temp.ativo('CLI-T177A') = 'SIM', 'problema geral do nosso lado: não para');
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":3,"estado":"erro","avisado":true}') ->> 'parou' = '0' AND pg_temp.ativo('CLI-T177A') = 'SIM', 'a Evolution sem resposta (erro): não para');
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":3,"estado":"close","avisado":true}') ->> 'parou' = '1' AND pg_temp.ativo('CLI-T177A') = 'NAO', 'desconectou (queda confirmada): para');
SELECT pg_temp.ok((SELECT pausa_conexao_em FROM cadastro WHERE cliente_id = 'CLI-T177A') ~ '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$', 'a marca da conexão fica');
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":1,"estado":"close","precisa_ler":true,"avisado":true}') ->> 'parou' = '0', 'já parada: igual');

-- reconectar volta, sem botão
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '1' AND pg_temp.ativo('CLI-T177A') = 'SIM', 'reconectou: volta sozinha');
SELECT pg_temp.ok((SELECT pausa_conexao_em FROM cadastro WHERE cliente_id = 'CLI-T177A') = '', 'a marca da conexão sai');
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0', 'já atendendo: igual');

-- a pausa de propósito nunca liga com a reconexão
SELECT pg_temp.ok((rx_central_cliente('situacao_pausar', '{"cliente_id":"CLI-T177A","confirmacao":"CONFIRMAR"}', NULL, '10.0.0.1', 'teste') -> 'resposta' ->> 'ok')::boolean, 'Central: pausa a pedido');
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0' AND pg_temp.ativo('CLI-T177A') = 'NAO', 'a pausa a pedido conectada: fica parada');
-- a pausa a pedido que chega com a clínica desconectada (marca da conexão de antes): também fica parada
UPDATE cadastro SET pausa_conexao_em = '2026-12-10 14:20' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0' AND pg_temp.ativo('CLI-T177A') = 'NAO', 'a pausa a pedido com a marca da conexão: fica parada');
UPDATE cadastro SET pausa_pedido_em = '', pausa_painel_em = '2026-12-10 15:00' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0', 'a pausa do painel: fica parada');
UPDATE cadastro SET pausa_painel_em = '', pausa_central_em = '2026-12-10 15:00' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0', 'a pausa da RXSync (Central ou Jean): fica parada');
UPDATE cadastro SET pausa_central_em = '', status = 'Suspenso' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0', 'suspensa: fica parada');
UPDATE cadastro SET status = 'Teste encerrado' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0', 'teste encerrado: fica parada');
UPDATE cadastro SET status = 'Em teste', modalidade = 'teste', trial_fim = (rx_central_hoje() - 1)::text WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0', 'teste vencido: fica parada');
UPDATE cadastro SET status = 'Ativo', modalidade = '', trial_fim = '', cancelar_em = rx_central_hoje()::text WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0', 'contrato encerrado hoje: fica parada');
UPDATE cadastro SET cancelar_em = '' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '1' AND pg_temp.ativo('CLI-T177A') = 'SIM', 'sem nenhuma pausa de propósito: volta');

-- a parada sem marca (a de antes do sql/177) nunca liga com a reconexão
SELECT pg_temp.ok(pg_temp.lote('CLI-T177B', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0' AND pg_temp.ativo('CLI-T177B') = 'NAO', 'parada sem a marca da conexão: fica parada');

-- a marca do Merge (o item 4 do sql/177, de novo): a conectada e parada ganha a pausa da RXSync; a atendendo, não
UPDATE cadastro SET pausa_central_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI')
 WHERE upper(btrim(COALESCE(ativo, ''))) <> 'SIM' AND btrim(COALESCE(status, '')) IN ('Ativo', 'Em teste')
   AND btrim(COALESCE(data_golive, '')) <> '' AND btrim(COALESCE(pausa_central_em, '')) = '';
SELECT pg_temp.ok((SELECT pausa_central_em FROM cadastro WHERE cliente_id = 'CLI-T177B') <> '' AND (SELECT pausa_central_em FROM cadastro WHERE cliente_id = 'CLI-T177A') = '', 'a marca do Merge: só a parada');

-- a Central retoma: a marca sai, e a próxima desconexão volta a parar e religar sozinha
SELECT pg_temp.ok((rx_central_cliente('situacao_retomar', '{"cliente_id":"CLI-T177B","confirmacao":"CONFIRMAR"}', NULL, '10.0.0.1', 'teste') -> 'resposta' ->> 'ok')::boolean, 'Central: "Retomar o atendimento"');
SELECT pg_temp.ok(pg_temp.ativo('CLI-T177B') = 'SIM' AND (SELECT pausa_central_em FROM cadastro WHERE cliente_id = 'CLI-T177B') = '', 'retomada pela Central: a marca sai');
SELECT pg_temp.ok(rx_assistente_conexao('CLI-NAO-EXISTE', true) = 'igual', 'a clínica que não existe: igual, sem erro');

-- a mensagem que chega na reconexão, antes de a vigia religar, espera; a da clínica pausada de propósito, não
UPDATE cadastro SET pausa_central_em = '', ativo = 'NAO', pausa_conexao_em = '2026-12-10 14:20' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(rx_espera_guardar('9971', '501', 'WAID:T177X', ''), 'parada pela desconexão: a mensagem espera');
UPDATE cadastro SET pausa_pedido_em = '2026-12-10 15:00' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(NOT rx_espera_guardar('9971', '502', 'WAID:T177Y', ''), 'pausada a pedido: não espera');
UPDATE cadastro SET pausa_pedido_em = '' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '1', 'a vigia religa');
SELECT pg_temp.ok(rx_espera_conferir('9971', '501', 'WAID:T177X') ->> 'acao' = 'responder', 'religada: a mensagem que esperou é respondida');

-- o painel diz a parada da desconexão com motivo próprio (nunca "rxsync"), sem retomar pela clínica
UPDATE cadastro SET ativo = 'NAO', pausa_conexao_em = '2026-12-10 14:20' WHERE cliente_id = 'CLI-T177A';
CREATE FUNCTION pg_temp.pausa(p_acao text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_painel_pausa(p_acao, jsonb_populate_record(NULL::painel_usuarios, '{"cliente_id":"CLI-T177A","papel":"dono"}'), '10.0.0.1', 'teste') -> 'resposta' $$;
SELECT pg_temp.ok(pg_temp.pausa('assistente_estado') ->> 'pausa_motivo' = 'desconectado' AND NOT (pg_temp.pausa('assistente_estado') ->> 'pode_retomar')::boolean, 'painel: motivo desconectado, sem retomar');
-- sql/180 (DEC-334): o painel não retoma mais; a recusa diz que ela volta sozinha com a conexão
SELECT pg_temp.ok(NOT (pg_temp.pausa('assistente_retomar') ->> 'ok')::boolean AND pg_temp.pausa('assistente_retomar') ->> 'mensagem' LIKE 'O painel não pausa nem retoma a assistente%' AND pg_temp.ativo('CLI-T177A') = 'NAO', 'painel: o retomar é recusado e não liga');
UPDATE cadastro SET pausa_central_em = '2026-12-10 15:00' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(pg_temp.pausa('assistente_estado') ->> 'pausa_motivo' = 'rxsync', 'painel: a pausa da RXSync continua rxsync');

-- pausar de propósito a clínica parada só pela desconexão: a Central aceita (o painel não pausa mais, sql/180), e a reconexão não liga
UPDATE cadastro SET ativo = 'NAO', pausa_central_em = '', pausa_pedido_em = '', pausa_painel_em = '', pausa_conexao_em = '2026-12-10 14:20' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok((rx_central_cliente('situacao_pausar', '{"cliente_id":"CLI-T177A","confirmacao":"CONFIRMAR"}', NULL, '10.0.0.1', 'teste') -> 'resposta' ->> 'ok')::boolean, 'Central: pausa a pedido a clínica desconectada');
SELECT pg_temp.ok((SELECT pausa_pedido_em <> '' AND pausa_conexao_em = '' FROM cadastro WHERE cliente_id = 'CLI-T177A'), 'a pausa a pedido grava, a marca da conexão sai');
SELECT pg_temp.ok(pg_temp.lote('CLI-T177A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0' AND pg_temp.ativo('CLI-T177A') = 'NAO', 'pausada a pedido desconectada: reconectar não liga');
UPDATE cadastro SET pausa_pedido_em = '', pausa_conexao_em = '2026-12-10 14:20' WHERE cliente_id = 'CLI-T177A';
-- sql/180 (DEC-334): o painel não pausa mais; a desconectada segue com a marca da conexão
SELECT pg_temp.ok(NOT (pg_temp.pausa('assistente_estado') ->> 'pode_pausar')::boolean, 'painel: desconectada, sem pausar');
SELECT pg_temp.ok(NOT (pg_temp.pausa('assistente_pausar') ->> 'ok')::boolean, 'painel: o pausar é recusado');
SELECT pg_temp.ok((SELECT pausa_painel_em = '' AND pausa_conexao_em <> '' FROM cadastro WHERE cliente_id = 'CLI-T177A'), 'painel: nada grava, a marca da conexão fica');
-- a pausa da RXSync (a marca do Merge) nunca volta pelo painel, nem com a marca do painel
UPDATE cadastro SET pausa_central_em = '2026-12-10 15:00' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(NOT rx_painel_pode_retomar((SELECT c FROM cadastro c WHERE cliente_id = 'CLI-T177A')) AND NOT (pg_temp.pausa('assistente_retomar') ->> 'ok')::boolean, 'a pausa da RXSync: o painel não retoma');

-- a espera da reconexão: 25 conversas velhas do histórico e depois 1 nova; a nova é guardada
UPDATE cadastro SET pausa_central_em = '', pausa_painel_em = '', pausa_conexao_em = '2026-12-10 14:20' WHERE cliente_id = 'CLI-T177A';
DELETE FROM estado_workflows WHERE workflow = '10_espera';
SELECT rx_espera_guardar('9971', 'v' || g, 'WAID:VELHA' || g, '') FROM generate_series(1, 25) g;
UPDATE estado_workflows SET atualizado_em = now() - interval '1 minute' WHERE workflow = '10_espera';
SELECT pg_temp.ok(rx_espera_guardar('9971', 'nova', 'WAID:NOVA', ''), 'reconexão: a mensagem nova depois de 25 velhas é guardada');
SELECT pg_temp.ok((SELECT count(*) FROM estado_workflows WHERE workflow = '10_espera' AND chave LIKE '9971|%') = 20, 'a espera continua com no máximo 20 por caixa');
UPDATE cadastro SET pausa_conexao_em = '', pausa_pedido_em = '2026-12-10 15:00' WHERE cliente_id = 'CLI-T177A';
SELECT pg_temp.ok(NOT rx_espera_guardar('9971', 'outra', 'WAID:OUTRA', ''), 'pausada a pedido: não espera');

ROLLBACK;
