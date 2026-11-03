-- sql/092: "Agenda › Horários" passa a se chamar "Agenda › Ajustes da agenda" no painel (DEC-197, pedidos da Dra. Regina).
-- O que é: a rx_pagamento_equipe de novo (copiada do sql/079, a versão em vigor), só com o caminho novo na frase "O link
-- de pagamento está desligado. Ligue em Agenda › Ajustes da agenda › Receber dos pacientes." (o verificar.mjs confere os
-- caminhos da versão em vigor de cada função).
-- Quem usa: workflow 24 (o "Mandar o link" da equipe na consulta).
-- Pode rodar de novo: só CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- rx_pagamento_equipe copiada do sql/079. Mudança (sql/092): "Agenda › Horários › Receber dos pacientes" →
-- "Agenda › Ajustes da agenda › Receber dos pacientes".
CREATE OR REPLACE FUNCTION rx_pagamento_equipe(p_cliente text, p_agendamento bigint, p_reservar boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE c record; a record; d jsonb; v_tel text;
BEGIN
  SELECT x.func_pagamento_link, x.fuso_horario, x.pagamento_texto,
         COALESCE(NULLIF(btrim(x.inbox_id_whatsapp), ''), NULLIF(btrim(x.inbox_id), '')) AS inbox_id INTO c
  FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  IF upper(btrim(COALESCE(c.func_pagamento_link, ''))) <> 'SIM' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'O link de pagamento está desligado. Ligue em Agenda › Ajustes da agenda › Receber dos pacientes.');
  END IF;
  SELECT g.id, g.status, g.servico, g.pago_em, g.inicio, g.pagamento_link_enviado_em, g.conversa_id, g.conta_id,
         g.telefone_paciente INTO a
  FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Consulta não encontrada.'); END IF;
  IF COALESCE(a.servico, '') = 'BLOQUEIO' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Horário bloqueado não tem link de pagamento.'); END IF;
  IF a.status <> 'confirmado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'A consulta está cancelada: o link não foi enviado.'); END IF;
  IF a.pago_em IS NOT NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta consulta já está paga.'); END IF;
  IF a.pagamento_link_enviado_em IS NOT NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O link desta consulta já foi enviado.'); END IF;
  IF a.inicio <= now() THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'A consulta já começou: o link não foi enviado.'); END IF;
  v_tel := regexp_replace(COALESCE(a.telefone_paciente, ''), '\D', '', 'g');
  IF a.conversa_id IS NULL AND rx_tel_chave(v_tel) IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'A consulta não tem um telefone válido do paciente: o link não foi enviado.');
  END IF;
  d := rx_pagamento_dados(p_cliente, p_agendamento, false);
  IF d IS NULL OR (d ->> 'modo' = 'fixo' AND d ->> 'link' IS NULL) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta consulta não tem link de pagamento: o médico está como "paga no consultório" ou não há link cadastrado.');
  END IF;
  IF p_reservar THEN
    UPDATE agendamentos SET pagamento_link_reservado_em = now()
    WHERE cliente_id = p_cliente AND id = p_agendamento AND pagamento_link_enviado_em IS NULL
      AND (pagamento_link_reservado_em IS NULL OR pagamento_link_reservado_em < now() - interval '2 minutes');
    IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O link desta consulta já está sendo enviado.'); END IF;
  END IF;
  RETURN jsonb_build_object('ok', true, 'id', a.id, 'inicio', a.inicio, 'modo', d ->> 'modo', 'link', d ->> 'link',
    'valor', (d ->> 'valor')::numeric,
    'texto', rx_pagamento_mensagem(a.inicio, c.fuso_horario, d ->> 'link', CASE WHEN d ->> 'modo' = 'asaas' THEN (d ->> 'valor')::numeric END, c.pagamento_texto),
    'conversa_id', a.conversa_id, 'conta_id', COALESCE(a.conta_id, 1), 'inbox_id', c.inbox_id,
    'telefone_full', v_tel, 'telefone_busca', right(v_tel, 8));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_pagamento_equipe: %', SQLERRM;
  RETURN jsonb_build_object('ok', false, 'mensagem', 'Não deu para preparar o link agora. Tente de novo em instantes.');
END $$;

