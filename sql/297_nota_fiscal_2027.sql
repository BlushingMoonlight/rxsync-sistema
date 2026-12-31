SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/297 · A nota fiscal da RXSync num lugar só, com os campos de 2027 (IBS, CBS e Portal Nacional). DESLIGADA (DEC-517).
-- O que é:
--   1) nfse_config: uma linha com tudo o que a nota precisa. O que depende do contador nasce vazio (nulo). Ligar com campo faltando dá
--      erro, pela regra nfse_config_completa da própria tabela;
--   2) rx_nfse(): o que os nós "Quem cobrar" e "Entender evento" do 30 leem, já com os nomes dos campos do Asaas. Desligada, devolve só
--      {"ativo": false}, e nenhuma nota é pedida.
-- Para ligar: um SQL novo com UPDATE nfse_config SET (os campos do contador), ativo = true WHERE id = 1.
-- Quem usa: workflow 30. Apaga dado: não. Pode rodar de novo: sim (a linha que existe não muda).
-- Fontes (Asaas, lidas em 29/12/2026): docs.asaas.com/docs/adequando-sua-integração-à-reforma-tributária e
--   docs.asaas.com/reference/agendar-nota-fiscal.
-- =====================================================================================================================
-- Códigos fiscais públicos, não segredos:
-- rx_leitura: codigo_servico não é segredo
-- rx_leitura: codigo_tributacao_nacional não é segredo
-- rx_leitura: codigo_nbs não é segredo
SET client_min_messages = warning;

CREATE TABLE IF NOT EXISTS nfse_config (
  id                         smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),                                    -- uma linha só
  ativo                      boolean NOT NULL DEFAULT false,                                                   -- true = o 30 pede a nota a cada pagamento
  portal_nacional_pronto     boolean NOT NULL DEFAULT false,                                                   -- a conta do Asaas já tem o Portal Nacional configurado (acesso, série e número da DPS)
  simples_situacao           text CHECK (simples_situacao IN ('NOT_OPTANT', 'MEI', 'ME_EPP', 'PENDING')),      -- contador: a situação no Simples; igual à da conta do Asaas (simpleNationalType)
  simples_ibs_cbs            text CHECK (simples_ibs_cbs IN ('IBS_CBS_SIMPLE_NATIONAL', 'CBS_SIMPLE_NATIONAL_IBS_REGULAR', 'IBS_CBS_REGULAR')),  -- contador: IBS e CBS dentro ou fora do Simples; só em ME_EPP e PENDING; igual à da conta (simpleNationalIbsCbsTaxRegime)
  codigo_servico             text CHECK (codigo_servico ~ '^[0-9]+(\.[0-9]+)*$'),                              -- contador: o código do serviço, no formato 01.01.01 (municipalServiceCode)
  codigo_tributacao_nacional text CHECK (codigo_tributacao_nacional ~ '^[0-9]{6}$'),                           -- contador: o Código de Tributação Nacional, 6 dígitos (federalServiceTaxCode)
  codigo_nbs                 text CHECK (codigo_nbs ~ '^[0-9]+(\.[0-9]+)*$'),                                  -- contador: a Nomenclatura Brasileira de Serviços (nbsCode)
  ibs_cbs_situacao           text CHECK (ibs_cbs_situacao ~ '^[0-9]{3}$'),                                     -- contador: a situação tributária do IBS e da CBS, 3 dígitos (taxSituationCode)
  ibs_cbs_classificacao      text CHECK (ibs_cbs_classificacao ~ '^[0-9]{6}$'),                                -- contador: a classificação tributária, 6 dígitos (taxClassificationCode)
  ibs_cbs_indicador_operacao text CHECK (ibs_cbs_indicador_operacao ~ '^[0-9]{6}$'),                           -- contador: o indicador da operação, 6 dígitos (operationIndicatorCode)
  iss_retido                 boolean,                                                                          -- contador: a clínica retém o ISS? (retainIss)
  iss                        numeric CHECK (iss >= 0),                                                         -- contador: alíquota em % (0 = não se aplica)
  pis                        numeric CHECK (pis >= 0),                                                         -- contador: alíquota em %; no Simples, sempre 0
  cofins                     numeric CHECK (cofins >= 0),                                                      -- contador: alíquota em %; no Simples, sempre 0
  csll                       numeric CHECK (csll >= 0),                                                        -- contador: alíquota em %; no Simples, sempre 0
  inss                       numeric CHECK (inss >= 0),                                                        -- contador: alíquota em % (0 = não se aplica)
  ir                         numeric CHECK (ir >= 0),                                                          -- contador: alíquota em % (0 = não se aplica)
  pis_cofins_situacao        text,                                                                             -- contador: só fora do Simples (pisCofinsTaxStatus)
  nome_servico               text NOT NULL DEFAULT 'Licenciamento e suporte de software de atendimento automatizado',  -- o nome do serviço na nota (municipalServiceName)
  observacoes                text NOT NULL DEFAULT 'Serviço RXSync de atendimento automatizado.',              -- o texto livre da nota (observations)
  -- num_nulls = 0 quando nada falta. IS TRUE: comparação com nulo conta como "não".
  CONSTRAINT nfse_config_completa CHECK (NOT ativo OR ((
        portal_nacional_pronto
    AND num_nulls(simples_situacao, codigo_servico, codigo_tributacao_nacional, codigo_nbs, ibs_cbs_situacao, ibs_cbs_classificacao,
                  ibs_cbs_indicador_operacao, iss_retido, iss, pis, cofins, csll, inss, ir) = 0
    AND btrim(nome_servico) <> '' AND btrim(observacoes) <> ''
    AND CASE simples_situacao
          WHEN 'NOT_OPTANT' THEN simples_ibs_cbs IS NULL AND btrim(COALESCE(pis_cofins_situacao, '')) <> ''
          WHEN 'MEI'        THEN simples_ibs_cbs IS NULL AND pis_cofins_situacao IS NULL AND pis + cofins + csll = 0
          ELSE simples_ibs_cbs IS NOT NULL AND pis_cofins_situacao IS NULL AND pis + cofins + csll = 0 END) IS TRUE))
);
COMMENT ON TABLE nfse_config IS 'A nota fiscal da RXSync, numa linha: desligada (ativo = false) e com os campos do contador vazios. Ligar com campo faltando dá erro (sql/297, DEC-517).';
INSERT INTO nfse_config (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_nfse() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE((
    SELECT jsonb_build_object('ativo', true,
             'municipalServiceCode', codigo_servico, 'municipalServiceName', nome_servico, 'observations', observacoes,
             'taxes', jsonb_strip_nulls(jsonb_build_object(
               'nbsCode', codigo_nbs, 'federalServiceTaxCode', codigo_tributacao_nacional,
               'taxSituationCode', ibs_cbs_situacao, 'taxClassificationCode', ibs_cbs_classificacao,
               'operationIndicatorCode', ibs_cbs_indicador_operacao, 'pisCofinsTaxStatus', pis_cofins_situacao,
               'retainIss', iss_retido, 'iss', iss, 'pis', pis, 'cofins', cofins, 'csll', csll, 'inss', inss, 'ir', ir)))
      FROM nfse_config WHERE id = 1 AND ativo), '{"ativo": false}'::jsonb);
$$;
COMMENT ON FUNCTION rx_nfse() IS 'A nota fiscal como o Asaas a recebe; desligada, só {"ativo": false}. Quem usa: workflow 30, nos nós "Ler cadastros" e "Ler cadastros (pagamento)" (sql/297, DEC-517).';

SELECT rx_leitura_liberar();
