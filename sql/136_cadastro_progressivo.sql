SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/136 · O cadastro progressivo, o servidor (o PR CP-2 do docs/planos/2026-12-05-cadastro-progressivo.md; DEC-263,
-- DEC-265, DEC-270 e DEC-280).
-- O que é:
--   1) a tabela conta_codigos: o código de 6 dígitos que o e-mail leva para criar a conta (15 minutos; o anterior vale
--      até vencer; 5 erros perdem todos), com a prova do aceite feita na tela de criar a conta. Guarda só o SHA-256 do
--      e-mail e o bcrypt do código, nunca os dois em claro; sai 90 dias depois de criado (a medição do CP-7 conta os
--      pedidos e os usos por semana);
--   2) rx_conta (o workflow 20, ações novas conta_pedir e conta_confirmar, que o contratar de hoje não chama):
--      conta_pedir  o nome, o e-mail, o WhatsApp da clínica e o aceite único (os Termos, o Anexo II e a Política); grava o
--                   lead como hoje ("Lead sem aceite", o mesmo e-mail ao Jean e a mesma fila da Maria) e manda o código;
--                   o WhatsApp que já fez um teste (ou é de cliente) recebe só "Não deu para começar um teste novo com
--                   este WhatsApp" (DEC-270, Q-CP1-7), conferido antes do e-mail e gravado para contar nos limites; o e-mail que já tem conta recebe, no lugar do código, um e-mail
--                   que diz isso, e a página recebe a mesma resposta (ninguém descobre pela tela se um e-mail é cliente);
--      conta_confirmar  o e-mail e o código: a conta nasce "Em teste", sem plano, com o Gestão liberado (a rx_recursos,
--                   DEC-166), o aceite com a versão, a hora, o IP e o navegador (cadastro e aceites_documentos), o dono do
--                   painel e a sessão já aberta (o painel abre antes do go-live: a chave interna nasce aqui);
--      rx_conta_envio  o código que o Resend não aceitou é cancelado;
--   3) rx_conta_minimo (o workflow 29, ação nova conta_minimo, com a sessão do dono, pela rx_painel e na lista do dono da
--      rx_painel_acao_nivel, copiada do sql/118): as 3 perguntas do mínimo (o nome
--      da clínica, o que atende, o endereço e os horários) gravam no lugar das respostas do onboarding: o conteúdo, a
--      grade, o número do WhatsApp, a instância e o token da conexão, e a conta passa a "Em implantação" (o 23 faz o
--      go-live como hoje). O 21 não manda o formulário longo a quem nasceu aqui (onboarding_status "Minimo");
--   4) a entrada no painel só com o e-mail e o código (DEC-270, Q-CP1-1): a ação nova entrar_email no
--      rx_painel_preparar (copiada do sql/100) e o rx_painel (copiado do sql/110) com o "Lembrar este aparelho" sem
--      exigir senha e o aviso de acesso sem citar a senha.
-- O que não muda: o contratar de hoje (o lead e o aceite do 20, a entrada com senha do 29, o onboarding do 21 e do 22).
-- Quem usa: workflows 20 (rx_conta, rx_conta_envio) e 29 (rx_conta_minimo, rx_painel_preparar, rx_painel).
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) o código do e-mail
CREATE TABLE IF NOT EXISTS conta_codigos (
  id           bigserial   PRIMARY KEY,                   -- número
  email_hash   text        NOT NULL,                      -- SHA-256 do e-mail em minúsculas (o e-mail fica só no cadastro)
  cliente_id   text        NOT NULL DEFAULT '',           -- o cadastro (lead) que a conta vai usar
  codigo_hash  text        NOT NULL,                      -- bcrypt do código de 6 dígitos (o código só vai no e-mail)
  aceite       jsonb       NOT NULL DEFAULT '{}',         -- a prova do aceite: versao_termos, versao_politica, data_aceite, ip, user_agent
  criado_em    timestamptz NOT NULL DEFAULT now(),        -- quando foi pedido
  expira_em    timestamptz NOT NULL,                      -- criado_em + 15 minutos
  usado_em     timestamptz,                               -- quando deixou de valer (usado, errado, trocado ou não enviado)
  fim          text        NOT NULL DEFAULT '',           -- vazio = vale; usado, errado (5 erros), trocado (outro foi usado), nao_enviado; sem código: ja_tem_conta, whatsapp_repetido
  tentativas   int         NOT NULL DEFAULT 0,            -- códigos errados contra ele (5 perdem todos os do e-mail)
  ip           text        NOT NULL DEFAULT ''            -- IP do pedido (o limite por IP)
);
CREATE INDEX IF NOT EXISTS conta_codigos_email_ix ON conta_codigos (email_hash, criado_em);
CREATE INDEX IF NOT EXISTS conta_codigos_ip_ix ON conta_codigos (ip, criado_em);
COMMENT ON TABLE conta_codigos IS 'O código do e-mail para criar a conta no cadastro progressivo (sql/136, DEC-280): 15 minutos, o anterior vale até vencer, 5 erros perdem todos. Só o SHA-256 do e-mail e o bcrypt do código. Sai 90 dias depois de criado (rx_conta_limpar).';

