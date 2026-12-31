SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/127 · O teto geral do chat da Maria avisa o Jean, e o índice da contagem por hora (DEC-269).
-- O que é:
--   1) o índice chat_pedidos_criado_ix (criado_em): a contagem dos pedidos da última hora (o teto de 30, sql/126) deixa
--      de ler a tabela inteira. Sem CONCURRENTLY (o arquivo roda numa transação; a tabela é pequena);
--   2) a linha '45_teto' / 'ultimo' da estado_workflows: a última hora (de Brasília) em que o teto avisou, para avisar
--      uma vez por hora do relógio, no máximo (a contagem do teto é a da última hora corrida: num ataque que cruza a
--      virada da hora, chegam dois avisos com poucos minutos entre eles); se a linha sumir, o primeiro aviso a recria;
--   3) rx_chat_pedido_gravar (cópia da do sql/126): no primeiro "ocupado" de cada hora, volta com avisar = true (o 45
--      manda o aviso à Central, ao aparelho e ao e-mail do Jean, pelo 02). O aviso não vai à Maria (DEC-269).
-- Quem usa: o 45 (o chat).
-- Pode rodar de novo: sim (IF NOT EXISTS, ON CONFLICT DO NOTHING e CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) o índice da contagem por hora
CREATE INDEX IF NOT EXISTS chat_pedidos_criado_ix ON chat_pedidos (criado_em);
COMMENT ON INDEX chat_pedidos_criado_ix IS 'A contagem dos pedidos do chat da última hora (o teto geral de 30, sql/126 e sql/127).';

-- ============================================================ 2) a última hora em que o teto avisou
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('45_teto', 'ultimo', '{}'::jsonb)
ON CONFLICT (workflow, chave) DO NOTHING;

-- ============================================================ 3) o pedido do chat, com o aviso do teto
-- (cópia da versão valendo, do sql/126, com o aviso)
CREATE OR REPLACE FUNCTION rx_chat_pedido_gravar(p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_nome text := left(btrim(regexp_replace(COALESCE(p->>'nome', ''), '\s+', ' ', 'g')), 80);
  v_tel text := regexp_replace(COALESCE(p->>'telefone', ''), '\D', '', 'g');
  v_duvida text := left(btrim(COALESCE(p->>'duvida', '')), 1000);
  v_pagina text := NULLIF(left(regexp_replace(btrim(COALESCE(p->>'pagina', '')), '[?#].*$', ''), 200), '');
  v_rota text; v_id bigint; v_codigo text; v_evento uuid; v_hora text;
  v_texto constant text := 'Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela.';
BEGIN
  IF COALESCE(p->>'aceite_whatsapp', '') NOT IN ('true', 'SIM') THEN
    RETURN jsonb_build_object('ok', false, 'motivo', 'caixa');
  END IF;
  IF length(v_tel) IN (12, 13) AND left(v_tel, 2) = '55' THEN v_tel := substr(v_tel, 3); END IF;
  IF v_nome = '' OR v_duvida = '' OR length(v_tel) NOT IN (10, 11) OR (v_pagina IS NOT NULL AND v_pagina !~ '^/') THEN
    RETURN jsonb_build_object('ok', false, 'motivo', 'campos');
  END IF;
  -- Q-CM-5: até 3 pedidos por WhatsApp por hora, sem guardar o IP (a trava por telefone evita dois pedidos juntos passarem).
  PERFORM pg_advisory_xact_lock(hashtext('chat_pedidos:' || v_tel));
  IF (SELECT count(*) FROM chat_pedidos WHERE telefone = v_tel AND criado_em > now() - interval '1 hour') >= 3 THEN
    RETURN jsonb_build_object('ok', false, 'motivo', 'limite');
  END IF;
  -- sql/126: e até 30 pedidos por hora no total (números inventados não enchem Central › Avisos); a trava geral faz dois
  -- pedidos juntos contarem um depois do outro. Passou: "ocupado" (o site mostra "Não consegui enviar", com "Tentar de novo").
  PERFORM pg_advisory_xact_lock(hashtext('chat_pedidos:todos'));
  IF (SELECT count(*) FROM chat_pedidos WHERE criado_em > now() - interval '1 hour') >= 30 THEN
    -- sql/127 (DEC-269): o primeiro "ocupado" de cada hora (de Brasília) avisa: "avisar" vai ao 45 (a Central, o aparelho
    -- e o e-mail do Jean, pelo 02). Nenhum dado pessoal; nada vai à Maria.
    v_hora := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24');
    -- Se a linha sumir, o INSERT a recria (o aviso nunca para calado).
    INSERT INTO estado_workflows AS e (workflow, chave, valor) VALUES ('45_teto', 'ultimo', jsonb_build_object('hora', v_hora))
    ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now()
     WHERE e.valor->>'hora' IS DISTINCT FROM v_hora;
    IF FOUND THEN
      RETURN jsonb_build_object('ok', false, 'motivo', 'ocupado', 'avisar', true, 'hora', v_hora);
    END IF;
    RETURN jsonb_build_object('ok', false, 'motivo', 'ocupado', 'avisar', false);
  END IF;
  v_rota := CASE WHEN (rx_chat_estado()->>'maria')::boolean THEN 'maria' ELSE 'equipe' END;
  v_id := nextval('chat_pedidos_seq');
  v_codigo := 'CHAT-' || lpad(v_id::text, 3, '0');
  INSERT INTO chat_pedidos (id, codigo, pagina, utm_source, utm_medium, utm_campaign, nome, telefone, duvida,
                            aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto, rota)
  VALUES (v_id, v_codigo, v_pagina, NULLIF(left(btrim(COALESCE(p->>'utm_source', '')), 80), ''),
          NULLIF(left(btrim(COALESCE(p->>'utm_medium', '')), 80), ''), NULLIF(left(btrim(COALESCE(p->>'utm_campaign', '')), 80), ''),
          v_nome, v_tel, v_duvida, true, now(), v_texto, v_rota);
  IF v_rota = 'maria' THEN
    v_evento := rx_maria_evento('chat.iniciado', v_codigo);
    -- O evento não entrou (desligado no meio do caminho ou erro): o pedido vai à equipe, nunca se perde.
    IF v_evento IS NULL THEN v_rota := 'equipe'; UPDATE chat_pedidos SET rota = 'equipe' WHERE id = v_id; END IF;
  END IF;
  RETURN jsonb_build_object('ok', true, 'codigo', v_codigo, 'rota', v_rota, 'final', right(v_tel, 4));
END $$;
COMMENT ON FUNCTION rx_chat_pedido_gravar(jsonb) IS 'O 45: grava o pedido do chat (a caixa com o texto do servidor) e, com a Maria atendendo, o chat.iniciado na maria_saida na mesma transação; até 3 por WhatsApp e 30 no total por hora (sql/125 e sql/126, DEC-266); o primeiro "ocupado" de cada hora volta com avisar (sql/127, DEC-269).';

