-- Teste do sql/256 (DEC-455): os avisos do pós-venda à Maria, num banco LOCAL com tudo aplicado (o banco-modelo dos
-- cenários serve). Tudo roda numa transação desfeita no fim. Só dados inventados.
-- Confere:
--   1) os 3 tipos na maria_eventos, uma vez cada, e nada mandado por atraso, cancelamento ou parada de antes;
--   2) a cobrança: o vencimento e o link; uma por cobrança; sem link, sem vencimento ou por fora do Asaas, nada; a paga na
--      espera não vai;
--   3) o cancelamento diz se era teste grátis;
--   4) a parada: aos 14 dias, sem contar as férias da agenda, só de quem chega depois do "desde", nunca em teste nem de saída;
--   5) a consulta de estado: por fora do Asaas, em dia.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_pos_venda_sql256_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.n(p_tipo text) RETURNS integer LANGUAGE sql AS $$ SELECT count(*)::int FROM maria_saida WHERE tipo = p_tipo $$;

-- 1) a lista
SELECT pg_temp.ok((SELECT count(*) = 3 FROM unnest(string_to_array((SELECT valor FROM central_config WHERE chave = 'maria_eventos'), ',')) t
                    WHERE t IN ('cliente.cancelamento', 'cliente.parou', 'cobranca.atrasada')), 'os 3 tipos na lista, uma vez cada');
SELECT pg_temp.ok(pg_temp.n('cliente.cancelamento') + pg_temp.n('cliente.parou') + pg_temp.n('cobranca.atrasada') = 0, 'nada na fila só por aplicar o SQL');

DELETE FROM maria_saida; DELETE FROM maria_bloqueados;
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, telefone, numero_whatsapp, representante_nome, data_aceite, data_golive, inadimplencia_aviso)
SELECT 'CLI-T256-' || x, 'Ativo', 'SIM', 'contratado', 'Essencial', '(48) 90000-56' || lpad(i::text, 2, '0'), '489000057' || lpad(i::text, 2, '0'), 'Dona Inventada', '2026-01-05', '2026-01-10', ''
  FROM unnest(ARRAY['A', 'B', 'C', 'D', 'E', 'F', 'G']) WITH ORDINALITY t(x, i);

-- 2) a cobrança
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T256-A', 5, '') IS NULL AND rx_maria_cobranca_atrasada('CLI-T256-A', 5, NULL) IS NULL, 'sem o link, nada');
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T256-A', 0, 'https://www.asaas.com/i/um') IS NULL AND rx_maria_cobranca_atrasada('CLI-T256-A', NULL, 'https://www.asaas.com/i/um') IS NULL, 'sem o vencimento, nada');
UPDATE cadastro SET pagamento_fora_asaas = 'SIM' WHERE cliente_id = 'CLI-T256-A';
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T256-A', 5, 'https://www.asaas.com/i/um') IS NULL, 'paga por fora do Asaas, nada');
DELETE FROM maria_saida;
UPDATE cadastro SET pagamento_fora_asaas = '', inadimplencia_aviso = to_char(rx_central_hoje(), 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T256-A';
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T256-A', 5, 'https://www.asaas.com/i/um') IS NOT NULL, 'com tudo, o aviso entra');
SELECT pg_temp.ok((SELECT corpo->'dados' FROM maria_saida WHERE tipo = 'cobranca.atrasada')
                  = jsonb_build_object('dias', 5, 'vencimento', to_char(rx_central_hoje() - 5, 'YYYY-MM-DD'), 'link_pagamento', 'https://www.asaas.com/i/um'), 'o vencimento e o link da cobrança');
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T256-A', 9, 'https://www.asaas.com/i/um') IS NULL, 'a mesma cobrança, outro dia: nada');
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T256-A', 5, 'https://www.asaas.com/i/dois') IS NOT NULL, 'outra cobrança: outro aviso');
SELECT count(*) FROM rx_maria_saida_lote(1);
SELECT pg_temp.ok((SELECT count(*) = 2 FROM maria_saida WHERE tipo = 'cobranca.atrasada' AND estado = 'pendente'), 'em aberto, espera na fila');
UPDATE cadastro SET inadimplencia_aviso = '', asaas_ultimo_pagamento = to_char(rx_central_hoje(), 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T256-A';
SELECT count(*) FROM rx_maria_saida_lote(1);
SELECT pg_temp.ok((SELECT count(*) = 2 FROM maria_saida WHERE tipo = 'cobranca.atrasada' AND estado = 'venceu' AND corpo IS NULL), 'paga na espera: não vai');

-- 3) o cancelamento
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, expira_em) VALUES
  ('CLI-T256-A', 1, 'a@exemplo.test', 't256-a', now() + interval '1 day'), ('CLI-T256-B', 1, 'b@exemplo.test', 't256-b', now() + interval '1 day');
UPDATE conta_exclusoes SET confirmado_em = now(), caso = 'mensal' WHERE link_hash = 't256-a';
UPDATE conta_exclusoes SET confirmado_em = now(), caso = 'teste' WHERE link_hash = 't256-b';
SELECT pg_temp.ok((SELECT corpo->'dados'->>'em_teste' = 'false' FROM maria_saida WHERE tipo = 'cliente.cancelamento' AND ref_externa = 'CLI-T256-A'), 'a contratada que cancela');
SELECT pg_temp.ok((SELECT corpo->'dados'->>'em_teste' = 'true' FROM maria_saida WHERE tipo = 'cliente.cancelamento' AND ref_externa = 'CLI-T256-B'), 'a do teste grátis vai com a marca');

