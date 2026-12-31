SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/188 · O chat que vem do "Fale com o suporte" chega à Maria como suporte (DEC-344, a decisão do Jean de 11/12/2026).
-- O que é: desde a DEC-288 (o #394 e o rxsync#200), o "Fale com o suporte" da teste.html (o ?suporte=1) abre a janela do
--   chat do site. A janela passa a mandar a origem "suporte" (rxsync, assets/chat-maria.js) e o 45 deixa passar só esse
--   valor. Aqui:
--     1) a coluna origem do chat_pedidos (vazia no chat comum; "suporte" no pedido que veio do link de suporte);
--     2) a rx_chat_pedido_gravar (a do sql/172) grava a origem;
--     3) a rx_maria_evento (a do sql/143) manda o chat.iniciado com a origem.canal "suporte" no lugar de "chat" quando o
--        pedido veio do suporte. É o campo que a Maria já guarda de cada evento (o canal); nenhum campo novo no
--        contrato. Do lado da Maria (marialuisa-sistema, sql/182, DEC-399), o canal "suporte" troca o manual de vendas
--        pelo de clientes.
-- O que NÃO muda: o limite por WhatsApp e por hora, a base legal do pedido do titular, a rota (maria ou equipe), o aviso
--   ao Jean e a Central.
-- Quem usa: o workflow 45 (rx_chat_pedido_gravar) e o 44 (o chat.iniciado da maria_saida, montado pela rx_maria_evento).
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) a origem do pedido
ALTER TABLE chat_pedidos ADD COLUMN IF NOT EXISTS origem text CHECK (origem IN ('suporte'));
COMMENT ON COLUMN chat_pedidos.origem IS 'De onde o pedido veio (DEC-344): "suporte" quando a janela abriu pelo "Fale com o suporte" da teste.html (o ?suporte=1); vazio no chat comum. Vai à Maria como a origem.canal do chat.iniciado.';

-- ============================================================ 2) o pedido com a origem
-- (cópia da do sql/172, com a origem)
CREATE OR REPLACE FUNCTION rx_chat_pedido_gravar(p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_nome text := left(btrim(regexp_replace(COALESCE(p->>'nome', ''), '\s+', ' ', 'g')), 80);
  v_tel text := regexp_replace(COALESCE(p->>'telefone', ''), '\D', '', 'g');
  v_duvida text := left(btrim(COALESCE(p->>'duvida', '')), 1000);
  v_pagina text := NULLIF(left(regexp_replace(btrim(COALESCE(p->>'pagina', '')), '[?#].*$', ''), 200), '');
  -- sql/172 (DEC-325): só o domínio de onde a pessoa veio (como google.com), nunca o endereço completo.
  v_ref text := rx_lead_dominio(p->>'referencia');
  -- sql/188 (DEC-344): o "Fale com o suporte" (?suporte=1) manda a origem "suporte"; qualquer outro valor fica de fora.
  v_origem text := CASE WHEN p->>'origem' = 'suporte' THEN 'suporte' END;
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
                            aceite_whatsapp, base_legal, base_legal_texto, rota, origem)
  VALUES (v_id, v_codigo, CASE WHEN v_ref IS NULL THEN v_pagina ELSE COALESCE(v_pagina, '/') || '?ref=' || v_ref END, NULLIF(left(btrim(COALESCE(p->>'utm_source', '')), 80), ''),
          NULLIF(left(btrim(COALESCE(p->>'utm_medium', '')), 80), ''), NULLIF(left(btrim(COALESCE(p->>'utm_campaign', '')), 80), ''),
          v_nome, v_tel, v_duvida, false, 'pedido_do_titular', v_texto, v_rota, v_origem);
  IF v_rota = 'maria' THEN
    v_evento := rx_maria_evento('chat.iniciado', v_codigo);
    -- O evento não entrou (desligado no meio do caminho ou erro): o pedido vai à equipe, nunca se perde.
    IF v_evento IS NULL THEN v_rota := 'equipe'; UPDATE chat_pedidos SET rota = 'equipe' WHERE id = v_id; END IF;
  END IF;
  RETURN jsonb_build_object('ok', true, 'codigo', v_codigo, 'rota', v_rota, 'final', right(v_tel, 4));
