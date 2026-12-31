-- Teste do sql/148 (DEC-298): o programa de indicação, parte 2 (os 15% e o mês grátis no 30 e no 31). Num banco LOCAL
-- com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório.
-- Tudo roda numa transação desfeita no fim; as clínicas, os ids do Asaas e os documentos são inventados.
-- Confere: com a chave desligada e o Asaas de produção, nada age; no Asaas de testes: o desconto previsto e o valor
-- esperado; a rx_indicacao_desconto (os 15%, o anual à vista, o mesmo cliente do Asaas para conferir); o resultado do
-- desconto (gravado ou para conferir); o "Vale" que pede os 15%; a troca de valor que pede de novo; o Marcar Pago; a
-- rodada do dia (uma vez por dia, depois das 8h10): o teste sem pagamento, a desistência, o GET do pagamento e o mês
-- ganho, o estorno, a mensalidade escolhida (a da assinatura, sem taxa, 3 dias à frente), o GET e o DELETE, a pulada, a
-- recusada (que fica entre as puladas), o pagamento antes dos 15% (para conferir), o Pix combinado e o anual à vista; o alerta de volume; os outros pedidos da fila seguem como antes.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/54_indicacao_sql148_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
-- O 31: pega os pedidos e responde (resumo como o "Resumir resposta (Asaas)").
CREATE FUNCTION pg_temp.responder(p_tipo text, p_ok boolean, p_resumo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v bigint; r jsonb;
BEGIN
  UPDATE central_pedidos_asaas SET status = 'enviando', tentado_em = now() WHERE id = (SELECT min(id) FROM central_pedidos_asaas WHERE tipo = p_tipo AND status = 'pendente') RETURNING id INTO v;
  IF v IS NULL THEN RAISE EXCEPTION 'ERRO: nenhum pedido % na fila', p_tipo; END IF;
  r := rx_asaas_pedido_resultado(v, p_ok, p_resumo, '[]');
  RETURN r;
END $$;
CREATE FUNCTION pg_temp.ind(p_indicado text) RETURNS indicacoes LANGUAGE sql AS $$ SELECT * FROM indicacoes WHERE indicado = p_indicado $$;

-- O sql/148 roda de novo sem erro.
\i sql/148_indicacao_desconto_mes.sql
\i sql/303_sai_o_que_nao_e_usado_com_a_maria.sql
-- O banco-modelo já tem o sql/236 (a chave ligada): este teste começa desligado.
UPDATE central_config SET valor = 'NAO' WHERE chave = 'indicacao_ligada';

INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, cnpj, status, modalidade, plano, valor_mensal, _ciclo, _forma_pagamento,
                      asaas_ultimo_pagamento, asaas_cliente_id, asaas_assinatura_id, asaas_valor, interna)
VALUES ('CLI-T148-A', 'Clínica Exemplo A', 'a@exemplo.invalid', '48900014801', '22.222.222/0001-22', 'Ativo', 'contratado', 'Gestão', '599,00', 'mensal', 'boleto',
        '2026-11-20', 'cus_t148a', 'sub_t148a', '599,00', ''),
       ('CLI-T148-B', 'Clínica Exemplo B', 'b@exemplo.invalid', '48900014802', '', 'Em teste', 'teste', 'Essencial', '299,00', 'mensal', 'boleto', '', '', '', '', ''),
       ('CLI-T148-C', 'Clínica Exemplo C', 'c@exemplo.invalid', '48900014803', '', 'Em teste', 'teste', 'Gestão', '5.990,00', 'anual', 'avista', '', '', '', '', ''),
       ('CLI-T148-D', 'Clínica Exemplo D', 'd@exemplo.invalid', '48900014804', '', 'Em teste', 'teste', 'Essencial', '299,00', 'mensal', 'boleto', '', '', '', '', '');
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado) VALUES ('CLI-T148-A', 'CLI-T148-B', 'T148AA', 'em_teste'),
  ('CLI-T148-A', 'CLI-T148-C', 'T148AA', 'em_teste'), ('CLI-T148-A', 'CLI-T148-D', 'T148AA', 'em_teste');

-- Desligado e no Asaas de produção: nada age.
UPDATE central_config SET valor = 'producao' WHERE chave = 'asaas_ambiente';
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) SELECT 'asaas_ambiente', 'producao', 'teste', 4, true
 WHERE NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'asaas_ambiente');
