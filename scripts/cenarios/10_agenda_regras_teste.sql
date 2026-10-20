-- Teste do sql/054 (DEC-122 e DEC-123), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos
-- cenários serve: createdb -T rx_modelo_cenarios rx_t54). Tudo roda numa transação desfeita no fim. Completa os cenários
-- 10_agenda_* (datas fixas) com o que depende da hora de agora: antecedência, limite de dias e intervalo.
-- Uso: psql -v ON_ERROR_STOP=1 -d rx_t54 -f scripts/cenarios/10_agenda_regras_teste.sql
-- Cada conferência que falha para o arquivo com "ERRO: <o que era esperado>". No fim: "sql/054: N conferências ok".
BEGIN;
SET client_min_messages = notice;
-- Clínica rg: antecedência 2 h, limite de 10 dias, intervalo de 15 min, duração padrão de 40 min.
INSERT INTO cadastro (cliente_id, plano, ativo, fuso_horario, antecedencia_minima_h, janela_agendamento_dias, buffer_min, duracao_padrao_min)
VALUES ('rg', 'Gestão', 'SIM', 'America/Sao_Paulo', '2', '10', '15', '40');
-- 95401: consulta daqui a 3 dias, de 30 minutos.
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id)
VALUES (95401, 'rg', 'Bia Teste', '5511987654321', 'Consulta', date_trunc('hour', now()) + interval '3 days',
        date_trunc('hour', now()) + interval '3 days 30 minutes', 'confirmado', 'ia', 5002);
CREATE TEMP TABLE t_ok (n int);
INSERT INTO t_ok VALUES (0);
CREATE FUNCTION pg_temp.confere(p_obtido text, p_esperado text, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_obtido IS DISTINCT FROM p_esperado THEN
    RAISE EXCEPTION 'ERRO: % (esperado %, veio %)', p_o_que, p_esperado, p_obtido;
  END IF;
  UPDATE t_ok SET n = n + 1;
END $$;
CREATE FUNCTION pg_temp.m(p_ini timestamptz) RETURNS text LANGUAGE sql AS $$
  SELECT rx_agenda_regras('rg', NULL, NULL, p_ini, NULL, NULL) ->> 'motivo' $$;
CREATE FUNCTION pg_temp.b() RETURNS timestamptz LANGUAGE sql AS $$ SELECT inicio FROM agendamentos WHERE id = 95401 $$;

-- 1) Regras da agenda (A-04).
SELECT pg_temp.confere(pg_temp.m(now() - interval '1 hour'), 'horario_passado', 'horário no passado');
SELECT pg_temp.confere(pg_temp.m(now() + interval '1 hour'), 'antecedencia', 'antes da antecedência de 2 horas');
SELECT pg_temp.confere(pg_temp.m(now() + interval '11 days'), 'alem_do_limite', 'além do limite de 10 dias');
SELECT pg_temp.confere(pg_temp.m(pg_temp.b() + interval '10 minutes'), 'conflito', 'em cima de outra consulta');
SELECT pg_temp.confere(pg_temp.m(pg_temp.b() + interval '40 minutes'), 'intervalo', '10 minutos depois do fim, com intervalo de 15');
SELECT pg_temp.confere(pg_temp.m(pg_temp.b() - interval '50 minutes'), 'intervalo', 'termina 10 minutos antes do início, com intervalo de 15');
SELECT pg_temp.confere(pg_temp.m(pg_temp.b() + interval '45 minutes'), 'ok', '15 minutos depois do fim');
SELECT pg_temp.confere(rx_agenda_regras('rg', NULL, NULL, pg_temp.b() + interval '45 minutes', NULL, NULL) ->> 'duracao_min', '40', 'duração padrão');
SELECT pg_temp.confere(rx_agenda_regras('rg', NULL, NULL, pg_temp.b() + interval '45 minutes', 25, NULL) ->> 'duracao_min', '25', 'duração da própria consulta (remarcação)');
SELECT pg_temp.confere(rx_agenda_regras('rg', NULL, NULL, pg_temp.b() + interval '10 minutes', NULL, 95401) ->> 'motivo', 'ok', 'a própria consulta não conta como conflito');
SELECT pg_temp.confere(rx_agenda_regras('rg', NULL, NULL, NULL, NULL, NULL) ->> 'motivo', 'horario_invalido', 'sem horário');
SELECT pg_temp.confere(COALESCE(rx_ts_ou_nulo('ontem às 10')::text, 'nulo'), 'nulo', 'horário ilegível vira nulo');

-- 2) Remarcação (A-02 e A-04): de outro número não acha; antes da antecedência recusa.
SELECT pg_temp.confere(rx_agenda_remarcar('rg', '5511900001111', 5009, pg_temp.b()::text, (pg_temp.b() + interval '1 day')::text, '',
                                          'America/Sao_Paulo', 'NAO', 'SIM'), 'nao_encontrado', 'remarcar de outro número e outra conversa');
SELECT pg_temp.confere(rx_agenda_remarcar('rg', '11 98765-4321', 5009, pg_temp.b()::text, (now() + interval '1 hour')::text, '',
                                          'America/Sao_Paulo', 'NAO', 'SIM'), 'antecedencia', 'remarcar para antes da antecedência');

-- 3) Retomada (A-03): a mesma mensagem só uma vez; a próxima mensagem da IA tem a sua.
SELECT pg_temp.confere(concat_ws('|', rx_retomada_reservar(5002, 77), rx_retomada_reservar(5002, 77), rx_retomada_reservar(5002, 78)),
       't|f|t', 'uma retomada por mensagem');

-- 4) Lembrete (A-12): 3 tentativas, depois tratado e aviso só na primeira desistência do dia.
SELECT pg_temp.confere(concat_ws('|', rx_lembrete_falhou(95401, '24') ->> 'desistiu', rx_lembrete_falhou(95401, '24') ->> 'desistiu',
                                      rx_lembrete_falhou(95401, '24') ->> 'avisar'), 'false|false|true', 'desiste e avisa na 3ª');
SELECT pg_temp.confere((SELECT lembretes_enviados || '|' || lembrete_tentativas FROM agendamentos WHERE id = 95401), '24|0', 'lembrete tratado e contagem zerada');
UPDATE agendamentos SET lembrete_tentativas = 2 WHERE id = 95401;
SELECT pg_temp.confere(rx_lembrete_falhou(95401, '24,3') ->> 'avisar', 'false', 'segunda desistência no dia não avisa de novo');

SELECT 'sql/054: ' || n || ' conferências ok' AS resultado FROM t_ok;
ROLLBACK;
