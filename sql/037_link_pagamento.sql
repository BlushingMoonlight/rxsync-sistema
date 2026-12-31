-- RXSync: link de pagamento da consulta, marcação de "paga" e filtro de não pagas (DEC-091; pacote "pagamento,
--   agenda e exclusão", PR 1).
-- O que é:
--   1) um botão novo no cadastro ("Mandar o link de pagamento", entra DESLIGADO, vale para TODOS os planos), o link
--      geral da clínica, uma frase opcional que vai junto e o botão "mandar também no lembrete" (também desligado);
--   2) um link por tipo de consulta (só vale no modo médicos, que já depende da rx_recursos e do Reservio desligado:
--      rx_modo_medicos, sql/029) e, por médico, a função 'paga_consultorio' em funcoes_medico (sem linha = desligada =
--      o link é mandado);
--   3) na consulta: quando foi marcada como paga e por quem, de qual consulta remarcada herdou o pagamento e quando a
--      IA mandou o link;
--   4) as funções que decidem o link (rx_pagamento_link), marcam e desmarcam o pagamento (rx_agenda_pago), herdam o
--      pagamento na remarcação feita pela IA (rx_pagamento_herdar) e escolhem as consultas que recebem o link depois de
--      a IA marcar (rx_pagamento_a_enviar).
--   Nada cancela sozinho: "paga" é só um registro da clínica. A RXSync não confere o pagamento feito por esse link.
--   Nenhuma regra olha o nome do plano (DEC-063): o link geral vale para todos; o do tipo e o do médico, só no modo
--   médicos.
-- Quem usa: workflow 10 (rx_pagamento_a_enviar depois de a IA responder; marca o envio), workflow 11 (rx_pagamento_link
--   no lembrete, se a clínica ligar) e workflow 24 (painel: rx_agenda_pago, campos novos, filtro de não pagas).
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE ... IF NOT EXISTS / CREATE OR REPLACE FUNCTION; não apaga
--   nada nem muda dado que já existe.
SET client_min_messages = warning;

-- 1) Cadastro (texto, como as outras colunas; função nova entra desligada: DEFAULT '').
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_pagamento_link   text NOT NULL DEFAULT ''; -- SIM = a IA manda o link de pagamento depois de marcar a consulta (todos os planos)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pagamento_link        text NOT NULL DEFAULT ''; -- link geral de pagamento da clínica, só https://; vazio = não manda
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pagamento_texto       text NOT NULL DEFAULT ''; -- frase opcional que vai junto do link, até 300 letras (ex.: "Pix ou cartão"); nunca dado de paciente
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pagamento_no_lembrete text NOT NULL DEFAULT ''; -- SIM = o lembrete de consulta ainda não paga leva o link (workflow 11)

-- 2) Link por tipo de consulta (vazio = usa o link geral). Só vale no modo médicos.
ALTER TABLE tipos_consulta ADD COLUMN IF NOT EXISTS link_pagamento text NOT NULL DEFAULT ''; -- link deste tipo, só https://; vazio = link geral da clínica

-- 3) Na consulta.
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pago_em                   timestamptz; -- quando foi marcada como paga; vazio = não paga
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pago_origem               text;        -- quem marcou: painel, remarcada (herdou de outra consulta) ou asaas (PR 2); vazio = não paga
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pago_herdado_de           bigint;      -- consulta remarcada de onde veio o pagamento (pago_origem = remarcada); vazio = não herdou
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pagamento_link_enviado_em timestamptz; -- quando a IA mandou o link depois de marcar; vazio = não mandou

-- Filtro "Só as não pagas" do painel (consultas confirmadas, sem pagamento, por data).
CREATE INDEX IF NOT EXISTS agendamentos_nao_pagas ON agendamentos (cliente_id, inicio)
  WHERE pago_em IS NULL AND status = 'confirmado';

