-- Teste do sql/167 (DEC-320, os riscos menores da consulta cancelada que a equipe excluiu, DEC-313), num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no
-- fim; só clínicas e pacientes inventados.
-- Confere: a hora do cancelamento nunca vazia (a consulta de linha antiga excluída guarda a hora da exclusão); o nome na
-- tarefa que fica sem a consulta (a aberta e a nova) e no painel (rx_integracao_pendencias); a limpeza pelo 03
-- (rx_limpeza_prazos e rx_integracao_limpar) também na clínica com a integração desligada: a guardada sem código 2 dias
-- depois do horário, a com código só 400 dias depois da exclusão, a tarefa resolvida há mais de 30 dias e o nome da
-- tarefa resolvida há mais de 1 dia; a chave do telefone da guardada que ganhou o código; a tarefa sem a consulta com o
-- horário passado há mais de 30 dias.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/12_reservio_excluidas_sql167_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

DELETE FROM cadastro WHERE cliente_id IN ('lx-ativa', 'lx-parada');
INSERT INTO cadastro (cliente_id, plano, ativo, token_autoedicao, nome_exibicao, func_reservio) VALUES
  ('lx-ativa', 'Gestao', 'SIM', 'LXATIVALXATIVALXATIVALXATI01', 'Clínica Ativa', 'SIM'),
  ('lx-parada', 'Gestao', 'NAO', 'LXPARADALXPARADALXPARADALX01', 'Clínica Parada', 'SIM');
INSERT INTO integracoes_agenda (cliente_id, plataforma, ativo, business_id, status, ordem, leitura_completa, conectado_em)
VALUES ('lx-ativa', 'reservio', true, 'bl1', 'ok', '-createdAt', true, now() - interval '30 days'),
       ('lx-parada', 'reservio', false, 'bl2', 'erro', '-createdAt', true, now() - interval '30 days');

-- 1) a hora do cancelamento nunca vazia
SELECT pg_temp.ok((SELECT is_nullable = 'NO' FROM information_schema.columns WHERE table_name = 'integracao_reservas_excluidas' AND column_name = 'cancelado_em'),
  'integracao_reservas_excluidas.cancelado_em não aceita vazio');
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, alterado_por, alterado_em) VALUES
  (97001, 'lx-ativa', 'Paciente Antiga', '5548911110001', 'Consulta', now() + interval '2 days', now() + interval '2 days 30 minutes', 'cancelado', 'manual', 'painel', NULL);
DELETE FROM agendamentos WHERE id = 97001;
SELECT pg_temp.ok((SELECT cancelado_em BETWEEN now() - interval '1 minute' AND now() + interval '1 minute' FROM integracao_reservas_excluidas
                    WHERE cliente_id = 'lx-ativa' AND externo_id IS NULL AND tel_chave = rx_tel_chave('5548911110001')),
  'a cancelada de linha antiga (sem a hora do cancelamento) excluída guarda a hora da exclusão, não vazio');

-- 2) o nome na tarefa que fica sem a consulta
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, alterado_por, alterado_em,
                          externo_plataforma, externo_id, externo_inicio, externo_fim, externo_aviso) VALUES
  (97002, 'lx-ativa', 'Paciente Com Tarefa', '5548911110002', 'Consulta', now() + interval '3 days', now() + interval '3 days 30 minutes', 'cancelado', 'manual', 'ia', now() - interval '1 hour',
   'reservio', 'rl-2', now() + interval '3 days', now() + interval '3 days 30 minutes', 'cancel_avisado'),
  (97003, 'lx-ativa', 'Paciente Sem Tarefa', '5548911110003', 'Consulta', now() + interval '4 days', now() + interval '4 days 30 minutes', 'cancelado', 'manual', 'painel', now() - interval '1 hour',
   'reservio', 'rl-3', now() + interval '4 days', now() + interval '4 days 30 minutes', NULL);
