SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/186 · APAGA DADO: a clínica de teste antiga, RX-TESTE-INTERNA, sai do banco de produção (DEC-343; o plano da
--   auditoria de 10/12/2026, docs/auditorias/2026-12-10-dados-de-teste.md, seção 3, itens 1 a 3).
-- O que é: o mesmo "Excluir" da Central para uma clínica de teste (rx_clinica_apagar_ja, sql/093, DEC-205), só para a
--   RX-TESTE-INTERNA:
--     1) agora, no banco: as linhas dela em cada tabela que a exclusão de conta apaga (agenda, pacientes, médicos, grade,
--        uso, chaves da API, avisos, perguntas frequentes da implantação, o painel, a foto do Asaas e o pedido pendente)
--        e, se ela tiver um cliente no sandbox do Asaas, o pedido de apagá-lo; o cadastro fica "Excluir agora";
--     2) na rodada das 8h10 do workflow 31 (o mesmo caminho do "Excluir" da Central): a instância dela na Evolution e as
--        caixas no Chatwoot, se existirem, e o resto do banco (apagar_dados); depois, a linha do cadastro sai
--        (rx_clinica_teste_remover, que só apaga interna = 'SIM' com "Dados apagados").
--   O critério é o do plano, nunca um chute: só o código 'RX-TESTE-INTERNA', escrito aqui, e só se ela for interna.
-- O que NÃO toca: nenhuma clínica de verdade (toda linha apagada tem cliente_id = 'RX-TESTE-INTERNA'); a RX-TESTE (a
--   clínica de teste nova, DEC-333 e DEC-337) nem a cobranca_teste_cliente; os registros de aceite (aceites_*), que a
--   exclusão de conta também guarda; as linhas de e-mail de domínio de teste fora das clínicas (item 4 do plano: o Jean
--   decide depois da consulta do dia); o código fixo 'RX-TESTE-INTERNA' nos workflows 02 e 12 (item 5, outro PR).
-- Travas: se a RX-TESTE-INTERNA não existir, já estiver excluída, não for interna ou ainda for a clínica de teste da
--   cobrança, ou se a RX-TESTE não existir, nada é apagado e fica só um aviso (WARNING) no registro da publicação, sem
--   erro, para não travar os outros arquivos (como o sql/179).
-- Só entra com: o ok do Jean (11/12/2026, 13h55) e o snapshot da Hostinger do dia (DEC-222, ADR 0008).
-- Quem usa: ninguém depois; o 31 termina o que fica fora do banco.
-- Pode rodar de novo: sim (a clínica já "Excluir agora" ou removida não é tocada de novo).
-- =====================================================================================================================

DO $$
DECLARE c cadastro; r jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = 'RX-TESTE-INTERNA' ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN
    RAISE WARNING 'sql/186: a RX-TESTE-INTERNA não está no cadastro; nada foi apagado (DEC-343).';
    RETURN;
  END IF;
  IF btrim(COALESCE(c.status, '')) IN ('Excluir agora', 'Dados apagados') THEN
    RAISE WARNING 'sql/186: a RX-TESTE-INTERNA já foi excluída (%); nada foi apagado de novo (DEC-343).', btrim(c.status);
    RETURN;
  END IF;
  IF upper(btrim(COALESCE(c.interna, ''))) <> 'SIM' THEN
    RAISE WARNING 'sql/186: a RX-TESTE-INTERNA não está marcada como interna; nada foi apagado (DEC-343).';
    RETURN;
  END IF;
  IF EXISTS (SELECT 1 FROM central_config WHERE chave = 'cobranca_teste_cliente' AND btrim(valor) = 'RX-TESTE-INTERNA') THEN
    RAISE WARNING 'sql/186: a RX-TESTE-INTERNA ainda é a clínica de teste da cobrança; nada foi apagado (DEC-343).';
    RETURN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = 'RX-TESTE' AND upper(btrim(COALESCE(interna, ''))) = 'SIM') THEN
    RAISE WARNING 'sql/186: a RX-TESTE (a clínica de teste nova) não existe; nada foi apagado (DEC-343).';
    RETURN;
  END IF;
  -- A regra da Central (sql/093): só a interna, e todas as linhas pelo código dela. Sem sessão da Central (NULL).
  r := rx_clinica_apagar_ja(c, NULL);
  RAISE NOTICE 'sql/186: RX-TESTE-INTERNA excluída (o que saiu agora: %); o 31 termina na rodada das 8h10 (DEC-343).', r;
END $$;
