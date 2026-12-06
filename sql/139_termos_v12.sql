-- sql/139: os Termos v12 (DEC-286, a resposta do Jean à Q-CP3-10), que descrevem o contratar do cadastro progressivo
-- (a conta pelo código no e-mail, sem CPF nem CNPJ, com o aceite único; um teste por WhatsApp; o painel também só com um
-- código no e-mail). Valem nas contratações novas desde já e, para quem já é cliente, 30 dias depois de o Jean ligar a
-- chave termos_v12 na Central (como a termos_v11, sql/132).
-- O que é:
--   1) a chave termos_v12 (começa NAO; ligar é nível 3, digitando "Termos v12", com a senha de novo depois de 12 horas;
--      grava a data uma vez e não tem volta) e o gatilho que grava a data em estado_workflows ('termos', 'v12_ligada_em');
--      a descrição da termos_v11 passa a dizer que ela não precisa ser ligada;
--   2) rx_termos_vigente_v11: a regra de hoje (a do sql/132), sem mudança, com outro nome;
--   3) rx_termos_vigente: a v12 entra nas contratações novas desde já e na lista 'novas'; depois de ligada a termos_v12, a
--      v12 vale para todos, com 30 dias para quem já é cliente, em qualquer versão que valia antes (a v11 não precisa
--      ser ligada antes);
--   4) rx_central_termos_v12: a ação da Central que liga a chave (o workflow 04 manda para ela o "ligar_chave" da
--      termos_v12, como manda o da termos_v11 para a rx_central_termos_v11);
--   5) quem aceitou no registro do aceite (a cláusula 1.3 da v12): as colunas nome, email e whatsapp na
--      aceites_documentos (só no contexto cadastro_conta), a rx_conta_pedir (copiada do sql/138) guardando os três no
--      aceite do código e a rx_conta_confirmar (copiada do sql/136) gravando-os e criando a conta com os dados daquele
--      código, e não com os do lead, que cada pedido reescreve.
-- Quem usa: workflows 04 (Central), 20 (contratação e criar a conta: aceitas_contrato, rx_conta_pedir e rx_conta_confirmar) e 29 (painel:
--   senha e Termos), pela rx_termos_vigente e pela rx_painel_termos (que não muda).
-- Pode rodar de novo: ON CONFLICT DO NOTHING, DROP TRIGGER IF EXISTS, ADD COLUMN IF NOT EXISTS, a restrição só se não
-- existir e CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a chave termos_v12
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('termos_v12', 'NAO', 'Termos de Uso v12 para quem já é cliente: ligue no dia em que mandar o e-mail às clínicas (os 30 dias contam desse dia). Vale para quem está em qualquer versão anterior; a termos_v11 não precisa ser ligada antes. Depois de ligada, desligar não volta a versão anterior nem muda a data (sql/139)', 2, false)
ON CONFLICT (chave) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_termos_v12_data() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.chave = 'termos_v12' AND NEW.valor = 'SIM' THEN
    INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v12_ligada_em', jsonb_build_object('em', now())) ON CONFLICT (workflow, chave) DO NOTHING;
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_termos_v12_data() IS 'Gatilho da central_config (sql/139): ao ligar a termos_v12, grava a data da troca uma vez (estado_workflows termos/v12_ligada_em).';
DROP TRIGGER IF EXISTS central_config_termos_v12 ON central_config;
CREATE TRIGGER central_config_termos_v12 AFTER INSERT OR UPDATE OF valor ON central_config
  FOR EACH ROW WHEN (NEW.chave = 'termos_v12') EXECUTE FUNCTION rx_termos_v12_data();

UPDATE central_config SET descricao = 'Termos de Uso v11: não precisa ser ligada; use a termos_v12, que vale para quem está em qualquer versão anterior (DEC-286, sql/139)'
 WHERE chave = 'termos_v11';

