SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/172 · De onde a pessoa veio: só o domínio (como google.com), no teste, no chat e no pedido de demonstração
-- (DEC-325, a resposta do Jean de 10/12/2026 à questão da DEC-324; Política v35).
-- Quem usa: o workflow 45 (rx_chat_pedido_gravar), a Central › Leads (rx_leads, pela rx_lead_origem) e o chat da Maria.
-- Pode rodar de novo (CREATE OR REPLACE).
-- O que é: o site guarda na aba o domínio do endereço de referência da primeira página da visita (só quando é outro
--   site; nunca o caminho nem a query) e o manda junto da página, como "?ref=dominio". O teste ao vivo e o pedido de
--   demonstração já guardavam a página com a query da campanha; o chat guardava só o caminho e agora guarda também o
--   "?ref=". A rx_lead_origem mostra "veio de dominio" na Central.
--   1) rx_lead_dominio: o domínio limpo (minúsculas, sem "www.", só letras, números, ponto e hífen, até 80) ou nulo.
--   2) rx_chat_pedido_gravar: cópia da versão valendo (sql/143), com o "?ref=" na página.
--   3) rx_lead_origem: cópia do sql/171, com o "veio de" no fim.
--   4) rx_politica_vigente: a v35 (aceita também a v34, como nas versões anteriores).
-- =====================================================================================================================

