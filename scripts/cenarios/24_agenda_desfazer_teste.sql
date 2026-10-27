-- Teste do sql/066 (S10 e S13 da #203): desfazer o cancelamento de uma consulta (rx_agenda_cancelamento_desfazer) e as
-- duas ações novas no nível do painel, num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo
-- dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: volta a confirmada com o horário livre e no futuro, sem mudar lembretes, presença nem pagamento; recusa o que
-- é de outra clínica, não está cancelado, é bloqueio, veio do Reservio, já passou, tem o horário ocupado (no modo
-- médicos, só pelo mesmo médico) ou tem a vaga oferecida agora à lista de espera; a equipe pode as duas ações.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/24_agenda_desfazer_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/10_pagamento_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.desf(p_cli text, p_id bigint) RETURNS json LANGUAGE sql AS $$ SELECT rx_agenda_cancelamento_desfazer(p_cli, p_id, 'painel') $$;

-- 1) o caminho certo: a 9601 (pag-ess) cancelada pela equipe volta a confirmada; o resto fica como estava
UPDATE agendamentos SET lembretes_enviados = '24', presenca_confirmada = true, pago_em = now(), pago_origem = 'painel' WHERE id = 9601;
UPDATE agendamentos SET status = 'cancelado', visto = true, alterado_por = 'painel', alterado_em = now() - interval '1 hour' WHERE id = 9601;
SELECT pg_temp.ok((pg_temp.desf('pag-ess', 9601)->>'ok')::boolean, 'desfazer: ok');
SELECT pg_temp.ok(status = 'confirmado' AND visto AND alterado_por = 'painel' AND alterado_em > now() - interval '1 minute'
  AND lembretes_enviados = '24' AND presenca_confirmada AND pago_em IS NOT NULL, 'volta a confirmada; lembretes, presença e pagamento como estavam')
  FROM agendamentos WHERE id = 9601;
SELECT pg_temp.ok(pg_temp.desf('pag-ess', 9601)->>'motivo' = 'nao_cancelada', 'de novo: "não está cancelada"');

-- 2) outra clínica não desfaz
UPDATE agendamentos SET status = 'cancelado' WHERE id = 9601;
SELECT pg_temp.ok(pg_temp.desf('pag-ges', 9601)->>'motivo' = 'nao_achei', 'outra clínica: não acha')
  , pg_temp.ok((SELECT status FROM agendamentos WHERE id = 9601) = 'cancelado', 'outra clínica: nada muda');

-- 3) horário ocupado por outra consulta ou por um bloqueio
INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por)
  SELECT 'pag-ess', 'Outra Pessoa', '11900000001', 'Consulta', inicio, fim, 'confirmado', 'manual' FROM agendamentos WHERE id = 9601;
SELECT pg_temp.ok(pg_temp.desf('pag-ess', 9601)->>'motivo' = 'ocupado', 'horário com outra consulta: recusa');
UPDATE agendamentos SET servico = 'BLOQUEIO', nome_paciente = '' WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Outra Pessoa';
SELECT pg_temp.ok(pg_temp.desf('pag-ess', 9601)->>'motivo' = 'ocupado', 'horário bloqueado: recusa');
DELETE FROM agendamentos WHERE cliente_id = 'pag-ess' AND servico = 'BLOQUEIO';

-- 4) vaga oferecida agora à lista de espera
INSERT INTO fila_espera (cliente_id, conversa_id, nome, telefone, status, vaga_inicio, vaga_fim, expira_em)
  SELECT 'pag-ess', 9999, 'Fila Teste', '11900000002', 'oferecida', inicio, fim, now() + interval '30 minutes' FROM agendamentos WHERE id = 9601;
SELECT pg_temp.ok(pg_temp.desf('pag-ess', 9601)->>'motivo' = 'oferecida', 'vaga oferecida à lista de espera: recusa');
UPDATE fila_espera SET status = 'aguardando', vaga_inicio = NULL, vaga_fim = NULL WHERE cliente_id = 'pag-ess';

-- 5) já passou, bloqueio e Reservio
UPDATE agendamentos SET inicio = now() - interval '2 hours', fim = now() - interval '90 minutes' WHERE id = 9601;
SELECT pg_temp.ok(pg_temp.desf('pag-ess', 9601)->>'motivo' = 'passou', 'horário que já passou: recusa');
UPDATE agendamentos SET inicio = now() + interval '3 days', fim = now() + interval '3 days 30 min', servico = 'BLOQUEIO' WHERE id = 9601;
SELECT pg_temp.ok(pg_temp.desf('pag-ess', 9601)->>'motivo' = 'bloqueio', 'bloqueio desfeito não volta por aqui');
UPDATE agendamentos SET servico = 'Consulta', origem_externa = 'reservio' WHERE id = 9601;
SELECT pg_temp.ok(pg_temp.desf('pag-ess', 9601)->>'motivo' = 'reservio', 'consulta do Reservio: recusa');
UPDATE agendamentos SET origem_externa = NULL WHERE id = 9601;

-- 6) modo médicos (pag-ges): outra consulta no mesmo horário, mas de outro médico, não ocupa
UPDATE agendamentos SET status = 'cancelado' WHERE id = 9602;
INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, medico_id)
  SELECT 'pag-ges', 'Com o Dr. Bruno', '11900000003', 'Consulta', inicio, fim, 'confirmado', 'manual', 9702 FROM agendamentos WHERE id = 9602;
SELECT pg_temp.ok((pg_temp.desf('pag-ges', 9602)->>'ok')::boolean, 'modo médicos: o horário do outro médico não ocupa');

-- 7) a equipe pode as duas ações novas (e o dono também)
SELECT pg_temp.ok(rx_painel_acao_nivel('agenda_visto_desfazer') = 'todos' AND rx_painel_acao_nivel('agenda_cancelar_desfazer') = 'todos'
  AND rx_painel_acao_nivel('agenda_cancelar') = 'todos' AND rx_painel_acao_nivel('equipe_convidar') = 'dono', 'níveis: as duas ações são de todos; o resto não mudou');

DO $$ BEGIN RAISE NOTICE 'sql/066: conferências ok'; END $$;
ROLLBACK;
