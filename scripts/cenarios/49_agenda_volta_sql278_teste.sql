-- Teste do sql/278 (DEC-489): o dia em que a clínica fechada volta a atender, na consulta de estado da Maria. Num banco LOCAL com
-- tudo aplicado (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim. Só dados inventados.
-- O "hoje" é escolhido no teste, com o calendário de verdade. Confere:
--   1) o recesso, as férias de um médico só, o feriado, a emenda e a folga de toda semana;
--   2) sem agenda, fechada por mais de 60 dias e aberta em parte do dia;
--   3) a resposta da clínica e a do lead com e sem conta; o que já saía continua igual, e a resposta abaixo de 1 KB.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/49_agenda_volta_sql278_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE OR REPLACE FUNCTION rx_central_hoje() RETURNS date LANGUAGE sql STABLE AS $$ SELECT current_setting('teste.hoje')::date $$;
CREATE FUNCTION pg_temp.volta(p_cliente text, p_hoje date) RETURNS text LANGUAGE plpgsql AS $$
BEGIN PERFORM set_config('teste.hoje', p_hoje::text, true); RETURN COALESCE(to_char(rx_agenda_volta_em(p_cliente), 'YYYY-MM-DD'), 'aberta'); END $$;
CREATE FUNCTION pg_temp.fecha(p_cliente text, p_de timestamp, p_ate timestamp, p_medico bigint DEFAULT NULL) RETURNS void LANGUAGE sql AS $$
  INSERT INTO agendamentos (cliente_id, medico_id, nome_paciente, telefone_paciente, servico, status, criado_por, inicio, fim)
  VALUES (p_cliente, p_medico, 'Bloqueio', '', 'BLOQUEIO', 'confirmado', 'manual', p_de AT TIME ZONE 'America/Sao_Paulo', p_ate AT TIME ZONE 'America/Sao_Paulo') $$;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, data_golive, telefone, func_feriados)
SELECT 'CLI-T278-' || x, 'Ativo', 'SIM', 'contratado', 'Gestao', '2026-11-01', '48900002780' || ascii(x), 'SIM' FROM unnest(ARRAY['A', 'B', 'C', 'D', 'E']) x;
-- A: de segunda a sexta. B: só terça e quinta. C: sem agenda. D: de segunda a sexta, fechada por meses. E: de segunda a sexta.
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim)
SELECT 'CLI-T278-' || c, d, time '08:00', time '12:00' FROM (VALUES ('A'), ('D'), ('E')) v(c), generate_series(1, 5) d UNION ALL SELECT 'CLI-T278-B', d, time '08:00', time '12:00' FROM unnest(ARRAY[2, 4]) d;
SELECT pg_temp.fecha('CLI-T278-A', '2026-12-21 00:00', '2027-01-05 00:00'), pg_temp.fecha('CLI-T278-B', '2026-12-28 00:00', '2027-01-11 00:00'),
       pg_temp.fecha('CLI-T278-D', '2026-12-21 00:00', '2027-06-01 00:00'), pg_temp.fecha('CLI-T278-E', '2026-12-28 08:00', '2026-12-28 11:00');

-- 1) o recesso de 21/12 a 04/01 (uma segunda), a folga e o feriado
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-A', '2026-12-18') = 'aberta', 'a sexta antes do recesso: aberta');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-A', '2026-12-28') = '2027-01-05', 'no meio do recesso: a volta na terça, 05/01');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-A', '2026-12-27') = '2027-01-05', 'no domingo dentro do recesso: a mesma volta');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-A', '2026-12-25') = '2027-01-05', 'no Natal dentro do recesso: a mesma volta');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-A', '2027-01-05') = 'aberta', 'no dia da volta: aberta');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-A', '2027-01-16') = 'aberta', 'o sábado de sempre: não é fechada');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-B', '2027-01-18') = 'aberta', 'a segunda de quem só abre terça e quinta: não é fechada');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-B', '2026-12-30') = '2027-01-12', 'quem só abre terça e quinta, no recesso: a terça, 12/01');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-A', '2027-09-07') = '2027-09-08', 'o feriado de 7 de setembro, numa terça: o dia seguinte');
UPDATE cadastro SET func_feriados = 'NAO' WHERE cliente_id = 'CLI-T278-A';
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-A', '2027-09-07') = 'aberta', 'quem atende no feriado: aberta');