-- A chave do telefone para a regra de um teste por número: o DDD e os 8 últimos dígitos (a mesma do 12 e dos pacientes,
-- rx_tel_chave do sql/007), para o 9 da frente e o 55 não fazerem dois números do mesmo.
-- O WhatsApp já fez um teste (ou é de quem passou do lead)? Fora o cadastro p_menos (o próprio lead).
CREATE OR REPLACE FUNCTION rx_conta_whatsapp_usado(p_tel text, p_menos text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_tel_chave(p_tel) IS NOT NULL AND EXISTS (
    SELECT 1 FROM cadastro c
     WHERE c.cliente_id <> COALESCE(p_menos, '')
       AND (rx_tel_chave(c.telefone) = rx_tel_chave(p_tel) OR rx_tel_chave(c.numero_whatsapp) = rx_tel_chave(p_tel))
       AND (lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' OR btrim(COALESCE(c.data_golive, '')) <> '' OR btrim(COALESCE(c.expurgo_em, '')) <> ''
            OR btrim(COALESCE(c.status, '')) NOT IN ('', 'Lead sem aceite', 'Dados apagados')));
$$;
COMMENT ON FUNCTION rx_conta_whatsapp_usado(text, text) IS 'Um teste por número de WhatsApp (sql/136, DEC-280): o número já está num cadastro que testou, foi ao ar, teve os dados apagados depois de testar ou passou do lead (fora o próprio lead).';

-- O cadastro já é uma conta (passou do lead), ou já testou antes de ter os dados apagados?
CREATE OR REPLACE FUNCTION rx_conta_ja_existe(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT c.cliente_id IS NOT NULL AND (btrim(COALESCE(c.status, '')) NOT IN ('', 'Lead sem aceite', 'Dados apagados')
     OR lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' OR btrim(COALESCE(c.expurgo_em, '')) <> '' OR btrim(COALESCE(c.data_golive, '')) <> '');
$$;

-- Limpeza: os códigos saem 90 dias depois de criados.
CREATE OR REPLACE FUNCTION rx_conta_limpar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM conta_codigos WHERE criado_em < now() - interval '90 days';
$$;

-- O e-mail ao Jean do cadastro novo (DEC-254 e DEC-261, o mesmo conteúdo do "Montar e-mail ao Jean" do 20): o lead que
-- pediu o código (pela cota de leads do dia, DEC-267) e a conta criada (sempre). Só o e-mail dele leva dado pessoal.
CREATE OR REPLACE FUNCTION rx_conta_email_jean(p_cliente text, p_conta boolean) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_para text; cota jsonb; v_tel text; v_tel_txt text; v_nome text; v_corpo text; v_linhas text := '';
BEGIN
  SELECT lower(btrim(COALESCE(usuario, ''))) INTO v_para FROM central_acesso WHERE id = 1;
  IF COALESCE(v_para, '') !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' THEN RETURN NULL; END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  cota := rx_lead_email_cota(CASE WHEN p_conta THEN 'aceite' ELSE 'cadastro' END);
  IF NOT COALESCE((cota->>'mandar')::boolean, false) AND NOT COALESCE((cota->>'resumo')::boolean, false) THEN RETURN NULL; END IF;
  IF COALESCE((cota->>'resumo')::boolean, false) THEN
    RETURN rx_painel_email(v_para, 'Mais de ' || (cota->>'teto') || ' leads hoje: os próximos só na Central',
      '<p style="margin:0 0 16px"><strong>Os leads de hoje passaram de ' || (cota->>'teto') || '.</strong></p>'
      || '<p style="margin:0 0 8px">Hoje não vai mais um e-mail por lead: todos ficam na Central, em Leads (filtro Sem resposta). Amanhã volta um e-mail por lead, até ' || (cota->>'teto') || ' por dia.</p>'
      || '<p style="margin:16px 0 0"><a href="https://rxsync.com.br/central/#leads" style="color:#0A5148">Abrir os leads na Central</a></p>');
  END IF;
  v_tel := regexp_replace(COALESCE(c.telefone, ''), '\D', '', 'g');
  IF length(v_tel) > 11 AND left(v_tel, 2) = '55' THEN v_tel := substr(v_tel, 3); END IF;
  v_tel_txt := CASE WHEN length(v_tel) = 11 THEN '(' || left(v_tel, 2) || ') ' || substr(v_tel, 3, 5) || '-' || right(v_tel, 4)
                    WHEN length(v_tel) = 10 THEN '(' || left(v_tel, 2) || ') ' || substr(v_tel, 3, 4) || '-' || right(v_tel, 4)
                    ELSE COALESCE(NULLIF(v_tel, ''), '(sem telefone)') END;
  v_nome := COALESCE(NULLIF(btrim(c.representante_nome), ''), '(sem nome)');
  v_linhas := '<p style="margin:0 0 8px"><span style="color:#4A545A">Nome:</span> ' || rx_html(v_nome) || '</p>'
    || '<p style="margin:0 0 8px"><span style="color:#4A545A">WhatsApp da clínica:</span> ' || rx_html(v_tel_txt) || '</p>'
    || '<p style="margin:0 0 8px"><span style="color:#4A545A">Código:</span> ' || rx_html(c.cliente_id) || '</p>'
    || '<p style="margin:0 0 8px"><span style="color:#4A545A">Passo:</span> ' || CASE WHEN p_conta
         THEN 'Confirmou o e-mail e criou a conta: teste grátis de 7 dias, ainda sem plano (status Em teste). O plano é escolhido no pagar.'
         ELSE 'Pediu o código do e-mail para criar a conta e ainda não confirmou (status Lead sem aceite).' END || '</p>'
    || '<p style="margin:0 0 8px"><span style="color:#4A545A">E-mail:</span> ' || rx_html(lower(btrim(COALESCE(c.email, '')))) || '</p>'
    || '<p style="margin:0 0 8px"><span style="color:#4A545A">Origem:</span> ' || rx_html(COALESCE(NULLIF(concat_ws(' / ', NULLIF(btrim(c.utm_source), ''), NULLIF(btrim(c.utm_medium), ''), NULLIF(btrim(c.utm_campaign), '')), ''), NULLIF(btrim(c._origem), ''), 'direto')) || '</p>'
    || CASE WHEN btrim(COALESCE(c.aceite_whatsapp, '')) <> '' THEN '<p style="margin:0 0 8px"><span style="color:#4A545A">Aceitou o WhatsApp:</span> '
         || CASE WHEN c.aceite_whatsapp = 'SIM' THEN 'sim' ELSE 'não' END || '</p>' ELSE '' END;
  v_corpo := '<p style="margin:0 0 16px"><strong>' || CASE WHEN p_conta THEN 'Conta criada no site (cadastro novo).' ELSE 'Cadastro novo no site, ainda sem a conta.' END || '</strong></p>'
    || v_linhas
    || '<p style="margin:16px 0 0"><a href="https://rxsync.com.br/central/#' || CASE WHEN p_conta THEN 'clientes/' ELSE 'leads/c-' END || c.cliente_id
    || '" style="color:#0A5148">' || CASE WHEN p_conta THEN 'Abrir a ficha na Central' ELSE 'Abrir o lead na Central' END || '</a></p>';
  RETURN rx_painel_email(v_para, CASE WHEN p_conta THEN 'Cadastro concluído: ' ELSE 'Cadastro novo: ' END || c.cliente_id, v_corpo);
END $$;
COMMENT ON FUNCTION rx_conta_email_jean(text, boolean) IS 'O e-mail ao Jean do cadastro progressivo (sql/136, DEC-280; DEC-254, DEC-261 e DEC-267): o lead que pediu o código, pela cota do dia, e a conta criada, sempre.';

-- ============================================================ 2) criar a conta (workflow 20)
-- Os dados vêm do 20, que tira do corpo as chaves com "_" e põe _ua (o navegador inteiro, até 300 letras).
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
  IF v_politica !~ '^[A-Za-z0-9._-]{1,30}$' THEN v_politica := ''; END IF;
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
                             'user_agent', left(COALESCE(d->>'_ua', p_nav, ''), 300)),
          now() + interval '15 minutes', v_ip)
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('resposta', v_resposta, 'codigo_id', v_id,
    'email', rx_painel_email(v_email, 'Código para criar a sua conta na RXSync',
      '<p style="font-size:18px;color:#15191C"><strong>Seu código: ' || v_cod || '</strong></p>'
      || '<p>Use este código na página da RXSync para confirmar o e-mail e criar a conta. Ele vale 15 minutos e só serve uma vez.</p>'
      || '<p>Se não foi você, ignore este e-mail: sem o código, nenhuma conta é criada.</p>'),
    'email_jean', CASE WHEN v_novo THEN rx_conta_email_jean(v_cli, false) END);