-- ============================================================ 2) a regra de hoje, com outro nome
-- rx_termos_vigente_v11: o corpo da rx_termos_vigente do sql/132, sem mudança.
CREATE OR REPLACE FUNCTION rx_termos_vigente_v11() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; r jsonb; v_novas jsonb; v_antes jsonb;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
BEGIN
  r := rx_termos_vigente_v10();
  -- As versões mais novas que a vigente que já valem nos contratos novos: as da regra até a v10 e a v11.
  v_novas := COALESCE(r->'novas', '[]'::jsonb);
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v11_ligada_em';
  IF v_em IS NULL THEN
    RETURN r || jsonb_build_object('aceitas', (r->'aceitas') || '["2026-12-v11"]'::jsonb,
      'aceitas_contrato', (r->'aceitas_contrato') || '["2026-12-v11"]'::jsonb, 'novas', v_novas || '["2026-12-v11"]'::jsonb);
  END IF;
  -- Ligada: a v11 vale para todos; nos 30 dias, quem já é cliente pode estar em qualquer versão que valia antes da troca.
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  SELECT COALESCE(jsonb_agg(DISTINCT x), '[]'::jsonb) INTO v_antes FROM jsonb_array_elements_text((r->'aceitas') || v_novas) x;
  RETURN jsonb_build_object('versao', '2026-12-v11',
    'aceitas', CASE WHEN v_hoje < v_desde THEN v_antes || '["2026-12-v11"]'::jsonb ELSE '["2026-12-v11"]'::jsonb END,
    'aceitas_contrato', '["2026-12-v11"]'::jsonb, 'recusadas_contrato', '["2026-10-v6", "2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10"]'::jsonb,
    'novas', '[]'::jsonb,
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente_v11() IS 'A regra dos Termos até a v11 (o corpo da rx_termos_vigente do sql/132, sem mudança; sql/139): a rx_termos_vigente parte dela enquanto a chave termos_v12 não for ligada.';

-- ============================================================ 3) a v12
CREATE OR REPLACE FUNCTION rx_termos_vigente() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; r jsonb; v_novas jsonb; v_antes jsonb;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
BEGIN
  r := rx_termos_vigente_v11();
  -- As versões mais novas que a vigente que já valem nos contratos novos: as da regra até a v11 e a v12.
  v_novas := COALESCE(r->'novas', '[]'::jsonb);
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v12_ligada_em';
  IF v_em IS NULL THEN
    RETURN r || jsonb_build_object('aceitas', (r->'aceitas') || '["2026-12-v12"]'::jsonb,
      'aceitas_contrato', (r->'aceitas_contrato') || '["2026-12-v12"]'::jsonb, 'novas', v_novas || '["2026-12-v12"]'::jsonb);
  END IF;
  -- Ligada: a v12 vale para todos; nos 30 dias, quem já é cliente pode estar em qualquer versão que valia antes da troca.
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  SELECT COALESCE(jsonb_agg(DISTINCT x), '[]'::jsonb) INTO v_antes FROM jsonb_array_elements_text((r->'aceitas') || v_novas) x;
  RETURN jsonb_build_object('versao', '2026-12-v12',
    'aceitas', CASE WHEN v_hoje < v_desde THEN v_antes || '["2026-12-v12"]'::jsonb ELSE '["2026-12-v12"]'::jsonb END,
    'aceitas_contrato', '["2026-12-v12"]'::jsonb, 'recusadas_contrato', '["2026-10-v6", "2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10", "2026-12-v11"]'::jsonb,
    'novas', '[]'::jsonb,
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente() IS 'Termos vigentes (sql/139): a regra até a v11 (rx_termos_vigente_v11) até a chave termos_v12 ser ligada, com a v12 nas contratações novas desde já; depois de ligada, a v12 para todos, com 30 dias para quem já é cliente. "novas": as versões mais novas que a vigente que já valem nos contratos; quem aceitou uma delas não fica pendente.';

-- ============================================================ 4) a ação da Central
-- Como a termos_v11 (sql/132): ligar é nível 3 ("Termos v12") e, com a última senha de mais de 12 horas, pede a senha
-- de novo; desligar é um toque e não volta a versão anterior nem muda a data.
CREATE OR REPLACE FUNCTION rx_central_termos_v12(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav); r jsonb;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF p_acao <> 'ligar_chave' OR d->>'chave' IS DISTINCT FROM 'termos_v12' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
  IF d->>'valor' = 'SIM' AND rx_central_cfg('termos_v12') <> 'SIM' THEN
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Toque em Confirmar para seguir.'));
    END IF;
    IF rx_texto_busca(COALESCE(d->>'confirmacao_nome', '')) <> rx_texto_busca('Termos v12') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v12).'));
    END IF;
    IF NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true, 'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
  END IF;
  r := jsonb_build_object('antes', rx_central_cfg('termos_v12'), 'depois', d->>'valor');
  UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'termos_v12';
  PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'termos_v12') || r, v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'termos_v12') || r, 'aviso_equipe', '🎚️ Central RXSync: chave "termos_v12" de ' || (r->>'antes') || ' para ' || (r->>'depois') || '.');
