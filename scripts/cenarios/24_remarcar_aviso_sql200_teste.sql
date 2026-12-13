-- Teste do sql/200 (DEC-366), os consertos da revisão do #476, num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve: createdb -T rx_modelo_cenarios rx_t200). O rodar_testes.mjs roda numa
-- cópia descartável do banco-modelo: os dados ficam gravados (as duas sessões do B1 precisam vê-los), e a cópia é apagada.
-- Uso: psql -v ON_ERROR_STOP=1 -d rx_t200 -f scripts/cenarios/24_remarcar_aviso_sql200_teste.sql
-- Cada conferência que falha para o arquivo com "ERRO: <o que era esperado>". No fim: "sql/200: N conferências ok".
--   B1: duas remarcações da mesma consulta ao mesmo tempo (duas sessões, pelo dblink) deixam um aviso esperando só;
--       o índice único parcial recusa o segundo "esperando" (a segunda rede);
--   duas remarcações seguidas, as duas pela rx_remarcacao_aviso_agendar de verdade: o "de" é o primeiro horário;
--   B2: com o Reservio conectado, o horário não confirmado lá não tem aviso (ao pôr na fila e na hora de sair);
--   B3: a edição que não muda o horário não agenda o aviso de uma mudança antiga;
--   a _pegar monta o texto com o médico de agora; o "Não contatar" pelo contato da conversa;
--   o "Desfazer" com o aviso de outra clínica não desfaz nada.
SET client_min_messages = notice;
CREATE EXTENSION IF NOT EXISTS dblink;

CREATE TEMP TABLE t_ok (n int);
CREATE FUNCTION pg_temp.conf(p_ok boolean, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF NOT COALESCE(p_ok, false) THEN RAISE EXCEPTION 'ERRO: %', p_o_que; END IF;
  INSERT INTO t_ok VALUES (1);
END $$;

-- Clínicas: rv (Gestão, sem Reservio), rr (Reservio conectado) e rx (outra clínica). Consultas daqui a 10 dias.
INSERT INTO cadastro (cliente_id, plano, ativo, fuso_horario, func_reservio) VALUES
  ('rv', 'Gestão', 'SIM', 'America/Sao_Paulo', ''), ('rr', 'Gestão', 'SIM', 'America/Sao_Paulo', 'SIM'),
  ('rx', 'Gestão', 'SIM', 'America/Sao_Paulo', '');
INSERT INTO integracoes_agenda (cliente_id, plataforma, ativo, token_cripto, business_id, opcoes, status)
VALUES ('rr', 'reservio', true, pgp_sym_encrypt('tok', 'chave-de-teste'), 'b1',
        '{"servicos": [{"id": "s30", "nome": "Consulta", "duracao_min": 30}]}', 'ok');
INSERT INTO medicos (id, cliente_id, nome, ativo) VALUES (92001, 'rv', 'Dra. Ana Lima', true), (92002, 'rv', 'Dr. Bruno', true);
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, medico_id, conversa_id) VALUES
  (92101, 'rv', 'Paciente Um',     '11977770001', 'Consulta', date_trunc('day', now()) + interval '10 days 12 hours', date_trunc('day', now()) + interval '10 days 12 hours 30 minutes', 'confirmado', 92001, NULL),
  (92102, 'rv', 'Paciente Dois',   '11977770002', 'Consulta', date_trunc('day', now()) + interval '10 days 13 hours', date_trunc('day', now()) + interval '10 days 13 hours 30 minutes', 'confirmado', 92001, NULL),
  (92103, 'rv', 'Paciente Três',   '11977770003', 'Consulta', date_trunc('day', now()) + interval '10 days 14 hours', date_trunc('day', now()) + interval '10 days 14 hours 30 minutes', 'confirmado', 92001, NULL),
  (92104, 'rv', 'Paciente Quatro', '11977770004', 'Consulta', date_trunc('day', now()) + interval '10 days 15 hours', date_trunc('day', now()) + interval '10 days 15 hours 30 minutes', 'confirmado', 92001, 92901),
  -- Outra consulta na mesma conversa 92901, de quem marcou pelo paciente e pediu para não receber.
  (92105, 'rv', 'Responsável',     '11977770005', 'Consulta', now() - interval '30 days', now() - interval '30 days' + interval '30 minutes', 'confirmado', NULL, 92901),
  (92106, 'rv', 'Paciente Seis',   '11977770006', 'Consulta', date_trunc('day', now()) + interval '10 days 16 hours', date_trunc('day', now()) + interval '10 days 16 hours 30 minutes', 'confirmado', 92001, NULL),
  (92201, 'rr', 'Paciente Rsv',    '11977770007', 'Consulta', date_trunc('day', now()) + interval '10 days 12 hours', date_trunc('day', now()) + interval '10 days 12 hours 30 minutes', 'confirmado', NULL, NULL);
INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome, nao_contatar_em) VALUES ('P-T200-5', 'rv', '11977770005', 'Responsável', now());
UPDATE agendamentos SET externo_id = 'bk-1', externo_inicio = inicio WHERE id = 92201;

-- A remarcação de verdade: o UPDATE do horário (o gatilho grava inicio_anterior e inicio_mudou_em).
CREATE FUNCTION pg_temp.mover(p_id bigint, p_horas int) RETURNS void LANGUAGE sql AS $$
  UPDATE agendamentos SET inicio = inicio + make_interval(hours => p_horas), fim = fim + make_interval(hours => p_horas) WHERE id = p_id $$;

-- ---------------------------------------------------------------------------------------------------------------------
-- B1: duas sessões ao mesmo tempo. A sessão A agenda e segura a transação aberta; a B chama a mesma função e tem de
-- esperar a trava da consulta. Sem a trava, as duas leriam "nenhum esperando" e inseririam dois avisos.
SELECT pg_temp.mover(92101, 2);
SELECT dblink_connect('t200a', 'dbname=' || current_database() || ' user=' || current_user);
SELECT dblink_connect('t200b', 'dbname=' || current_database() || ' user=' || current_user);
SELECT dblink_exec('t200a', 'BEGIN');
SELECT pg_temp.conf((SELECT (r::jsonb ->> 'agendado')::boolean FROM dblink('t200a', 'SELECT rx_remarcacao_aviso_agendar(''rv'', 92101)::text') AS t(r text)),
  'B1: a sessão A agenda o aviso');
SELECT dblink_send_query('t200b', 'SELECT rx_remarcacao_aviso_agendar(''rv'', 92101)::text');
SELECT pg_sleep(0.5);
SELECT pg_temp.conf(dblink_is_busy('t200b') = 1, 'B1: a sessão B espera a trava da consulta enquanto a A não termina');
SELECT dblink_exec('t200a', 'COMMIT');
CREATE TEMP TABLE t_b AS SELECT r::jsonb AS r FROM dblink_get_result('t200b') AS t(r text);
SELECT dblink_disconnect('t200a'), dblink_disconnect('t200b');
-- Com a trava, a B lê o aviso da A depois do COMMIT, substitui e agenda (sem a trava, só o índice a pararia, com erro).
SELECT pg_temp.conf((SELECT (r ->> 'agendado')::boolean FROM t_b), 'B1: a sessão B agenda depois da A, substituindo o aviso dela');
SELECT pg_temp.conf((SELECT count(*) FROM remarcacao_avisos WHERE agendamento_id = 92101 AND status = 'esperando') = 1,
  'B1: um aviso esperando só, depois das duas sessões');
SELECT pg_temp.conf((SELECT count(*) FROM remarcacao_avisos WHERE agendamento_id = 92101) <= 2
  AND NOT EXISTS (SELECT 1 FROM remarcacao_avisos WHERE agendamento_id = 92101 AND status NOT IN ('esperando', 'substituida')),
  'B1: o outro aviso, se houver, ficou como substituído');
-- A segunda rede: o índice único parcial recusa um segundo "esperando" da mesma consulta, mesmo sem a função.
DO $$ BEGIN
  INSERT INTO remarcacao_avisos (cliente_id, agendamento_id, de_inicio, para_inicio, texto) VALUES ('rv', 92101, now() + interval '1 day', now() + interval '2 days', 'x');
  RAISE EXCEPTION 'ERRO: B1: o índice único deveria recusar o segundo aviso esperando';
