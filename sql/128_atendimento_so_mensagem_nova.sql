-- sql/128: o atendimento só responde mensagem nova, uma vez cada, e o arquivo vai para a equipe (DEC-272, P1 de 05/12/2026).
-- O que é:
--   1) rx_mensagem_reservar(caixa, mensagem, conversa): o workflow 10 reserva cada mensagem do paciente antes de
--      responder, em estado_workflows ('10_mensagem'), pela chave única (workflow, chave). A chave é a caixa do Chatwoot
--      + o id da mensagem no WhatsApp ("WAID:...", o mesmo em toda reentrega da Evolution) ou, sem ele, o id do
--      Chatwoot. A segunda chegada da mesma mensagem (a Evolution que reentrega na reconexão, o Chatwoot que avisa de
--      novo ou duas execuções em paralelo) não reserva, e o 10 para ali: nenhuma mensagem é respondida duas vezes.
--      Devolve {nova, instancia, rajada}: a instância da Evolution da clínica (o 10 busca lá o carimbo de hora da
--      mensagem no WhatsApp) e quantas conversas diferentes da mesma caixa reservaram mensagem nos últimos 3 minutos
--      (a reconexão que despeja o histórico). Apaga as reservas de mais de 7 dias. Nunca dá erro: com o banco em falha,
--      devolve nova = true (o atendimento não para por isso; as outras travas do 10 seguem).
--   2) rx_arquivo_para_equipe(cliente, conversa, conta, nome, telefone, teste): a foto, o PDF ou o arquivo que a
--      assistente não lê. Só a primeira vez da conversa em 24 horas reserva ('10_arquivo') e abre o "Precisam de você"
--      em Hoje (rx_chamado_registrar, do sql/067; o ambiente de teste do painel não abre, e o chamado que já está aberto na
--      conversa fica como está, com o motivo dele). Devolve {primeira, chamado}: o 10 manda o "Recebi" só na primeira, não
--      a cada arquivo, e avisa a equipe só quando o chamado abriu agora. Nunca dá erro.
-- Quem usa: workflow 10 (nós "Reservar mensagem" e "Arquivo para a equipe").
-- Pode rodar de novo: CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_mensagem_reservar(p_caixa text, p_mensagem text, p_conversa text) RETURNS json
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
  SELECT count(DISTINCT e.valor->>'conversa') INTO v_rajada
    FROM estado_workflows e
   WHERE e.workflow = '10_mensagem' AND e.chave LIKE v_caixa || '|%' AND e.atualizado_em > now() - interval '3 minutes';
  RETURN json_build_object('nova', v_n > 0, 'instancia', COALESCE(v_inst, ''), 'rajada', COALESCE(v_rajada, 0));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_mensagem_reservar: %', SQLERRM;
  RETURN json_build_object('nova', true, 'instancia', '', 'rajada', 0);
END $$;
COMMENT ON FUNCTION rx_mensagem_reservar(text, text, text) IS 'Workflow 10 (sql/128, DEC-272): reserva a mensagem do paciente (caixa + id do WhatsApp ou do Chatwoot) uma vez só; devolve {nova, instancia, rajada}. Nunca dá erro.';

CREATE OR REPLACE FUNCTION rx_arquivo_para_equipe(p_cliente text, p_conversa bigint, p_conta bigint, p_nome text,
  p_telefone text, p_teste boolean) RETURNS json LANGUAGE plpgsql AS $$
DECLARE v_cli text := btrim(COALESCE(p_cliente, '')); v_n int; v_aberto boolean;
BEGIN
  IF v_cli = '' OR p_conversa IS NULL THEN RETURN json_build_object('primeira', false, 'chamado', false); END IF;
  DELETE FROM estado_workflows WHERE workflow = '10_arquivo' AND atualizado_em < now() - interval '24 hours';
  INSERT INTO estado_workflows (workflow, chave) VALUES ('10_arquivo', v_cli || ':' || p_conversa::text)
  ON CONFLICT (workflow, chave) DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n = 0 THEN RETURN json_build_object('primeira', false, 'chamado', false); END IF;
  IF COALESCE(p_teste, false) THEN RETURN json_build_object('primeira', true, 'chamado', false); END IF;
  -- A conversa já tem um "Precisa de você" aberto (um pedido de pessoa ou uma urgência): fica como está, com o motivo
  -- e a marca de urgência dele, e a equipe não recebe outro aviso.
  SELECT EXISTS (SELECT 1 FROM atendimento_chamados WHERE cliente_id = v_cli AND conversa_id = p_conversa
                   AND resolvido_em IS NULL) INTO v_aberto;
  IF v_aberto THEN RETURN json_build_object('primeira', true, 'chamado', false); END IF;
  PERFORM rx_chamado_registrar(v_cli, p_conversa, p_conta, false, p_nome, p_telefone,
    'Mandou foto, PDF ou arquivo (um exame, talvez) para a equipe ver', true);
  RETURN json_build_object('primeira', true, 'chamado', true);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_arquivo_para_equipe: %', SQLERRM;
  RETURN json_build_object('primeira', false, 'chamado', false);
END $$;
COMMENT ON FUNCTION rx_arquivo_para_equipe(text, bigint, bigint, text, text, boolean) IS 'Workflow 10 (sql/128, DEC-272): o arquivo que a assistente não lê; devolve {primeira, chamado}: primeira = a primeira vez da conversa em 24 horas (o "Recebi"), chamado = abriu agora o "Precisa de você" (o aviso à equipe). Nunca dá erro.';
