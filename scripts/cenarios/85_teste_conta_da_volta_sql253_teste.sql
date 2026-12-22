-- Teste do sql/253 (DEC-451): o teste grátis que conta da volta da clínica, calculada pela agenda. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados, rodado da raiz do repositório (o \i). Tudo numa transação desfeita no fim; dados
-- inventados. O "hoje" é fixo (a rx_central_hoje é trocada só aqui), para as datas não vencerem.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/85_teste_conta_da_volta_sql253_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
\i sql/253_teste_conta_da_volta.sql
CREATE TEMP TABLE relogio AS SELECT DATE '2026-12-22' AS dia;
CREATE OR REPLACE FUNCTION rx_central_hoje() RETURNS date LANGUAGE sql STABLE AS $$ SELECT dia FROM pg_temp.relogio $$;
CREATE FUNCTION pg_temp.em(p date) RETURNS integer LANGUAGE sql AS $$ UPDATE relogio SET dia = p; SELECT rx_teste_volta_rodada(); $$;
CREATE FUNCTION pg_temp.est(p_cli text, p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN RETURN rx_central_cliente('teste_estender', jsonb_build_object('cliente_id', p_cli, 'motivo', 'Recesso combinado', 'confirmacao', 'CONFIRMAR',
    'confirmacao_nome', (SELECT nome_exibicao FROM cadastro WHERE cliente_id = p_cli)) || p, NULL, '10.0.0.1', 'teste');
EXCEPTION WHEN raise_exception THEN RETURN jsonb_build_object('erro', SQLERRM); END $$;
CREATE FUNCTION pg_temp.fim(p_cli text) RETURNS text LANGUAGE sql AS $$ SELECT trial_fim FROM cadastro WHERE cliente_id = p_cli $$;
CREATE FUNCTION pg_temp.fechar(p_cli text, p_dia date, p_medico bigint DEFAULT NULL) RETURNS void LANGUAGE sql AS $$
  INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, medico_id)
  VALUES (p_cli, 'Horário bloqueado', '-', 'BLOQUEIO', (p_dia + time '00:00') AT TIME ZONE 'America/Sao_Paulo', (p_dia + time '23:59') AT TIME ZONE 'America/Sao_Paulo', 'confirmado', 'manual', p_medico) $$;
CREATE FUNCTION pg_temp.h(n int) RETURNS text LANGUAGE sql AS $$ SELECT to_char((now() - n * interval '1 hour') AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS') $$;
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_teste';
-- O teste novo libera os recursos do Gestão (a agenda por médico).
UPDATE estado_workflows SET valor = jsonb_build_object('em', now() - interval '30 days') WHERE workflow = 'teste_gestao' AND chave = 'desde';

-- A: duas profissionais (uma na segunda, quarta e sexta; a outra na terça e quinta). B: comum. C: no ar em teste. D: sem grade.
INSERT INTO cadastro (cliente_id, email, telefone, nome_exibicao, representante_nome, status, ativo, modalidade, plano, onboarding_status, data_aceite, data_golive, trial_fim, instancia_evolution, func_feriados, func_medicos)
SELECT 'CLI-T253-' || x, lower(x) || '253@clinica.test', '4898412530' || n, 'Clínica ' || x, 'Ana', CASE WHEN x = 'C' THEN 'Ativo' ELSE 'Em implantação' END, CASE WHEN x = 'C' THEN 'SIM' ELSE 'NAO' END,
       'teste', '', 'Concluido', pg_temp.h(2), CASE WHEN x = 'C' THEN '2026-12-21' ELSE '' END, CASE WHEN x = 'C' THEN '2026-12-28' ELSE '' END, 'cli-t253-' || lower(x), 'SIM', 'SIM'
  FROM (VALUES ('A', 1), ('B', 2), ('C', 3), ('D', 4)) v(x, n);
INSERT INTO medicos (cliente_id, nome, ativo) VALUES ('CLI-T253-A', 'Dra. Um', true), ('CLI-T253-A', 'Dra. Dois', true);
INSERT INTO grade_medicos (cliente_id, medico_id, dia_semana, hora_inicio, hora_fim)
SELECT cliente_id, id, d, '13:00', '16:30' FROM medicos, unnest(CASE nome WHEN 'Dra. Um' THEN ARRAY[1, 3, 5] ELSE ARRAY[2, 4] END) d WHERE cliente_id = 'CLI-T253-A';
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim) SELECT 'CLI-T253-C', d, '08:00', '12:00' FROM generate_series(1, 5) d;

