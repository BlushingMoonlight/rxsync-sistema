-- RXSync: demonstrações por link (DEC-125). Um link por clínica (rxsync.com.br/demo/clinica/#CODIGO) abre a demonstração
-- genérica do app e da central com o nome e a cor da clínica, e mostra ao Jean, na Central › Marketing › Demonstrações,
-- se o médico abriu, o que viu, o que marcou no escopo e se pediu para conversar.
-- O que é:
--   1) chaves (desligadas): tela_demonstracoes, editar_demonstracoes, demo_links (os links abrem) e demo_politica_v17 (só por
--      SQL: a demo_links só liga depois da Política v17 publicada);
--   2) tabelas: demonstracoes (os links), demonstracao_visitas, demonstracao_eventos, demonstracao_escopo e demonstracao_envios;
--   3) site (workflow 43): rx_demonstracao_site, com os limites contra abuso, e rx_demonstracao_limpar (o uso sai 180 dias
--      depois do último acesso);
--   4) Central (workflow 04): rx_central_demonstracoes (Marketing › Demonstrações);
--   5) cópias: rx_central_niveis e rx_central_leituras (sql/043), rx_central_conferir_nivel (sql/031), rx_central_limpar e
--      rx_central (sql/048), com as ações dem_* e a regra da chave demo_links.
-- Separado da demonstração sob medida do antigo cliente (sql/025, tabelas demo_*, workflow 42), que não muda.
-- Quem usa: workflow 43 (rx_demonstracao_site); workflow 04, Central (rx_central); workflow 03 (rx_central_limpar).
-- Pode rodar de novo sem problema: IF NOT EXISTS, ON CONFLICT DO NOTHING e CREATE OR REPLACE FUNCTION; não muda dado.
-- Funções copiadas (só os trechos marcados "sql/056" mudam; um SQL futuro que mexer nelas parte desta versão): as do item 5.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) chaves

-- Começam desligadas (DEC-067). demo_politica_v17 só muda por SQL: um SQL a liga depois da Política v17 no ar, e só então a
-- demo_links liga pela Central (como a prosp_politica_v10 segura o disparo da prospecção).
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('tela_demonstracoes',   'NAO', 'Marketing › Demonstrações: links, situação e o uso de cada demonstração (só leitura)', 5, false),
  ('editar_demonstracoes', 'NAO', 'Marketing › Demonstrações: criar, editar, desativar, reativar e apagar links', 5, false),
  ('demo_links',           'NAO', 'Os links de demonstração abrem (desligada, todo link mostra "não está mais ativo")', 5, false),
  ('demo_politica_v17',    'NAO', 'Política de Privacidade v17 publicada, com a seção da demonstração (DEC-125); só por SQL', 5, true)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 2) tabelas

-- Um link de demonstração por linha (DEC-125). O código é o que vai no link: quem o tem vê a demonstração com o nome da
-- clínica. A anotação e a mensagem nunca saem para o site.
CREATE TABLE IF NOT EXISTS demonstracoes (
  id                  bigserial   PRIMARY KEY,                    -- número do link (aparece como DEM-N na Central e no Telegram)
  codigo              text        NOT NULL UNIQUE,                -- 16 letras sorteadas (rx_demonstracao_codigo); vai depois do # no link
  clinica             text        NOT NULL,                       -- nome da clínica, como aparece no app e no escopo
  tratamento          text        NOT NULL,                       -- Dr. ou Dra.
  medico              text        NOT NULL,                       -- nome do médico, como aparece na central e no escopo
  especialidade       text        NOT NULL,                       -- especialidade (lista da Central ou "outra" escrita)
  cidade              text        NOT NULL DEFAULT '',            -- cidade (opcional; aparece nos exemplos de consulta)
  cor                 text        NOT NULL,                       -- uma das cores prontas (verde, azul, petroleo, vinho, roxo, grafite)
  anotacao            text        NOT NULL DEFAULT '',            -- anotação do Jean; só a Central vê
  mensagem            text        NOT NULL DEFAULT '',            -- mensagem do WhatsApp editada pelo Jean (vazio = a mensagem pronta)
  lead_codigo         text,                                       -- lead da prospecção ligado ao link (PX-…), opcional
  valida_ate          date        NOT NULL,                       -- último dia em que o link abre (padrão: 60 dias depois de criado)
  ativa               boolean     NOT NULL DEFAULT true,          -- false = desativado pela Central
  criada_em           timestamptz NOT NULL DEFAULT now(),         -- quando o link foi criado
  atualizada_em       timestamptz NOT NULL DEFAULT now(),         -- última edição pela Central
  desativada_em       timestamptz,                                -- quando foi desativado (vazio = ativo)
  primeiro_acesso     timestamptz,                                -- primeira vez que o link abriu
  ultimo_acesso       timestamptz,                                -- última atividade (abrir ou evento); conta o prazo de 180 dias
  visitas             int         NOT NULL DEFAULT 0,             -- quantas visitas (sessões) o link teve
  avisou_abriu_em     timestamptz,                                -- quando o Telegram avisou a primeira abertura
  avisou_conversar_em timestamptz,                                -- último aviso de "Quero conversar" (no máximo 1 a cada 6 horas)
  escopo_enviado_em   timestamptz,                                -- último "Enviar para a RXSync" do escopo
  tentou_inativo_em   timestamptz,                                -- última tentativa de abrir com o link desativado ou vencido
  ver_hash            text,                                       -- resumo do código de "Ver como o médico vê" (sem registro)
  ver_ate             timestamptz                                 -- até quando o "Ver como o médico vê" vale (15 minutos)
);
CREATE INDEX IF NOT EXISTS demonstracoes_ultimo_idx ON demonstracoes (ultimo_acesso);

-- Uma visita = uma sessão de um aparelho (a página sorteia os dois códigos; nada identifica a pessoa).
CREATE TABLE IF NOT EXISTS demonstracao_visitas (
  id               bigserial   PRIMARY KEY,                                              -- número da visita
  demonstracao_id  bigint      NOT NULL REFERENCES demonstracoes (id) ON DELETE CASCADE, -- o link
  aparelho         text        NOT NULL,                                                 -- código aleatório do aparelho (guardado no navegador)
  sessao           text        NOT NULL,                                                 -- código aleatório da sessão (aba aberta)
  inicio           timestamptz NOT NULL DEFAULT now(),                                   -- quando a visita começou
  fim              timestamptz NOT NULL DEFAULT now(),                                   -- último evento da visita
  eventos          int         NOT NULL DEFAULT 0,                                       -- eventos gravados (teto de 600 por visita)
  tipo_aparelho    text        NOT NULL DEFAULT '',                                      -- celular, tablet ou computador (pela tela e pelo navegador)
  navegador        text        NOT NULL DEFAULT '',                                      -- só a família (Safari, Chrome, Edge, Firefox, outro)
  ip_hash          text        NOT NULL DEFAULT '',                                      -- resumo do IP (md5 com sal), só para os limites; o IP não é guardado
  UNIQUE (demonstracao_id, sessao)
);
CREATE INDEX IF NOT EXISTS demonstracao_visitas_ip_idx ON demonstracao_visitas (ip_hash, inicio);

-- O que aconteceu em cada visita, na ordem (telas, toques, marcações, perguntas nos chats).
CREATE TABLE IF NOT EXISTS demonstracao_eventos (
  id         bigserial   PRIMARY KEY,                                                     -- número do evento
  visita_id  bigint      NOT NULL REFERENCES demonstracao_visitas (id) ON DELETE CASCADE, -- a visita
  quando     timestamptz NOT NULL,                                                        -- hora do aparelho (aceita só de 1 dia atrás a 5 minutos à frente)
  pagina     text        NOT NULL,                                                        -- entrada, app, central ou escopo
  tela       text        NOT NULL DEFAULT '',                                             -- tela da página (ex.: picadinha, ficha)
  acao       text        NOT NULL,                                                        -- o que aconteceu (ex.: abriu-tela, tocou, pergunta)
  detalhe    jsonb       NOT NULL DEFAULT '{}'                                            -- o resto, até 500 letras (ex.: o texto do botão, os segundos na tela)
);
CREATE INDEX IF NOT EXISTS demonstracao_eventos_visita_idx ON demonstracao_eventos (visita_id, quando);

