SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/206 · A CLI-914 volta: 30 dias de teste grátis a contar de hoje e a Implantação completa dispensada (DEC-389).
-- O que é: em 09/12/2026, às 13h14, a própria clínica confirmou "Cancelar e excluir a conta" pelo link do e-mail (caso
--   teste da rx_conta_exclusao_confirmar, sql/110): o status virou "Teste encerrado", o ativo NAO, o trial_fim o dia da
--   confirmação, e a fila do Asaas (o 31) apagou a assinatura do sandbox, com as duas cobranças dela. Depois, o sql/205
--   (DEC-388, o Asaas na produção) tirou dela os números do sandbox e a deixou como a clínica de teste da cobrança, que o
--   30 não cobra na produção. Os dados seriam apagados
--   pelo 25 a partir de 25/12/2026 (o teste encerrado há mais de 15 dias). O Jean decidiu que ela volta. Este arquivo:
--   1) confere que tudo o que a exclusão mandou apagar no Asaas foi mesmo apagado (o pedido DELETE da assinatura e, se
--      havia, o da taxa, na central_pedidos_asaas, com o status "feito"), quando o cadastro ainda tem o id. Se faltar
--      algum, nada muda e a Central ganha um aviso em Financeiro: apagar o id de uma cobrança ainda viva a deixaria solta
--      no Asaas. Depois do sql/205, o cadastro já não tem os ids do sandbox, e esta conferência não tem o que olhar;
--   2) devolve a clínica ao teste, no ar, como uma conta em teste que ainda não pediu para pagar: status Ativo, ativo
--      SIM, trial_fim = hoje + 30 (hoje no horário de Brasília, o dia em que o 00 aplica este arquivo) e, sem nenhum
--      número do Asaas, o asaas_cliente_id, o asaas_assinatura_id, o asaas_valor, o asaas_link, o asaas_cobranca_em, o
--      asaas_taxa_id, o asaas_taxa_em, o trial_aviso e o expurgo_aviso vazios: na produção, o 30 cria o cliente e a
--      assinatura novos. Se ela é a clínica de teste da cobrança (o sql/205), a cobranca_teste_cliente fica vazia, para o
--      30 voltar a lê-la. O plano, o data_golive, a caixa e a instância não mudam: ela não vai ao ar de novo;
--   3) a Implantação completa dispensada, como o "Isentar a implantação" da Central: valor_setup = 0 (o 30 nunca cria a
--      taxa de quem tem valor_setup 0), com a linha isencao_implantacao nos combinados comerciais;
--   4) os 30 dias nos combinados comerciais (tipo extensao_teste, como o "Estender o teste" da Central, com os dias, o
--      fim de antes e o de depois), o que também esgota os 30 dias a mais que a Central pode dar;
--   5) a exclusão confirmada é anulada (conta_exclusoes.anulado_em), para o registro dizer que ela não vale mais. Quem
--      apagaria os dados é o 25, pelo cadastro (o "Teste encerrado" mais 15 dias): com a clínica Ativa, ele não apaga;
--   6) o registro da Central (teste_reativado), com o antes e o depois (só marcas, nunca os ids do Asaas), e um aviso em
--      Clientes.
--   A clínica não recebe e-mail por este arquivo: o combinado foi feito com ela pelo Jean. Nada vai ao Asaas agora: a
--   assinatura nova nasce como em todo teste, pelo 30 (o cliente e a assinatura novos, na produção), depois do aviso de
--   2 dias antes do fim (o 25) ou se a clínica pedir para pagar pelo painel.
-- Quem usa: este arquivo (uma vez) e o teste 25_cli914_volta_sql206_teste.sql; depois, os workflows 25, 30 e 31 e o
--   painel (24) leem o cadastro como de qualquer conta em teste.
-- Pode rodar de novo: sim. Só age uma vez (o registro teste_reativado do sql/206 é a marca) e só na CLI-914 que ainda está
--   "Teste encerrado", em teste, com a exclusão confirmada e não anulada; depois disso, nada muda, nem diante de uma
--   exclusão nova. Se a clínica não existir (o banco de teste), nada muda.
-- =====================================================================================================================

