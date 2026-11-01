-- sql/084: o Asaas da RXSync sai do sandbox e passa para a produção (#66; #225, item 16; DEC-185).
-- O que é:
--   1) a chave asaas_ambiente da Central passa a "producao": a rx_asaas_api() (sql/062) devolve https://api.asaas.com/v3
--      e os workflows 24, 25, 30 e 31 passam a falar com a conta de produção, com a chave que o Jean colou na credencial
--      do n8n antes do Merge (parada 2 do plano, passos 1 a 4 do item 16);
--   2) as clínicas de teste (interna = SIM) e a clínica de teste da cobrança (central_config.cobranca_teste_cliente) perdem
--      os números do sandbox (cliente, assinatura, taxa, link e datas), que não existem na produção. Na próxima rodada, o
--      workflow 30 trata essas linhas como quem ainda não tem cobrança;
--   3) a clínica de teste da cobrança passa a ser interna (interna = SIM): os workflows 30 e 31 deixam as internas de fora,
--      então ela nunca recebe uma cobrança de verdade na produção. Depois, a cobranca_teste_cliente volta a vazio: na
--      produção, editar plano e cobrança de uma clínica pela ficha segue a chave tela_cliente_asaas, como para todas. Se o
--      Jean marcar de novo uma clínica de teste da cobrança, o "Ler cadastros" do 30 a deixa de fora enquanto estiver na
--      produção (revisão do #232);
--   4) se sobrar alguma clínica fora das de teste com números do sandbox, a Central ganha um aviso em Avisos › Financeiro
--      com quantas são (sem nome), para o Jean conferir uma a uma no Asaas. Nada é apagado nessas linhas.
-- A nota fiscal continua desligada (D7): ligar é o NFSE.ativo dos nós "Quem cobrar" e "Entender evento" do workflow 30,
-- com o código de serviço do contador, num commit no PR deste arquivo ou num PR depois dele.
-- Quem usa: workflows 24, 25, 30 e 31 (pela rx_asaas_api) e a Central (Financeiro mostra "produção").
-- Pode rodar de novo: o UPDATE da chave é o mesmo valor; a limpeza só mexe em quem ainda tem número do Asaas; o aviso só
-- é gravado uma vez (confere se já existe).
-- Revert: UPDATE central_config SET valor = 'sandbox' WHERE chave = 'asaas_ambiente'; e a chave do sandbox de volta na
--   credencial do n8n. Os números apagados das clínicas de teste não voltam (eram do sandbox).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) e 2) clínicas de teste sem os números do sandbox
-- Roda antes de mudar a chave, para ler a clínica de teste da cobrança.
UPDATE cadastro SET
  asaas_cliente_id = '', asaas_assinatura_id = '', asaas_taxa_id = '', asaas_link = '',
  asaas_cobranca_em = '', asaas_taxa_em = '', asaas_ultimo_pagamento = '', asaas_cancelar_falta = ''
WHERE (COALESCE(btrim(interna), '') = 'SIM' OR cliente_id = COALESCE(rx_central_cfg('cobranca_teste_cliente'), '-'))
  AND (asaas_cliente_id <> '' OR asaas_assinatura_id <> '' OR asaas_taxa_id <> '' OR asaas_link <> '');

-- ============================================================ 3) a produção
-- A clínica de teste da cobrança vira interna antes de a chave voltar a vazio (nenhuma clínica de teste é cobrada na produção).
UPDATE cadastro SET interna = 'SIM'
WHERE cliente_id = COALESCE(NULLIF(rx_central_cfg('cobranca_teste_cliente'), ''), '-') AND COALESCE(btrim(interna), '') <> 'SIM';
UPDATE central_config SET valor = 'producao', atualizado_em = now() WHERE chave = 'asaas_ambiente' AND valor <> 'producao';
UPDATE central_config SET valor = '', atualizado_em = now() WHERE chave = 'cobranca_teste_cliente' AND valor <> '';

-- ============================================================ 4) quem sobrou com números do sandbox
DO $$
DECLARE v_n int;
BEGIN
  SELECT count(*) INTO v_n FROM cadastro
   WHERE COALESCE(btrim(interna), '') <> 'SIM' AND COALESCE(btrim(status), '') <> 'Dados apagados'
     AND (asaas_cliente_id <> '' OR asaas_assinatura_id <> '' OR asaas_taxa_id <> '');
  IF v_n > 0 AND NOT EXISTS (SELECT 1 FROM central_avisos WHERE tipo = 'asaas_sandbox_sobrou') THEN
    PERFORM rx_central_aviso_gravar('financeiro', 'asaas_sandbox_sobrou', '',
      'O Asaas passou para a produção. ' || v_n || CASE WHEN v_n = 1 THEN ' clínica ainda tem' ELSE ' clínicas ainda têm' END
      || ' número de cobrança do sandbox, que não existe na produção. Confira a ficha de cada uma em Clientes antes'
      || ' da próxima cobrança; nada foi apagado.');
  END IF;
END $$;