END $$;
COMMENT ON FUNCTION rx_conta_pedir(jsonb, text, text) IS 'Criar a conta, passo 1 (workflow 20, conta_pedir; sql/136, DEC-280): confere os campos, o aceite e a regra de um teste por WhatsApp, grava o lead como hoje e devolve o e-mail do código (o código só vai no e-mail).';

CREATE OR REPLACE FUNCTION rx_conta_confirmar(p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); k conta_codigos; ok conta_codigos; c cadastro; a jsonb; dono jsonb; u painel_usuarios;
  v_ip text := left(COALESCE(p_ip, ''), 80);
  v_email text := lower(btrim(COALESCE(d->>'email', '')));
  v_cod text := regexp_replace(COALESCE(d->>'codigo', ''), '\D', '', 'g');
  v_bloq timestamptz; v_algum boolean := false; v_max int := 0; v_sessao text; v_lembr text; v_linha jsonb; v_nome text;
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
  -- O número pode ter começado um teste noutro cadastro entre o pedido e a confirmação.
  IF rx_conta_whatsapp_usado(c.telefone, c.cliente_id) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'whatsapp_repetido', true, 'mensagem', 'Não deu para começar um teste novo com este WhatsApp.'));
  END IF;

  -- A conta: "Em teste", sem plano (o Gestão liberado pela rx_recursos durante o teste, DEC-166), o aceite do D1 e a chave
  -- interna do painel (o painel abre antes do go-live). A linha com os dados apagados recomeça sem nada do contrato antigo
  -- (DEC-121). onboarding_status "Minimo": o 21 não manda o formulário longo; o mínimo vem pelo painel (rx_conta_minimo).
  a := ok.aceite;
  v_linha := CASE WHEN btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN rx_cadastro_campos_contrato() ELSE '{}'::jsonb END
    || jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Em teste', 'modalidade', 'teste', 'plano', '', 'valor_mensal', '', 'valor_setup', '',
       'implantacao_completa', '', 'ativo', 'NAO', 'data_aceite', a->>'data_aceite', 'ip_aceite', a->>'ip', 'versao_termos', a->>'versao_termos',
       'aceite_dpa', 'SIM', '_aceite_termos', 'SIM', '_user_agent', a->>'user_agent', 'onboarding_status', 'Minimo', 'token_onboarding', '',
       'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'))
    || CASE WHEN btrim(COALESCE(c.token_autoedicao, '')) = '' THEN jsonb_build_object('token_autoedicao', rx_token_28()) ELSE '{}' END;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', v_linha);
  -- A prova do aceite único (DEC-270, Q-CP1-4): a versão de cada documento (o Acordo de Tratamento de Dados é o Anexo II
  -- dos Termos, a mesma versão), a hora, o IP e o navegador.
  INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
  SELECT c.cliente_id, x.doc, x.versao, 'cadastro_conta', COALESCE(a->>'ip', ''), COALESCE(a->>'user_agent', ''),
         CASE WHEN COALESCE(a->>'data_aceite', '') ~ '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$' THEN (a->>'data_aceite')::timestamp AT TIME ZONE 'America/Sao_Paulo' ELSE now() END
    FROM (VALUES ('termos', a->>'versao_termos'), ('dpa', a->>'versao_termos'), ('politica', a->>'versao_politica')) x(doc, versao)
   WHERE COALESCE(x.versao, '') <> '';

  -- O dono do painel e a sessão: a pessoa entra no painel já com a conta criada (o mínimo e o conectar ficam lá).
  dono := rx_painel_dono(c.cliente_id);
  IF NOT (dono ? 'motivo') THEN
    SELECT * INTO u FROM painel_usuarios WHERE id = (dono->>'usuario_id')::bigint;
    v_sessao := rx_painel_abrir_sessao(u.id, 'cadastro', NULL, v_ip, p_nav);
    IF COALESCE(d->>'lembrar', '') IN ('true', 'SIM') THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
  END IF;
  v_nome := COALESCE(NULLIF(btrim(c.representante_nome), ''), 'tudo certo');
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
COMMENT ON FUNCTION rx_conta_confirmar(jsonb, text, text) IS 'Criar a conta, passo 2 (workflow 20, conta_confirmar; sql/136, DEC-280): confere o código do e-mail e cria a conta "Em teste", sem plano, com o aceite (cadastro e aceites_documentos), o dono do painel e a sessão.';

