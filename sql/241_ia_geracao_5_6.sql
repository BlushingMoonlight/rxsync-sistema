-- =====================================================================================================================
-- sql/241 · A IA da RXSync na geração 5.6 da Anthropic: o Claude Sonnet 5.6 no lugar do Sonnet 5.5 (DEC-431; decisão do
-- Jean de 21/12/2026).
-- O que é:
--   1) rx_ia_escolher (cópia da do sql/178): o modelo do Claude passa de claude-sonnet-5-5 a claude-sonnet-5-6. Só o
--      trecho marcado "sql/241" muda: as chaves (ia_claude_interna, ia_claude_todas), a Central (06), os esforços (baixo
--      no 10 e no 13, médio no 06), a reserva da OpenAI (gpt-5.6-luna) e o "na dúvida, a OpenAI" ficam como estavam;
--   2) o preço dos dois modelos da geração 5.6 na central_config, no padrão do sql/239 (ia_preco_<modelo>_<campo>, em
--      dólares por milhão de tokens), senão o custo do mês os põe em "sem preço": o Claude Sonnet 5.6 (2; 10; 0,10; 2,50)
--      e o Claude Opus 5.6 (4; 20; 0,20; 5), os mesmos da 5.5, pela página de preços oficial da Anthropic de 21/12/2026
--      (a gravação é a do cache de 5 minutos). O preço do Sonnet 5.5 fica (as linhas da ia_uso de antes da troca).
-- O Haiku continua o claude-haiku-5-5 (não há Haiku 5.6): a conferência do workflow 09 não muda.
-- Quem usa: o workflow 08 ("Escolher o provedor"; a rx_ia_uso_registrar e a Central › Métricas leem os preços).
-- Funções copiadas (um SQL futuro que mexer nela parte desta versão): rx_ia_escolher (sql/178).
-- Pode rodar de novo: sim (CREATE OR REPLACE; ON CONFLICT DO NOTHING nas chaves). Apaga dado: não.
-- Revert: rodar de novo a rx_ia_escolher do sql/178 (a próxima mensagem já vai ao Sonnet 5.5).
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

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
    -- sql/241 (DEC-431): o Sonnet 5.6 nas três (conversa com ferramentas); o esforço baixo na conversa com o paciente e
    -- com o dono, o médio na Central (várias consultas antes de responder). O Haiku 5.5 fica para as tarefas simples (o
    -- 09 confere com ele; não há Haiku 5.6).
    RETURN jsonb_build_object('provedor', 'claude', 'modelo', 'claude-sonnet-5-6', 'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false);
  END IF;
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-5.6-luna', 'esforco', 'none', 'reserva', v_claude AND v_reserva);
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-5.6-luna', 'esforco', 'none', 'reserva', false);
END $$;
COMMENT ON FUNCTION rx_ia_escolher(text, text) IS 'Quem responde a chamada da IA (sql/168, DEC-321; sql/178, DEC-332; sql/241, DEC-431): o Claude (Sonnet 5.6) com as chaves ia_claude_interna (a clínica interna e a Central) ou ia_claude_todas (todas as clínicas e a Central, sem esperar os Termos v14), fora da reserva; senão, a OpenAI. Com a reserva ligada, quem iria ao Claude vai à OpenAI, marcado "reserva". Quem usa: workflow 08 ("Escolher o provedor").';

-- ============================================================ 2) o preço da geração 5.6
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('ia_preco_claude-sonnet-5-6_entrada', '2', 'Claude Sonnet 5.6: dólares por milhão de tokens de entrada (DEC-429, DEC-431)', 1, true),
  ('ia_preco_claude-sonnet-5-6_saida', '10', 'Claude Sonnet 5.6: dólares por milhão de tokens de saída, com o raciocínio (DEC-429, DEC-431)', 1, true),
  ('ia_preco_claude-sonnet-5-6_cache_leitura', '0.1', 'Claude Sonnet 5.6: dólares por milhão de tokens lidos do cache (DEC-429, DEC-431)', 1, true),
  ('ia_preco_claude-sonnet-5-6_cache_escrita', '2.5', 'Claude Sonnet 5.6: dólares por milhão de tokens gravados no cache de 5 minutos (DEC-429, DEC-431)', 1, true),
  ('ia_preco_claude-opus-5-6_entrada', '4', 'Claude Opus 5.6: dólares por milhão de tokens de entrada (DEC-429, DEC-431)', 1, true),
  ('ia_preco_claude-opus-5-6_saida', '20', 'Claude Opus 5.6: dólares por milhão de tokens de saída, com o raciocínio (DEC-429, DEC-431)', 1, true),
  ('ia_preco_claude-opus-5-6_cache_leitura', '0.2', 'Claude Opus 5.6: dólares por milhão de tokens lidos do cache (DEC-429, DEC-431)', 1, true),
  ('ia_preco_claude-opus-5-6_cache_escrita', '5', 'Claude Opus 5.6: dólares por milhão de tokens gravados no cache de 5 minutos (DEC-429, DEC-431)', 1, true)
ON CONFLICT (chave) DO NOTHING;
