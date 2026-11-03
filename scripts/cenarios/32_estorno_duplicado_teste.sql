-- Teste do sql/088 (pente fino da camada 2, o banco): o estorno de um pagamento quando a consulta foi paga duas vezes
-- pelo Asaas da clínica. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários
-- serve). Tudo roda numa transação desfeita no fim. Os dados são de teste (nenhuma chave verdadeira).
-- O caso: o paciente pagou dois links da mesma consulta. O primeiro marcou a consulta como paga; o segundo ficou
-- "duplicado" e o 32 avisa para a clínica devolver um deles pelo Asaas dela, sem dizer qual. Se a clínica estorna o
-- PRIMEIRO, o segundo pagamento continua valendo: a consulta precisa continuar paga (antes do sql/088, ela era
-- desmarcada, e a rotina de 15 minutos criava um link novo para o lembrete, como se nada tivesse sido pago).
-- Confere também que o estorno de um pagamento único (sem duplicado) desmarca a consulta, como sempre, e que o estorno
-- dos dois desmarca.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/32_estorno_duplicado_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

INSERT INTO config_segredos (nome, valor) SELECT 'chave_integracao', 'segredo-local-do-teste'
WHERE NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'chave_integracao');
INSERT INTO cadastro (cliente_id, nome_exibicao, plano, ativo, status, modalidade, func_pagamento_link, pagamento_no_lembrete, pagamento_valor_padrao)
VALUES ('CLI-ESTORNO', 'Clínica do Estorno', 'Gestao', 'SIM', 'Ativo', 'contratado', 'SIM', 'SIM', '200.00');
SELECT pg_temp.ok((rx_pagamento_asaas_conectar('CLI-ESTORNO', '$aact_hmlg_SOMENTEFORMATODETESTExxxxxxxxxx', 'Clínica do Estorno (sandbox)', 'wh_estorno',
  'PUBLICOESTORNOPUBLICOESTORNO', 'TOKENESTORNOTESTETOKENESTORNOTESTE12345', '2026-11-v8', '127.0.0.1', 'teste') ->> 'ok')::boolean, 'Asaas da clínica conectado');
-- duas consultas amanhã (dentro das 75 horas da rotina): 1 paga duas vezes; 2 paga uma vez
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por) VALUES
  (98801, 'CLI-ESTORNO', 'Paciente Dois Pagamentos', '11988880001', 'Consulta', now() + interval '1 day', now() + interval '1 day 30 min', 'confirmado', 'manual'),
  (98802, 'CLI-ESTORNO', 'Paciente Um Pagamento', '11988880002', 'Consulta', now() + interval '1 day 1 hour', now() + interval '1 day 90 min', 'confirmado', 'manual');
INSERT INTO pagamentos_consulta (cliente_id, agendamento_id, link_id, url, valor) VALUES
  ('CLI-ESTORNO', 98801, 'lnk_primeiro', 'https://sandbox.asaas.com/c/primeiro', 200),
  ('CLI-ESTORNO', 98801, 'lnk_segundo', 'https://sandbox.asaas.com/c/segundo', 200),
  ('CLI-ESTORNO', 98802, 'lnk_unico', 'https://sandbox.asaas.com/c/unico', 200);
CREATE FUNCTION pg_temp.pc(p_link text) RETURNS bigint LANGUAGE sql AS $$ SELECT id FROM pagamentos_consulta WHERE cliente_id = 'CLI-ESTORNO' AND link_id = p_link $$;
CREATE FUNCTION pg_temp.aviso(p_link text, p_pay text, p_status text) RETURNS text LANGUAGE sql AS $$
  SELECT rx_pagamento_asaas_confirmar('CLI-ESTORNO', pg_temp.pc(p_link), jsonb_build_object('id', p_pay, 'paymentLink', p_link, 'status', p_status, 'value', 200)) ->> 'acao' $$;
CREATE FUNCTION pg_temp.paga(p_id bigint) RETURNS boolean LANGUAGE sql AS $$ SELECT pago_em IS NOT NULL FROM agendamentos WHERE id = p_id $$;

-- a consulta paga duas vezes
SELECT pg_temp.ok(pg_temp.aviso('lnk_primeiro', 'pay_primeiro', 'RECEIVED') = 'pago' AND pg_temp.paga(98801), 'o primeiro pagamento marca a consulta como paga');
SELECT pg_temp.ok(pg_temp.aviso('lnk_segundo', 'pay_segundo', 'RECEIVED') = 'duplicado' AND pg_temp.paga(98801), 'o segundo fica "duplicado" e a consulta continua paga');
-- a clínica devolve o PRIMEIRO: o segundo continua pago
SELECT pg_temp.ok(pg_temp.aviso('lnk_primeiro', 'pay_primeiro', 'REFUNDED') = 'estornado', 'o primeiro é estornado');
SELECT pg_temp.ok(pg_temp.paga(98801), 'estornado o primeiro, a consulta continua paga (o segundo pagamento ainda vale)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(rx_pagamento_asaas_rotina()) x, jsonb_array_elements(x -> 'gerar') g
                               WHERE x ->> 'cliente_id' = 'CLI-ESTORNO' AND (g ->> 'id')::bigint = 98801),
  'a rotina de 15 minutos não cria um link novo para a consulta que continua paga');
-- e devolve também o segundo: agora sim, a consulta fica sem pagamento
SELECT pg_temp.ok(pg_temp.aviso('lnk_segundo', 'pay_segundo', 'REFUNDED') = 'estornado' AND NOT pg_temp.paga(98801), 'estornados os dois, a consulta fica sem pagamento');

-- o caso de sempre: um pagamento só, estornado, desmarca a consulta
SELECT pg_temp.ok(pg_temp.aviso('lnk_unico', 'pay_unico', 'CONFIRMED') = 'pago' AND pg_temp.paga(98802), 'pagamento único marca a consulta');
SELECT pg_temp.ok(pg_temp.aviso('lnk_unico', 'pay_unico', 'REFUNDED') = 'estornado' AND NOT pg_temp.paga(98802), 'pagamento único estornado desmarca a consulta');

ROLLBACK;
