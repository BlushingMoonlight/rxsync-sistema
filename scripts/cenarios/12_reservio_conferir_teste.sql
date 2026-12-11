-- Teste do sql/158 (DEC-311, incidente de 07/12/2026 na agenda com o Reservio), num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; só
-- clínicas e pacientes inventados.
-- Confere: o que a rodada confere (só as consultas ligadas a uma reserva, de 2 horas atrás a 60 dias, as próximas 48 horas
-- de 10 em 10 minutos e as outras de 6 em 6 horas, as mais perto primeiro); o que a conferência grava (ok, sumiu,
-- cancelada, mudou; nada em consulta de outra clínica, já cancelada ou ligada a outra reserva); o sumiço em duas vezes
-- (o primeiro 404 só marca a hora; cancela só depois dela; a reserva que volta tira a marca; a lista só com marcadas leva
-- até 2 testemunhas); a tarefa "conferir" (uma
-- só por consulta; sai quando a conferência dá certo; também sem reserva); a do lembrete que ficou sem conferência; a
-- rodada reservada do 11 (uma de cada vez); a limpeza das correções de mais de 90 dias, de todas as clínicas; o aviso do
-- fim da conferência geral (só números, só quando acaba).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/12_reservio_conferir_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

DELETE FROM cadastro WHERE cliente_id IN ('cf-cli', 'cf-outra');
INSERT INTO cadastro (cliente_id, plano, ativo, token_autoedicao, nome_exibicao, func_reservio) VALUES
  ('cf-cli', 'Gestao', 'SIM', 'CFCLICFCLICFCLICFCLICFCLI01', 'Clínica Conferir', 'SIM'),
  ('cf-outra', 'Gestao', 'SIM', 'CFOUTRACFOUTRACFOUTRACFOU01', 'Clínica Outra', 'SIM');
INSERT INTO integracoes_agenda (cliente_id, plataforma, ativo, business_id, status, ordem, leitura_completa, conectado_em)
VALUES ('cf-cli', 'reservio', true, 'bx1', 'ok', '-createdAt', true, now() - interval '30 days'),
       ('cf-outra', 'reservio', true, 'bx2', 'ok', '-createdAt', true, now() - interval '30 days');
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, externo_plataforma, externo_id, externo_inicio, externo_fim, externo_conferido_em, lembretes_enviados) VALUES
  (98001, 'cf-cli', 'Paciente A', '5548900000001', 'Consulta', now() + interval '3 hours', now() + interval '3 hours 30 minutes', 'confirmado', 'manual', 'reservio', 'rb-1', now() + interval '3 hours', now() + interval '3 hours 30 minutes', NULL, '24'),
  (98002, 'cf-cli', 'Paciente B', '5548900000002', 'Consulta', now() + interval '20 hours', now() + interval '20 hours 30 minutes', 'confirmado', 'manual', 'reservio', 'rb-2', now() + interval '20 hours', now() + interval '20 hours 30 minutes', now() - interval '5 minutes', ''),
  (98003, 'cf-cli', 'Paciente C', '5548900000003', 'Consulta', now() + interval '5 days', now() + interval '5 days 30 minutes', 'confirmado', 'manual', 'reservio', 'rb-3', now() + interval '5 days', now() + interval '5 days 30 minutes', now() - interval '1 hour', ''),
  (98004, 'cf-cli', 'Paciente D', '5548900000004', 'Consulta', now() + interval '6 days', now() + interval '6 days 30 minutes', 'confirmado', 'manual', 'reservio', 'rb-4', now() + interval '6 days', now() + interval '6 days 30 minutes', now() - interval '7 hours', ''),
  (98005, 'cf-cli', 'Paciente E', '5548900000005', 'Consulta', now() + interval '90 days', now() + interval '90 days 30 minutes', 'confirmado', 'manual', 'reservio', 'rb-5', NULL, NULL, NULL, ''),
  (98006, 'cf-cli', 'Paciente F', '5548900000006', 'Consulta', now() + interval '2 days', now() + interval '2 days 30 minutes', 'cancelado', 'manual', 'reservio', 'rb-6', NULL, NULL, NULL, ''),
  (98007, 'cf-cli', 'Paciente G', '5548900000007', 'Consulta', now() + interval '1 day', now() + interval '1 day 30 minutes', 'confirmado', 'manual', NULL, NULL, NULL, NULL, NULL, ''),
  (98008, 'cf-outra', 'Paciente H', '5548900000008', 'Consulta', now() + interval '4 hours', now() + interval '4 hours 30 minutes', 'confirmado', 'manual', 'reservio', 'rb-8', NULL, NULL, NULL, '');

