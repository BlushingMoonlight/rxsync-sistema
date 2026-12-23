-- Teste do sql/272 (DEC-483 e DEC-484): desde quando é cliente, quem entra na receita, os movimentos e o estorno. Num banco
-- LOCAL com tudo aplicado (o banco-modelo dos cenários). Tudo numa transação desfeita no fim. Só dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/80_cliente_e_receita_sql272_teste.sql
BEGIN;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.receita() RETURNS numeric LANGUAGE sql AS $$ SELECT (rx_receita_hoje() #>> '{hoje,valor}')::numeric $$;
DELETE FROM cadastro; DELETE FROM receita_movimentos; DELETE FROM mensalidades_pagas; DELETE FROM indicadores_dia;
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, valor_mensal, _forma_pagamento, data_golive, asaas_ultimo_pagamento, pagamento_fora_asaas, pausa_pedido_em, interna) VALUES
 ('CLI-1', 'Ativo', 'SIM', 'contratado', '299', '', '2026-11-01', '2026-12-01', '', '', ''),
 ('CLI-2', 'Ativo', 'NAO', 'contratado', '599', '', '2026-11-01', '2026-12-01', '', '2026-12-05', ''),
 ('CLI-3', 'Ativo', 'SIM', 'contratado', '299', '', '2026-11-01', '', '', '', ''),
 ('CLI-4', 'Suspenso', 'NAO', 'contratado', '299', '', '2026-11-01', '2026-11-01', '', '', ''),
 ('CLI-5', 'Ativo', 'SIM', 'contratado', '299', '', '2026-11-01', '', 'SIM', '', ''),
 ('CLI-6', 'Congelado', 'NAO', 'contratado', '299', '', '2026-11-01', '2026-11-01', '', '', ''),
 ('CLI-7', 'Ativo', 'SIM', 'contratado', '599', '', '2026-11-01', '2026-12-01', '', '', 'SIM');