-- O que o 20 chama: uma lista fechada de ações.
CREATE OR REPLACE FUNCTION rx_conta(p_acao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(jsonb_typeof(p_dados), '') <> 'object' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Pedido inválido.'));
  END IF;
  IF p_acao = 'conta_pedir' THEN RETURN rx_conta_pedir(p_dados, p_ip, p_nav); END IF;
  IF p_acao = 'conta_confirmar' THEN RETURN rx_conta_confirmar(p_dados, p_ip, p_nav); END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;
COMMENT ON FUNCTION rx_conta(text, jsonb, text, text) IS 'As ações do cadastro progressivo no workflow 20 (sql/136, DEC-280): conta_pedir e conta_confirmar.';

-- O e-mail do código saiu? Se o Resend não aceitou, o código é cancelado e a página recebe uma mensagem.
CREATE OR REPLACE FUNCTION rx_conta_envio(p_codigo_id bigint, p_ok boolean) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  -- A mesma mensagem para o e-mail com código e para o que já tem conta (a linha dele não tem código que valha).
  IF p_ok OR p_codigo_id IS NULL THEN RETURN NULL; END IF;
  UPDATE conta_codigos SET fim = 'nao_enviado', usado_em = now() WHERE id = p_codigo_id AND fim = '';
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O e-mail com o código não saiu. Tente de novo em instantes.'));
END $$;

-- ============================================================ 3) o mínimo (workflow 29, com a sessão do dono)
-- As 3 perguntas: nome (o nome da clínica), o_que_atende, endereco e horarios ({seg: [{abre, fecha}], ...}, o formato do
-- onboarding, workflow 22) ou horario_texto. Gravam o que o 22 grava no fim do onboarding, para o 23 fazer o go-live.
CREATE OR REPLACE FUNCTION rx_conta_minimo(p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); u painel_usuarios; c cadastro; v_cli text; v_linha jsonb; v_status text;
  v_nome text := left(btrim(regexp_replace(COALESCE(d->>'nome', ''), '\s+', ' ', 'g')), 80);
  v_atende text := left(btrim(COALESCE(d->>'o_que_atende', '')), 3000);
  v_end text := left(btrim(COALESCE(d->>'endereco', '')), 300);
  v_htxt text := left(btrim(COALESCE(d->>'horario_texto', '')), 600);
  v_dias text[] := ARRAY['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sab'];
  v_nomes text[] := ARRAY['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];
  v_faixas jsonb := '[]'; f jsonb; i int; v_fim text; v_dia_txt text; v_txt text := ''; v_ab text; v_fe text;
BEGIN
  v_cli := rx_painel_sessao_cliente(p_sessao);
  IF v_cli IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
  u := rx_painel_pessoa(p_sessao);
  IF u.id IS NULL OR u.papel <> 'dono' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
  END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = v_cli ORDER BY row_number LIMIT 1 FOR UPDATE;
  v_status := btrim(COALESCE(c.status, ''));
  -- Só a conta que nasceu pelo caminho novo (o conta_confirmar grava o aceite com o contexto "cadastro_conta"): "Em teste"
  -- com o onboarding "Minimo" ou, depois do primeiro mínimo, "Em implantação". A conta do contratar de hoje segue pelo 21 e
  -- pelo 22, sem passar por aqui.
  IF NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = v_cli AND contexto = 'cadastro_conta')
     OR NOT ((v_status = 'Em teste' AND btrim(COALESCE(c.onboarding_status, '')) = 'Minimo') OR v_status = 'Em implantação') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os dados da clínica desta conta mudam no painel, na tela da Assistente.'));
  END IF;
  IF btrim(COALESCE(c.data_golive, '')) <> '' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está no ar: estes dados mudam no painel, na tela da Assistente.'));
  END IF;
  IF length(v_nome) < 2 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'nome', 'mensagem', 'Escreva o nome da clínica.')); END IF;
  IF length(v_atende) < 3 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'o_que_atende', 'mensagem', 'Conte o que a clínica atende (as especialidades ou os serviços).')); END IF;
  -- Os horários: as faixas válidas de cada dia, sem sobreposição (a mesma regra do 22).
  IF jsonb_typeof(d->'horarios') = 'object' THEN
    FOR i IN 1..7 LOOP
      v_fim := ''; v_dia_txt := '';
      FOR f IN SELECT x FROM jsonb_array_elements(CASE jsonb_typeof(d->'horarios'->v_dias[i]) WHEN 'array' THEN d->'horarios'->v_dias[i]
                                                       WHEN 'object' THEN jsonb_build_array(d->'horarios'->v_dias[i]) ELSE '[]'::jsonb END) x
                ORDER BY x->>'abre' LOOP
        v_ab := btrim(COALESCE(f->>'abre', '')); v_fe := btrim(COALESCE(f->>'fecha', ''));
        CONTINUE WHEN v_ab !~ '^([01]\d|2[0-3]):[0-5]\d$' OR v_fe !~ '^([01]\d|2[0-3]):[0-5]\d$' OR v_fe <= v_ab OR (v_fim <> '' AND v_ab < v_fim);
        v_faixas := v_faixas || jsonb_build_object('dia', i - 1, 'abre', v_ab, 'fecha', v_fe);
        v_dia_txt := v_dia_txt || CASE WHEN v_dia_txt = '' THEN '' ELSE ' e ' END || v_ab || ' às ' || v_fe;
        v_fim := v_fe;
      END LOOP;
      IF v_dia_txt <> '' THEN v_txt := v_txt || CASE WHEN v_txt = '' THEN '' ELSE chr(10) END || v_nomes[i] || ': ' || v_dia_txt; END IF;
    END LOOP;
  END IF;
  IF jsonb_array_length(v_faixas) = 0 AND length(v_htxt) < 3 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'horarios', 'mensagem', 'Diga os horários de atendimento de pelo menos um dia.'));
  END IF;
  -- A grade sempre recomeça do que veio agora (só o texto deixa a grade vazia, para não ficar a de antes).
  DELETE FROM grade_horarios WHERE cliente_id = v_cli;
  IF jsonb_array_length(v_faixas) > 0 THEN
    INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim)
    SELECT v_cli, (x->>'dia')::int, (x->>'abre')::time, (x->>'fecha')::time FROM jsonb_array_elements(v_faixas) x;
  END IF;
  v_linha := jsonb_build_object('cliente_id', v_cli, 'nome_exibicao', v_nome, 'servicos', v_atende,
      'horario_funcionamento', COALESCE(NULLIF(v_htxt, ''), v_txt), 'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'))
    || CASE WHEN v_end <> '' THEN jsonb_build_object('endereco_atendimento', v_end) ELSE '{}' END
    || CASE WHEN btrim(COALESCE(c._nome_fantasia, '')) = '' THEN jsonb_build_object('_nome_fantasia', v_nome) ELSE '{}' END
    || CASE WHEN btrim(COALESCE(c.numero_whatsapp, '')) = '' AND regexp_replace(COALESCE(c.telefone, ''), '\D', '', 'g') <> ''
            THEN jsonb_build_object('numero_whatsapp', regexp_replace(c.telefone, '\D', '', 'g')) ELSE '{}' END;
  -- Na primeira vez, o que o 22 faz no fim do onboarding: a instância e o token da conexão, o onboarding concluído e
  -- "Em implantação" (o 23 faz o go-live quando o WhatsApp conectar).
  IF v_status <> 'Em implantação' THEN
    v_linha := v_linha || jsonb_build_object('instancia_evolution', lower(regexp_replace(v_cli, '[^A-Za-z0-9]', '-', 'g')), 'token_conexao', rx_token_28(),
      'token_onboarding', '', 'onboarding_status', 'Concluido', 'status', 'Em implantação');
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', v_linha);
  PERFORM rx_painel_registrar('acao', jsonb_build_object('acao', 'conta_minimo', 'via', 'sessao', 'papel', 'dono'), u.id, v_cli, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'proximo', 'conectar', 'faixas', jsonb_array_length(v_faixas)));
