SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/163 · Nunca mais calada: a mensagem de paciente que cai numa regra que cala vira aviso em Alertas (DEC-316).
-- O que é: o conserto das clínicas sem resposta de 08/12/2026. A mensagem nova do paciente chegava ao workflow 10 e parava
-- sem ninguém saber: a clínica com o ativo NAO (pausada, suspensa, em implantação), a caixa que não é de clínica nenhuma
-- no ar (o go-live que não aconteceu, a caixa do teste no lugar da do WhatsApp) ou a conversa atribuída a alguém da
-- equipe no Chatwoot. Agora cada um desses casos grava um aviso em Alertas da Central, um por clínica e por motivo por
-- dia, com o motivo e o que fazer; nunca o nome, o telefone ou a mensagem do paciente.
--   rx_calada_avisar(caixa, tipo, canal) (nova, volátil): acha a clínica pela caixa (a de agora, a do WhatsApp ou a do
--   teste) e grava o aviso (tipo "calada_<motivo>", categoria alertas), se ainda não houve um do mesmo motivo nas
--   últimas 24 horas para aquela clínica (ou para aquela caixa, quando ela não é de clínica nenhuma). tipo "atribuida"
--   vem do 10 (a conversa atribuída); vazio, o motivo sai do cadastro:
--     "inativa": a clínica da caixa tem o ativo diferente de SIM (pausada pelo painel ou por outro caminho, suspensa, em
--       teste encerrado, em implantação);
--     "caixa_trocada": a mensagem chegou na caixa do WhatsApp, e a clínica, no ar, está atendendo só na caixa do teste;
--     "sem_clinica": a caixa não é de clínica nenhuma (nunca a de um chat de site, canal Channel::WebWidget, como o chat
--       do site da RXSync).
--   Uma clínica no ar que recebe na caixa do teste antiga (depois do "Voltar") não é calada de propósito: sem aviso.
--   Nunca dá erro (devolve false).
--   rx_mensagem_reservar(caixa, mensagem, conversa, canal) (nova, a do sql/128 com o canal): igual, e, na mensagem nova
--   sem clínica no ar para a caixa, chama a rx_calada_avisar. É o primeiro passo do 10 que olha o banco em toda mensagem
--   nova de paciente, antes do "Ler cadastro", que para no mesmo caso. A de 3 argumentos (a do sql/128) passa a chamar
--   esta, com o canal vazio.
-- Quem usa: o workflow 10 ("Reservar mensagem" e "Avisar (conversa atribuída)").
-- Pode rodar de novo: sim (CREATE OR REPLACE; nenhuma linha é criada aqui).
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_calada_avisar(p_caixa text, p_tipo text, p_canal text DEFAULT '') RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_caixa text := left(btrim(COALESCE(p_caixa, '')), 40); c cadastro; v_tipo text := btrim(COALESCE(p_tipo, ''));
        v_chave text; v_nome text; v_txt text; v_st text;
BEGIN
  IF v_caixa = '' THEN RETURN false; END IF;
  -- As mesmas comparações exatas da rx_mensagem_reservar e do "Ler cadastro".
  SELECT * INTO c FROM cadastro
   WHERE inbox_id = v_caixa OR inbox_id_whatsapp = v_caixa OR inbox_id_teste = v_caixa
   ORDER BY (ativo = 'SIM') DESC, (inbox_id = v_caixa) DESC, (inbox_id_whatsapp = v_caixa) DESC, row_number LIMIT 1;
  IF v_tipo <> 'atribuida' THEN
    IF c.cliente_id IS NULL THEN
      IF COALESCE(p_canal, '') = 'Channel::WebWidget' THEN RETURN false; END IF;   -- o chat de um site não é de clínica
      v_tipo := 'sem_clinica';
    ELSIF c.ativo IS DISTINCT FROM 'SIM' THEN
      v_tipo := 'inativa';
    ELSIF c.inbox_id_whatsapp = v_caixa AND c.inbox_id IS NOT DISTINCT FROM c.inbox_id_teste AND btrim(COALESCE(c.inbox_id_teste, '')) <> '' THEN
      v_tipo := 'caixa_trocada';
    ELSE
      RETURN false;   -- no ar e respondendo; a mensagem veio por uma caixa antiga (o teste de antes do "Voltar")
    END IF;
  END IF;
  v_chave := left(COALESCE(c.cliente_id, 'caixa ' || v_caixa), 40);
  -- Um por clínica (ou caixa) e por motivo por dia; a trava evita dois avisos de duas mensagens no mesmo instante.
  PERFORM pg_advisory_xact_lock(hashtext('rx_calada_avisar|' || v_chave || '|' || v_tipo));
  IF EXISTS (SELECT 1 FROM central_avisos a WHERE a.cliente_id = v_chave AND a.tipo = 'calada_' || v_tipo AND a.recebido_em > now() - interval '1 day') THEN
    RETURN false;
  END IF;
  v_nome := COALESCE(NULLIF(btrim(c.nome_exibicao), ''), c.cliente_id);
  v_st := btrim(COALESCE(c.status, ''));
  v_txt := CASE v_tipo
    WHEN 'sem_clinica' THEN
      'Chegou mensagem de paciente na caixa ' || v_caixa || ' do Chatwoot, que não é de nenhuma clínica, e a assistente não respondeu. '
      || 'Confira de quem é a caixa (o go-live do workflow 23 grava a caixa no cadastro).'
    WHEN 'inativa' THEN
      'Chegou mensagem de paciente para ' || v_nome || ' (' || c.cliente_id || '), e a assistente não respondeu: o ativo da clínica está '
      || COALESCE(NULLIF(btrim(c.ativo), ''), 'vazio') || ' (situação ' || COALESCE(NULLIF(v_st, ''), 'vazia') || '). '
      || CASE WHEN btrim(COALESCE(c.pausa_painel_em, '')) <> '' THEN 'Foi pausada pelo painel em ' || btrim(c.pausa_painel_em) || '; a clínica retoma pelo painel, em "Retomar a assistente".'
              WHEN v_st = 'Ativo' THEN 'Não foi pausada pelo painel: foi pela Central ou por outro caminho; pelo painel a clínica não consegue retomar; para voltar, "Retomar o atendimento" nas Ações da clínica, na Central.'
              WHEN v_st = 'Em implantação' THEN 'A clínica ainda não foi ao ar (o go-live do workflow 23).'
              ELSE 'A situação da clínica não deixa a assistente atender.' END
    WHEN 'caixa_trocada' THEN
      'Chegou mensagem de paciente no WhatsApp de ' || v_nome || ' (' || c.cliente_id || '), e a assistente não respondeu: ela está atendendo só no teste '
      || '(a caixa do teste no lugar da do WhatsApp). A clínica volta pelo painel, no "Voltar" da faixa "Atendendo só no teste".'
    ELSE
      'Chegou mensagem de paciente numa conversa de ' || COALESCE(v_nome, 'uma clínica') || COALESCE(' (' || c.cliente_id || ')', '')
      || ' atribuída a alguém da equipe no Chatwoot: a assistente não responde conversa atribuída. Se não era para ser, tire a atribuição no Chatwoot.'
    END;
  PERFORM rx_central_aviso_gravar('alertas', 'calada_' || v_tipo, v_chave, v_txt || ' (Um aviso por dia por motivo, DEC-316.)');
  RETURN true;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_calada_avisar: %', SQLERRM;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_calada_avisar(text, text, text) IS 'A mensagem de paciente que cai numa regra que cala vira aviso em Alertas da Central (sql/163, DEC-316): a clínica inativa, a caixa trocada pela do teste, a caixa sem clínica (nunca a de um chat de site) ou a conversa atribuída; um por clínica (ou caixa) e por motivo por dia (tipo calada_<motivo>), sem dado do paciente. Nunca dá erro. Quem usa: rx_mensagem_reservar e o workflow 10 (Avisar (conversa atribuída)).';

