-- sql/082: a central de avisos, as notificações no aparelho e a entrada pelo app autenticador (#225, itens 26 a 28).
-- O que é:
--   1) central_avisos ganha o texto do aviso e o "lido" (DEC-179, substitui a DEC-055): o 02 grava o texto que antes ia
--      só ao Telegram (o mesmo texto, sem nada a mais), guardado 90 dias (o 03 já apaga em 90 dias) ou até o Jean apagar;
--   2) notificações no aparelho (DEC-181): as inscrições da Central (central_push) e do painel (painel_push); a chave
--      VAPID privada sorteada aqui uma vez (config_segredos, push_vapid_privada) e a pública calculada pelo 02
--      (central_config, push_vapid_publica). A notificação vai SEM conteúdo: o aparelho pergunta o que há de novo
--      (push_resumo), e a resposta só tem números, nunca texto;
--   3) a entrada pelo app autenticador (DEC-180, substitui a DEC-062): o segredo sorteado no banco e guardado cifrado
--      (pgp_sym_encrypt com a chave central_totp_chave da config_segredos), o código conferido no banco (HMAC-SHA1, 30 s,
--      um passo antes e um depois, o mesmo nunca duas vezes, ultimo_passo_totp) e 10 códigos de recuperação (bcrypt, uso
--      único, central_recuperacao). Enquanto o app não for ativado, a entrada continua com o código no Telegram;
--   4) rx_central_extra: as ações novas da Central (avisos, app autenticador, notificações), pela mesma sessão; e
--      rx_painel_push: as notificações do painel ("Precisam de você", DEC-181), pela sessão da pessoa;
--   5) cópias: rx_central_novo_codigo, rx_central_codigo_conferir e rx_central_msg_codigo (do sql/028),
--      rx_central_preparar (do sql/059) e rx_painel_acao_nivel (do sql/081), com o app autenticador e as ações novas.
-- Quem usa: workflows 02 (gravar, notificar), 04 (Central), 10 (pelo 02, "Precisam de você"), 29 (painel) e 03 (limpeza).
-- Pode rodar de novo: IF NOT EXISTS, ON CONFLICT DO NOTHING e CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) avisos com texto
ALTER TABLE central_avisos ADD COLUMN IF NOT EXISTS texto text NOT NULL DEFAULT '';  -- o texto do aviso (o mesmo que ia ao Telegram), até 4.000 letras
ALTER TABLE central_avisos ADD COLUMN IF NOT EXISTS lido_em timestamptz;              -- quando o Jean leu (vazio = não lido)
COMMENT ON COLUMN central_avisos.texto IS 'Texto do aviso, o mesmo que ia ao Telegram (DEC-179, sql/082). Guardado 90 dias (workflow 03) ou até o Jean apagar.';
COMMENT ON COLUMN central_avisos.lido_em IS 'Quando o aviso foi lido na Central (vazio = não lido).';
CREATE INDEX IF NOT EXISTS central_avisos_nao_lidos ON central_avisos (recebido_em) WHERE lido_em IS NULL;

CREATE OR REPLACE FUNCTION rx_central_aviso_gravar(p_categoria text, p_tipo text, p_cliente text, p_texto text) RETURNS bigint LANGUAGE sql AS $$
  INSERT INTO central_avisos (categoria, tipo, cliente_id, texto)
  VALUES (left(COALESCE(NULLIF(p_categoria, ''), 'sistema'), 20), left(COALESCE(NULLIF(p_tipo, ''), 'outro'), 60), left(COALESCE(p_cliente, ''), 40),
          left(COALESCE(p_texto, ''), 4000))
  RETURNING id;
$$;
COMMENT ON FUNCTION rx_central_aviso_gravar(text, text, text, text) IS 'Grava um aviso na Central com o texto (DEC-179, sql/082). Quem usa: workflow 02.';

-- ============================================================ 2) notificações no aparelho (DEC-181)
CREATE TABLE IF NOT EXISTS central_push (
  id            bigserial   PRIMARY KEY,                 -- número interno
  endpoint      text        NOT NULL UNIQUE,             -- endereço do serviço de notificação do aparelho (Apple, Google...)
  chave_hash    text        NOT NULL,                    -- SHA-256 da chave que o aparelho guarda para perguntar "o que há de novo"
  aparelho      text        NOT NULL DEFAULT '',         -- aparelho e navegador (ex.: iPad · Safari (app))
  assuntos      text[]      NOT NULL DEFAULT '{}',       -- assuntos que notificam; vazio = todos
  sessao_id     bigint,                                  -- a sessão que inscreveu ("Sair de todos" apaga)
  criado_em     timestamptz NOT NULL DEFAULT now(),      -- quando ativou
  ultimo_envio_em timestamptz,                           -- último sinal mandado
  falhas        int         NOT NULL DEFAULT 0           -- envios seguidos que falharam (5 = sai)
);
COMMENT ON TABLE central_push IS 'Aparelhos da Central com notificação ligada (DEC-181, sql/082). Sem dado pessoal: o endereço do serviço e o resumo da chave.';
CREATE TABLE IF NOT EXISTS painel_push (
  id            bigserial   PRIMARY KEY,                 -- número interno
  cliente_id    text        NOT NULL,                    -- a clínica
  usuario_id    bigint      NOT NULL REFERENCES painel_usuarios (id) ON DELETE CASCADE, -- a pessoa que ativou
  endpoint      text        NOT NULL UNIQUE,             -- endereço do serviço de notificação do aparelho
  chave_hash    text        NOT NULL,                    -- SHA-256 da chave que o aparelho guarda
  criado_em     timestamptz NOT NULL DEFAULT now(),      -- quando ativou
  ultimo_envio_em timestamptz,                           -- último sinal mandado
  falhas        int         NOT NULL DEFAULT 0           -- envios seguidos que falharam (5 = sai)
);
CREATE INDEX IF NOT EXISTS painel_push_cliente ON painel_push (cliente_id);
COMMENT ON TABLE painel_push IS 'Aparelhos do painel com notificação de "Precisam de você" ligada (DEC-181, sql/082). Sai com a pessoa (ON DELETE CASCADE) e com a clínica (rx_clinica_apagar).';

