SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/178 · Todas as clínicas no Claude com a chave ia_claude_todas, sem esperar os Termos v14 (DEC-332, muda a DEC-321).
-- O que é:
--   1) rx_ia_escolher (cópia da do sql/168): no 10 e no 13, a chave ia_claude_todas basta; a rx_ia_claude_termos_ok sai
--      do caminho (decisão do Jean de 10/12/2026, ciente do risco escrito na DEC-332). A ia_claude_interna, a Central
--      (06), a reserva OpenAI (o crédito acabado liga a reserva e tudo vai à OpenAI, marcado "reserva": true), os modelos,
--      os esforços e o "na dúvida, a OpenAI" ficam como no sql/168;
--   2) a descrição da chave ia_claude_todas em Mais › Ajustes da Central deixa de dizer que cada clínica espera os
--      Termos v14 (o valor da chave não muda: quem ligou, continua ligada).
-- A rx_ia_claude_termos_ok (sql/168) fica no banco, sem uso na escolha; os Termos v14, o aviso de 30 dias (workflow 25)
--   e o aceite pelo WhatsApp (sql/169) seguem como estão. Nada aqui muda a Política nem os Termos, nem manda aviso.
-- Quem usa: o workflow 08 ("Escolher o provedor").
-- Funções copiadas (um SQL futuro que mexer nela parte desta versão): rx_ia_escolher (sql/168); só o trecho marcado
--   "sql/178" muda.
-- Pode rodar de novo: sim (CREATE OR REPLACE; o UPDATE grava o mesmo texto).
-- Revert: rodar de novo a rx_ia_escolher do sql/168 (a clínica sem os Termos v14 volta à OpenAI na mensagem seguinte).
-- =====================================================================================================================

-- ============================================================ 1) quem responde
-- Quem responde: {"provedor": "claude"|"openai", "modelo", "esforco", "reserva"}. p_origem: 06, 10 ou 13. Nunca dá erro
-- (na dúvida, a OpenAI).
CREATE OR REPLACE FUNCTION rx_ia_escolher(p_cliente text, p_origem text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_reserva boolean := rx_ia_reserva_ligada();
  v_interna boolean := upper(btrim(rx_central_cfg('ia_claude_interna'))) = 'SIM';
  v_todas boolean := upper(btrim(rx_central_cfg('ia_claude_todas'))) = 'SIM';
  v_cli_interna boolean := EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = COALESCE(p_cliente, '') AND upper(btrim(COALESCE(interna, ''))) = 'SIM');
  v_claude boolean;
BEGIN
  IF p_origem = '06' THEN v_claude := v_interna OR v_todas;
  ELSIF p_origem IN ('10', '13') THEN
    -- sql/178 (DEC-332): a ia_claude_todas basta, sem a rx_ia_claude_termos_ok.
    v_claude := (v_interna AND v_cli_interna) OR v_todas;
  ELSE v_claude := false;
  END IF;
  IF v_claude AND NOT v_reserva THEN
    -- O Sonnet 5.5 nas três (conversa com ferramentas); o esforço baixo na conversa com o paciente e com o dono, o médio
    -- na Central (várias consultas antes de responder). O Haiku 5.5 fica para as tarefas simples (o 09 confere com ele).
    RETURN jsonb_build_object('provedor', 'claude', 'modelo', 'claude-sonnet-5-5', 'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false);
  END IF;
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-5.6-luna', 'esforco', 'none', 'reserva', v_claude AND v_reserva);
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-5.6-luna', 'esforco', 'none', 'reserva', false);
END $$;
COMMENT ON FUNCTION rx_ia_escolher(text, text) IS 'Quem responde a chamada da IA (sql/168, DEC-321; sql/178, DEC-332): o Claude (Sonnet 5.5) com as chaves ia_claude_interna (a clínica interna e a Central) ou ia_claude_todas (todas as clínicas e a Central, sem esperar os Termos v14), fora da reserva; senão, a OpenAI. Com a reserva ligada, quem iria ao Claude vai à OpenAI, marcado "reserva". Quem usa: workflow 08 ("Escolher o provedor").';

-- ============================================================ 2) a descrição da chave
UPDATE central_config
   SET descricao = 'IA no Claude (DEC-321, DEC-332), segundo passo: todas as clínicas respondem pelo Claude, com a OpenAI de reserva. Ligada, vale para todas na hora, sem esperar o aceite dos Termos v14'
 WHERE chave = 'ia_claude_todas';