END $$;
COMMENT ON FUNCTION rx_central_termos_v12(text, text, jsonb, text, text) IS 'A chave termos_v12 na Central (sql/139, DEC-286): nível 3 ("Termos v12") para ligar, com a senha de novo depois de 12 horas. Quem usa: workflow 04 (o "ligar_chave" da termos_v12).';

-- ============================================================ 5) quem aceitou, no registro do aceite (a cláusula 1.3 da v12)
-- A cláusula 1.3 dos Termos v12 diz que o registro do aceite guarda o nome, o e-mail e o WhatsApp de quem aceitou. Até
-- aqui eles só ficavam no cadastro (que muda depois) e o lead era reescrito a cada pedido do código: confirmar o primeiro
-- código criava a conta com os dados do segundo pedido. Agora o pedido guarda os três no aceite do código, e a
-- confirmação grava esses mesmos na aceites_documentos e cria a conta com eles.
ALTER TABLE aceites_documentos ADD COLUMN IF NOT EXISTS nome text NOT NULL DEFAULT '';     -- nome de quem aceitou; só no contexto cadastro_conta (sql/139)
ALTER TABLE aceites_documentos ADD COLUMN IF NOT EXISTS email text NOT NULL DEFAULT '';    -- e-mail de quem aceitou (o do código); só no contexto cadastro_conta (sql/139)
ALTER TABLE aceites_documentos ADD COLUMN IF NOT EXISTS whatsapp text NOT NULL DEFAULT ''; -- WhatsApp da clínica, só dígitos, sem o 55; só no contexto cadastro_conta (sql/139)
COMMENT ON COLUMN aceites_documentos.nome IS 'Nome de quem aceitou, como digitado no pedido do código (sql/139, DEC-286, Termos v12, cláusula 1.3). Só no contexto cadastro_conta; vazio nos outros.';
COMMENT ON COLUMN aceites_documentos.email IS 'E-mail de quem aceitou, o que recebeu o código (sql/139, DEC-286). Só no contexto cadastro_conta; vazio nos outros.';
COMMENT ON COLUMN aceites_documentos.whatsapp IS 'WhatsApp da clínica informado no pedido do código, só dígitos (sql/139, DEC-286). Só no contexto cadastro_conta; vazio nos outros.';
COMMENT ON COLUMN conta_codigos.aceite IS 'A prova do aceite do pedido: versao_termos, versao_politica, data_aceite, ip, user_agent e, desde o sql/139 (DEC-286), nome, email e whatsapp (os dados deste pedido, com que a conta nasce).';
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'aceites_documentos_quem_so_cadastro_conta') THEN
    ALTER TABLE aceites_documentos ADD CONSTRAINT aceites_documentos_quem_so_cadastro_conta
      CHECK (contexto = 'cadastro_conta' OR (nome = '' AND email = '' AND whatsapp = ''));
  END IF;
END $$;

-- rx_conta_pedir copiada do sql/138. Mudança (sql/139, DEC-286): o nome, o e-mail e o WhatsApp do pedido no aceite do código.
CREATE OR REPLACE FUNCTION rx_conta_pedir(p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); c cadastro; t jsonb := rx_termos_vigente(); r jsonb; v_lead jsonb;
  v_ip text := left(COALESCE(p_ip, ''), 80);
  v_nome text := left(btrim(regexp_replace(COALESCE(d->>'nome', ''), '\s+', ' ', 'g')), 120);
  v_email text := lower(btrim(COALESCE(d->>'email', '')));
  v_tel text := regexp_replace(COALESCE(d->>'whatsapp', ''), '\D', '', 'g');
  v_termos text := btrim(COALESCE(d->>'versao_termos', ''));
  v_politica text := btrim(COALESCE(d->>'versao_politica', ''));
  v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
  v_cli text; v_novo boolean := false; v_cod text; v_id bigint; n_min int; n_hora int; n_dia int; n_ip int;
  v_resposta jsonb; v_origem text;