EXCEPTION WHEN unique_violation THEN NULL;
END $$;
INSERT INTO t_ok VALUES (1);

-- ---------------------------------------------------------------------------------------------------------------------
-- Duas remarcações seguidas, as duas pela _agendar de verdade: 12h → 14h → 17h. Fica um aviso esperando, de 12h para 17h.
SELECT pg_temp.mover(92102, 1);
SELECT pg_temp.conf((rx_remarcacao_aviso_agendar('rv', 92102) ->> 'agendado')::boolean, 'seguidas: a primeira agenda');
SELECT pg_temp.mover(92102, 3);
SELECT pg_temp.conf((rx_remarcacao_aviso_agendar('rv', 92102) ->> 'agendado')::boolean, 'seguidas: a segunda agenda');
SELECT pg_temp.conf((SELECT count(*) FROM remarcacao_avisos WHERE agendamento_id = 92102 AND status = 'esperando') = 1
  AND (SELECT count(*) FROM remarcacao_avisos WHERE agendamento_id = 92102 AND status = 'substituida' AND texto = '') = 1,
  'seguidas: um esperando e o primeiro substituído, sem o texto');
SELECT pg_temp.conf((SELECT de_inicio = date_trunc('day', now()) + interval '10 days 13 hours'
                        AND para_inicio = date_trunc('day', now()) + interval '10 days 17 hours'
                     FROM remarcacao_avisos WHERE agendamento_id = 92102 AND status = 'esperando'),
  'seguidas: o "de" é o horário que o paciente conhecia, e o "para" o último');
-- E a volta ao horário que o paciente conhecia: nenhum aviso sai.
UPDATE agendamentos SET inicio = date_trunc('day', now()) + interval '10 days 13 hours', fim = date_trunc('day', now()) + interval '10 days 13 hours 30 minutes' WHERE id = 92102;
SELECT pg_temp.conf(NOT (rx_remarcacao_aviso_agendar('rv', 92102) ->> 'agendado')::boolean, 'seguidas: voltou ao horário conhecido, não agenda');
-- (a conferência do banco vem num comando à parte: o mesmo comando não vê o que a função acabou de gravar)
SELECT pg_temp.conf(NOT EXISTS (SELECT 1 FROM remarcacao_avisos WHERE agendamento_id = 92102 AND status = 'esperando'),
  'seguidas: voltou ao horário conhecido, nenhum aviso espera');

-- ---------------------------------------------------------------------------------------------------------------------
-- B3: a consulta mudou há 3 dias; a edição de agora (sem mudar o horário) não agenda aviso.
SELECT pg_temp.mover(92103, 1);
UPDATE agendamentos SET inicio_mudou_em = now() - interval '3 days', observacoes = 'só a observação' WHERE id = 92103;
SELECT pg_temp.conf((SELECT inicio_mudou_em < now() - interval '1 day' FROM agendamentos WHERE id = 92103),
  'B3: o gatilho não mexe no inicio_mudou_em quando o horário não muda');
SELECT pg_temp.conf((rx_remarcacao_aviso_agendar('rv', 92103) ->> 'motivo') = 'O horário da consulta não mudou agora: nenhum aviso sai.',
  'B3: a edição sem mudar o horário não agenda aviso');
SELECT pg_temp.conf(NOT EXISTS (SELECT 1 FROM remarcacao_avisos WHERE agendamento_id = 92103), 'B3: nenhum aviso na fila');

-- ---------------------------------------------------------------------------------------------------------------------
-- B2: Reservio conectado. A consulta foi para outro horário aqui, mas a reserva lá ficou no de antes (o 12 não respondeu).
SELECT pg_temp.conf(rx_agenda_reservio_exige('rr'), 'B2: a clínica rr tem o Reservio conectado');
SELECT pg_temp.mover(92201, 2);
SELECT pg_temp.conf((rx_remarcacao_aviso_agendar('rr', 92201) ->> 'motivo') = 'O Reservio ainda não confirmou o horário novo: nenhum aviso sai.',
  'B2: sem a reserva no horário novo, o aviso não entra na fila');
