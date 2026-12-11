SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/192 · A falha só "Voltou a funcionar" depois de 3 rodadas com sucesso seguidas do mesmo workflow, nunca por silêncio (DEC-349).
-- O que é: a decisão do Jean de 11/12/2026 ("tem de funcionar direito"): o sql/189 dava a falha por resolvida depois de
--   6 horas sem repetir, e um workflow diário que falha todo dia mandava "Voltou a funcionar" toda manhã sem ter voltado.
--   Agora é o padrão dos monitores de rotina (Sentry Crons, com o recovery threshold; Healthchecks.io): o próprio workflow
--   avisa como rodou (os nós "Conferir erros da rodada" e "Registrar rodada com sucesso", o último ramo de cada gatilho), e
--   só 3 rodadas com sucesso seguidas, sem falha no meio, fecham a falha (como a Maria). Aqui:
--     1) central_falhas_estado.sucessos, sucesso_em e sucesso_execucao: as rodadas com sucesso seguidas desde a última
--        falha, a última delas e o número da execução dela (cada execução conta uma vez só);
--     2) rx_central_rodada_ok(workflow, execução, teve_erro): sem erro, soma 1 nas falhas abertas do workflow; com o erro
--        de um nó que "continua se falhar", volta a zero (não é sucesso de verdade). Sem falha aberta, não faz nada;
--     3) rx_central_falha_registrar (substitui a do sql/189): a falha que se repete volta a sequência a zero;
--     4) rx_central_falhas_vigiar (substitui a do sql/189): de hora em hora, fecha só a que teve 3 sucessos seguidos
--        depois da última falha ("Voltou a funcionar", uma vez); a que continua avisa a cada 6 horas só se se repetiu
--        depois do último aviso; a que não roda mais fica aberta, sem aviso nenhum (nem lembrete sem fim).
--   O sucesso não vem da API de execuções do n8n: os workflows não guardam as execuções com sucesso
--   (saveDataSuccessExecution "none", DEC-056 e DEC-145) e o n8n não tem credencial da própria API.
-- Quem usa: o workflow 01 (registrar e vigiar) e os workflows com o nó "Registrar rodada com sucesso" (rx_central_rodada_ok).
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================

-- ============================================================ 1) as rodadas com sucesso seguidas
ALTER TABLE central_falhas_estado ADD COLUMN IF NOT EXISTS sucessos int NOT NULL DEFAULT 0;
ALTER TABLE central_falhas_estado ADD COLUMN IF NOT EXISTS sucesso_em timestamptz;
ALTER TABLE central_falhas_estado ADD COLUMN IF NOT EXISTS sucesso_execucao text;
COMMENT ON COLUMN central_falhas_estado.sucessos IS 'Rodadas com sucesso seguidas do mesmo workflow desde a última falha (rx_central_rodada_ok); volta a zero quando ela se repete ou quando um nó que "continua se falhar" falha; 3, o 01 fecha a falha (DEC-349, sql/192).';
COMMENT ON COLUMN central_falhas_estado.sucesso_em IS 'A última rodada com sucesso contada (DEC-349, sql/192).';
COMMENT ON COLUMN central_falhas_estado.sucesso_execucao IS 'O número da execução do n8n da última rodada contada: a mesma execução não conta duas vezes (DEC-349, sql/192).';
COMMENT ON COLUMN central_falhas_estado.resolvida_em IS 'Quando voltou a funcionar: o 01 viu 3 rodadas com sucesso seguidas depois da última falha (DEC-349, sql/192; até o sql/189, 6 horas sem repetir); vazio = aberta.';
COMMENT ON TABLE central_falhas_estado IS 'Uma linha por falha de workflow (workflow e tipo), aberta até o mesmo workflow rodar 3 vezes seguidas com sucesso depois dela (DEC-346 e DEC-349; sql/189 e sql/192). Sem a mensagem de erro.';

-- ============================================================ 2) o workflow avisa como rodou
CREATE OR REPLACE FUNCTION rx_central_rodada_ok(p_workflow text, p_execucao text, p_erro boolean) RETURNS int LANGUAGE plpgsql AS $$
DECLARE v_wf text := left(COALESCE(p_workflow, ''), 120); v_ex text := left(COALESCE(p_execucao, ''), 40); n int;
BEGIN
  IF COALESCE(p_erro, true) THEN
    -- Um nó que "continua se falhar" falhou: a rodada não é sucesso, e a sequência volta a zero.
    UPDATE central_falhas_estado SET sucessos = 0 WHERE resolvida_em IS NULL AND workflow = v_wf AND sucessos > 0;
    RETURN 0;
  END IF;
  UPDATE central_falhas_estado SET sucessos = sucessos + 1, sucesso_em = now(), sucesso_execucao = NULLIF(v_ex, '')
   WHERE resolvida_em IS NULL AND workflow = v_wf AND ultima_em < now()
     AND (v_ex = '' OR sucesso_execucao IS DISTINCT FROM v_ex);
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_central_rodada_ok(text, text, boolean) IS 'O nó "Registrar rodada com sucesso" (depois do "Conferir erros da rodada", o último ramo de cada gatilho): soma 1 nas falhas abertas do workflow, uma vez por execução; com erro de um nó que "continua se falhar", volta a zero (DEC-349, sql/192).';

