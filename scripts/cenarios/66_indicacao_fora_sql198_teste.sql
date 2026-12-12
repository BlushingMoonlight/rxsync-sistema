-- Teste do sql/198 (DEC-354): tirar uma clínica do programa de indicação (o caso de abuso). Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório (o \i).
-- Tudo roda numa transação desfeita no fim; as clínicas, os códigos e os documentos são inventados.
-- Confere: o "fora" pede o nível 2 e o motivo; com a clínica fora, o link não vale (o lead não guarda o código), o painel
-- não mostra a indicação, a indicação que esperava o mês não vale (e a conferência na fila fica sem efeito), nenhum mês
-- novo nasce (nem pela conferência do 31 nem pelo "Vale"), o mês já ganho fica; a ficha mostra o estado; o "volta"
-- devolve o mesmo link; o resto da Central passa como antes; o sql/198 roda de novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/66_indicacao_fora_sql198_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_indicacoes(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;
CREATE FUNCTION pg_temp.pedir(p_email text, p_tel text, p_cod text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta_pedir(jsonb_build_object('nome', 'Pessoa Exemplo', 'email', p_email, 'whatsapp', p_tel, 'aceite', 'true', 'indicacao', p_cod), '10.0.0.' || (random() * 200)::int, 'teste')
$$;

-- O sql/198 roda de novo sem erro.
\i sql/198_indicacao_fora.sql

-- O programa ligado (sql/197), o Asaas em produção e a tela do Financeiro ligada.
UPDATE central_config SET valor = 'SIM' WHERE chave = 'indicacao_ligada';
UPDATE central_config SET valor = 'producao' WHERE chave = 'asaas_ambiente';
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) SELECT 'asaas_ambiente', 'producao', 'teste', 4, true
 WHERE NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'asaas_ambiente');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_dinheiro';

INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, cnpj, status, modalidade, plano, valor_mensal, asaas_ultimo_pagamento, interna, trial_fim)
VALUES ('CLI-T189-A', 'Clínica Exemplo A', 'a189@exemplo.invalid', '48900018901', '55555555000155', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-20', '', ''),
       ('CLI-T189-P', 'Clínica Exemplo P', 'p189@exemplo.invalid', '48900018902', '', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-12-01', '', ''),
       ('CLI-T189-Q', 'Clínica Exemplo Q', 'q189@exemplo.invalid', '48900018903', '', 'Em teste', 'teste', 'Gestão', '599,00', '', '', '2026-12-20'),
       ('CLI-T189-R', 'Clínica Exemplo R', 'r189@exemplo.invalid', '48900018904', '', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-25', '', ''),
       ('CLI-T189-S', 'Clínica Exemplo S', 's189@exemplo.invalid', '48900018905', '', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-10', '', '');
-- As indicações da A: P pagou e espera o mês (com a conferência na fila), Q em teste, R para conferir, S com o mês já ganho.
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado, pago_em, pagamento_id, libera_em)
VALUES ('CLI-T189-A', 'CLI-T189-P', 'X', 'pagou', now() - interval '8 days', 'pay_t189p', current_date - 1);
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado) VALUES ('CLI-T189-A', 'CLI-T189-Q', 'X', 'em_teste');
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado, motivo, pago_em, pagamento_id, conferir_desde)
VALUES ('CLI-T189-A', 'CLI-T189-R', 'X', 'conferir', 'pagamento_nao_confirmado', now() - interval '9 days', 'pay_t189r', now());
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado, pago_em, pagamento_id, mes_ganho_em)
VALUES ('CLI-T189-A', 'CLI-T189-S', 'X', 'mes_ganho', now() - interval '20 days', 'pay_t189s', now() - interval '10 days');
SELECT pg_temp.ok(rx_indicacao_pedido((SELECT id FROM indicacoes WHERE indicado = 'CLI-T189-P'), 'CLI-T189-P', 'indicacao_conferir', 'GET', 'pay_t189p'),
                  'antes: a conferência do pagamento entra na fila');