-- A escolha atual de cada item do escopo da demonstração (vale a última, de qualquer aparelho).
CREATE TABLE IF NOT EXISTS demonstracao_escopo (
  demonstracao_id  bigint      NOT NULL REFERENCES demonstracoes (id) ON DELETE CASCADE, -- o link
  item             int         NOT NULL,                                                 -- número do item no escopo da demonstração (1 a 99)
  escolha          text        NOT NULL CHECK (escolha IN ('quero', 'nao_preciso', 'duvida', '')), -- vazio = sem escolha, só a anotação
  nota             text        NOT NULL DEFAULT '',                                      -- anotação do médico no item (até 500 letras)
  aparelho         text        NOT NULL DEFAULT '',                                      -- aparelho que marcou por último
  atualizado_em    timestamptz NOT NULL DEFAULT now(),                                   -- quando marcou
  PRIMARY KEY (demonstracao_id, item)
);

-- Cada "Enviar para a RXSync" (com a foto do escopo) e cada "Quero conversar".
CREATE TABLE IF NOT EXISTS demonstracao_envios (
  id               bigserial   PRIMARY KEY,                                              -- número do envio
  demonstracao_id  bigint      NOT NULL REFERENCES demonstracoes (id) ON DELETE CASCADE, -- o link
  tipo             text        NOT NULL CHECK (tipo IN ('escopo', 'conversar')),         -- o que o médico enviou
  quando           timestamptz NOT NULL DEFAULT now(),                                   -- quando
  aparelho         text        NOT NULL DEFAULT '',                                      -- de qual aparelho
  conteudo         jsonb       NOT NULL DEFAULT '{}'                                     -- escopo: as escolhas e as contagens; conversar: o texto (até 500 letras)
);
CREATE INDEX IF NOT EXISTS demonstracao_envios_idx ON demonstracao_envios (demonstracao_id, quando DESC);

-- ============================================================ 3) site (workflow 43)

-- Código do link: 16 letras e números sem os que se confundem (o alfabeto do PX-), cerca de 73 bits.
CREATE OR REPLACE FUNCTION rx_demonstracao_codigo() RETURNS text LANGUAGE plpgsql VOLATILE AS $$
DECLARE v text; a text := 'ACDEFGHJKMNPQRTUVWXY3479'; i int;
BEGIN
  LOOP
    v := '';
    FOR i IN 1..16 LOOP v := v || substr(a, 1 + (get_byte(gen_random_bytes(1), 0) % length(a)), 1); END LOOP;
    EXIT WHEN NOT EXISTS (SELECT 1 FROM demonstracoes WHERE codigo = v);
  END LOOP;
  RETURN v;
END $$;

-- Texto limpo: sem caracteres de controle, aparado e cortado.
CREATE OR REPLACE FUNCTION rx_demonstracao_texto(p text, p_max int) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT left(btrim(regexp_replace(COALESCE(p, ''), '[[:cntrl:]]+', ' ', 'g')), p_max);
$$;

-- O que o site pode saber do link: só o que aparece na tela (nunca a anotação, a mensagem nem o uso).
CREATE OR REPLACE FUNCTION rx_demonstracao_publico(dm demonstracoes) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('clinica', dm.clinica, 'tratamento', dm.tratamento, 'medico', dm.medico,
    'especialidade', dm.especialidade, 'cidade', dm.cidade, 'cor', dm.cor,
    'escopo', COALESCE((SELECT jsonb_object_agg(e.item::text, jsonb_build_object('e', e.escolha, 'n', e.nota))
                          FROM demonstracao_escopo e WHERE e.demonstracao_id = dm.id), '{}'::jsonb),
    'escopo_enviado_em', dm.escopo_enviado_em);
$$;

-- Família do navegador e tipo de aparelho, pelo navegador e pela largura da tela que a página manda.
CREATE OR REPLACE FUNCTION rx_demonstracao_aparelho(p_nav text, p_largura int) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY[
    CASE WHEN COALESCE(p_nav, '') ~* 'ipad|tablet' OR (COALESCE(p_largura, 0) BETWEEN 600 AND 1100 AND COALESCE(p_nav, '') ~* 'mobile|android|iphone|ipad')
           THEN 'tablet'
         WHEN COALESCE(p_nav, '') ~* 'mobile|android|iphone' OR COALESCE(p_largura, 0) BETWEEN 1 AND 599 THEN 'celular'
         ELSE 'computador' END,
    CASE WHEN COALESCE(p_nav, '') ~* 'edg/' THEN 'Edge' WHEN COALESCE(p_nav, '') ~* 'firefox|fxios' THEN 'Firefox'
         WHEN COALESCE(p_nav, '') ~* 'chrome|crios' THEN 'Chrome' WHEN COALESCE(p_nav, '') ~* 'safari' THEN 'Safari' ELSE 'outro' END];
$$;

