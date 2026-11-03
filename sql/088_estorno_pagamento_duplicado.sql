-- sql/088: pente fino da camada 2 (o banco). O estorno de um pagamento da consulta que foi paga duas vezes pelo Asaas da
-- clínica (DEC-092; "duplicado" do sql/053, F-07).
-- O que é: a rx_pagamento_asaas_confirmar de novo (copiada do sql/053, a versão em vigor), com uma mudança só: no estorno,
-- a consulta continua paga se outro link dela estiver "pago" OU "duplicado" (antes, só "pago"). O caso: o paciente pagou
-- dois links da mesma consulta; o primeiro marcou a consulta como paga e o segundo ficou "duplicado". O 32 avisa para a
-- clínica devolver um deles pelo Asaas dela, sem dizer qual. Se ela devolvia o PRIMEIRO, a consulta era desmarcada,
-- mesmo com o segundo pagamento valendo, e a rotina de 15 minutos criava um link novo para o lembrete (o paciente podia
-- pagar uma terceira vez). Agora a consulta só fica sem pagamento quando nenhum pagamento dela continua valendo.
-- Quem usa: workflow 32 (nó "Marcar consulta paga"). Teste: scripts/cenarios/32_estorno_duplicado_teste.sql.
-- Pode rodar de novo: só CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- rx_pagamento_asaas_confirmar copiada do sql/053. Mudança (sql/088): no estorno, o "duplicado" também conta como pago.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_confirmar(p_cliente text, p_pc_id bigint, p_pagamento jsonb)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE pc record; v_status text := COALESCE(p_pagamento ->> 'status', ''); v_valor numeric; v_pago boolean;
BEGIN
  SELECT * INTO pc FROM pagamentos_consulta WHERE id = p_pc_id AND cliente_id = p_cliente FOR UPDATE;
  IF NOT FOUND OR COALESCE(p_pagamento ->> 'paymentLink', '') <> pc.link_id OR COALESCE(p_pagamento ->> 'id', '') !~ '^pay_[A-Za-z0-9]{1,64}$' THEN
    RETURN jsonb_build_object('ok', false, 'acao', 'nao_confere');
  END IF;
  v_valor := CASE WHEN COALESCE(p_pagamento ->> 'value', '') ~ '^\d{1,7}(\.\d{1,2})?$' THEN (p_pagamento ->> 'value')::numeric END;
  IF v_status IN ('RECEIVED', 'CONFIRMED', 'RECEIVED_IN_CASH') THEN
    IF v_valor IS NULL OR v_valor < pc.valor THEN
      UPDATE pagamentos_consulta SET situacao = 'valor_diferente', cobranca_id = p_pagamento ->> 'id', valor_pago = v_valor WHERE id = pc.id;
      RETURN jsonb_build_object('ok', true, 'acao', 'valor_diferente');
    END IF;
    -- sql/053 (F-07): a consulta já foi paga por outro link: este pagamento é "duplicado" (o 32 avisa) e não muda a consulta.
    IF EXISTS (SELECT 1 FROM pagamentos_consulta o WHERE o.cliente_id = p_cliente AND o.agendamento_id = pc.agendamento_id
               AND o.id <> pc.id AND o.situacao = 'pago') THEN
      UPDATE pagamentos_consulta SET situacao = 'duplicado', cobranca_id = p_pagamento ->> 'id', valor_pago = v_valor,
                                     pago_em = COALESCE(pago_em, now()) WHERE id = pc.id;
      RETURN jsonb_build_object('ok', true, 'acao', 'duplicado');
    END IF;
    UPDATE pagamentos_consulta SET situacao = 'pago', cobranca_id = p_pagamento ->> 'id', valor_pago = v_valor,
                                   pago_em = COALESCE(pago_em, now()) WHERE id = pc.id;
    PERFORM rx_agenda_pago(p_cliente, pc.agendamento_id, true, 'asaas');
    RETURN jsonb_build_object('ok', true, 'acao', 'pago');
  ELSIF v_status = 'REFUNDED' THEN
    UPDATE pagamentos_consulta SET situacao = 'estornado' WHERE id = pc.id;
    SELECT (pago_origem = 'asaas') INTO v_pago FROM agendamentos WHERE cliente_id = p_cliente AND id = pc.agendamento_id;
    -- sql/053 (F-07): só desmarca se nenhum outro link da consulta continua pago.
    -- sql/088: o "duplicado" também é um pagamento que continua valendo (a clínica pode ter devolvido o primeiro).
    IF v_pago AND NOT EXISTS (SELECT 1 FROM pagamentos_consulta o WHERE o.cliente_id = p_cliente AND o.agendamento_id = pc.agendamento_id
                                  AND o.id <> pc.id AND o.situacao IN ('pago', 'duplicado')) THEN PERFORM rx_agenda_pago(p_cliente, pc.agendamento_id, false, 'asaas'); END IF;
    RETURN jsonb_build_object('ok', true, 'acao', 'estornado');
  END IF;
  RETURN jsonb_build_object('ok', true, 'acao', 'ignorado');
END $$;

COMMENT ON FUNCTION rx_pagamento_asaas_confirmar(text, bigint, jsonb) IS 'Aviso do Asaas da clínica, depois de reler o pagamento (workflow 32): pago, valor diferente, duplicado ou estorno. O estorno só desmarca a consulta quando nenhum outro link dela continua pago ou duplicado (sql/038, sql/053, sql/088).';
