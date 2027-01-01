-- =====================================================================================================================
-- sql/328 · A mensagem do WhatsApp sem o remetente confirmado fica com a equipe (DEC-557).
-- O que é: rx_mensagem_sem_confirmacao abre o "Precisa de você" em Hoje (rx_chamado_registrar) quando a Evolution não
--   confirma quem mandou a mensagem; a assistente não responde nem mexe na agenda. As regras são as da
--   rx_ia_sem_resposta (sql/283):
--     - um chamado por conversa: com um aberto nas últimas 48 horas, o motivo se junta a ele uma vez, sem outro sinal;
--     - um sinal a cada 10 minutos por clínica, no máximo (as linhas em Hoje abrem todas);
--     - o ambiente de teste do painel não abre nada.
-- Quem usa: o workflow 10 ("Abrir chamado (sem confirmação)").
-- Onde fica: atendimento_chamados e estado_workflows ('10_sem_confirmacao', a chave é o cliente_id: a hora do último sinal).
--   Nada da mensagem.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não (só a hora vencida do sinal).
-- Revert: o workflow 10 de antes; DROP FUNCTION rx_mensagem_sem_confirmacao(text, bigint, bigint, text, text, boolean).
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_mensagem_sem_confirmacao(p_cliente text, p_conversa bigint, p_conta bigint, p_nome text,
  p_telefone text, p_teste boolean) RETURNS json LANGUAGE plpgsql AS $$
DECLARE
  -- o que a equipe lê em Hoje
  c_motivo constant text := 'Não deu para confirmar quem mandou esta mensagem. Antes de mudar a agenda, ligue para a pessoa.';
  v_cli text := btrim(COALESCE(p_cliente, '')); v_id bigint; v_avisar boolean := false;
BEGIN
  IF v_cli = '' OR p_conversa IS NULL OR COALESCE(p_teste, false) THEN
    RETURN json_build_object('chamado', false, 'avisar', false);
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext(v_cli || ':' || p_conversa::text));   -- a mesma trava da rx_chamado_registrar
  SELECT id INTO v_id FROM atendimento_chamados
   WHERE cliente_id = v_cli AND conversa_id = p_conversa AND resolvido_em IS NULL
     AND atualizado_em > now() - interval '48 hours' ORDER BY id DESC LIMIT 1;
  IF v_id IS NOT NULL THEN
    -- O avisado_em e o equipe_avisada ficam, e o motivo cabe sempre (como no sql/283).
    UPDATE atendimento_chamados SET atualizado_em = now(),
           motivo = CASE WHEN strpos(motivo, c_motivo) > 0 THEN motivo WHEN motivo = '' THEN c_motivo
                         ELSE left(motivo, 600 - length(' Também: ' || c_motivo)) || ' Também: ' || c_motivo END
     WHERE id = v_id;
    RETURN json_build_object('chamado', false, 'avisar', false);
  END IF;
  IF NOT rx_chamado_registrar(v_cli, p_conversa, p_conta, false, p_nome, p_telefone, c_motivo, true) THEN
    RETURN json_build_object('chamado', false, 'avisar', false);
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('10_sem_confirmacao:' || v_cli));
  DELETE FROM estado_workflows WHERE workflow = '10_sem_confirmacao' AND atualizado_em < now() - interval '24 hours';
  v_avisar := NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '10_sem_confirmacao' AND chave = v_cli
                            AND atualizado_em > now() - interval '10 minutes');
  IF v_avisar THEN
    INSERT INTO estado_workflows (workflow, chave) VALUES ('10_sem_confirmacao', v_cli)
    ON CONFLICT (workflow, chave) DO UPDATE SET atualizado_em = now();
  END IF;
  RETURN json_build_object('chamado', true, 'avisar', v_avisar);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_mensagem_sem_confirmacao: %', SQLERRM;
  RETURN json_build_object('chamado', false, 'avisar', false);
END $$;
COMMENT ON FUNCTION rx_mensagem_sem_confirmacao(text, bigint, bigint, text, text, boolean) IS 'Workflow 10 (sql/328, DEC-557): a Evolution não confirmou quem mandou a mensagem; devolve {chamado, avisar}: chamado = abriu agora o "Precisa de você" (com um aberto na conversa, junta o motivo a ele), avisar = manda o sinal à clínica (no máximo um a cada 10 minutos). Nunca no ambiente de teste. Nunca dá erro.';