SELECT pg_temp.ok((SELECT string_agg(cliente_id, ',' ORDER BY cliente_id) FROM cadastro c WHERE rx_central_pagante(c)) = 'CLI-1,CLI-2,CLI-5', 'entram: a que paga, a pausada a pedido e a do Pix combinado; fora: sem pagamento, suspensa, congelada e interna');
SELECT pg_temp.ok(pg_temp.receita() = 1197 AND pg_temp.receita() = (rx_central_tela_dinheiro()->>'receita_mensal')::numeric AND pg_temp.receita() = (rx_central_tela_inicio() #>> '{numeros,receita_mensal}')::numeric, 'a mesma conta no Financeiro e no Hoje');
SELECT pg_temp.ok(pg_temp.receita() = (SELECT sum((x->>'valor')::numeric) FROM jsonb_array_elements(rx_receita_hoje() #> '{hoje,clientes}') x WHERE (x->>'entra')::boolean), 'a soma da lista é o total');
SELECT pg_temp.ok(jsonb_array_length(rx_receita_hoje()->'fora') = 2, 'a suspensa e a congelada ficam à parte');
SELECT pg_temp.ok((SELECT cliente_desde FROM cadastro WHERE cliente_id = 'CLI-1') = '2026-12-01' AND (SELECT cliente_desde FROM cadastro WHERE cliente_id = 'CLI-3') IS NULL, 'a cliente_desde é o dia do pagamento; sem pagamento, vazia');
SELECT pg_temp.ok((SELECT string_agg(COALESCE(x->>'relacao', '-'), ',' ORDER BY x->>'cliente_id') FROM jsonb_array_elements(rx_central_tela_clientes()->'clientes') x) = 'cliente,cliente,lead,cliente,cliente,cliente,-', 'a lista de Clientes diz a relação de cada uma');
SELECT pg_temp.ok(rx_central_tela_cliente('CLI-3') #>> '{cliente,relacao}' = 'lead', 'a ficha também');
-- os movimentos
SELECT rx_receita_movimentar(true);
SELECT pg_temp.ok(rx_receita_mes() = '[]'::jsonb AND (SELECT count(*) FROM receita_movimentos WHERE tipo = 'inicio') = 3, 'quem já pagava é "inicio" e não aparece no mês');
SELECT pg_temp.ok(rx_receita_movimentar() = 0, 'sem mudança, nada é gravado');
UPDATE cadastro SET asaas_ultimo_pagamento = to_char(rx_central_hoje(), 'YYYY-MM-DD') WHERE cliente_id = 'CLI-3';
UPDATE cadastro SET valor_mensal = '599' WHERE cliente_id = 'CLI-1';
UPDATE cadastro SET status = 'Cancelado', ativo = 'NAO' WHERE cliente_id = 'CLI-2';
SELECT rx_central_foto_dia();
SELECT pg_temp.ok(rx_receita_mes() = '[{"tipo": "novo", "n": 1, "valor": 299.00}, {"tipo": "aumentou", "n": 1, "valor": 300.00}, {"tipo": "saiu", "n": 1, "valor": 599.00}]'::jsonb, 'novo, aumentou e saiu, pela foto do dia');
UPDATE cadastro SET status = 'Ativo', ativo = 'SIM' WHERE cliente_id = 'CLI-2';
SELECT rx_receita_movimentar();
SELECT pg_temp.ok((SELECT tipo FROM receita_movimentos ORDER BY id DESC LIMIT 1) = 'voltou', 'quem volta não é novo');
SELECT pg_temp.ok(pg_temp.receita() = (SELECT sum(depois) FROM (SELECT DISTINCT ON (cliente_id) depois FROM receita_movimentos ORDER BY cliente_id, id DESC) x), 'a última linha de cada uma soma a receita de hoje');
-- o estorno
SELECT rx_mensalidade_paga('CLI-3', 'pay_a', 299);
SELECT pg_temp.ok(rx_mensalidade_estornada('CLI-3', 'pay_a', 299, to_char(rx_central_hoje(), 'YYYY-MM-DD')) = 'deixou_de_ser', 'a única estornada deixa de ser cliente');
SELECT pg_temp.ok((SELECT rx_relacao(c) || ' ' || rx_clinica_etapa_codigo(c) FROM cadastro c WHERE cliente_id = 'CLI-3') = 'lead fechando', 'e volta a ser lead, em fechando');
SELECT pg_temp.ok(rx_mensalidade_estornada('CLI-3', 'pay_a', 299, NULL) = 'repetido', 'o aviso repetido não faz nada');
UPDATE cadastro SET status = 'Ativo', asaas_ultimo_pagamento = asaas_ultimo_pagamento WHERE cliente_id = 'CLI-3';
SELECT pg_temp.ok((SELECT cliente_desde IS NULL FROM cadastro WHERE cliente_id = 'CLI-3'), 'regravar a linha não traz de volta o que foi estornado');
SELECT rx_mensalidade_paga('CLI-3', 'pay_b', 299);
SELECT pg_temp.ok((SELECT rx_relacao(c) FROM cadastro c WHERE cliente_id = 'CLI-3') = 'cliente', 'pagou de novo no mesmo dia: cliente');
INSERT INTO asaas_fotos (cliente_id, cobrancas) VALUES ('CLI-1', '[{"id": "pay_velha", "status": "RECEIVED", "taxa": false}]');
SELECT pg_temp.ok(rx_mensalidade_estornada('CLI-1', 'pay_nova', 299, NULL) = 'segue_cliente', 'há outra paga na foto do Asaas: segue cliente');
SELECT pg_temp.ok(rx_mensalidade_estornada('CLI-5', 'pay_x', 299, NULL) = 'segue_cliente', 'o Pix combinado segue cliente');
SELECT pg_temp.ok(rx_mensalidade_estornada('CLI-2', 'pay_y', 599, '2026-12-20') = 'segue_cliente', 'cliente desde antes deste pagamento: havia outra');
-- a mensalidade antiga, de antes de a tabela existir e fora da foto do Asaas: a mais nova segura a clínica em Clientes
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, valor_mensal, data_golive, asaas_ultimo_pagamento) VALUES ('CLI-8', 'Ativo', 'SIM', 'contratado', '299', '2026-09-01', '2026-09-10');
UPDATE cadastro SET asaas_ultimo_pagamento = '2026-12-10' WHERE cliente_id = 'CLI-8';
SELECT pg_temp.ok(rx_mensalidade_estornada('CLI-8', 'pay_set', 299, '2026-09-10') = 'segue_cliente' AND (SELECT rx_relacao(c) FROM cadastro c WHERE cliente_id = 'CLI-8') = 'cliente', 'estornar a mensalidade antiga não tira a clínica de Clientes');
SELECT pg_temp.ok(rx_mensalidade_estornada('CLI-8', 'pay_dez', 299, '2026-12-10') = 'deixou_de_ser', 'estornada também a mais nova, deixa de ser');
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, valor_mensal, data_golive, asaas_ultimo_pagamento) VALUES ('CLI-9', 'Ativo', 'SIM', 'contratado', '299', '2026-12-01', '2026-12-10');
SELECT pg_temp.ok(rx_mensalidade_estornada('CLI-9', 'pay_unica', 299, '2026-12-08') = 'deixou_de_ser', 'a única, com a confirmação uns dias depois do pagamento, não conta como outra');
-- o contrato novo
UPDATE cadastro SET asaas_ultimo_pagamento = '' WHERE cliente_id = 'CLI-2';
SELECT pg_temp.ok((SELECT cliente_desde IS NULL AND rx_relacao(c) = 'lead' FROM cadastro c WHERE cliente_id = 'CLI-2'), 'o contrato novo zera a data: só volta a ser cliente quando pagar');
ROLLBACK;