-- 6) o que conferir agora
CREATE TEMP TABLE lista AS SELECT json_array_elements(rx_reservio_a_conferir('cf-cli', 25)) AS c;
SELECT pg_temp.ok((SELECT string_agg(c->>'id', ',') FROM lista) = '98001,98004', 'a conferir: a de 3 h (nunca conferida) e a de 6 dias (há 7 h); não a de 20 h (há 5 min), a de 5 dias (há 1 h), a de 90 dias, a cancelada, a sem reserva nem a de outra clínica');
SELECT pg_temp.ok(json_array_length(rx_reservio_a_conferir('cf-cli', 1)) = 1 AND (rx_reservio_a_conferir('cf-cli', 1) -> 0 ->> 'id') = '98001', 'o limite corta a lista, a mais perto primeiro');

-- 7a) o sumiço em duas vezes
SELECT pg_temp.ok((rx_reservio_conferencia_aplicar('cf-cli', jsonb_build_array(
    jsonb_build_object('id', 98002, 'eid', 'rb-2', 'estado', 'nao_achou', 'espera', 10),
    jsonb_build_object('id', 98003, 'eid', 'rb-3', 'estado', 'nao_achou', 'espera', 60)), 'conferencia')) ->> 'nao_achou' = '2', 'o primeiro 404 só conta');
SELECT pg_temp.ok((SELECT externo_sumiu_confirmar_em = now() + interval '10 minutes' AND status = 'confirmado' FROM agendamentos WHERE id = 98002), 'o primeiro 404 marca a hora (10 minutos) e não cancela');
SELECT pg_temp.ok((SELECT externo_sumiu_confirmar_em = now() + interval '60 minutes' FROM agendamentos WHERE id = 98003), 'no lote suspeito, 60 minutos');
SELECT rx_reservio_conferencia_aplicar('cf-cli', jsonb_build_array(jsonb_build_object('id', 98002, 'eid', 'rb-2', 'estado', 'nao_achou', 'espera', 10)), 'conferencia');
SELECT pg_temp.ok((SELECT externo_sumiu_confirmar_em = now() + interval '10 minutes' FROM agendamentos WHERE id = 98002), 'outro 404 antes da hora não empurra a marca');
SELECT rx_reservio_conferencia_aplicar('cf-cli', jsonb_build_array(jsonb_build_object('id', 98002, 'eid', 'rb-2', 'estado', 'sumiu')), 'conferencia');
SELECT pg_temp.ok((SELECT status = 'confirmado' FROM agendamentos WHERE id = 98002), 'sumiu antes da hora marcada: não cancela');
SELECT rx_reservio_conferencia_aplicar('cf-cli', jsonb_build_array(jsonb_build_object('id', 98003, 'eid', 'rb-3', 'estado', 'ok')), 'conferencia');
SELECT pg_temp.ok((SELECT externo_sumiu_confirmar_em IS NULL FROM agendamentos WHERE id = 98003), 'a reserva que volta tira a marca');
SELECT pg_temp.ok((SELECT count(*) FROM integracao_correcoes WHERE cliente_id = 'cf-cli') = 0, 'nada disso vira correção');
UPDATE agendamentos SET externo_conferido_em = now() - interval '1 day' WHERE id = 98002;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM json_array_elements(rx_reservio_a_conferir('cf-cli', 25)) c WHERE c->>'id' = '98002'), 'antes da hora marcada, a não encontrada não volta à lista');
UPDATE agendamentos SET externo_sumiu_confirmar_em = now() - interval '1 minute' WHERE id = 98002;
UPDATE agendamentos SET externo_conferido_em = now() - interval '5 minutes' WHERE id = 98002;

-- 7b) a lista só com marcadas leva junto até 2 reservas sem marca (as testemunhas da segunda vez)
SAVEPOINT testemunhas;
UPDATE agendamentos SET externo_conferido_em = now() WHERE id = 98008;
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, externo_plataforma, externo_id, externo_inicio, externo_fim, externo_sumiu_confirmar_em) VALUES
  (98009, 'cf-outra', 'Paciente I', '5548900000009', 'Consulta', now() + interval '5 hours', now() + interval '5 hours 30 minutes', 'confirmado', 'manual', 'reservio', 'rb-9', now() + interval '5 hours', now() + interval '5 hours 30 minutes', now() - interval '1 minute');
SELECT pg_temp.ok((SELECT string_agg(c->>'id', ',') FROM json_array_elements(rx_reservio_a_conferir('cf-outra', 25)) c) = '98009,98008', 'só a marcada na lista: vai junto a testemunha, mesmo conferida agora');
UPDATE agendamentos SET externo_sumiu_confirmar_em = now() + interval '5 minutes' WHERE id = 98009;
SELECT pg_temp.ok(json_array_length(rx_reservio_a_conferir('cf-outra', 25)) = 0, 'sem marcada vencida, nenhuma testemunha');
ROLLBACK TO SAVEPOINT testemunhas;