-- A do sql/128, igual, com o canal e o aviso da mensagem nova sem clínica no ar para a caixa.
CREATE OR REPLACE FUNCTION rx_mensagem_reservar(p_caixa text, p_mensagem text, p_conversa text, p_canal text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_caixa text := left(btrim(COALESCE(p_caixa, '')), 40);
  v_msg   text := left(btrim(COALESCE(p_mensagem, '')), 200);
  v_n int; v_inst text; v_rajada int;
BEGIN
  IF v_caixa = '' OR v_msg = '' THEN
    RETURN json_build_object('nova', true, 'instancia', '', 'rajada', 0);
  END IF;
  DELETE FROM estado_workflows WHERE workflow = '10_mensagem' AND atualizado_em < now() - interval '7 days';
  INSERT INTO estado_workflows (workflow, chave, valor)
  VALUES ('10_mensagem', v_caixa || '|' || v_msg, jsonb_build_object('conversa', left(btrim(COALESCE(p_conversa, '')), 30)))
  ON CONFLICT (workflow, chave) DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  SELECT btrim(COALESCE(c.instancia_evolution, '')) INTO v_inst
    FROM cadastro c WHERE c.inbox_id = v_caixa AND c.ativo = 'SIM' ORDER BY c.row_number LIMIT 1;
  -- DEC-316: a mensagem nova sem clínica no ar para a caixa para no "Ler cadastro"; antes, o aviso (um por dia por motivo).
  IF v_n > 0 AND v_inst IS NULL THEN PERFORM rx_calada_avisar(v_caixa, '', p_canal); END IF;
  SELECT count(DISTINCT e.valor->>'conversa') INTO v_rajada
    FROM estado_workflows e
   WHERE e.workflow = '10_mensagem' AND e.chave LIKE v_caixa || '|%' AND e.atualizado_em > now() - interval '3 minutes';
  RETURN json_build_object('nova', v_n > 0, 'instancia', COALESCE(v_inst, ''), 'rajada', COALESCE(v_rajada, 0));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_mensagem_reservar: %', SQLERRM;
  RETURN json_build_object('nova', true, 'instancia', '', 'rajada', 0);
END $$;
COMMENT ON FUNCTION rx_mensagem_reservar(text, text, text, text) IS 'Reserva a mensagem do paciente uma vez só (caixa + WAID ou id do Chatwoot) e devolve nova, a instância da Evolution e a rajada (sql/128, DEC-272); na mensagem nova sem clínica no ar para a caixa, o aviso em Alertas (sql/163, DEC-316). Nunca dá erro. Quem usa: workflow 10 (Reservar mensagem).';

-- A de 3 argumentos (a do sql/128) chama a de cima, com o canal vazio: o 10 publicado antes deste arquivo continua igual.
CREATE OR REPLACE FUNCTION rx_mensagem_reservar(p_caixa text, p_mensagem text, p_conversa text) RETURNS json
LANGUAGE sql AS $$ SELECT rx_mensagem_reservar(p_caixa, p_mensagem, p_conversa, '') $$;
COMMENT ON FUNCTION rx_mensagem_reservar(text, text, text) IS 'A de antes do sql/163 (sql/128, DEC-272): chama a de 4 argumentos com o canal vazio (DEC-316).';
