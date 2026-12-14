-- Teste do sql/206 (DEC-389, a CLI-914 volta ao teste), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados
-- (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim, com uma CLI-914 inventada (nenhum dado
-- da clínica de verdade): o cadastro como a exclusão do teste o deixou (sql/110), a exclusão confirmada e o pedido do
-- Asaas que apagou a assinatura.
-- Confere: com o pedido do Asaas da assinatura ou da taxa ainda não feito, ou com um cancelamento agendado, nada muda e
-- a Central ganha o aviso; com ele feito, a clínica volta a
-- Ativo e SIM, com o trial_fim de hoje + 30 (Brasília), sem nenhum número do Asaas, fora da clínica de teste da cobrança, com o valor_setup 0, os dois
-- combinados, a exclusão anulada e o registro da Central; rodar de novo não muda nada nem duplica, nem desfaz uma
-- exclusão nova; a CLI-904 não é tocada. O comportamento do 25 e do 30 com esse cadastro está nos cenários 25_cli914_volta_sem_apagar.json e
-- 30_cli914_volta_sem_cobrar.json.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/25_cli914_volta_sql206_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.c(p_cli text) RETURNS cadastro LANGUAGE sql AS $$
  SELECT * FROM cadastro WHERE cliente_id = p_cli ORDER BY row_number LIMIT 1 $$;

DELETE FROM cadastro WHERE cliente_id IN ('CLI-914', 'CLI-904');
INSERT INTO cadastro (cliente_id, email, nome_exibicao, representante_nome, status, ativo, modalidade, plano, valor_mensal, valor_setup,
                      data_aceite, data_golive, trial_fim, trial_aviso, asaas_cliente_id, asaas_assinatura_id, asaas_valor, asaas_link,
                      asaas_cobranca_em, inbox_id, inbox_id_whatsapp, instancia_evolution)
VALUES ('CLI-914', 'inventada@clinica.test', 'Clínica Inventada', 'Ana Inventada', 'Teste encerrado', 'NAO', 'teste', 'Essencial', '299', '999',
        '2026-12-08 10:00:00', '2026-12-08 14:38', rx_central_hoje()::text, 'painel 2026-12-08T18:00:00.000Z', 'cus_inventado', 'sub_inventada',
        '299', 'https://sandbox.asaas.test/i/inventado', '2026-12-08T18:00:05.000Z', '9914', '9914', 'cli-914-inventada'),
       ('CLI-904', 'outra@clinica.test', 'Outra Inventada', 'Beto Inventado', 'Ativo', 'SIM', 'contratado', 'Essencial', '299', '0',
        '2026-10-14 10:00:00', '2026-10-15', '', '', '', '', '', '', '', '9904', '9904', 'cli-904-inventada');
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, pedido_em, expira_em, confirmado_em, caso, resultado, fim_contrato, apagar_em)
VALUES ('CLI-914', 1, 'inventada@clinica.test', 'hash-inventado-170', now() - interval '1 hour', now() + interval '23 hours', now() - interval '50 minutes',
        'teste', 'teste_encerrado', rx_central_hoje(), rx_central_hoje() + 16);
INSERT INTO central_pedidos_asaas (cliente_id, tipo, metodo, caminho, motivo, status)
VALUES ('CLI-914', 'assinatura_cancelar', 'DELETE', '/subscriptions/sub_inventada', 'exclusão da conta pelo painel (teste)', 'pendente');
CREATE TEMP TABLE antes_904 AS SELECT * FROM cadastro WHERE cliente_id = 'CLI-904';

-- 1) o pedido do Asaas ainda na fila: nada muda, e a Central avisa
\ir ../../sql/206_cli914_volta.sql
SELECT pg_temp.ok((pg_temp.c('CLI-914')).status = 'Teste encerrado' AND (pg_temp.c('CLI-914')).asaas_assinatura_id = 'sub_inventada',
  'assinatura ainda não apagada no Asaas: a clínica fica como estava');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_avisos WHERE cliente_id = 'CLI-914' AND tipo = 'cli914_volta_sql206'
  AND texto LIKE '%a assinatura não aparece apagada%'), 'a Central ganha o aviso do que falta');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM combinados_comerciais WHERE cliente_id = 'CLI-914'), 'sem combinado enquanto falta o Asaas');

