SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/126 · Dois acertos do chat da Maria (DEC-266), da revisão do código.
-- O que é:
--   1) rx_lead_fref(fonte, ref): a referência de cada fonte de um lead, com uma letra por fonte: p (pedido), t (teste),
--      c (cadastro) e h (chat). Antes, a letra era a primeira da fonte, e o chat saía "c-", a mesma do cadastro; o
--      link do e-mail (rx_lead_resolver) já usava "h-". A rx_leads e a rx_leads_marcas_limpar passam a usá-la, e as
--      marcas gravadas com "c-CHAT-" viram "h-CHAT-" (só as do chat: o cadastro usa CLI-NNN);
--   2) rx_chat_pedido_gravar: além dos 3 por WhatsApp por hora, um teto de 30 pedidos por hora no total.
-- Quem usa: o 04 (Leads), o 03 (a limpeza das marcas) e o 45 (o chat).
-- Pode rodar de novo: sim (CREATE OR REPLACE; o UPDATE só troca o que ainda está com "c-CHAT-").
-- =====================================================================================================================

-- ============================================================ 1) a letra de cada fonte
CREATE OR REPLACE FUNCTION rx_lead_fref(p_fonte text, p_ref text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_fonte WHEN 'pedido' THEN 'p' WHEN 'teste' THEN 't' WHEN 'chat' THEN 'h' ELSE 'c' END || '-' || p_ref
$$;
COMMENT ON FUNCTION rx_lead_fref(text, text) IS 'A referência de uma fonte de lead nas marcas e nos links: p- (pedido), t- (teste), c- (cadastro) ou h- (chat) e o código (sql/126).';

-- (cópia da versão valendo, do sql/124, com a rx_lead_fref)
CREATE OR REPLACE FUNCTION rx_leads()
 RETURNS TABLE (lead text, ultimo timestamptz, primeiro timestamptz, nome text, clinica text, telefone text, email text, origem text,
                fontes text[], aceite_whatsapp boolean, estado text, motivo text, marca_id bigint, marca_em timestamptz, cliente_id text,
                refs text[])
 LANGUAGE sql STABLE AS $$
  WITH f AS (SELECT x.*, rx_lead_fref(x.fonte, x.ref) AS fref FROM rx_leads_fontes() x),
  l AS (
    SELECT f.lead, max(f.criado_em) AS ultimo, min(f.criado_em) AS primeiro,
           (array_agg(f.nome ORDER BY f.criado_em DESC) FILTER (WHERE f.nome IS NOT NULL))[1] AS nome,
           (array_agg(f.clinica ORDER BY f.criado_em DESC) FILTER (WHERE f.clinica IS NOT NULL))[1] AS clinica,
           (array_agg(f.telefone ORDER BY f.criado_em DESC) FILTER (WHERE f.telefone IS NOT NULL))[1] AS telefone,
           (array_agg(f.email ORDER BY f.criado_em DESC) FILTER (WHERE f.email IS NOT NULL))[1] AS email,
           (array_agg(f.origem ORDER BY f.criado_em DESC) FILTER (WHERE f.origem IS NOT NULL))[1] AS origem,
           array_agg(DISTINCT f.fonte) AS fontes, bool_or(f.aceite_whatsapp) AS aceite_whatsapp, array_agg(DISTINCT f.fref) AS refs
      FROM f GROUP BY f.lead
  ),
  -- As chaves válidas de cada lead e de cada cliente (o telefone com 12 ou 13 dígitos, o e-mail com @), calculadas uma vez.
  lk AS (
    SELECT DISTINCT f.lead, v.k FROM f, LATERAL (VALUES (rx_lead_chave(f.telefone, NULL)), (rx_lead_chave(NULL, f.email))) v(k) WHERE v.k IS NOT NULL
  ),
  ck AS (
    SELECT DISTINCT c.cliente_id, v.k FROM cadastro c, LATERAL (VALUES (rx_lead_chave(c.telefone, NULL)), (rx_lead_chave(NULL, c.email))) v(k)
     WHERE v.k IS NOT NULL AND btrim(COALESCE(c.data_aceite, '')) <> '' AND btrim(COALESCE(c.status, '')) NOT IN ('Lead sem aceite', 'Dados apagados')
       AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
  ),
  cl AS (SELECT lk.lead, min(ck.cliente_id) AS cliente_id FROM lk JOIN ck ON ck.k = lk.k GROUP BY lk.lead),
  -- A marca mais nova que não foi desfeita, de qualquer fonte do lead.
  mk AS (
    SELECT DISTINCT ON (f.lead) f.lead, m.id, m.estado, m.motivo, m.criado_em
      FROM f JOIN leads_marcas m ON f.fref = ANY (m.fontes) AND m.desfeito_em IS NULL
     ORDER BY f.lead, m.criado_em DESC, m.id DESC
  )
  SELECT l.lead, l.ultimo, l.primeiro, l.nome, l.clinica, l.telefone, l.email, l.origem, l.fontes, l.aceite_whatsapp,
         CASE WHEN cl.cliente_id IS NOT NULL THEN 'encerrado'
              WHEN mk.id IS NOT NULL AND (mk.criado_em >= l.ultimo OR mk.motivo = 'parou') THEN mk.estado
              ELSE 'sem_resposta' END,
         CASE WHEN cl.cliente_id IS NOT NULL THEN 'cliente'
              WHEN mk.id IS NOT NULL AND (mk.criado_em >= l.ultimo OR mk.motivo = 'parou') THEN mk.motivo END,
         CASE WHEN cl.cliente_id IS NULL AND mk.id IS NOT NULL AND (mk.criado_em >= l.ultimo OR mk.motivo = 'parou') THEN mk.id END,
         CASE WHEN cl.cliente_id IS NULL AND mk.id IS NOT NULL AND (mk.criado_em >= l.ultimo OR mk.motivo = 'parou') THEN mk.criado_em END,
         cl.cliente_id, l.refs
    FROM l LEFT JOIN cl ON cl.lead = l.lead LEFT JOIN mk ON mk.lead = l.lead
$$;
COMMENT ON FUNCTION rx_leads() IS 'Os leads da Central, um por pessoa, com o estado: sem_resposta, conversa ou encerrado (virou cliente, não quis, pediu para parar ou sem retorno). A marca vale até a pessoa fazer algo novo, menos o "pediu para parar" (sql/124, DEC-264; a referência da fonte pela rx_lead_fref desde o sql/126).';

-- (cópia da versão valendo, do sql/124, com a rx_lead_fref)
CREATE OR REPLACE FUNCTION rx_leads_marcas_limpar() RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  DELETE FROM leads_marcas m WHERE m.criado_em < now() - interval '12 months'
     OR NOT EXISTS (SELECT 1 FROM rx_leads_fontes() f WHERE rx_lead_fref(f.fonte, f.ref) = ANY (m.fontes));
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_leads_marcas_limpar() IS 'Apaga as marcas dos leads com mais de 12 meses e as que não têm mais nenhuma fonte (sql/124; a referência pela rx_lead_fref desde o sql/126). Chamada todo dia pela rx_limpeza_prazos (03).';

-- As marcas do chat gravadas antes deste SQL, com a letra antiga.
UPDATE leads_marcas
   SET fontes = ARRAY(SELECT CASE WHEN x LIKE 'c-CHAT-%' THEN 'h-' || substr(x, 3) ELSE x END FROM unnest(fontes) x)
 WHERE EXISTS (SELECT 1 FROM unnest(fontes) x WHERE x LIKE 'c-CHAT-%');

-- ============================================================ 2) o teto geral do chat
-- (cópia da versão valendo, do sql/125, com o teto de 30 por hora)
CREATE OR REPLACE FUNCTION rx_chat_pedido_gravar(p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_nome text := left(btrim(regexp_replace(COALESCE(p->>'nome', ''), '\s+', ' ', 'g')), 80);
  v_tel text := regexp_replace(COALESCE(p->>'telefone', ''), '\D', '', 'g');
  v_duvida text := left(btrim(COALESCE(p->>'duvida', '')), 1000);
  v_pagina text := NULLIF(left(regexp_replace(btrim(COALESCE(p->>'pagina', '')), '[?#].*$', ''), 200), '');
  v_rota text; v_id bigint; v_codigo text; v_evento uuid;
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
    RETURN jsonb_build_object('ok', false, 'motivo', 'ocupado');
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
COMMENT ON FUNCTION rx_chat_pedido_gravar(jsonb) IS 'O 45: grava o pedido do chat (a caixa com o texto do servidor) e, com a Maria atendendo, o chat.iniciado na maria_saida na mesma transação; até 3 por WhatsApp e 30 no total por hora (sql/125 e sql/126, DEC-266).';
