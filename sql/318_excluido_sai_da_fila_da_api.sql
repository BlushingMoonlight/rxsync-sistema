-- 318 - A mensagem na fila da API não sai para o paciente excluído (DEC-548).
-- O que é: a rx_paciente_excluir apagava o texto e o telefone do pedido de mensagem da API (workflow 28), mas o deixava "na
--   fila" e com a conversa: no minuto seguinte, o 28 mandava uma mensagem vazia na conversa de quem foi excluído. Agora o
--   pedido que esperava vira "recusada" e a conversa sai do registro. O resto da função é igual ao do sql/289.
-- Quem usa: o 24 (Pacientes › excluir) e o 26 (API).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_paciente_excluir(p_cliente_id text, p_paciente_id text, p_origem text DEFAULT 'painel'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE p pacientes%ROWTYPE; v_chave text; n_fut int; n_cons int; n_docs int := 0; n_docs_ficam int := 0;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));
  SELECT * INTO p FROM pacientes WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
  IF p.paciente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'nao_encontrado'); END IF;
  SELECT count(*) INTO n_fut FROM agendamentos WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id
    AND status = 'confirmado' AND inicio > now() AND COALESCE(servico, '') <> 'BLOQUEIO';
  IF n_fut > 0 THEN RETURN jsonb_build_object('ok', false, 'erro', 'consulta_futura', 'consultas_futuras', n_fut); END IF;
  v_chave := rx_tel_chave(p.telefone);

  DELETE FROM respostas_preconsulta WHERE cliente_id = p_cliente_id AND (paciente_id = p_paciente_id
    OR agendamento_id IN (SELECT id FROM agendamentos WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id));
  UPDATE agendamentos SET nome_paciente = 'Paciente excluído', telefone_paciente = '', briefing = NULL, observacoes = NULL,
         pesquisa_comentario = NULL, conversa_id = NULL, conta_id = NULL, paciente_id = NULL
  WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
  GET DIAGNOSTICS n_cons = ROW_COUNT;
  DELETE FROM relacionamento_envios WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
  -- sql/318 (DEC-548): o pedido de mensagem que ainda esperava na fila não sai mais. Antes, continuava "na fila" sem o texto e com a
  -- conversa, e o 28 mandava uma mensagem vazia a quem pediu para sair. A conversa também sai do registro.
  UPDATE api_envios SET status = 'recusada', motivo = 'paciente excluído'
   WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id AND status = 'na_fila';
  UPDATE api_envios SET paciente_id = NULL, telefone = '', texto = '', conversa_id = NULL WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
  IF v_chave IS NOT NULL THEN
    DELETE FROM fila_espera WHERE cliente_id = p_cliente_id AND rx_tel_chave(telefone) = v_chave AND rx_texto_busca(nome) = rx_texto_busca(p.nome);
    IF NOT EXISTS (SELECT 1 FROM pacientes q WHERE q.cliente_id = p_cliente_id AND q.paciente_id <> p_paciente_id AND rx_tel_chave(q.telefone) = v_chave) THEN
      DELETE FROM documentos_recebidos WHERE cliente_id = p_cliente_id AND rx_tel_chave(telefone) = v_chave;
      GET DIAGNOSTICS n_docs = ROW_COUNT;
      -- sql/069: os chamados de "Precisa de você" (sql/067) desse telefone (nome, telefone e motivo) saem junto.
      DELETE FROM atendimento_chamados WHERE cliente_id = p_cliente_id AND rx_tel_chave(telefone) = v_chave;
    ELSE
      SELECT count(*) INTO n_docs_ficam FROM documentos_recebidos WHERE cliente_id = p_cliente_id AND rx_tel_chave(telefone) = v_chave;
    END IF;
  END IF;
  -- sql/289 (DEC-511): os que tinham sido juntados a ele, para não voltarem com uma cópia do banco.
  INSERT INTO pacientes_exclusoes (cliente_id, paciente_id, origem)
    SELECT cliente_id, de_id, 'juntado' FROM pacientes_juntados WHERE cliente_id = p_cliente_id AND para_id = p_paciente_id;
  DELETE FROM pacientes_juntados WHERE cliente_id = p_cliente_id AND para_id = p_paciente_id;
  DELETE FROM pacientes WHERE paciente_id = p_paciente_id;
  INSERT INTO pacientes_exclusoes (cliente_id, paciente_id, origem) VALUES (p_cliente_id, p_paciente_id, COALESCE(NULLIF(btrim(p_origem), ''), 'painel'));
  PERFORM rx_aviso_registrar(p_cliente_id, 'paciente_excluido', p_origem, jsonb_build_object('paciente_id', p_paciente_id));
  RETURN jsonb_build_object('ok', true, 'consultas_anonimizadas', n_cons, 'documentos_apagados', n_docs, 'documentos_mantidos', n_docs_ficam);
END $function$;