BEGIN
  PERFORM rx_conta_limpar();
  -- Os campos, cada um com o seu aviso (a tela diz o que falta em cada campo).
  IF length(v_nome) < 2 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'nome', 'mensagem', 'Escreva o seu nome.'));
  END IF;
  IF length(v_email) > 160 OR v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'email', 'mensagem', 'Confira o e-mail: ele precisa ter o @ e o domínio, como nome@clinica.com.br.'));
  END IF;
  IF length(v_tel) IN (12, 13) AND left(v_tel, 2) = '55' THEN v_tel := substr(v_tel, 3); END IF;
  IF length(v_tel) NOT IN (10, 11) OR left(v_tel, 1) = '0' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'whatsapp', 'mensagem', 'Confira o WhatsApp da clínica: o DDD e o número, como (41) 99999-0000.'));
  END IF;
  IF COALESCE(d->>'aceite', '') NOT IN ('true', 'SIM') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'aceite', 'mensagem', 'Para criar a conta, marque que leu e aceita os Termos de Uso e a Política de Privacidade.'));
  END IF;
  -- A versão dos Termos: a regra do contrato novo (DEC-150), como no aceite de hoje. A recusada (a página antiga aberta)
  -- para tudo e pede para recarregar; a que vale é gravada; o resto vira a vigente.
  IF v_termos <> '' AND (t->'recusadas_contrato') ? v_termos THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'termos_mudaram', true, 'mensagem', 'Os Termos mudaram. Recarregue a página para ver a versão nova.'));
  END IF;
  IF NOT ((t->'aceitas_contrato') ? v_termos) THEN v_termos := COALESCE(t->>'versao', ''); END IF;
  -- sql/138 (DEC-285, Q-CP2-1): a versão da Política vem da página e vale se for uma das aceitas (rx_politica_vigente);
  -- a página antiga, sem versão ou com outra, fica com a vigente (o texto da página é sempre o da vigente).
  IF NOT ((rx_politica_vigente()->'aceitas') ? v_politica) THEN v_politica := rx_politica_vigente()->>'versao'; END IF;
  -- Limites do código: 1 por minuto, 5 por hora e 10 por dia por e-mail; 10 por hora por IP.
  SELECT count(*) FILTER (WHERE criado_em > now() - interval '1 minute'), count(*) FILTER (WHERE criado_em > now() - interval '1 hour'), count(*)
    INTO n_min, n_hora, n_dia FROM conta_codigos WHERE email_hash = rx_central_sha(v_email) AND criado_em > now() - interval '1 day';
  SELECT count(*) INTO n_ip FROM conta_codigos WHERE ip = v_ip AND v_ip <> '' AND criado_em > now() - interval '1 hour';
  IF n_min >= 1 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'reenviar_em', 60, 'mensagem', 'Espere 1 minuto para pedir outro código.')); END IF;
  IF n_hora >= 5 OR n_ip >= 10 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram pedidos muitos códigos nesta hora. Espere um pouco.')); END IF;
  IF n_dia >= 10 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram pedidos 10 códigos hoje para este e-mail. Tente amanhã.')); END IF;

  -- O cadastro do e-mail (o mesmo critério da rx_cadastro_novo: o primeiro com o e-mail).
  SELECT * INTO c FROM cadastro WHERE lower(btrim(email)) = v_email ORDER BY row_number LIMIT 1;
  v_resposta := jsonb_build_object('ok', true, 'email', rx_painel_mascarar(v_email), 'reenviar_em', 60, 'vale_min', 15,
    'mensagem', 'Mandamos um código de 6 dígitos para ' || rx_painel_mascarar(v_email) || '. Ele vale 15 minutos. Se não chegar, olhe o spam.');
  -- Um teste por número de WhatsApp (DEC-270, Q-CP1-7), conferido antes de tudo e do mesmo jeito para qualquer e-mail
  -- (o que já tem conta e o que não tem): a resposta não diz se o e-mail é cliente nem de quem é o número. A recusa
  -- fica gravada sem código (fim "whatsapp_repetido"), para contar nos limites por e-mail e por IP.
  IF rx_conta_whatsapp_usado(v_tel, NULL) THEN
    INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, usado_em, fim, ip)
    VALUES (rx_central_sha(v_email), COALESCE(c.cliente_id, ''), '', now(), now(), now(), 'whatsapp_repetido', v_ip);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'whatsapp', 'whatsapp_repetido', true,
      'mensagem', 'Não deu para começar um teste novo com este WhatsApp.'));
  END IF;
  -- O e-mail já tem conta: a página recebe a mesma resposta, e o e-mail diz o que fazer (nenhum código vale). O bcrypt
  -- de enfeite deixa o tempo igual ao do caminho com código, e o codigo_id faz a falha do Resend dar a mesma mensagem.
  IF rx_conta_ja_existe(c) THEN
    INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, usado_em, fim, ip)
    VALUES (rx_central_sha(v_email), c.cliente_id, crypt(rx_central_sorteio(4), gen_salt('bf', 8)), now(), now(), now(), 'ja_tem_conta', v_ip)
    RETURNING id INTO v_id;
    RETURN jsonb_build_object('resposta', v_resposta, 'codigo_id', v_id,
      'email', rx_painel_email(v_email, 'Este e-mail já tem cadastro na RXSync',
        '<p style="font-size:18px;color:#15191C"><strong>Este e-mail já tem cadastro na RXSync.</strong></p>'
        || '<p>Alguém, talvez você, tentou criar uma conta nova com este e-mail. Para entrar no painel, use este e-mail em <a href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a>.</p>'
        || '<p>Se precisar de ajuda, responda este e-mail. Se não foi você, ignore: nada muda na sua conta.</p>'));
  END IF;

  -- O lead, como o da etapa 1 de hoje: o nome, o e-mail, o WhatsApp da clínica, a caixa do WhatsApp (DEC-259) e a campanha.
  v_origem := left(split_part(split_part(btrim(COALESCE(d->>'origem', '')), '?', 1), '#', 1), 300);
  v_lead := jsonb_build_object('representante_nome', v_nome, 'email', v_email, 'telefone', v_tel, 'atualizado_em', left(v_agora, 10))
    || CASE WHEN v_origem ~ '^https://' THEN jsonb_build_object('_origem', v_origem) ELSE '{}' END
    || CASE WHEN COALESCE(d->>'aceite_whatsapp', '') IN ('true', 'SIM', 'false', 'NAO') THEN jsonb_build_object(
         'aceite_whatsapp', CASE WHEN d->>'aceite_whatsapp' IN ('true', 'SIM') THEN 'SIM' ELSE 'NAO' END, 'aceite_whatsapp_em', v_agora,
         'aceite_whatsapp_texto', CASE WHEN d->>'aceite_whatsapp' IN ('true', 'SIM') THEN 'Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela.' ELSE 'NAO' END)
         ELSE '{}' END
    || COALESCE((SELECT jsonb_object_agg(k, left(regexp_replace(d->>k, '[^A-Za-z0-9_.+-]', '', 'g'), 80)) FROM unnest(ARRAY['utm_source', 'utm_medium', 'utm_campaign']) k
                  WHERE regexp_replace(COALESCE(d->>k, ''), '[^A-Za-z0-9_.+-]', '', 'g') <> ''), '{}');
  IF c.cliente_id IS NULL THEN
    r := rx_cadastro_novo(v_lead || jsonb_build_object('status', 'Lead sem aceite', 'ativo', 'NAO', 'produto', 'RXSync'));
    v_cli := r->>'cliente_id'; v_novo := COALESCE((r->>'criado')::boolean, false);
  ELSE
    -- O lead de antes (ou a linha com os dados apagados, que guarda o status até a conta nascer, como no lead de hoje).
    v_cli := c.cliente_id;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', v_lead || jsonb_build_object('cliente_id', v_cli));
  END IF;

  -- O código: 6 dígitos sorteados no banco; o anterior do mesmo e-mail continua valendo até vencer.
  v_cod := lpad(((('x' || rx_central_sorteio(4))::bit(32)::bigint) % 1000000)::text, 6, '0');
  INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, aceite, expira_em, ip)
  VALUES (rx_central_sha(v_email), v_cli, crypt(v_cod, gen_salt('bf', 8)),
          jsonb_build_object('versao_termos', v_termos, 'versao_politica', v_politica, 'data_aceite', v_agora, 'ip', v_ip,
                             'user_agent', left(COALESCE(d->>'_ua', p_nav, ''), 300),
                             -- sql/139 (DEC-286): os dados deste pedido, para a conta nascer com eles (o lead é reescrito a cada pedido).
                             'nome', v_nome, 'email', v_email, 'whatsapp', v_tel),
          now() + interval '15 minutes', v_ip)
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('resposta', v_resposta, 'codigo_id', v_id,
    'email', rx_painel_email(v_email, 'Código para criar a sua conta na RXSync',
      '<p style="font-size:18px;color:#15191C"><strong>Seu código: ' || v_cod || '</strong></p>'
      || '<p>Use este código na página da RXSync para confirmar o e-mail e criar a conta. Ele vale 15 minutos e só serve uma vez.</p>'
      || '<p>Se não foi você, ignore este e-mail: sem o código, nenhuma conta é criada.</p>'),
    'email_jean', CASE WHEN v_novo THEN rx_conta_email_jean(v_cli, false) END);