INSERT INTO config_segredos (nome, valor) VALUES ('push_vapid_privada', encode(gen_random_bytes(32), 'hex')) ON CONFLICT (nome) DO NOTHING;
INSERT INTO config_segredos (nome, valor) VALUES ('central_totp_chave', encode(gen_random_bytes(32), 'hex')) ON CONFLICT (nome) DO NOTHING;
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('push_vapid_publica', '', 'Chave pública das notificações (VAPID), calculada pelo workflow 02 a partir da privada (sql/082, DEC-181)', 1, true)
ON CONFLICT (chave) DO NOTHING;

-- O 02 pergunta: a chave (privada e pública) e para onde mandar. p_categoria 'painel_chamado' vai aos aparelhos do painel
-- da clínica p_cliente; as outras, aos da Central que escolheram o assunto (vazio = todos).
CREATE OR REPLACE FUNCTION rx_push_destinos(p_categoria text, p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'privada', (SELECT valor FROM config_segredos WHERE nome = 'push_vapid_privada'),
    'publica', rx_central_cfg('push_vapid_publica'),
    'destinos', COALESCE(CASE WHEN COALESCE(p_categoria, '') = '' THEN NULL WHEN p_categoria = 'painel_chamado'
      THEN (SELECT jsonb_agg(jsonb_build_object('tipo', 'painel', 'id', id, 'endpoint', endpoint)) FROM painel_push WHERE cliente_id = COALESCE(p_cliente, '') AND p_cliente <> '')
      ELSE (SELECT jsonb_agg(jsonb_build_object('tipo', 'central', 'id', id, 'endpoint', endpoint)) FROM central_push
             WHERE cardinality(assuntos) = 0 OR p_categoria = ANY (assuntos)) END, '[]'));
$$;
COMMENT ON FUNCTION rx_push_destinos(text, text) IS 'Para onde o 02 manda o sinal de notificação (sem conteúdo) e a chave VAPID (DEC-181, sql/082).';

-- Depois do envio: anota o sinal mandado; 404 ou 410 (o aparelho saiu) apaga; 5 falhas seguidas apagam.
CREATE OR REPLACE FUNCTION rx_push_anotar(p_resultados jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE r jsonb; n int := 0; v_status int; v_id bigint;
BEGIN
  FOR r IN SELECT * FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_resultados) = 'array' THEN p_resultados ELSE '[]' END) LOOP
    v_status := COALESCE((r->>'status')::int, 0); v_id := (r->>'id')::bigint; n := n + 1;
    IF r->>'tipo' = 'painel' THEN
      IF v_status IN (404, 410) THEN DELETE FROM painel_push WHERE id = v_id;
      ELSIF v_status BETWEEN 200 AND 299 THEN UPDATE painel_push SET ultimo_envio_em = now(), falhas = 0 WHERE id = v_id;
      ELSE UPDATE painel_push SET falhas = falhas + 1 WHERE id = v_id; DELETE FROM painel_push WHERE id = v_id AND falhas >= 5; END IF;
    ELSE
      IF v_status IN (404, 410) THEN DELETE FROM central_push WHERE id = v_id;
      ELSIF v_status BETWEEN 200 AND 299 THEN UPDATE central_push SET ultimo_envio_em = now(), falhas = 0 WHERE id = v_id;
      ELSE UPDATE central_push SET falhas = falhas + 1 WHERE id = v_id; DELETE FROM central_push WHERE id = v_id AND falhas >= 5; END IF;
    END IF;
  END LOOP;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_push_anotar(jsonb) IS 'Resultado do envio das notificações (workflow 02, sql/082): 2xx anota, 404/410 apaga, 5 falhas apagam.';