-- Tudo o que o site pede (workflow 43, um só webhook). p: {tipo, codigo, aparelho, sessao, ...}. Devolve
-- {resposta, avisar}: a resposta vai para a página; "avisar" (texto) vai ao Telegram (vendas) quando não está vazio. O aviso
-- leva o número do link (DEM-N) e o nome da clínica, nunca o nome do médico nem o código (DEC-125).
-- Link inexistente, desativado, vencido ou com a chave demo_links desligada: a mesma resposta {ok:false, inativo:true}
-- (a página mostra "não está mais ativo"). Limites: 30 códigos errados por IP por hora; 50 visitas novas por IP por dia;
-- 600 eventos por visita; 5.000 eventos por link por dia; 50 eventos por lote.
CREATE OR REPLACE FUNCTION rx_demonstracao_site(p jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  dm demonstracoes; vi demonstracao_visitas; v_tipo text := COALESCE(p->>'tipo', ''); v_cod text := upper(COALESCE(p->>'codigo', ''));
  v_ap text := lower(COALESCE(p->>'aparelho', '')); v_ses text := lower(COALESCE(p->>'sessao', '')); v_iph text;
  v_hora text := to_char(now(), 'YYYYMMDDHH24'); v_n int; v_ver boolean := false; v_disp text[]; v_novo boolean := false;
  e jsonb; v_q timestamptz; v_t numeric; v_k int := 0; v_ac text; v_det jsonb; it record; v_cont jsonb; v_aviso text := '';
  inativo CONSTANT jsonb := jsonb_build_object('ok', false, 'inativo', true);
BEGIN
  v_iph := CASE WHEN btrim(COALESCE(p_ip, '')) = '' THEN '' ELSE md5(btrim(p_ip) || ':rxsync-demo') END;
  IF v_tipo NOT IN ('abrir', 'eventos', 'escopo', 'conversar') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'pedido'), 'avisar', '');
  END IF;
  IF v_ap !~ '^[0-9a-f-]{16,40}$' OR v_ses !~ '^[0-9a-f-]{16,40}$' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'pedido'), 'avisar', '');
  END IF;
  -- Código errado demais do mesmo IP: para de procurar (contra quem tenta adivinhar).
  IF v_iph <> '' AND COALESCE((SELECT (valor->>'n')::int FROM estado_workflows WHERE workflow = '43_codigo' AND chave = v_iph || ':' || v_hora), 0) >= 30 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'limite', true), 'avisar', '');
  END IF;
  SELECT * INTO dm FROM demonstracoes WHERE codigo = v_cod AND v_cod ~ '^[ACDEFGHJKMNPQRTUVWXY3479]{16}$' FOR UPDATE;
  IF dm.id IS NULL THEN
    IF v_iph <> '' THEN
      INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('43_codigo', v_iph || ':' || v_hora, '{"n": 1}')
      ON CONFLICT (workflow, chave) DO UPDATE SET valor = jsonb_build_object('n', COALESCE((estado_workflows.valor->>'n')::int, 0) + 1), atualizado_em = now();
    END IF;
    RETURN jsonb_build_object('resposta', inativo, 'avisar', '');
  END IF;
  IF rx_central_cfg('demo_links') <> 'SIM' OR NOT dm.ativa OR dm.valida_ate < rx_central_hoje() THEN
    UPDATE demonstracoes SET tentou_inativo_em = now() WHERE id = dm.id;
    RETURN jsonb_build_object('resposta', inativo, 'avisar', '');
  END IF;
  -- "Ver como o médico vê" (Central): mostra a demonstração sem registrar nada e sem avisar.
  IF COALESCE(p->>'ver', '') <> '' AND dm.ver_hash IS NOT NULL AND dm.ver_ate > now() AND rx_central_sha(p->>'ver') = dm.ver_hash THEN
    v_ver := true;
  END IF;

  IF v_tipo = 'abrir' THEN
    IF v_ver THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ver', true, 'dados', rx_demonstracao_publico(dm)), 'avisar', '');
    END IF;
    SELECT * INTO vi FROM demonstracao_visitas WHERE demonstracao_id = dm.id AND sessao = v_ses;
    IF vi.id IS NULL THEN
      IF v_iph <> '' AND (SELECT count(*) FROM demonstracao_visitas WHERE ip_hash = v_iph AND inicio > now() - interval '24 hours') >= 50 THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'limite', true), 'avisar', '');
      END IF;
      v_disp := rx_demonstracao_aparelho(p_nav, CASE WHEN COALESCE(p->>'largura', '') ~ '^\d{1,5}$' THEN (p->>'largura')::int END);
      INSERT INTO demonstracao_visitas (demonstracao_id, aparelho, sessao, tipo_aparelho, navegador, ip_hash)
      VALUES (dm.id, v_ap, v_ses, v_disp[1], v_disp[2], v_iph) RETURNING * INTO vi;
      v_novo := true;
    END IF;
    UPDATE demonstracoes SET primeiro_acesso = COALESCE(primeiro_acesso, now()), ultimo_acesso = now(),
      visitas = visitas + CASE WHEN v_novo THEN 1 ELSE 0 END,
      avisou_abriu_em = COALESCE(avisou_abriu_em, now())
     WHERE id = dm.id;
    IF dm.avisou_abriu_em IS NULL THEN
      v_aviso := '🔗 Demonstração aberta: ' || dm.clinica || ' (DEM-' || dm.id || ').' || E'\nVeja na Central › Marketing › Demonstrações.';
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', rx_demonstracao_publico(dm)), 'avisar', v_aviso);
  END IF;

  IF v_ver THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ver', true), 'avisar', ''); END IF;
  SELECT * INTO vi FROM demonstracao_visitas WHERE demonstracao_id = dm.id AND sessao = v_ses;
  IF vi.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'abrir_antes'), 'avisar', ''); END IF;
  UPDATE demonstracao_visitas SET fim = now() WHERE id = vi.id;   -- a visita dura até o último pedido dela

  IF v_tipo = 'eventos' THEN
    IF COALESCE(jsonb_typeof(p->'eventos'), '') <> 'array' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'pedido'), 'avisar', ''); END IF;
    SELECT count(*) INTO v_n FROM demonstracao_eventos ev JOIN demonstracao_visitas x ON x.id = ev.visita_id
     WHERE x.demonstracao_id = dm.id AND ev.quando > now() - interval '24 hours';
    FOR e IN SELECT value FROM jsonb_array_elements(p->'eventos') LIMIT 50 LOOP
      EXIT WHEN vi.eventos + v_k >= 600 OR v_n + v_k >= 5000;
      CONTINUE WHEN COALESCE(jsonb_typeof(e), '') <> 'object';
      v_ac := COALESCE(e->>'acao', '');
      CONTINUE WHEN v_ac !~ '^[a-z][a-z0-9-]{1,30}$' OR COALESCE(e->>'pagina', '') NOT IN ('entrada', 'app', 'central', 'escopo');
      v_q := now();
      IF COALESCE(e->>'t', '') ~ '^\d{12,14}$' THEN
        v_t := (e->>'t')::numeric / 1000;
        IF to_timestamp(v_t) BETWEEN now() - interval '1 day' AND now() + interval '5 minutes' THEN v_q := to_timestamp(v_t); END IF;
      END IF;
      v_det := CASE WHEN jsonb_typeof(e->'detalhe') = 'object' AND length((e->'detalhe')::text) <= 500 THEN e->'detalhe' ELSE '{}'::jsonb END;
      INSERT INTO demonstracao_eventos (visita_id, quando, pagina, tela, acao, detalhe)
      VALUES (vi.id, v_q, e->>'pagina', left(regexp_replace(COALESCE(e->>'tela', ''), '[^a-z0-9-]', '', 'g'), 40), v_ac, v_det);
      v_k := v_k + 1;
    END LOOP;
    UPDATE demonstracao_visitas SET eventos = eventos + v_k WHERE id = vi.id;
    UPDATE demonstracoes SET ultimo_acesso = now() WHERE id = dm.id;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'gravados', v_k), 'avisar', '');
  END IF;

  IF v_tipo = 'escopo' THEN
    IF COALESCE(jsonb_typeof(p->'escolhas'), '') <> 'object' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'pedido'), 'avisar', ''); END IF;
    FOR it IN SELECT key, value FROM jsonb_each(p->'escolhas') LIMIT 100 LOOP
      CONTINUE WHEN it.key !~ '^\d{1,2}$' OR it.key::int < 1 OR jsonb_typeof(it.value) <> 'object';
      CONTINUE WHEN COALESCE(it.value->>'e', '') NOT IN ('quero', 'nao_preciso', 'duvida', '');
      INSERT INTO demonstracao_escopo (demonstracao_id, item, escolha, nota, aparelho, atualizado_em)
      VALUES (dm.id, it.key::int, COALESCE(it.value->>'e', ''), rx_demonstracao_texto(it.value->>'n', 500), v_ap, now())
      ON CONFLICT (demonstracao_id, item) DO UPDATE SET escolha = EXCLUDED.escolha, nota = EXCLUDED.nota,
        aparelho = EXCLUDED.aparelho, atualizado_em = now();
    END LOOP;
    UPDATE demonstracoes SET ultimo_acesso = now() WHERE id = dm.id;
    IF COALESCE(p->>'enviar', '') = 'true' THEN
      SELECT jsonb_build_object('quero', count(*) FILTER (WHERE escolha = 'quero'), 'duvida', count(*) FILTER (WHERE escolha = 'duvida'),
               'nao_preciso', count(*) FILTER (WHERE escolha = 'nao_preciso'),
               'escolhas', COALESCE(jsonb_object_agg(item::text, jsonb_build_object('e', escolha, 'n', nota)), '{}'::jsonb))
        INTO v_cont FROM demonstracao_escopo WHERE demonstracao_id = dm.id;
      INSERT INTO demonstracao_envios (demonstracao_id, tipo, aparelho, conteudo) VALUES (dm.id, 'escopo', v_ap, v_cont);
      -- Um aviso a cada 10 minutos, no máximo (quem reenvia em seguida não repete o Telegram).
      IF dm.escopo_enviado_em IS NULL OR dm.escopo_enviado_em < now() - interval '10 minutes' THEN
        v_aviso := '📋 Demonstração: escopo enviado · ' || dm.clinica || ' (DEM-' || dm.id || '): ' || (v_cont->>'quero') || ' quero, '
          || (v_cont->>'duvida') || ' com dúvida, ' || (v_cont->>'nao_preciso') || ' não preciso.' || E'\nVeja na Central › Marketing › Demonstrações.';
      END IF;
      UPDATE demonstracoes SET escopo_enviado_em = now() WHERE id = dm.id;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'enviado', true), 'avisar', v_aviso);
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true), 'avisar', '');
  END IF;

  -- conversar
  INSERT INTO demonstracao_envios (demonstracao_id, tipo, aparelho, conteudo)
  VALUES (dm.id, 'conversar', v_ap, jsonb_build_object('texto', rx_demonstracao_texto(p->>'texto', 500)));
  UPDATE demonstracoes SET ultimo_acesso = now() WHERE id = dm.id;
  IF dm.avisou_conversar_em IS NULL OR dm.avisou_conversar_em < now() - interval '6 hours' THEN
    v_aviso := '💬 Demonstração: quer conversar · ' || dm.clinica || ' (DEM-' || dm.id || ').' || E'\nVeja na Central › Marketing › Demonstrações.';
    UPDATE demonstracoes SET avisou_conversar_em = now() WHERE id = dm.id;
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true), 'avisar', v_aviso);
END $$;

