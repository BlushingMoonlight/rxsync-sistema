-- sql/205: o Asaas da RXSync sai do sandbox e passa à produção (DEC-388, #66; cumpre a DEC-185).
-- O que é: o SQL da troca, num arquivo só, que entra no Merge junto com a chave de produção colada pelo Jean na
--   credencial "Asaas Sandbox" do n8n (a chave e o endereço precisam bater). Faz, nesta ordem:
--   1) a central_config.asaas_ambiente passa a 'producao': os 6 nós que falam com o Asaas da RXSync (24, 25, 30 ×2,
--      31 ×2) passam ao endereço de produção pela rx_asaas_api() (sql/062);
--   2) a fila do Asaas: um pedido pendente ou "enviando" criado no sandbox falharia na produção; ele vira "falhou", com a
--      resposta "sandbox: não enviado na troca (sql/205)", e entra na conta do aviso;
--   3) as clínicas de teste (interna = SIM) e a clínica de teste da cobrança (cobranca_teste_cliente) ficam sem os
--      números do sandbox (as colunas asaas_* abaixo) e sem a foto do Asaas; a de teste da cobrança passa a interna, e a
--      cobranca_teste_cliente fica vazia (o passo 4b a passa à CLI-914). Essas clínicas não existem na produção e o 30 não cobra interna;
--   4) a clínica CLI-904 ( Pix combinado, DEC-223 e DEC-227) fica sem os números do sandbox e sem a foto,
--      com cobranca_inicio = 2027-01-15 (a próxima mensalidade, DEC-227): o 30 cria o cliente e a assinatura na produção
--      com essa data, sem avisos do Asaas (pagamento_fora_asaas). As marcas do Pix (pagamento_fora_asaas,
--      asaas_sem_avisos), implantacao_paga_em e asaas_ultimo_pagamento (a receita mensal, DEC-188) não mudam. Se ela já
--      saiu (Cancelado, Excluir agora ou Dados apagados), nada muda nela;
--   4b) a CLI-914 (o teste encerrado pela exclusão de 09/12/2026, DEC-388) fica sem os números do sandbox (o cliente, a
--      assinatura, a taxa e a marca dela, o link e a marca da cobrança) e sem a foto, e passa a ser a clínica de teste da
--      cobrança (cobranca_teste_cliente): na produção, o 30 nunca a cobra (sql/084), e sem isso ele criaria o cliente e a
--      assinatura do teste encerrado e mandaria a cobrança a ela. Nenhuma mensagem vai a ela; o resto do cadastro (a
--      situação, a modalidade, o plano, a marca interna, o asaas_valor e o último pagamento) não muda. Se os dados dela já
--      foram apagados, ou ela não existe (o banco de teste), nada muda;
--   5) um aviso em Financeiro na Central com o resumo (só se algo mudou além da chave) e, se sobrar clínica de verdade com número do sandbox (quantas,
--      sem nome; nada apagado nelas, DEC-185), o pedido para o Jean conferir cada uma na Central.
-- Colunas limpas (os números do sandbox): asaas_cliente_id, asaas_assinatura_id, asaas_taxa_id, asaas_link, asaas_valor,
--   asaas_cobranca_em, asaas_taxa_em e asaas_cancelar_falta; e, nas de teste, também asaas_ultimo_pagamento.
-- Quem usa: os workflows 24, 25, 30 e 31 (rx_asaas_api) e a Central (a etiqueta "Asaas no sandbox" some de Hoje e de
--   Financeiro; "Usar como clínica de teste da cobrança" só aparece no sandbox).
-- Pode rodar de novo: se a asaas_ambiente já for 'producao', nada acontece (os números novos, da produção, nunca são
--   apagados por este arquivo). Num banco de teste sem as clínicas e com a fila vazia, só a chave muda (sem aviso).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $$
DECLARE
  v_teste text := btrim(COALESCE(rx_central_cfg('cobranca_teste_cliente'), ''));
  v_fila int := 0; v_testes int := 0; v_904 text := ''; v_914 text := ''; v_sobra int := 0; v_texto text;