-- 2) os limites
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-C', '2026-12-28') = 'aberta', 'sem agenda: vazia');
SELECT pg_temp.ok(pg_temp.volta('CLI-NAO-EXISTE', '2026-12-28') = 'aberta', 'quem não existe: vazia');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-D', '2027-01-04') = '2027-03-05', 'fechada por mais de 60 dias: o 60º dia');
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-E', '2026-12-28') = 'aberta', 'fechada só em parte do dia: aberta');
INSERT INTO medicos (cliente_id, nome) VALUES ('CLI-T278-E', 'Pessoa Inventada');
SELECT pg_temp.fecha('CLI-T278-E', '2026-12-29 00:00', '2026-12-30 00:00', (SELECT id FROM medicos WHERE cliente_id = 'CLI-T278-E'));
SELECT pg_temp.ok(pg_temp.volta('CLI-T278-E', '2026-12-29') = CASE WHEN rx_agenda_dia_atende('CLI-T278-E', '2026-12-29') THEN 'aberta' ELSE '2026-12-30' END, 'o bloqueio de um médico segue a regra da agenda');

-- 3) a resposta
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES
  ('Pessoa Inventada A', 'Clínica A', 'a278@exemplo.test', '4890000278065', now() - interval '3 hours'), ('Pessoa Inventada Z', 'Clínica Z', 'z278@exemplo.test', '48900002799', now() - interval '3 hours');
UPDATE cadastro SET telefone = '48900002798', data_aceite = '2026-11-01' WHERE cliente_id = 'CLI-T278-A';
UPDATE pedidos_demonstracao SET telefone = '48900002798' WHERE nome = 'Pessoa Inventada A';
DELETE FROM maria_saida; DELETE FROM maria_bloqueados;
INSERT INTO maria_saida (tipo, ref_externa) SELECT 'cliente.golive', cliente_id FROM cadastro WHERE cliente_id LIKE 'CLI-T278-%' UNION ALL SELECT 'formulario.enviado', id::text FROM pedidos_demonstracao WHERE nome LIKE 'Pessoa Inventada _';
SELECT set_config('teste.hoje', '2026-12-28', true);
CREATE TEMP TABLE r AS SELECT 'clinica' AS q, rx_maria_estado('clinica', 'CLI-T278-A') AS j UNION ALL SELECT 'sem agenda', rx_maria_estado('clinica', 'CLI-T278-C')
  UNION ALL SELECT 'lead ' || right(nome, 1), rx_maria_estado('lead', id::text) FROM pedidos_demonstracao WHERE nome LIKE 'Pessoa Inventada _';
SELECT pg_temp.ok((SELECT j->>'agenda_volta_em' = '2027-01-05' FROM r WHERE q = 'clinica'), 'a clínica: a volta na resposta');
SELECT pg_temp.ok((SELECT j ? 'agenda_volta_em' AND j->>'agenda_volta_em' IS NULL FROM r WHERE q = 'sem agenda'), 'sem agenda: o campo vazio');
SELECT pg_temp.ok((SELECT (j->>'tem_conta')::boolean AND j->>'agenda_volta_em' = '2027-01-05' FROM r WHERE q = 'lead A'), 'o lead com conta: a volta da clínica dele');
SELECT pg_temp.ok((SELECT NOT (j->>'tem_conta')::boolean AND j->>'agenda_volta_em' IS NULL FROM r WHERE q = 'lead Z'), 'o lead sem conta: vazio');
SELECT pg_temp.ok((SELECT ARRAY(SELECT jsonb_object_keys(j) ORDER BY 1) = ARRAY['agenda_volta_em', 'cancelamento_em', 'cancelamento_pedido', 'cobranca', 'cobranca_dias_atraso', 'consultado_em', 'etapa', 'etapa_codigo',
  'no_ar_desde', 'plano', 'ref', 'relacao', 'teste_fim', 'tipo', 'ultima_mensagem_ha_dias', 'whatsapp_conectado', 'whatsapp_desde'] FROM r WHERE q = 'clinica'), 'só os campos do contrato');
SELECT pg_temp.ok((SELECT bool_and(octet_length(j::text) < 900) FROM r), 'bem abaixo de 1 KB');
ROLLBACK;