-- O Reservio confirmou (externo_inicio = inicio): o aviso entra, sem "Desfazer".
UPDATE agendamentos SET externo_inicio = inicio WHERE id = 92201;
SELECT pg_temp.conf((SELECT (r ->> 'agendado')::boolean AND NOT (r ->> 'desfazer')::boolean FROM (SELECT rx_remarcacao_aviso_agendar('rr', 92201) AS r) x),
  'B2: com a reserva no horário novo, o aviso entra, sem "Desfazer"');
-- Na hora de sair, a reserva voltou ao horário de antes (o Reservio recusou depois): não sai.
UPDATE agendamentos SET externo_inicio = inicio - interval '2 hours' WHERE id = 92201;
UPDATE remarcacao_avisos SET sair_em = now() - interval '1 second' WHERE agendamento_id = 92201 AND status = 'esperando';
SELECT pg_temp.conf((SELECT NOT (r ->> 'sai')::boolean FROM (SELECT rx_remarcacao_aviso_pegar('rr', id) AS r FROM remarcacao_avisos WHERE agendamento_id = 92201 AND status = 'esperando') x),
  'B2: na hora de sair, sem a reserva no horário novo, o aviso não sai');
SELECT pg_temp.conf(EXISTS (SELECT 1 FROM remarcacao_avisos WHERE agendamento_id = 92201 AND status = 'nao_enviada' AND texto = ''),
  'B2: o aviso fica como não enviado, sem o texto');

-- ---------------------------------------------------------------------------------------------------------------------
-- A _pegar monta o texto com o médico de agora: o médico trocou no meio do minuto.
SELECT pg_temp.mover(92106, 1);
SELECT pg_temp.conf((rx_remarcacao_aviso_agendar('rv', 92106) ->> 'texto') LIKE '%com a Dra. Ana Lima.%', 'médico: o texto da fila cita a Dra. Ana');
UPDATE agendamentos SET medico_id = 92002 WHERE id = 92106;
UPDATE remarcacao_avisos SET sair_em = now() - interval '1 second' WHERE agendamento_id = 92106 AND status = 'esperando';
SELECT pg_temp.conf((SELECT (r ->> 'sai')::boolean AND (r ->> 'texto') LIKE '%com o Dr. Bruno.%' AND (r ->> 'texto') NOT LIKE '%Ana%'
                     FROM (SELECT rx_remarcacao_aviso_pegar('rv', id) AS r FROM remarcacao_avisos WHERE agendamento_id = 92106 AND status = 'esperando') x),
  'médico: na hora de sair, o texto cita o médico de agora');

-- ---------------------------------------------------------------------------------------------------------------------
-- O "Não contatar" pelo contato da conversa: a 92104 usa a conversa 92901, de quem pediu para não receber.
SELECT pg_temp.mover(92104, 1);
SELECT pg_temp.conf((rx_remarcacao_aviso_agendar('rv', 92104) ->> 'motivo') = 'O paciente pediu para não receber mensagens.',
  'não contatar: o contato da conversa pediu para não receber, e o aviso não entra');
SELECT pg_temp.conf((rx_remarcacao_aviso_previa('rv', 92104, now() + interval '20 days') ->> 'pode_avisar') = 'false',
  'não contatar: a prévia também diz que não avisa');

-- ---------------------------------------------------------------------------------------------------------------------
-- O "Desfazer" com o aviso de outra clínica (mesmo número de consulta): nada muda no aviso dela.
INSERT INTO remarcacao_avisos (id, cliente_id, agendamento_id, de_inicio, para_inicio, texto)
VALUES (92999, 'rx', 92103, now() + interval '9 days', now() + interval '10 days', 'Texto da outra clínica');
SELECT pg_temp.conf(NOT (rx_remarcacao_aviso_desfazer('rv', 92103, 92999) ->> 'desfeito')::boolean
  AND (SELECT status = 'esperando' AND texto = 'Texto da outra clínica' FROM remarcacao_avisos WHERE id = 92999),
  'desfazer: o aviso de outra clínica continua esperando');

SELECT 'sql/200: ' || count(*) || ' conferências ok' AS resultado FROM t_ok;