-- Prazo (DEC-125): o uso de cada link (visitas, eventos, escolhas e envios) sai 180 dias depois do último acesso (ou da
-- criação, se nunca abriu). O próprio link (clínica, médico, anotação) sai quando também já venceu há 180 dias, para nada
-- ficar sem prazo. Os contadores de código errado saem depois de 2 horas. Chamada pela rx_central_limpar (03).
CREATE OR REPLACE FUNCTION rx_demonstracao_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'; n int;
BEGIN
  DELETE FROM demonstracao_visitas v USING demonstracoes d
   WHERE d.id = v.demonstracao_id AND COALESCE(d.ultimo_acesso, d.criada_em) < now() - interval '180 days';
  GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('demonstracao_visitas', n);
  DELETE FROM demonstracao_escopo e USING demonstracoes d
   WHERE d.id = e.demonstracao_id AND COALESCE(d.ultimo_acesso, d.criada_em) < now() - interval '180 days';
  DELETE FROM demonstracao_envios e USING demonstracoes d
   WHERE d.id = e.demonstracao_id AND COALESCE(d.ultimo_acesso, d.criada_em) < now() - interval '180 days';
  DELETE FROM demonstracoes
   WHERE COALESCE(ultimo_acesso, criada_em) < now() - interval '180 days' AND valida_ate < rx_central_hoje() - 180;
  GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('demonstracoes', n);
  DELETE FROM estado_workflows WHERE workflow = '43_codigo' AND atualizado_em < now() - interval '2 hours';
  RETURN r;
END $$;

-- ============================================================ 4) Central › Marketing › Demonstrações (workflow 04)

-- Link e mensagem pronta do WhatsApp (a Central mostra; o Jean edita e guarda a dele).
CREATE OR REPLACE FUNCTION rx_demonstracao_link(dm demonstracoes) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT 'https://rxsync.com.br/demo/clinica/#' || dm.codigo;
$$;
CREATE OR REPLACE FUNCTION rx_demonstracao_mensagem_pronta(dm demonstracoes) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT 'Olá, ' || dm.tratamento || ' ' || split_part(btrim(dm.medico), ' ', 1) || '! Preparei uma demonstração do app de acompanhamento '
    || 'com a marca ' || dm.clinica || ': o app que o paciente usa e a central onde '
    || CASE WHEN dm.tratamento = 'Dra.' THEN 'a senhora' ELSE 'o senhor' END || ' acompanha cada um. É só tocar: ' || rx_demonstracao_link(dm);
$$;

