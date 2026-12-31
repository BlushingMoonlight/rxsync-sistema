-- Teste do sql/296 e do sql/297 (DEC-516 e DEC-517): a assinatura nova pela fila sai sem a oferta do Pix Automático; a nota fiscal nasce
-- desligada, não liga com campo faltando e, completa, sai com os campos de 2027. Num banco LOCAL com tudo aplicado (o banco-modelo).
-- Tudo numa transação desfeita no fim. Só dados inventados (os códigos fiscais também).
-- Uso, na raiz do repositório: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/95_pix_automatico_e_nota_sql297_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.corpo(p_metodo text, p_caminho text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v bigint := rx_asaas_pedido_criar('CLI-T', 'teste', p_metodo, p_caminho, '{"value": 299}', '{}', '', NULL);
BEGIN RETURN (SELECT corpo FROM central_pedidos_asaas WHERE id = v); END $$;
-- Tenta mudar a nfse_config; false = a regra da tabela recusou (e nada mudou).
CREATE FUNCTION pg_temp.muda(p_set text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN EXECUTE 'UPDATE nfse_config SET ' || p_set || ' WHERE id = 1'; RETURN true; EXCEPTION WHEN check_violation THEN RETURN false; END $$;

-- ===== Pix Automático (sql/296)
SELECT pg_temp.ok(pg_temp.corpo('POST', '/subscriptions') = '{"value": 299, "pixAutomaticAuthorizationMode": "DISABLED"}', 'a assinatura nova vai com a oferta desligada');
SELECT pg_temp.ok(pg_temp.corpo('POST', '/subscriptions/sub_1') = '{"value": 299}', 'mudar a assinatura não leva o campo');
SELECT pg_temp.ok(pg_temp.corpo('POST', '/payments/pay_1') = '{"value": 299}', 'mudar uma cobrança não leva o campo');

-- ===== Nota fiscal (sql/297)
SELECT pg_temp.ok((SELECT count(*) = 1 AND NOT bool_or(ativo) FROM nfse_config), 'nasce uma linha, desligada');
SELECT pg_temp.ok(rx_nfse() = '{"ativo": false}', 'desligada, o 30 só recebe ativo = false');
SELECT pg_temp.ok(NOT pg_temp.muda('ativo = true'), 'não liga vazia');
SELECT pg_temp.ok(pg_temp.muda($$portal_nacional_pronto = true, simples_situacao = 'ME_EPP', simples_ibs_cbs = 'IBS_CBS_SIMPLE_NATIONAL', codigo_servico = '99.99.99',
  codigo_tributacao_nacional = '999999', codigo_nbs = '9.9999', ibs_cbs_situacao = '999', ibs_cbs_classificacao = '999999', ibs_cbs_indicador_operacao = '999999',
  iss_retido = false, iss = 0, pis = 0, cofins = 0, csll = 0, inss = 0, ir = 0$$), 'aceita os campos, ainda desligada');
SELECT pg_temp.ok(rx_nfse() = '{"ativo": false}', 'preenchida e desligada, nada sai');
SELECT pg_temp.ok(NOT pg_temp.muda('ativo = true, ' || c || ' = NULL'), 'não liga sem ' || c)
  FROM unnest(ARRAY['simples_situacao', 'simples_ibs_cbs', 'codigo_servico', 'codigo_tributacao_nacional', 'codigo_nbs', 'ibs_cbs_situacao',
                    'ibs_cbs_classificacao', 'ibs_cbs_indicador_operacao', 'iss_retido', 'iss', 'pis', 'cofins', 'csll', 'inss', 'ir']) c;
SELECT pg_temp.ok(NOT pg_temp.muda('ativo = true, portal_nacional_pronto = false'), 'não liga sem o Portal Nacional pronto no Asaas');
SELECT pg_temp.ok(NOT pg_temp.muda('ativo = true, pis = 0.65'), 'no Simples, não liga com PIS');
SELECT pg_temp.ok(NOT pg_temp.muda($$ativo = true, simples_situacao = 'NOT_OPTANT', simples_ibs_cbs = NULL$$), 'fora do Simples, não liga sem a situação do PIS e da COFINS');
SELECT pg_temp.ok(NOT pg_temp.muda($$ativo = true, simples_situacao = 'MEI'$$), 'no MEI, o IBS e a CBS dentro ou fora do Simples não se informa');
SELECT pg_temp.ok(NOT pg_temp.muda($$codigo_tributacao_nacional = '1.01'$$), 'código fora do formato não entra nem desligada');
SELECT pg_temp.ok(pg_temp.muda('ativo = true'), 'completa, liga');
SELECT pg_temp.ok(NOT pg_temp.muda('codigo_nbs = NULL'), 'ligada, nenhum campo obrigatório volta a ficar vazio');
SELECT pg_temp.ok(rx_nfse() = '{"ativo": true, "municipalServiceCode": "99.99.99", "municipalServiceName": "Licenciamento e suporte de software de atendimento automatizado",
  "observations": "Serviço RXSync de atendimento automatizado.", "taxes": {"nbsCode": "9.9999", "federalServiceTaxCode": "999999", "taxSituationCode": "999",
  "taxClassificationCode": "999999", "operationIndicatorCode": "999999", "retainIss": false, "iss": 0, "pis": 0, "cofins": 0, "csll": 0, "inss": 0, "ir": 0}}',
  'ligada, os campos saem com os nomes do Asaas');
DELETE FROM nfse_config;
SELECT pg_temp.ok(rx_nfse() = '{"ativo": false}', 'sem a linha, desligada');
ROLLBACK;