-- 4) a parada. A C chega hoje aos 14 dias; a D já tinha chegado; a E está em teste; a F está de saída; a G voltou de férias.
UPDATE estado_workflows SET valor = jsonb_build_object('dia', to_char(rx_central_hoje() - 3, 'YYYY-MM-DD')) WHERE workflow = '44_parados' AND chave = 'desde';
DELETE FROM estado_workflows WHERE workflow = '44_parados' AND chave = 'dia';
INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas) SELECT 'CLI-T256-' || x, rx_central_hoje() - d, 2, 2
  FROM (VALUES ('A', 1), ('B', 13), ('C', 14), ('D', 17), ('E', 14), ('F', 14), ('G', 15)) t(x, d);
UPDATE cadastro SET modalidade = 'teste' WHERE cliente_id = 'CLI-T256-E';
UPDATE cadastro SET cancelar_em = to_char(rx_central_hoje() + 20, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T256-F';
-- As férias marcadas na agenda: a G atende de segunda a sexta e bloqueou os 10 dias antes de hoje.
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim) SELECT 'CLI-T256-G', d, '08:00', '12:00' FROM generate_series(1, 5) d;
INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, status, criado_por, inicio, fim)
VALUES ('CLI-T256-G', 'Bloqueio', '', 'BLOQUEIO', 'confirmado', 'manual', (rx_central_hoje() - 10)::timestamp AT TIME ZONE 'America/Sao_Paulo', rx_central_hoje()::timestamp AT TIME ZONE 'America/Sao_Paulo');
SELECT pg_temp.ok(rx_maria_dias_da_semana('CLI-T256-G') = '{1,2,3,4,5}' AND rx_maria_dias_da_semana('CLI-T256-C') = '{}', 'os dias da semana de quem tem e de quem não tem agenda');
SELECT pg_temp.ok(rx_maria_parados() = 1, 'um aviso só');
SELECT pg_temp.ok((SELECT ref_externa = 'CLI-T256-C' AND corpo->'dados' = '{"dias_sem_uso": 14}' FROM maria_saida WHERE tipo = 'cliente.parou'), 'a que chegou aos 14 dias; a de antes, a em teste, a de saída e a de férias, não');
SELECT pg_temp.ok(rx_maria_dias_sem_uso('CLI-T256-G', rx_central_hoje() - 15, rx_central_hoje(), rx_maria_dias_da_semana('CLI-T256-G')) BETWEEN 5 AND 9, 'as férias não contam; o fim de semana conta');
DELETE FROM maria_saida; DELETE FROM estado_workflows WHERE workflow = '44_parados';
SELECT pg_temp.ok(rx_maria_parados() = 0, 'sem saber de quando vale, nada sai');
-- O aviso entregue sai da fila em 30 dias: a mesma parada, com o "desde" antigo, não volta a avisar.
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('44_parados', 'desde', '{"dia": "2026-01-01"}');
UPDATE uso_mensagens SET dia = rx_central_hoje() - 45 WHERE cliente_id = 'CLI-T256-C';
SELECT pg_temp.ok(rx_maria_parados() = 0 AND pg_temp.n('cliente.parou') = 0, 'a parada de 45 dias não avisa de novo');
-- O limite de tempo do banco na conta dos dias: a fila da Maria segue, e a conta não roda de novo no mesmo dia.
UPDATE uso_mensagens SET dia = rx_central_hoje() - 14 WHERE cliente_id = 'CLI-T256-C';
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim) SELECT 'CLI-T256-C', d, '08:00', '12:00' FROM generate_series(0, 6) d;
DELETE FROM estado_workflows WHERE workflow = '44_parados' AND chave = 'dia';
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test'), ('maria_eventos_chave', 'chave-de-teste-dos-cenarios-inventada')
ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (gen_random_uuid(), 'cliente.golive', 'CLI-T256-B', '{}');
CREATE OR REPLACE FUNCTION rx_agenda_dia_atende(p_cliente text, p_dia date) RETURNS boolean LANGUAGE sql VOLATILE AS $$ SELECT pg_sleep(1) IS NOT NULL $$;
SET LOCAL statement_timeout = '700ms';
SELECT pg_temp.ok((SELECT count(*) = 1 FROM rx_maria_saida_lote(20) WHERE tipo = 'cliente.golive'), 'com o limite de tempo estourado, a fila segue');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_maria_saida_lote(20)) AND pg_temp.n('cliente.parou') = 0, 'e a conta espera o dia seguinte');
SET LOCAL statement_timeout = 0;

-- 5) a consulta de estado
INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (gen_random_uuid(), 'cliente.golive', 'CLI-T256-D', '{}');
UPDATE cadastro SET inadimplencia_aviso = to_char(rx_central_hoje() - 1, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T256-D';
SELECT pg_temp.ok(rx_maria_estado('clinica', 'CLI-T256-D')->>'cobranca' = 'atrasada', 'em atraso');
UPDATE cadastro SET pagamento_fora_asaas = 'SIM' WHERE cliente_id = 'CLI-T256-D';
SELECT pg_temp.ok(rx_maria_estado('clinica', 'CLI-T256-D')->>'cobranca' = 'em_dia', 'por fora do Asaas, em dia');
ROLLBACK;
