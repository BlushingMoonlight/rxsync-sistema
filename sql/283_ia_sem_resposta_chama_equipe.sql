-- =====================================================================================================================
-- sql/283 · A IA não conseguiu responder o paciente: a clínica é chamada pelo "Precisa de você" (DEC-493).
-- O que é:
--   1) rx_ia_sem_resposta: quando o Claude se recusa, ou ele e a reserva falham, o workflow 10 parava e só a RXSync sabia.
--      Agora abre o "Precisa de você" em Hoje (rx_chamado_registrar, o mesmo do arquivo do sql/245) e diz se a clínica
--      recebe o sinal no aparelho:
--        - um chamado por conversa: com um aberto nas últimas 48 horas, o motivo se junta a ele uma vez, sem outro aviso;
--        - na queda geral, um sinal a cada 10 minutos por clínica, no máximo, enquanto houver outro desses aberto (as
--          linhas em Hoje abrem todas);
--        - o ambiente de teste do painel não abre nada;
--   2) rx_chamados_painel (parte da do sql/146): o volta_em ("a assistente volta a responder às ...") só no chamado em que
--      ela parou. O do arquivo e o da IA sem resposta não calam a assistente, e o painel dizia uma hora que não existe.
-- Quem usa: o workflow 10 ("Abrir chamado (IA sem resposta)") e o 24 (agenda_chamados).
-- Onde fica: atendimento_chamados e estado_workflows ('10_sem_resposta', a chave é o cliente_id: a hora do último sinal, até
--   24 horas). Nada da mensagem do paciente nem da causa.
-- Funções copiadas (um SQL futuro que mexer nela parte desta versão): rx_chamados_painel (sql/146).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não (só a hora vencida do sinal).
-- Revert: o workflow 10 de antes; a rx_chamados_painel do sql/146, num SQL novo.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a IA não respondeu
CREATE OR REPLACE FUNCTION rx_ia_sem_resposta(p_cliente text, p_conversa bigint, p_conta bigint, p_nome text,
  p_telefone text, p_teste boolean) RETURNS json LANGUAGE plpgsql AS $$
DECLARE
  c_motivo constant text := 'A assistente não conseguiu responder. Responda por aqui.';   -- o que a equipe lê em Hoje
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
    -- O avisado_em e o equipe_avisada ficam: a hora em que a assistente volta segue a do pedido de antes. O motivo cabe
    -- sempre: se o de antes já ocupa quase as 600 letras, é ele que é cortado.
    UPDATE atendimento_chamados SET atualizado_em = now(),
           motivo = CASE WHEN strpos(motivo, c_motivo) > 0 THEN motivo WHEN motivo = '' THEN c_motivo
                         ELSE left(motivo, 600 - length(' Também: ' || c_motivo)) || ' Também: ' || c_motivo END
     WHERE id = v_id;
    RETURN json_build_object('chamado', false, 'avisar', false);
  END IF;
  IF NOT rx_chamado_registrar(v_cli, p_conversa, p_conta, false, p_nome, p_telefone, c_motivo, true) THEN
    RETURN json_build_object('chamado', false, 'avisar', false);
  END IF;
  -- O sinal: um por vez na clínica, e no máximo um a cada 10 minutos enquanto outro desses estiver aberto.
  PERFORM pg_advisory_xact_lock(hashtext('10_sem_resposta:' || v_cli));
  DELETE FROM estado_workflows WHERE workflow = '10_sem_resposta' AND atualizado_em < now() - interval '24 hours';
  v_avisar := NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '10_sem_resposta' AND chave = v_cli
                            AND atualizado_em > now() - interval '10 minutes')
    OR NOT EXISTS (SELECT 1 FROM atendimento_chamados WHERE cliente_id = v_cli AND conversa_id <> p_conversa
                     AND resolvido_em IS NULL AND strpos(motivo, c_motivo) > 0 AND atualizado_em > now() - interval '48 hours');
  IF v_avisar THEN
    INSERT INTO estado_workflows (workflow, chave) VALUES ('10_sem_resposta', v_cli)
    ON CONFLICT (workflow, chave) DO UPDATE SET atualizado_em = now();
  END IF;
  RETURN json_build_object('chamado', true, 'avisar', v_avisar);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_ia_sem_resposta: %', SQLERRM;
  RETURN json_build_object('chamado', false, 'avisar', false);
END $$;
COMMENT ON FUNCTION rx_ia_sem_resposta(text, bigint, bigint, text, text, boolean) IS 'Workflow 10 (sql/283, DEC-493): a IA não respondeu o paciente (a recusa do Claude, ou as duas fora); devolve {chamado, avisar}: chamado = abriu agora o "Precisa de você" (com um aberto na conversa, junta o motivo a ele), avisar = manda o sinal à clínica (no máximo um a cada 10 minutos enquanto outro desses estiver aberto). Nunca no ambiente de teste. Nunca dá erro.';

-- ============================================================ 2) o painel (cópia do sql/146; sql/283: o volta_em)
CREATE OR REPLACE FUNCTION rx_chamados_painel(p_cliente text) RETURNS json LANGUAGE sql STABLE AS $$
  SELECT COALESCE(json_agg(json_build_object('id', h.id, 'urgente', h.urgente, 'nome_paciente', h.nome_paciente, 'telefone', h.telefone,
           'motivo', h.motivo, 'aviso_enviado', h.aviso_enviado, 'criado_em', h.criado_em, 'atualizado_em', h.atualizado_em,
           -- sql/074: a hora em que a assistente volta a responder (vazio = ela não parou); sql/146: conta do último
           -- acionamento (avisado_em), não do detalhe juntado
           -- sql/283: só no chamado em que ela parou (equipe_avisada: o aviso da acionar_equipe); o do arquivo e o da IA sem
           -- resposta não calam a assistente
           'volta_em', CASE WHEN NOT h.aviso_enviado OR NOT h.equipe_avisada THEN NULL
                            WHEN h.pausa IS NOT NULL THEN COALESCE(h.avisado_em, h.atualizado_em) + make_interval(mins => h.pausa)
                            WHEN h.urgente THEN COALESCE(h.avisado_em, h.atualizado_em) + interval '2 hours' END)
           ORDER BY h.urgente DESC, h.criado_em), '[]'::json)
    FROM (SELECT a.*, rx_pausa_minutos((SELECT c.pausa_humano_horas FROM cadastro c WHERE c.cliente_id = a.cliente_id LIMIT 1)) AS pausa
            FROM atendimento_chamados a WHERE a.cliente_id = btrim(COALESCE(p_cliente, '')) AND a.resolvido_em IS NULL
            -- sql/146: 48 horas pela última atualização (o detalhe juntado não some de Hoje antes do tempo)
            AND a.atualizado_em > now() - interval '48 hours' ORDER BY a.urgente DESC, a.criado_em LIMIT 20) h;
$$;