-- 7) gravar a conferência
SELECT pg_temp.ok((rx_reservio_conferencia_aplicar('cf-cli', jsonb_build_array(
    jsonb_build_object('id', 98001, 'eid', 'rb-1', 'estado', 'mudou', 'ini', now() + interval '5 hours', 'fim', now() + interval '5 hours 30 minutes'),
    jsonb_build_object('id', 98002, 'eid', 'rb-2', 'estado', 'sumiu'),
    jsonb_build_object('id', 98003, 'eid', 'rb-3', 'estado', 'cancelada'),
    jsonb_build_object('id', 98004, 'eid', 'rb-4', 'estado', 'ok'),
    jsonb_build_object('id', 98006, 'eid', 'rb-6', 'estado', 'sumiu'),
    jsonb_build_object('id', 98008, 'eid', 'rb-8', 'estado', 'sumiu'),
    jsonb_build_object('id', 98005, 'eid', 'outra-reserva', 'estado', 'sumiu')), 'conferencia'))
  = '{"ok": 1, "mudou": 1, "sumiu": 1, "cancelada": 1, "nao_achou": 0, "desconhecido": 0}'::jsonb, 'a conferência conta só o que mudou de verdade nesta clínica');
SELECT pg_temp.ok((SELECT inicio > now() + interval '4 hours' AND lembretes_enviados = '' AND externo_conferido_em IS NOT NULL FROM agendamentos WHERE id = 98001), 'mudou: horário novo, lembretes recomeçam');
SELECT pg_temp.ok((SELECT status = 'cancelado' AND externo_aviso = 'cancel_plataforma' AND externo_sumiu_confirmar_em IS NULL FROM agendamentos WHERE id = 98002), 'sumiu depois da hora marcada: a consulta sai da agenda, sem virar pendência de cancelar');
SELECT pg_temp.ok((SELECT status = 'cancelado' FROM agendamentos WHERE id = 98003), 'cancelada no Reservio: cancelada aqui');
SELECT pg_temp.ok((SELECT status = 'confirmado' FROM agendamentos WHERE id IN (98005, 98008) GROUP BY status), 'nada muda em consulta ligada a outra reserva nem de outra clínica');
SELECT pg_temp.ok((SELECT string_agg(tipo, ',' ORDER BY agendamento_id) FROM integracao_correcoes WHERE cliente_id = 'cf-cli') = 'mudou,sumiu,cancelada', 'integracao_correcoes: só os códigos e o tipo');

-- 8) a tarefa "conferir"
SELECT pg_temp.ok(rx_reservio_conferir_pendencia('cf-cli', 98004), 'a tarefa "conferir" entra');
SELECT pg_temp.ok(NOT rx_reservio_conferir_pendencia('cf-cli', 98004), 'e não se repete');
SELECT pg_temp.ok(rx_reservio_conferir_pendencia('cf-cli', 98007), 'sem reserva numa clínica com o Reservio: também vira tarefa');
SELECT pg_temp.ok(NOT rx_reservio_conferir_pendencia('cf-cli', 98002), 'consulta cancelada: nada a conferir');
SELECT pg_temp.ok((SELECT count(*) FROM jsonb_array_elements(rx_integracao_pendencias('cf-cli')) p WHERE p->>'tipo' = 'conferir') = 2, 'o painel recebe as tarefas');
-- 8b) o lembrete que o 11 pediu e ficou sem conferência (o 12 falhou ou passou do teto)
UPDATE agendamentos SET externo_conferido_em = now() - interval '1 minute' WHERE id = 98001;
SELECT pg_temp.ok(rx_reservio_lembrete_sem_conferencia(ARRAY[98005]::bigint[]) = 0, 'com o Reservio desligado (sem token), nada');
UPDATE integracoes_agenda SET token_cripto = convert_to('inventado', 'UTF8') WHERE cliente_id IN ('cf-cli', 'cf-outra');
SELECT pg_temp.ok(rx_reservio_lembrete_sem_conferencia(ARRAY[98001, 98005, 98008, 98006]::bigint[]) = 2, 'abre a tarefa da de 90 dias (não conferida) e da de outra clínica; não da conferida agora nem da cancelada');
SELECT pg_temp.ok(rx_reservio_lembrete_sem_conferencia(ARRAY[98005]::bigint[]) = 0, 'e não repete');
SELECT pg_temp.ok(rx_reservio_lembrete_sem_conferencia(NULL) = 0, 'lista vazia não faz nada');
SELECT rx_reservio_conferencia_aplicar('cf-cli', jsonb_build_array(jsonb_build_object('id', 98004, 'eid', 'rb-4', 'estado', 'ok')), 'lembrete');
SELECT pg_temp.ok((SELECT resolvido_por = 'reservio' FROM integracao_pendencias WHERE agendamento_id = 98004 AND tipo = 'conferir'), 'a conferência que dá certo tira a tarefa');