INSERT INTO integracao_pendencias (cliente_id, plataforma, tipo, agendamento_id, externo_id, inicio, fim, quem)
VALUES ('lx-ativa', 'reservio', 'cancelar', 97002, 'rl-2', now() + interval '3 days', now() + interval '3 days 30 minutes', 'paciente');
DELETE FROM agendamentos WHERE id IN (97002, 97003);
SELECT pg_temp.ok((SELECT agendamento_id IS NULL AND nome_paciente = 'Paciente Com Tarefa' FROM integracao_pendencias WHERE cliente_id = 'lx-ativa' AND externo_id = 'rl-2'),
  'a tarefa aberta fica sem a consulta e com o nome do paciente');
SELECT pg_temp.ok((SELECT nome_paciente = 'Paciente Sem Tarefa' AND quem = 'equipe' FROM integracao_pendencias WHERE cliente_id = 'lx-ativa' AND externo_id = 'rl-3'),
  'a tarefa nova (não havia) nasce com o nome do paciente');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM jsonb_array_elements(rx_integracao_pendencias('lx-ativa')) e WHERE e->>'nome' IN ('Paciente Com Tarefa', 'Paciente Sem Tarefa') AND e->'consulta_id' = 'null'::jsonb),
  'o painel ("Precisa de você") mostra o nome das tarefas sem a consulta');
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, externo_plataforma, externo_id) VALUES
  (97004, 'lx-ativa', 'Paciente Ligada', '5548911110004', 'Consulta', now() + interval '5 days', now() + interval '5 days 30 minutes', 'confirmado', 'manual', 'reservio', 'rl-4');
INSERT INTO integracao_pendencias (cliente_id, plataforma, tipo, agendamento_id, externo_id, inicio, fim, quem, nome_paciente)
VALUES ('lx-ativa', 'reservio', 'conferir', 97004, 'rl-4', now() + interval '5 days', now() + interval '5 days 30 minutes', 'sistema', 'Nome Velho');
SELECT pg_temp.ok((SELECT e->>'nome' = 'Paciente Ligada' FROM jsonb_array_elements(rx_integracao_pendencias('lx-ativa')) e WHERE (e->>'consulta_id')::bigint = 97004),
  'com a consulta, o nome vem dela');

-- 3) a limpeza pelo 03, também na clínica com a integração desligada
INSERT INTO integracao_reservas_excluidas (cliente_id, plataforma, externo_id, inicio, fim, tel_chave, cancelado_em, quem, excluida_em) VALUES
  ('lx-parada', 'reservio', NULL, now() - interval '3 days', now() - interval '3 days' + interval '30 minutes', '4811110010', now() - interval '5 days', 'equipe', now() - interval '5 days'),
  ('lx-parada', 'reservio', NULL, now() + interval '3 days', now() + interval '3 days 30 minutes', '4811110011', now() - interval '5 days', 'equipe', now() - interval '5 days'),
  ('lx-parada', 'reservio', 'rp-velha', now() - interval '3 days', now() - interval '3 days' + interval '30 minutes', NULL, now() - interval '10 days', 'paciente', now() - interval '10 days'),
  ('lx-parada', 'reservio', 'rp-antiga', now() - interval '300 days', now() - interval '300 days' + interval '30 minutes', NULL, now() - interval '401 days', 'paciente', now() - interval '401 days'),
  ('lx-parada', 'reservio', 'rp-ligada', now() + interval '7 days', now() + interval '7 days 30 minutes', '4811110012', now() - interval '5 days', 'equipe', now() - interval '5 days');