-- Situação para a lista: desativado, vencido, nunca abriu, ativo hoje ou abriu.
CREATE OR REPLACE FUNCTION rx_demonstracao_situacao(dm demonstracoes) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN NOT dm.ativa THEN 'desativado' WHEN dm.valida_ate < rx_central_hoje() THEN 'vencido'
              WHEN dm.primeiro_acesso IS NULL THEN 'nunca_abriu'
              WHEN (dm.ultimo_acesso AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje() THEN 'ativo_hoje'
              ELSE 'abriu' END;
$$;

-- Ações da aba (rx_central já conferiu a sessão e o nível). Chaves: tela_demonstracoes (leituras) e editar_demonstracoes
-- (edições). Leituras: dem_lista, dem_link, dem_visita. Edições: dem_criar (1), dem_editar (2), dem_desativar (1),
-- dem_reativar (1), dem_ver (1), dem_apagar (3, o nome da clínica).
CREATE OR REPLACE FUNCTION rx_central_demonstracoes(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  dm demonstracoes; v_id bigint; v_pag int; v_busca text := rx_texto_busca(COALESCE(d->>'busca', '')); v_filtro text := COALESCE(d->>'filtro', 'todos');
  v_dias int; c jsonb := COALESCE(d->'campos', '{}'); v_erros text[] := '{}'; v_cor text; v_trat text; v_lead text; v_tok text; v_antes jsonb;
  CORES CONSTANT text[] := ARRAY['verde', 'azul', 'petroleo', 'vinho', 'roxo', 'grafite'];
  LEITURAS CONSTANT text[] := ARRAY['dem_lista', 'dem_link', 'dem_visita'];
BEGIN
  IF rx_central_cfg('tela_demonstracoes') <> 'SIM' THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('desligada', true, 'chave', 'tela_demonstracoes', 'mensagem', 'Esta tela está desligada.'));
  END IF;
  IF NOT (p_acao = ANY (LEITURAS)) AND rx_central_cfg('editar_demonstracoes') <> 'SIM' THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('desligada', true, 'chave', 'editar_demonstracoes', 'mensagem', 'As edições das demonstrações estão desligadas.'));
  END IF;
  v_id := CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
  IF p_acao NOT IN ('dem_lista', 'dem_criar', 'dem_visita') THEN
    SELECT * INTO dm FROM demonstracoes WHERE id = v_id FOR UPDATE;
    IF dm.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Link não encontrado.')); END IF;
  END IF;

  IF p_acao = 'dem_lista' THEN
    v_pag := GREATEST(1, CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN (d->>'pagina')::int ELSE 1 END);
    RETURN rx_prosp_resp(true, (
      WITH l AS (
        SELECT x.*, rx_demonstracao_situacao(x) AS sit FROM demonstracoes x
         WHERE (v_busca = '' OR rx_texto_busca(x.clinica || ' ' || x.medico || ' ' || x.cidade || ' ' || COALESCE(x.lead_codigo, '')) LIKE '%' || v_busca || '%')
      ), f AS (
        SELECT * FROM l WHERE v_filtro = 'todos' OR (v_filtro = 'nunca_abriu' AND sit = 'nunca_abriu')
          OR (v_filtro = 'abriu' AND sit IN ('abriu', 'ativo_hoje')) OR (v_filtro = 'ativo_hoje' AND sit = 'ativo_hoje')
          OR (v_filtro = 'inativos' AND sit IN ('desativado', 'vencido'))
      )
      SELECT jsonb_build_object(
        'total', (SELECT count(*) FROM f), 'pagina', v_pag,
        'contagem', (SELECT jsonb_build_object('todos', count(*), 'nunca_abriu', count(*) FILTER (WHERE sit = 'nunca_abriu'),
                       'abriu', count(*) FILTER (WHERE sit IN ('abriu', 'ativo_hoje')), 'ativo_hoje', count(*) FILTER (WHERE sit = 'ativo_hoje'),
                       'inativos', count(*) FILTER (WHERE sit IN ('desativado', 'vencido'))) FROM l),
        'links', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', f.id, 'clinica', f.clinica, 'tratamento', f.tratamento, 'medico', f.medico,
                   'especialidade', f.especialidade, 'cidade', f.cidade, 'cor', f.cor, 'situacao', f.sit, 'criada_em', f.criada_em,
                   'primeiro_acesso', f.primeiro_acesso, 'ultimo_acesso', f.ultimo_acesso, 'visitas', f.visitas, 'valida_ate', f.valida_ate,
                   'lead_codigo', f.lead_codigo, 'escopo_enviado_em', f.escopo_enviado_em, 'conversar_em', f.avisou_conversar_em)
                   ORDER BY COALESCE(f.ultimo_acesso, f.criada_em) DESC, f.id DESC)
                   FROM (SELECT * FROM f ORDER BY COALESCE(ultimo_acesso, criada_em) DESC, id DESC OFFSET (v_pag - 1) * 50 LIMIT 50) f), '[]'::jsonb))));

  ELSIF p_acao = 'dem_link' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('link', jsonb_build_object(
      'id', dm.id, 'codigo', dm.codigo, 'endereco', rx_demonstracao_link(dm), 'clinica', dm.clinica, 'tratamento', dm.tratamento,
      'medico', dm.medico, 'especialidade', dm.especialidade, 'cidade', dm.cidade, 'cor', dm.cor, 'anotacao', dm.anotacao,
      'mensagem', CASE WHEN btrim(dm.mensagem) = '' THEN rx_demonstracao_mensagem_pronta(dm) ELSE dm.mensagem END,
      'mensagem_editada', btrim(dm.mensagem) <> '', 'lead_codigo', dm.lead_codigo, 'valida_ate', dm.valida_ate, 'ativa', dm.ativa,
      'situacao', rx_demonstracao_situacao(dm), 'criada_em', dm.criada_em, 'desativada_em', dm.desativada_em,
      'primeiro_acesso', dm.primeiro_acesso, 'ultimo_acesso', dm.ultimo_acesso, 'visitas', dm.visitas,
      'tentou_inativo_em', dm.tentou_inativo_em, 'escopo_enviado_em', dm.escopo_enviado_em),
      'uso', jsonb_build_object(
        'segundos', COALESCE((SELECT sum(extract(epoch FROM v.fim - v.inicio))::int FROM demonstracao_visitas v WHERE v.demonstracao_id = dm.id), 0),
        'aparelhos', COALESCE((SELECT jsonb_object_agg(t, n) FROM (SELECT tipo_aparelho AS t, count(DISTINCT aparelho) AS n FROM demonstracao_visitas
                                WHERE demonstracao_id = dm.id GROUP BY 1) a), '{}'::jsonb),
        'telas', COALESCE((SELECT jsonb_agg(jsonb_build_object('pagina', pagina, 'tela', tela, 'vezes', vezes, 'segundos', seg) ORDER BY seg DESC, vezes DESC)
                   FROM (SELECT ev.pagina, ev.tela, count(*) FILTER (WHERE ev.acao = 'abriu-tela') AS vezes,
                                COALESCE(sum(CASE WHEN ev.acao = 'saiu-tela' AND COALESCE(ev.detalhe->>'s', '') ~ '^\d{1,6}$' THEN (ev.detalhe->>'s')::int END), 0) AS seg
                           FROM demonstracao_eventos ev JOIN demonstracao_visitas v ON v.id = ev.visita_id
                          WHERE v.demonstracao_id = dm.id AND ev.acao IN ('abriu-tela', 'saiu-tela') GROUP BY 1, 2 ORDER BY 4 DESC, 3 DESC LIMIT 15) t), '[]'::jsonb),
        'toques', COALESCE((SELECT jsonb_agg(jsonb_build_object('pagina', pagina, 'alvo', alvo, 'vezes', vezes) ORDER BY vezes DESC)
                   FROM (SELECT ev.pagina, COALESCE(NULLIF(ev.detalhe->>'alvo', ''), ev.acao) AS alvo, count(*) AS vezes
                           FROM demonstracao_eventos ev JOIN demonstracao_visitas v ON v.id = ev.visita_id
                          WHERE v.demonstracao_id = dm.id AND ev.acao IN ('tocou', 'tocou-item') GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 15) t), '[]'::jsonb),
        'perguntas', COALESCE((SELECT jsonb_agg(jsonb_build_object('quando', ev.quando, 'chat', ev.detalhe->>'chat', 'texto', ev.detalhe->>'texto') ORDER BY ev.quando DESC)
                   FROM demonstracao_eventos ev JOIN demonstracao_visitas v ON v.id = ev.visita_id
                  WHERE v.demonstracao_id = dm.id AND ev.acao = 'pergunta'), '[]'::jsonb),
        'escopo', COALESCE((SELECT jsonb_agg(jsonb_build_object('item', item, 'escolha', escolha, 'nota', nota, 'atualizado_em', atualizado_em) ORDER BY item)
                   FROM demonstracao_escopo WHERE demonstracao_id = dm.id), '[]'::jsonb),
        'envios', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', id, 'tipo', tipo, 'quando', quando, 'conteudo', conteudo) ORDER BY quando DESC)
                   FROM (SELECT * FROM demonstracao_envios WHERE demonstracao_id = dm.id ORDER BY quando DESC LIMIT 30) e), '[]'::jsonb),
        'visitas', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', id, 'inicio', inicio, 'fim', fim, 'segundos', extract(epoch FROM fim - inicio)::int,
                   'eventos', eventos, 'tipo_aparelho', tipo_aparelho, 'navegador', navegador, 'aparelho', left(aparelho, 6)) ORDER BY inicio DESC)
                   FROM (SELECT * FROM demonstracao_visitas WHERE demonstracao_id = dm.id ORDER BY inicio DESC LIMIT 100) v), '[]'::jsonb))));

  ELSIF p_acao = 'dem_visita' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('eventos', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('quando', ev.quando, 'pagina', ev.pagina, 'tela', ev.tela, 'acao', ev.acao, 'detalhe', ev.detalhe) ORDER BY ev.quando, ev.id)
        FROM demonstracao_eventos ev WHERE ev.visita_id = v_id), '[]'::jsonb)));

  ELSIF p_acao IN ('dem_criar', 'dem_editar') THEN
    IF p_acao = 'dem_editar' THEN
      v_antes := jsonb_build_object('clinica', dm.clinica, 'tratamento', dm.tratamento, 'medico', dm.medico, 'especialidade', dm.especialidade,
        'cidade', dm.cidade, 'cor', dm.cor, 'valida_ate', dm.valida_ate, 'lead_codigo', dm.lead_codigo);
      c := v_antes || jsonb_build_object('anotacao', dm.anotacao, 'mensagem', dm.mensagem) || c;
    END IF;
    v_trat := CASE WHEN c->>'tratamento' IN ('Dr.', 'Dra.') THEN c->>'tratamento' END;
    v_cor := CASE WHEN c->>'cor' = ANY (CORES) THEN c->>'cor' END;
    v_lead := NULLIF(upper(btrim(COALESCE(c->>'lead_codigo', ''))), '');
    IF rx_demonstracao_texto(c->>'clinica', 60) = '' THEN v_erros := array_append(v_erros, 'o nome da clínica'); END IF;
    IF v_trat IS NULL THEN v_erros := array_append(v_erros, 'Dr. ou Dra.'); END IF;
    IF rx_demonstracao_texto(c->>'medico', 60) = '' THEN v_erros := array_append(v_erros, 'o nome do médico'); END IF;
    IF rx_demonstracao_texto(c->>'especialidade', 40) = '' THEN v_erros := array_append(v_erros, 'a especialidade'); END IF;
    IF v_cor IS NULL THEN v_erros := array_append(v_erros, 'a cor'); END IF;
    IF v_lead IS NOT NULL AND v_lead !~ '^PX-[ACDEFGHJKMNPQRTUVWXY3479]{5}$' THEN v_erros := array_append(v_erros, 'o código do lead (PX- e 5 letras)'); END IF;
    IF p_acao = 'dem_criar' THEN
      v_dias := CASE WHEN COALESCE(c->>'dias', '') ~ '^\d{1,3}$' THEN (c->>'dias')::int ELSE 60 END;
      IF v_dias < 1 OR v_dias > 365 THEN v_erros := array_append(v_erros, 'a validade (1 a 365 dias)'); END IF;
    ELSIF COALESCE(c->>'valida_ate', '') !~ '^\d{4}-\d{2}-\d{2}$' THEN v_erros := array_append(v_erros, 'a validade');
    END IF;
    IF array_length(v_erros, 1) > 0 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Confira ' || array_to_string(v_erros, ', ') || '.'));
    END IF;
    IF p_acao = 'dem_criar' THEN
      INSERT INTO demonstracoes (codigo, clinica, tratamento, medico, especialidade, cidade, cor, anotacao, mensagem, lead_codigo, valida_ate)
      VALUES (rx_demonstracao_codigo(), rx_demonstracao_texto(c->>'clinica', 60), v_trat, rx_demonstracao_texto(c->>'medico', 60),
              rx_demonstracao_texto(c->>'especialidade', 40), rx_demonstracao_texto(c->>'cidade', 40), v_cor,
              rx_demonstracao_texto(c->>'anotacao', 1000), rx_demonstracao_texto(c->>'mensagem', 1000), v_lead, rx_central_hoje() + v_dias)
      RETURNING * INTO dm;
      PERFORM rx_central_registrar('dem_criar', jsonb_build_object('id', dm.id, 'clinica', dm.clinica), p_ip, p_nav, p_sessao);
    ELSE
      IF (c->>'valida_ate')::date < rx_central_hoje() THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A validade precisa ser hoje ou depois.'));
      END IF;
      UPDATE demonstracoes SET clinica = rx_demonstracao_texto(c->>'clinica', 60), tratamento = v_trat, medico = rx_demonstracao_texto(c->>'medico', 60),
        especialidade = rx_demonstracao_texto(c->>'especialidade', 40), cidade = rx_demonstracao_texto(c->>'cidade', 40), cor = v_cor,
        anotacao = rx_demonstracao_texto(c->>'anotacao', 1000), mensagem = rx_demonstracao_texto(c->>'mensagem', 1000),
        lead_codigo = v_lead, valida_ate = (c->>'valida_ate')::date, atualizada_em = now()
       WHERE id = dm.id RETURNING * INTO dm;
      PERFORM rx_central_registrar('dem_editar', jsonb_build_object('id', dm.id, 'antes', v_antes,
        'depois', jsonb_build_object('clinica', dm.clinica, 'tratamento', dm.tratamento, 'medico', dm.medico, 'especialidade', dm.especialidade,
          'cidade', dm.cidade, 'cor', dm.cor, 'valida_ate', dm.valida_ate, 'lead_codigo', dm.lead_codigo)), p_ip, p_nav, p_sessao);
    END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('id', dm.id, 'endereco', rx_demonstracao_link(dm),
      'mensagem', CASE WHEN btrim(dm.mensagem) = '' THEN rx_demonstracao_mensagem_pronta(dm) ELSE dm.mensagem END));

  ELSIF p_acao = 'dem_desativar' THEN
    UPDATE demonstracoes SET ativa = false, desativada_em = now(), atualizada_em = now() WHERE id = dm.id;
    PERFORM rx_central_registrar('dem_desativar', jsonb_build_object('id', dm.id, 'clinica', dm.clinica), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Link desativado: quem abrir vê que ele não está mais ativo.'));

  ELSIF p_acao = 'dem_reativar' THEN
    IF dm.valida_ate < rx_central_hoje() THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'O link venceu: mude a validade em Editar e reative depois.'));
    END IF;
    UPDATE demonstracoes SET ativa = true, desativada_em = NULL, atualizada_em = now() WHERE id = dm.id;
    PERFORM rx_central_registrar('dem_reativar', jsonb_build_object('id', dm.id, 'clinica', dm.clinica), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Link ativo de novo.'));

  ELSIF p_acao = 'dem_ver' THEN
    -- "Ver como o médico vê": um código que vale 15 minutos e faz o site mostrar a demonstração sem registrar nada.
    v_tok := rx_central_sorteio(16);
    UPDATE demonstracoes SET ver_hash = rx_central_sha(v_tok), ver_ate = now() + interval '15 minutes' WHERE id = dm.id;
    RETURN rx_prosp_resp(true, jsonb_build_object('endereco', rx_demonstracao_link(dm) || '&ver=' || v_tok));

  ELSIF p_acao = 'dem_apagar' THEN
    DELETE FROM demonstracoes WHERE id = dm.id;
    PERFORM rx_central_registrar('dem_apagar', jsonb_build_object('id', dm.id, 'clinica', dm.clinica), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Link e todo o registro dele apagados.'));
  END IF;
  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;

-- ============================================================ 5) Central: níveis, leituras, nível 3, limpeza e a função que o 04 chama

-- Níveis (cópia do sql/043). sql/056: as ações dem_* e a regra da chave demo_links.
CREATE OR REPLACE FUNCTION rx_central_niveis() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'acoes', '{
      "cliente_editar_assistente": 1, "cliente_editar_configuracoes": 1, "cliente_editar_recursos": 1, "editar_limites": 1,
      "franquia_aviso_registrar": 1, "chave_api_limites": 1, "asaas_foto_atualizar": 1,
      "situacao_pausar": 2, "situacao_retomar": 2, "situacao_reativar": 2, "cancelamento_desfazer": 2,
      "link_painel_reenviar": 2, "link_conectar_reenviar": 2, "reenviar_onboarding": 2, "recurso_liberar": 2, "recurso_revogar": 2,
      "cliente_editar_empresa": 2, "chave_api_criar": 2, "aviso_destino_definir": 2, "aviso_destino_desligar": 2, "desfazer": 2,
      "plano_trocar": 3, "situacao_suspender": 3, "cancelamento_agendar": 3, "preco_especial": 3, "cobranca_proxima_data": 3,
      "cobranca_vencimento": 3, "implantacao_isentar": 3, "pagamento_receber_dinheiro": 3, "teste_estender": 3,
      "link_painel_novo": 3, "chave_api_revogar": 3, "cobranca_teste_definir": 3,
      "prosp_campanha_salvar": 1, "prosp_conjunto_salvar": 1, "prosp_anuncio_salvar": 1, "prosp_duplicar": 1, "prosp_regra_salvar": 1,
      "prosp_regra_ligar": 1, "prosp_anotar": 1, "prosp_custos_salvar": 1, "prosp_relatorio_salvar": 1, "prosp_numero_situacao": 1,
      "prosp_lead_aprovar": 1, "prosp_lead_marcar": 1, "prosp_lead_assumir": 1, "prosp_ligar": 2, "prosp_apagar_rascunho": 2,
      "prosp_numero_criar": 2, "prosp_numero_qr": 2, "prosp_numero_desconectar": 2, "prosp_numero_webhook": 2, "prosp_numero_teto": 2,
      "prosp_buscar_agora": 2, "prosp_leads_aprovar_todos": 2, "prosp_lead_nao_contatar": 2, "prosp_lead_devolver": 2, "prosp_exportar": 2,
      "prosp_encerrar": 3, "prosp_numero_apagar": 3,
      "prosp_publico_salvar": 1, "prosp_publico_renomear": 1, "prosp_publico_duplicar": 1, "prosp_publico_contato_marcar": 1,
      "prosp_publico_buscar": 2, "prosp_publico_contatos_lote": 2, "prosp_publico_arquivar": 2, "prosp_creditos_teto_salvar": 2,
      "prosp_simular": 1,
      "prosp_sugerir": 2,
      "dem_criar": 1, "dem_desativar": 1, "dem_reativar": 1, "dem_ver": 1, "dem_editar": 2, "dem_apagar": 3
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave",
      "prosp_ligar": "desligar/pausar = um toque (nível 1); ligar campanha = nível 3 (nome da campanha); ligar conjunto, anúncio ou número = nível 2",
      "prosp_salvar": "salvar uma camada ativa sobe para o nível 2; trocar o número de um conjunto = nível 3 (nome do conjunto)",
      "prosp_regra_ligar": "desligar uma regra sua = nível 2",
      "prosp_encerrar": "nível 3: o nome da campanha, do conjunto ou do anúncio",
      "prosp_numero_apagar": "nível 3: o nome da instância (prospec-…)",
      "prosp_publico_salvar": "nível 2 quando um conjunto ativo usa o público",
      "prosp_publico_contato_marcar": "tirar = um toque; pôr de volta = nível 2 quando um conjunto ativo usa o público",
      "prosp_conjunto_publicos": "pôr um público num conjunto ativo = nível 3 (nome do conjunto)",
      "ligar_chave": "prosp_busca e prosp_ia: ligar = nível 2; prosp_disparo: ligar = nível 3 (\"Disparo de prospecção\") e só com a Política v10 e o balanceamento; desligar = um toque",
      "nivel_3_senha": "nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas (DEC-095)",
      "prosp_sugerir": "nível 2; só com a chave prosp_politica_sugestoes (só por SQL, DEC-098)",
      "dem_apagar": "nível 3: o nome da clínica do link (apaga o link e todo o uso dele)",
      "ligar_chave_demo": "demo_links: ligar = nível 2 e só com a Política v17 publicada (chave demo_politica_v17, só por SQL, DEC-125); desligar = um toque"
    }'::jsonb);
