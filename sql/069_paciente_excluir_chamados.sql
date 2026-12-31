-- RXSync: a exclusão do paciente a pedido dele (LGPD) apaga também os chamados de "Precisa de você" (pente fino de 27/10).
-- O que é: a rx_paciente_excluir (sql/026) apaga o cadastro, a lista de espera e os documentos do telefone do paciente,
--   mas não conhecia a tabela atendimento_chamados (sql/067, S3), que guarda o nome, o telefone e o motivo de quem pediu
--   uma pessoa ou teve urgência. Depois da exclusão, esses dados ficavam até 30 dias no banco e até 48 horas em
--   Hoje › Precisa de você. Agora saem junto, com a mesma regra dos documentos: só quando nenhum outro paciente da
--   clínica usa o mesmo telefone (telefone de família fica, como os documentos).
-- Quem usa: workflow 24 (paciente_excluir, pela rx_paciente_painel).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE. Não cria tabela nem coluna.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_paciente_excluir (sql/026); só a linha marcada
--   "sql/069" entra.
-- Revert: rodar de novo a rx_paciente_excluir do sql/026.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- Exclusão a pedido do titular (LGPD): apaga o paciente e o que é dele; as consultas passadas ficam anônimas.
-- (cópia do sql/026; sql/069: os chamados de "Precisa de você" do mesmo telefone)
CREATE OR REPLACE FUNCTION rx_paciente_excluir(p_cliente_id text, p_paciente_id text, p_origem text DEFAULT 'painel')
RETURNS jsonb LANGUAGE plpgsql AS $$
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
  UPDATE api_envios SET paciente_id = NULL, telefone = '', texto = '' WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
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
  DELETE FROM pacientes_juntados WHERE cliente_id = p_cliente_id AND para_id = p_paciente_id;
  DELETE FROM pacientes WHERE paciente_id = p_paciente_id;
  INSERT INTO pacientes_exclusoes (cliente_id, paciente_id, origem) VALUES (p_cliente_id, p_paciente_id, COALESCE(NULLIF(btrim(p_origem), ''), 'painel'));
  PERFORM rx_aviso_registrar(p_cliente_id, 'paciente_excluido', p_origem, jsonb_build_object('paciente_id', p_paciente_id));
  RETURN jsonb_build_object('ok', true, 'consultas_anonimizadas', n_cons, 'documentos_apagados', n_docs, 'documentos_mantidos', n_docs_ficam);
END $$;
