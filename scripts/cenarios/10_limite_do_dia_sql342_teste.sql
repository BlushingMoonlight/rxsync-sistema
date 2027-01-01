-- Teste do sql/342 (DEC-575), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários
-- serve). O rodar_testes.mjs roda numa cópia descartável. Dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d rx_t342 -f scripts/cenarios/10_limite_do_dia_sql342_teste.sql
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.conf(p_ok boolean, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p_ok, false) THEN RAISE EXCEPTION 'ERRO: %', p_o_que; END IF; END $$;
CREATE FUNCTION pg_temp.r(p_conversa bigint, p_teste boolean DEFAULT false) RETURNS text LANGUAGE sql AS $$
  SELECT (r->>'passou') || ' ' || (r->>'primeira') || ' ' || (r->>'avisar')
    FROM rx_conversa_limite_equipe('t342', '342', p_conversa, 1, 'Paciente Um', '11977770001', p_teste) r $$;
CREATE FUNCTION pg_temp.mandar(p_conversa bigint, p_de int, p_ate int) RETURNS void LANGUAGE sql AS $$
  INSERT INTO estado_workflows (workflow, chave, valor) SELECT '10_mensagem', '342|WAID:' || p_conversa || '-' || n,
    jsonb_build_object('conversa', p_conversa::text) FROM generate_series(p_de, p_ate) n $$;

INSERT INTO cadastro (cliente_id, plano, ativo) VALUES ('t342', 'Essencial', 'SIM');
SELECT pg_temp.mandar(c, 1, 150) FROM generate_series(1, 4) c;
SELECT pg_temp.conf(pg_temp.r(1) = 'false false false' AND NOT rx_conversa_no_limite('342', '1'), '150 mensagens: a assistente responde');
SELECT pg_temp.mandar(c, 151, 151) FROM generate_series(1, 3) c;
SELECT pg_temp.conf(rx_conversa_no_limite('342', '1') AND NOT rx_conversa_no_limite('342', '4') AND NOT rx_conversa_no_limite('34', '1'), 'a 151ª passa, só naquela conversa e naquela caixa');
SELECT pg_temp.conf(pg_temp.r(1) = 'true true true', 'a primeira vez avisa a pessoa e a clínica');
SELECT pg_temp.conf(pg_temp.r(1) = 'true false false', 'a seguinte só para');
SELECT pg_temp.conf(pg_temp.r(2, true) = 'true true false', 'no teste do painel, só a pessoa');
SELECT rx_chamado_registrar('t342', 3, 1, false, 'Paciente Três', '11977770003', 'Quer falar com a equipe.', true);
SELECT pg_temp.conf(pg_temp.r(3) = 'true true false', 'com um chamado aberto, não manda outro sinal');
SELECT pg_temp.conf((SELECT motivo LIKE 'Quer falar com a equipe. Também: Mandou mais de 150%' FROM atendimento_chamados WHERE cliente_id = 't342' AND conversa_id = 3), 'o motivo junta ao chamado aberto');
SELECT pg_temp.conf((SELECT count(*) = 2 FROM atendimento_chamados WHERE cliente_id = 't342'), 'o teste não abre chamado');
UPDATE estado_workflows SET atualizado_em = now() - interval '25 hours' WHERE workflow = '10_mensagem' AND valor->>'conversa' = '1';
SELECT pg_temp.conf(pg_temp.r(1) = 'false false false', 'no dia seguinte, volta a responder');

-- a agenda
INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id)
SELECT 't342', 'Paciente Um', '11977770001', 'Consulta', now() + n * interval '1 day', now() + n * interval '1 day' + interval '30 minutes', 'confirmado', 'ia', 1
  FROM generate_series(1, 14) n;
INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id)
VALUES ('t342', 'Paciente Um', '11977770001', 'Consulta', now() + interval '30 days', now() + interval '30 days 30 minutes', 'confirmado', 'manual', 1),
       ('t342', 'Paciente Um', '11977770001', 'Consulta', now() - interval '5 days', now() - interval '5 days' + interval '30 minutes', 'confirmado', 'ia', 1);
SELECT pg_temp.conf(NOT rx_agenda_no_limite('t342', 1), '14 futuras da assistente: ainda marca (a da equipe e a passada não contam)');
INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id)
VALUES ('t342', 'Paciente Um', '11977770001', 'Consulta', now() + interval '40 days', now() + interval '40 days 30 minutes', 'confirmado', 'ia', 1);
SELECT pg_temp.conf(rx_agenda_no_limite('t342', 1) AND NOT rx_agenda_no_limite('t342', 2), 'com 15, a próxima é com a equipe, só nessa conversa');
DO $$ BEGIN RAISE NOTICE 'sql/342: 11 conferências ok'; END $$;
