-- Teste do sql/047 (DEC-103, DEC-104 e DEC-105), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o
-- banco-modelo dos cenários serve: createdb -T rx_modelo_cenarios rx_t47). Tudo roda numa transação desfeita no fim.
-- Uso: psql -v ON_ERROR_STOP=1 -d rx_t47 -f scripts/cenarios/10_remarcar_teste.sql
-- Cada conferência que falha para o arquivo com "ERRO: <o que era esperado>". No fim: "sql/047: N conferências ok".
BEGIN;
SET client_min_messages = notice;

-- Clínicas: rm (Gestão, sem médico), rmm (Gestão, modo médicos, médico com tipo de 50 min) e rmr (Reservio na consulta).
INSERT INTO cadastro (cliente_id, plano, ativo, fuso_horario, func_medicos) VALUES
  ('rm', 'Gestão', 'SIM', 'America/Sao_Paulo', ''), ('rmm', 'Gestão', 'SIM', 'America/Sao_Paulo', 'SIM'),
  ('rmx', 'Gestão', 'SIM', 'America/Sao_Paulo', '');
-- Desde o sql/054 (DEC-122), o remarcar respeita o limite de dias da clínica (vazio = 60): a rm ganha um limite grande para o
-- teste 6 (o Natal do ano que vem) continuar conferindo o feriado.
UPDATE cadastro SET janela_agendamento_dias = '9999' WHERE cliente_id = 'rm';
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim)
  SELECT c, d, '08:00', '18:00' FROM unnest(ARRAY['rm', 'rmm', 'rmx']) c, generate_series(0, 6) d;
INSERT INTO medicos (id, cliente_id, nome, ativo) VALUES (94701, 'rmm', 'Dra. Teste', true), (94702, 'rmx', 'Dr. Sem Botão', true);
INSERT INTO grade_medicos (cliente_id, medico_id, dia_semana, hora_inicio, hora_fim)
  SELECT 'rmm', 94701, d, '08:00', '12:00' FROM generate_series(0, 6) d;
INSERT INTO tipos_consulta (id, cliente_id, medico_id, nome, duracao_min) VALUES (94711, 'rmm', 94701, 'Primeira consulta', 50);

CREATE TEMP TABLE t_dia AS
  SELECT d::date AS dia FROM generate_series(current_date + 10, current_date + 40, interval '1 day') d
  WHERE feriado_nome('rm', d::date) IS NULL AND feriado_nome('rm', (d + interval '1 day')::date) IS NULL LIMIT 1;

