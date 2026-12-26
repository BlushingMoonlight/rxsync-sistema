SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/286 · O teste grátis que vence com o WhatsApp desconectado encerra como os outros (DEC-502).
-- O que é: a queda do WhatsApp para a assistente (ativo NAO, sql/177), e o workflow 25 só avisava e encerrava quem estava
-- com ativo SIM: o teste ficava "Ativo" para sempre, e o prazo de apagar os dados nunca começava.
--   1) cadastro.teste_encerrado_em (nova): o dia em que o teste passou a "Teste encerrado", gravado pelo gatilho
--      cadastro_teste_encerrado; vazio quando sai dessa situação. Quem já estava encerrado antes deste SQL fica vazio;
--   2) rx_parada_pela_conexao(c): a assistente está parada só porque o WhatsApp desconectou (a pausa_conexao_em, sem
--      nenhuma pausa de propósito). Quem está pausado de propósito não entra: o 25 não encerra, como antes;
--   3) rx_teste_ultimo_dia(c): o dia de que contam os 15 dias da exclusão. Encerrado na data: o trial_fim, como antes.
--      Encerrado com atraso: a véspera do encerramento, nunca uma data que já passou;
--   4) quem conta os 15 dias passa a usar a mesma regra: a etapa do lead (rx_clinica_etapa_codigo), o CRM
--      (rx_crm_pessoas) e a indicação (rx_indicacao_rodada);
--   5) a Central: o teste em curso com o WhatsApp desconectado aparece nos testes do Início e do Financeiro
--      (rx_central_tela_inicio_base, rx_central_tela_dinheiro_ind), e o "Estender o teste" de quem encerrou desconectado
--      não diz que a assistente voltou: ela volta quando o WhatsApp reconectar (rx_central_cliente).
-- Quem usa: os workflows 25 ("Ler cadastros") e 30 ("Ler cadastros"), a Central (04) e a Maria (49).
-- Funções mudadas só no trecho (um SQL futuro parte da versão do banco): as seis dos itens 4 e 5.
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE; o trecho já trocado é pulado). Apaga dado: não.
-- =====================================================================================================================

-- ============================================================ 1) o dia do encerramento
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS teste_encerrado_em text NOT NULL DEFAULT '';   -- o dia em que o teste grátis encerrou (AAAA-MM-DD, São Paulo)
COMMENT ON COLUMN cadastro.teste_encerrado_em IS 'O dia em que o teste grátis passou a "Teste encerrado" (AAAA-MM-DD, São Paulo), gravado pelo gatilho cadastro_teste_encerrado; vazio fora dessa situação e em quem encerrou antes do sql/286 (DEC-502). O prazo de apagar os dados: rx_teste_ultimo_dia.';

CREATE OR REPLACE FUNCTION rx_cadastro_teste_encerrado() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF btrim(COALESCE(NEW.status, '')) <> 'Teste encerrado' THEN NEW.teste_encerrado_em := '';
  ELSIF btrim(COALESCE(OLD.status, '')) <> 'Teste encerrado' THEN NEW.teste_encerrado_em := to_char(rx_central_hoje(), 'YYYY-MM-DD');
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_cadastro_teste_encerrado() IS 'Gatilho do cadastro: grava o dia em que a clínica passa a "Teste encerrado", por qualquer caminho, e limpa quando ela sai (sql/286, DEC-502).';
DROP TRIGGER IF EXISTS cadastro_teste_encerrado ON cadastro;
CREATE TRIGGER cadastro_teste_encerrado BEFORE UPDATE OF status ON cadastro FOR EACH ROW EXECUTE FUNCTION rx_cadastro_teste_encerrado();

-- ============================================================ 2) parada só pela desconexão
CREATE OR REPLACE FUNCTION rx_parada_pela_conexao(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT upper(btrim(COALESCE(c.ativo, ''))) <> 'SIM' AND btrim(COALESCE(c.data_golive, '')) <> ''
     AND btrim(COALESCE(c.pausa_conexao_em, '')) <> '' AND btrim(COALESCE(c.pausa_central_em, '')) = ''
     AND btrim(COALESCE(c.pausa_pedido_em, '')) = '' AND btrim(COALESCE(c.pausa_painel_em, '')) = '';
$$;
COMMENT ON FUNCTION rx_parada_pela_conexao(cadastro) IS 'A assistente está parada só porque o WhatsApp desconectou (sql/177), sem nenhuma pausa de propósito, em qualquer situação da conta. Quem usa: o 25 (o aviso e o fim do teste) e a Central (sql/286, DEC-502).';

-- ============================================================ 3) de que dia contam os 15 dias
CREATE OR REPLACE FUNCTION rx_teste_ultimo_dia(c cadastro) RETURNS date LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_central_dia(c.trial_fim) IS NULL THEN NULL
              WHEN btrim(COALESCE(c.status, '')) = 'Teste encerrado' THEN GREATEST(rx_central_dia(c.trial_fim), rx_central_dia(c.teste_encerrado_em) - 1)
              ELSE rx_central_dia(c.trial_fim) END;
