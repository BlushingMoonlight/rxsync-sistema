-- Teste do sql/149 (DEC-299): o programa de indicação, parte 3 (o código no criar a conta, a conferência e o painel).
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz.
-- Tudo roda numa transação desfeita no fim; as clínicas, os e-mails e os números são inventados.
-- Confere: desligado, o código não vale; no Asaas de testes, só o da clínica de teste da cobrança; o código do link fica
-- no lead (o primeiro fica; o errado não dá erro e a resposta não muda); a conta nasce com a indicação Em teste; o
-- Para conferir com o aviso; o pagar sem sessão segue igual; o que o painel mostra (o nome só depois do pagamento); os
-- Termos v13 e a Política v32.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/55_indicacao_sql149_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.pedir(p_email text, p_tel text, p_cod text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta_pedir(jsonb_build_object('nome', 'Pessoa Exemplo', 'email', p_email, 'whatsapp', p_tel, 'aceite', 'true', 'indicacao', p_cod), '10.0.0.' || (random() * 200)::int, 'teste')
$$;
CREATE FUNCTION pg_temp.lead(p_email text) RETURNS cadastro LANGUAGE sql AS $$ SELECT * FROM cadastro WHERE lower(email) = p_email ORDER BY row_number LIMIT 1 $$;

-- O sql/149 roda de novo sem erro.
\i sql/149_indicacao_painel_contratar.sql
-- O banco-modelo já tem o sql/197 (a chave ligada): este teste começa desligado.
UPDATE central_config SET valor = 'NAO' WHERE chave = 'indicacao_ligada';

INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, cnpj, status, modalidade, plano, valor_mensal, asaas_ultimo_pagamento, interna)
VALUES ('CLI-T149-A', 'Clínica Exemplo A', 'a149@exemplo.invalid', '48900014901', '33.333.333/0001-33', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-20', ''),
       ('CLI-T149-Z', 'Clínica Exemplo Z', 'z149@exemplo.invalid', '48900014909', '', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-20', '');
UPDATE central_config SET valor = 'sandbox' WHERE chave = 'asaas_ambiente';
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) SELECT 'asaas_ambiente', 'sandbox', 'teste', 4, true
 WHERE NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'asaas_ambiente');
UPDATE central_config SET valor = '' WHERE chave = 'cobranca_teste_cliente';
SELECT pg_temp.ok((SELECT indicacao_codigo ~ '^[A-HJ-NP-Z2-9]{6}$' FROM cadastro WHERE cliente_id = 'CLI-T149-A'), 'a clínica que pagou tem o código');