SELECT pg_temp.ok(NOT rx_indicacao_age() AND NOT rx_indicacao_desconto_previsto('CLI-T148-B'), 'desligado na produção: não age e não promete desconto');
SELECT pg_temp.ok(rx_indicacao_desconto('CLI-T148-B', '{"id": "pay_b1", "valor": "299", "vencimento": "2099-12-20", "forma": "UNDEFINED"}') = '{}'
                  AND (SELECT cobranca_id = '' FROM pg_temp.ind('CLI-T148-B')), 'desligado na produção: o 30 não pede desconto');
SELECT pg_temp.ok((rx_indicacao_rodada()->>'age')::boolean = false, 'desligado na produção: a rodada não roda');
-- O Asaas de testes: age, com a chave ainda desligada (o plano de testes do sandbox).
UPDATE central_config SET valor = 'sandbox' WHERE chave = 'asaas_ambiente';
SELECT pg_temp.ok(rx_indicacao_age() AND NOT rx_indicacao_ligada(), 'no Asaas de testes, age com a chave desligada');
SELECT pg_temp.ok(rx_indicacao_desconto_previsto('CLI-T148-B') AND NOT rx_indicacao_desconto_previsto('CLI-T148-A'), 'o desconto previsto: só a indicada');

-- Os 15% na primeira cobrança.
SELECT pg_temp.ok(rx_indicacao_desconto('CLI-T148-B', '{"id": "pay_b1", "valor": "299", "vencimento": "2099-12-20", "forma": "UNDEFINED", "cliente": "cus_t148b"}')->>'indicacao' = 'desconto_pedido',
                  'a primeira cobrança: o desconto pedido');
SELECT pg_temp.ok((SELECT valor_primeira = 254.15 AND desconto_valor IS NULL AND cobranca_id = 'pay_b1' FROM pg_temp.ind('CLI-T148-B')), '85% de 299,00 = 254,15 esperado; o desconto só depois do Asaas');
SELECT pg_temp.ok((SELECT metodo = 'POST' AND caminho = '/payments/pay_b1' AND corpo = '{"value": 254.15, "dueDate": "2099-12-20", "billingType": "UNDEFINED"}'::jsonb
                     FROM central_pedidos_asaas WHERE tipo = 'desconto_primeira' AND cliente_id = 'CLI-T148-B' AND status = 'pendente'), 'o pedido: POST com o valor, o vencimento e a forma');
SELECT pg_temp.ok(rx_indicacao_valor_esperado('CLI-T148-B') = 254.15 AND rx_indicacao_valor_esperado('CLI-T148-A') IS NULL, 'o valor esperado do 30');
SELECT pg_temp.ok(rx_indicacao_desconto('CLI-T148-B', '{"id": "pay_b1", "valor": "299"}')->>'indicacao' = 'sem_desconto'
                  AND (SELECT count(*) = 1 FROM central_pedidos_asaas WHERE tipo = 'desconto_primeira' AND cliente_id = 'CLI-T148-B'), 'de novo: um pedido só');
