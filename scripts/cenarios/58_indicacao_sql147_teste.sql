-- Teste do sql/147 (DEC-297): o programa de indicação, parte 1 (o banco e a Central, desligado). Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório (o \i).
-- Tudo roda numa transação desfeita no fim; as clínicas, os códigos e os documentos são inventados.
-- Confere: a chave nasce desligada e só por SQL; o código nasce para quem pagou (e não para a clínica em teste, a interna
-- nem a cancelada), com 6 sinais sem 0, O, 1 e I, e não muda; o que bate entre duas clínicas; o índice único da fila;
-- a Central: a lista com as contagens e os filtros, a indicação com a linha do tempo, o "Vale" e o "Não vale" (só
-- para conferir, com o motivo), o desfazer até o pagamento, o Hoje, o Financeiro e a ficha; o sql/147 roda de novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/58_indicacao_sql147_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_indicacoes(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;

-- O banco-modelo já tem o sql/197 (a chave ligada): o teste volta ao desligado, como a chave nasceu no sql/147.
UPDATE central_config SET valor = 'NAO' WHERE chave = 'indicacao_ligada';
-- O sql/147 roda de novo sem erro e não religa nem desliga a chave.
\i sql/147_indicacao_banco_central.sql

SELECT pg_temp.ok((SELECT valor = 'NAO' AND so_por_sql FROM central_config WHERE chave = 'indicacao_ligada'), 'a chave desligada e só por SQL');
SELECT pg_temp.ok(NOT rx_indicacao_ligada(), 'rx_indicacao_ligada: falso');

-- As clínicas: a que indica (pagou), uma em teste, uma interna paga, uma cancelada paga, e a indicada.
INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, cnpj, status, modalidade, plano, valor_mensal, asaas_ultimo_pagamento, asaas_cliente_id, asaas_assinatura_id, interna)
VALUES ('CLI-T147-A', 'Clínica Exemplo A', 'a@exemplo.invalid', '48900014701', '11.111.111/0001-11', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-20', 'cus_t147a', 'sub_t147a', ''),
       ('CLI-T147-B', 'Clínica Exemplo B', 'b@exemplo.invalid', '48900014702', '', 'Em teste', 'teste', 'Essencial', '299,00', '', '', '', ''),
       ('CLI-T147-I', 'Clínica Interna', 'i@exemplo.invalid', '48900014703', '', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-20', '', '', 'SIM'),
       ('CLI-T147-X', 'Clínica Cancelada', 'x@exemplo.invalid', '48900014704', '', 'Cancelado', 'contratado', 'Gestão', '599,00', '2026-11-20', '', '', '');
SELECT pg_temp.ok((SELECT indicacao_codigo ~ '^[A-HJ-NP-Z2-9]{6}$' FROM cadastro WHERE cliente_id = 'CLI-T147-A'), 'quem pagou ganha um código de 6 sinais sem 0, O, 1 e I');
SELECT pg_temp.ok((SELECT indicacao_codigo = '' FROM cadastro WHERE cliente_id = 'CLI-T147-B'), 'a clínica em teste não tem código');
SELECT pg_temp.ok((SELECT bool_and(indicacao_codigo = '') FROM cadastro WHERE cliente_id IN ('CLI-T147-I', 'CLI-T147-X')), 'a interna e a cancelada não têm código');
CREATE TEMP TABLE t_cod AS SELECT indicacao_codigo AS v FROM cadastro WHERE cliente_id = 'CLI-T147-A';
UPDATE cadastro SET asaas_ultimo_pagamento = '2026-12-20' WHERE cliente_id = 'CLI-T147-A';
SELECT pg_temp.ok((SELECT c.indicacao_codigo = t.v FROM cadastro c, t_cod t WHERE c.cliente_id = 'CLI-T147-A'), 'o código não muda depois');
-- A clínica em teste que paga ganha o código nessa hora.
UPDATE cadastro SET status = 'Pago', asaas_ultimo_pagamento = '2026-12-07' WHERE cliente_id = 'CLI-T147-B';
SELECT pg_temp.ok((SELECT indicacao_codigo <> '' FROM cadastro WHERE cliente_id = 'CLI-T147-B'), 'a clínica que paga ganha o código nessa hora');
UPDATE cadastro SET status = 'Em teste', asaas_ultimo_pagamento = '' WHERE cliente_id = 'CLI-T147-B';

-- O que bate (Q-IND-1, sem o IP).
INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, cnpj, status, modalidade, plano, valor_mensal)
VALUES ('CLI-T147-C', 'Clínica Exemplo C', 'outra@exemplo.invalid', '48900014799', '11.111.111/0001-11', 'Em teste', 'teste', 'Gestão', '599,00');
SELECT pg_temp.ok((SELECT rx_indicacao_bate(a, c) = '{"documento": true, "whatsapp": false, "email": false, "asaas": false}'::jsonb
                     FROM cadastro a, cadastro c WHERE a.cliente_id = 'CLI-T147-A' AND c.cliente_id = 'CLI-T147-C'), 'o mesmo CNPJ bate; o resto não');
SELECT pg_temp.ok((SELECT rx_indicacao_motivo_bate(rx_indicacao_bate(a, b)) IS NULL FROM cadastro a, cadastro b WHERE a.cliente_id = 'CLI-T147-A' AND b.cliente_id = 'CLI-T147-B'),
                  'nada bate entre clínicas diferentes');

-- As indicações (o sql/149 é que cria no conta_confirmar; aqui, direto).
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado) SELECT 'CLI-T147-A', 'CLI-T147-B', v, 'em_teste' FROM t_cod;
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado, motivo, detalhe, conferir_desde)
  SELECT 'CLI-T147-A', 'CLI-T147-C', v, 'conferir', 'mesmo_documento', jsonb_build_object('bate', '{"documento": true}'::jsonb), now() - interval '1 day' FROM t_cod;