-- Desligado (e sem a clínica de teste): o código não vale e a resposta é a mesma.
SELECT pg_temp.ok(NOT rx_indicacao_vale_para('CLI-T149-A') AND rx_indicacao_painel('CLI-T149-A') IS NULL, 'desligado: não vale e o painel não mostra');
SELECT pg_temp.ok((pg_temp.pedir('b149@exemplo.invalid', '(48) 90001-4902', (SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T149-A'))->'resposta'->>'ok')::boolean
                  AND (pg_temp.lead('b149@exemplo.invalid')).indicacao_recebida = '', 'desligado: a conta segue sem indicação');

-- No Asaas de testes, a clínica de teste da cobrança.
UPDATE central_config SET valor = 'CLI-T149-A' WHERE chave = 'cobranca_teste_cliente';
SELECT pg_temp.ok(rx_indicacao_vale_para('CLI-T149-A') AND NOT rx_indicacao_vale_para('CLI-T149-Z'), 'no Asaas de testes, só a clínica de teste da cobrança');
SELECT pg_temp.ok((rx_indicacao_quem((SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T149-Z'))).cliente_id IS NULL, 'o código de outra clínica não vale');
SELECT pg_temp.ok((rx_indicacao_quem('ZZZZZ0')).cliente_id IS NULL AND (rx_indicacao_quem('')).cliente_id IS NULL, 'o código errado não vale');
-- O código do link fica no lead (em minúsculas e com espaço também); a resposta da página não diz nada.
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean AND NOT (r->'resposta' ? 'indicacao') FROM (SELECT pg_temp.pedir('c149@exemplo.invalid', '(48) 90001-4903',
                    ' ' || lower((SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T149-A')) || ' ') r) x), 'o pedido com o código: a mesma resposta');
SELECT pg_temp.ok((pg_temp.lead('c149@exemplo.invalid')).indicacao_recebida = (SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T149-A'), 'o código ficou no lead');
-- O código errado não dá erro.
SELECT pg_temp.ok((pg_temp.pedir('d149@exemplo.invalid', '(48) 90001-4904', 'ZZZZZ0')->'resposta'->>'ok')::boolean
                  AND (pg_temp.lead('d149@exemplo.invalid')).indicacao_recebida = '', 'o código errado: a conta segue sem indicação, sem erro');
-- Fica o primeiro (Q-IND-16): um segundo pedido do mesmo lead com outro código não troca.
UPDATE conta_codigos SET criado_em = criado_em - interval '2 minutes' WHERE cliente_id = (pg_temp.lead('c149@exemplo.invalid')).cliente_id;
UPDATE cadastro SET indicacao_codigo = 'T149ZZ' WHERE cliente_id = 'CLI-T149-Z';
UPDATE central_config SET valor = 'SIM' WHERE chave = 'indicacao_ligada';
SELECT pg_temp.ok((pg_temp.pedir('c149@exemplo.invalid', '(48) 90001-4903', 'T149ZZ')->'resposta'->>'ok')::boolean
                  AND (pg_temp.lead('c149@exemplo.invalid')).indicacao_recebida <> 'T149ZZ', 'fica o primeiro código');
UPDATE central_config SET valor = 'NAO' WHERE chave = 'indicacao_ligada';

-- A conta nasce com a indicação (o código do e-mail trocado por um conhecido, só aqui no teste).
UPDATE conta_codigos SET codigo_hash = crypt('123456', gen_salt('bf', 4))
 WHERE id = (SELECT max(id) FROM conta_codigos WHERE cliente_id = (pg_temp.lead('c149@exemplo.invalid')).cliente_id AND fim = '');
SELECT pg_temp.ok((rx_conta_confirmar('{"email": "c149@exemplo.invalid", "codigo": "123456"}', '10.0.0.9', 'teste')->'resposta'->>'ok')::boolean, 'a conta nasceu');
SELECT pg_temp.ok((SELECT estado = 'em_teste' AND quem_indicou = 'CLI-T149-A' AND codigo = (SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T149-A')
                     FROM indicacoes WHERE indicado = (pg_temp.lead('c149@exemplo.invalid')).cliente_id), 'a indicação: Em teste');

-- O painel de quem indicou: o link, os meses e a indicação sem nome antes do pagamento.
SELECT pg_temp.ok((SELECT (p->>'pode')::boolean AND p->>'link' LIKE 'https://rxsync.com.br/contratar.html?indicacao=%' AND (p->'meses'->>'a_usar')::int = 0
                     AND jsonb_array_length(p->'lista') = 1 AND p->'lista'->0->>'estado' = 'em_teste' AND p->'lista'->0->>'nome' IS NULL
                     FROM (SELECT rx_indicacao_painel('CLI-T149-A') p) x), 'o painel: o link e a indicação em teste, sem o nome');
SELECT pg_temp.ok((SELECT NOT (p->>'pode')::boolean AND NOT (p ? 'link') FROM (SELECT rx_indicacao_painel((pg_temp.lead('c149@exemplo.invalid')).cliente_id) p) x)
                  OR rx_indicacao_painel((pg_temp.lead('c149@exemplo.invalid')).cliente_id) IS NULL, 'a clínica em teste não tem link');
-- Depois do pagamento e do mês: o nome, a data e a cobrança que não vai sair.
UPDATE indicacoes SET estado = 'mes_usado', pago_em = now() - interval '9 days', libera_em = current_date - 2, mes_ganho_em = now() - interval '2 days',
       mes_usado_em = now(), vencimento_removido = current_date + 20 WHERE quem_indicou = 'CLI-T149-A';
SELECT pg_temp.ok((SELECT p->'lista'->0->>'estado' = 'mes_ganho' AND p->'lista'->0->>'nome' IS NOT NULL AND (p->'meses'->>'ganhos')::int = 1
                     AND (p->'meses'->>'a_usar')::int = 1 AND jsonb_array_length(p->'gratis') = 1
                     FROM (SELECT rx_indicacao_painel('CLI-T149-A') p) x), 'o painel depois do mês: o nome, 1 a usar e a cobrança que não sai');

-- Para conferir: o que bate passa a indicação e avisa.
UPDATE indicacoes SET estado = 'em_teste', pago_em = NULL, mes_ganho_em = NULL, mes_usado_em = NULL, vencimento_removido = NULL WHERE quem_indicou = 'CLI-T149-A';
SELECT rx_indicacao_para_conferir((SELECT id FROM indicacoes WHERE quem_indicou = 'CLI-T149-A'), '{"documento": false, "whatsapp": false, "email": false, "asaas": false}', 'teste');
SELECT pg_temp.ok((SELECT estado = 'em_teste' FROM indicacoes WHERE quem_indicou = 'CLI-T149-A'), 'nada bate: segue em teste');
SELECT rx_indicacao_para_conferir((SELECT id FROM indicacoes WHERE quem_indicou = 'CLI-T149-A'), '{"documento": true, "whatsapp": false, "email": false, "asaas": false}', 'ao escolher o plano');
SELECT pg_temp.ok((SELECT estado = 'conferir' AND motivo = 'mesmo_documento' AND conferir_desde IS NOT NULL AND (detalhe->'bate'->>'documento')::boolean
                     FROM indicacoes WHERE quem_indicou = 'CLI-T149-A'), 'o mesmo documento: Para conferir');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_avisos WHERE tipo = 'indicacao_conferir' AND texto LIKE '%ao escolher o plano%'), 'o aviso na Central');
-- O pagar sem sessão segue igual (a de antes responde).
SELECT pg_temp.ok((rx_conta_pagar('', '{}')->>'ok')::boolean = false, 'o pagar sem sessão: a resposta de antes');

-- Os Termos v13 e a Política v32.
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM termos_versoes WHERE versao = '2026-12-v13' AND jsonb_array_length(mudancas) >= 3), 'os Termos v13 registrados (sem mudança pelo sql/168: a Anthropic entrou na v14, DEC-321)');
SELECT pg_temp.ok(rx_politica_vigente()->>'versao' = '2026-12-v32' AND (rx_politica_vigente()->'aceitas') ? '2026-12-v31', 'a Política v32, com a v31 aceita');
SELECT pg_temp.ok(rx_painel_acao_nivel('assinatura_indicacao') = 'dono' AND rx_painel_acao_nivel('assinatura_ver') = 'dono' AND rx_painel_acao_nivel('abrir') = 'todos', 'Indicar uma clínica é só do dono');
ROLLBACK;
