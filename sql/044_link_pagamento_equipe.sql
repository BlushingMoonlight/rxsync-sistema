-- RXSync: link de pagamento para a consulta marcada pela equipe (DEC-099).
-- O que é:
--   1) rx_pagamento_equipe: decide, no banco, se a consulta marcada pelo painel ou pelo assistente do dono pode receber
--      o link agora e devolve o que o workflow 24 precisa para mandar: o link (o do tipo ou o geral, ou o do Asaas da
--      clínica, pela mesma rx_pagamento_dados do workflow 10, sql/038), o texto fixo já montado (o mesmo do workflow 10:
--      dia, hora, link, o valor só no Asaas e a frase da clínica, pagamento_texto) e onde mandar (a conversa que a
--      consulta já tem ou, sem ela, o telefone para procurar o contato no Chatwoot, como o lembrete do workflow 11);
--      quando não pode, devolve o motivo em palavras simples para a tela;
--   2) trava contra envio duplo: antes de devolver ok, a rx_pagamento_equipe RESERVA o envio num UPDATE só
--      (pagamento_link_reservado_em, coluna nova), e só consegue se o link não foi enviado e não há reserva, ou se a
--      reserva tem mais de 2 minutos (pedido que caiu no meio). O segundo pedido recebe "já está sendo enviado";
--   3) rx_pagamento_equipe_marcar: depois do envio, marca pagamento_link_enviado_em SÓ se o Chatwoot aceitou a mensagem,
--      guarda a conversa achada pelo telefone (como o 11) e conta 1 mensagem enviada na franquia (como o 10). Se o
--      WhatsApp não aceitou, limpa a reserva (dá para tentar de novo na hora).
--   O envio é sempre pedido por alguém da equipe: a opção "Enviar link de pagamento ao paciente" da nova consulta
--   (desmarcada por padrão), o botão "Enviar link agora" da consulta ou o "sim" do dono ao assistente. A importação da
--   agenda (sql/039) continua sem envio na hora.
-- Quem usa: workflow 24 (agenda_criar com enviar_link e agenda_pagamento_enviar; o 13 chega pelo 24).
-- Pode rodar de novo sem problema: só ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE FUNCTION; não muda dado que já existe.
SET client_min_messages = warning;

ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pagamento_link_reservado_em timestamptz; -- quando um pedido da equipe reservou o envio do link (trava contra envio duplo); vazio = sem envio em andamento

-- Texto fixo da mensagem do link (o mesmo do nó "Montar mensagem de pagamento" do workflow 10). NULL sem link https.
CREATE OR REPLACE FUNCTION rx_pagamento_mensagem(p_inicio timestamptz, p_fuso text, p_link text, p_valor numeric, p_frase text)
RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE v_fuso text; v_local timestamp; v_valor text := ''; v_frase text;
BEGIN
  IF p_inicio IS NULL OR COALESCE(p_link, '') !~ '^https://\S+$' THEN RETURN NULL; END IF;
  v_fuso := CASE WHEN btrim(COALESCE(p_fuso, '')) IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha')
                 THEN btrim(p_fuso) ELSE 'America/Sao_Paulo' END;
  v_local := p_inicio AT TIME ZONE v_fuso;
  IF p_valor > 0 THEN
    v_valor := E'\nValor: R$ ' || translate(to_char(p_valor, 'FM999,999,990.00'), ',.', '.,');
  END IF;
  v_frase := left(btrim(regexp_replace(COALESCE(p_frase, ''), '\s+', ' ', 'g')), 300);
  RETURN '💳 Pagamento da sua consulta de '
    || (ARRAY['domingo', 'segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado'])[EXTRACT(DOW FROM v_local)::int + 1]
    || ', ' || to_char(v_local, 'DD/MM') || ', às ' || to_char(v_local, 'HH24:MI') || E':\n' || p_link || v_valor
    || CASE WHEN v_frase <> '' THEN E'\n\n' || v_frase ELSE '' END;
END $$;

-- Pode mandar o link desta consulta agora? {ok: false, mensagem} ou {ok: true, id, modo, link, valor, texto,
-- conversa_id, conta_id, inbox_id, telefone_full, telefone_busca}. Com p_reservar (o padrão), só devolve ok depois de
-- reservar o envio (trava contra envio duplo). Modo 'asaas' com link vazio = o workflow 24 pede o link ao 32 e chama de
-- novo com p_reservar = false, porque a reserva já é dele (aí o texto vem pronto). Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_pagamento_equipe(p_cliente text, p_agendamento bigint, p_reservar boolean DEFAULT true)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c record; a record; d jsonb; v_tel text;
BEGIN
  SELECT x.func_pagamento_link, x.fuso_horario, x.pagamento_texto,
         COALESCE(NULLIF(btrim(x.inbox_id_whatsapp), ''), NULLIF(btrim(x.inbox_id), '')) AS inbox_id INTO c
  FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  IF upper(btrim(COALESCE(c.func_pagamento_link, ''))) <> 'SIM' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'O link de pagamento está desligado. Ligue em Agenda › Horários › Pagamento.');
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

-- Depois do envio: só marca o que saiu (o Chatwoot devolveu a mensagem com id). Guarda a conversa achada pelo telefone
-- (como o lembrete do 11) e conta 1 mensagem enviada na franquia (como o 10). Não aceito: limpa a reserva, para dar
-- para tentar de novo na hora. Devolve {enviado, mensagem} para a tela.
CREATE OR REPLACE FUNCTION rx_pagamento_equipe_marcar(p_cliente text, p_agendamento bigint, p_aceito boolean,
  p_conversa bigint, p_conta bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  IF NOT COALESCE(p_aceito, false) THEN
    UPDATE agendamentos SET pagamento_link_reservado_em = NULL
    WHERE cliente_id = p_cliente AND id = p_agendamento AND pagamento_link_enviado_em IS NULL;
    RETURN jsonb_build_object('enviado', false, 'mensagem', 'O WhatsApp não aceitou a mensagem agora. Tente "Enviar link agora" na consulta daqui a pouco.');
  END IF;
  UPDATE agendamentos SET pagamento_link_enviado_em = now(), pagamento_link_reservado_em = NULL,
         conversa_id = COALESCE(conversa_id, p_conversa), conta_id = COALESCE(conta_id, p_conta, 1)
  WHERE cliente_id = p_cliente AND id = p_agendamento AND pagamento_link_enviado_em IS NULL;
  IF FOUND THEN
    INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas)
    VALUES (p_cliente, (now() AT TIME ZONE 'America/Sao_Paulo')::date, 0, 1)
    ON CONFLICT (cliente_id, dia) DO UPDATE SET enviadas = uso_mensagens.enviadas + 1, atualizado_em = now();
  END IF;
  RETURN jsonb_build_object('enviado', true, 'mensagem', 'Link de pagamento enviado ao paciente pelo WhatsApp.');
END $$;