END $$;
COMMENT ON FUNCTION rx_chat_pedido_gravar(jsonb) IS 'O 45: grava o pedido do chat com a base legal do pedido do titular (sem caixa, sql/143, DEC-291) e, com a Maria atendendo, o chat.iniciado na maria_saida na mesma transação; até 3 por WhatsApp e 30 no total por hora (sql/125 e sql/126); o primeiro "ocupado" de cada hora volta com avisar (sql/127); a origem "suporte" do ?suporte=1 (sql/188, DEC-344).';

-- ============================================================ 3) o chat.iniciado com o canal "suporte"
-- (cópia da do sql/143, com o canal)
CREATE OR REPLACE FUNCTION rx_maria_evento(p_tipo text, p_ref text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_ligados text[]; v_corpo jsonb; v_id uuid := gen_random_uuid(); c record; m record; d record; h record; v_agora text;
  v_texto_versao constant text := '2026-12-v1';
  -- DEC-291: a versão da frase "Vamos continuar pelo WhatsApp." do chat (o pedido do titular, sem caixa).
  v_texto_chat constant text := 'pedido-chat-2026-12-v1';
BEGIN
  SELECT string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',') INTO v_ligados FROM central_config WHERE chave = 'maria_eventos';
  -- DEC-261: o lead novo (o cadastro começado, o pedido de demonstração e o teste ao vivo) vai à Maria sempre que a URL e
  -- a chave dela estiverem na config_segredos, sem depender da maria_eventos; os outros tipos seguem a lista.
  IF p_tipo IN ('ficha.iniciada', 'formulario.enviado', 'mini_teste.concluido') THEN
    -- A mesma regra da rx_maria_saida_lote (sql/122): a URL em https e a chave com pelo menos 32 letras.
    IF NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_url' AND btrim(COALESCE(valor, '')) ~ '^https://')
       OR NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_eventos_chave' AND length(COALESCE(valor, '')) >= 32) THEN
      IF v_ligados IS NULL OR NOT (p_tipo = ANY (v_ligados)) THEN RETURN NULL; END IF;
    END IF;
  ELSIF v_ligados IS NULL OR NOT (p_tipo = ANY (v_ligados)) THEN
    RETURN NULL;
  END IF;
  v_agora := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00';
  IF p_tipo IN ('ficha.iniciada', 'ficha.concluida') THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = p_ref;
    IF NOT FOUND OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(c.representante_nome, '')), ''), 'telefone', NULLIF(rx_maria_telefone(c.telefone), ''),
                                   'email', NULLIF(lower(btrim(COALESCE(c.email, ''))), '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(NULLIF(c._nome_fantasia, ''), NULLIF(c.razao_social, ''), '')), '')),
      'origem', jsonb_build_object('canal', 'ficha', 'pagina', '/contratar.html', 'referrer', NULLIF(regexp_replace(btrim(COALESCE(c._origem, '')), '[?#].*$', ''), ''),
                                   'utm_source', NULLIF(c.utm_source, ''), 'utm_medium', NULLIF(c.utm_medium, ''), 'utm_campaign', NULLIF(c.utm_campaign, '')),
      'consentimento', jsonb_build_object('whatsapp', COALESCE(c.aceite_whatsapp, '') = 'SIM', 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN COALESCE(c.aceite_whatsapp, '') = 'SIM' AND COALESCE(c.aceite_whatsapp_em, '') <> ''
                                                             THEN replace(c.aceite_whatsapp_em, ' ', 'T') || '-03:00' END),
      'dados', CASE WHEN p_tipo = 'ficha.iniciada' THEN jsonb_build_object('plano', c.plano, 'ciclo', NULLIF(c._ciclo, ''))
                    ELSE jsonb_build_object('plano', c.plano, 'status', c.status) END);
  ELSIF p_tipo = 'mini_teste.concluido' THEN
    SELECT * INTO m FROM mini_teste WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULL, 'telefone', NULLIF(rx_maria_telefone(m.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(m.clinica), '')),
      'origem', jsonb_build_object('canal', 'mini_teste', 'pagina', NULLIF(left(COALESCE(m.origem, ''), 300), ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', m.aceite_whatsapp, 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN m.aceite_whatsapp THEN to_char(m.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      'dados', jsonb_build_object('especialidade', m.especialidade, 'profissionais', m.profissionais));
  ELSIF p_tipo = 'formulario.enviado' THEN
    SELECT * INTO d FROM pedidos_demonstracao WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(d.nome), ''), 'telefone', NULLIF(rx_maria_telefone(d.telefone), ''), 'email', NULLIF(d.email, '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(d.clinica), '')),
      'origem', jsonb_build_object('canal', 'demonstracao', 'pagina', NULLIF(d.origem, ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', d.aceite_whatsapp, 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN d.aceite_whatsapp THEN to_char(d.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      'dados', jsonb_build_object('formulario', 'demonstracao', 'assunto', NULLIF(d.plano_interesse, ''), 'cidade', NULL, 'uf', NULL,
                                  'mensagem', CASE WHEN COALESCE(d.sistema_atual, '') <> '' THEN 'Sistema de agenda ou de gestão: ' || d.sistema_atual END));
  ELSIF p_tipo = 'chat.iniciado' THEN
    -- sql/125 (DEC-266): o pedido do chat; segue a lista maria_eventos.
    SELECT * INTO h FROM chat_pedidos WHERE codigo = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    IF h.base_legal = 'pedido_do_titular' THEN
      -- sql/143 (DEC-291): sem a caixa. A pessoa pediu a resposta (LGPD art. 7º, V): pode responder pelo WhatsApp
      -- (whatsapp: true), só para responder ao pedido; o texto_versao é o da frase e marcado_em, a hora do pedido.
      v_corpo := jsonb_build_object('consentimento', jsonb_build_object('whatsapp', true, 'base_legal', 'pedido_do_titular',
        'texto_versao', v_texto_chat,
        'marcado_em', to_char(h.criado_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00'));
    ELSIF h.aceite_whatsapp THEN
      -- Os pedidos de antes do sql/143, com a caixa: como eram.
      v_corpo := jsonb_build_object('consentimento', jsonb_build_object('whatsapp', true, 'texto_versao', v_texto_versao,
        'marcado_em', to_char(h.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00'));
    ELSE
      RETURN NULL;
    END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(h.nome, '')), ''), 'telefone', NULLIF(rx_maria_telefone(h.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULL),
      -- sql/188 (DEC-344): o pedido que veio do "Fale com o suporte" sai com o canal "suporte": a Maria atende como suporte.
      'origem', jsonb_build_object('canal', COALESCE(h.origem, 'chat'), 'pagina', h.pagina, 'referrer', 'direto',
                                   'utm_source', h.utm_source, 'utm_medium', h.utm_medium, 'utm_campaign', h.utm_campaign),
      'dados', jsonb_build_object('duvida', h.duvida)) || v_corpo;
  ELSE
    RETURN NULL;
  END IF;
  v_corpo := jsonb_build_object('versao', 1, 'evento_id', v_id, 'tipo', p_tipo, 'ocorrido_em', v_agora, 'ref_externa', p_ref) || v_corpo;
  INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (v_id, p_tipo, p_ref, v_corpo)
  ON CONFLICT (tipo, ref_externa, ocorrencia) DO NOTHING;  -- sql/135: o índice único inclui a ocorrência ('' nos tipos de lead)
  RETURN CASE WHEN FOUND THEN v_id END;
EXCEPTION WHEN OTHERS THEN
  -- O aviso à Maria nunca derruba o cadastro, o teste nem o pedido: falhou, fica só o aviso no registro do Postgres.
  RAISE WARNING 'rx_maria_evento(%): %', p_tipo, SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_evento(text, text) IS 'Grava na maria_saida o evento do tipo para o código: o lead novo (ficha.iniciada, formulario.enviado, mini_teste.concluido) sempre que a URL e a chave da Maria existirem (DEC-261); os outros tipos, se estiverem ligados na maria_eventos; o chat.iniciado com a base legal do pedido do titular (sql/143, DEC-291) e o canal "suporte" quando veio do ?suporte=1 (sql/188, DEC-344); um por tipo e código; nunca dá erro (sql/122, sql/123, sql/125, sql/135, sql/143 e sql/188).';