-- O 02 calcula a chave pública uma vez (JavaScript puro, sem Web Crypto) e grava aqui. Só aceita o formato certo.
CREATE OR REPLACE FUNCTION rx_push_publica_gravar(p_publica text) RETURNS boolean LANGUAGE sql AS $$
  UPDATE central_config SET valor = p_publica, atualizado_em = now()
   WHERE chave = 'push_vapid_publica' AND COALESCE(p_publica, '') ~ '^B[A-Za-z0-9_-]{85}$' AND valor IS DISTINCT FROM p_publica
  RETURNING true;
$$;
COMMENT ON FUNCTION rx_push_publica_gravar(text) IS 'Grava a chave pública VAPID calculada pelo workflow 02 (sql/082, DEC-181).';

-- ============================================================ 3) app autenticador (DEC-180)
ALTER TABLE central_acesso ADD COLUMN IF NOT EXISTS autenticador_em timestamptz;          -- quando o app autenticador foi ativado (o sql/028 tinha tirado; volta no sql/082)
ALTER TABLE central_acesso ADD COLUMN IF NOT EXISTS ultimo_passo_totp bigint NOT NULL DEFAULT 0; -- último intervalo de 30 s aceito (o mesmo código nunca vale duas vezes)
ALTER TABLE central_acesso ADD COLUMN IF NOT EXISTS totp_segredo text NOT NULL DEFAULT '';   -- segredo do app, cifrado (pgp_sym_encrypt, base64); vazio = sem app
ALTER TABLE central_acesso ADD COLUMN IF NOT EXISTS totp_pendente text NOT NULL DEFAULT '';  -- segredo sorteado, esperando o primeiro código para valer
ALTER TABLE central_acesso ADD COLUMN IF NOT EXISTS totp_pendente_em timestamptz;            -- quando o segredo pendente foi sorteado (vale 15 minutos)
COMMENT ON COLUMN central_acesso.totp_segredo IS 'Segredo do app autenticador da Central, cifrado com a central_totp_chave (DEC-180, sql/082). Vazio = a entrada ainda é pelo Telegram.';
CREATE TABLE IF NOT EXISTS central_recuperacao (
  id        bigserial   PRIMARY KEY,                       -- número interno
  hash      text        NOT NULL,                          -- bcrypt do código de recuperação (o código só aparece uma vez)
  criado_em timestamptz NOT NULL DEFAULT now(),            -- quando foi gerado
  usado_em  timestamptz                                    -- quando foi usado (vale uma vez só)
);
COMMENT ON TABLE central_recuperacao IS 'Os 10 códigos de recuperação da Central (DEC-180, sql/082): para entrar sem o aparelho do app. Só o bcrypt.';

CREATE OR REPLACE FUNCTION rx_base32(p bytea) RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE a text := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'; s text := ''; buf bigint := 0; bits int := 0; i int;
BEGIN
  FOR i IN 0 .. length(p) - 1 LOOP
    buf := (buf << 8) | get_byte(p, i); bits := bits + 8;
    WHILE bits >= 5 LOOP s := s || substr(a, ((buf >> (bits - 5)) & 31)::int + 1, 1); bits := bits - 5; END LOOP;
    buf := buf & ((1::bigint << bits) - 1);
  END LOOP;
  IF bits > 0 THEN s := s || substr(a, ((buf << (5 - bits)) & 31)::int + 1, 1); END IF;
  RETURN s;
END $$;
-- O código de 6 dígitos (RFC 6238 / RFC 4226): HMAC-SHA1 do passo de 30 s.
CREATE OR REPLACE FUNCTION rx_totp_codigo(p_segredo bytea, p_passo bigint) RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE h bytea := hmac(int8send(p_passo), p_segredo, 'sha1'); o int; v bigint;
BEGIN
  o := get_byte(h, 19) & 15;
  v := ((get_byte(h, o) & 127)::bigint << 24) | (get_byte(h, o + 1)::bigint << 16) | (get_byte(h, o + 2)::bigint << 8) | get_byte(h, o + 3)::bigint;
  RETURN lpad((v % 1000000)::text, 6, '0');
END $$;
CREATE OR REPLACE FUNCTION rx_central_totp_cifrar(p bytea) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT encode(pgp_sym_encrypt(encode(p, 'hex'), (SELECT valor FROM config_segredos WHERE nome = 'central_totp_chave')), 'base64');
$$;
CREATE OR REPLACE FUNCTION rx_central_totp_abrir(p text) RETURNS bytea LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN COALESCE(p, '') = '' THEN NULL
    ELSE decode(pgp_sym_decrypt(decode(p, 'base64'), (SELECT valor FROM config_segredos WHERE nome = 'central_totp_chave')), 'hex') END;
$$;
CREATE OR REPLACE FUNCTION rx_central_totp_ativo() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT totp_segredo <> '' FROM central_acesso WHERE id = 1), false);
$$;
-- Confere o código do app (segredo ativo, ou o pendente com p_pendente) e anota o passo (o mesmo código não vale duas vezes).
CREATE OR REPLACE FUNCTION rx_central_totp_ok(p_codigo text, p_pendente boolean DEFAULT false) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE a central_acesso; seg bytea; v_passo bigint := floor(extract(epoch FROM now()) / 30)::bigint; p bigint;
        v_cod text := regexp_replace(COALESCE(p_codigo, ''), '\D', '', 'g');