END $$;
COMMENT ON FUNCTION rx_conta_minimo(text, jsonb, text, text) IS 'O mínimo do cadastro progressivo (workflow 29, conta_minimo, só o dono; sql/136, DEC-280): o nome da clínica, o que atende, o endereço e os horários gravam no lugar das respostas do onboarding, e a conta passa a "Em implantação".';

-- ============================================================ 4) a entrada só com o e-mail e o código
-- rx_painel_preparar copiada do sql/100. Mudança (sql/136): a ação entrar_email (DEC-270, Q-CP1-1).
CREATE OR REPLACE FUNCTION rx_painel_preparar(p_acao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); u painel_usuarios; r jsonb; c jsonb; v_msg text; v_email text := lower(btrim(COALESCE(d->>'email', '')));
        v_cli text; dono jsonb; v_nome text; n int := 0; eq painel_usuarios;
BEGIN
  PERFORM rx_painel_limpar();
  r := rx_painel_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  IF p_acao = 'entrar' THEN
    SELECT * INTO u FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
    IF NOT FOUND OR u.senha_hash IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN RETURN rx_painel_errou('email', u.id, p_ip, p_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), u.senha_hash) <> u.senha_hash THEN RETURN rx_painel_errou('senha', u.id, p_ip, p_nav); END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'entrar', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'mensagem', 'Mandamos um código de 6 dígitos para ' || rx_painel_mascarar(u.email) || '. Ele vale 10 minutos.',
      'email_codigo', rx_painel_email(u.email, 'Código para entrar no painel — ' || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código para entrar no painel: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Ele vale 10 minutos e só serve uma vez. Pedido de ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho')) || '.</p>'
        || '<p>Se não foi você, alguém sabe a sua senha: troque-a em "Esqueci a senha" no painel.</p>'));
  END IF;
  -- sql/136 (DEC-270, Q-CP1-1): entrar só com o e-mail e o código, sem senha (a senha fica opcional). O e-mail sem painel
  -- recebe a mesma resposta (com um desafio que não vale nada) e conta como tentativa errada, como no senha_pedir. A
  -- pessoa da equipe que ainda não criou a senha entra pelo convite (senha_pedir), como antes.
  IF p_acao = 'entrar_email' THEN
    SELECT * INTO u FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
    -- Sem pessoa no painel ainda: o dono nasce pelo e-mail do cadastro (a rx_painel_dono, como no senha_pedir). O e-mail
    -- em mais de uma clínica, ou o dono que não pode nascer, recebe a resposta de sempre (nada é contado pela tela).
    IF u.id IS NULL AND v_email <> '' THEN
      SELECT min(cliente_id), count(*) INTO v_cli, n FROM (SELECT DISTINCT cliente_id FROM cadastro WHERE lower(btrim(email)) = v_email AND btrim(token_autoedicao) <> '') x;
      IF n = 1 THEN
        dono := rx_painel_dono(v_cli);
        IF NOT (dono ? 'motivo') THEN
          SELECT * INTO u FROM painel_usuarios WHERE id = (dono->>'usuario_id')::bigint;
          IF u.email <> v_email THEN u := NULL; END IF;
        END IF;
      END IF;
    END IF;
    IF u.id IS NULL OR NOT rx_painel_aberto(u.cliente_id) OR (u.papel = 'equipe' AND u.senha_hash IS NULL) THEN
      r := rx_painel_errou('email', NULL, p_ip, p_nav);
      IF rx_painel_bloqueado_ate(p_ip) IS NOT NULL THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.'));
    END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'entrar', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.',
      'email_codigo', rx_painel_email(u.email, 'Código para entrar no painel — ' || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código para entrar no painel: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Ele vale 10 minutos e só serve uma vez. Pedido de ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho')) || '.</p>'
        || '<p>Se não foi você, ignore este e-mail: sem o código, ninguém entra.</p>'));
  END IF;
  -- sql/100 (DEC-212): saiu o "senha_pedir_link" (criar a senha pela faixa do link antigo).
  IF p_acao = 'senha_pedir' THEN
    -- sql/051: a pessoa da equipe cria ou troca a própria senha pelo e-mail dela (o convite vale 7 dias).
    SELECT * INTO eq FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL AND papel = 'equipe';
    IF eq.id IS NULL THEN
      SELECT cliente_id INTO v_cli FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
      IF v_cli IS NULL THEN
        SELECT min(cliente_id), count(*) INTO v_cli, n FROM (SELECT DISTINCT cliente_id FROM cadastro WHERE lower(btrim(email)) = v_email AND v_email <> '' AND btrim(token_autoedicao) <> '') x;
        IF n > 1 THEN
          RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail está no cadastro de mais de uma clínica. Fale com a RXSync para separar.'));
        END IF;
      END IF;
    ELSIF rx_painel_equipe_situacao(eq) <> 'convite_vencido' THEN
      u := eq;
    END IF;
    IF v_cli IS NOT NULL THEN
      dono := rx_painel_dono(v_cli);
      IF dono ? 'motivo' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', dono->>'motivo')); END IF;
      SELECT * INTO u FROM painel_usuarios WHERE id = (dono->>'usuario_id')::bigint;
      -- Pelo e-mail digitado, só o e-mail da própria pessoa recebe o código.
      IF u.email <> v_email THEN u := NULL; END IF;
    END IF;
    IF u.id IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN
      -- Responde igual ao e-mail certo (com um desafio que não vale nada) e conta como tentativa errada.
      r := rx_painel_errou('email', NULL, p_ip, p_nav);
      IF rx_painel_bloqueado_ate(p_ip) IS NOT NULL THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.'));
    END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'senha', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'primeira', u.senha_hash IS NULL,
      'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.',
      'email_codigo', rx_painel_email(u.email, CASE WHEN u.senha_hash IS NULL THEN 'Código para criar a senha do painel — ' ELSE 'Código para trocar a senha do painel — ' END || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Use-o no painel para ' || CASE WHEN u.senha_hash IS NULL THEN 'criar' ELSE 'trocar' END || ' a senha. Ele vale 10 minutos e só serve uma vez.</p>'
        || '<p>Se não foi você, ignore: sem o código, a senha não muda.</p>'));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;


