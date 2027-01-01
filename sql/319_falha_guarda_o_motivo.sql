SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/319 · A falha guarda o motivo, sem dado de ninguém (DEC-552; completa a DEC-056 e a DEC-346).
-- O que é: o 01 guardava só o tipo do erro ("NodeOperationError"), e não dava para saber depois por que um workflow falhou.
--   Agora ele guarda também o motivo, escolhido de uma lista fechada do "Montar aviso" ("valor repetido (nome da regra)",
--   "data ou hora que não existe", "tempo esgotado"...). A mensagem crua continua fora: ela pode trazer dado de paciente.
--     1) central_falhas.motivo (coluna nova, uma por vez que falhou; 90 dias, como a linha);
--     2) rx_central_falha_registrar com 5 argumentos (o motivo por último); a de 4 chama a nova com o motivo vazio.
-- Quem usa: o workflow 01 (grava) e a leitura das falhas (rx_leitura_falhas, as últimas vezes).
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

ALTER TABLE central_falhas ADD COLUMN IF NOT EXISTS motivo text NOT NULL DEFAULT '';
COMMENT ON COLUMN central_falhas.motivo IS 'O motivo da falha, de uma lista fechada do workflow 01 (DEC-552, sql/319): no máximo com o nome de uma tabela, coluna, regra ou função do sistema; nunca a mensagem de erro nem dado de paciente (DEC-056). Vazio = falha de antes do sql/319.';

CREATE OR REPLACE FUNCTION rx_central_falha_registrar(p_workflow text, p_no text, p_execucao text, p_tipo text, p_motivo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_wf text := left(COALESCE(p_workflow, ''), 120); v_tipo text := left(COALESCE(NULLIF(trim(p_tipo), ''), 'erro'), 80);
        v_id bigint; v_nova boolean;
BEGIN
  INSERT INTO central_falhas (workflow, no, execucao_id, motivo)
  VALUES (v_wf, left(COALESCE(p_no, ''), 120), left(COALESCE(p_execucao, ''), 40), left(COALESCE(p_motivo, ''), 160));
  INSERT INTO central_falhas_estado (workflow, tipo, no) VALUES (v_wf, v_tipo, left(COALESCE(p_no, ''), 120))
  ON CONFLICT (workflow, tipo) WHERE resolvida_em IS NULL
  DO UPDATE SET vezes = central_falhas_estado.vezes + 1, ultima_em = now(), sucessos = 0
  RETURNING id, (xmax = 0) INTO v_id, v_nova;
  -- Outra falha do mesmo workflow (outro tipo) também quebra a sequência das abertas dele.
  UPDATE central_falhas_estado SET sucessos = 0 WHERE resolvida_em IS NULL AND workflow = v_wf AND id <> v_id AND sucessos > 0;
  RETURN jsonb_build_object('id', v_id, 'nova', v_nova);
END $$;
COMMENT ON FUNCTION rx_central_falha_registrar(text, text, text, text, text) IS 'Workflow 01: grava a vez em central_falhas (com o motivo, DEC-552, sql/319) e a falha em central_falhas_estado; diz se ela abriu agora (nova), para avisar uma vez só (DEC-346, sql/189; DEC-349, sql/192).';

CREATE OR REPLACE FUNCTION rx_central_falha_registrar(p_workflow text, p_no text, p_execucao text, p_tipo text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_falha_registrar(p_workflow, p_no, p_execucao, p_tipo, ''::text);
$$;
COMMENT ON FUNCTION rx_central_falha_registrar(text, text, text, text) IS 'A de antes do sql/319: a de 5 argumentos, com o motivo vazio.';

SELECT rx_leitura_liberar();