SELECT pg_temp.ok((pg_temp.responder('desconto_primeira', true, 'ok PENDING pay_b1')->>'aviso_equipe') = '', 'o Asaas aceitou: sem aviso');
SELECT pg_temp.ok((SELECT desconto_valor = 44.85 AND valor_primeira = 254.15 FROM pg_temp.ind('CLI-T148-B')), 'o desconto gravado: 44,85');
SELECT pg_temp.ok(rx_indicacao_desconto('CLI-T148-B', '{"id": "pay_b2", "valor": "299"}') = '{}', 'o desconto uma vez só (a assinatura recriada)');
-- O anual à vista: 15% de 1/12 da anuidade.
SELECT rx_indicacao_desconto('CLI-T148-C', '{"id": "pay_c1", "valor": "5990", "vencimento": "2099-12-20", "forma": "UNDEFINED"}');
SELECT pg_temp.ok((SELECT valor_primeira = 5915.12 FROM pg_temp.ind('CLI-T148-C')), 'anual à vista: 5.990,00 menos 15% de 1/12 (74,88)');
-- O Asaas recusou: para conferir, a cobrança segue cheia.
SELECT pg_temp.ok((pg_temp.responder('desconto_primeira', false, 'erro: valor inválido')->>'aviso_equipe') LIKE '%recusou os 15%%', 'recusou: o aviso');
SELECT pg_temp.ok((SELECT estado = 'conferir' AND motivo = 'desconto_recusado' AND valor_primeira IS NULL FROM pg_temp.ind('CLI-T148-C')), 'recusou: para conferir, sem o esperado');
-- O "Vale" do Jean pede de novo (pela Central, sql/147).
\i scripts/cenarios/04_central_dados.sql
SELECT rx_central_indicacoes('indicacao_marcar', repeat('1', 64), jsonb_build_object('id', (pg_temp.ind('CLI-T148-C')).id, 'valor', 'vale', 'motivo', 'Tentar de novo'), '10.0.0.1', 'iPad');
SELECT pg_temp.ok((SELECT estado = 'em_teste' AND valor_primeira = 5915.12 FROM pg_temp.ind('CLI-T148-C'))
                  AND (SELECT count(*) = 1 FROM central_pedidos_asaas WHERE tipo = 'desconto_primeira' AND cliente_id = 'CLI-T148-C' AND status = 'pendente'), 'o "Vale" pede os 15% de novo');
UPDATE central_pedidos_asaas SET status = 'feito' WHERE cliente_id = 'CLI-T148-C';
-- O mesmo cliente do Asaas de quem indicou: para conferir, sem pedido.
SELECT pg_temp.ok(rx_indicacao_desconto('CLI-T148-D', '{"id": "pay_d1", "valor": "299", "cliente": "cus_t148a"}')->>'indicacao' = 'conferir'
                  AND (SELECT estado = 'conferir' AND motivo = 'mesmo_asaas' AND detalhe->'cobranca'->>'id' = 'pay_d1' FROM pg_temp.ind('CLI-T148-D'))
                  AND NOT EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = 'CLI-T148-D'), 'o mesmo cliente do Asaas: para conferir, sem desconto');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_avisos WHERE tipo = 'indicacao_conferir' AND cliente_id = 'CLI-T148-D'), 'e o aviso na Central');
-- A troca de valor antes do pagamento pede os 15% de novo, sobre o valor novo (R-1a).
UPDATE cadastro SET asaas_valor = '299,00' WHERE cliente_id = 'CLI-T148-B';
UPDATE cadastro SET asaas_valor = '599,00' WHERE cliente_id = 'CLI-T148-B';
SELECT pg_temp.ok((SELECT valor_primeira = 509.15 AND desconto_valor IS NULL FROM pg_temp.ind('CLI-T148-B'))
                  AND EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE tipo = 'desconto_primeira' AND cliente_id = 'CLI-T148-B' AND status = 'pendente'
                                AND corpo->>'value' = '509.15'), 'a troca de valor: os 15% de novo, sobre 599,00');

-- O Marcar Pago depois de os 15% entrarem no Asaas: Pagou, o mês 7 dias depois.
SELECT pg_temp.responder('desconto_primeira', true, 'ok PENDING pay_b1');
SELECT pg_temp.ok((SELECT desconto_valor = 89.85 FROM pg_temp.ind('CLI-T148-B')), 'os 15% sobre 599,00 gravados');
SELECT pg_temp.ok(rx_indicacao_pagou('CLI-T148-B', 'pay_b1')->>'indicacao' = 'pagou', 'pagou');
SELECT pg_temp.ok((SELECT estado = 'pagou' AND pagamento_id = 'pay_b1' AND libera_em = rx_indicacao_hoje() + 7 FROM pg_temp.ind('CLI-T148-B')), 'Pagou, com o mês 7 dias depois');
SELECT pg_temp.ok(rx_indicacao_pagou('CLI-T148-B', 'pay_b9') = '{}', 'o segundo pagamento não muda nada');
-- Pagou antes de os 15% entrarem (o desconto ainda na fila): para conferir, com o aviso para devolver os 15% (Anexo V, item 2).
INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, status, modalidade, plano, valor_mensal, asaas_valor) VALUES
  ('CLI-T148-I', 'Clínica Exemplo I', 'i@exemplo.invalid', '48900014809', 'Em teste', 'teste', 'Essencial', '299,00', '299,00');
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado) VALUES ('CLI-T148-A', 'CLI-T148-I', 'T148AA', 'em_teste');
SELECT rx_indicacao_desconto('CLI-T148-I', '{"id": "pay_i1", "valor": "299", "vencimento": "2099-12-20", "forma": "UNDEFINED"}');
SELECT pg_temp.ok(rx_indicacao_pagou('CLI-T148-I', 'pay_i1')->>'indicacao' = 'conferir', 'pago antes dos 15%: para conferir');
SELECT pg_temp.ok((SELECT estado = 'conferir' AND motivo = 'pago_sem_desconto' AND pago_em IS NOT NULL AND libera_em = rx_indicacao_hoje() + 7 FROM pg_temp.ind('CLI-T148-I')),
                  'para conferir (pago_sem_desconto), com o pagamento e o prazo do mês guardados');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE tipo = 'desconto_primeira' AND cliente_id = 'CLI-T148-I' AND status = 'pendente'), 'o desconto na fila não sai mais');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_avisos WHERE tipo = 'indicacao_conferir' AND cliente_id = 'CLI-T148-I' AND texto LIKE '%Devolva os 15%%'), 'o aviso para devolver os 15%');
