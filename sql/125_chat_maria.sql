SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/125 · O chat da Maria no site (DEC-266; o desenho em docs/front/chat-maria.md, seção 6.3; o passo 15 do plano da
-- Maria).
-- O que é:
--   1) chat_pedidos: o pedido do chat do site (a dúvida, o nome, o WhatsApp só com dígitos, a prova da caixa, a página e
--      a campanha, a rota maria ou equipe); a dúvida e o nome saem quando a Maria recebe (ou, na reserva, em 30 dias), a
--      linha em 6 meses (Q-CM-4);
--   2) rx_chat_estado(): se a Maria está atendendo (o chat.iniciado ligado na maria_eventos, a URL e a chave dela na
--      config_segredos e nenhum chat.iniciado esperando há mais de 10 minutos); senão, a reserva (a equipe);
--   3) rx_chat_pedido_gravar(jsonb): confere, aplica o limite de 3 pedidos por WhatsApp por hora (Q-CM-5, sem o IP) e
--      grava; com a rota maria, o chat.iniciado entra na maria_saida na mesma transação;
--   4) rx_chat_atrasados(): o 44 avisa a Central do chat.iniciado não entregue em 10 minutos (uma vez por pedido);
--   5) refeitas: a rx_maria_evento (o tipo chat.iniciado), a rx_maria_saida_resultado (a dúvida sai na entrega), a
--      rx_leads_fontes e a rx_lead_resolver (o pedido do chat vira lead na Central, com o código h-CHAT-NNN) e a
--      rx_limpeza_prazos (os prazos do pedido).
-- NASCE DESLIGADO: a chave maria_eventos não muda aqui; sem o chat.iniciado nela, toda janela abre na reserva e o pedido
-- vai à equipe (Central › Avisos, Vendas, e Central › Leads). O chat.iniciado entra num SQL próprio, depois do teste com
-- a marca teste (seção 2.6 do desenho).
-- Quem usa: o workflow 45 (Site - Chat da Maria), o 44 (o atraso), o 04 (Leads) e o 03 (a limpeza).
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) o pedido do chat
CREATE SEQUENCE IF NOT EXISTS chat_pedidos_seq;
CREATE TABLE IF NOT EXISTS chat_pedidos (
  id                    bigint PRIMARY KEY DEFAULT nextval('chat_pedidos_seq'),
  codigo                text NOT NULL UNIQUE,
  criado_em             timestamptz NOT NULL DEFAULT now(),
  pagina                text,
  utm_source            text,
  utm_medium            text,
  utm_campaign          text,
  nome                  text,
  telefone              text NOT NULL,
  duvida                text,
  aceite_whatsapp       boolean NOT NULL DEFAULT false,
  aceite_whatsapp_em    timestamptz,
  aceite_whatsapp_texto text,
  rota                  text NOT NULL DEFAULT 'equipe',
  entregue_em           timestamptz,
  atraso_avisado_em     timestamptz
);
DO $$ BEGIN
  ALTER TABLE chat_pedidos ADD CONSTRAINT chat_pedidos_rota_ck CHECK (rota IN ('maria', 'equipe'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
CREATE INDEX IF NOT EXISTS chat_pedidos_tel_ix ON chat_pedidos (telefone, criado_em);
COMMENT ON SEQUENCE chat_pedidos_seq IS 'O número do pedido do chat (o NNN do CHAT-NNN), sql/125.';
COMMENT ON TABLE chat_pedidos IS 'O pedido do chat da Maria no site (sql/125, DEC-266): a dúvida até a Maria receber (30 dias na reserva), a prova da caixa por 6 meses (Q-CM-4).';
COMMENT ON COLUMN chat_pedidos.id IS 'O número interno do pedido.';
COMMENT ON COLUMN chat_pedidos.codigo IS 'O código do pedido (CHAT-NNN): a ref_externa do chat.iniciado e o h-CHAT-NNN da Central.';
COMMENT ON COLUMN chat_pedidos.criado_em IS 'Quando o visitante enviou.';
COMMENT ON COLUMN chat_pedidos.pagina IS 'O caminho da página, sem a parte depois do "?" (o ?t= e o identificador do clique nunca entram).';
COMMENT ON COLUMN chat_pedidos.utm_source IS 'A fonte da campanha (utm_source) da aba, como no cadastro (DEC-259).';
COMMENT ON COLUMN chat_pedidos.utm_medium IS 'O meio da campanha (utm_medium).';
COMMENT ON COLUMN chat_pedidos.utm_campaign IS 'A campanha (utm_campaign).';
COMMENT ON COLUMN chat_pedidos.nome IS 'O nome que a pessoa escreveu (até 80 letras); sai quando a Maria recebe ou em 30 dias.';
COMMENT ON COLUMN chat_pedidos.telefone IS 'O WhatsApp só com dígitos (DDD e número, sem o 55); fica com a prova da caixa (6 meses).';
COMMENT ON COLUMN chat_pedidos.duvida IS 'A dúvida (até 1.000 letras), texto de terceiro; sai quando a Maria recebe ou em 30 dias.';
COMMENT ON COLUMN chat_pedidos.aceite_whatsapp IS 'A caixa da DEC-259 marcada (sempre sim: sem a caixa, nada sai do navegador nem é gravado).';
COMMENT ON COLUMN chat_pedidos.aceite_whatsapp_em IS 'Quando a caixa foi marcada (a hora do servidor).';
COMMENT ON COLUMN chat_pedidos.aceite_whatsapp_texto IS 'O texto da caixa, o do servidor (nunca o que o navegador mandou).';
COMMENT ON COLUMN chat_pedidos.rota IS 'maria (o chat.iniciado entrou na fila da Maria) ou equipe (a reserva: a Central e o Jean respondem).';
COMMENT ON COLUMN chat_pedidos.entregue_em IS 'Quando a Maria recebeu o chat.iniciado (2xx); nulo na reserva.';
COMMENT ON COLUMN chat_pedidos.atraso_avisado_em IS 'Quando o 44 avisou a Central de que a Maria não recebeu em 10 minutos (uma vez por pedido).';

-- ============================================================ 2) a Maria está atendendo?
CREATE OR REPLACE FUNCTION rx_chat_estado() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('maria',
    EXISTS (SELECT 1 FROM central_config WHERE chave = 'maria_eventos'
             AND 'chat.iniciado' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')))
    AND EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_url' AND btrim(COALESCE(valor, '')) ~ '^https://')
    AND EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_eventos_chave' AND length(COALESCE(valor, '')) >= 32)
    AND NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.tipo = 'chat.iniciado' AND s.estado = 'pendente' AND s.criado_em < now() - interval '10 minutes'))
$$;
COMMENT ON FUNCTION rx_chat_estado() IS 'O 45, ao abrir a janela: {maria: true} se o chat.iniciado está ligado, a Maria configurada e nenhum pedido esperando há mais de 10 minutos; senão, a reserva (sql/125, DEC-266).';

-- ============================================================ 3) gravar o pedido
-- Recebe {nome, telefone, duvida, aceite_whatsapp, pagina, utm_source, utm_medium, utm_campaign} e devolve
-- {ok, codigo, rota, final} ou {ok: false, motivo: caixa | campos | limite}.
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
COMMENT ON FUNCTION rx_chat_pedido_gravar(jsonb) IS 'O 45: grava o pedido do chat (a caixa com o texto do servidor) e, com a Maria atendendo, o chat.iniciado na maria_saida na mesma transação; até 3 por WhatsApp por hora (sql/125, DEC-266).';

