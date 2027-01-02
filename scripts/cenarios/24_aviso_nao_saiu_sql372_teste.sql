-- Teste do sql/372 (DEC-617), num banco LOCAL (o banco-modelo dos cenários). O rodar_testes.mjs roda numa cópia descartável.
-- O aviso de cancelamento ou de remarcação que não saiu abre "Precisa de você"; o que saiu, e a consulta que mudou de novo, não.
SET client_min_messages = notice;
CREATE TEMP TABLE t_ok (n int);
CREATE FUNCTION pg_temp.conf(p_ok boolean, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p_ok, false) THEN RAISE EXCEPTION 'ERRO: %', p_o_que; END IF; INSERT INTO t_ok VALUES (1); END $$;
INSERT INTO cadastro (cliente_id, plano, ativo, fuso_horario, nome_exibicao) VALUES ('cn', 'Essencial', 'SIM', 'America/Sao_Paulo', 'Clínica Exemplo');
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id) VALUES
  (93101, 'cn', 'Ana Inventada', '11900000001', 'Consulta', '2035-01-09 14:00-03', '2035-01-09 14:30-03', 'cancelado', 'manual', NULL),
  (93102, 'cn', 'Bia Inventada', '11900000002', 'Consulta', '2035-01-09 15:00-03', '2035-01-09 15:30-03', 'confirmado', 'manual', 502),
  (93103, 'cn', 'Caio Inventado', '11900000003', 'Consulta', '2035-01-09 16:00-03', '2035-01-09 16:30-03', 'cancelado', 'manual', 503),
  (93104, 'cn', 'Davi Inventado', '11900000004', 'Consulta', '2035-01-09 17:00-03', '2035-01-09 17:30-03', 'confirmado', 'manual', 504);
INSERT INTO remarcacao_avisos (id, cliente_id, agendamento_id, de_inicio, para_inicio, tipo, status) VALUES
  (94101, 'cn', 93101, '2035-01-09 14:00-03', '2035-01-09 14:00-03', 'cancelamento', 'enviando'),
  (94102, 'cn', 93102, '2035-01-08 15:00-03', '2035-01-09 15:00-03', 'remarcacao', 'enviando'),
  (94103, 'cn', 93103, '2035-01-09 16:00-03', '2035-01-09 16:00-03', 'cancelamento', 'enviando'),
  (94104, 'cn', 93104, '2035-01-09 17:00-03', '2035-01-09 17:00-03', 'cancelamento', 'enviando');
-- Bia já tinha um pedido aberto, com a hora em que a assistente volta.
INSERT INTO atendimento_chamados (cliente_id, conversa_id, nome_paciente, telefone, motivo, equipe_avisada, avisado_em) VALUES ('cn', 502, 'Bia Inventada', '11900000002', 'Quer falar do exame.', true, now() - interval '1 hour');
SELECT rx_remarcacao_aviso_marcar('cn', 94101, false, NULL, NULL, 'O paciente ainda não tem conversa no WhatsApp da clínica.');
SELECT pg_temp.conf((SELECT count(*) = 1 AND bool_and(NOT urgente AND motivo = 'Não deu para avisar o paciente de que a consulta foi cancelada. Fale com ele.' AND telefone = '11900000001' AND nome_paciente = 'Ana Inventada')
  FROM atendimento_chamados WHERE cliente_id = 'cn' AND conversa_id IS NULL), 'sem conversa: o cancelamento abre o chamado, com o nome e o telefone');
SELECT pg_temp.conf((SELECT status = 'nao_enviada' FROM remarcacao_avisos WHERE id = 94101), 'o aviso fica como não enviado');
SELECT rx_remarcacao_aviso_marcar('cn', 94101, false, NULL, NULL, '');
SELECT pg_temp.conf((SELECT count(*) = 1 FROM atendimento_chamados WHERE cliente_id = 'cn' AND conversa_id IS NULL), 'a mesma marca de novo não abre outro');
SELECT rx_remarcacao_aviso_marcar('cn', 94102, false, NULL, NULL, '');
SELECT pg_temp.conf((SELECT count(*) = 1 AND bool_and(motivo = 'Quer falar do exame. Também: Não deu para avisar o paciente do novo horário da consulta. Fale com ele.' AND avisado_em < now() - interval '59 minutes' AND equipe_avisada)
  FROM atendimento_chamados WHERE cliente_id = 'cn' AND conversa_id = 502), 'remarcação: junta ao pedido aberto, sem mudar a hora em que a assistente volta');
SELECT rx_remarcacao_aviso_marcar('cn', 94103, true, 503, 1, '');
SELECT rx_remarcacao_aviso_marcar('cn', 94104, false, NULL, NULL, '');
SELECT pg_temp.conf((SELECT count(*) = 0 FROM atendimento_chamados WHERE cliente_id = 'cn' AND conversa_id IN (503, 504)), 'o que saiu e o cancelamento já desfeito não abrem nada');
SELECT pg_temp.conf(json_array_length(rx_chamados_painel('cn')) = 2, 'os dois aparecem em Hoje');
SELECT 'sql/372: ' || count(*) || ' conferências ok' AS resultado FROM t_ok;