SELECT pg_temp.ok((SELECT array_agg(d::date::text ORDER BY d) FROM generate_series('2026-12-24'::timestamp, '2027-01-04', '1 day') d WHERE rx_agenda_dia_atende('CLI-T253-A', d::date))
  = ARRAY['2026-12-24', '2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31', '2027-01-04'], 'atende em 24, 28 a 31/12 e 04/01; não no Natal, no Ano Novo nem no fim de semana');

-- a marca
SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', '{"volta_depois_de": "2026-12-21"}') ->> 'erro' LIKE 'A data da volta%', 'data passada é recusada');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', '{"volta_depois_de": "2027-01-22"}') ->> 'erro' LIKE 'A data da volta%', 'mais de 30 dias é recusado');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', '{"volta_depois_de": "31/02/2027"}') ->> 'erro' LIKE 'A data da volta%', 'data errada é recusada');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', '{"dias": "5"}') ->> 'erro' LIKE 'Só dá para estender%', 'em dias, antes do go-live, é recusado como antes');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-A') = '' AND rx_teste_fim_marcado('CLI-T253-A') = '', 'as recusas não gravam nada');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', '{"volta_depois_de": "2027-01-01"}') #>> '{resposta,mensagem}' LIKE 'O teste conta de 04/01/2027%até 11/01/2027%', 'depois de 01/01: conta de 04/01, até 11/01');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-A') = '', 'antes do go-live, o trial_fim fica vazio: ninguém o lê como teste em curso');
SELECT pg_temp.ok((SELECT rx_central_situacao(c) FROM cadastro c WHERE cliente_id = 'CLI-T253-A') IS NOT DISTINCT FROM (SELECT rx_central_situacao(c) FROM cadastro c WHERE cliente_id = 'CLI-T253-B'), 'na Central, a situação da marcada é a mesma da comum');
SELECT pg_temp.ok((rx_central_tela_cliente_ind('CLI-T253-A') #>> '{cliente,teste_volta,volta}') = '2027-01-04' AND rx_central_tela_cliente_ind('CLI-T253-B') #>> '{cliente,teste_volta}' IS NULL, 'a ficha mostra a volta só na marcada');
SELECT pg_temp.ok(rx_teste_fim_marcado('CLI-T253-A') = '2027-01-11' AND rx_teste_fim_marcado('CLI-T253-B') = '', 'o go-live lê 11/01; a comum, vazio');
SELECT pg_temp.ok((SELECT string_agg(right(c.cliente_id, 1), '' ORDER BY 1) FROM cadastro c WHERE c.cliente_id LIKE 'CLI-T253-%' AND rx_teste_espera_inicio(c)) = 'A', 'só a marcada espera a volta');

-- a retomada (e-mail e Maria): a marcada fica de fora
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('retomada_email', 'retomada_consulta_maria', 'retomada_maria_conectar');
UPDATE central_config SET valor = 'onboarding.parado' WHERE chave = 'maria_eventos';
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.test'), ('maria_eventos_chave', repeat('x', 40)) ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
DELETE FROM estado_workflows WHERE workflow = '47_retomada';
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('47_retomada', 'ligada', jsonb_build_object('em', now() - interval '3 hours'));
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto) SELECT x, 'termos', '2026-12-v11', 'cadastro_conta' FROM unnest(ARRAY['CLI-T253-A', 'CLI-T253-B']) x;
CREATE TEMP TABLE lote AS SELECT * FROM rx_retomada_lote(30);
SELECT pg_temp.ok((SELECT count(*) FILTER (WHERE cliente_id = 'CLI-T253-B') = 1 AND count(*) FILTER (WHERE cliente_id = 'CLI-T253-A') = 0 FROM lote), 'o e-mail "Falta conectar" vai à comum, não à marcada');
SELECT pg_temp.ok((SELECT array_agg(ref_externa) FROM maria_saida WHERE ref_externa LIKE 'CLI-T253-%' AND tipo = 'onboarding.parado') = ARRAY['CLI-T253-B'], 'a Maria só é avisada da comum');

-- a agenda muda antes da volta
UPDATE cadastro SET status = 'Ativo', ativo = 'SIM', data_golive = '2026-12-23', trial_fim = rx_teste_fim_marcado(cliente_id) WHERE cliente_id = 'CLI-T253-A';
SELECT pg_temp.fechar('CLI-T253-A', '2027-01-04', (SELECT id FROM medicos WHERE cliente_id = 'CLI-T253-A' AND nome = 'Dra. Dois'));
SELECT pg_temp.em('2026-12-28');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-A') = '2027-01-11', 'fechar 04/01 só para quem não atende nele não muda nada');
SELECT pg_temp.fechar('CLI-T253-A', '2027-01-04'), pg_temp.fechar('CLI-T253-A', '2027-01-05');
SELECT pg_temp.ok(rx_teste_fim_marcado('CLI-T253-A') = '2027-01-13', 'fechou 04 e 05/01: o go-live já leria 13/01');
SELECT pg_temp.em('2026-12-29'), pg_temp.em('2026-12-30');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-A') = '2027-01-13', 'a rodada leva o fim para 13/01');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE cliente_id = 'CLI-T253-A' AND tipo = 'teste_volta_andou') = 1, 'a equipe é avisada uma vez de que andou');
DELETE FROM agendamentos WHERE cliente_id = 'CLI-T253-A';
SELECT pg_temp.em('2026-12-31');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-A') = '2027-01-13', 'reabriu os dias: não volta para trás');
SELECT pg_temp.em('2027-01-06');
SELECT pg_temp.fechar('CLI-T253-A', d::date) FROM generate_series('2027-01-06'::timestamp, '2027-01-08', '1 day') d;
SELECT pg_temp.em('2027-01-07');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-A') = '2027-01-13' AND (SELECT (valor ->> 'travada')::boolean FROM estado_workflows WHERE workflow = 'teste_volta' AND chave = 'CLI-T253-A'), 'o dia chegou: trava, e fechar depois não muda');

-- nenhum dia aberto: a conta não começa, com um aviso só; quando a agenda abre, começa
UPDATE relogio SET dia = '2026-12-22';
SELECT pg_temp.ok(pg_temp.est('CLI-T253-D', '{"volta_depois_de": "2027-01-01"}') #>> '{resposta,mensagem}' LIKE 'A agenda não tem dia%', 'sem dia aberto, a Central diz');
SELECT pg_temp.em('2027-01-10'), pg_temp.em('2027-01-20');
SELECT pg_temp.ok(rx_teste_fim_marcado('CLI-T253-D') = '2027-01-28' AND (rx_teste_volta_info('CLI-T253-D') ->> 'sem_dia')::boolean AND (SELECT rx_teste_espera_inicio(c) FROM cadastro c WHERE cliente_id = 'CLI-T253-D'), 'sem dia aberto, o fim fica à frente e o cadastro não vira parado');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE cliente_id = 'CLI-T253-D' AND tipo = 'teste_volta_sem_dia') = 1, 'a equipe é avisada uma vez');
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim) VALUES ('CLI-T253-D', 5, '08:00', '12:00');
SELECT pg_temp.em('2027-01-20');
SELECT pg_temp.ok(rx_teste_fim_marcado('CLI-T253-D') = '2027-01-29', 'a agenda abriu na sexta 22/01: até 29/01');

