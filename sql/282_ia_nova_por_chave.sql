-- =====================================================================================================================
-- sql/282 · Os modelos novos da IA por chave: o Claude Sonnet 5.6 na conversa e o GPT-6 Luna na reserva e no mini teste
-- (DEC-492; decisões do Jean de 21 e 23/12/2026). Junta o que seriam o sql/241 (#554) e o sql/242 (#557), que não saíram.
-- O que é:
--   1) duas chaves em Mais › Ajustes da Central, desligadas: a ia_nova (a clínica interna, a IA da Central e o mini teste do
--      site) e a ia_nova_todas (estende a ia_nova a todas as clínicas; sozinha, não faz nada). Desligar a ia_nova volta
--      tudo aos modelos de antes na mensagem seguinte, sem publicar nada;
--   2) rx_ia_nova(cliente, origem): se esta chamada vai aos modelos novos. Na dúvida, não;
--   3) rx_ia_escolher (cópia da do sql/178): com a rx_ia_nova, o Claude passa ao claude-sonnet-5-6 e a OpenAI ao
--      gpt-6-luna, e a resposta ganha "nova" e "openai" (o modelo da reserva). Sem ela, a resposta é a mesma do sql/178,
--      letra por letra. As chaves ia_claude_*, a reserva e os esforços não mudam;
--   4) rx_ia_mini_teste_modelo(): o modelo do mini teste do site (o 40);
--   5) o preço do Claude Sonnet 5.6 (o mesmo do 5.5), para o custo do mês. O do GPT-6 Luna já entrou no sql/244.
-- Quem usa: os workflows 08 ("Escolher o provedor") e 40 ("Reservar mensagem"); a Central › Ajustes e › Métricas.
-- Funções copiadas (um SQL futuro que mexer nela parte desta versão): rx_ia_escolher (sql/178); só o marcado "sql/282" muda.
-- Pode rodar de novo: sim (CREATE OR REPLACE; ON CONFLICT DO NOTHING: não religa nem desliga chave). Apaga dado: não.
-- Revert: desligar a ia_nova (volta tudo ao Sonnet 5.5 e ao GPT-5.6 Luna na mensagem seguinte).
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) as chaves e 5) o preço
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('ia_nova', 'NAO', 'IA nova: a clínica de teste, a IA da Central e o teste ao vivo do site usam os modelos novos. PARA VOLTAR TUDO ao de antes, desligue só esta: vale na mensagem seguinte, para todas', 4, false),
  ('ia_nova_todas', 'NAO', 'IA nova para todas as clínicas: só vale com a ia_nova ligada. Ligue depois do teste', 4, false),
  ('ia_preco_claude-sonnet-5-6_entrada', '2', 'Claude Sonnet 5.6: dólares por milhão de tokens de entrada (DEC-492)', 1, true),
  ('ia_preco_claude-sonnet-5-6_saida', '10', 'Claude Sonnet 5.6: dólares por milhão de tokens de saída, com o raciocínio (DEC-492)', 1, true),
  ('ia_preco_claude-sonnet-5-6_cache_leitura', '0.1', 'Claude Sonnet 5.6: dólares por milhão de tokens lidos do cache (DEC-492)', 1, true),
  ('ia_preco_claude-sonnet-5-6_cache_escrita', '2.5', 'Claude Sonnet 5.6: dólares por milhão de tokens gravados no cache de 5 minutos (DEC-492)', 1, true)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 2) esta chamada vai aos modelos novos?
CREATE OR REPLACE FUNCTION rx_ia_nova(p_cliente text, p_origem text) RETURNS boolean LANGUAGE plpgsql STABLE AS $$
BEGIN
  IF COALESCE(p_origem, '') NOT IN ('06', '10', '13', '40') THEN RETURN false; END IF;
  -- A ia_nova é a chave geral: desligada, nada vai aos modelos novos.
  IF upper(btrim(COALESCE(rx_central_cfg('ia_nova'), ''))) <> 'SIM' THEN RETURN false; END IF;
  IF upper(btrim(COALESCE(rx_central_cfg('ia_nova_todas'), ''))) = 'SIM' THEN RETURN true; END IF;
  -- O primeiro passo: nenhum paciente de cliente de verdade.
  RETURN p_origem IN ('06', '40') OR EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = COALESCE(p_cliente, '')
           AND (upper(btrim(COALESCE(interna, ''))) = 'SIM' OR cliente_id = 'CLI-000'));