DO $$
DECLARE
  c cadastro; e conta_exclusoes;
  v_hoje date := rx_central_hoje();
  v_fim date := rx_central_hoje() + 30;
  v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
  v_motivo constant text := 'A clínica volta depois da exclusão de 09/12/2026, decisão do Jean (sql/206, DEC-389)';
  v_falta text := '';
  v_antes jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = 'CLI-914' ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RETURN; END IF;   -- banco de teste: a clínica não existe
  -- Uma vez só: depois de devolvida, uma exclusão nova (confirmada pela clínica no futuro) nunca é desfeita por este arquivo.
  IF EXISTS (SELECT 1 FROM central_registro WHERE evento = 'teste_reativado' AND detalhe ->> 'cliente_id' = c.cliente_id
             AND navegador = 'sql/206') THEN
    RETURN;
  END IF;
  SELECT * INTO e FROM conta_exclusoes WHERE cliente_id = c.cliente_id AND confirmado_em IS NOT NULL AND anulado_em IS NULL
   ORDER BY confirmado_em DESC LIMIT 1 FOR UPDATE;
  IF btrim(COALESCE(c.status, '')) <> 'Teste encerrado' OR lower(btrim(COALESCE(c.modalidade, ''))) <> 'teste' OR e.id IS NULL THEN
    IF btrim(COALESCE(c.status, '')) <> 'Ativo' OR upper(btrim(COALESCE(c.ativo, ''))) <> 'SIM' THEN
      PERFORM rx_central_aviso_gravar('financeiro', 'cli914_volta_sql206', c.cliente_id,
        'O sql/206 não devolveu a CLI-914 ao teste: ela não está mais como o teste encerrado pela exclusão (situação '
        || COALESCE(NULLIF(btrim(c.status), ''), 'vazia') || ', modalidade ' || COALESCE(NULLIF(btrim(c.modalidade), ''), 'vazia')
        || CASE WHEN e.id IS NULL THEN ', sem exclusão confirmada em aberto' ELSE '' END || '). Peça a correção num PR.');
    END IF;
    RETURN;   -- já feito, ou a situação mudou por outro caminho
  END IF;
  IF btrim(COALESCE(c.cancelar_em, '')) <> '' THEN v_falta := v_falta || ' há um cancelamento agendado (cancelar_em);'; END IF;
  -- 1) o que a exclusão mandou apagar no Asaas foi apagado?
  IF btrim(COALESCE(c.asaas_assinatura_id, '')) <> '' AND NOT EXISTS (SELECT 1 FROM central_pedidos_asaas p
       WHERE p.cliente_id = c.cliente_id AND p.metodo = 'DELETE' AND p.status = 'feito'
         AND p.caminho = '/subscriptions/' || btrim(c.asaas_assinatura_id)) THEN
    v_falta := v_falta || ' a assinatura não aparece apagada na fila do Asaas;';
  END IF;
  IF btrim(COALESCE(c.asaas_taxa_id, '')) <> '' AND NOT EXISTS (SELECT 1 FROM central_pedidos_asaas p
       WHERE p.cliente_id = c.cliente_id AND p.metodo = 'DELETE' AND p.status = 'feito'
         AND p.caminho = '/payments/' || btrim(c.asaas_taxa_id)) THEN
    v_falta := v_falta || ' a taxa da implantação não aparece apagada na fila do Asaas;';
  END IF;
  IF v_falta <> '' THEN
    PERFORM rx_central_aviso_gravar('financeiro', 'cli914_volta_sql206', c.cliente_id,
      'O sql/206 não devolveu a CLI-914 ao teste:' || rtrim(v_falta, ';') || '. Confira em Pedidos ao Asaas, na ficha, e peça a correção num PR.');
    RETURN;
  END IF;

  v_antes := jsonb_build_object('status', c.status, 'ativo', c.ativo, 'trial_fim', c.trial_fim, 'valor_setup', c.valor_setup,
    'trial_aviso', c.trial_aviso, 'asaas_cobranca_em', c.asaas_cobranca_em, 'expurgo_aviso', c.expurgo_aviso,
    'tinha_assinatura', btrim(COALESCE(c.asaas_assinatura_id, '')) <> '', 'tinha_taxa', btrim(COALESCE(c.asaas_taxa_id, '')) <> '',
    'tinha_cliente_asaas', btrim(COALESCE(c.asaas_cliente_id, '')) <> '',
    'cobranca_teste', COALESCE(rx_central_cfg('cobranca_teste_cliente'), '') = c.cliente_id);

  -- 2) e 3) de volta ao teste, no ar, sem a assinatura apagada e com a implantação dispensada
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id,
    'status', 'Ativo', 'ativo', 'SIM', 'trial_fim', v_fim::text, 'trial_aviso', '', 'expurgo_aviso', '',
    'asaas_cliente_id', '', 'asaas_assinatura_id', '', 'asaas_valor', '', 'asaas_link', '', 'asaas_cobranca_em', '', 'asaas_taxa_id', '', 'asaas_taxa_em', '',
    'valor_setup', '0', 'atualizado_em', v_agora));

  -- 2b) a clínica de teste da cobrança (o sql/205) deixa de ser ela: o 30 volta a lê-la
  UPDATE central_config SET valor = '', atualizado_em = now() WHERE chave = 'cobranca_teste_cliente' AND valor = c.cliente_id;

  -- 3) e 4) os combinados comerciais
  IF rx_central_valor(c.valor_setup) > 0 THEN
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado)
    VALUES (c.cliente_id, 'isencao_implantacao', jsonb_build_object('antes', c.valor_setup, 'sql', '206'), v_motivo,
            'A Implantação completa é dispensada: não é cobrada quando a clínica pagar o plano.');
  END IF;
  INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado)
  VALUES (c.cliente_id, 'extensao_teste', jsonb_build_object('dias', 30, 'antes', c.trial_fim, 'depois', v_fim, 'sql', '206'), v_motivo,
          'A clínica volta ao teste grátis por 30 dias a contar de ' || to_char(v_hoje, 'DD/MM/YYYY') || ', até '
          || to_char(v_fim, 'DD/MM/YYYY') || '. O plano não muda.');

  -- 5) a exclusão confirmada deixa de valer
  UPDATE conta_exclusoes SET anulado_em = now() WHERE id = e.id;

  -- 6) o registro e o aviso
  PERFORM rx_central_registrar('teste_reativado', jsonb_build_object('cliente_id', c.cliente_id, 'antes', v_antes,
    'depois', jsonb_build_object('status', 'Ativo', 'ativo', 'SIM', 'trial_fim', v_fim::text, 'valor_setup', '0'),
    'exclusao_anulada', e.id, 'motivo', v_motivo), '', 'sql/206', NULL);
  PERFORM rx_central_aviso_gravar('clientes', 'cli914_volta', c.cliente_id,
    '🤝 ' || rx_central_nome(c) || ' (' || c.cliente_id || ') voltou ao teste grátis: até ' || to_char(v_fim, 'DD/MM/YYYY')
    || ', com a assistente no ar e a Implantação completa dispensada. A exclusão confirmada em '
    || to_char(e.confirmado_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY') || ' foi anulada e os dados não são apagados.'
    || ' O cliente e a assinatura novos nascem no Asaas de produção pelo 30, depois do aviso de 2 dias antes do fim.');
END $$;
