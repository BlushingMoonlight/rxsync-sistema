-- Teste do sql/175 (DEC-329: a consulta sem telefone também pela planilha, e o lembrete que passa a valer quando o
-- telefone chega), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve).
-- Tudo roda numa transação desfeita no fim. Nomes e telefones inventados.
-- Confere: a planilha (sistema 'outro' e 'reservio') aceita a linha sem telefone, sem paciente e com o lembrete
-- desligado; o telefone sem DDD continua recusado; quando a consulta importada sem telefone ganha o telefone, o lembrete
-- passa a valer só se a importação foi com "Mandar lembrete"; o telefone sem DDD, a consulta que não veio de importação
-- e a troca de um telefone por outro não mudam o lembrete; reimportar depois do telefone não duplica.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/24_agenda_sem_telefone_sql175_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/10_pagamento_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.d(n int, h text) RETURNS text LANGUAGE sql AS $$
  SELECT to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date + n, 'YYYY-MM-DD') || ' ' || h $$;

-- 1) a planilha com e sem lembrete
CREATE TEMP TABLE com AS SELECT rx_agenda_importar('pag-ess', jsonb_build_array(
  jsonb_build_object('linha', '2', 'inicio', pg_temp.d(20, '09:00'), 'nome', 'Ana Planilha', 'telefone', ''),
  jsonb_build_object('linha', '3', 'inicio', pg_temp.d(20, '10:00'), 'nome', 'Bia Planilha', 'telefone', '   '),
  jsonb_build_object('linha', '4', 'inicio', pg_temp.d(20, '11:00'), 'nome', 'Caio Planilha', 'telefone', '1234')), true, NULL, true, 'outro') AS r;
SELECT pg_temp.ok((r ->> 'novas')::int = 2 AND (r ->> 'sem_telefone')::int = 2 AND r -> 'lista_erros' @> '[{"linha": "4", "motivo": "telefone sem DDD"}]',
  'planilha: as duas sem telefone entram; o telefone sem DDD continua recusado') FROM com;
SELECT pg_temp.ok(count(*) = 2 AND bool_and(lembrete_desligado) AND bool_and(paciente_id IS NULL), 'sem telefone: sem paciente e com o lembrete desligado')
FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente IN ('Ana Planilha', 'Bia Planilha');
CREATE TEMP TABLE sem AS SELECT rx_agenda_importar('pag-ess', jsonb_build_array(
  jsonb_build_object('linha', '2', 'inicio', pg_temp.d(21, '09:00'), 'nome', 'Davi Reservio', 'telefone', '', 'codigo', 'R-1')), true, NULL, false, 'reservio') AS r;
SELECT pg_temp.ok((r ->> 'sem_telefone')::int = 1, 'Reservio (planilha): a sem telefone entra') FROM sem;
SELECT pg_temp.ok(sem_telefone = 2 AND lembretes, 'a importação guarda as sem telefone e o "Mandar lembrete"') FROM importacoes_agenda WHERE id = (SELECT (r ->> 'importacao_id')::bigint FROM com);

-- 2) o telefone que chega depois
UPDATE agendamentos SET telefone_paciente = '987' WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Bia Planilha';
SELECT pg_temp.ok(lembrete_desligado, 'telefone sem DDD: o lembrete continua desligado') FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Bia Planilha';
UPDATE agendamentos SET telefone_paciente = '11900000301' WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Ana Planilha';
SELECT pg_temp.ok(NOT lembrete_desligado, 'importação com "Mandar lembrete": com o telefone, o lembrete passa a valer') FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Ana Planilha';
UPDATE agendamentos SET telefone_paciente = '11900000302' WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Davi Reservio';
SELECT pg_temp.ok(lembrete_desligado, 'importação sem "Mandar lembrete": o lembrete continua desligado') FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Davi Reservio';
-- a consulta que não veio de importação, com o lembrete desligado por outro motivo, não muda
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, lembrete_desligado)
VALUES (9751, 'pag-ess', 'Eva Manual', '', 'Consulta', now() + interval '3 days', now() + interval '3 days 30 minutes', 'confirmado', 'manual', true);
UPDATE agendamentos SET telefone_paciente = '11900000303' WHERE id = 9751;
SELECT pg_temp.ok(lembrete_desligado, 'sem importação: o lembrete continua como estava') FROM agendamentos WHERE id = 9751;
-- a troca de um telefone por outro não liga o lembrete desligado na importação
UPDATE agendamentos SET lembrete_desligado = true WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Ana Planilha';
UPDATE agendamentos SET telefone_paciente = '11900000304' WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Ana Planilha';
SELECT pg_temp.ok(lembrete_desligado, 'trocar um telefone por outro não mexe no lembrete') FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Ana Planilha';

-- 3) a reimportação da mesma planilha depois de a equipe pôr o telefone não duplica (a linha sem telefone casa pelo
--    horário e pelo nome, tenha a que existe telefone ou não); duas linhas iguais sem telefone no mesmo lote, uma só
CREATE TEMP TABLE de_novo AS SELECT rx_agenda_importar('pag-ess', jsonb_build_array(
  jsonb_build_object('linha', '2', 'inicio', pg_temp.d(20, '09:00'), 'nome', 'Ana Planilha', 'telefone', ''),
  jsonb_build_object('linha', '3', 'inicio', pg_temp.d(22, '09:00'), 'nome', 'Gil Planilha', 'telefone', ''),
  jsonb_build_object('linha', '4', 'inicio', pg_temp.d(22, '09:00'), 'nome', 'gil  planilha', 'telefone', '')), true, NULL, true, 'outro') AS r;
SELECT pg_temp.ok((r ->> 'novas')::int = 1, 'reimportar: a que ganhou telefone não duplica; a repetida no lote entra uma vez só') FROM de_novo;
SELECT pg_temp.ok(count(*) = 1, 'uma Ana Planilha só') FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Ana Planilha';
-- 4) a cancelada que já passou, ao ganhar o telefone, não manda nada: o 11 só lembra a confirmada futura
UPDATE agendamentos SET status = 'cancelado', inicio = now() - interval '2 days', fim = now() - interval '2 days' + interval '30 minutes'
 WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Bia Planilha';
UPDATE agendamentos SET telefone_paciente = '11900000305' WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Bia Planilha';
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Bia Planilha' AND status = 'confirmado' AND inicio > now()),
  'cancelada e passada: fora do que o 11 lembra');

DO $$ BEGIN RAISE NOTICE 'sql/175: conferências ok'; END $$;
ROLLBACK;