-- ============================================================ 3) a falha que se repete volta a sequência a zero
CREATE OR REPLACE FUNCTION rx_central_falha_registrar(p_workflow text, p_no text, p_execucao text, p_tipo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_wf text := left(COALESCE(p_workflow, ''), 120); v_tipo text := left(COALESCE(NULLIF(trim(p_tipo), ''), 'erro'), 80);
        v_id bigint; v_nova boolean;
BEGIN
  INSERT INTO central_falhas (workflow, no, execucao_id) VALUES (v_wf, left(COALESCE(p_no, ''), 120), left(COALESCE(p_execucao, ''), 40));
  INSERT INTO central_falhas_estado (workflow, tipo, no) VALUES (v_wf, v_tipo, left(COALESCE(p_no, ''), 120))
  ON CONFLICT (workflow, tipo) WHERE resolvida_em IS NULL
  DO UPDATE SET vezes = central_falhas_estado.vezes + 1, ultima_em = now(), sucessos = 0
  RETURNING id, (xmax = 0) INTO v_id, v_nova;
  -- Outra falha do mesmo workflow (outro tipo) também quebra a sequência das abertas dele.
  UPDATE central_falhas_estado SET sucessos = 0 WHERE resolvida_em IS NULL AND workflow = v_wf AND id <> v_id AND sucessos > 0;
  RETURN jsonb_build_object('id', v_id, 'nova', v_nova);
END $$;
COMMENT ON FUNCTION rx_central_falha_registrar(text, text, text, text) IS 'Workflow 01: grava a vez em central_falhas e a falha em central_falhas_estado; diz se ela abriu agora (nova), para avisar uma vez só (DEC-346, sql/189); a repetida volta a zero as rodadas com sucesso seguidas (DEC-349, sql/192).';

-- ============================================================ 4) o 01, de hora em hora
CREATE OR REPLACE FUNCTION rx_central_falhas_vigiar() RETURNS TABLE (evento text, falha_id bigint, workflow text, tipo text, vezes int)
LANGUAGE plpgsql AS $$
DECLARE f record;
BEGIN
  -- Voltou a funcionar: o mesmo workflow rodou 3 vezes seguidas com sucesso depois da última vez que falhou. Nunca por silêncio.
  FOR f IN UPDATE central_falhas_estado e SET resolvida_em = now()
           WHERE e.resolvida_em IS NULL AND e.sucessos >= 3 AND e.sucesso_em > e.ultima_em
           RETURNING e.id, e.workflow, e.tipo, e.vezes LOOP
    IF f.workflow NOT LIKE '02 - %' THEN
      evento := 'falha_voltou'; falha_id := f.id; workflow := f.workflow; tipo := f.tipo; vezes := f.vezes; RETURN NEXT;
    END IF;
  END LOOP;
  -- A que se repetiu depois do último aviso, feito há 6 horas ou mais, continua. Sem repetir, nada (nem lembrete).
  FOR f IN UPDATE central_falhas_estado e SET avisada_em = now()
           WHERE e.resolvida_em IS NULL AND e.ultima_em > COALESCE(e.avisada_em, e.primeira_em)
             AND COALESCE(e.avisada_em, e.primeira_em) <= now() - interval '5 hours 55 minutes'
           RETURNING e.id, e.workflow, e.tipo, e.vezes LOOP
    IF f.workflow NOT LIKE '02 - %' THEN
      evento := 'falha_continua'; falha_id := f.id; workflow := f.workflow; tipo := f.tipo; vezes := f.vezes; RETURN NEXT;
    END IF;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_central_falhas_vigiar() IS 'Workflow 01, de hora em hora: a falha que voltou a funcionar (3 rodadas com sucesso seguidas depois da última falha, DEC-349, sql/192) e a que continua (a cada 6 horas, só se se repetiu); a que não roda mais fica aberta, sem aviso; a do 02 fecha e continua em silêncio (DEC-346).';