-- ============================================================ 1) o domínio limpo
CREATE OR REPLACE FUNCTION rx_lead_dominio(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN d ~ '^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]([a-z0-9-]*[a-z0-9])?$' AND length(d) <= 80 THEN d END
  FROM (SELECT regexp_replace(lower(btrim(COALESCE(p, ''))), '^www\.', '') AS d) x
$$;
COMMENT ON FUNCTION rx_lead_dominio(text) IS 'O domínio de onde a pessoa veio, limpo (sql/172, DEC-325): minúsculas, sem www., só letras, números, ponto e hífen (nunca na ponta de uma parte), a última parte começando por letra (um IP não passa), até 80; qualquer outra coisa vira nulo.';

COMMENT ON COLUMN chat_pedidos.pagina IS 'O caminho da página, sem a parte depois do "?" (o ?t= e o identificador do clique nunca entram); desde o sql/172, com "?ref=dominio" quando a pessoa veio de outro site (só o domínio).';

-- ============================================================ 2) o chat grava o domínio
-- (cópia da versão valendo, do sql/143, com o domínio)
CREATE OR REPLACE FUNCTION rx_chat_pedido_gravar(p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_nome text := left(btrim(regexp_replace(COALESCE(p->>'nome', ''), '\s+', ' ', 'g')), 80);
  v_tel text := regexp_replace(COALESCE(p->>'telefone', ''), '\D', '', 'g');
  v_duvida text := left(btrim(COALESCE(p->>'duvida', '')), 1000);
  v_pagina text := NULLIF(left(regexp_replace(btrim(COALESCE(p->>'pagina', '')), '[?#].*$', ''), 200), '');
  -- sql/172 (DEC-325): só o domínio de onde a pessoa veio (como google.com), nunca o endereço completo.
  v_ref text := rx_lead_dominio(p->>'referencia');
  v_rota text; v_id bigint; v_codigo text; v_evento uuid; v_hora text;
  -- DEC-291: a frase que a janela mostra no lugar da caixa (a mesma do assets/chat-maria.js do site).
  v_texto constant text := 'Vamos continuar pelo WhatsApp.';
BEGIN
  IF length(v_tel) IN (12, 13) AND left(v_tel, 2) = '55' THEN v_tel := substr(v_tel, 3); END IF;
  IF v_nome = '' OR v_duvida = '' OR length(v_tel) NOT IN (10, 11) OR (v_pagina IS NOT NULL AND v_pagina !~ '^/') THEN
    RETURN jsonb_build_object('ok', false, 'motivo', 'campos');
  END IF;
  -- Q-CM-5: até 3 pedidos por WhatsApp por hora, sem guardar o IP (a trava por telefone evita dois pedidos juntos passarem).
  PERFORM pg_advisory_xact_lock(hashtext('chat_pedidos:' || v_tel));
  IF (SELECT count(*) FROM chat_pedidos WHERE telefone = v_tel AND criado_em > now() - interval '1 hour') >= 3 THEN
    RETURN jsonb_build_object('ok', false, 'motivo', 'limite');
  END IF;
  -- sql/126: e até 30 pedidos por hora no total; a trava geral faz dois pedidos juntos contarem um depois do outro.
  PERFORM pg_advisory_xact_lock(hashtext('chat_pedidos:todos'));
  IF (SELECT count(*) FROM chat_pedidos WHERE criado_em > now() - interval '1 hour') >= 30 THEN
    -- sql/127 (DEC-269): o primeiro "ocupado" de cada hora (de Brasília) avisa; nenhum dado pessoal; nada vai à Maria.
    v_hora := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24');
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
  -- DEC-291: sem a caixa; a base é o pedido do titular (LGPD art. 7º, V), com a frase que a pessoa viu.
  INSERT INTO chat_pedidos (id, codigo, pagina, utm_source, utm_medium, utm_campaign, nome, telefone, duvida,
                            aceite_whatsapp, base_legal, base_legal_texto, rota)
  VALUES (v_id, v_codigo, CASE WHEN v_ref IS NULL THEN v_pagina ELSE COALESCE(v_pagina, '/') || '?ref=' || v_ref END, NULLIF(left(btrim(COALESCE(p->>'utm_source', '')), 80), ''),
          NULLIF(left(btrim(COALESCE(p->>'utm_medium', '')), 80), ''), NULLIF(left(btrim(COALESCE(p->>'utm_campaign', '')), 80), ''),
          v_nome, v_tel, v_duvida, false, 'pedido_do_titular', v_texto, v_rota);
  IF v_rota = 'maria' THEN
    v_evento := rx_maria_evento('chat.iniciado', v_codigo);
    -- O evento não entrou (desligado no meio do caminho ou erro): o pedido vai à equipe, nunca se perde.
    IF v_evento IS NULL THEN v_rota := 'equipe'; UPDATE chat_pedidos SET rota = 'equipe' WHERE id = v_id; END IF;
  END IF;
  RETURN jsonb_build_object('ok', true, 'codigo', v_codigo, 'rota', v_rota, 'final', right(v_tel, 4));
END $$;
COMMENT ON FUNCTION rx_chat_pedido_gravar(jsonb) IS 'O 45: grava o pedido do chat com a base legal do pedido do titular (sem caixa, sql/143, DEC-291) e, com a Maria atendendo, o chat.iniciado na maria_saida na mesma transação; até 3 por WhatsApp e 30 no total por hora (sql/125 e sql/126); o primeiro "ocupado" de cada hora volta com avisar (sql/127).';

-- ============================================================ 3) a origem com o domínio
-- (cópia do sql/171, com o "veio de")
CREATE OR REPLACE FUNCTION rx_lead_origem(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  WITH c AS (
    SELECT NULLIF(btrim(COALESCE(p, '')), '') AS bruto,
           regexp_replace(regexp_replace(COALESCE(p, ''), '^https?://[^/]+', ''), '[?#].*$', '') AS caminho,
           NULLIF(substring(COALESCE(p, '') FROM '[?&]utm_campaign=([^&#]{1,80})'), '') AS campanha,
           rx_lead_dominio(substring(COALESCE(p, '') FROM '[?&]ref=([^&#?]{1,90})')) AS dominio
  )
  SELECT CASE WHEN bruto IS NULL THEN NULL ELSE
           NULLIF(btrim(concat_ws(' · ',
             CASE WHEN caminho = '/' OR (caminho = '' AND bruto ~* '^https?://') THEN 'página inicial' ELSE NULLIF(caminho, '') END,
             'campanha ' || campanha, 'veio de ' || dominio)), '')
         END
  FROM c
$$;
COMMENT ON FUNCTION rx_lead_origem(text) IS 'A origem do lead para a Central (sql/124, sql/171, sql/172): o caminho da página ("página inicial" no lugar de "/"), a campanha e o domínio de onde a pessoa veio, sem o resto do endereço (o gclid nunca aparece).';

-- ============================================================ 4) a Política v35
-- A v35 diz que o site guarda o domínio de onde a pessoa veio (DEC-325); a página de criar a conta aceita a v34 e a v35.
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v35', 'aceitas', '["2026-12-v34", "2026-12-v35"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303; v34 no sql/168, DEC-321, a Anthropic na IA das clínicas; v35 no sql/172, DEC-325, o domínio de onde a pessoa veio): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';