-- 9) o fim da conferência geral
UPDATE integracoes_agenda SET reconferencia_desde = now() - interval '1 minute' WHERE cliente_id = 'cf-cli';
UPDATE integracao_correcoes SET em = now() WHERE cliente_id = 'cf-cli';
UPDATE agendamentos SET externo_conferido_em = now() - interval '2 minutes' WHERE id = 98001;
SELECT pg_temp.ok(rx_reservio_reconferencia_relatorio('cf-cli') IS NULL, 'uma consulta dos próximos 60 dias conferida antes do pedido: o aviso espera (a de 90 dias não conta)');
UPDATE agendamentos SET externo_conferido_em = now() WHERE cliente_id = 'cf-cli' AND status = 'confirmado' AND externo_id IS NOT NULL;
SELECT pg_temp.ok(rx_reservio_reconferencia_relatorio('cf-cli') LIKE '%Sobravam na RXSync (a reserva não existe mais no Reservio): 1%Canceladas no Reservio e ainda marcadas na RXSync: 1%Horário diferente do Reservio: 1%', 'o aviso traz os números');
SELECT pg_temp.ok(rx_reservio_reconferencia_relatorio('cf-cli') NOT LIKE '%Paciente%' AND rx_reservio_reconferencia_relatorio('cf-cli') NOT LIKE '%54890%', 'sem nome nem telefone');
UPDATE integracoes_agenda SET leitura_completa = false WHERE cliente_id = 'cf-cli';
SELECT pg_temp.ok(rx_reservio_reconferencia_relatorio('cf-cli') IS NULL, 'com a releitura das reservas ainda no meio, o aviso espera');
UPDATE integracoes_agenda SET reconferencia_desde = now() - interval '7 hours' WHERE cliente_id = 'cf-cli';
SELECT pg_temp.ok(rx_reservio_reconferencia_relatorio('cf-cli') LIKE '%não terminou em 6 horas%a releitura das reservas não chegou ao fim%a leitura de uma reserva pelo código ainda não deu certo%', 'depois de 6 horas, o aviso sai assim mesmo, dizendo o que faltou');

-- 9b) a limpeza das correções de mais de 90 dias vale para todas as clínicas
INSERT INTO integracao_correcoes (cliente_id, agendamento_id, tipo, origem, em) VALUES ('cf-outra', NULL, 'sumiu', 'conferencia', now() - interval '100 days');
SELECT rx_reservio_conferencia_aplicar('cf-cli', jsonb_build_array(jsonb_build_object('id', 98004, 'eid', 'rb-4', 'estado', 'ok')), 'conferencia');
SELECT pg_temp.ok((SELECT count(*) FROM integracao_correcoes WHERE cliente_id = 'cf-outra') = 0, 'a correção antiga de outra clínica sai');

-- 9c) a rodada do 11, uma de cada vez
DELETE FROM estado_workflows WHERE workflow = 'teste_rodada';
SELECT pg_temp.ok(rx_rodada_reservar('teste_rodada', 8), 'a primeira rodada reserva');
SELECT pg_temp.ok(NOT rx_rodada_reservar('teste_rodada', 8), 'a segunda, ao mesmo tempo, não roda');
UPDATE estado_workflows SET atualizado_em = now() - interval '9 minutes' WHERE workflow = 'teste_rodada';
SELECT pg_temp.ok(rx_rodada_reservar('teste_rodada', 8), 'passados 8 minutos (a rodada que caiu no meio), a próxima roda');

-- 10) a correção sai junto com a consulta (a exclusão do paciente ou a da clínica, rx_clinica_apagar)
SELECT rx_clinica_apagar('cf-cli');
SELECT pg_temp.ok((SELECT count(*) FROM integracao_correcoes WHERE cliente_id = 'cf-cli') = 0, 'apagar a clínica leva as correções junto');

-- 5) o tipo novo é aceito, um inventado não
DO $$ BEGIN
  INSERT INTO integracao_pendencias (cliente_id, tipo, agendamento_id) VALUES ('cf-cli', 'inventado', 98007);
  RAISE EXCEPTION 'ERRO: tipo inventado aceito';
EXCEPTION WHEN check_violation THEN RAISE NOTICE 'ok: tipo inventado recusado'; END $$;
ROLLBACK;