INSERT INTO integracao_pendencias (cliente_id, plataforma, tipo, externo_id, inicio, fim, quem, nome_paciente, resolvido_em, resolvido_por) VALUES
  ('lx-parada', 'reservio', 'cancelar', 'rp-31', now() - interval '40 days', now() - interval '40 days', 'equipe', 'Paciente Trinta', now() - interval '31 days', 'equipe'),
  ('lx-parada', 'reservio', 'cancelar', 'rp-2d', now() - interval '5 days', now() - interval '5 days', 'equipe', 'Paciente Dois Dias', now() - interval '2 days', 'equipe'),
  ('lx-parada', 'reservio', 'cancelar', 'rp-1h', now() + interval '5 days', now() + interval '5 days', 'equipe', 'Paciente Uma Hora', now() - interval '1 hour', 'equipe'),
  ('lx-parada', 'reservio', 'cancelar', 'rp-aberta', now() + interval '6 days', now() + interval '6 days', 'equipe', 'Paciente Aberta', NULL, NULL),
  ('lx-parada', 'reservio', 'cancelar', 'rp-passou', now() - interval '31 days', now() - interval '31 days', 'equipe', 'Paciente Passou', NULL, NULL);
CREATE TEMP TABLE r AS SELECT rx_limpeza_prazos() AS j;
SELECT pg_temp.ok((SELECT j ? 'integracao_agenda' FROM r), 'o rx_limpeza_prazos (o 03, todo dia) devolve a limpeza da integração de agenda');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM integracao_reservas_excluidas WHERE cliente_id = 'lx-parada' AND tel_chave = '4811110010'),
  'a guardada sem código (com a chave do telefone) sai 2 dias depois do horário, também com a integração desligada');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM integracao_reservas_excluidas WHERE cliente_id = 'lx-parada' AND tel_chave = '4811110011'),
  'a guardada sem código com o horário à frente fica');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM integracao_reservas_excluidas WHERE cliente_id = 'lx-parada' AND externo_id = 'rp-velha'),
  'a guardada pelo código com o horário passado fica (a reserva pode ter sido remarcada lá para mais à frente)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM integracao_reservas_excluidas WHERE cliente_id = 'lx-parada' AND externo_id = 'rp-antiga'),
  'a guardada pelo código sai 400 dias depois da exclusão, com o horário passado');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM integracao_pendencias WHERE cliente_id = 'lx-parada' AND externo_id = 'rp-31'),
  'a tarefa resolvida há mais de 30 dias sai, também com a integração desligada');
SELECT pg_temp.ok((SELECT nome_paciente IS NULL FROM integracao_pendencias WHERE cliente_id = 'lx-parada' AND externo_id = 'rp-2d'),
  'o nome da tarefa resolvida há mais de 1 dia sai (a tarefa fica até os 30 dias)');
SELECT pg_temp.ok((SELECT nome_paciente = 'Paciente Uma Hora' FROM integracao_pendencias WHERE cliente_id = 'lx-parada' AND externo_id = 'rp-1h'),
  'o nome da tarefa resolvida há 1 hora fica (o "Desfazer" do "Já fiz")');
SELECT pg_temp.ok((SELECT tel_chave IS NULL FROM integracao_reservas_excluidas WHERE cliente_id = 'lx-parada' AND externo_id = 'rp-ligada'),
  'a guardada que ganhou o código perde a chave do telefone');
SELECT pg_temp.ok((SELECT resolvido_por = 'sistema' AND nome_paciente = 'Paciente Passou' FROM integracao_pendencias WHERE cliente_id = 'lx-parada' AND externo_id = 'rp-passou'),
  'a tarefa sem a consulta com o horário passado há mais de 30 dias sai como resolvida pelo sistema (o nome sai no dia seguinte)');
SELECT pg_temp.ok((SELECT nome_paciente = 'Paciente Aberta' FROM integracao_pendencias WHERE cliente_id = 'lx-parada' AND externo_id = 'rp-aberta'),
  'o nome da tarefa aberta fica');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM integracao_reservas_excluidas WHERE cliente_id = 'lx-ativa' AND externo_id = 'rl-2'),
  'a limpeza não leva a guardada com o horário à frente da clínica ativa');

ROLLBACK;