$$;

-- Leituras sem nível (cópia do sql/043). sql/056: dem_lista, dem_link e dem_visita.
CREATE OR REPLACE FUNCTION rx_central_leituras() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo',
    'registro', 'chaves_api', 'agregados', 'cliente_sensivel',
    'prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
    'prosp_relatorio', 'prosp_buscas', 'prosp_publicos', 'prosp_publico',   -- sql/036
    'prosp_prompt_ver', 'prosp_prompt_texto',   -- sql/041
    'prosp_conversas',   -- sql/043
    'dem_lista', 'dem_link', 'dem_visita'];   -- sql/056
$$;

-- Confere o nível (cópia do sql/031). sql/056: dem_apagar pede o nome da clínica do link.
CREATE OR REPLACE FUNCTION rx_central_conferir_nivel(p_acao text, d jsonb, p_nivel int) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_nome text;
BEGIN
  IF p_nivel IS NULL OR p_nivel <= 1 THEN RETURN NULL; END IF;
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('ok', false, 'nivel', p_nivel, 'mensagem', 'Toque em Confirmar para seguir.');
  END IF;
  IF p_nivel = 2 THEN RETURN NULL; END IF;
  -- Prospecção (sql/031): no nível 3 se digita o nome da campanha, do conjunto, do anúncio, da instância ou da chave.
  IF p_acao LIKE 'prosp\_%' OR p_acao LIKE 'ligar\_chave\_prosp%' THEN
    v_nome := rx_prosp_nome_nivel3(p_acao, d);
    IF v_nome IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Não encontrei o que confirmar.'); END IF;
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (' || v_nome || ').');
    END IF;
    RETURN NULL;
  END IF;
  -- sql/056 (DEC-125): apagar um link de demonstração pede o nome da clínica do link (não é cliente).
  IF p_acao = 'dem_apagar' THEN
    SELECT clinica INTO v_nome FROM demonstracoes WHERE id = CASE WHEN COALESCE(d ->> 'id', '') ~ '^\d{1,18}$' THEN (d ->> 'id')::bigint END;
    IF v_nome IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Link não encontrado.'); END IF;
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome da clínica (' || v_nome || ').');
    END IF;
    RETURN NULL;
  END IF;
  -- Nível 3: o nome da clínica que a ação muda (na chave da API, a clínica dona da chave).
  IF p_acao = 'chave_api_revogar' THEN
    SELECT x.* INTO c FROM api_chaves k JOIN cadastro x ON x.cliente_id = k.cliente_id
     WHERE k.id = CASE WHEN COALESCE(d ->> 'id', '') ~ '^\d{1,18}$' THEN (d ->> 'id')::bigint END ORDER BY x.row_number LIMIT 1;
  ELSE
    SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d ->> 'cliente_id', '') ORDER BY row_number LIMIT 1;
  END IF;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Clínica não encontrada.'); END IF;
  v_nome := rx_central_nome(c);
  IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
    RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome da clínica (' || v_nome || ').');
  END IF;
  RETURN NULL;