DO $$ BEGIN
  BEGIN INSERT INTO indicacoes (quem_indicou, indicado) VALUES ('CLI-T147-X', 'CLI-T147-B');
        RAISE EXCEPTION 'ERRO: a segunda indicação da mesma clínica entrou';
  EXCEPTION WHEN unique_violation THEN RAISE WARNING 'ok: uma indicação por clínica indicada'; END;
  BEGIN INSERT INTO indicacoes (quem_indicou, indicado) VALUES ('CLI-T147-I', 'CLI-T147-I');
        RAISE EXCEPTION 'ERRO: a autoindicação da mesma linha entrou';
  EXCEPTION WHEN check_violation THEN RAISE WARNING 'ok: a clínica não indica a si mesma'; END;
END $$;

-- O índice único da fila: dois pedidos da indicação para a mesma cobrança, não.
SELECT rx_asaas_pedido_criar('CLI-T147-A', 'indicacao_mes', 'DELETE', '/payments/pay_t147', '{}', '{}', 'teste', NULL);
DO $$ BEGIN
  BEGIN PERFORM rx_asaas_pedido_criar('CLI-T147-A', 'indicacao_mes', 'DELETE', '/payments/pay_t147', '{}', '{}', 'teste', NULL);
        RAISE EXCEPTION 'ERRO: dois pedidos para a mesma cobrança';
  EXCEPTION WHEN unique_violation THEN RAISE WARNING 'ok: um pedido da indicação por cobrança'; END;
END $$;
DELETE FROM central_pedidos_asaas WHERE cliente_id = 'CLI-T147-A';

-- A Central: a lista e as contagens.
SELECT pg_temp.ok((SELECT (r->'dados'->'contagem'->>'conferir')::int = 1 AND (r->'dados'->'contagem'->>'andamento')::int = 1
                          AND jsonb_array_length(r->'dados'->'indicacoes') = 1 AND r->'dados'->'indicacoes'->0->'indicado'->>'cliente_id' = 'CLI-T147-C'
                          AND r->'dados'->'indicacoes'->0->'bate'->>'documento' = 'true' AND (r->'dados'->>'ligada')::boolean = false
                     FROM pg_temp.c('indicacoes', '{}') r), 'a lista abre em Para conferir, com o que bate e a chave desligada');
SELECT pg_temp.ok((SELECT r->'dados'->'indicacoes'->0->>'estado' = 'em_teste' FROM pg_temp.c('indicacoes', '{"visao": "andamento"}') r), 'o filtro Em andamento');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'indicacoes') = 2 AND r->'dados'->>'visao' = 'todas'
                     FROM pg_temp.c('indicacoes', '{"visao": "todas", "cliente_id": "CLI-T147-A"}') r), 'todas as de uma clínica (a ficha › "Ver as indicações")');
SELECT pg_temp.ok((SELECT r->'dados'->>'visao' = 'conferir' FROM pg_temp.c('indicacoes', '{"visao": "todas"}') r), '"todas" só com a clínica');
SELECT pg_temp.ok((SELECT (r->'dados'->'contagem'->>'conferir')::int = 0 FROM pg_temp.c('indicacoes', '{"cliente_id": "CLI-T147-B"}') r), 'o filtro pela clínica');
CREATE TEMP TABLE t_ind AS SELECT id FROM indicacoes WHERE indicado = 'CLI-T147-C';
SELECT pg_temp.ok((SELECT r->'dados'->'quem'->>'cliente_id' = 'CLI-T147-A' AND jsonb_array_length(r->'dados'->'linha') >= 1
                     FROM t_ind, pg_temp.c('indicacao', jsonb_build_object('id', t_ind.id)) r), 'a indicação, com a linha do tempo');

-- O Hoje, o Financeiro e a ficha.
SELECT pg_temp.ok((SELECT (rx_central_tela_inicio()->'pendencias'->>'indicacoes_conferir')::int = 1), 'o Hoje conta 1 para conferir');
SELECT pg_temp.ok((SELECT (rx_central_tela_dinheiro()->'indicacoes'->>'conferir')::int = 1 AND (rx_central_tela_dinheiro() ? 'pagantes')), 'o Financeiro tem o bloco e o de antes');
SELECT pg_temp.ok((SELECT (x->'cliente'->'indicacao'->'indicou'->>'total')::int = 2 AND x->'cliente'->'indicacao'->>'codigo' IS NOT NULL AND (x->>'ok')::boolean
                     FROM rx_central_tela_cliente('CLI-T147-A') x), 'a ficha tem o bloco Indicação e o de antes');