-- h(dia + n, 'HH:MI') no horário de Brasília.
CREATE FUNCTION pg_temp.h(p_mais int, p_hora text) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT (((SELECT dia FROM t_dia) + p_mais)::text || ' ' || p_hora)::timestamp AT TIME ZONE 'America/Sao_Paulo' $$;
CREATE FUNCTION pg_temp.iso(t timestamptz) RETURNS text LANGUAGE sql AS $$
  SELECT to_char(t AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' $$;
CREATE TEMP TABLE t_ok (n int);
INSERT INTO t_ok VALUES (0);
CREATE FUNCTION pg_temp.confere(p_obtido text, p_esperado text, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_obtido IS DISTINCT FROM p_esperado THEN
    RAISE EXCEPTION 'ERRO: % (esperado %, veio %)', p_o_que, p_esperado, p_obtido;
  END IF;
  UPDATE t_ok SET n = n + 1;
END $$;

-- Consultas: 94801 (rm, conversa 7001, paga, link enviado, lembrete 48 já foi, presença confirmada); 94802 (rm, outra
-- pessoa às 14h); 94803 (rm, já passou); 94804 (rm, Reservio); 94805 (rmm, médico com tipo); 94806 e 94807 (rm, mesmo
-- telefone e mesmo horário, conversas diferentes).
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id,
                          pago_em, pago_origem, pagamento_link_enviado_em, lembretes_enviados, presenca_confirmada, presenca_em)
VALUES (94801, 'rm', 'Ana Teste', '5548999990001', 'Consulta', pg_temp.h(0, '10:00'), pg_temp.h(0, '10:30'), 'confirmado', 'ia', 7001,
        now() - interval '1 hour', 'painel', now() - interval '2 hours', '48', true, now() - interval '1 hour');
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id) VALUES
  (94802, 'rm', 'Bia Outra', '5548999990002', 'Consulta', pg_temp.h(0, '14:00'), pg_temp.h(0, '14:30'), 'confirmado', 'ia', 7002),
  (94803, 'rm', 'Ana Teste', '5548999990001', 'Consulta', date_trunc('minute', now()) - interval '2 hours', date_trunc('minute', now()) - interval '90 minutes', 'confirmado', 'ia', 7001),
  (94805, 'rmm', 'Caio Tipo', '5548999990005', 'Primeira consulta', pg_temp.h(0, '09:00'), pg_temp.h(0, '09:50'), 'confirmado', 'ia', 7005),
  (94806, 'rm', 'Duda Um', '5548999990006', 'Consulta', pg_temp.h(1, '15:00'), pg_temp.h(1, '15:30'), 'confirmado', 'manual', NULL),
  (94807, 'rm', 'Edu Dois', '5548999990006', 'Consulta', pg_temp.h(1, '15:00'), pg_temp.h(1, '15:30'), 'confirmado', 'manual', NULL);
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id, externo_plataforma, externo_id)
VALUES (94804, 'rm', 'Rui Reservio', '5548999990004', 'Consulta', pg_temp.h(0, '16:00'), pg_temp.h(0, '16:30'), 'confirmado', 'ia', 7004, 'reservio', 'R-1');
UPDATE agendamentos SET tipo_consulta_id = 94711, medico_id = 94701 WHERE id = 94805;

-- Avisos de eventos ligados para rm (Enterprise interna), para conferir o "remarcou".
UPDATE cadastro SET interna = 'SIM' WHERE cliente_id = 'rm';
INSERT INTO avisos_destinos (cliente_id, url, segredo) VALUES ('rm', 'https://exemplo.com/avisos', 'segredo-de-teste');

-- r(...) = rx_agenda_remarcar com os parâmetros do workflow 10 (telefone, conversa, início atual, novo início, novo fim).
CREATE FUNCTION pg_temp.r(p_cli text, p_tel text, p_conv bigint, p_atual timestamptz, p_ini timestamptz, p_fim timestamptz,
                          p_ag text DEFAULT 'SIM') RETURNS text LANGUAGE sql AS $$
  SELECT rx_agenda_remarcar(p_cli, p_tel, p_conv, pg_temp.iso(p_atual), pg_temp.iso(p_ini), pg_temp.iso(p_fim), 'America/Sao_Paulo', 'SIM', p_ag) $$;

-- 1) Botão Agendamento desligado: não muda nada.
SELECT pg_temp.confere(pg_temp.r('rm', '', 7001, pg_temp.h(0, '10:00'), pg_temp.h(0, '11:00'), pg_temp.h(0, '11:30'), 'NAO'), 'desligado', 'agendamento desligado');
-- 2) Início atual errado.
SELECT pg_temp.confere(pg_temp.r('rm', '', 7001, pg_temp.h(0, '10:15'), pg_temp.h(0, '11:00'), pg_temp.h(0, '11:30')), 'nao_encontrado', 'consulta que não existe');
-- 3) Conversa de outra pessoa, sem telefone: não acha a consulta da Ana.
SELECT pg_temp.confere(pg_temp.r('rm', '', 7002, pg_temp.h(0, '10:00'), pg_temp.h(0, '11:00'), pg_temp.h(0, '11:30')), 'nao_encontrado', 'consulta de outra conversa');
-- 4) Conflito com a consulta da Bia (14h).
SELECT pg_temp.confere(pg_temp.r('rm', '', 7001, pg_temp.h(0, '10:00'), pg_temp.h(0, '14:00'), pg_temp.h(0, '14:30')), 'conflito', 'horário ocupado');
-- 5) Fora da grade (19h).
SELECT pg_temp.confere(pg_temp.r('rm', '', 7001, pg_temp.h(0, '10:00'), pg_temp.h(0, '19:00'), pg_temp.h(0, '19:30')), 'fora_da_grade', 'fora da grade');
-- 6) Feriado nacional (o próximo Natal, a grade vale todos os dias).
SELECT pg_temp.confere(rx_agenda_remarcar('rm', '', 7001, pg_temp.iso(pg_temp.h(0, '10:00')),
         to_char(make_date(EXTRACT(YEAR FROM now())::int + 1, 12, 25), 'YYYY-MM-DD') || 'T10:00:00-03:00',
         to_char(make_date(EXTRACT(YEAR FROM now())::int + 1, 12, 25), 'YYYY-MM-DD') || 'T10:30:00-03:00', 'America/Sao_Paulo', 'SIM', 'SIM'),
       'feriado', 'feriado');
