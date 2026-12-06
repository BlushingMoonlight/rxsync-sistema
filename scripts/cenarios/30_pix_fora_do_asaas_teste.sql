-- Teste do sql/084 (DEC-188): a clínica CLI-904, que pagou por Pix fora do Asaas em 14/10/2026. Num banco
-- (O nome na linha do INSERT precisa ficar: o sql/084, já aplicado, acha a clínica por ele.)
-- LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação
-- desfeita no fim. Os dados são de teste (o nome bate com o que o arquivo procura; os números do Asaas são inventados).
-- Confere: o cadastro (Implantação completa com suporte até 14/10/2027, último pagamento 14/10/2026, primeiro vencimento
-- 18/11/2026, sem avisos do Asaas; a situação não muda); os dois Pix nos combinados; a fila do sandbox na ordem (avisos
-- desligados, as cobranças em aberto da foto, a assinatura antiga por último, que limpa o cadastro ao dar certo); a
-- receita mensal conta a clínica (em implantação e já pagou) no Hoje, no Financeiro e nas Métricas; rodar de novo não
-- repete; sem a clínica (ou com o cadastro diferente), nada muda e a Central avisa.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/30_pix_fora_do_asaas_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- sem a clínica: nada muda e a Central avisa (há outra clínica contratada)
INSERT INTO cadastro (cliente_id, nome_exibicao, modalidade, status, valor_mensal) VALUES ('CLI-OUTRA', 'Outra Clínica', 'contratado', 'Ativo', '599');
DELETE FROM central_avisos;
-- sql/112 (DEC-224): as tabelas da prospecção saíram, mas o sql/084 (que este teste aplica de novo) cria a métrica antiga
-- que as lê. Duas tabelas temporárias vazias, só nesta transação (desfeita no fim), deixam o arquivo antigo rodar.
CREATE TEMP TABLE prosp_mensagens (criada_em timestamptz, tokens_entrada int, tokens_saida int);
CREATE TEMP TABLE prosp_custos (tipo text, valor numeric);
\i sql/084_cobranca_pix_fora_do_asaas.sql
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'pix_regina_nao_achada') = 1 AND NOT EXISTS (SELECT 1 FROM combinados_comerciais WHERE tipo = 'pagamento_fora_asaas'), 'sem a clínica: nada muda e a Central avisa');

-- a clínica, com assinatura, taxa e a cobrança de outubro em aberto no sandbox
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, plano, valor_mensal, valor_setup, ativo, status, modalidade,
                      asaas_cliente_id, asaas_assinatura_id, asaas_taxa_id, asaas_link, asaas_cobranca_em, asaas_valor)
VALUES ('CLI-REG', 'Consultório da Dra. Regina Biasoli', 'Regina Biasoli', 'regina@clinica.test', 'Essencial', '299', '999', 'NAO', 'Em implantação', 'contratado',
        'cus_reg', 'sub_reg', 'pay_taxa', 'https://sandbox.asaas.com/i/pay_out', '2026-10-14T13:00:00Z', '299');
INSERT INTO asaas_fotos (cliente_id, tirada_em, cobrancas) VALUES ('CLI-REG', now(), '[{"id": "pay_out", "status": "OVERDUE", "valor": 299}, {"id": "pay_taxa", "status": "OVERDUE", "valor": 999, "taxa": true}, {"id": "pay_velha", "status": "RECEIVED", "valor": 1}]');
DELETE FROM central_avisos; DELETE FROM central_pedidos_asaas;
\i sql/084_cobranca_pix_fora_do_asaas.sql
SELECT pg_temp.ok((SELECT implantacao_completa = 'SIM' AND implantacao_suporte_ate = '2027-10-14' AND implantacao_paga_em = '2026-10-14' AND asaas_ultimo_pagamento = '2026-10-14'
                          AND cobranca_inicio = '2026-11-18' AND asaas_sem_avisos = 'SIM' AND status = 'Em implantação' AND ativo = 'NAO' FROM cadastro WHERE cliente_id = 'CLI-REG'),
  'o cadastro: Implantação completa até 14/10/2027, último pagamento 14/10, primeiro vencimento 18/11, sem avisos; a situação não muda');
SELECT pg_temp.ok((SELECT count(*) FROM combinados_comerciais WHERE cliente_id = 'CLI-REG' AND tipo = 'pagamento_fora_asaas') = 2
  AND (SELECT sum((detalhe ->> 'valor')::numeric) FROM combinados_comerciais WHERE cliente_id = 'CLI-REG' AND tipo = 'pagamento_fora_asaas') = 1298, 'os dois Pix (R$ 299 e R$ 999) nos combinados da ficha');