BEGIN
  IF v_cod !~ '^\d{6}$' THEN RETURN false; END IF;
  SELECT * INTO a FROM central_acesso WHERE id = 1 FOR UPDATE;
  seg := rx_central_totp_abrir(CASE WHEN p_pendente THEN a.totp_pendente ELSE a.totp_segredo END);
  IF seg IS NULL THEN RETURN false; END IF;
  FOR p IN v_passo - 1 .. v_passo + 1 LOOP
    IF p > a.ultimo_passo_totp AND rx_totp_codigo(seg, p) = v_cod THEN
      UPDATE central_acesso SET ultimo_passo_totp = p, atualizado_em = now() WHERE id = 1;
      RETURN true;
    END IF;
  END LOOP;
  RETURN false;
END $$;
CREATE OR REPLACE FUNCTION rx_central_recuperacao_usar(p_codigo text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE r central_recuperacao; v text := upper(regexp_replace(COALESCE(p_codigo, ''), '[^A-Za-z0-9]', '', 'g'));
BEGIN
  IF v !~ '^[A-Z0-9]{10}$' THEN RETURN false; END IF;
  FOR r IN SELECT * FROM central_recuperacao WHERE usado_em IS NULL FOR UPDATE LOOP
    IF crypt(v, r.hash) = r.hash THEN UPDATE central_recuperacao SET usado_em = now() WHERE id = r.id; RETURN true; END IF;
  END LOOP;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_central_totp_ok(text, boolean) IS 'Confere o código do app autenticador da Central no banco (RFC 6238, 30 s, ±1 passo, sem repetir; DEC-180, sql/082).';

-- ============================================================ 4) ações novas da Central (workflow 04, "Executar ação")
-- Endereço do serviço de notificação: só os serviços conhecidos (nunca um endereço qualquer, para o n8n não chamar
-- outro lugar).
CREATE OR REPLACE FUNCTION rx_push_endpoint_ok(p text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(p, '') ~ '^https://(web\.push\.apple\.com|fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|[a-z0-9-]+\.notify\.windows\.com)/[A-Za-z0-9._~:/?#@!$&''()*+,;=%-]{8,}$' AND length(p) <= 700;
$$;

CREATE OR REPLACE FUNCTION rx_central_extra(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        a central_acesso; r jsonb; seg bytea; v_b32 text; v_cods text[] := '{}'; v_c text; i int; n int; ep text := COALESCE(d->>'endpoint', '');
        v_cats text[] := ARRAY['vendas', 'clientes', 'financeiro', 'alertas', 'suporte', 'painel', 'sistema', 'entradas', 'falhas', 'avx'];
BEGIN
  -- O aparelho pergunta o que há de novo (o service worker, sem sessão): só com a chave da inscrição; só números.
  IF p_acao = 'push_resumo' THEN
    IF NOT EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep AND chave_hash = rx_central_sha(COALESCE(d->>'chave', ''))) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL AND recebido_em > now() - interval '7 days'),
      'por_assunto', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos
                       WHERE lido_em IS NULL AND recebido_em > now() - interval '1 day' GROUP BY 1) t)));
  END IF;
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  -- ---- a central de avisos (DEC-179)
  IF p_acao = 'avisos_ver' THEN
    IF rx_central_cfg('tela_avisos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_avisos', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', x.id, 'recebido_em', x.recebido_em, 'categoria', x.categoria, 'tipo', x.tipo,
                   'cliente_id', x.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = x.cliente_id LIMIT 1),
                   'texto', x.texto, 'lido', x.lido_em IS NOT NULL) ORDER BY x.recebido_em DESC), '[]')
                 FROM (SELECT * FROM central_avisos
                        WHERE (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria')
                          AND (COALESCE((d->>'nao_lidos')::boolean, false) IS FALSE OR lido_em IS NULL)
                          AND (COALESCE(d->>'busca', '') = '' OR rx_texto_busca(texto || ' ' || tipo) LIKE '%' || rx_texto_busca(d->>'busca') || '%')
                        ORDER BY recebido_em DESC LIMIT 300) x),
      'nao_lidos', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos WHERE lido_em IS NULL GROUP BY 1) t),
      'total_nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL)));
  ELSIF p_acao = 'avisos_lidos' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL
       AND (jsonb_typeof(d->'ids') IS DISTINCT FROM 'array' OR id IN (SELECT x::bigint FROM jsonb_array_elements_text(d->'ids') x WHERE x ~ '^\d{1,18}$'))
       AND (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria');
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'marcados', n));
  ELSIF p_acao = 'aviso_apagar' THEN
    DELETE FROM central_avisos WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', n = 1, 'mensagem', CASE WHEN n = 1 THEN 'Aviso apagado.' ELSE 'Aviso não encontrado.' END));
  ELSIF p_acao = 'avisos_apagar_lidos' THEN
    r := rx_central_conferir_nivel('avisos_apagar_lidos', d, 2);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    DELETE FROM central_avisos WHERE lido_em IS NOT NULL;
    GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM rx_central_registrar('avisos_apagados', jsonb_build_object('quantos', n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'apagados', n, 'mensagem', n || CASE WHEN n = 1 THEN ' aviso apagado.' ELSE ' avisos apagados.' END));
  ELSIF p_acao = 'aviso_teste' THEN
    -- "Mandar alerta de teste": o 04 manda ao 02 como um alerta de verdade (Central, notificação e e-mail dos urgentes).
    PERFORM rx_central_registrar('aviso_teste', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Alerta de teste enviado. Ele chega em Avisos, como notificação e por e-mail.'),
      'aviso_categoria', 'alertas', 'telegram', '🧪 Alerta de teste da Central (pedido em ' || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') || '). Pode apagar.');

  -- ---- o app autenticador (DEC-180)
  ELSIF p_acao = 'totp_estado' THEN
    SELECT * INTO a FROM central_acesso WHERE id = 1;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ativo', a.totp_segredo <> '', 'ativado_em', a.autenticador_em,
      'recuperacao_restantes', (SELECT count(*) FROM central_recuperacao WHERE usado_em IS NULL)));
  ELSIF p_acao IN ('totp_iniciar', 'totp_codigos_novos') THEN
    SELECT * INTO a FROM central_acesso WHERE id = 1 FOR UPDATE;
    IF a.senha_hash IS NULL OR crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    IF p_acao = 'totp_iniciar' THEN
      seg := gen_random_bytes(20); v_b32 := rx_base32(seg);
      UPDATE central_acesso SET totp_pendente = rx_central_totp_cifrar(seg), totp_pendente_em = now(), atualizado_em = now() WHERE id = 1;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'segredo', v_b32,
        'otpauth', 'otpauth://totp/RXSync%20Central:' || replace(a.usuario, '@', '%40') || '?secret=' || v_b32 || '&issuer=RXSync%20Central&algorithm=SHA1&digits=6&period=30'));
    END IF;
    IF a.totp_segredo = '' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ative o app autenticador primeiro.')); END IF;
  ELSIF p_acao = 'totp_ativar' THEN
    SELECT * INTO a FROM central_acesso WHERE id = 1;
    IF a.totp_pendente = '' OR a.totp_pendente_em < now() - interval '15 minutes' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true, 'mensagem', 'O código do app venceu. Toque em "Ativar o app autenticador" de novo.'));
    END IF;
    IF NOT rx_central_totp_ok(d->>'codigo', true) THEN RETURN rx_central_errou('codigo', v_ip, v_nav); END IF;
    UPDATE central_acesso SET totp_segredo = totp_pendente, totp_pendente = '', totp_pendente_em = NULL, autenticador_em = now(), atualizado_em = now() WHERE id = 1;
  ELSE
    -- ---- notificações no aparelho (DEC-181)
    IF p_acao = 'push_chave' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', rx_central_cfg('push_vapid_publica') <> '', 'publica', rx_central_cfg('push_vapid_publica'),
        'inscrito', EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep), 'assuntos', (SELECT to_jsonb(assuntos) FROM central_push WHERE endpoint = ep),
        'mensagem', CASE WHEN rx_central_cfg('push_vapid_publica') = '' THEN 'As notificações ficam prontas em até 1 hora (o servidor prepara a chave). Tente de novo depois.' END));
    ELSIF p_acao = 'push_inscrever' THEN
      IF NOT rx_push_endpoint_ok(ep) OR COALESCE(d->>'chave', '') !~ '^[A-Za-z0-9_-]{32,64}$' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este aparelho não aceita notificações daqui.'));
      END IF;
      INSERT INTO central_push (endpoint, chave_hash, aparelho, assuntos, sessao_id)
      VALUES (ep, rx_central_sha(d->>'chave'), v_nav,
              ARRAY(SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'assuntos') = 'array' THEN d->'assuntos' ELSE '[]' END) x WHERE x = ANY (v_cats)), v_sessao)
      ON CONFLICT (endpoint) DO UPDATE SET chave_hash = EXCLUDED.chave_hash, aparelho = EXCLUDED.aparelho, assuntos = EXCLUDED.assuntos, sessao_id = EXCLUDED.sessao_id, falhas = 0;
      PERFORM rx_central_registrar('notificacoes_ligadas', jsonb_build_object('aparelho', v_nav), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações ligadas neste aparelho.'));
    ELSIF p_acao = 'push_sair' THEN
      DELETE FROM central_push WHERE endpoint = ep;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações desligadas neste aparelho.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  -- totp_ativar e totp_codigos_novos: 10 códigos de recuperação novos (os antigos deixam de valer), mostrados uma vez só.
  DELETE FROM central_recuperacao;
  FOR i IN 1 .. 10 LOOP
    v_c := upper(substr(translate(encode(gen_random_bytes(12), 'base64'), '+/=0O1IL', ''), 1, 10));
    IF length(v_c) < 10 THEN v_c := rpad(v_c, 10, 'X'); END IF;
    v_cods := v_cods || (substr(v_c, 1, 5) || '-' || substr(v_c, 6, 5));
    INSERT INTO central_recuperacao (hash) VALUES (crypt(v_c, gen_salt('bf', 8)));
  END LOOP;
  PERFORM rx_central_registrar(CASE WHEN p_acao = 'totp_ativar' THEN 'app_autenticador_ativado' ELSE 'recuperacao_nova' END, '{}', v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ativo', true, 'codigos', to_jsonb(v_cods),
      'mensagem', CASE WHEN p_acao = 'totp_ativar' THEN 'App autenticador ativado. Daqui em diante, o código de entrada vem do app.' ELSE 'Códigos de recuperação novos. Os antigos deixaram de valer.' END),
    'telegram', CASE WHEN p_acao = 'totp_ativar' THEN '🔐 Central RXSync: app autenticador ativado. O código de entrada não vem mais pelo Telegram.' ELSE '🔐 Central RXSync: códigos de recuperação novos.' END);