-- 7) Horário no passado e consulta que já passou.
SELECT pg_temp.confere(pg_temp.r('rm', '', 7001, pg_temp.h(0, '10:00'), now() - interval '1 day', now() - interval '1 day' + interval '30 minutes'), 'horario_passado', 'novo horário no passado');
SELECT pg_temp.confere(rx_agenda_remarcar('rm', '', 7001, (SELECT pg_temp.iso(inicio) FROM agendamentos WHERE id = 94803),
         pg_temp.iso(pg_temp.h(0, '11:00')), pg_temp.iso(pg_temp.h(0, '11:30')), 'America/Sao_Paulo', 'SIM', 'SIM'), 'ja_passou', 'consulta que já passou');
-- 8) Consulta ligada ao Reservio: a IA cancela e cria, como antes.
SELECT pg_temp.confere(pg_temp.r('rm', '', 7004, pg_temp.h(0, '16:00'), pg_temp.h(0, '17:00'), pg_temp.h(0, '17:30')), 'integracao', 'consulta do Reservio');
-- 9) Duas consultas no mesmo telefone e horário: não escolhe sozinha.
SELECT pg_temp.confere(pg_temp.r('rm', '5548999990006', NULL, pg_temp.h(1, '15:00'), pg_temp.h(1, '16:00'), pg_temp.h(1, '16:30')), 'mais_de_uma', 'duas consultas iguais');
-- 10) Mesmo horário.
SELECT pg_temp.confere(pg_temp.r('rm', '', 7001, pg_temp.h(0, '10:00'), pg_temp.h(0, '10:00'), pg_temp.h(0, '10:30')), 'mesmo_horario', 'mesmo horário');
-- Nada mudou até aqui.
SELECT pg_temp.confere((SELECT count(*)::text FROM avisos_saida WHERE cliente_id = 'rm'), '0', 'nenhum aviso antes da remarcação');

-- 11) Remarca a Ana para as 11h pela conversa: a MESMA consulta, pagamento e link mantidos, lembretes e presença zerados.
SELECT pg_temp.confere(pg_temp.r('rm', '', 7001, pg_temp.h(0, '10:00'), pg_temp.h(0, '11:00'), pg_temp.h(0, '11:30')), '94801', 'remarcou a mesma consulta');
SELECT pg_temp.confere((SELECT concat_ws('|', inicio = pg_temp.h(0, '11:00'), fim = pg_temp.h(0, '11:30'), status, pago_em IS NOT NULL, pago_origem,
                                          pagamento_link_enviado_em IS NOT NULL, lembretes_enviados, presenca_confirmada, presenca_em IS NULL, alterado_por, visto)
                        FROM agendamentos WHERE id = 94801),
       't|t|confirmado|t|painel|t||f|t|ia|f', 'consulta remarcada com pagamento mantido e lembretes zerados');
SELECT pg_temp.confere((SELECT count(*)::text FROM agendamentos WHERE cliente_id = 'rm' AND nome_paciente = 'Ana Teste'), '2', 'nenhuma consulta nova criada');
SELECT pg_temp.confere((SELECT evento || '|' || origem || '|' || (dados -> 'consulta' ->> 'id') || '|' || (dados -> 'anterior' ->> 'inicio' IS NOT NULL)
                        FROM avisos_saida WHERE cliente_id = 'rm'), 'remarcou|ia|94801|true', 'aviso remarcou');