SELECT rx_central_indicacoes('indicacao_marcar', repeat('1', 64), jsonb_build_object('id', (pg_temp.ind('CLI-T148-I')).id, 'valor', 'vale', 'motivo', 'Devolvi os 15% no Asaas'), '10.0.0.1', 'iPad');
SELECT pg_temp.ok((SELECT estado = 'pagou' AND libera_em = rx_indicacao_hoje() + 7 FROM pg_temp.ind('CLI-T148-I')), 'o "Vale": Pagou, com o mesmo prazo do mês');
UPDATE indicacoes SET estado = 'nao_valeu', motivo = 'jean' WHERE indicado = 'CLI-T148-I';   -- fora do resto do teste

-- A rodada: o teste encerrado há mais de 15 dias não valeu; a desistência; os 7 dias e o GET.
UPDATE cadastro SET status = 'Teste encerrado', trial_fim = to_char(rx_indicacao_hoje() - 20, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T148-C';
UPDATE indicacoes SET libera_em = rx_indicacao_hoje() WHERE indicado = 'CLI-T148-B';
SELECT pg_temp.ok((rx_indicacao_rodada()->>'conferir_pagamento')::int = 1, 'a rodada: o GET do pagamento depois dos 7 dias');
SELECT pg_temp.ok((SELECT estado = 'nao_valeu' AND motivo = 'teste_sem_pagamento' FROM pg_temp.ind('CLI-T148-C')), 'o teste sem pagamento não valeu');
SELECT pg_temp.ok((SELECT metodo = 'GET' AND caminho = '/payments/pay_b1' FROM central_pedidos_asaas WHERE tipo = 'indicacao_conferir' AND status = 'pendente'), 'o GET do pagamento do indicado');
SELECT pg_temp.ok((rx_indicacao_rodada()->>'conferir_pagamento')::int = 0, 'a rodada de novo: um GET só na fila');
-- O Asaas não respondeu: tenta de novo; 3 dias sem resposta, para conferir.
SELECT pg_temp.responder('indicacao_conferir', false, 'erro: tempo esgotado');
SELECT pg_temp.ok((SELECT estado = 'pagou' AND detalhe ? 'get_falhou_desde' FROM pg_temp.ind('CLI-T148-B')), 'sem resposta: continua Pagou');
UPDATE indicacoes SET detalhe = jsonb_set(detalhe, '{get_falhou_desde}', to_jsonb((now() - interval '4 days')::text)) WHERE indicado = 'CLI-T148-B';
SELECT rx_indicacao_rodada();
SELECT pg_temp.ok((SELECT estado = 'conferir' AND motivo = 'asaas_sem_resposta' FROM pg_temp.ind('CLI-T148-B')), '3 dias sem resposta: para conferir');
-- O "Vale" de um pagamento sem resposta: o Jean confirmou; o mês vira ganho.
SELECT rx_central_indicacoes('indicacao_marcar', repeat('1', 64), jsonb_build_object('id', (pg_temp.ind('CLI-T148-B')).id, 'valor', 'vale', 'motivo', 'Pagamento conferido no Asaas'), '10.0.0.1', 'iPad');
SELECT pg_temp.ok((SELECT estado = 'mes_ganho' AND mes_ganho_em IS NOT NULL AND NOT detalhe ? 'get_falhou_desde' FROM pg_temp.ind('CLI-T148-B')), 'o "Vale": mês ganho');

-- O estorno antes do mês: não valeu. (outra indicada, que pagou)
INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, status, modalidade, plano, valor_mensal) VALUES
  ('CLI-T148-E', 'Clínica Exemplo E', 'e@exemplo.invalid', '48900014805', 'Pago', 'teste', 'Essencial', '299,00'),
  ('CLI-T148-F', 'Clínica Exemplo F', 'f@exemplo.invalid', '48900014806', 'Pago', 'teste', 'Essencial', '299,00');
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado, pago_em, pagamento_id, libera_em) VALUES
  ('CLI-T148-A', 'CLI-T148-E', 'T148AA', 'pagou', now() - interval '8 days', 'pay_e1', rx_indicacao_hoje() - 1),
  ('CLI-T148-A', 'CLI-T148-F', 'T148AA', 'pagou', now() - interval '8 days', 'pay_f1', rx_indicacao_hoje() - 1);
