SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/214 · A falha dada por feita não volta a zero antes de fechar (DEC-397; DEC-391, sql/208).
-- O que é: a rx_central_falha_feita (sql/208) leva a sequência de sucessos da falha a 3, e o 01 a fecha na hora seguinte.
--   Mas, nessa hora do meio, outra falha do mesmo workflow 24 (outro tipo, rx_central_falha_registrar) ou uma rodada do 24
--   com erro no mesmo nó (rx_central_rodada_ok) voltava a sequência a zero, e a falha do e-mail, já resolvida, ficava
--   aberta até o próximo salvar daquela clínica. Agora a falha feita guarda o momento (feita_em, coluna nova), que nada
--   zera: o 01 fecha a falha com feita_em depois da última vez que ela falhou, como fecha a de 3 sucessos.
--   A mesma falha que se repete depois do feita_em (ultima_em maior) continua aberta, como antes.
--   rx_central_falha_feita: grava também o feita_em. rx_central_falhas_vigiar: cópia da do sql/192, com o feita_em no
--   "voltou a funcionar" (e a sequência vai a 3 ao fechar, para o estado "voltou" da Central).
-- Quem usa: o workflow 24 ("Fechar falha do e-mail (central)") e o 01 (de hora em hora).
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

ALTER TABLE central_falhas_estado ADD COLUMN IF NOT EXISTS feita_em timestamptz;
COMMENT ON COLUMN central_falhas_estado.feita_em IS 'Quando o trabalho que a falha pedia foi feito (rx_central_falha_feita, sql/208 e sql/214): nada zera; o 01 fecha a falha com o feita_em depois da última vez que ela falhou (DEC-397).';

CREATE OR REPLACE FUNCTION rx_central_falha_feita(p_workflow text, p_tipo text) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  -- Só a falha aberta desse workflow e desse tipo; a mesma regra de tamanho da rx_central_falha_registrar (sql/192).
  UPDATE central_falhas_estado SET sucessos = GREATEST(sucessos, 3), sucesso_em = now(), sucesso_execucao = NULL, feita_em = now()
   WHERE resolvida_em IS NULL AND workflow = left(COALESCE(p_workflow, ''), 120)
     AND tipo = left(COALESCE(NULLIF(trim(p_tipo), ''), 'erro'), 80) AND ultima_em < now();
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_central_falha_feita(text, text) IS 'Workflow 24 ("Fechar falha do e-mail (central)"): o trabalho que a falha aberta pedia foi feito (o e-mail de cobrança da clínica chegou ao Asaas); grava o feita_em, que nada zera, e o 01 fecha a falha na hora seguinte, com o "Voltou a funcionar" (DEC-391, sql/208; DEC-397, sql/214; o padrão da DEC-349, sql/192).';

-- rx_central_falhas_vigiar copiada do sql/192. Mudança (sql/214, DEC-397): o feita_em também fecha (o trecho marcado).
CREATE OR REPLACE FUNCTION rx_central_falhas_vigiar() RETURNS TABLE (evento text, falha_id bigint, workflow text, tipo text, vezes int)
LANGUAGE plpgsql AS $$
DECLARE f record;
BEGIN
  -- Voltou a funcionar: o mesmo workflow rodou 3 vezes seguidas com sucesso depois da última vez que falhou. Nunca por silêncio.
  -- sql/214 (DEC-397): ou o trabalho da falha foi feito depois da última vez que ela falhou (feita_em), mesmo que outra
  -- falha do workflow tenha zerado a sequência no meio.
  FOR f IN UPDATE central_falhas_estado e SET resolvida_em = now(),
                  sucessos = CASE WHEN e.feita_em > e.ultima_em THEN GREATEST(e.sucessos, 3) ELSE e.sucessos END
           WHERE e.resolvida_em IS NULL
             AND ((e.sucessos >= 3 AND e.sucesso_em > e.ultima_em) OR e.feita_em > e.ultima_em)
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
COMMENT ON FUNCTION rx_central_falhas_vigiar() IS 'Workflow 01, de hora em hora: a falha que voltou a funcionar (3 rodadas com sucesso seguidas depois da última falha, DEC-349, sql/192; ou o trabalho dela feito depois da última falha, o feita_em, DEC-397, sql/214) e a que continua (a cada 6 horas, só se se repetiu); a que não roda mais fica aberta, sem aviso; a do 02 fecha e continua em silêncio (DEC-346).';

SELECT rx_leitura_liberar();