EXCEPTION WHEN others THEN RETURN false;
END $$;
COMMENT ON FUNCTION rx_ia_nova(text, text) IS 'Esta chamada da IA vai aos modelos novos? (sql/282, DEC-492) Só com a ia_nova ligada (a chave geral): com a ia_nova_todas também, sempre; sem ela, só a clínica interna (interna = SIM ou a CLI-000), a IA da Central (06) e o mini teste (40). Nunca dá erro: na dúvida, false. Quem usa: rx_ia_escolher e rx_ia_mini_teste_modelo.';

-- ============================================================ 3) quem responde
-- Quem responde: {"provedor": "claude"|"openai", "modelo", "esforco", "reserva"}; nos modelos novos, também "nova" e
-- "openai" (o modelo da reserva). p_origem: 06, 10 ou 13. Nunca dá erro (na dúvida, a OpenAI).
CREATE OR REPLACE FUNCTION rx_ia_escolher(p_cliente text, p_origem text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_reserva boolean := rx_ia_reserva_ligada();
  v_interna boolean := upper(btrim(rx_central_cfg('ia_claude_interna'))) = 'SIM';
  v_todas boolean := upper(btrim(rx_central_cfg('ia_claude_todas'))) = 'SIM';
  v_cli_interna boolean := EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = COALESCE(p_cliente, '') AND upper(btrim(COALESCE(interna, ''))) = 'SIM');
  v_claude boolean;
  -- sql/282 (DEC-492): os modelos novos, pela chave.
  v_nova boolean := rx_ia_nova(p_cliente, p_origem);
  v_mais jsonb := CASE WHEN v_nova THEN '{"nova": true, "openai": "gpt-6-luna"}'::jsonb ELSE '{}'::jsonb END;
BEGIN
  IF p_origem = '06' THEN v_claude := v_interna OR v_todas;
  ELSIF p_origem IN ('10', '13') THEN
    -- sql/178 (DEC-332): a ia_claude_todas basta, sem a rx_ia_claude_termos_ok.
    v_claude := (v_interna AND v_cli_interna) OR v_todas;
  ELSE v_claude := false;
  END IF;
  IF v_claude AND NOT v_reserva THEN
    -- O Sonnet nas três (conversa com ferramentas); o esforço baixo na conversa com o paciente e com o dono, o médio na
    -- Central (várias consultas antes de responder). O Haiku 5.5 fica para as tarefas simples (o 09 confere com ele).
    RETURN jsonb_build_object('provedor', 'claude', 'modelo', CASE WHEN v_nova THEN 'claude-sonnet-5-6' ELSE 'claude-sonnet-5-5' END,
      'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false) || v_mais;
  END IF;
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', CASE WHEN v_nova THEN 'gpt-6-luna' ELSE 'gpt-5.6-luna' END,
    'esforco', 'none', 'reserva', v_claude AND v_reserva) || v_mais;
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-5.6-luna', 'esforco', 'none', 'reserva', false);
END $$;
COMMENT ON FUNCTION rx_ia_escolher(text, text) IS 'Quem responde a chamada da IA (sql/168, DEC-321; sql/178, DEC-332; sql/282, DEC-492): o Claude com as chaves ia_claude_interna (a clínica interna e a Central) ou ia_claude_todas (todas), fora da reserva; senão, a OpenAI. O modelo: Sonnet 5.5 e GPT-5.6 Luna, ou, quando a rx_ia_nova deixa (as chaves ia_nova e ia_nova_todas), Sonnet 5.6 e GPT-6 Luna, com "nova" e "openai" na resposta. Com a reserva ligada, quem iria ao Claude vai à OpenAI, marcado "reserva". Quem usa: workflow 08 ("Escolher o provedor").';

-- ============================================================ 4) o mini teste do site
CREATE OR REPLACE FUNCTION rx_ia_mini_teste_modelo() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_ia_nova('', '40') THEN 'gpt-6-luna' ELSE 'gpt-5.6-luna' END;
$$;
COMMENT ON FUNCTION rx_ia_mini_teste_modelo() IS 'O modelo do mini teste do site (sql/282, DEC-492): o gpt-6-luna com a ia_nova; senão, o gpt-5.6-luna. Quem usa: workflow 40 ("Reservar mensagem").';