SELECT pg_temp.ok((SELECT x->'cliente'->'indicacao'->'indicada_por'->>'cliente_id' = 'CLI-T147-A' FROM rx_central_tela_cliente('CLI-T147-B') x), 'a ficha da indicada diz quem indicou');

-- "Vale" e "Não vale": só para conferir, com o motivo.
SELECT pg_temp.ok((SELECT NOT (r->>'ok')::boolean FROM t_ind, pg_temp.c('indicacao_marcar', jsonb_build_object('id', t_ind.id, 'valor', 'vale')) r), 'sem motivo, recusa');
SELECT pg_temp.ok((SELECT NOT (r->>'ok')::boolean FROM indicacoes i, pg_temp.c('indicacao_marcar', jsonb_build_object('id', i.id, 'valor', 'vale', 'motivo', 'mesmo dono')) r
                    WHERE i.indicado = 'CLI-T147-B'), 'a que não está para conferir, recusa');
CREATE TEMP TABLE t_reg AS SELECT (r->>'registro_id')::bigint AS id, (r->>'pode_desfazer')::boolean AS pd
  FROM t_ind, pg_temp.c('indicacao_marcar', jsonb_build_object('id', t_ind.id, 'valor', 'vale', 'motivo', 'Clínicas diferentes do mesmo dono')) r;
SELECT pg_temp.ok((SELECT estado = 'em_teste' AND decisao = 'vale' AND conferida_por = 'jean' AND conferir_desde IS NULL FROM indicacoes WHERE indicado = 'CLI-T147-C'),
                  '"Vale" antes do pagamento: volta a Em teste, com a decisão gravada');
SELECT pg_temp.ok((SELECT pd FROM t_reg), 'e dá para desfazer');
SELECT pg_temp.ok((SELECT (r->'dados'->>'registro_id')::bigint = (SELECT id FROM t_reg) AND (r->'dados'->>'pode_desfazer')::boolean
                     FROM t_ind, pg_temp.c('indicacao', jsonb_build_object('id', t_ind.id)) r), 'a indicação traz o registro do "Vale" para o desfazer');
SELECT pg_temp.ok((SELECT (r->>'ok')::boolean FROM t_reg, pg_temp.c('desfazer', jsonb_build_object('registro_id', t_reg.id)) r), 'o desfazer');
SELECT pg_temp.ok((SELECT estado = 'conferir' AND decisao = '' AND motivo = 'mesmo_documento' AND conferir_desde < now() - interval '20 hours' FROM indicacoes WHERE indicado = 'CLI-T147-C'),
                  'volta a Para conferir, com o motivo e a data de antes');
-- Depois do pagamento, o "Vale" volta a Pagou e libera em 7 dias, e o desfazer é recusado.
UPDATE indicacoes SET pago_em = now() - interval '1 day' WHERE indicado = 'CLI-T147-C';
DELETE FROM t_reg;
INSERT INTO t_reg SELECT (r->>'registro_id')::bigint, (r->>'pode_desfazer')::boolean
  FROM t_ind, pg_temp.c('indicacao_marcar', jsonb_build_object('id', t_ind.id, 'valor', 'vale', 'motivo', 'Clínicas diferentes do mesmo dono')) r;
SELECT pg_temp.ok((SELECT estado = 'pagou' AND libera_em = (pago_em AT TIME ZONE 'America/Sao_Paulo')::date + 7 FROM indicacoes WHERE indicado = 'CLI-T147-C'),
                  '"Vale" depois do pagamento: Pagou, com o mês 7 dias depois do pagamento');
SELECT pg_temp.ok((SELECT NOT pd FROM t_reg), 'e não dá mais para desfazer');
SELECT pg_temp.ok((SELECT NOT (r->>'ok')::boolean FROM t_reg, pg_temp.c('desfazer', jsonb_build_object('registro_id', t_reg.id)) r), 'o desfazer é recusado');
-- "Não vale": Não valeu, com o motivo jean.
UPDATE indicacoes SET estado = 'conferir', decisao = '', pago_em = NULL, libera_em = NULL WHERE indicado = 'CLI-T147-C';
SELECT pg_temp.ok((SELECT (r->>'ok')::boolean FROM t_ind, pg_temp.c('indicacao_marcar', jsonb_build_object('id', t_ind.id, 'valor', 'nao_vale', 'motivo', 'É a mesma clínica')) r), '"Não vale"');
SELECT pg_temp.ok((SELECT estado = 'nao_valeu' AND motivo = 'jean' FROM indicacoes WHERE indicado = 'CLI-T147-C'), 'Não valeu, pelo Jean');
SELECT pg_temp.ok((SELECT (rx_central_tela_inicio()->'pendencias'->>'indicacoes_conferir')::int = 0), 'o Hoje fica sem nada para conferir');

ROLLBACK;