-- marcar de novo, antes do go-live, troca a data; o cálculo é rápido
UPDATE relogio SET dia = '2026-12-22';
SELECT pg_temp.est('CLI-T253-B', '{"volta_depois_de": "2027-01-10"}'), pg_temp.est('CLI-T253-B', '{"volta_depois_de": "2027-01-01"}');
SELECT pg_temp.ok((SELECT valor ->> 'depois_de' FROM estado_workflows WHERE workflow = 'teste_volta' AND chave = 'CLI-T253-B') = '2027-01-01' AND pg_temp.fim('CLI-T253-B') = '', 'marcar de novo troca a data, também para antes');
DELETE FROM estado_workflows WHERE workflow = 'teste_volta' AND chave = 'CLI-T253-B';

-- marcada depois do go-live, com o aviso do fim já dado; e a extensão em dias
UPDATE relogio SET dia = '2026-12-26'; UPDATE cadastro SET trial_aviso = '2026-12-26' WHERE cliente_id = 'CLI-T253-C';
SELECT pg_temp.ok(pg_temp.est('CLI-T253-C', '{"volta_depois_de": "2027-01-01", "dias": "7"}') #>> '{resposta,ok}' = 'true' AND pg_temp.fim('CLI-T253-C') = '2027-01-11', 'depois do go-live também vale, no lugar dos dias');
SELECT pg_temp.ok((SELECT trial_aviso FROM cadastro WHERE cliente_id = 'CLI-T253-C') = '', 'o aviso do fim vai sair pela data nova');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-C', '{"dias": "2"}') #>> '{resposta,ok}' = 'true' AND pg_temp.fim('CLI-T253-C') = '2027-01-13', 'estender em dias segue igual');
SELECT pg_temp.em('2026-12-27');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-C') = '2027-01-13', 'a rodada não desfaz a extensão');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-B') = '', 'a clínica comum não muda');
UPDATE cadastro SET modalidade = 'contratado' WHERE cliente_id = 'CLI-T253-C'; SELECT rx_teste_volta_rodada();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = 'teste_volta' AND chave = 'CLI-T253-C'), 'quem contratou perde a marca');
ROLLBACK;
