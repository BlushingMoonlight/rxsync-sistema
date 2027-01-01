-- =====================================================================================================================
-- sql/342 · O limite do dia por conversa: quem passa fica com a equipe (DEC-575).
-- O que é:
--   1) rx_conversa_no_limite(caixa, conversa): true quando a conversa já mandou 150 mensagens em 24 horas. Conta as reservas
--      da rx_mensagem_reservar ('10_mensagem', sql/128), sem guardar nada novo. Com a resposta true, o workflow 10 não
--      transcreve o áudio, e a mensagem segue para o passo de baixo.
--   2) rx_conversa_limite_equipe(cliente, caixa, conversa, conta, nome, telefone, teste): a mesma conta, antes de a IA
--      responder. Devolve {passou, primeira, avisar}:
--        passou   = a assistente não responde a esta mensagem;
--        primeira = a primeira vez em 24 horas: o 10 escreve uma vez à pessoa que a equipe continua a conversa;
--        avisar   = a clínica recebe o sinal agora (no máximo um a cada 10 minutos).
--      Na primeira, abre o "Precisa de você" em Hoje (rx_chamado_registrar); com um já aberto na conversa, junta o motivo a
--      ele, como no sql/328. O ambiente de teste tem o mesmo limite e não abre nada.
--   3) rx_agenda_no_limite(cliente, conversa): true quando a conversa já tem 15 consultas futuras marcadas pela assistente. A
--      próxima quem marca é a equipe ("limite_consultas").
-- Quem usa: o workflow 10 ("Conferir o limite do dia (áudio)", "Conferir o limite do dia" e "criar_agendamento").
-- Onde fica: atendimento_chamados e estado_workflows ('10_limite', a chave é cliente:conversa; '10_limite_sinal', o cliente).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não (só as marcas vencidas). Nenhuma dá erro: na dúvida, a
--   assistente responde.
-- Revert: o workflow 10 de antes; DROP FUNCTION das três.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_conversa_no_limite(p_caixa text, p_conversa text) RETURNS boolean LANGUAGE plpgsql STABLE AS $$
DECLARE v_caixa text := left(btrim(COALESCE(p_caixa, '')), 40); v_conv text := left(btrim(COALESCE(p_conversa, '')), 30); v_n int;
BEGIN
  IF v_caixa = '' OR v_conv = '' THEN RETURN false; END IF;
  SELECT count(*) INTO v_n FROM (
    SELECT 1 FROM estado_workflows e
     WHERE e.workflow = '10_mensagem' AND e.chave LIKE v_caixa || '|%' AND e.valor->>'conversa' = v_conv
       AND e.atualizado_em > now() - interval '24 hours' LIMIT 151) x;
  RETURN v_n > 150;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_conversa_no_limite: %', SQLERRM;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_conversa_no_limite(text, text) IS 'Workflow 10 (sql/342, DEC-575): true quando a conversa passou de 150 mensagens em 24 horas (as reservas do 10_mensagem). Nunca dá erro.';

CREATE OR REPLACE FUNCTION rx_conversa_limite_equipe(p_cliente text, p_caixa text, p_conversa bigint, p_conta bigint, p_nome text,
  p_telefone text, p_teste boolean) RETURNS json LANGUAGE plpgsql AS $$
DECLARE
  -- o que a equipe lê em Hoje
  c_motivo constant text := 'Mandou mais de 150 mensagens em 24 horas. A assistente parou de responder nesta conversa até a contagem baixar.';
  v_cli text := btrim(COALESCE(p_cliente, '')); v_n int; v_id bigint; v_avisar boolean := false;
BEGIN
  IF v_cli = '' OR p_conversa IS NULL OR NOT rx_conversa_no_limite(p_caixa, p_conversa::text) THEN
    RETURN json_build_object('passou', false, 'primeira', false, 'avisar', false);
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext(v_cli || ':' || p_conversa::text));   -- a mesma trava da rx_chamado_registrar
  DELETE FROM estado_workflows WHERE workflow IN ('10_limite', '10_limite_sinal') AND atualizado_em < now() - interval '24 hours';
  INSERT INTO estado_workflows (workflow, chave) VALUES ('10_limite', v_cli || ':' || p_conversa::text)
  ON CONFLICT (workflow, chave) DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n = 0 OR COALESCE(p_teste, false) THEN
    RETURN json_build_object('passou', true, 'primeira', v_n > 0, 'avisar', false);
  END IF;
  SELECT id INTO v_id FROM atendimento_chamados
   WHERE cliente_id = v_cli AND conversa_id = p_conversa AND resolvido_em IS NULL
     AND atualizado_em > now() - interval '48 hours' ORDER BY id DESC LIMIT 1;
  IF v_id IS NOT NULL THEN
    UPDATE atendimento_chamados SET atualizado_em = now(),
           motivo = CASE WHEN strpos(motivo, c_motivo) > 0 THEN motivo WHEN motivo = '' THEN c_motivo
                         ELSE left(motivo, 600 - length(' Também: ' || c_motivo)) || ' Também: ' || c_motivo END
     WHERE id = v_id;
    RETURN json_build_object('passou', true, 'primeira', true, 'avisar', false);
  END IF;
  IF rx_chamado_registrar(v_cli, p_conversa, p_conta, false, p_nome, p_telefone, c_motivo, true) THEN
    PERFORM pg_advisory_xact_lock(hashtext('10_limite_sinal:' || v_cli));
    v_avisar := NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '10_limite_sinal' AND chave = v_cli
                              AND atualizado_em > now() - interval '10 minutes');
    IF v_avisar THEN
      INSERT INTO estado_workflows (workflow, chave) VALUES ('10_limite_sinal', v_cli)
      ON CONFLICT (workflow, chave) DO UPDATE SET atualizado_em = now();
    END IF;
  END IF;
  RETURN json_build_object('passou', true, 'primeira', true, 'avisar', v_avisar);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_conversa_limite_equipe: %', SQLERRM;
  RETURN json_build_object('passou', false, 'primeira', false, 'avisar', false);
END $$;
COMMENT ON FUNCTION rx_conversa_limite_equipe(text, text, bigint, bigint, text, text, boolean) IS 'Workflow 10 (sql/342, DEC-575): a conversa que passou de 150 mensagens em 24 horas fica com a equipe; devolve {passou, primeira, avisar}. Abre o "Precisa de você" na primeira vez; no ambiente de teste, não abre. Nunca dá erro.';

CREATE OR REPLACE FUNCTION rx_agenda_no_limite(p_cliente text, p_conversa bigint) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT count(*) >= 15 FROM agendamentos a
   WHERE a.cliente_id = p_cliente AND a.conversa_id = p_conversa AND a.criado_por = 'ia' AND a.status = 'confirmado' AND a.inicio > now();
$$;
COMMENT ON FUNCTION rx_agenda_no_limite(text, bigint) IS 'Workflow 10 (sql/342, DEC-575): true quando a conversa já tem 15 consultas futuras marcadas pela assistente; a próxima quem marca é a equipe.';