-- 1b) a assinatura apagada, mas a taxa da implantação ainda na fila: nada muda
UPDATE central_pedidos_asaas SET status = 'feito', feito_em = now() WHERE cliente_id = 'CLI-914';
UPDATE cadastro SET asaas_taxa_id = 'pay_taxa_inventada', asaas_taxa_em = '2026-12-08T18:00:06.000Z' WHERE cliente_id = 'CLI-914';
INSERT INTO central_pedidos_asaas (cliente_id, tipo, metodo, caminho, motivo, status)
VALUES ('CLI-914', 'cobranca_cancelar', 'DELETE', '/payments/pay_taxa_inventada', 'exclusão da conta pelo painel (teste)', 'falhou');
\ir ../../sql/206_cli914_volta.sql
SELECT pg_temp.ok((pg_temp.c('CLI-914')).status = 'Teste encerrado' AND EXISTS (SELECT 1 FROM central_avisos WHERE cliente_id = 'CLI-914'
  AND tipo = 'cli914_volta_sql206' AND texto LIKE '%a taxa da implantação não aparece apagada%'), 'taxa ainda viva no Asaas: nada muda, com o aviso');

-- 1c) a taxa apagada, mas um cancelamento agendado: nada muda
UPDATE central_pedidos_asaas SET status = 'feito', feito_em = now() WHERE cliente_id = 'CLI-914';
UPDATE cadastro SET cancelar_em = (rx_central_hoje() + 5)::text WHERE cliente_id = 'CLI-914';
\ir ../../sql/206_cli914_volta.sql
SELECT pg_temp.ok((pg_temp.c('CLI-914')).status = 'Teste encerrado' AND EXISTS (SELECT 1 FROM central_avisos WHERE cliente_id = 'CLI-914'
  AND tipo = 'cli914_volta_sql206' AND texto LIKE '%há um cancelamento agendado%'), 'cancelamento agendado: nada muda, com o aviso');
UPDATE cadastro SET cancelar_em = '' WHERE cliente_id = 'CLI-914';

-- 2) tudo apagado no Asaas: a clínica volta ao teste (e, se o sql/205 a deixou como a clínica de teste da cobrança, deixa de ser)
UPDATE central_config SET valor = 'CLI-914' WHERE chave = 'cobranca_teste_cliente';
\ir ../../sql/206_cli914_volta.sql
SELECT pg_temp.ok((pg_temp.c('CLI-914')).status = 'Ativo' AND (pg_temp.c('CLI-914')).ativo = 'SIM' AND (pg_temp.c('CLI-914')).modalidade = 'teste',
  'Ativo, SIM e ainda em teste');
SELECT pg_temp.ok((pg_temp.c('CLI-914')).trial_fim = ((now() AT TIME ZONE 'America/Sao_Paulo')::date + 30)::text, 'trial_fim = hoje + 30, em Brasília');
SELECT pg_temp.ok((pg_temp.c('CLI-914')).asaas_assinatura_id = '' AND (pg_temp.c('CLI-914')).asaas_valor = '' AND (pg_temp.c('CLI-914')).asaas_link = ''
  AND (pg_temp.c('CLI-914')).asaas_cobranca_em = '' AND (pg_temp.c('CLI-914')).asaas_taxa_id = '' AND (pg_temp.c('CLI-914')).asaas_taxa_em = ''
  AND (pg_temp.c('CLI-914')).trial_aviso = '' AND (pg_temp.c('CLI-914')).expurgo_aviso = '', 'sem os dados da assinatura apagada nem os avisos');