-- 12) De novo, agora pelo telefone (sem conversa) e sem fim: mantém os 30 minutos.
SELECT pg_temp.confere(rx_agenda_remarcar('rm', '(48) 99999-0001', NULL, pg_temp.iso(pg_temp.h(0, '11:00')), pg_temp.iso(pg_temp.h(1, '09:00')), '',
                                          'America/Sao_Paulo', 'SIM', 'SIM'), '94801', 'remarcou pelo telefone');
SELECT pg_temp.confere((SELECT (fim - inicio)::text FROM agendamentos WHERE id = 94801), '00:30:00', 'duração mantida sem fim');

-- 13) Modo médicos: grade do médico (8h às 12h) e fim pela duração do tipo (50 min), mesmo com outro fim informado.
SELECT pg_temp.confere(rx_modo_medicos('rmm')::text, 'true', 'modo médicos com o botão ligado');
SELECT pg_temp.confere(pg_temp.r('rmm', '', 7005, pg_temp.h(0, '09:00'), pg_temp.h(0, '13:00'), pg_temp.h(0, '13:30')), 'fora_da_grade', 'fora da grade do médico');
SELECT pg_temp.confere(pg_temp.r('rmm', '', 7005, pg_temp.h(0, '09:00'), pg_temp.h(0, '10:00'), pg_temp.h(0, '10:15')), '94805', 'remarcou com médico');
SELECT pg_temp.confere((SELECT concat_ws('|', (fim - inicio)::text, medico_id, tipo_consulta_id) FROM agendamentos WHERE id = 94805),
       '00:50:00|94701|94711', 'médico e tipo mantidos, fim pela duração do tipo');

-- 14) #77: médico cadastrado sem o botão não liga o modo médicos; com o botão, liga.
SELECT pg_temp.confere(rx_modo_medicos('rmx')::text, 'false', 'médico sem o botão');
UPDATE cadastro SET func_medicos = 'SIM' WHERE cliente_id = 'rmx';
SELECT pg_temp.confere(rx_modo_medicos('rmx')::text, 'true', 'médico com o botão');
UPDATE cadastro SET plano = 'Essencial' WHERE cliente_id = 'rmx';
SELECT pg_temp.confere(rx_modo_medicos('rmx')::text || '|' || (SELECT func_medicos FROM cadastro WHERE cliente_id = 'rmx'), 'false|', 'ao descer para o Essencial, o botão desliga');

-- 15) #86: data do aceite nos dois formatos no /cobrar-agora; exclusões ficam no fim do contrato.
UPDATE cadastro SET _aceite_termos = 'SIM', data_aceite = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS') WHERE cliente_id = 'rm';
SELECT pg_temp.confere(rx_cobrar_agora_pode('rm')::text, 'true', 'aceite agora no formato novo');
UPDATE cadastro SET data_aceite = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY, HH24:MI:SS') WHERE cliente_id = 'rm';
SELECT pg_temp.confere(rx_cobrar_agora_pode('rm')::text, 'true', 'aceite agora no formato antigo');
UPDATE cadastro SET data_aceite = to_char((now() - interval '1 hour') AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS') WHERE cliente_id = 'rm';
SELECT pg_temp.confere(rx_cobrar_agora_pode('rm')::text, 'false', 'aceite de 1 hora atrás');
INSERT INTO pacientes_exclusoes (cliente_id, paciente_id, origem) VALUES ('rm', 'P-EXCLUIDO1', 'painel');
SELECT rx_clinica_apagar('rm');
SELECT pg_temp.confere((SELECT count(*)::text FROM pacientes_exclusoes WHERE cliente_id = 'rm'), '1', 'exclusão fica no fim do contrato');
SELECT pg_temp.confere((SELECT count(*)::text FROM agendamentos WHERE cliente_id = 'rm'), '0', 'o resto sai no fim do contrato');

SELECT 'sql/047: ' || n || ' conferências ok' AS resultado FROM t_ok;
ROLLBACK;