END $$;
COMMENT ON FUNCTION rx_central_extra(text, text, jsonb, text, text) IS 'Ações novas da Central (sql/082, #225): avisos com texto (DEC-179), app autenticador (DEC-180) e notificações no aparelho (DEC-181). Quem usa: workflow 04.';

-- ============================================================ painel: notificações de "Precisam de você" (DEC-181)
CREATE OR REPLACE FUNCTION rx_painel_push(p_acao text, p_sessao text, p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); u painel_usuarios; ep text := COALESCE(d->>'endpoint', ''); pp painel_push;
BEGIN
  IF p_acao = 'push_resumo' THEN
    SELECT * INTO pp FROM painel_push WHERE endpoint = ep AND chave_hash = rx_central_sha(COALESCE(d->>'chave', ''));
    IF pp.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false)); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chamados', (SELECT count(*) FROM atendimento_chamados
      WHERE cliente_id = pp.cliente_id AND resolvido_em IS NULL AND atualizado_em > now() - interval '30 days')));
  END IF;
  u := rx_painel_pessoa(p_sessao);
  IF u.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
  IF p_acao = 'push_chave' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', rx_central_cfg('push_vapid_publica') <> '', 'publica', rx_central_cfg('push_vapid_publica'),
      'inscrito', EXISTS (SELECT 1 FROM painel_push WHERE endpoint = ep AND usuario_id = u.id)));
  ELSIF p_acao = 'push_inscrever' THEN
    IF NOT rx_push_endpoint_ok(ep) OR COALESCE(d->>'chave', '') !~ '^[A-Za-z0-9_-]{32,64}$' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este aparelho não aceita notificações daqui.'));
    END IF;
    INSERT INTO painel_push (cliente_id, usuario_id, endpoint, chave_hash) VALUES (u.cliente_id, u.id, ep, rx_central_sha(d->>'chave'))
    ON CONFLICT (endpoint) DO UPDATE SET cliente_id = EXCLUDED.cliente_id, usuario_id = EXCLUDED.usuario_id, chave_hash = EXCLUDED.chave_hash, falhas = 0;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações ligadas neste aparelho.'));
  ELSIF p_acao = 'push_sair' THEN
    DELETE FROM painel_push WHERE endpoint = ep AND usuario_id = u.id;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações desligadas neste aparelho.'));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;
