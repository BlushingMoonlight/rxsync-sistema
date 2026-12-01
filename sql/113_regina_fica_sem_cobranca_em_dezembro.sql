-- sql/113: a Dra. Regina Biasoli (CLI-904) fica: 30 dias sem cobrança e não cancela mais (DEC-227).
-- O que é: em 01/12/2026 ela aceitou a proposta para ficar. O plano não muda (Essencial mensal, Pix combinado fora do
--   Asaas, DEC-223). A mensalidade de 15/12/2026 não é cobrada; a próxima é em 15/01/2027, e o vencimento continua todo
--   dia 15. Este arquivo faz, pelos mesmos caminhos da Central:
--   1) o cancelamento agendado (cancelar_em), se houver, é desfeito, como o "Desfazer o cancelamento" da ficha (o 31 não
--      encerra mais a assinatura dela); o registro da Central guarda o antes e o depois;
--   2) uma linha nos combinados comerciais (tipo retencao), com o que foi combinado;
--   3) no Asaas, pela fila que a Central usa (o 31 executa em até 15 minutos): as cobranças em aberto da foto com
--      vencimento até 14/01/2027 são canceladas (a de 15/12, se já existir) e a próxima cobrança da assinatura passa para
--      15/01/2027 ("Data da próxima cobrança"); depois, uma foto nova do Asaas;
--   4) um aviso em Financeiro na Central com o resumo.
--   A clínica não recebe e-mail por este arquivo: o combinado foi feito com ela pelo Jean.
-- Quem usa: a Central (ficha da clínica: Cobrança e Combinados) e o workflow 31 (a fila do Asaas e o cancelamento).
-- Pode rodar de novo: a linha dos combinados é a marca do que já foi feito; se ela existir, nada mais acontece. Se a
--   CLI-904 não existir (o banco de teste), nada muda; se ela já saiu (Cancelado, Excluir agora ou Dados apagados), nada
--   muda e a Central ganha um aviso em Financeiro.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $$
DECLARE c cadastro; v_cob jsonb; v_peds int := 0; v_cancelava text; v_motivo text := 'Proposta para ficar aceita em 01/12/2026 (sql/113, DEC-227)';
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = 'CLI-904' ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RETURN; END IF;   -- banco de teste: a clínica não existe
  IF EXISTS (SELECT 1 FROM combinados_comerciais WHERE cliente_id = c.cliente_id AND tipo = 'retencao' AND detalhe ->> 'aceite' = '2026-12-01') THEN
    RETURN;   -- já feito
  END IF;
  IF btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Excluir agora', 'Dados apagados') THEN
    PERFORM rx_central_aviso_gravar('financeiro', 'regina_sql113', c.cliente_id,
      'O sql/113 não registrou a proposta aceita pela CLI-904: a clínica está como ' || btrim(c.status) || '. Peça a correção num PR.');
    RETURN;
  END IF;

  -- 1) o cancelamento agendado sai (como o "Desfazer o cancelamento" da Central)
  v_cancelava := btrim(COALESCE(c.cancelar_em, ''));
  IF v_cancelava <> '' THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', '',
      'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')));
    PERFORM rx_central_registrar('cancelamento_desfazer', jsonb_build_object('cliente_id', c.cliente_id,
      'antes', jsonb_build_object('cancelar_em', v_cancelava), 'depois', jsonb_build_object('cancelar_em', ''), 'motivo', v_motivo), '', 'sql/113', NULL);
  END IF;

  -- 2) o combinado
  INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado)
  VALUES (c.cliente_id, 'retencao',
    jsonb_build_object('aceite', '2026-12-01', 'sem_cobranca', '2026-12-15', 'proximo_vencimento', '2027-01-15',
                       'plano', btrim(COALESCE(c.plano, '')), 'cancelamento_desfeito', v_cancelava),
    v_motivo,
    'A clínica fica e não cancela mais. A mensalidade de 15/12/2026 não é cobrada (30 dias sem cobrança); a próxima é em '
    || '15/01/2027 e o vencimento continua todo dia 15. O plano não muda.');

  -- 3) o Asaas, pela fila da Central
  FOR v_cob IN SELECT x FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x
                WHERE f.cliente_id = c.cliente_id AND x ->> 'status' IN ('PENDING', 'OVERDUE') AND rx_asaas_id_ok(x ->> 'id')
                  AND COALESCE(rx_central_dia(x ->> 'vencimento'), rx_central_dia(x ->> 'dueDate')) <= DATE '2027-01-14' LOOP
    PERFORM rx_asaas_pedido_criar(c.cliente_id, 'cancelar_cobranca', 'DELETE', '/payments/' || (v_cob ->> 'id'), '{}', '{}', v_motivo, NULL);
    v_peds := v_peds + 1;
  END LOOP;
  IF rx_asaas_id_ok(c.asaas_assinatura_id) THEN
    PERFORM rx_asaas_pedido_criar(c.cliente_id, 'proxima_cobranca', 'POST', '/subscriptions/' || btrim(c.asaas_assinatura_id),
      jsonb_build_object('nextDueDate', '2027-01-15'), '{}', v_motivo, NULL);
    v_peds := v_peds + 1;
  END IF;
  IF v_peds > 0 AND rx_asaas_id_ok(c.asaas_cliente_id) THEN
    PERFORM rx_asaas_pedido_criar(c.cliente_id, 'foto', 'GET', '/payments?customer=' || btrim(c.asaas_cliente_id) || '&limit=20', '{}', '{}', 'atualizar a foto', NULL);
  END IF;
  PERFORM rx_central_registrar('combinado_retencao', jsonb_build_object('cliente_id', c.cliente_id, 'pedidos_asaas', v_peds,
    'proximo_vencimento', '2027-01-15', 'motivo', v_motivo), '', 'sql/113', NULL);

  -- 4) o aviso na Central
  PERFORM rx_central_aviso_gravar('financeiro', 'regina_fica', c.cliente_id,
    '🤝 ' || rx_central_nome(c) || ' (' || c.cliente_id || ') fica: a proposta foi aceita em 01/12/2026. Sem cobrança em 15/12/2026; '
    || 'a próxima mensalidade é em 15/01/2027 (todo dia 15, Pix combinado). O plano não muda.'
    || CASE WHEN v_cancelava <> '' THEN ' O cancelamento agendado (' || v_cancelava || ') foi desfeito.' ELSE '' END
    || CASE WHEN v_peds > 0 THEN ' ' || v_peds || ' pedido(s) ao Asaas na fila (Pedidos ao Asaas, na ficha).'
            ELSE ' Nada a mudar no Asaas: sem assinatura nem cobrança em aberto na foto (confira a ficha).' END);
END $$;