-- ============================================================ 4) o 44: o chat que a Maria não recebeu em 10 minutos
-- Uma vez por pedido; devolve só o código e a dúvida (o aviso de Vendas leva a dúvida, Q-CM-7; nunca o nome nem o telefone).
CREATE OR REPLACE FUNCTION rx_chat_atrasados() RETURNS TABLE (codigo text, duvida text) LANGUAGE sql AS $$
  UPDATE chat_pedidos h SET atraso_avisado_em = now()
    FROM maria_saida s
   WHERE h.rota = 'maria' AND h.entregue_em IS NULL AND h.atraso_avisado_em IS NULL
     AND s.tipo = 'chat.iniciado' AND s.ref_externa = h.codigo AND s.estado <> 'entregue' AND s.criado_em < now() - interval '10 minutes'
  RETURNING h.codigo, left(COALESCE(h.duvida, ''), 300)
$$;
COMMENT ON FUNCTION rx_chat_atrasados() IS 'O 44: os pedidos do chat que a Maria não recebeu em 10 minutos, uma vez cada (o código e a dúvida, sem o contato) (sql/125, DEC-266).';

-- ============================================================ 5) as funções refeitas
-- A rx_maria_evento do sql/123, com o tipo chat.iniciado (que segue a lista maria_eventos).
CREATE OR REPLACE FUNCTION rx_maria_evento(p_tipo text, p_ref text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_ligados text[]; v_corpo jsonb; v_id uuid := gen_random_uuid(); c record; m record; d record; h record; v_agora text;
  v_texto_versao constant text := '2026-12-v1';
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
    -- sql/125 (DEC-266): o pedido do chat da Maria; segue a lista maria_eventos (nasce desligado).
    SELECT * INTO h FROM chat_pedidos WHERE codigo = p_ref;
    IF NOT FOUND OR NOT h.aceite_whatsapp THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(h.nome, '')), ''), 'telefone', NULLIF(rx_maria_telefone(h.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULL),
      'origem', jsonb_build_object('canal', 'chat', 'pagina', h.pagina, 'referrer', 'direto',
                                   'utm_source', h.utm_source, 'utm_medium', h.utm_medium, 'utm_campaign', h.utm_campaign),
      'consentimento', jsonb_build_object('whatsapp', true, 'texto_versao', v_texto_versao,
                                          'marcado_em', to_char(h.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00'),
      'dados', jsonb_build_object('duvida', h.duvida));
  ELSE
    RETURN NULL;
  END IF;
  v_corpo := jsonb_build_object('versao', 1, 'evento_id', v_id, 'tipo', p_tipo, 'ocorrido_em', v_agora, 'ref_externa', p_ref) || v_corpo;
  INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (v_id, p_tipo, p_ref, v_corpo)
  ON CONFLICT (tipo, ref_externa) DO NOTHING;
  RETURN CASE WHEN FOUND THEN v_id END;
EXCEPTION WHEN OTHERS THEN
  -- O aviso à Maria nunca derruba o cadastro, o teste nem o pedido: falhou, fica só o aviso no registro do Postgres.
  RAISE WARNING 'rx_maria_evento(%): %', p_tipo, SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_evento(text, text) IS 'Grava na maria_saida o evento do tipo para o código: o lead novo (ficha.iniciada, formulario.enviado, mini_teste.concluido) sempre que a URL e a chave da Maria existirem (DEC-261); os outros tipos (ficha.concluida, chat.iniciado), se estiverem ligados na maria_eventos; um por tipo e código; nunca dá erro (sql/122, 123 e 125).';

-- A rx_maria_saida_resultado do sql/122: na entrega do chat.iniciado, a dúvida e o nome saem do pedido.
CREATE OR REPLACE FUNCTION rx_maria_saida_resultado(p_evento uuid, p_codigo integer) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_estado text; v_t integer; v_criado timestamptz;
BEGIN
  SELECT s.tentativas + 1, s.criado_em INTO v_t, v_criado FROM maria_saida s WHERE s.evento_id = p_evento AND s.estado = 'pendente';
  IF NOT FOUND THEN RETURN 'ignorado'; END IF;
  v_estado := CASE WHEN p_codigo BETWEEN 200 AND 299 THEN 'entregue'
                   WHEN p_codigo IN (400, 401, 403, 409) THEN 'erro'
                   WHEN v_criado < now() - interval '7 days' THEN 'desistiu'
                   ELSE 'pendente' END;
  UPDATE maria_saida s SET tentativas = v_t, ultimo_codigo = COALESCE(p_codigo, 0), estado = v_estado,
         corpo = CASE WHEN v_estado = 'pendente' THEN s.corpo END,
         fim_em = CASE WHEN v_estado = 'pendente' THEN NULL ELSE now() END,
         proxima_em = CASE WHEN v_estado = 'pendente' THEN now() + LEAST(interval '1 minute' * power(2, LEAST(v_t - 1, 11)), interval '24 hours') ELSE s.proxima_em END
   WHERE s.evento_id = p_evento;
  -- sql/125 (DEC-266, Q-CM-4): a Maria recebeu o pedido do chat: a dúvida e o nome saem do pedido na hora.
  IF v_estado = 'entregue' THEN
    UPDATE chat_pedidos h SET entregue_em = now(), duvida = NULL, nome = NULL
      FROM maria_saida s WHERE s.evento_id = p_evento AND s.tipo = 'chat.iniciado' AND h.codigo = s.ref_externa;
  END IF;
  RETURN CASE WHEN v_estado = 'pendente' THEN 'reenviar' ELSE v_estado END;
END $$;
COMMENT ON FUNCTION rx_maria_saida_resultado(uuid, integer) IS 'O 44: grava o código da Maria; 2xx = entregue, 400/401/403/409 = erro, o resto tenta de novo com a espera dobrada até 7 dias; na entrega do chat.iniciado, a dúvida e o nome saem do pedido (sql/122 e sql/125).';

-- A rx_leads_fontes do sql/124, com o pedido do chat.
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
    SELECT 'chat', h.codigo, h.criado_em, NULLIF(btrim(COALESCE(h.nome, '')), ''), NULL, NULLIF(h.telefone, ''), NULL,
           rx_lead_origem(COALESCE(h.pagina, '') || COALESCE('?utm_campaign=' || NULLIF(h.utm_campaign, ''), '')),
           h.aceite_whatsapp, jsonb_build_object('duvida', h.duvida, 'rota', h.rota, 'entregue_em', h.entregue_em),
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
COMMENT ON FUNCTION rx_leads_fontes() IS 'Cada pedido de demonstração, teste ao vivo, cadastro parado antes do aceite e pedido do chat da Maria, com o lead (md5 da pessoa) a que pertence (sql/124 e sql/125).';

-- A rx_lead_resolver do sql/124, com o h- (o pedido do chat).
CREATE OR REPLACE FUNCTION rx_lead_resolver(p text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN p ~ '^[0-9a-f]{32}$' THEN p
    WHEN p ~ '^w-\d{10,13}$' THEN (SELECT f.lead FROM rx_leads_fontes() f WHERE rx_maria_telefone(f.telefone) = rx_maria_telefone(substr(p, 3))
                                    ORDER BY f.criado_em DESC LIMIT 1)
    WHEN p ~ '^[ptch]-.{1,64}$' THEN (SELECT f.lead FROM rx_leads_fontes() f
                                      WHERE f.fonte = CASE left(p, 1) WHEN 'p' THEN 'pedido' WHEN 't' THEN 'teste' WHEN 'h' THEN 'chat' ELSE 'cadastro' END
                                        AND f.ref = substr(p, 3) LIMIT 1)
  END
$$;
COMMENT ON FUNCTION rx_lead_resolver(text) IS 'O lead a partir do que a página manda: o md5, o WhatsApp (w-) ou a fonte (p-, t-, c- ou h- e o código) (sql/124 e sql/125).';

-- A rx_limpeza_prazos do sql/124, com o pedido do chat.
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int; v_cad int; v_cham int; v_parado int; v_marcas int; v_chat int; v_chat_txt int;
BEGIN
  DELETE FROM pacientes_exclusoes x
   WHERE x.excluido_em < now() - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = x.cliente_id
                      AND (btrim(COALESCE(c.status, '')) <> 'Dados apagados' OR COALESCE(rx_data_segura(c.expurgo_em), v_hoje) > v_hoje - interval '5 years'));
  GET DIAGNOSTICS n = ROW_COUNT;
  -- Os pedidos de envio das conversas (#67, sql/059): 12 meses, como o registro da Central.
  DELETE FROM conversas_envios WHERE pedido_em < now() - interval '12 months';
  -- sql/062 (N-35): o mini teste do site (telefone e conversa do visitante) sai 90 dias depois, todo dia, como diz a
  -- Política; antes, só saía quando alguém criava um teste novo.
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  GET DIAGNOSTICS v_mini = ROW_COUNT;
  -- sql/065 (#190, DEC-168): os dados pessoais do cadastro, 5 anos depois do fim do contrato ou do teste.
  v_cad := rx_cadastro_cinco_anos();
  -- sql/121 (DEC-259): o cadastro parado há 12 meses.
  v_parado := rx_cadastro_parado_doze_meses();
  -- sql/067 (S3): os chamados de "Precisam de você" saem 30 dias depois, e na hora em que a clínica fica com os dados apagados.
  DELETE FROM atendimento_chamados h WHERE h.criado_em < now() - interval '30 days'
     OR EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = h.cliente_id AND btrim(COALESCE(c.status, '')) = 'Dados apagados');
  GET DIAGNOSTICS v_cham = ROW_COUNT;
  -- sql/125 (DEC-266, Q-CM-4): o pedido do chat da Maria. A dúvida e o nome saem quando a Maria recebe (a
  -- rx_maria_saida_resultado já limpa na hora; aqui é a segunda chance) ou, na reserva, 30 dias depois; a linha inteira
  -- (o telefone com a prova da caixa) sai em 6 meses.
  UPDATE chat_pedidos SET duvida = NULL, nome = NULL
   WHERE (duvida IS NOT NULL OR nome IS NOT NULL) AND (entregue_em IS NOT NULL OR criado_em < now() - interval '30 days');
  GET DIAGNOSTICS v_chat_txt = ROW_COUNT;
  DELETE FROM chat_pedidos WHERE criado_em < now() - interval '6 months';
  GET DIAGNOSTICS v_chat = ROW_COUNT;
  -- sql/124 (DEC-264): as marcas dos leads, depois do mini teste e do cadastro parado (o lead que saiu leva as marcas).
  v_marcas := rx_leads_marcas_limpar();
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'cadastro_parado_12_meses', v_parado, 'chamados', v_cham,
                            'leads_marcas', v_marcas, 'chat_textos', v_chat_txt, 'chat_pedidos', v_chat);
END $$;
COMMENT ON FUNCTION rx_limpeza_prazos() IS 'Prazos do sistema que o workflow 03 apaga todo dia: exclusões do titular (5 anos), pedidos de envio das conversas (12 meses), mini teste (90 dias), cadastro 5 anos depois do fim, cadastro parado há 12 meses (sql/121), chamados de "Precisam de você" (30 dias) as marcas dos leads (12 meses ou sem o lead, sql/124) e o pedido do chat da Maria (a dúvida e o nome quando entregues ou em 30 dias, a linha em 6 meses, sql/125). sql/059, 062, 065, 067, 107, 121, 124 e 125.';