SELECT pg_temp.ok((rx_indicacao_quem((SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T189-A'))).cliente_id = 'CLI-T189-A', 'antes: o código da A vale');
SELECT pg_temp.ok(rx_indicacao_painel('CLI-T189-A')->>'link' IS NOT NULL, 'antes: o painel da A mostra o link');

-- O "fora": nível 2 e o motivo.
SELECT pg_temp.ok((pg_temp.c('indicacao_marcar', '{"cliente_id": "CLI-T189-A", "valor": "fora", "motivo": "Indicações falsas"}')->>'nivel')::int = 2, 'sem confirmar: pede o nível 2');
SELECT pg_temp.ok(NOT (pg_temp.c('indicacao_marcar', '{"cliente_id": "CLI-T189-A", "valor": "fora", "motivo": "", "confirmacao": "CONFIRMAR"}')->>'ok')::boolean, 'sem motivo: recusa');
SELECT pg_temp.ok(NOT (pg_temp.c('indicacao_marcar', '{"cliente_id": "CLI-T189-NAO", "valor": "fora", "motivo": "Indicações falsas", "confirmacao": "CONFIRMAR"}')->>'ok')::boolean, 'clínica que não existe: recusa');
SELECT pg_temp.ok((pg_temp.c('indicacao_marcar', '{"cliente_id": "CLI-T189-A", "valor": "fora", "motivo": "Indicações falsas", "confirmacao": "CONFIRMAR"}')->>'ok')::boolean, 'o "fora" com o motivo');
SELECT pg_temp.ok(NOT (pg_temp.c('indicacao_marcar', '{"cliente_id": "CLI-T189-A", "valor": "fora", "motivo": "De novo aqui", "confirmacao": "CONFIRMAR"}')->>'ok')::boolean, 'o "fora" de novo: recusa');
SELECT pg_temp.ok(rx_indicacao_fora('CLI-T189-A') AND NOT rx_indicacao_fora('CLI-T189-S'), 'rx_indicacao_fora: só a A');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_registro WHERE evento = 'indicacao_fora' AND detalhe->>'cliente_id' = 'CLI-T189-A' AND (detalhe->>'fora')::boolean), 'fica no registro');

-- O link não vale; o painel não mostra; a ficha mostra o estado.
SELECT pg_temp.ok((rx_indicacao_quem((SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T189-A'))).cliente_id IS NULL, 'fora: o código da A não vale');
SELECT pg_temp.ok(rx_indicacao_painel('CLI-T189-A') IS NULL, 'fora: o painel da A não mostra a indicação');
SELECT pg_temp.ok((pg_temp.pedir('n189@exemplo.invalid', '(48) 90001-8906', (SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T189-A'))->'resposta'->>'ok')::boolean, 'o pedido com o código da A segue');
SELECT pg_temp.ok((SELECT indicacao_recebida = '' FROM cadastro WHERE lower(email) = 'n189@exemplo.invalid' ORDER BY row_number LIMIT 1), 'fora: o código não fica no lead');
SELECT pg_temp.ok((SELECT f ? 'desde' AND f->>'motivo' = 'Indicações falsas' FROM (SELECT rx_indicacao_da_clinica('CLI-T189-A')->'fora' f) x), 'a ficha mostra desde quando e o motivo');
SELECT pg_temp.ok(rx_indicacao_da_clinica('CLI-T189-S')->'fora' = 'null'::jsonb, 'a ficha de outra clínica: no programa');

-- Nenhum mês novo; o já ganho fica.
SELECT pg_temp.ok((SELECT estado = 'nao_valeu' AND motivo = 'fora_do_programa' FROM indicacoes WHERE indicado = 'CLI-T189-P'), 'a que esperava o mês não vale');
SELECT pg_temp.ok((SELECT status = 'falhou' FROM central_pedidos_asaas WHERE tipo = 'indicacao_conferir' AND caminho = '/payments/pay_t189p' ORDER BY id DESC LIMIT 1), 'a conferência na fila fica sem efeito');
SELECT pg_temp.ok((SELECT estado = 'em_teste' FROM indicacoes WHERE indicado = 'CLI-T189-Q'), 'a indicada em teste segue (os 15% são dela)');
UPDATE indicacoes SET estado = 'pagou', pago_em = now() - interval '8 days', pagamento_id = 'pay_t189q', libera_em = current_date - 1 WHERE indicado = 'CLI-T189-Q';
SELECT pg_temp.ok(NOT rx_indicacao_pedido((SELECT id FROM indicacoes WHERE indicado = 'CLI-T189-Q'), 'CLI-T189-Q', 'indicacao_conferir', 'GET', 'pay_t189q'), 'fora: a conferência do pagamento não sai');
SELECT pg_temp.ok((SELECT estado = 'nao_valeu' AND motivo = 'fora_do_programa' FROM indicacoes WHERE indicado = 'CLI-T189-Q'), 'e a indicação não vale');
UPDATE indicacoes SET estado = 'mes_ganho', mes_ganho_em = now() WHERE indicado = 'CLI-T189-R';
SELECT pg_temp.ok((SELECT estado = 'nao_valeu' AND motivo = 'fora_do_programa' AND mes_ganho_em IS NULL FROM indicacoes WHERE indicado = 'CLI-T189-R'), 'nenhum caminho faz nascer um mês (a rede)');
UPDATE indicacoes SET estado = 'usando', cobranca_alvo = 'pay_t189alvo' WHERE indicado = 'CLI-T189-S';
UPDATE indicacoes SET estado = 'mes_ganho', cobranca_alvo = '' WHERE indicado = 'CLI-T189-S';
SELECT pg_temp.ok((SELECT estado = 'mes_ganho' FROM indicacoes WHERE indicado = 'CLI-T189-S'), 'o mês já ganho fica');

-- O resto da Central passa como antes.
SELECT pg_temp.ok((pg_temp.c('indicacoes', '{"visao": "nao_valeram"}')->>'ok')::boolean, 'a lista segue');
SELECT pg_temp.ok(NOT (pg_temp.c('indicacao_marcar', jsonb_build_object('id', (SELECT id FROM indicacoes WHERE indicado = 'CLI-T189-Q'), 'valor', 'vale', 'motivo', 'Teste do vale'))->>'ok')::boolean, 'o "Vale" segue pela regra de antes (só para conferir)');

-- O "volta": o mesmo link vale de novo; as que não valeram ficam.
SELECT pg_temp.ok((pg_temp.c('indicacao_marcar', '{"cliente_id": "CLI-T189-A", "valor": "volta", "confirmacao": "CONFIRMAR"}')->>'ok')::boolean, 'o "volta"');
SELECT pg_temp.ok(NOT (pg_temp.c('indicacao_marcar', '{"cliente_id": "CLI-T189-A", "valor": "volta", "confirmacao": "CONFIRMAR"}')->>'ok')::boolean, 'o "volta" de novo: recusa');
SELECT pg_temp.ok((rx_indicacao_quem((SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T189-A'))).cliente_id = 'CLI-T189-A', 'de volta: o mesmo código vale');
SELECT pg_temp.ok(rx_indicacao_painel('CLI-T189-A')->>'link' IS NOT NULL, 'de volta: o painel mostra o link');
SELECT pg_temp.ok((SELECT estado = 'nao_valeu' FROM indicacoes WHERE indicado = 'CLI-T189-P'), 'de volta: a que não valeu continua não valendo');

ROLLBACK;
