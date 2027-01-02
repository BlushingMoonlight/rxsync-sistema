-- 372 - O aviso ao paciente que não saiu aparece em Hoje › Precisa de você (DEC-617).
-- O que é: ao cancelar ou remarcar com a caixa "Avisar o paciente no WhatsApp" marcada, o painel diz "O paciente recebe o aviso
--   em 1 minuto". Quem nunca conversou no WhatsApp da clínica não recebe, e o WhatsApp pode recusar a mensagem: até aqui, isso
--   ficava só na remarcacao_avisos, e a equipe achava que o paciente sabia. Agora abre um chamado para a equipe falar com ele.
--   1) rx_aviso_nao_saiu: abre o chamado (ou junta o motivo ao que já está aberto na conversa, sem mexer na hora em que a
--      assistente volta, como a rx_ia_sem_resposta do sql/283), só enquanto a consulta continua como o aviso dizia;
--   2) rx_remarcacao_aviso_marcar (cópia do sql/200, a versão em vigor): chama a de cima quando o aviso não saiu.
--   Nada vai ao paciente. Os dois motivos estão escritos também no painel (SEM_PEDIDO, no 06_hoje.js do rxsync-website).
-- Quem usa: o 24 (os nós "Marcar aviso enviado" e "Marcar aviso sem conversa").
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_aviso_nao_saiu(p_cliente text, p_aviso bigint) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE r record; v_id bigint; v_mot text;
BEGIN
  SELECT v.tipo, a.conversa_id, a.conta_id, a.nome_paciente, a.telefone_paciente INTO r
    FROM remarcacao_avisos v JOIN agendamentos a ON a.cliente_id = v.cliente_id AND a.id = v.agendamento_id
   WHERE v.cliente_id = p_cliente AND v.id = p_aviso AND a.inicio > now() AND a.inicio = v.para_inicio
     AND a.status = CASE WHEN v.tipo = 'cancelamento' THEN 'cancelado' ELSE 'confirmado' END;
  IF NOT FOUND THEN RETURN false; END IF;
  v_mot := CASE WHEN r.tipo = 'cancelamento' THEN 'Não deu para avisar o paciente de que a consulta foi cancelada. Fale com ele.'
                ELSE 'Não deu para avisar o paciente do novo horário da consulta. Fale com ele.' END;
  IF r.conversa_id IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtext(p_cliente || ':' || r.conversa_id::text));   -- a mesma trava da rx_chamado_registrar
    SELECT id INTO v_id FROM atendimento_chamados
     WHERE cliente_id = p_cliente AND conversa_id = r.conversa_id AND resolvido_em IS NULL
       AND atualizado_em > now() - interval '48 hours' ORDER BY id DESC LIMIT 1;
  END IF;
  IF v_id IS NOT NULL THEN
    UPDATE atendimento_chamados SET atualizado_em = now(),
           motivo = CASE WHEN strpos(motivo, v_mot) > 0 THEN motivo WHEN motivo = '' THEN v_mot
                         ELSE left(motivo, 600 - length(' Também: ' || v_mot)) || ' Também: ' || v_mot END
     WHERE id = v_id;
    RETURN true;
  END IF;
  RETURN rx_chamado_registrar(p_cliente, r.conversa_id, r.conta_id, false, r.nome_paciente, r.telefone_paciente, v_mot, true);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_aviso_nao_saiu: %', SQLERRM;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_aviso_nao_saiu(text, bigint) IS 'O aviso de remarcação ou de cancelamento que não saiu abre um chamado em Hoje › Precisa de você (sql/372, DEC-617). Nunca dá erro. Quem usa: rx_remarcacao_aviso_marcar.';

-- rx_remarcacao_aviso_marcar copiada do sql/200 (a versão em vigor). Muda só o "não aceito".
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_marcar(p_cliente text, p_aviso bigint, p_aceito boolean, p_conversa bigint, p_conta bigint, p_motivo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ag bigint;
BEGIN
  IF NOT COALESCE(p_aceito, false) THEN
    UPDATE remarcacao_avisos SET status = 'nao_enviada', texto = '', terminado_em = now(),
           motivo = COALESCE(NULLIF(left(btrim(COALESCE(p_motivo, '')), 200), ''), 'O WhatsApp não aceitou a mensagem.')
     WHERE cliente_id = p_cliente AND id = p_aviso AND status = 'enviando';
    IF FOUND THEN PERFORM rx_aviso_nao_saiu(p_cliente, p_aviso); END IF;   -- sql/372 (DEC-617): a equipe fica sabendo
    RETURN jsonb_build_object('enviado', false);
  END IF;
  UPDATE remarcacao_avisos SET status = 'enviada', texto = '', motivo = '', conversa_id = p_conversa, terminado_em = now()
   WHERE cliente_id = p_cliente AND id = p_aviso AND status = 'enviando'
  RETURNING agendamento_id INTO v_ag;
  IF FOUND THEN
    UPDATE agendamentos SET conversa_id = COALESCE(conversa_id, p_conversa), conta_id = COALESCE(conta_id, p_conta, 1)
     WHERE cliente_id = p_cliente AND id = v_ag;
    INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas)
    VALUES (p_cliente, (now() AT TIME ZONE 'America/Sao_Paulo')::date, 0, 1)
    ON CONFLICT (cliente_id, dia) DO UPDATE SET enviadas = uso_mensagens.enviadas + 1, atualizado_em = now();
  END IF;
  RETURN jsonb_build_object('enviado', true);
END $$;

SELECT rx_leitura_liberar();