-- Link aceito: https://, sem espaço nem aspas, até 500 letras. Qualquer outra coisa vale como vazio.
CREATE OR REPLACE FUNCTION rx_link_https(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN btrim(COALESCE(p, '')) ~ '^https://[^\s<>"'']{3,}$' AND length(btrim(p)) <= 500 THEN btrim(p) END
$$;

-- O link de pagamento desta consulta, ou NULL. É a regra num lugar só (workflows 10, 11 e 24):
--   - botão func_pagamento_link desligado: NULL; no lembrete (p_lembrete), também precisa de pagamento_no_lembrete;
--   - consulta que não está confirmada, bloqueio, já paga ou que já começou: NULL;
--   - modo médicos (rx_modo_medicos): médico com 'paga_consultorio' ligado = NULL; tipo com link = o link do tipo;
--   - senão, o link geral (vazio = NULL).
-- Fora do modo médicos (Essencial sem liberação, Reservio ligado ou sem médico), vale só o link geral.
CREATE OR REPLACE FUNCTION rx_pagamento_link(p_cliente text, p_agendamento bigint, p_lembrete boolean DEFAULT false)
RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE c record; a record; v_link text;
BEGIN
  SELECT x.func_pagamento_link, x.pagamento_link, x.pagamento_no_lembrete INTO c
  FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND OR upper(btrim(c.func_pagamento_link)) <> 'SIM' THEN RETURN NULL; END IF;
  IF p_lembrete AND upper(btrim(c.pagamento_no_lembrete)) <> 'SIM' THEN RETURN NULL; END IF;
  SELECT g.status, g.servico, g.pago_em, g.inicio, g.medico_id, g.tipo_consulta_id INTO a
  FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND OR a.status <> 'confirmado' OR COALESCE(a.servico, '') = 'BLOQUEIO' OR a.pago_em IS NOT NULL
     OR a.inicio <= now() THEN
    RETURN NULL;
  END IF;
  IF rx_modo_medicos(p_cliente) THEN
    IF a.medico_id IS NOT NULL AND COALESCE((SELECT f.ligado FROM funcoes_medico f WHERE f.cliente_id = p_cliente
         AND f.medico_id = a.medico_id AND f.funcao = 'paga_consultorio'), false) THEN
      RETURN NULL;
    END IF;
    IF a.tipo_consulta_id IS NOT NULL THEN
      SELECT rx_link_https(t.link_pagamento) INTO v_link FROM tipos_consulta t
      WHERE t.cliente_id = p_cliente AND t.id = a.tipo_consulta_id;
      IF v_link IS NOT NULL THEN RETURN v_link; END IF;
    END IF;
  END IF;
  RETURN rx_link_https(c.pagamento_link);
END $$;

-- Marca (p_pago = true) ou desmarca a consulta como paga. Origem: painel ou asaas (PR 2). Bloqueio não é consulta.
-- Marcar de novo o que já está pago mantém a data. Devolve {ok, pago_em} ou {ok: false, erro: dados | nao_encontrado}.
CREATE OR REPLACE FUNCTION rx_agenda_pago(p_cliente text, p_agendamento bigint, p_pago boolean, p_origem text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v timestamptz;
BEGIN
  IF COALESCE(p_cliente, '') = '' OR p_agendamento IS NULL OR p_pago IS NULL OR COALESCE(p_origem, '') NOT IN ('painel', 'asaas') THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'dados');
  END IF;
  UPDATE agendamentos SET
    pago_em = CASE WHEN p_pago THEN COALESCE(pago_em, now()) END,
    pago_origem = CASE WHEN NOT p_pago THEN NULL WHEN pago_em IS NULL THEN p_origem ELSE pago_origem END,
    pago_herdado_de = CASE WHEN p_pago THEN pago_herdado_de END
  WHERE cliente_id = p_cliente AND id = p_agendamento AND COALESCE(servico, '') <> 'BLOQUEIO'
  RETURNING pago_em INTO v;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'nao_encontrado'); END IF;
  RETURN jsonb_build_object('ok', true, 'pago_em', v);
END $$;

