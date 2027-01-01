-- Teste do sql/317 (DEC-547): remarcar pela equipe zera os lembretes e a confirmação do horário de antes; o "Desfazer" devolve.
-- Num banco LOCAL com tudo aplicado (o banco-modelo dos cenários). Tudo numa transação desfeita no fim. Só dados inventados.
-- Uso, na raiz do repositório: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/24_remarcada_lembra_de_novo_sql317_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.nova(p_ini timestamptz) RETURNS void LANGUAGE sql AS $$
  DELETE FROM agendamentos WHERE id = 9901;
  INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, lembretes_enviados, lembrete_tentativas, presenca_confirmada, presenca_em)
  VALUES (9901, 'rem-t', 'Ana Exemplo', '11900009901', 'Consulta', p_ini, p_ini + interval '30 min', 'confirmado', 'manual', '24', 1, true, now()) $$;
CREATE FUNCTION pg_temp.mover(p_ini timestamptz, p_quem text) RETURNS void LANGUAGE sql AS $$
  UPDATE agendamentos SET inicio = p_ini, fim = p_ini + interval '30 min', alterado_por = p_quem WHERE id = 9901 $$;
CREATE FUNCTION pg_temp.zerada() RETURNS boolean LANGUAGE sql AS $$
  SELECT lembretes_enviados = '' AND lembrete_tentativas = 0 AND NOT presenca_confirmada AND presenca_em IS NULL FROM agendamentos WHERE id = 9901 $$;
CREATE FUNCTION pg_temp.igual() RETURNS boolean LANGUAGE sql AS $$
  SELECT lembretes_enviados = '24' AND lembrete_tentativas = 1 AND presenca_confirmada AND presenca_em IS NOT NULL FROM agendamentos WHERE id = 9901 $$;

SELECT pg_temp.nova(now() + interval '20 hours'), pg_temp.mover(now() + interval '5 days', 'painel');
SELECT pg_temp.ok(pg_temp.zerada(), 'a equipe remarcou: os lembretes e a confirmação do horário de antes saem');
SELECT pg_temp.mover(now() + interval '20 hours', 'painel');
SELECT pg_temp.ok(pg_temp.igual(), 'o "Desfazer" devolve o lembrete e a confirmação que havia');

SELECT pg_temp.nova(now() + interval '20 hours'), pg_temp.mover(now() + interval '5 days', 'api');
UPDATE agendamentos SET inicio_mudou_em = now() - interval '11 minutes' WHERE id = 9901;
SELECT pg_temp.mover(now() + interval '20 hours', 'painel');
SELECT pg_temp.ok(pg_temp.zerada(), 'voltar depois de 10 minutos é outra remarcação: lembra de novo');

SELECT pg_temp.nova(now() + interval '20 hours'), pg_temp.mover(now() + interval '23 hours', 'painel');
UPDATE agendamentos SET lembretes_enviados = '24' WHERE id = 9901;
SELECT pg_temp.mover(now() + interval '20 hours', 'painel');
SELECT pg_temp.ok(pg_temp.zerada(), 'o lembrete do horário errado já saiu: o "Desfazer" não devolve, e o certo é lembrado');

SELECT pg_temp.nova(now() + interval '20 hours');
UPDATE agendamentos SET nome_paciente = 'Ana Exemplo Dois', inicio = inicio, alterado_por = 'painel' WHERE id = 9901;
SELECT pg_temp.ok(pg_temp.igual(), 'editar sem mudar o horário não mexe nos lembretes');

SELECT pg_temp.nova(now() - interval '2 days'), pg_temp.mover(now() - interval '1 day', 'painel');
SELECT pg_temp.ok(pg_temp.igual(), 'acertar a hora de uma consulta que já passou não apaga a confirmação dos Resultados');

SELECT pg_temp.nova(now() + interval '20 hours'), pg_temp.mover(now() + interval '5 days', 'reservio');
SELECT pg_temp.ok(pg_temp.igual(), 'a mudança do Reservio e a da assistente seguem as regras delas (o 12 e a rx_agenda_remarcar já zeram)');
ROLLBACK;