$$;
COMMENT ON FUNCTION rx_teste_ultimo_dia(cadastro) IS 'O dia de que contam os 15 dias depois do fim do teste: o trial_fim ou, no teste encerrado com atraso, a véspera do encerramento (o 25 encerra no dia seguinte ao último). Vazio sem o trial_fim. Quem usa: o 25 (a exclusão), o 30 (a cobrança), a etapa do lead, o CRM e a indicação (sql/286, DEC-502).';

-- ============================================================ 4) e 5) os trechos
DO $patch$
DECLARE
  -- a função, o trecho de hoje, o trecho novo e quantas vezes o de hoje aparece
  t text[]; v_def text;
  trocas text[][] := ARRAY[
    ARRAY['rx_clinica_etapa_codigo(cadastro)', 'COALESCE(rx_maria_data(c.trial_fim) < rx_central_hoje() - 15, true)',
          'COALESCE(rx_teste_ultimo_dia(c) < rx_central_hoje() - 15, true)', '1'],
    ARRAY['rx_crm_pessoas(bigint)', '(rx_central_dia((q.c).trial_fim) + 16)', '(rx_teste_ultimo_dia(q.c) + 16)', '1'],
    ARRAY['rx_indicacao_rodada()', 'COALESCE(c.trial_fim, '''') ~ ''^\d{4}-\d{2}-\d{2}'' AND left(c.trial_fim, 10)::date + 15 < rx_indicacao_hoje()',
          'COALESCE(rx_teste_ultimo_dia(c) + 15 < rx_indicacao_hoje(), false)', '1'],
    ARRAY['rx_central_tela_dinheiro_ind()', 'upper(btrim(c.ativo)) = ''SIM'' AS ligado,',
          'upper(btrim(c.ativo)) = ''SIM'' AS ligado, btrim(c.status) = ''Ativo'' AND rx_parada_pela_conexao(c) AS caiu,', '1'],
    ARRAY['rx_central_tela_dinheiro_ind()', 'modal = ''teste'' AND ligado)', 'modal = ''teste'' AND (ligado OR caiu))', '2'],
    ARRAY['rx_central_tela_inicio_base()', 'upper(btrim(c.ativo)) = ''SIM'' AS ligado,',
          'upper(btrim(c.ativo)) = ''SIM'' AS ligado, btrim(c.status) = ''Ativo'' AND rx_parada_pela_conexao(c) AS caiu,', '1'],
    ARRAY['rx_central_tela_inicio_base()', 'modal = ''teste'' AND ligado)', 'modal = ''teste'' AND (ligado OR caiu))', '1'],
    ARRAY['rx_central_cliente(text,jsonb,bigint,text,text)', 'THEN jsonb_build_object(''status'', ''Ativo'', ''ativo'', ''SIM'') ELSE ''{}'' END;
    PERFORM',
          'THEN jsonb_build_object(''status'', ''Ativo'', ''ativo'', CASE WHEN rx_parada_pela_conexao(c) THEN c.ativo ELSE ''SIM'' END) ELSE ''{}'' END;   -- sql/286: desconectada, volta ao reconectar
    PERFORM', '1'],
    ARRAY['rx_central_cliente(text,jsonb,bigint,text,text)', 'CASE WHEN btrim(c.status) = ''Teste encerrado'' THEN '' A assistente voltou a atender.'' ELSE '''' END',
          'CASE WHEN btrim(c.status) <> ''Teste encerrado'' THEN '''' WHEN rx_parada_pela_conexao(c) THEN '' A assistente volta quando o WhatsApp da clínica reconectar.'' ELSE '' A assistente voltou a atender.'' END', '1']];
BEGIN
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_def := pg_get_functiondef(t[1]::regprocedure);
    IF position(t[3] IN v_def) > 0 THEN CONTINUE; END IF;
    IF (length(v_def) - length(replace(v_def, t[2], ''))) / length(t[2]) <> t[4]::int THEN
      RAISE EXCEPTION 'sql/286: o trecho não apareceu % vez(es) na %; nada foi mudado', t[4], t[1];
    END IF;
    EXECUTE replace(v_def, t[2], t[3]);
  END LOOP;
END $patch$;

-- A coluna nova entra na leitura do orquestrador (sql/194, DEC-355).
SELECT rx_leitura_liberar();