SELECT rx_indicacao_rodada();
SELECT pg_temp.ok(pg_temp.responder('indicacao_conferir', true, 'ok REFUNDED pay_e1')->>'aviso_equipe' = '', 'o estorno: sem aviso');
SELECT pg_temp.ok((SELECT estado = 'nao_valeu' AND motivo = 'estorno' FROM pg_temp.ind('CLI-T148-E')), 'o estorno antes do mês: não valeu');
SELECT pg_temp.ok(pg_temp.responder('indicacao_conferir', true, 'ok RECEIVED pay_f1')->>'aviso_equipe' LIKE '🎁%ganhou 1 mês grátis%', 'pago e 7 dias: o aviso do mês');
SELECT pg_temp.ok((SELECT estado = 'mes_ganho' FROM pg_temp.ind('CLI-T148-F')), 'mês ganho');

-- O mês grátis: a próxima mensalidade da assinatura de quem indicou (sem taxa, 3 dias à frente), na foto.
SELECT rx_asaas_foto_gravar('CLI-T148-A', true, jsonb_build_array(
  jsonb_build_object('id', 'pay_a0', 'status', 'PENDING', 'valor', 599, 'vencimento', to_char(rx_indicacao_hoje() + 1, 'YYYY-MM-DD'), 'assinatura', 'sub_t148a', 'taxa', false),
  jsonb_build_object('id', 'pay_at', 'status', 'PENDING', 'valor', 999, 'vencimento', to_char(rx_indicacao_hoje() + 10, 'YYYY-MM-DD'), 'assinatura', '', 'taxa', true),
  jsonb_build_object('id', 'pay_ax', 'status', 'PENDING', 'valor', 599, 'vencimento', to_char(rx_indicacao_hoje() + 12, 'YYYY-MM-DD'), 'assinatura', 'sub_outra', 'taxa', false),
  jsonb_build_object('id', 'pay_a1', 'status', 'PENDING', 'valor', 599, 'vencimento', to_char(rx_indicacao_hoje() + 20, 'YYYY-MM-DD'), 'assinatura', 'sub_t148a', 'taxa', false),
  jsonb_build_object('id', 'pay_a2', 'status', 'PENDING', 'valor', 599, 'vencimento', to_char(rx_indicacao_hoje() + 50, 'YYYY-MM-DD'), 'assinatura', 'sub_t148a', 'taxa', false)));
SELECT pg_temp.ok((rx_indicacao_rodada()->>'meses_na_fila')::int = 2, 'a rodada: os dois meses ganhos vão para a fila');
SELECT pg_temp.ok((SELECT cobranca_alvo = 'pay_a1' AND estado = 'usando' FROM pg_temp.ind('CLI-T148-B')) AND (SELECT cobranca_alvo = 'pay_a2' FROM pg_temp.ind('CLI-T148-F')),
                  'cada mês uma cobrança: a de daqui a 20 dias e a de 50 (nem a de amanhã, nem a taxa, nem a de outra assinatura)');
