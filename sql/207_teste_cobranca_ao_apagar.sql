SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/207 · A clínica de teste da cobrança não fica apontando para uma clínica apagada (DEC-391, #66).
-- O que é: a rx_clinica_apagar (a cópia do sql/078) passa a conferir a central_config.cobranca_teste_cliente: se a chave
--   aponta para a clínica que está sendo apagada, ela volta a vazio, com uma linha no registro da Central (evento
--   cobranca_teste_cliente, com o "antes" e o motivo). O resto da função não muda; o que ela devolve ganha
--   cobranca_teste_limpa (true quando a chave foi limpa). Sem isso, depois da exclusão de uma clínica de teste da
--   cobrança, a chave ficaria apontando para um cadastro sem dados.
-- Quem usa: o workflow 25 (a exclusão do fim do teste, nó "Apagar dados"), o 31 (o fim do contrato) e a Central
--   ("Excluir agora", pela rx_clinica_apagar_ja do sql/093).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não além do que a função já apagava; só limpa a chave.
-- Função copiada (um SQL futuro que mexer nela parte desta versão): rx_clinica_apagar (sql/078); o que mudou está
--   marcado "sql/207".
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_clinica_apagar(p_cliente_id text) RETURNS json LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'::jsonb; n int;
BEGIN
  IF COALESCE(btrim(p_cliente_id), '') = '' THEN RAISE EXCEPTION 'rx_clinica_apagar: cliente vazio'; END IF;
  -- Asaas da clínica (sql/038): a chave cifrada e os links das consultas. O registro do aceite (aceites_documentos)
  -- fica, como o aceites_registro: é prova do contrato.
  DELETE FROM importacoes_agenda     WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('importacoes_agenda', n);
  DELETE FROM pagamentos_consulta    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pagamentos', n);
  DELETE FROM integracoes_pagamento  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao_pagamento', n);
  DELETE FROM respostas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('respostas', n);
  DELETE FROM perguntas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('perguntas', n);
  -- sql/078: as pendências da integração (as ligadas a uma consulta também sairiam com ela)
  DELETE FROM integracao_pendencias WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pendencias_integracao', n);
  DELETE FROM agendamentos          WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('agendamentos', n);
  DELETE FROM grade_horarios        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('grade', n);
  DELETE FROM fila_espera           WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('fila', n);
  DELETE FROM documentos_recebidos  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('documentos', n);
  DELETE FROM uso_mensagens         WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('uso', n);
  DELETE FROM integracoes_agenda    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao', n);
  DELETE FROM feriados_config       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('feriados', n);
  DELETE FROM grade_medicos         WHERE cliente_id = p_cliente_id;
  DELETE FROM funcoes_medico        WHERE cliente_id = p_cliente_id;
  DELETE FROM tipos_consulta        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('tipos', n);
  DELETE FROM medicos               WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('medicos', n);
  DELETE FROM relacionamento_envios WHERE cliente_id = p_cliente_id;
  DELETE FROM api_envios            WHERE cliente_id = p_cliente_id;
  DELETE FROM api_uso               WHERE cliente_id = p_cliente_id;
  DELETE FROM api_chaves            WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('chaves', n);
  DELETE FROM avisos_saida          WHERE cliente_id = p_cliente_id;
  DELETE FROM avisos_destinos       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos_destino', n);
  DELETE FROM clinica_ultimo_envio  WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes_juntados    WHERE cliente_id = p_cliente_id;
  -- pacientes_exclusoes fica (sql/047, DEC-105): é a prova de que o pedido do titular foi atendido, sem dado pessoal.
  DELETE FROM importacoes_pacientes WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes             WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pacientes', n);
  -- sql/207 (DEC-391): a clínica apagada era a clínica de teste da cobrança? A chave volta a vazio, com a linha no
  -- registro da Central (a mesma do "Usar como clínica de teste da cobrança", com o motivo).
  UPDATE central_config SET valor = '', atualizado_em = now()
   WHERE chave = 'cobranca_teste_cliente' AND btrim(COALESCE(valor, '')) = btrim(p_cliente_id);
  GET DIAGNOSTICS n = ROW_COUNT;
  IF n > 0 THEN
    PERFORM rx_central_registrar('cobranca_teste_cliente', jsonb_build_object('cliente_id', '', 'antes', btrim(p_cliente_id),
      'motivo', 'dados da clínica apagados (sql/207, DEC-391)'), '', 'rx_clinica_apagar', NULL);
  END IF;
  r := r || jsonb_build_object('cobranca_teste_limpa', n > 0);
  RETURN r::json;
END $$;