END $$;

-- Limpeza da Central (cópia do sql/048). sql/056: chama a rx_demonstracao_limpar.
CREATE OR REPLACE FUNCTION rx_central_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'; n int;
BEGIN
  DELETE FROM central_registro WHERE quando < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('registro', n);
  DELETE FROM central_avisos WHERE recebido_em < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos', n);
  DELETE FROM central_falhas WHERE quando < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('falhas', n);
  DELETE FROM pedidos_demonstracao WHERE criado_em < now() - interval '180 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_demonstracao', n);
  DELETE FROM indicadores_dia WHERE dia < rx_central_hoje() - interval '25 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('indicadores', n);
  DELETE FROM central_desafios WHERE expira_em < now() - interval '1 day';
  -- Aba Clientes (sql/029): pedidos ao Asaas 12 meses; foto e liberações de clínica com os dados apagados (DEC-038).
  DELETE FROM central_pedidos_asaas WHERE criado_em < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_asaas', n);
  DELETE FROM asaas_fotos f USING cadastro c WHERE c.cliente_id = f.cliente_id AND btrim(c.status) = 'Dados apagados';
  DELETE FROM recursos_liberados l USING cadastro c WHERE c.cliente_id = l.cliente_id AND btrim(c.status) = 'Dados apagados';
  -- Sessões: a linha sai 30 dias depois do fim (a entrada e a saída continuam no registro, 12 meses).
  DELETE FROM central_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '30 minutes')) < now() - interval '30 days';
  -- sql/041: aparelhos com Face ID (sem uso desde o sql/048) 30 dias depois de desativados; pedidos de teste da IA com 1 hora.
  DELETE FROM central_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  DELETE FROM prosp_simulacoes WHERE criado_em < now() - interval '1 hour';
  -- sql/048: aparelhos lembrados 30 dias depois de vencer ou de serem esquecidos.
  DELETE FROM central_lembrancas WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  -- sql/056 (DEC-125): o uso dos links de demonstração 180 dias depois do último acesso.
  r := r || rx_demonstracao_limpar();
  RETURN r;
END $$;