-- O GET: ainda pendente, o DELETE; já paga, pula.
SELECT pg_temp.responder('indicacao_mes_conferir', true, 'ok PENDING pay_a1');
SELECT pg_temp.ok((SELECT metodo = 'DELETE' FROM central_pedidos_asaas WHERE tipo = 'indicacao_mes' AND caminho = '/payments/pay_a1' AND status = 'pendente'), 'ainda pendente: o DELETE');
SELECT pg_temp.responder('indicacao_mes_conferir', true, 'ok RECEIVED pay_a2');
SELECT pg_temp.ok((SELECT estado = 'mes_ganho' AND 'pay_a2' = ANY (puladas) AND cobranca_alvo = '' FROM pg_temp.ind('CLI-T148-F')), 'já paga: pula e espera a seguinte');
SELECT pg_temp.ok(pg_temp.responder('indicacao_mes', true, 'ok pay_a1 apagada')->>'aviso_equipe' LIKE '💳%foi usado%', 'o DELETE: o aviso');
SELECT pg_temp.ok((SELECT estado = 'mes_usado' AND cobranca_removida = 'pay_a1' AND vencimento_removido = rx_indicacao_hoje() + 20 FROM pg_temp.ind('CLI-T148-B')), 'mês usado, com a cobrança e o vencimento');
-- O DELETE recusado: para conferir; o mês continua ganho.
UPDATE indicacoes SET estado = 'usando', cobranca_alvo = 'pay_a9', detalhe = detalhe || '{"alvo": {"id": "pay_a9"}}' WHERE indicado = 'CLI-T148-F';
SELECT rx_indicacao_pedido((pg_temp.ind('CLI-T148-F')).id, 'CLI-T148-A', 'indicacao_mes', 'DELETE', 'pay_a9');
SELECT pg_temp.ok(pg_temp.responder('indicacao_mes', false, 'erro: não pode')->>'aviso_equipe' LIKE '⚠️%recusou tirar%', 'o DELETE recusado: o aviso');
SELECT pg_temp.ok((SELECT estado = 'conferir' AND motivo = 'remover_recusado' AND mes_ganho_em IS NOT NULL FROM pg_temp.ind('CLI-T148-F')), 'para conferir, o mês continua ganho');
SELECT pg_temp.ok((SELECT cobranca_alvo = '' AND 'pay_a9' = ANY (puladas) FROM pg_temp.ind('CLI-T148-F')), 'a cobrança recusada fica entre as puladas');
-- O "Vale" depois da remoção recusada: o mês volta a ganho e a rodada escolhe a seguinte, nunca a mesma de novo.
SELECT rx_central_indicacoes('indicacao_marcar', repeat('1', 64), jsonb_build_object('id', (pg_temp.ind('CLI-T148-F')).id, 'valor', 'vale', 'motivo', 'Tentar a próxima'), '10.0.0.1', 'iPad');
SELECT pg_temp.ok((SELECT estado = 'mes_ganho' FROM pg_temp.ind('CLI-T148-F')), 'o "Vale": o mês volta a ganho');
SELECT rx_asaas_foto_gravar('CLI-T148-A', true, jsonb_build_array(
  jsonb_build_object('id', 'pay_a9', 'status', 'PENDING', 'valor', 599, 'vencimento', to_char(rx_indicacao_hoje() + 15, 'YYYY-MM-DD'), 'assinatura', 'sub_t148a', 'taxa', false),
  jsonb_build_object('id', 'pay_a3', 'status', 'PENDING', 'valor', 599, 'vencimento', to_char(rx_indicacao_hoje() + 45, 'YYYY-MM-DD'), 'assinatura', 'sub_t148a', 'taxa', false)));