END $$;
COMMENT ON FUNCTION rx_conta_pedir(jsonb, text, text) IS 'Criar a conta, passo 1 (workflow 20, conta_pedir; sql/136, DEC-280; sql/138, DEC-285: a versão da Política pela rx_politica_vigente; sql/139, DEC-286: o nome, o e-mail e o WhatsApp do pedido no aceite do código): confere os campos, o aceite e a regra de um teste por WhatsApp, grava o lead como hoje e devolve o e-mail do código (o código só vai no e-mail).';


-- rx_conta_confirmar copiada do sql/136. Mudança (sql/139, DEC-286): a conta e o aceite ficam com o nome, o e-mail e o
-- WhatsApp do pedido daquele código (o aceite do conta_codigos), e não com os do lead reescrito por outro pedido.
CREATE OR REPLACE FUNCTION rx_conta_confirmar(p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); k conta_codigos; ok conta_codigos; c cadastro; a jsonb; dono jsonb; u painel_usuarios;
  v_ip text := left(COALESCE(p_ip, ''), 80);
  v_email text := lower(btrim(COALESCE(d->>'email', '')));
  v_cod text := regexp_replace(COALESCE(d->>'codigo', ''), '\D', '', 'g');
  v_bloq timestamptz; v_algum boolean := false; v_max int := 0; v_sessao text; v_lembr text; v_linha jsonb; v_nome text;
  v_nome_aceite text; v_tel_aceite text;