BEGIN
  IF btrim(COALESCE(rx_central_cfg('asaas_ambiente'), '')) = 'producao' THEN
    RETURN;   -- já feito: nunca apaga número da produção
  END IF;

  -- 1) a chave
  UPDATE central_config SET valor = 'producao', atualizado_em = now() WHERE chave = 'asaas_ambiente';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'sql/205: a chave asaas_ambiente não existe na central_config (sql/027); nada foi mudado';
  END IF;

  -- 2) a fila do sandbox não vai à produção
  UPDATE central_pedidos_asaas SET status = 'falhou', feito_em = now(), resposta = 'sandbox: não enviado na troca (sql/205)'
   WHERE status IN ('pendente', 'enviando');
  GET DIAGNOSTICS v_fila = ROW_COUNT;

  -- 3) as clínicas de teste e a de teste da cobrança
  UPDATE cadastro SET asaas_cliente_id = '', asaas_assinatura_id = '', asaas_taxa_id = '', asaas_link = '', asaas_valor = '',
         asaas_cobranca_em = '', asaas_taxa_em = '', asaas_cancelar_falta = '', asaas_ultimo_pagamento = '', interna = 'SIM',
         atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
   WHERE (upper(btrim(COALESCE(interna, ''))) = 'SIM' OR (v_teste <> '' AND v_teste <> 'CLI-914' AND cliente_id = v_teste))
     AND (btrim(asaas_cliente_id || asaas_assinatura_id || asaas_taxa_id || asaas_link || asaas_valor || asaas_cobranca_em
                || asaas_taxa_em || asaas_cancelar_falta || asaas_ultimo_pagamento) <> '' OR upper(btrim(COALESCE(interna, ''))) <> 'SIM');
  GET DIAGNOSTICS v_testes = ROW_COUNT;
  DELETE FROM asaas_fotos f USING cadastro c WHERE c.cliente_id = f.cliente_id AND upper(btrim(COALESCE(c.interna, ''))) = 'SIM';
  UPDATE central_config SET valor = '', atualizado_em = now() WHERE chave = 'cobranca_teste_cliente' AND valor <> '';

  -- 4) a CLI-904 (Pix combinado): a assinatura de produção nasce em 15/01/2027, pelo 30
  UPDATE cadastro SET asaas_cliente_id = '', asaas_assinatura_id = '', asaas_taxa_id = '', asaas_link = '', asaas_valor = '',
         asaas_cobranca_em = '', asaas_taxa_em = '', asaas_cancelar_falta = '', cobranca_inicio = '2027-01-15',
         atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
   WHERE cliente_id = 'CLI-904' AND upper(btrim(COALESCE(interna, ''))) <> 'SIM'
     AND btrim(COALESCE(status, '')) NOT IN ('Cancelado', 'Excluir agora', 'Dados apagados')
  RETURNING cliente_id INTO v_904;
  IF COALESCE(v_904, '') <> '' THEN
    DELETE FROM asaas_fotos WHERE cliente_id = v_904;
    PERFORM rx_central_registrar('asaas_producao', jsonb_build_object('cliente_id', v_904, 'cobranca_inicio', '2027-01-15',
      'motivo', 'Asaas na produção (sql/205, DEC-388)'), '', 'sql/205', NULL);
  END IF;

  -- 4b) a CLI-914: sem os números do sandbox e como a clínica de teste da cobrança (o 30 não a cobra na produção)
  UPDATE cadastro SET asaas_cliente_id = '', asaas_assinatura_id = '', asaas_taxa_id = '', asaas_taxa_em = '', asaas_link = '',
         asaas_cobranca_em = '', atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
   WHERE cliente_id = 'CLI-914' AND upper(btrim(COALESCE(interna, ''))) <> 'SIM'
     AND btrim(COALESCE(status, '')) <> 'Dados apagados'
  RETURNING cliente_id INTO v_914;
  IF COALESCE(v_914, '') <> '' THEN
    DELETE FROM asaas_fotos WHERE cliente_id = v_914;
    UPDATE central_config SET valor = v_914, atualizado_em = now() WHERE chave = 'cobranca_teste_cliente';
    PERFORM rx_central_registrar('asaas_producao', jsonb_build_object('cliente_id', v_914, 'cobranca_teste_cliente', true,
      'motivo', 'Asaas na produção (sql/205, DEC-388): sem os números do sandbox e sem cobrança'), '', 'sql/205', NULL);
  END IF;

  -- 5) o que sobrou com número do sandbox (clínicas de verdade): só a conta, nada apagado (DEC-185)
  SELECT count(*) INTO v_sobra FROM cadastro
   WHERE upper(btrim(COALESCE(interna, ''))) <> 'SIM' AND btrim(COALESCE(status, '')) <> 'Dados apagados'
     AND btrim(asaas_cliente_id || asaas_assinatura_id || asaas_taxa_id) <> '';

  PERFORM rx_central_registrar('asaas_producao', jsonb_build_object('fila_sandbox', v_fila, 'testes_limpas', v_testes,
    'cli904', COALESCE(v_904, '') <> '', 'cli914', COALESCE(v_914, '') <> '', 'sobra_sandbox', v_sobra), '', 'sql/205', NULL);
  v_texto := '💳 O Asaas da RXSync passou à produção (sql/205, DEC-388).'
    || CASE WHEN v_testes > 0 THEN ' ' || v_testes || ' clínica(s) de teste sem os números do sandbox.' ELSE '' END
    || CASE WHEN COALESCE(v_904, '') <> '' THEN ' A CLI-904 (Pix combinado) ganha a assinatura de produção pelo workflow 30, com a primeira cobrança em 15/01/2027 e sem avisos do Asaas.' ELSE '' END
    || CASE WHEN COALESCE(v_914, '') <> '' THEN ' A CLI-914 (teste encerrado) foi limpa: ficou sem os números do sandbox e como a clínica de teste da cobrança, que o 30 não cobra; nenhuma mensagem foi a ela.' ELSE '' END
    || CASE WHEN v_fila > 0 THEN ' ' || v_fila || ' pedido(s) do sandbox que estavam na fila não foram enviados (ficaram como falhou).' ELSE '' END
    || CASE WHEN v_sobra > 0 THEN ' Atenção: ' || v_sobra || ' clínica(s) de verdade ainda têm número do sandbox; nada foi apagado nelas. Confira cada uma na Central e peça a correção num PR.' ELSE '' END;
  IF v_testes + v_fila + v_sobra > 0 OR COALESCE(v_904, '') <> '' OR COALESCE(v_914, '') <> '' THEN
    PERFORM rx_central_aviso_gravar('financeiro', 'asaas_producao', '', v_texto);
  END IF;
END $$;