-- Remarcação feita pela IA (cria a nova e cancela a antiga): a consulta nova herda o pagamento só se houver EXATAMENTE
-- UM candidato: consulta paga, do mesmo paciente_id, cancelada pela IA (alterado_por = 'ia') na mesma conversa nos
-- últimos 30 minutos e que ainda não passou o pagamento para outra; e se a nova for a ÚNICA consulta que a IA marcou
-- para esse paciente nessa conversa nesse tempo. Com mais de um candidato de qualquer lado, não herda (fica para a
-- secretária). A antiga continua marcada como paga (histórico). Devolve true se herdou.
CREATE OR REPLACE FUNCTION rx_pagamento_herdar(p_cliente text, p_agendamento bigint) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE n record; v_ids bigint[];
BEGIN
  SELECT g.id, g.paciente_id, g.conversa_id INTO n FROM agendamentos g
  WHERE g.cliente_id = p_cliente AND g.id = p_agendamento AND g.criado_por = 'ia' AND g.status = 'confirmado'
    AND g.pago_em IS NULL AND g.paciente_id IS NOT NULL AND g.conversa_id IS NOT NULL;
  IF NOT FOUND THEN RETURN false; END IF;
  -- Também do lado novo: só uma consulta nova da IA para esse paciente nessa conversa nos últimos 30 minutos.
  IF (SELECT count(*) FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.paciente_id = n.paciente_id
        AND g.conversa_id = n.conversa_id AND g.criado_por = 'ia' AND g.status = 'confirmado'
        AND g.criado_em > now() - interval '30 minutes') <> 1 THEN
    RETURN false;
  END IF;
  SELECT array_agg(o.id) INTO v_ids FROM agendamentos o
  WHERE o.cliente_id = p_cliente AND o.id <> n.id AND o.paciente_id = n.paciente_id AND o.conversa_id = n.conversa_id
    AND o.status = 'cancelado' AND o.alterado_por = 'ia' AND o.alterado_em > now() - interval '30 minutes'
    AND o.pago_em IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM agendamentos h WHERE h.cliente_id = p_cliente AND h.pago_herdado_de = o.id);
  IF COALESCE(array_length(v_ids, 1), 0) <> 1 THEN RETURN false; END IF;
  UPDATE agendamentos SET pago_em = (SELECT o.pago_em FROM agendamentos o WHERE o.id = v_ids[1]),
                          pago_origem = 'remarcada', pago_herdado_de = v_ids[1]
  WHERE id = n.id AND pago_em IS NULL;
  RETURN FOUND;
END $$;

-- Workflow 10, depois de a IA responder: consultas que a IA marcou NESTA conversa nos últimos 30 minutos e que ainda
-- não receberam o link. Primeiro tenta herdar o pagamento (remarcação); depois pega o link (rx_pagamento_link). Devolve
-- [{id, inicio, link}] só das que têm link (lista vazia = nada a mandar), no máximo 3. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_pagamento_a_enviar(p_cliente text, p_conversa bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r record; v_link text; v_saida jsonb := '[]'::jsonb;
BEGIN
  IF COALESCE(p_cliente, '') = '' OR p_conversa IS NULL THEN RETURN v_saida; END IF;
  FOR r IN SELECT g.id, g.inicio FROM agendamentos g
           WHERE g.cliente_id = p_cliente AND g.conversa_id = p_conversa AND g.criado_por = 'ia'
             AND g.status = 'confirmado' AND g.pagamento_link_enviado_em IS NULL
             AND g.criado_em > now() - interval '30 minutes'
           ORDER BY g.inicio LIMIT 3 LOOP
    PERFORM rx_pagamento_herdar(p_cliente, r.id);
    v_link := rx_pagamento_link(p_cliente, r.id, false);
    IF v_link IS NOT NULL THEN
      v_saida := v_saida || jsonb_build_object('id', r.id, 'inicio', r.inicio, 'link', v_link);
    END IF;
  END LOOP;
  RETURN v_saida;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_pagamento_a_enviar: %', SQLERRM;
  RETURN '[]'::jsonb;
END $$;
