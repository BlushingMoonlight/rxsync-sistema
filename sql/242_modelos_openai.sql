-- =====================================================================================================================
-- sql/242 · Os modelos atuais da OpenAI: o GPT-6 Luna e o GPT-Transcribe (DEC-432; decisão do Jean de 21/12/2026).
-- O que é:
--   1) rx_ia_escolher (cópia da do sql/241): a OpenAI (a reserva do Claude e o "na dúvida") passa de gpt-5.6-luna a
--      gpt-6-luna. As chaves, o Claude Sonnet 5.6 e os esforços ficam como estavam;
--   2) os preços na central_config, no padrão do sql/239 e do sql/240 (ia_preco_<modelo>_<campo>): o GPT-6 Luna (0,10
--      entrada; 0,50 saída; 0,01 cache lido; 0,125 cache gravado, dólares por milhão de tokens, pedidos de até 272 mil
--      tokens) e o GPT-Transcribe (0,0045 dólar por minuto de áudio). Fontes oficiais de 21/12/2026:
--      developers.openai.com/api/docs/models/gpt-6-luna e /api/docs/models/gpt-transcribe. Os preços do gpt-5.6-luna, do
--      gpt-4o-mini e do whisper-1 ficam, para as linhas da ia_uso de antes da troca;
--   3) rx_central_ia_modelo (do sql/061): o nome do modelo no pedido da IA da Central (o 06). O 08 não usa esse nome (o
--      modelo é dele); muda para o pedido não citar um modelo antigo;
--   4) o comentário da ia_uso.audio_segundos (de onde vêm os segundos agora).
-- Quem usa: o workflow 08 (a escolha), o 10 (o áudio e o documento), o 40 (o mini teste) e a Central › Métricas (os preços).
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_ia_escolher (sql/241) e
--   rx_central_ia_modelo (sql/061).
-- Pode rodar de novo: sim (CREATE OR REPLACE; ON CONFLICT DO NOTHING nas chaves). Apaga dado: não.
-- Revert: um SQL novo com a rx_ia_escolher do sql/241, junto com o revert dos workflows 08, 10 e 40. O modelo que o 08
--   manda à OpenAI está no próprio workflow; a escolha do banco só diz o provedor.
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
  -- sql/242 (DEC-432): o gpt-6-luna no lugar do gpt-5.6-luna, aqui e no erro.
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-6-luna', 'esforco', 'none', 'reserva', v_claude AND v_reserva);
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-6-luna', 'esforco', 'none', 'reserva', false);
END $$;
COMMENT ON FUNCTION rx_ia_escolher(text, text) IS 'Quem responde a chamada da IA (sql/168, DEC-321; sql/178, DEC-332; sql/241, DEC-431; sql/242, DEC-432): o Claude (Sonnet 5.6) com as chaves ia_claude_interna (a clínica interna e a Central) ou ia_claude_todas (todas as clínicas e a Central, sem esperar os Termos v14), fora da reserva; senão, a OpenAI (GPT-6 Luna). Com a reserva ligada, quem iria ao Claude vai à OpenAI, marcado "reserva". Quem usa: workflow 08 ("Escolher o provedor").';

-- ============================================================ 2) os preços
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('ia_preco_gpt-6-luna_entrada', '0.1', 'GPT-6 Luna: dólares por milhão de tokens de entrada, pedidos de até 272 mil tokens (DEC-432)', 1, true),
  ('ia_preco_gpt-6-luna_saida', '0.5', 'GPT-6 Luna: dólares por milhão de tokens de saída, com o raciocínio (DEC-432)', 1, true),
  ('ia_preco_gpt-6-luna_cache_leitura', '0.01', 'GPT-6 Luna: dólares por milhão de tokens lidos do cache (DEC-432)', 1, true),
  ('ia_preco_gpt-6-luna_cache_escrita', '0.125', 'GPT-6 Luna: dólares por milhão de tokens gravados no cache de 30 minutos (1,25x a entrada; DEC-432)', 1, true),
  ('ia_preco_gpt-transcribe_minuto', '0.0045', 'GPT-Transcribe (o áudio do 10): dólares por minuto de áudio (DEC-432)', 1, true)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 3) o nome no pedido da IA da Central
CREATE OR REPLACE FUNCTION rx_central_ia_modelo() RETURNS text LANGUAGE sql IMMUTABLE AS $$ SELECT 'gpt-6-luna'; $$;

-- ============================================================ 4) de onde vêm os segundos do áudio
COMMENT ON COLUMN ia_uso.audio_segundos IS 'Segundos de áudio transcrito (o gpt-transcribe, como o whisper-1 antes, cobra por minuto): o usage.seconds da OpenAI ou, sem ele, a duração medida no arquivo pelo "Medir o áudio" do 10. 0 nos modelos de texto (sql/240, DEC-430; sql/242, DEC-432).';