SELECT pg_temp.ok((SELECT string_agg(tipo || ' ' || metodo || ' ' || caminho, ' | ' ORDER BY id) FROM central_pedidos_asaas WHERE cliente_id = 'CLI-REG')
  = 'avisos_desligar POST /customers/cus_reg | cancelar_cobranca DELETE /payments/pay_out | cancelar_cobranca DELETE /payments/pay_taxa | apagar_assinatura DELETE /subscriptions/sub_reg | foto GET /payments?customer=cus_reg&limit=20',
  'a fila do sandbox, na ordem: avisos, outubro, a taxa, a assinatura antiga e a foto (a paga não é tocada)');
SELECT pg_temp.ok((SELECT corpo ->> 'notificationDisabled' FROM central_pedidos_asaas WHERE tipo = 'avisos_desligar') = 'true', 'avisos do Asaas desligados (notificationDisabled)');
SELECT pg_temp.ok((SELECT efeito ->> 'asaas_assinatura_id' = '' AND efeito ->> 'asaas_cobranca_em' = '' FROM central_pedidos_asaas WHERE tipo = 'apagar_assinatura'), 'apagada a assinatura antiga, o cadastro fica sem ela (o 30 cria a nova só depois)');
SELECT pg_temp.ok((SELECT asaas_assinatura_id FROM cadastro WHERE cliente_id = 'CLI-REG') = 'sub_reg', 'antes do 31 apagar, a assinatura antiga continua no cadastro (nunca duas)');
-- o 31 apaga a assinatura: o efeito limpa o cadastro
UPDATE central_pedidos_asaas SET status = 'enviando' WHERE tipo = 'apagar_assinatura';
SELECT rx_asaas_pedido_resultado((SELECT id FROM central_pedidos_asaas WHERE tipo = 'apagar_assinatura'), true, 'ok apagada', '[]');
SELECT pg_temp.ok((SELECT asaas_assinatura_id = '' AND asaas_cobranca_em = '' FROM cadastro WHERE cliente_id = 'CLI-REG'), 'depois do 31: sem a assinatura antiga, pronta para o 30 criar a de 18/11');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'pix_fora_asaas' AND texto LIKE '%18/11/2026%') = 1, 'o aviso em Financeiro');
-- a receita mensal
SELECT pg_temp.ok(rx_central_pagante((SELECT c FROM cadastro c WHERE cliente_id = 'CLI-REG')), 'conta como pagante (em implantação e já pagou)');
SELECT pg_temp.ok((SELECT x FROM jsonb_array_elements(rx_central_tela_dinheiro() -> 'pagantes') x WHERE x ->> 'cliente_id' = 'CLI-REG') ->> 'no_ar' = 'false', 'Financeiro: na lista de pagantes, marcada como fora do ar');
SELECT pg_temp.ok((rx_central_tela_dinheiro() ->> 'receita_mensal')::numeric = (rx_central_tela_inicio() -> 'numeros' ->> 'receita_mensal')::numeric
  AND (rx_central_tela_dinheiro() ->> 'receita_mensal')::numeric = (rx_central_metricas() -> 'mrr' ->> 'total')::numeric
  AND (rx_central_tela_dinheiro() ->> 'receita_mensal')::numeric >= 299, 'a receita mensal conta os R$ 299 e é a mesma no Hoje, no Financeiro e nas Métricas');
SELECT pg_temp.ok((rx_central_metricas() ->> 'pagantes_no_ar')::int = (rx_central_tela_dinheiro() ->> 'pagantes_no_ar')::int, '"pagantes no ar" continua só quem está no ar');
-- de novo: nada repete
\i sql/084_cobranca_pix_fora_do_asaas.sql
SELECT pg_temp.ok((SELECT count(*) FROM combinados_comerciais WHERE cliente_id = 'CLI-REG' AND tipo = 'pagamento_fora_asaas') = 2
  AND (SELECT count(*) FROM central_pedidos_asaas WHERE cliente_id = 'CLI-REG') = 5, 'rodar de novo não repete');
-- cadastro diferente (anual): nada muda e a Central avisa
DELETE FROM combinados_comerciais WHERE cliente_id = 'CLI-REG'; DELETE FROM central_avisos;
UPDATE cadastro SET _ciclo = 'anual', implantacao_paga_em = '' WHERE cliente_id = 'CLI-REG';
\i sql/084_cobranca_pix_fora_do_asaas.sql
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'pix_regina_cadastro_diferente') = 1 AND NOT EXISTS (SELECT 1 FROM combinados_comerciais WHERE cliente_id = 'CLI-REG'), 'cadastro diferente do combinado: nada muda e a Central avisa');
ROLLBACK;