SELECT rx_indicacao_rodada();
SELECT pg_temp.ok((SELECT estado = 'usando' AND cobranca_alvo = 'pay_a3' FROM pg_temp.ind('CLI-T148-F')), 'a rodada pega a seguinte (pay_a3), não a recusada');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE caminho = '/payments/pay_a9' AND status = 'pendente'), 'nenhum pedido novo para a recusada');
UPDATE central_pedidos_asaas SET status = 'feito' WHERE caminho = '/payments/pay_a3' AND status = 'pendente';
-- Pix combinado e anual à vista: para conferir; o "Vale" marca o mês como usado (lançado à mão).
UPDATE indicacoes SET estado = 'mes_ganho', motivo = '', cobranca_alvo = '', decisao = '', conferida_em = NULL WHERE indicado = 'CLI-T148-F';   -- o "Vale" de antes (a mesma hora na transação)
UPDATE cadastro SET pagamento_fora_asaas = 'SIM' WHERE cliente_id = 'CLI-T148-A';
SELECT rx_indicacao_rodada();
SELECT pg_temp.ok((SELECT estado = 'conferir' AND motivo = 'pix_combinado' FROM pg_temp.ind('CLI-T148-F')), 'o Pix combinado: para conferir');
SELECT rx_central_indicacoes('indicacao_marcar', repeat('1', 64), jsonb_build_object('id', (pg_temp.ind('CLI-T148-F')).id, 'valor', 'vale', 'motivo', 'Lançado no combinado'), '10.0.0.1', 'iPad');
SELECT pg_temp.ok((SELECT estado = 'mes_usado' AND mes_usado_em IS NOT NULL FROM pg_temp.ind('CLI-T148-F')), 'o "Vale": mês usado (lançado à mão)');
UPDATE cadastro SET pagamento_fora_asaas = '', _ciclo = 'anual', _forma_pagamento = 'avista' WHERE cliente_id = 'CLI-T148-A';
UPDATE indicacoes SET estado = 'mes_ganho', motivo = '', mes_usado_em = NULL WHERE indicado = 'CLI-T148-F';
SELECT rx_indicacao_rodada();
SELECT pg_temp.ok((SELECT estado = 'conferir' AND motivo = 'anual_a_vista' FROM pg_temp.ind('CLI-T148-F')), 'o anual à vista: para conferir');

-- O alerta de volume: mais de 3 pagas em 30 dias, uma vez.
UPDATE indicacoes SET pago_em = now() - interval '2 days' WHERE quem_indicou = 'CLI-T148-A' AND estado <> 'nao_valeu';
INSERT INTO cadastro (cliente_id, nome_exibicao, status, modalidade) VALUES ('CLI-T148-G', 'Clínica Exemplo G', 'Pago', 'teste'), ('CLI-T148-H', 'Clínica Exemplo H', 'Pago', 'teste');
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado, pago_em, pagamento_id, libera_em) VALUES
  ('CLI-T148-A', 'CLI-T148-G', 'T148AA', 'pagou', now(), 'pay_g1', rx_indicacao_hoje() + 7), ('CLI-T148-A', 'CLI-T148-H', 'T148AA', 'pagou', now(), 'pay_h1', rx_indicacao_hoje() + 7);
SELECT rx_indicacao_rodada();
SELECT rx_indicacao_rodada();
SELECT pg_temp.ok((SELECT count(*) = 1 FROM central_avisos WHERE tipo = 'indicacao_volume' AND cliente_id = 'CLI-T148-A'), 'o alerta de volume, uma vez');

-- A rodada do dia: uma vez por dia (antes das 8h10 não roda; o teste olha só o registro).
DELETE FROM estado_workflows WHERE workflow = '31' AND chave = 'indicacao_rodada';
SELECT rx_asaas_pedidos_pegar();
SELECT pg_temp.ok(CASE WHEN (now() AT TIME ZONE 'America/Sao_Paulo')::time >= time '08:10'
                       THEN EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '31' AND chave = 'indicacao_rodada' AND valor->>'dia' = to_char(rx_indicacao_hoje(), 'YYYY-MM-DD'))
                       ELSE NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '31' AND chave = 'indicacao_rodada') END, 'a fila do 31 roda a rodada do dia, uma vez');
SELECT pg_temp.ok(rx_indicacao_rodada_do_dia() IS NULL, 'a segunda vez no dia não roda');

-- Os outros pedidos seguem como antes.
UPDATE central_pedidos_asaas SET status = 'feito' WHERE status IN ('pendente', 'enviando');
SELECT rx_asaas_pedido_criar('CLI-T148-A', 'foto', 'GET', '/payments?subscription=sub_t148a', '{}', '{}', 'teste', NULL);
SELECT pg_temp.ok((pg_temp.responder('foto', true, 'ok')->>'aviso_equipe') = '' AND (SELECT tirada_em > now() - interval '1 minute' FROM asaas_fotos WHERE cliente_id = 'CLI-T148-A'),
                  'a foto segue pelo caminho de antes');

ROLLBACK;