COMMENT ON FUNCTION rx_painel_push(text, text, jsonb) IS 'Notificações do painel ("Precisam de você", DEC-181, sql/082): ligar, desligar e o resumo que o aparelho pede (só o número de chamados abertos). Quem usa: workflow 29.';


-- ============================================================ 5) cópias com o app autenticador
-- rx_central_novo_codigo, rx_central_codigo_conferir e rx_central_msg_codigo copiadas do sql/028; rx_central_preparar do
-- sql/059. Mudança (sql/082): com o app autenticador ativado, o desafio é do app; nada vai ao Telegram.
CREATE OR REPLACE FUNCTION rx_central_novo_codigo(p_finalidade text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_desafio text := rx_central_sorteio(24);
  v_cod text := lpad(((('x' || rx_central_sorteio(4))::bit(32)::bigint) % 1000000)::text, 6, '0');
BEGIN
  UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL AND finalidade = p_finalidade;
  -- sql/082 (DEC-180): com o app autenticador ativado, o desafio é conferido pelo código do app (marca 'totp'); nada vai
  -- ao Telegram e nenhum código é sorteado.
  IF rx_central_totp_ativo() THEN
    INSERT INTO central_desafios (hash, finalidade, codigo_hash, expira_em) VALUES (rx_central_sha(v_desafio), p_finalidade, 'totp', now() + interval '10 minutes');
    PERFORM rx_central_registrar('codigo_pedido', jsonb_build_object('finalidade', p_finalidade, 'app', true), p_ip, p_nav, NULL);
    RETURN jsonb_build_object('desafio', v_desafio, 'codigo', NULL, 'totp', true);
  END IF;
  INSERT INTO central_desafios (hash, finalidade, codigo_hash, expira_em)
  VALUES (rx_central_sha(v_desafio), p_finalidade, crypt(v_cod, gen_salt('bf', 8)), now() + interval '10 minutes');
  PERFORM rx_central_registrar('codigo_pedido', jsonb_build_object('finalidade', p_finalidade), p_ip, p_nav, NULL);
  RETURN jsonb_build_object('desafio', v_desafio, 'codigo', v_cod);
END $$;

CREATE OR REPLACE FUNCTION rx_central_codigo_conferir(p_finalidade text, p_desafio text, p_codigo text, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE dz central_desafios; r jsonb; v_cod text := regexp_replace(COALESCE(p_codigo, ''), '\D', '', 'g');
BEGIN
  r := rx_central_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  SELECT * INTO dz FROM central_desafios WHERE hash = rx_central_sha(p_desafio) AND finalidade = p_finalidade FOR UPDATE;
  IF NOT FOUND OR dz.usado_em IS NOT NULL OR dz.expira_em <= now() THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true,
      'mensagem', 'Este código venceu ou já foi usado. Peça outro.'));
  END IF;
  -- sql/082 (DEC-180): desafio do app autenticador: vale o código do app (30 s, um passo antes e um depois, nunca o
  -- mesmo duas vezes) ou um dos 10 códigos de recuperação (uso único).
  IF dz.codigo_hash = 'totp' THEN
    IF rx_central_totp_ok(v_cod) OR rx_central_recuperacao_usar(p_codigo) THEN
      UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
      RETURN NULL;
    END IF;
    v_cod := 'x';   -- errado: segue a contagem de tentativas abaixo
  END IF;
  IF v_cod !~ '^\d{6}$' OR dz.codigo_hash = 'totp' OR crypt(v_cod, dz.codigo_hash) <> dz.codigo_hash THEN
    UPDATE central_desafios SET tentativas = tentativas + 1, usado_em = CASE WHEN tentativas + 1 >= 5 THEN now() END WHERE id = dz.id;
    r := rx_central_errou('codigo', p_ip, p_nav);
    IF dz.tentativas + 1 >= 5 THEN
      PERFORM rx_central_registrar('codigo_perdido', jsonb_build_object('finalidade', p_finalidade), p_ip, p_nav, NULL);
      IF r ? 'telegram' THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true,
        'mensagem', 'Código errado 5 vezes. Peça um código novo.'));
    END IF;
    RETURN r;
  END IF;
  UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
  RETURN NULL;