-- rx_central (cópia do sql/048). sql/056: ligar a chave demo_links (nível 2 e a Política v17) e as ações dem_* vão para a
-- rx_central_demonstracoes.
CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_nivel int;
  v_lembr text;   -- sql/048: lembrança do aparelho (DEC-109), no lugar do Face ID
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    -- sql/048 (DEC-109): sem Face ID. A página diz só se a Central já tem senha; a lembrança do aparelho vai pelo retomar.
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL));

  -- sql/048 (DEC-109): aparelho lembrado. A lembrança muda a cada uso; a página guarda a nova e avisa (lembranca_usada).
  ELSIF p_acao = 'retomar' THEN
    RETURN rx_central_retomar(d, v_ip, v_nav);
  ELSIF p_acao = 'lembranca_usada' THEN
    UPDATE central_lembrancas SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: lembra o aparelho, sem perguntar
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'telegram', s->>'telegram');

  ELSIF p_acao = 'senha_nova' THEN
    -- A senha é conferida antes do código: senha curta não gasta tentativa.
    IF length(COALESCE(d->>'senha', '')) < 12 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 12 caracteres.'));
    END IF;
    r := rx_central_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    v_primeira := a.senha_hash IS NULL;
    UPDATE central_acesso SET senha_hash = crypt(d->>'senha', gen_salt('bf', 12)), senha_trocada_em = now(), atualizado_em = now() WHERE id = 1;
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE encerrada_em IS NULL;
    UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;   -- códigos de entrada pendentes também caem
    PERFORM rx_central_aparelhos_desativar('senha_nova');   -- sql/048: os aparelhos lembrados também saem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: este aparelho fica lembrado
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'telegram', s->>'telegram');
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    -- sql/048: "Sair" esquece também este aparelho (a página manda a lembrança dele).
    IF COALESCE((d->>'esquecer')::boolean, false) AND COALESCE(d->>'lembranca', '') <> '' THEN
      UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'sair' WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL;
    END IF;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_aparelhos_desativar('sair_todos');   -- sql/048: os aparelhos lembrados também saem
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  -- sql/048 (DEC-109): esquecer um aparelho lembrado (Segurança) e digitar a senha de novo (nível 3).
  ELSIF p_acao = 'aparelho_esquecer' THEN
    UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'esquecido'
     WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END AND desativado_em IS NULL;
    PERFORM rx_central_registrar('aparelho_esquecido', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true),
      'telegram', '📱 Central RXSync: um aparelho lembrado foi esquecido (Segurança), em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'senha_reconfirmar' THEN
    r := rx_central_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF a.senha_hash IS NULL OR crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    UPDATE central_sessoes SET senha_em = now() WHERE id = v_sessao;
    UPDATE central_lembrancas SET senha_em = now() WHERE id = (SELECT lembranca_id FROM central_sessoes WHERE id = v_sessao);   -- sql/048
    PERFORM rx_central_registrar('senha_reconfirmada', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'config' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'chaves', (SELECT jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'descricao', descricao, 'fase', fase, 'so_por_sql', so_por_sql) ORDER BY fase, chave) FROM central_config),
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao),
      'niveis', rx_central_niveis(),
      'prosp_motor', rx_prosp_motor()));   -- sql/035: sinal de vida do 52 e do 53 nos Ajustes

  ELSIF p_acao = 'ligar_chave' THEN
    -- Num toque (DEC-066, substitui o CONFIRMAR da DEC-062): registro, aviso no Telegram e "Desfazer" na página (que é
    -- mudar de novo). Chave "só por SQL" continua recusada (DEC-057).
    SELECT * INTO k FROM central_config WHERE chave = d->>'chave' FOR UPDATE;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave desconhecida.'));
    END IF;
    IF k.so_por_sql THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta chave só muda por SQL num pull request (DEC-057).'));
    END IF;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    -- Prospecção (DEC-078, DEC-072): desligar é um toque; ligar a busca e a IA é nível 2; ligar o disparo é nível 3 (digitar
    -- "Disparo de prospecção") e só depois da Política v10 publicada e do teste de balanceamento (chaves só por SQL).
    -- sql/056 (DEC-125): ligar os links de demonstração é nível 2 e só depois da Política v17 publicada (chave só por SQL).
    IF k.chave = 'demo_links' AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_demo_links', d, 2);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF rx_central_cfg('demo_politica_v17') <> 'SIM' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'Os links de demonstração só ligam depois da Política de Privacidade v17 publicada (DEC-125).'));
      END IF;
    END IF;
    IF k.chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_' || k.chave, d, CASE WHEN k.chave = 'prosp_disparo' THEN 3 ELSE 2 END);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF k.chave = 'prosp_disparo' AND NOT rx_central_senha_recente(v_sessao) THEN   -- sql/041 (DEC-095)
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
          'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
      IF k.chave = 'prosp_disparo' AND (rx_central_cfg('prosp_politica_v10') <> 'SIM' OR rx_central_cfg('prosp_balanceamento') <> 'SIM') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'O disparo só liga depois da Política de Privacidade v10 publicada e do teste de balanceamento (DEC-072).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  -- Níveis de confirmação (DEC-066, sql/030): conferidos aqui, antes de qualquer edição. Passou: o pedido segue para as
  -- funções de sempre (rx_central_cliente e rx_central_editar, sem mudança), com o "CONFIRMAR" e o código da clínica que
  -- elas esperam.
  v_nivel := rx_central_nivel(p_acao, d);
  -- sql/035 (DEC-085): ação sem nível só passa se for uma leitura da lista fixa; edição sem nível é recusada (antes seguia
  -- como nível 1). Ação desconhecida também para aqui.
  IF v_nivel IS NULL AND NOT (p_acao = ANY (rx_central_leituras())) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sem_nivel', true,
      'mensagem', 'Ação inválida ou sem nível de confirmação: recusada.'));
  END IF;
  IF v_nivel IS NOT NULL THEN
    r := rx_central_conferir_nivel(p_acao, d, v_nivel);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    -- sql/041 (DEC-095): nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas.
    IF v_nivel = 3 AND NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
        'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
  END IF;

  -- sql/041 (DEC-096): ver o prompt inteiro, o prompt que uma resposta usou e "Testar conversa".
  IF p_acao IN ('prosp_prompt_ver', 'prosp_prompt_texto', 'prosp_simular') THEN
    RETURN rx_central_prosp_prompt(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/043 (DEC-098): Revisar conversas (leitura) e Sugerir melhorias (nível 2, já conferido acima).
  IF p_acao IN ('prosp_conversas', 'prosp_sugerir') THEN
    RETURN rx_central_prosp_conversas(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/056 (DEC-125): Marketing › Demonstrações (as leituras e as edições; o nível já foi conferido acima).
  IF p_acao IN ('dem_lista', 'dem_link', 'dem_visita', 'dem_criar', 'dem_editar', 'dem_desativar', 'dem_reativar', 'dem_ver', 'dem_apagar') THEN
    RETURN rx_central_demonstracoes(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- Prospecção (sql/031, DEC-069 a DEC-079): telas e edições de Marketing › Prospecção. A chave de cada parte e as regras
  -- ficam na rx_central_prosp; o nível já foi conferido acima.
  IF p_acao IN ('prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
                'prosp_relatorio', 'prosp_buscas', 'prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar',
                'prosp_duplicar', 'prosp_regra_salvar', 'prosp_regra_ligar', 'prosp_anotar', 'prosp_custos_salvar',
                'prosp_relatorio_salvar', 'prosp_numero_situacao', 'prosp_lead_aprovar', 'prosp_lead_marcar', 'prosp_lead_assumir',
                'prosp_ligar', 'prosp_apagar_rascunho', 'prosp_numero_criar', 'prosp_numero_qr', 'prosp_numero_desconectar',
                'prosp_numero_webhook', 'prosp_numero_teto', 'prosp_buscar_agora', 'prosp_leads_aprovar_todos',
                'prosp_lead_nao_contatar', 'prosp_lead_devolver', 'prosp_exportar', 'prosp_encerrar', 'prosp_numero_apagar',
                'prosp_publicos', 'prosp_publico', 'prosp_publico_salvar', 'prosp_publico_renomear', 'prosp_publico_duplicar', 'prosp_publico_buscar', 'prosp_publico_contato_marcar', 'prosp_publico_contatos_lote', 'prosp_publico_arquivar', 'prosp_creditos_teto_salvar') THEN   -- sql/036: públicos
    BEGIN
      RETURN rx_central_prosp(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Aba Clientes (sql/029): ações novas e os limites (com as regras da cláusula 11.4). O desfazer das edições novas
  -- fica aqui; o das antigas continua na rx_central_editar.
  IF p_acao IN ('cliente_sensivel', 'cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes',
                'cliente_editar_recursos', 'editar_limites', 'franquia_aviso_registrar', 'recurso_liberar', 'recurso_revogar',
                'plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                'pagamento_receber_dinheiro', 'asaas_foto_atualizar', 'teste_estender', 'cobranca_teste_definir', 'situacao_suspender',
                'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer',
                'link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar', 'chave_api_limites')
     OR (p_acao = 'desfazer' AND EXISTS (SELECT 1 FROM central_registro rg WHERE rg.id = NULLIF(d->>'registro_id', '')::bigint
                                          AND rg.evento = ANY (rx_central_desfaziveis()))) THEN
    BEGIN
      RETURN rx_central_cliente(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Edições (fase 3)
  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'chave_api_revogar', 'aviso_destino_definir',
                'aviso_destino_desligar', 'desfazer') THEN
    BEGIN
      RETURN rx_central_editar(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Telas (leitura)
  v_tela := CASE p_acao WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
    WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
    WHEN 'funil' THEN 'tela_funil' WHEN 'sessoes' THEN 'tela_sessoes' WHEN 'funil_completo' THEN 'tela_funil_completo'
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes' END;
  IF v_tela IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF rx_central_cfg(v_tela) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_tela, 'mensagem', 'Esta tela está desligada.'));
  END IF;
  r := CASE p_acao
    WHEN 'inicio' THEN rx_central_tela_inicio()
    WHEN 'clientes' THEN rx_central_tela_clientes()
    WHEN 'cliente' THEN rx_central_tela_cliente(d->>'cliente_id')
    WHEN 'dinheiro' THEN rx_central_tela_dinheiro()
    WHEN 'uso' THEN rx_central_tela_uso()
    WHEN 'sistema' THEN rx_central_tela_sistema()
    WHEN 'avisos' THEN rx_central_tela_avisos(d)
    WHEN 'funil' THEN rx_central_tela_funil()
    WHEN 'sessoes' THEN rx_central_tela_sessoes(v_sessao)
    WHEN 'funil_completo' THEN rx_central_tela_funil_completo()
    WHEN 'registro' THEN rx_central_tela_registro()
    WHEN 'chaves_api' THEN rx_central_tela_chaves_api()
    WHEN 'agregados' THEN rx_central_tela_agregados() END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
