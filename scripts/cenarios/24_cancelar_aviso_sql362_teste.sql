-- Teste do sql/362 (DEC-600), num banco LOCAL (o banco-modelo dos cenários). O rodar_testes.mjs roda numa cópia descartável.
-- O aviso de cancelamento: o texto aprovado, quem não recebe, uma vez só, e o "Desfazer o cancelamento" que o segura.
SET client_min_messages = notice;
CREATE TEMP TABLE t_ok (n int);
CREATE FUNCTION pg_temp.conf(p_ok boolean, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p_ok, false) THEN RAISE EXCEPTION 'ERRO: %', p_o_que; END IF; INSERT INTO t_ok VALUES (1); END $$;
INSERT INTO cadastro (cliente_id, plano, ativo, fuso_horario, nome_exibicao) VALUES ('cv', 'Essencial', 'SIM', 'America/Sao_Paulo', 'Clínica Exemplo');
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id, motivo_cancelamento) VALUES
  (93001, 'cv', 'ANA Inventada', '11900000001', 'Consulta', '2035-01-09 14:00-03', '2035-01-09 14:30-03', 'confirmado', 'manual', 501, ''),
  (93002, 'cv', 'Bia Inventada', '11900000002', 'Consulta', '2035-01-09 15:30-03', '2035-01-09 16:00-03', 'cancelado', 'manual', 502, 'paciente'),
  (93003, 'cv', 'Caio Passado', '11900000003', 'Consulta', now() - interval '1 day', now() - interval '23 hours', 'cancelado', 'manual', 503, ''),
  (93004, 'cv', 'Horário bloqueado', '-', 'BLOQUEIO', '2035-01-10 14:00-03', '2035-01-10 15:00-03', 'cancelado', 'manual', NULL, ''),
  (93005, 'cv', 'Davi Inventado', '', 'Consulta', '2035-01-10 16:00-03', '2035-01-10 16:30-03', 'cancelado', 'manual', NULL, '');
SELECT pg_temp.conf(rx_cancelamento_aviso_previa('cv', 93001) = jsonb_build_object('pode_avisar', true, 'texto',
  'Oi, Ana! Aqui é da Clínica Exemplo. A clínica precisou cancelar a sua consulta de terça, 09/01, às 14h. Se quiser marcar outro dia, é só responder por aqui que eu vejo os horários.'), 'a prévia com o texto aprovado');
SELECT pg_temp.conf(rx_cancelamento_aviso_texto('cv', 93002) LIKE '%às 15h30.%', 'a hora quebrada sai como 15h30');
SELECT pg_temp.conf((rx_cancelamento_aviso_agendar('cv', 93001) ->> 'agendado') = 'false', 'sem cancelar, nenhum aviso entra na fila');
SELECT pg_temp.conf((rx_cancelamento_aviso_agendar('cv', i) ->> 'agendado') = 'false', 'não avisa: ' || i) FROM unnest(ARRAY[93002, 93003, 93004, 93005]::bigint[]) i;
UPDATE agendamentos SET status = 'cancelado' WHERE id = 93001;
SELECT pg_temp.conf((rx_cancelamento_aviso_agendar('cv', 93001) ->> 'agendado') = 'true', 'cancelada: o aviso entra na fila');
-- Desfez o cancelamento no meio do minuto: não sai.
UPDATE agendamentos SET status = 'confirmado' WHERE id = 93001;
UPDATE remarcacao_avisos SET sair_em = now() WHERE cliente_id = 'cv';
SELECT pg_temp.conf((rx_remarcacao_aviso_pegar('cv', (SELECT max(id) FROM remarcacao_avisos WHERE cliente_id = 'cv')) ->> 'sai') = 'false', 'desfeito: o aviso não sai');
-- Cancelou de novo: sai, com o texto, uma vez só.
UPDATE agendamentos SET status = 'cancelado' WHERE id = 93001;
SELECT rx_cancelamento_aviso_agendar('cv', 93001);
UPDATE remarcacao_avisos SET sair_em = now() WHERE cliente_id = 'cv' AND status = 'esperando';
CREATE TEMP TABLE p AS SELECT rx_remarcacao_aviso_pegar('cv', (SELECT max(id) FROM remarcacao_avisos WHERE cliente_id = 'cv')) AS r;
SELECT pg_temp.conf(r ->> 'sai' = 'true' AND r ->> 'texto' LIKE 'Oi, Ana! Aqui é da Clínica Exemplo.%' AND r ->> 'conversa_id' = '501', 'na hora, sai pela conversa da consulta') FROM p;
SELECT rx_remarcacao_aviso_marcar('cv', (r ->> 'id')::bigint, true, 501, 1, '') FROM p;
SELECT pg_temp.conf((rx_cancelamento_aviso_agendar('cv', 93001) ->> 'agendado') = 'false', 'o mesmo cancelamento não avisa duas vezes');
-- "Não contatar".
INSERT INTO pacientes (cliente_id, paciente_id, nome, telefone, nao_contatar_em) VALUES ('cv', 'P-CV1', 'Eva Inventada', '11900000006', now());
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, paciente_id) VALUES (93006, 'cv', 'Eva Inventada', '11900000006', 'Consulta', '2035-01-11 14:00-03', '2035-01-11 14:30-03', 'confirmado', 'manual', 'P-CV1');
SELECT pg_temp.conf((rx_cancelamento_aviso_previa('cv', 93006) ->> 'pode_avisar') = 'false', 'quem pediu para não receber não recebe');
-- A mesma regra do scripts/de_clinica.mjs.
SELECT pg_temp.conf(rx_de_clinica(n) = c, 'de_clinica: ' || COALESCE(n, 'vazio')) FROM (VALUES ('CLÍNICA BEM ESTAR', 'da CLÍNICA BEM ESTAR'), ('Consultório Modelo', 'do Consultório Modelo'),
  ('Vila Modelo Odontologia', 'de Vila Modelo Odontologia'), ('Clinicamente Modelo', 'de Clinicamente Modelo'), ('Dra. Ana Inventada', 'da Dra. Ana Inventada'), ('Drª Ana Inventada', 'da Drª Ana Inventada'),
  ('Dr.a Ana Inventada', 'da Dr.a Ana Inventada'), ('Dr. Caio Inventado', 'do Dr. Caio Inventado'), ('Dracena Modelo', 'de Dracena Modelo'), ('4 Patas Modelo', 'de 4 Patas Modelo'), ('***', 'da nossa clínica'), (NULL, 'da nossa clínica')) v(n, c);
SELECT 'sql/362: ' || count(*) || ' conferências ok' AS resultado FROM t_ok;
