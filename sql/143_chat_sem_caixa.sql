SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/143 · O chat do site sem a caixa do WhatsApp, com a base legal do pedido do titular (DEC-291, decisões do Jean de
-- 06/12/2026; o desenho em docs/front/chat-maria.md). NÃO LIGA o chat: o chat.iniciado entra na maria_eventos só no
-- sql/144, num PR à parte, depois de a Maria ler a base legal (a ordem do Merge na DEC-291); até lá, a janela fica "fora
-- do ar" e leva ao formulário de contato do site.
-- O que é:
--   1) chat_pedidos ganha a base legal: base_legal ('pedido_do_titular' nos pedidos novos: quem pede contato no chat pede
--      para ser respondido, e responder pelo WhatsApp cumpre o pedido, LGPD art. 7º, V; 'consentimento' nos pedidos de
--      antes, com a caixa) e base_legal_texto (a frase que a pessoa viu: "Vamos continuar pelo WhatsApp."; nos de antes,
--      o texto da caixa). As colunas aceite_whatsapp* ficam, para os pedidos de antes; nos novos, aceite_whatsapp é
--      falso e as outras duas ficam vazias;
--   2) rx_chat_pedido_gravar (cópia da do sql/127): não exige mais a caixa (o aceite_whatsapp do pedido é ignorado) e grava
--      a base legal e a frase; o resto igual (os limites, o teto, a rota e o evento na mesma transação);
--   3) rx_maria_evento (cópia da do sql/135): no chat.iniciado, o consentimento vai na mesma forma, com whatsapp: true
--      (pode responder pelo WhatsApp), base_legal 'pedido_do_titular', o texto_versao da frase e marcado_em = a hora do
--      pedido; os pedidos de antes (com a caixa) seguem como eram. Os outros tipos não mudam;
--   4) rx_politica_vigente (cópia da do sql/138): a Política v31 do site, com a v30 ainda aceita;
--   5) rx_leads_fontes (cópia da do sql/125): o pedido do chat leva a base_legal no detalhe, para a Central mostrar
--      "Pediu resposta" (o pedido sem a caixa) no lugar de "Aceitou o WhatsApp" (a caixa marcada).
-- O "fora do ar" do chat continua o da rx_chat_estado (sql/125), sem mudança: o chat.iniciado fora da lista, a URL ou a
-- chave da Maria faltando na config_segredos, ou um chat.iniciado sem entrega há mais de 10 minutos. Nenhuma dessas
-- olha qual IA a Maria usa: a Maria na IA de reserva continua recebendo os eventos e não é "fora do ar".
-- Quem usa: o workflow 45 (o chat), o 44 (manda o evento à Maria), o 04 (Leads, pela rx_leads_fontes) e o
-- 20 (rx_conta_pedir, pela rx_politica_vigente).
-- Pode rodar de novo: sim (IF NOT EXISTS, o UPDATE só mexe no que falta, CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) a base legal de cada pedido
ALTER TABLE chat_pedidos ADD COLUMN IF NOT EXISTS base_legal text;
ALTER TABLE chat_pedidos ADD COLUMN IF NOT EXISTS base_legal_texto text;
DO $$ BEGIN
  ALTER TABLE chat_pedidos ADD CONSTRAINT chat_pedidos_base_legal_ck CHECK (base_legal IN ('consentimento', 'pedido_do_titular'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
-- Os pedidos de antes (todos com a caixa marcada, sql/125): a base era o consentimento, com o texto da caixa.
UPDATE chat_pedidos SET base_legal = 'consentimento', base_legal_texto = aceite_whatsapp_texto
 WHERE base_legal IS NULL AND aceite_whatsapp;
COMMENT ON TABLE chat_pedidos IS 'O pedido do chat do site (sql/125, DEC-266; sem a caixa desde o sql/143, DEC-291): a dúvida até a Maria receber (30 dias na reserva), o telefone e a base legal por 6 meses (Q-CM-4).';
COMMENT ON COLUMN chat_pedidos.base_legal IS 'A base legal do contato pelo WhatsApp: pedido_do_titular (LGPD art. 7º, V: a pessoa pediu a resposta, nos pedidos desde o sql/143, DEC-291) ou consentimento (a caixa marcada, nos pedidos de antes).';
COMMENT ON COLUMN chat_pedidos.base_legal_texto IS 'O texto que a pessoa viu ao enviar, o do servidor: "Vamos continuar pelo WhatsApp." (sql/143); nos pedidos de antes, o texto da caixa.';
COMMENT ON COLUMN chat_pedidos.aceite_whatsapp IS 'A caixa da DEC-259 marcada: sempre sim nos pedidos até o sql/143; falso nos de depois, que não têm caixa (a base é a base_legal, DEC-291).';
COMMENT ON COLUMN chat_pedidos.aceite_whatsapp_em IS 'Quando a caixa foi marcada (a hora do servidor); vazio nos pedidos desde o sql/143, sem caixa.';
COMMENT ON COLUMN chat_pedidos.aceite_whatsapp_texto IS 'O texto da caixa, o do servidor (nunca o que o navegador mandou); vazio nos pedidos desde o sql/143, sem caixa.';
COMMENT ON COLUMN chat_pedidos.telefone IS 'O WhatsApp só com dígitos (DDD e número, sem o 55); fica com a base legal (6 meses).';

-- ============================================================ 2) gravar o pedido, sem a caixa
-- (cópia da versão valendo, do sql/127, sem a caixa e com a base legal)
-- Recebe {nome, telefone, duvida, pagina, utm_source, utm_medium, utm_campaign} (o aceite_whatsapp, se vier, é ignorado)
-- e devolve {ok, codigo, rota, final} ou {ok: false, motivo: campos | limite | ocupado}.
CREATE OR REPLACE FUNCTION rx_chat_pedido_gravar(p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_nome text := left(btrim(regexp_replace(COALESCE(p->>'nome', ''), '\s+', ' ', 'g')), 80);
  v_tel text := regexp_replace(COALESCE(p->>'telefone', ''), '\D', '', 'g');
  v_duvida text := left(btrim(COALESCE(p->>'duvida', '')), 1000);
  v_pagina text := NULLIF(left(regexp_replace(btrim(COALESCE(p->>'pagina', '')), '[?#].*$', ''), 200), '');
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
  VALUES (v_id, v_codigo, v_pagina, NULLIF(left(btrim(COALESCE(p->>'utm_source', '')), 80), ''),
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

-- ============================================================ 3) o chat.iniciado com a base legal
-- (cópia da versão valendo, do sql/135, com a troca só no chat.iniciado)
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
      'origem', jsonb_build_object('canal', 'chat', 'pagina', h.pagina, 'referrer', 'direto',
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
COMMENT ON FUNCTION rx_maria_evento(text, text) IS 'Grava na maria_saida o evento do tipo para o código: o lead novo (ficha.iniciada, formulario.enviado, mini_teste.concluido) sempre que a URL e a chave da Maria existirem (DEC-261); os outros tipos, se estiverem ligados na maria_eventos; o chat.iniciado com a base legal do pedido do titular (sql/143, DEC-291); um por tipo e código; nunca dá erro (sql/122, sql/123, sql/125, sql/135 e sql/143).';

-- ============================================================ 4) a Política v31
-- (cópia da do sql/138, com a versão nova) A Política v31 do site (o chat sem a caixa, DEC-291): a página de criar a conta
-- manda a v31; a v30 continua aceita para quem abriu a página antes da troca.
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v31', 'aceitas', '["2026-12-v30", "2026-12-v31"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291): a versão e as que a página de criar a conta ainda pode mandar (a v30 de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';

-- ============================================================ 5) a base legal do chat na Central
-- (cópia da versão valendo, do sql/125, só com a base_legal no detalhe do pedido do chat)
CREATE OR REPLACE FUNCTION rx_leads_fontes()
 RETURNS TABLE (lead text, fonte text, ref text, criado_em timestamptz, nome text, clinica text, telefone text, email text,
                origem text, aceite_whatsapp boolean, detalhe jsonb, maria_tipo text)
 LANGUAGE sql STABLE AS $$
  WITH f AS (
    SELECT 'pedido'::text AS fonte, p.id::text AS ref, p.criado_em, NULLIF(btrim(p.nome), '') AS nome, NULLIF(btrim(p.clinica), '') AS clinica,
           NULLIF(btrim(p.telefone), '') AS telefone, NULLIF(lower(btrim(p.email)), '') AS email, rx_lead_origem(p.origem) AS origem,
           COALESCE(p.aceite_whatsapp, false) AS aceite_whatsapp,
           jsonb_build_object('plano_interesse', NULLIF(p.plano_interesse, ''), 'sistema_atual', NULLIF(p.sistema_atual, '')) AS detalhe,
           'formulario.enviado'::text AS maria_tipo
      FROM pedidos_demonstracao p
    UNION ALL
    SELECT 'teste', m.id::text, m.criado_em, NULL, NULLIF(btrim(m.clinica), ''), NULLIF(btrim(m.telefone), ''), NULL, rx_lead_origem(m.origem),
           COALESCE(m.aceite_whatsapp, false),
           jsonb_build_object('especialidade', COALESCE(m.config->>'rotulo', m.especialidade), 'mensagens', m.n_msgs,
                              'marcou_consulta', m.agendamento IS NOT NULL AND m.agendamento <> 'null'::jsonb),
           'mini_teste.concluido'
      FROM mini_teste m
    UNION ALL
    SELECT 'cadastro', c.cliente_id,
           -- A hora: a do aviso à Maria do cadastro começado (ficha.iniciada, 30 dias na maria_saida); senão, o atualizado_em
           -- (que o 20 grava só com a data: meio-dia, para errar no máximo 12 horas); sem nada, um dia fixo antigo.
           COALESCE((SELECT max(s.criado_em) FROM maria_saida s WHERE s.tipo = 'ficha.iniciada' AND s.ref_externa = c.cliente_id),
                    rx_lead_quando(c.atualizado_em) + CASE WHEN btrim(COALESCE(c.atualizado_em, '')) ~ '^\d{4}-\d{2}-\d{2}$' THEN interval '12 hours' ELSE interval '0' END,
                    timestamptz '2026-01-01 00:00-03'), NULLIF(btrim(c.representante_nome), ''),
           NULLIF(btrim(COALESCE(NULLIF(c._nome_fantasia, ''), c.razao_social)), ''), NULLIF(btrim(c.telefone), ''), NULLIF(lower(btrim(c.email)), ''),
           rx_lead_origem(COALESCE(NULLIF(concat_ws('&', '?x=1', 'utm_campaign=' || NULLIF(c.utm_campaign, '')), '?x=1'), '') || ''),
           COALESCE(c.aceite_whatsapp, '') = 'SIM',
           jsonb_build_object('cliente_id', c.cliente_id, 'plano', NULLIF(c.plano, ''), 'ciclo', NULLIF(c._ciclo, '')),
           'ficha.iniciada'
      FROM cadastro c
     WHERE btrim(COALESCE(c.status, '')) = 'Lead sem aceite' AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
       AND btrim(COALESCE(c.data_aceite, '')) = ''
    UNION ALL
    -- sql/125 (DEC-266): o pedido do chat da Maria; a dúvida e o nome somem quando a Maria recebe (ou em 30 dias).
    -- sql/143 (DEC-291): a base_legal no detalhe (pedido_do_titular sem a caixa; consentimento nos de antes).
    SELECT 'chat', h.codigo, h.criado_em, NULLIF(btrim(COALESCE(h.nome, '')), ''), NULL, NULLIF(h.telefone, ''), NULL,
           rx_lead_origem(COALESCE(h.pagina, '') || COALESCE('?utm_campaign=' || NULLIF(h.utm_campaign, ''), '')),
           h.aceite_whatsapp, jsonb_build_object('duvida', h.duvida, 'rota', h.rota, 'entregue_em', h.entregue_em, 'base_legal', h.base_legal),
           'chat.iniciado'
      FROM chat_pedidos h
  ), k AS (
    SELECT f.*, rx_lead_chave(f.telefone, f.email) AS chave FROM f
  ), j AS (
    SELECT k.*, CASE WHEN k.email IS NULL THEN k.chave ELSE min(k.chave) OVER (PARTITION BY k.email) END AS chave_pessoa FROM k WHERE k.chave IS NOT NULL
  )
  SELECT md5(min(j.chave_pessoa) OVER (PARTITION BY j.chave)), j.fonte, j.ref, j.criado_em, j.nome, j.clinica, j.telefone, j.email, j.origem,
         j.aceite_whatsapp, j.detalhe, j.maria_tipo
    FROM j
$$;
COMMENT ON FUNCTION rx_leads_fontes() IS 'Cada pedido de demonstração, teste ao vivo, cadastro parado antes do aceite e pedido do chat da Maria (com a base legal no detalhe, sql/143), com o lead (md5 da pessoa) a que pertence (sql/124, sql/125 e sql/143).';