BEGIN
  -- 10 códigos errados do mesmo IP em 15 minutos bloqueiam o IP por 15 minutos.
  SELECT CASE WHEN count(*) >= 10 THEN max(quando) + interval '15 minutes' END INTO v_bloq
    FROM painel_registro WHERE evento = 'conta_codigo_errado' AND ip = v_ip AND quando > now() - interval '15 minutes';
  IF v_bloq IS NOT NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Muitas tentativas erradas. Tente de novo às ' || to_char(v_bloq AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') || '.'));
  END IF;
  IF v_cod !~ '^\d{6}$' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'codigo', 'mensagem', 'O código tem 6 dígitos. Confira o e-mail e digite de novo.'));
  END IF;
  FOR k IN SELECT * FROM conta_codigos WHERE email_hash = rx_central_sha(v_email) AND fim = '' AND expira_em > now() ORDER BY id DESC FOR UPDATE LOOP
    v_algum := true;
    IF ok.id IS NULL AND crypt(v_cod, k.codigo_hash) = k.codigo_hash THEN ok := k; END IF;
  END LOOP;
  IF NOT v_algum THEN
    PERFORM rx_painel_registrar('conta_codigo_errado', jsonb_build_object('motivo', 'sem_codigo'), NULL, NULL, v_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true, 'mensagem', 'Este código venceu ou já foi usado. Peça outro.'));
  END IF;
  IF ok.id IS NULL THEN
    UPDATE conta_codigos SET tentativas = tentativas + 1 WHERE email_hash = rx_central_sha(v_email) AND fim = '' AND expira_em > now();
    SELECT max(tentativas) INTO v_max FROM conta_codigos WHERE email_hash = rx_central_sha(v_email) AND fim = '' AND expira_em > now();
    PERFORM rx_painel_registrar('conta_codigo_errado', jsonb_build_object('motivo', 'codigo'), NULL, NULL, v_ip, p_nav);
    IF v_max >= 5 THEN
      UPDATE conta_codigos SET fim = 'errado', usado_em = now() WHERE email_hash = rx_central_sha(v_email) AND fim = '' AND expira_em > now();
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true, 'mensagem', 'Código errado 5 vezes. Peça um código novo.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'codigo', 'mensagem', 'Código errado. Confira o último e-mail que mandamos e digite de novo.'));
  END IF;
  UPDATE conta_codigos SET fim = 'usado', usado_em = now() WHERE id = ok.id;
  UPDATE conta_codigos SET fim = 'trocado', usado_em = now() WHERE email_hash = ok.email_hash AND fim = '' AND id <> ok.id;

  SELECT * INTO c FROM cadastro WHERE cliente_id = ok.cliente_id ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF c.cliente_id IS NULL OR lower(btrim(COALESCE(c.email, ''))) <> v_email OR rx_conta_ja_existe(c) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este cadastro já tem conta. Entre no painel com este e-mail.'));
  END IF;
  -- sql/139 (DEC-286): a conta nasce com o nome e o WhatsApp do pedido deste código, e não com os do lead, que outro
  -- pedido pode ter reescrito. O código de antes do sql/139 (sem esses dados no aceite) fica com os do lead.
  a := ok.aceite;
  v_nome_aceite := COALESCE(NULLIF(a->>'nome', ''), btrim(COALESCE(c.representante_nome, '')));
  v_tel_aceite := COALESCE(NULLIF(a->>'whatsapp', ''), regexp_replace(COALESCE(c.telefone, ''), '\D', '', 'g'));
  -- O número pode ter começado um teste noutro cadastro entre o pedido e a confirmação.
  IF rx_conta_whatsapp_usado(v_tel_aceite, c.cliente_id) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'whatsapp_repetido', true, 'mensagem', 'Não deu para começar um teste novo com este WhatsApp.'));
  END IF;

  -- A conta: "Em teste", sem plano (o Gestão liberado pela rx_recursos durante o teste, DEC-166), o aceite do D1 e a chave
  -- interna do painel (o painel abre antes do go-live). A linha com os dados apagados recomeça sem nada do contrato antigo
  -- (DEC-121). onboarding_status "Minimo": o 21 não manda o formulário longo; o mínimo vem pelo painel (rx_conta_minimo).
  v_linha := CASE WHEN btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN rx_cadastro_campos_contrato() ELSE '{}'::jsonb END
    || jsonb_build_object('cliente_id', c.cliente_id, 'representante_nome', v_nome_aceite, 'telefone', v_tel_aceite, 'status', 'Em teste', 'modalidade', 'teste', 'plano', '', 'valor_mensal', '', 'valor_setup', '',
       'implantacao_completa', '', 'ativo', 'NAO', 'data_aceite', a->>'data_aceite', 'ip_aceite', a->>'ip', 'versao_termos', a->>'versao_termos',
       'aceite_dpa', 'SIM', '_aceite_termos', 'SIM', '_user_agent', a->>'user_agent', 'onboarding_status', 'Minimo', 'token_onboarding', '',
       'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'))
    || CASE WHEN btrim(COALESCE(c.token_autoedicao, '')) = '' THEN jsonb_build_object('token_autoedicao', rx_token_28()) ELSE '{}' END;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', v_linha);
  -- A prova do aceite único (DEC-270, Q-CP1-4): a versão de cada documento (o Acordo de Tratamento de Dados é o Anexo II
  -- dos Termos, a mesma versão), a hora, o IP e o navegador.
  INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em, nome, email, whatsapp)
  SELECT c.cliente_id, x.doc, x.versao, 'cadastro_conta', COALESCE(a->>'ip', ''), COALESCE(a->>'user_agent', ''),
         CASE WHEN COALESCE(a->>'data_aceite', '') ~ '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$' THEN (a->>'data_aceite')::timestamp AT TIME ZONE 'America/Sao_Paulo' ELSE now() END
         , v_nome_aceite, v_email, v_tel_aceite
    FROM (VALUES ('termos', a->>'versao_termos'), ('dpa', a->>'versao_termos'), ('politica', a->>'versao_politica')) x(doc, versao)
   WHERE COALESCE(x.versao, '') <> '';

  -- O dono do painel e a sessão: a pessoa entra no painel já com a conta criada (o mínimo e o conectar ficam lá).
  dono := rx_painel_dono(c.cliente_id);
  IF NOT (dono ? 'motivo') THEN
    SELECT * INTO u FROM painel_usuarios WHERE id = (dono->>'usuario_id')::bigint;
    v_sessao := rx_painel_abrir_sessao(u.id, 'cadastro', NULL, v_ip, p_nav);
    IF COALESCE(d->>'lembrar', '') IN ('true', 'SIM') THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
  END IF;
  v_nome := COALESCE(NULLIF(v_nome_aceite, ''), 'tudo certo');
  RETURN jsonb_build_object(
    'resposta', jsonb_build_object('ok', true, 'cliente_id', c.cliente_id, 'sessao', v_sessao, 'lembranca', v_lembr,
      'mensagem', CASE WHEN v_sessao IS NULL THEN 'Conta criada. Para entrar no painel, fale com a RXSync: ' || (dono->>'motivo') ELSE 'Conta criada.' END),
    'email', rx_painel_email(v_email, 'Sua conta na RXSync foi criada',
      '<p style="font-size:18px;color:#15191C"><strong>Conta criada, ' || rx_html(v_nome) || '.</strong></p>'
      || '<p>Agora falta contar sobre a clínica e conectar o WhatsApp, no painel. O teste grátis de 7 dias começa quando a assistente entrar no ar.</p>'
      || '<p><strong>Sem cartão e sem cobrança automática.</strong> Antes de o teste acabar, avisamos. Se quiser continuar, você escolhe o plano e paga pelo painel; se não quiser, a assistente é pausada e nada é cobrado.</p>'
      || '<p><a href="https://rxsync.com.br/painel/">Entrar no painel</a></p>'
      || '<p style="font-size:14px;color:#4A545A">Seu código: ' || rx_html(c.cliente_id) || '. Termos de Uso aceitos: <a href="https://rxsync.com.br/termos/'
      || rx_html(a->>'versao_termos') || '.html">versão ' || rx_html(a->>'versao_termos') || '</a>, em '
      || rx_html(regexp_replace(COALESCE(a->>'data_aceite', ''), '^(\d{4})-(\d{2})-(\d{2}) (\d{2}:\d{2}).*$', '\3/\2/\1 às \4')) || '. Guarde este e-mail.</p>'
      || '<p>Qualquer dúvida, responda aqui mesmo. Uma pessoa lê.</p>'),
    'email_jean', rx_conta_email_jean(c.cliente_id, true),
    'aviso', '🧪 Teste novo (cadastro novo, conta criada)' || chr(10) || chr(10) || 'Cliente: ' || c.cliente_id || chr(10)
      || 'Sem plano: a clínica escolhe no pagar. O teste libera o Gestão.' || chr(10) || chr(10)
      || 'Próximo passo: nenhum. A clínica conta sobre ela e conecta o WhatsApp pelo painel; os 7 dias contam do go-live.');
END $$;
COMMENT ON FUNCTION rx_conta_confirmar(jsonb, text, text) IS 'Criar a conta, passo 2 (workflow 20, conta_confirmar; sql/136, DEC-280): confere o código do e-mail e cria a conta "Em teste", sem plano, com o aceite (cadastro e aceites_documentos), o dono do painel e a sessão. sql/139 (DEC-286): a conta e o aceite ficam com o nome, o e-mail e o WhatsApp do pedido daquele código.';
