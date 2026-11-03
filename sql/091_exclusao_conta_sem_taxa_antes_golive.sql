-- sql/091: pente fino da camada 4 (os textos), T-03. A mensagem do "Cancelar e excluir a conta" de quem ainda não foi ao
-- ar, passados 7 dias do aceite, dizia "A taxa de implantação não é devida antes do go-live (cláusula 11.1)". Pelos Termos
-- v8 (cláusula 11.1, DEC-182), a Implantação completa, quando contratada, é cobrada junto com a primeira mensalidade, antes
-- do go-live: a frase dizia o contrário do contrato e usava um nome fora do dicionário ("taxa de implantação"). A frase
-- sai; o resto do texto não muda (sobre o que já foi pago, a equipe fala com a clínica, como antes).
-- O que é: a rx_conta_exclusao_caso de novo (copiada do sql/053, a versão em vigor), com essa mudança só.
-- Quem usa: rx_conta_exclusao_pedir e rx_conta_exclusao_confirmar (o texto vai na tela do painel, no e-mail do pedido e
-- no e-mail da confirmação), workflow 29. Teste: scripts/cenarios/29_conta_exclusao_texto_teste.sql.
-- Pode rodar de novo: só CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- rx_conta_exclusao_caso copiada do sql/053. Mudança (sql/091): o caso "sem go-live" depois dos 7 dias não cita mais a
-- taxa de implantação.
CREATE OR REPLACE FUNCTION rx_conta_exclusao_caso(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_status text; v_aceite date; v_fim date;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('recusa', 'Conta não encontrada.'); END IF;
  v_status := btrim(COALESCE(c.status, ''));
  IF v_status IN ('Cancelado', 'Dados apagados') THEN RETURN jsonb_build_object('recusa', 'Esta conta já está encerrada.'); END IF;
  IF upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN
    RETURN jsonb_build_object('caso', 'interna', 'texto', 'Clínica interna da RXSync: a confirmação só é registrada, nada é cancelado (simulado).');
  END IF;
  IF lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' THEN
    IF v_status = 'Teste encerrado' THEN RETURN jsonb_build_object('recusa', 'O teste grátis já foi encerrado. Os dados são apagados 15 dias depois do fim do teste.'); END IF;
    IF v_status = 'Pago' THEN RETURN jsonb_build_object('recusa', 'Seu pagamento acabou de ser confirmado. Atualize a página em alguns minutos e tente de novo.'); END IF;
    RETURN jsonb_build_object('caso', 'teste', 'fim', v_hoje, 'apagar', v_hoje + 16,
      'texto', 'O teste grátis é encerrado hoje e a assistente é desligada. Nada é cobrado. Os dados ficam guardados 15 dias (cláusula 4.12) e depois são apagados.');
  END IF;
  -- sql/053 (N-01, N-04): quem ainda não foi ao ar decide pelo STATUS (uma linha reaproveitada podia trazer o data_golive
  -- e o cancelar_em do contrato antigo).
  IF btrim(COALESCE(c.cancelar_em, '')) <> '' AND v_status NOT IN ('Aceite registrado', 'Pago', 'Aguardando dados', 'Em implantação') THEN
    RETURN jsonb_build_object('recusa', 'O cancelamento já está agendado para ' || to_char(rx_central_dia(c.cancelar_em), 'DD/MM/YYYY') || '.');
  END IF;
  IF lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' THEN
    RETURN jsonb_build_object('caso', 'anual',
      'texto', 'Como o plano é anual, o pedido vai para a nossa equipe, que fala com você sobre as condições do encerramento antecipado (cláusula 18.4). Nada muda até combinarmos.');
  END IF;
  IF btrim(COALESCE(c.data_golive, '')) = '' OR v_status IN ('Aceite registrado', 'Pago', 'Aguardando dados', 'Em implantação') THEN
    v_aceite := rx_central_dia(c.data_aceite);
    RETURN jsonb_build_object('caso', 'sem_golive', 'fim', v_hoje, 'apagar', v_hoje + 15,
      'arrependimento', v_aceite IS NOT NULL AND v_hoje - v_aceite <= 7,
      'texto', 'A assistente ainda não foi ao ar: o contrato é encerrado hoje e não há novas cobranças. '
        || CASE WHEN v_aceite IS NOT NULL AND v_hoje - v_aceite <= 7
                THEN 'Como faz até 7 dias do aceite, o que você pagou é devolvido integralmente em até 10 dias (cláusula 4.8). '
                -- sql/091 (pente fino da camada 4, T-03): sem a frase da taxa antes do go-live, que os Termos v8 (11.1) desmentem
                ELSE 'Sobre o que já foi pago, a nossa equipe fala com você. ' END
        || 'Os dados são apagados 15 dias depois.');
  END IF;
  v_fim := v_hoje + 30;
  RETURN jsonb_build_object('caso', 'mensal', 'fim', v_fim, 'apagar', v_fim + 15,
    'texto', 'Aviso de 30 dias (cláusula 18.1): a assistente continua funcionando até ' || to_char(v_fim, 'DD/MM/YYYY')
      || '. Nesse dia, o contrato é encerrado, sem novas cobranças (as que vencerem até lá continuam devidas). Os dados são apagados 15 dias depois. '
      || 'Até ' || to_char(v_fim, 'DD/MM/YYYY') || ', dá para desistir em Conta › Plano e pagamento.');
END $$;
