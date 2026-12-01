-- Teste do sql/113 (DEC-227): a Dra. Regina (CLI-904) fica, sem cobrança em 15/12/2026 e com a próxima em 15/01/2027.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; os dados são de teste (os números do Asaas são inventados).
-- Confere: sem a CLI-904 nada muda; com ela (cancelamento agendado; na foto, a cobrança de 15/12 da assinatura, uma
-- vencida antiga da assinatura e uma taxa avulsa), o cancelamento sai e vai ao registro, o combinado e o registro dele
-- entram, a fila do Asaas cancela só a de 15/12 (a vencida antiga e a taxa ficam), manda a próxima cobrança para
-- 15/01/2027 e pede a foto, e a Central avisa; rodar de novo não repete nada; sem cancelamento agendado e com a assinatura
-- já em 15/01/2027, nada de "desfeito" e a data não volta (sem cobrança em dobro); se ela já saiu, nada muda e a Central
-- avisa.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/31_regina_sql113_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.limpar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM central_avisos; DELETE FROM central_pedidos_asaas; DELETE FROM combinados_comerciais WHERE cliente_id = 'CLI-904';
  DELETE FROM central_registro WHERE evento IN ('cancelamento_desfazer', 'combinado_retencao'); DELETE FROM asaas_fotos WHERE cliente_id = 'CLI-904';
$$;
SELECT pg_temp.limpar();

-- sem a CLI-904: nada muda
\i sql/113_regina_fica_sem_cobranca_em_dezembro.sql
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM combinados_comerciais WHERE cliente_id = 'CLI-904') AND NOT EXISTS (SELECT 1 FROM central_pedidos_asaas)
  AND NOT EXISTS (SELECT 1 FROM central_avisos), 'sem a CLI-904: nada muda');

-- a CLI-904 contratada, Pix combinado, com o cancelamento agendado
INSERT INTO cadastro (cliente_id, nome_exibicao, modalidade, status, ativo, plano, valor_mensal, pagamento_fora_asaas, cancelar_em,
                      asaas_cliente_id, asaas_assinatura_id)
VALUES ('CLI-904', 'Consultório da Dra. Regina Biasoli', 'contratado', 'Ativo', 'SIM', 'Essencial', '299', 'SIM', '2026-12-15',
        'cus_000000000001', 'sub_000000000001');
INSERT INTO asaas_fotos (cliente_id, cobrancas) VALUES ('CLI-904',
  '[{"id": "pay_000000001215", "status": "PENDING", "vencimento": "2026-12-15", "valor": 299, "assinatura": "sub_000000000001"},
    {"id": "pay_000000001115", "status": "OVERDUE", "vencimento": "2026-11-15", "valor": 299, "assinatura": "sub_000000000001"},
    {"id": "pay_00000000tx20", "status": "PENDING", "vencimento": "2026-12-20", "valor": 50, "assinatura": "", "taxa": true}]');
\i sql/113_regina_fica_sem_cobranca_em_dezembro.sql
SELECT pg_temp.ok((SELECT cancelar_em = '' AND pagamento_fora_asaas = 'SIM' AND plano = 'Essencial' AND status = 'Ativo' FROM cadastro WHERE cliente_id = 'CLI-904'),
  'o cancelamento agendado sai; o plano, a marca do Pix e a situação não mudam');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_registro WHERE evento = 'cancelamento_desfazer' AND detalhe -> 'antes' ->> 'cancelar_em' = '2026-12-15'),
  'o desfazer do cancelamento fica no registro da Central');
SELECT pg_temp.ok((SELECT count(*) FROM combinados_comerciais WHERE cliente_id = 'CLI-904' AND tipo = 'retencao'
                    AND detalhe ->> 'proximo_vencimento' = '2027-01-15' AND detalhe ->> 'sem_cobranca' = '2026-12-15') = 1
  AND EXISTS (SELECT 1 FROM central_registro WHERE evento = 'combinado_retencao' AND detalhe ->> 'proximo_vencimento' = '2027-01-15'),
  'o combinado e o registro dele entram');
SELECT pg_temp.ok((SELECT array_agg(tipo || ' ' || caminho ORDER BY id) FROM central_pedidos_asaas WHERE cliente_id = 'CLI-904')
  = ARRAY['cancelar_cobranca /payments/pay_000000001215', 'proxima_cobranca /subscriptions/sub_000000000001',
          'foto /payments?customer=cus_000000000001&limit=20'],
  'a fila: cancela só a de 15/12 da assinatura (a vencida antiga e a taxa avulsa ficam), a próxima cobrança e a foto, nesta ordem');
SELECT pg_temp.ok((SELECT corpo ->> 'nextDueDate' FROM central_pedidos_asaas WHERE tipo = 'proxima_cobranca') = '2027-01-15', 'a próxima cobrança em 15/01/2027');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'regina_fica' AND texto LIKE '%15/01/2027%' AND texto LIKE '%desfeito%'
                    AND texto NOT LIKE '%confira à mão%') = 1, 'a Central avisa (com o desfeito)');

-- rodar de novo: nada se repete
\i sql/113_regina_fica_sem_cobranca_em_dezembro.sql
SELECT pg_temp.ok((SELECT count(*) FROM combinados_comerciais WHERE cliente_id = 'CLI-904') = 1 AND (SELECT count(*) FROM central_pedidos_asaas) = 3
  AND (SELECT count(*) FROM central_avisos) = 1, 'rodar de novo não repete nada');

-- sem cancelamento agendado e com a assinatura já em 15/01/2027: nada de "desfeito" e a data não volta
SELECT pg_temp.limpar();
UPDATE cadastro SET cancelar_em = '' WHERE cliente_id = 'CLI-904';
INSERT INTO asaas_fotos (cliente_id, cobrancas) VALUES ('CLI-904',
  '[{"id": "pay_000000000115", "status": "PENDING", "vencimento": "2027-01-15", "valor": 299, "assinatura": "sub_000000000001"}]');
\i sql/113_regina_fica_sem_cobranca_em_dezembro.sql
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_registro WHERE evento = 'cancelamento_desfazer'), 'sem cancelamento agendado: nada no registro de desfazer');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_pedidos_asaas), 'a assinatura já em 15/01/2027: nenhum pedido (nada a cancelar e a data não volta)');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'regina_fica' AND texto NOT LIKE '%desfeito%' AND texto LIKE '%confira à mão%') = 1,
  'o aviso sem o desfeito e pedindo para conferir a data à mão');

-- a CLI-904 que já saiu: nada muda e a Central avisa
SELECT pg_temp.limpar();
UPDATE cadastro SET status = 'Cancelado', cancelar_em = '2026-12-10' WHERE cliente_id = 'CLI-904';
\i sql/113_regina_fica_sem_cobranca_em_dezembro.sql
SELECT pg_temp.ok((SELECT cancelar_em = '2026-12-10' FROM cadastro WHERE cliente_id = 'CLI-904') AND NOT EXISTS (SELECT 1 FROM combinados_comerciais WHERE cliente_id = 'CLI-904')
  AND NOT EXISTS (SELECT 1 FROM central_pedidos_asaas) AND (SELECT count(*) FROM central_avisos WHERE tipo = 'regina_sql113') = 1,
  'se ela já saiu: nada muda e a Central avisa');

ROLLBACK;