SELECT pg_temp.ok((pg_temp.c('CLI-914')).asaas_cliente_id = '', 'sem o cliente do Asaas do sandbox: o 30 cria o novo na produção');
SELECT pg_temp.ok(COALESCE(rx_central_cfg('cobranca_teste_cliente'), '') = '', 'deixa de ser a clínica de teste da cobrança: o 30 volta a lê-la');
SELECT pg_temp.ok((pg_temp.c('CLI-914')).valor_setup = '0', 'a Implantação completa dispensada (valor_setup 0)');
SELECT pg_temp.ok((pg_temp.c('CLI-914')).data_golive = '2026-12-08 14:38' AND (pg_temp.c('CLI-914')).inbox_id = '9914'
  AND (pg_temp.c('CLI-914')).plano = 'Essencial', 'o go-live, a caixa e o plano não mudam');
SELECT pg_temp.ok((SELECT count(*) FROM combinados_comerciais WHERE cliente_id = 'CLI-914' AND tipo = 'isencao_implantacao' AND detalhe ->> 'antes' = '999') = 1,
  'o combinado da implantação dispensada, com o valor de antes');
SELECT pg_temp.ok((SELECT count(*) FROM combinados_comerciais WHERE cliente_id = 'CLI-914' AND tipo = 'extensao_teste' AND (detalhe ->> 'dias')::int = 30) = 1,
  'o combinado dos 30 dias');
SELECT pg_temp.ok((SELECT anulado_em IS NOT NULL AND confirmado_em IS NOT NULL FROM conta_exclusoes WHERE cliente_id = 'CLI-914'),
  'a exclusão confirmada fica anulada (a confirmação continua no registro)');
SELECT pg_temp.ok((SELECT count(*) FROM central_registro WHERE evento = 'teste_reativado' AND detalhe ->> 'cliente_id' = 'CLI-914'
  AND detalhe #>> '{antes,status}' = 'Teste encerrado' AND detalhe #>> '{antes,tinha_assinatura}' = 'true'
  AND detalhe::text NOT LIKE '%sub_inventada%') = 1, 'o registro da Central, com o antes e o depois e sem o id do Asaas');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_avisos WHERE cliente_id = 'CLI-914' AND tipo = 'cli914_volta'), 'o aviso em Clientes');
SELECT pg_temp.ok((SELECT count(*) FROM central_pedidos_asaas WHERE cliente_id = 'CLI-914') = 2, 'nenhum pedido novo ao Asaas');

-- 3) rodar de novo não muda nada
UPDATE cadastro SET atualizado_em = 'marca' WHERE cliente_id = 'CLI-914';
\ir ../../sql/206_cli914_volta.sql
SELECT pg_temp.ok((pg_temp.c('CLI-914')).atualizado_em = 'marca', 'de novo: o cadastro não muda');
SELECT pg_temp.ok((SELECT count(*) FROM combinados_comerciais WHERE cliente_id = 'CLI-914') = 2
  AND (SELECT count(*) FROM central_registro WHERE evento = 'teste_reativado') = 1, 'de novo: nada duplicado');

-- 3b) uma exclusão nova, confirmada depois, nunca é desfeita por este arquivo
UPDATE cadastro SET status = 'Teste encerrado', ativo = 'NAO' WHERE cliente_id = 'CLI-914';
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, expira_em, confirmado_em, caso, resultado)
VALUES ('CLI-914', 1, 'inventada@clinica.test', 'hash-inventado-170-b', now() + interval '1 day', now(), 'teste', 'teste_encerrado');
\ir ../../sql/206_cli914_volta.sql
SELECT pg_temp.ok((pg_temp.c('CLI-914')).status = 'Teste encerrado' AND (SELECT anulado_em IS NULL FROM conta_exclusoes WHERE link_hash = 'hash-inventado-170-b'),
  'a exclusão nova fica valendo');

-- 4) a CLI-904 não é tocada
SELECT pg_temp.ok((SELECT to_jsonb(c) FROM cadastro c WHERE cliente_id = 'CLI-904') = (SELECT to_jsonb(a) FROM antes_904 a), 'a CLI-904 fica igual');

ROLLBACK;