END $$;

CREATE OR REPLACE FUNCTION rx_central_msg_codigo(p_finalidade text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_central_totp_ativo() THEN 'Digite o código de 6 dígitos que o app autenticador (app Senhas) mostra agora.'
    WHEN p_finalidade = 'entrar' THEN 'Mandei um código de 6 dígitos no seu Telegram. Ele vale 10 minutos.'
    ELSE 'Se o e-mail estiver certo, o código chega no seu Telegram em instantes. Ele vale 10 minutos.' END;
$$;

CREATE OR REPLACE FUNCTION rx_central_preparar(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  a central_acesso; d jsonb := COALESCE(p_dados, '{}'); r jsonb; c jsonb; v_msg text;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80);
  v_email text := lower(btrim(COALESCE(d->>'email', '')));
BEGIN
  -- sql/059 (S-04): um pedido de código por vez (entrar, criar ou trocar a senha). Dois pedidos ao mesmo tempo passavam
  -- os dois pelo limite e deixavam dois códigos valendo; agora o segundo espera o primeiro e vê o limite dele.
  SELECT * INTO a FROM central_acesso WHERE id = 1 FOR UPDATE;
  r := rx_central_resposta_bloqueio(v_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;

  IF p_acao = 'entrar' THEN
    IF a.senha_hash IS NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'criar_senha', true,
        'mensagem', 'A Central ainda não tem senha. Toque em "Criar senha".'));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN RETURN rx_central_errou('email', v_ip, v_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    c := rx_central_novo_codigo('entrar', v_ip, v_nav);
    IF (c->>'totp')::boolean IS TRUE THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', c->>'desafio', 'app', true, 'mensagem', rx_central_msg_codigo('entrar')));
    END IF;
    RETURN jsonb_build_object('desafio', c->>'desafio',
      'codigo_telegram', '🔐 Central RXSync: código de entrada ' || (c->>'codigo') || ' (vale 10 minutos).' || E'\n'
        || 'Pedido de ' || COALESCE(NULLIF(v_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(v_ip, ''), '?')
        || E'\n\n' || 'Não passe este código a ninguém. Se não foi você, alguém sabe a sua senha: troque-a em "Esqueci a senha".');

  ELSIF p_acao = 'senha_pedir' THEN
    v_msg := rx_central_senha_limite();
    IF v_msg IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN
      -- Conta como tentativa errada, mas responde igual ao e-mail certo (com um desafio que não vale nada).
      r := rx_central_errou('email', v_ip, v_nav);
      IF r ? 'telegram' THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', rx_central_msg_codigo('senha')));
    END IF;
    c := rx_central_novo_codigo('senha', v_ip, v_nav);
    IF (c->>'totp')::boolean IS TRUE THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', c->>'desafio', 'app', true, 'mensagem', rx_central_msg_codigo('senha')));
    END IF;
    RETURN jsonb_build_object('desafio', c->>'desafio',
      'codigo_telegram', '🔐 Central RXSync: código para ' || CASE WHEN a.senha_hash IS NULL THEN 'criar' ELSE 'trocar' END
        || ' a senha: ' || (c->>'codigo') || ' (vale 10 minutos).' || E'\n'
        || 'Pedido de ' || COALESCE(NULLIF(v_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(v_ip, ''), '?')
        || E'\n\n' || 'Não passe este código a ninguém. Se não foi você, ignore: sem o código a senha não muda.');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- rx_painel_acao_nivel copiada do sql/081; mudança: push_chave, push_inscrever, push_sair e push_resumo (todos).
CREATE OR REPLACE FUNCTION rx_painel_acao_nivel(p_acao text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_acao = ANY (ARRAY[
      -- 24: a conta (abrir e salvar; o salvar tem a trava dos campos), a agenda, os pacientes e os resultados
      'abrir', 'salvar', 'reenviar', 'indicadores',
      'agenda_listar', 'agenda_criar', 'agenda_editar', 'agenda_cancelar', 'agenda_excluir', 'agenda_excluir_cancelados',
      'agenda_documentos', 'agenda_documento_excluir', 'agenda_fila', 'agenda_avaliacoes', 'agenda_visto', 'agenda_pago',
      'agenda_pagamento_enviar', 'agenda_importar', 'agenda_importacoes', 'agenda_importacao_desfazer', 'agenda_grade_listar',
      'agenda_grade_salvar', 'agenda_feriados_ver', 'agenda_feriados_salvar', 'agenda_medicos_listar', 'agenda_medico_salvar',
      'agenda_medico_ativo', 'agenda_tipo_salvar', 'agenda_tipo_ativo', 'agenda_grade_medico_salvar', 'agenda_medico_funcao',
      'agenda_preconsulta_listar', 'agenda_pergunta_salvar', 'agenda_pergunta_ativo',
      -- 24: desmarcar "vista" e desfazer o cancelamento (sql/066, S10 e S13)
      'agenda_visto_desfazer', 'agenda_cancelar_desfazer',
      -- 24: "Precisam de você" em Hoje (sql/067, S3)
      'agenda_chamados', 'agenda_chamado_resolver',
      -- 24: "Chegou" e "Faltou" numa consulta que já passou (sql/075, S4)
      'agenda_comparecimento',
      -- 24: as perguntas frequentes da assistente (sql/076, S2)
      'faq_listar', 'faq_salvar',
      -- 24: a conversa da consulta, só leitura (sql/077, S5)
      'agenda_conversa',
      'paciente_listar', 'paciente_ver', 'paciente_salvar', 'paciente_duplicados', 'paciente_juntar', 'paciente_excluir',
      'paciente_nao_contatar', 'paciente_importar', 'paciente_importacao_desfazer', 'paciente_importacoes',
      -- 12: integração da agenda (Reservio)
      'integracao_status', 'integracao_conectar', 'integracao_configurar', 'integracao_atualizar_opcoes',
      'integracao_sincronizar', 'integracao_desconectar',
      -- 12: os horários livres do Reservio e "Já fiz no Reservio" (sql/078, DEC-173)
      'integracao_horarios', 'integracao_pendencia_resolver',
      -- 23: situação do WhatsApp e o teste
      'conexao_status', 'conexao_testar', 'conexao_whatsapp',
      -- 32: situação do Asaas da clínica
      'asaas_situacao',
      -- 29: os Termos (a equipe só vê)
      'termos_estado',
      -- 13: recado aos pacientes pelo assistente do painel (sql/052, decisão do Jean de 20/10/2026)
      'assistente_recado',
      -- 29: pausar e retomar a assistente (sql/060, #183, DEC-136)
      'assistente_estado', 'assistente_pausar', 'assistente_retomar',
      -- 29: o tour do painel, por pessoa (sql/081, DEC-178)
      'tour_ler', 'tour_marcar',
      -- 29: as notificações de "Precisam de você" neste aparelho (sql/082, DEC-181)
      'push_chave', 'push_inscrever', 'push_sair', 'push_resumo'
    ]) THEN 'todos'
    WHEN p_acao = ANY (ARRAY[
      -- 24: Conta › Plano e pagamento e o link de conexão do WhatsApp
      'assinatura_ver', 'assinatura_trocar_plano', 'assinatura_cancelar', 'assinatura_desistir', 'assinatura_pedido',
      'assinatura_pagar_teste', 'conexao_pedir',
      -- 23: o código para conectar o WhatsApp
      'conexao_qr',
      -- 29: Conta › Acessos recentes (sql/060, #184, DEC-136)
      'acessos_recentes',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;