-- rx_painel_acao_nivel copiada do sql/118; só a ação nova conta_minimo, na lista do dono (um SQL futuro que mexer nela parte
-- desta versão).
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
      -- 12: o "Desfazer" do "Já fiz" (sql/118, DEC-248)
      'integracao_pendencia_reabrir',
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
      -- 23: o código para conectar o WhatsApp e o aviso de que ele não veio (sql/116, DEC-243)
      'conexao_qr', 'conexao_qr_nao_veio',
      -- 29: Conta › Acessos recentes (sql/060, #184, DEC-136)
      'acessos_recentes',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar',
      -- 29: o mínimo do cadastro progressivo (sql/136, DEC-280)
      'conta_minimo'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;

-- rx_painel copiada do sql/110. Mudanças (sql/136, DEC-270 e DEC-280): o conta_minimo vai à rx_conta_minimo; os textos
-- que mandavam entrar "com o e-mail e a senha" ficam neutros ("com o seu e-mail"), porque a conta pode não ter senha; o "Lembrar este aparelho" (retomar) vale também para quem
-- entra sem senha, e o aviso de novo acesso diz "com o código mandado a este e-mail" (a entrada pode ser sem senha).
CREATE OR REPLACE FUNCTION rx_painel(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); r jsonb; u painel_usuarios; ap painel_aparelhos; s painel_sessoes; v_sessao text; v_lembr text;
        v_tipo text := split_part(COALESCE(p_nav, ''), ' · ', 1); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_equipe boolean;
BEGIN
  -- sql/136 (DEC-280): o mínimo do cadastro progressivo; a rx_conta_minimo confere a sessão e o papel.
  IF p_acao = 'conta_minimo' THEN RETURN rx_conta_minimo(p_sessao, p_dados, p_ip, p_nav); END IF;
  IF p_acao = 'entrar_codigo' THEN
    r := rx_painel_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint;
    v_sessao := rx_painel_abrir_sessao(u.id, 'codigo', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
      'email_aviso', rx_painel_email(u.email, 'Novo acesso ao painel — ' || rx_painel_nome(u.cliente_id),
        '<p>Houve uma entrada no painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> com o código mandado a este e-mail, em ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho'))
        || ' (IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?')) || ').</p><p>Se não foi você, responda este e-mail.</p>'));

  ELSIF p_acao = 'senha_nova' THEN
    IF length(COALESCE(d->>'senha', '')) < 10 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 10 caracteres.'));
    END IF;
    -- Termos: aceitos na primeira senha (e por quem ainda não aceitou). Conferido antes de gastar o código.
    -- sql/050: vale a versão vigente ou a anterior que a página ainda mostra (rx_termos_vigente()->'aceitas'); grava a que veio.
    SELECT p.* INTO u FROM painel_desafios z JOIN painel_usuarios p ON p.id = z.usuario_id WHERE z.hash = rx_central_sha(COALESCE(d->>'desafio', '')) AND z.finalidade = 'senha';
    -- sql/051: a pessoa da equipe, na primeira senha, marca que leu os Termos (fica no painel_registro, não em
    -- aceites_documentos: quem contrata é a clínica, pelo dono).
    -- sql/059 (N-05): no fim do contrato (só baixar e sair), a senha não pede os Termos.
    IF u.id IS NOT NULL AND NOT rx_painel_so_baixar(u.cliente_id) AND ((u.papel = 'equipe' AND u.senha_hash IS NULL) OR (u.papel <> 'equipe' AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao IN (SELECT jsonb_array_elements_text(rx_termos_vigente()->'aceitas')))))
       AND (COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR NOT (rx_termos_vigente()->'aceitas') ? COALESCE(d->>'versao_termos', '')) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'termos', true, 'mensagem', 'Para criar a senha, marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente()->>'versao') || ').'));
    END IF;
    r := rx_painel_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint FOR UPDATE;
    v_primeira := u.senha_hash IS NULL;
    v_equipe := u.papel = 'equipe';   -- sql/051
    UPDATE painel_usuarios SET senha_hash = crypt(d->>'senha', gen_salt('bf', 10)), senha_em = now() WHERE id = u.id;
    -- sql/050: grava a versão que a pessoa aceitou na tela (a vigente ou a anterior), se ainda não estiver gravada.
    IF v_equipe AND v_primeira THEN
      PERFORM rx_painel_registrar('termos_ciente', jsonb_build_object('versao', d->>'versao_termos'), u.id, u.cliente_id, v_ip, p_nav);   -- sql/051
    ELSIF NOT v_equipe AND COALESCE((d->>'aceite_termos')::boolean, false) AND (rx_termos_vigente()->'aceitas') ? COALESCE(d->>'versao_termos', '')
       AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (u.cliente_id, 'termos', d->>'versao_termos', 'painel_senha', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
    END IF;
    -- A senha nova encerra as outras sessões e lembranças da pessoa; a primeira senha troca o token do painel (o link
    -- antigo para na hora; os workflows 10, 13 e 26 leem o token novo do banco).
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND encerrada_em IS NULL;
    UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND desativado_em IS NULL;
    IF v_primeira AND NOT v_equipe AND NOT rx_painel_so_baixar(u.cliente_id) THEN   -- sql/051: só a primeira senha do dono troca o token; sql/059: nunca no fim do contrato
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', u.cliente_id, 'token_autoedicao', rx_token_28()));
    END IF;
    PERFORM rx_painel_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', u.id, u.cliente_id, v_ip, p_nav);
    v_sessao := rx_painel_abrir_sessao(u.id, 'senha_nova', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'primeira', v_primeira, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
      'email_aviso', rx_painel_email(u.email, CASE WHEN v_primeira THEN 'Senha do painel criada — ' ELSE 'Senha do painel trocada — ' END || rx_painel_nome(u.cliente_id),
        '<p>A senha do painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> foi ' || CASE WHEN v_primeira THEN 'criada' ELSE 'trocada' END
        || '. A partir de agora, entre em <a href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a> com este e-mail e a senha (ou só com o código mandado a este e-mail)'
        || CASE WHEN v_primeira THEN '' ELSE '; os outros aparelhos saíram do painel' END || '.</p>'
        || '<p>Se não foi você, responda este e-mail.</p>'),
      'aviso_equipe', CASE WHEN v_primeira AND v_equipe THEN '👥 Painel: uma pessoa da equipe de ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.'
                       WHEN v_primeira THEN '🔐 Painel: ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.' END);

  ELSIF p_acao = 'retomar' THEN
    -- Aparelho lembrado. Folga de rede: enquanto a lembrança nova nunca foi usada, a anterior vale por 24 horas, do mesmo
    -- tipo de aparelho, e devolve a MESMA nova. Fora disso, a anterior é cópia: desativa e avisa.
    r := rx_painel_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF COALESCE(d->>'lembranca', '') !~ '^[0-9a-f]{64}$' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true)); END IF;
    SELECT * INTO ap FROM painel_aparelhos WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
    IF FOUND THEN
      v_lembr := rx_central_sorteio(32);
      UPDATE painel_aparelhos SET anterior_hash = atual_hash, anterior_ate = now() + interval '24 hours', atual_hash = rx_central_sha(v_lembr), atual_pendente = v_lembr
       WHERE id = ap.id;
    ELSE
      SELECT * INTO ap FROM painel_aparelhos WHERE anterior_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
      IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre de novo com o seu e-mail.')); END IF;
      IF ap.atual_pendente IS NULL OR ap.anterior_ate <= now() OR ap.tipo_aparelho <> v_tipo THEN
        UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'copia' WHERE id = ap.id;
        SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
        PERFORM rx_painel_registrar('aparelho_copia', jsonb_build_object('aparelho', ap.id), u.id, u.cliente_id, v_ip, p_nav);
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Por segurança, entre de novo com o seu e-mail.'),
          'email_aviso', rx_painel_email(u.email, 'Acesso bloqueado num aparelho — ' || rx_painel_nome(u.cliente_id),
            '<p>Um aparelho tentou entrar no painel com uma lembrança antiga (' || rx_html(COALESCE(NULLIF(p_nav, ''), '?')) || ', IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?'))
            || '). Por segurança, o "Lembrar este aparelho" foi desligado nele: entre de novo com o seu e-mail.</p><p>Se não foi você, responda este e-mail.</p>'));
      END IF;
      v_lembr := ap.atual_pendente;   -- a mesma nova (a página não recebeu a resposta anterior)
    END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
    IF u.desativado_em IS NOT NULL OR NOT rx_painel_aberto(u.cliente_id) THEN   -- sql/136: sem exigir senha (a entrada só com o código, DEC-270)
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'O painel desta conta está fechado.'));
    END IF;
    IF ap.vence_em <= now() OR ap.ultimo_uso_em <= now() - interval '30 days' OR rx_painel_conta_presa(u.id) THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'vencido' WHERE id = ap.id;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre de novo com o seu e-mail (o aparelho lembrado venceu).'));
    END IF;
    UPDATE painel_aparelhos SET ultimo_uso_em = now(), ultimo_ip = v_ip WHERE id = ap.id;
    v_sessao := rx_painel_abrir_sessao(u.id, 'lembranca', ap.id, v_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)));   -- sql/059

  ELSIF p_acao = 'lembranca_usada' THEN
    -- A página guardou a lembrança nova: daí em diante a anterior não vale mais (fim da folga).
    UPDATE painel_aparelhos SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  -- sql/050: Termos novos para quem já é cliente (DEC-107, DEC-113). Só com a sessão do painel.
  ELSIF p_acao = 'termos_estado' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);   -- aqui, o cliente da sessão
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    -- sql/059 (N-05, DEC-131): contrato ou teste encerrado: o painel só baixa os dados e sai (nada de Termos).
    IF rx_painel_so_baixar(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'so_baixar', true, 'papel', u.papel,
        'mensagem', 'O contrato terminou. Até os dados serem apagados (15 dias depois do fim), o painel só baixa a agenda e os pacientes, em Conta › Baixar meus dados.'));
    END IF;
    -- sql/051: a equipe não aceita os Termos pela clínica (nem o aceite tácito): para ela, nada pendente. O papel vai
    -- junto, para o painel esconder o que é só do dono.
    IF u.papel = 'equipe' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'versao', rx_termos_vigente()->>'versao', 'papel', 'equipe'));
    END IF;
    r := rx_painel_termos(v_sessao, v_ip, p_nav);
    IF r IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    RETURN jsonb_build_object('resposta', r || jsonb_build_object('ok', true, 'papel', 'dono'));

  ELSIF p_acao = 'termos_aceitar' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);   -- aqui, o cliente da sessão
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF rx_painel_so_baixar(v_sessao) THEN   -- sql/059
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    IF u.papel = 'equipe' THEN   -- sql/051: só o dono aceita os Termos pela clínica
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta aceita os Termos pela clínica.'));
    END IF;
    IF COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR COALESCE(d->>'versao_termos', '') <> (rx_termos_vigente()->>'versao') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente()->>'versao') || ').'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = v_sessao AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (v_sessao, 'termos', d->>'versao_termos', 'painel_nova_versao', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
      PERFORM rx_painel_registrar('termos_aceitos', jsonb_build_object('versao', d->>'versao_termos'), u.id, v_sessao, v_ip, p_nav);   -- sql/051: a pessoa
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'versao', d->>'versao_termos'));

  -- sql/051: só com a sessão do dono: equipe (DEC-115), pedido de exclusão da conta (DEC-114) e "Baixar meus dados".
  ELSIF p_acao IN ('equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar') THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF u.id IS NULL OR (u.papel <> 'dono' AND rx_painel_acao_nivel(p_acao) <> 'todos') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
    END IF;
    -- sql/059 (N-05): no fim do contrato, só o "Baixar meus dados".
    IF rx_painel_so_baixar(v_sessao) AND p_acao <> 'dados_exportar' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    IF p_acao = 'equipe_listar' THEN RETURN jsonb_build_object('resposta', rx_painel_equipe_listar(u)); END IF;
    IF p_acao = 'equipe_convidar' THEN RETURN rx_painel_equipe_convidar(u, d->>'email', v_ip, p_nav); END IF;
    IF p_acao = 'equipe_remover' THEN
      RETURN rx_painel_equipe_remover(u, CASE WHEN COALESCE(d->>'pessoa', '') ~ '^\d{1,18}$' THEN (d->>'pessoa')::bigint END, v_ip, p_nav);
    END IF;
    IF p_acao = 'conta_exclusao_pedir' THEN RETURN rx_conta_exclusao_pedir(u, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', rx_painel_dados_exportar(u, d->>'parte', CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN (d->>'pagina')::int ELSE 0 END, v_ip, p_nav));

  -- sql/051: o link de exclusão da conta (sem sessão; vem do e-mail). Link que não existe conta como tentativa errada do IP.
  ELSIF p_acao IN ('conta_exclusao_ver', 'conta_exclusao_confirmar') THEN
    r := rx_painel_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF (rx_conta_exclusao_achar(d->>'link')).id IS NULL THEN
      PERFORM rx_painel_errou('exclusao_link', NULL, v_ip, p_nav);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale. Peça outro no painel: Conta › Plano e pagamento.'));
    END IF;
    IF p_acao = 'conta_exclusao_ver' THEN RETURN rx_conta_exclusao_ver(d->>'link'); END IF;
    RETURN rx_conta_exclusao_confirmar(d->>'link', v_ip, p_nav, COALESCE(d->>'_ua', p_nav));

  -- sql/060 (#183, N-11, DEC-136): "Pausar a assistente" pelo painel, para o dono e a equipe (Termos, Anexo I, item 1).
  -- sql/060 (#184, N-14, DEC-136): Conta › Acessos recentes, só o dono, sem o IP.
  ELSIF p_acao = 'acessos_recentes' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF u.papel <> 'dono' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'acessos', rx_painel_acessos(v_sessao, false)));

  ELSIF p_acao IN ('assistente_estado', 'assistente_pausar', 'assistente_retomar') THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF rx_painel_so_baixar(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    RETURN rx_painel_pausa(p_acao, u, v_ip, p_nav);

  ELSIF p_acao = 'sair' THEN
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE token_hash = rx_central_sha(COALESCE(p_sessao, '')) AND encerrada_em IS NULL RETURNING * INTO s;
    IF COALESCE((d->>'esquecer')::boolean, false) AND COALESCE(d->>'lembranca', '') <> '' THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'sair' WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL;
    END IF;
    IF s.id IS NOT NULL THEN PERFORM rx_painel_registrar('saida', '{}', s.usuario_id, s.cliente_id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'));
END $$;

