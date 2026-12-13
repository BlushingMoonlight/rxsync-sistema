SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/138 · O cadastro progressivo, o contratar novo e o painel no primeiro acesso (o PR CP-3 do
-- docs/planos/2026-12-05-cadastro-progressivo.md; DEC-280 e DEC-285).
-- O que é:
--   1) rx_politica_vigente: a chave da Política vigente (a v30, de 06/12/2026), como a Q-CP2-1 pediu para a próxima versão
--      dela; a rx_conta_pedir (copiada do sql/136, só com esta mudança) grava a versão que a página mandou quando ela é
--      uma das aceitas e, senão, a vigente;
--   2) rx_painel_primeiro: em que passo do primeiro acesso a conta nova está ('clinica', o D3 "Sobre a clínica";
--      'whatsapp', o D4 "Conectar o WhatsApp"; vazio, o painel de sempre). Só a conta que nasceu pelo código no e-mail
--      (o aceite com o contexto cadastro_conta) e ainda sem go-live;
--   3) rx_painel_termos (copiada do sql/105, só com esta mudança): a resposta do termos_estado (workflow 29) leva o
--      primeiro_acesso do dono; a equipe e o painel de quem veio pelo cadastro antigo não mudam;
--   4) rx_limpeza_prazos (copiada do sql/125, só com esta mudança): chama a rx_conta_limpar (sql/136) todo dia, pelo 03,
--      para o pedido do código sair 90 dias depois de criado, como diz a Política v30, mesmo sem pedidos novos.
-- O que não muda: o contratar antigo, o onboarding do 21 e do 22 e o conectar (quem está no meio do cadastro antigo segue
-- por eles até o CP-5, DEC-281); os workflows (nenhum muda: o 20 e o 29 já chamam estas funções).
-- Quem usa: workflows 20 (rx_conta, pela rx_conta_pedir), 29 (rx_painel, termos_estado, pela rx_painel_termos) e 03
-- (rx_limpeza_prazos).
-- Pode rodar de novo: sim (CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) a Política vigente
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v30', 'aceitas', '["2026-12-v29", "2026-12-v30"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1): a versão e as que a página de criar a conta ainda pode mandar (a v29 de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';

-- rx_conta_pedir copiada do sql/136. Mudança (sql/138, DEC-285): a versão da Política pela rx_politica_vigente.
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
COMMENT ON FUNCTION rx_conta_pedir(jsonb, text, text) IS 'Criar a conta, passo 1 (workflow 20, conta_pedir; sql/136, DEC-280; sql/138, DEC-285: a versão da Política pela rx_politica_vigente): confere os campos, o aceite e a regra de um teste por WhatsApp, grava o lead como hoje e devolve o e-mail do código (o código só vai no e-mail).';

-- ============================================================ 2) o primeiro acesso
CREATE OR REPLACE FUNCTION rx_painel_primeiro(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN c.cliente_id IS NULL OR btrim(COALESCE(c.data_golive, '')) <> '' THEN ''
    WHEN NOT EXISTS (SELECT 1 FROM aceites_documentos a WHERE a.cliente_id = c.cliente_id AND a.contexto = 'cadastro_conta') THEN ''
    WHEN btrim(COALESCE(c.status, '')) = 'Em teste' AND btrim(COALESCE(c.onboarding_status, '')) = 'Minimo' THEN 'clinica'
    WHEN btrim(COALESCE(c.status, '')) = 'Em implantação' THEN 'whatsapp'
    ELSE '' END
  FROM (SELECT 1) x LEFT JOIN cadastro c ON c.cliente_id = p_cliente;
$$;
COMMENT ON FUNCTION rx_painel_primeiro(text) IS 'O passo do primeiro acesso da conta nova (sql/138, DEC-285): clinica (o mínimo, D3), whatsapp (conectar, D4) ou vazio (o painel de sempre). Só a conta que nasceu pelo código no e-mail e ainda sem go-live. Quem usa: rx_painel_termos.';

-- ============================================================ 3) o termos_estado com o primeiro acesso
-- rx_painel_termos copiada do sql/105. Mudança (sql/138, DEC-285): toda resposta leva o primeiro_acesso.
CREATE OR REPLACE FUNCTION rx_painel_termos(p_cliente text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb := rx_termos_vigente(); v_versao text := v->>'versao';
        v_validas text[] := ARRAY[v->>'versao'] || ARRAY(SELECT jsonb_array_elements_text(COALESCE(v->'novas', '[]'::jsonb)));
        v_prim jsonb;
BEGIN
  IF COALESCE(p_cliente, '') = '' THEN RETURN NULL; END IF;
  v_prim := jsonb_build_object('primeiro_acesso', rx_painel_primeiro(p_cliente));
  IF EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = p_cliente AND documento = 'termos' AND versao = ANY (v_validas))
     OR EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(COALESCE(versao_termos, '')) = ANY (v_validas)) THEN
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao) || v_prim;
  END IF;
  IF (now() AT TIME ZONE 'America/Sao_Paulo')::date >= (v->>'clientes_desde')::date THEN
    INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
    VALUES (p_cliente, 'termos', v_versao, 'uso_apos_vigencia', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 300));
    PERFORM rx_painel_registrar('termos_aceite_tacito', jsonb_build_object('versao', v_versao), NULL, p_cliente, left(COALESCE(p_ip, ''), 80), p_nav);
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao, 'tacito', true) || v_prim;
  END IF;
  RETURN jsonb_build_object('pendente', true, 'versao', v_versao, 'link', 'https://rxsync.com.br/termos/' || v_versao || '.html',
    'clientes_desde_texto', v->>'clientes_desde_texto') || v_prim;
END $$;
COMMENT ON FUNCTION rx_painel_termos(text, text, text) IS 'Os Termos do dono no painel (sql/050; sql/105: quem aceitou uma versão mais nova que a vigente não fica pendente nem ganha o aceite tácito de uma mais velha; sql/138, DEC-285: com o primeiro_acesso da conta nova). Quem usa: rx_painel (termos_estado).';

-- ============================================================ 4) a limpeza de todo dia
-- A rx_limpeza_prazos do sql/125 (a mais recente). Mudança (sql/138, DEC-285): chama a rx_conta_limpar.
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
  -- sql/138 (DEC-285): o pedido do código de criar a conta sai 90 dias depois de criado (a rx_conta_pedir também limpa,
  -- mas só quando chega um pedido novo).
  PERFORM rx_conta_limpar();
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'cadastro_parado_12_meses', v_parado, 'chamados', v_cham,
                            'leads_marcas', v_marcas, 'chat_textos', v_chat_txt, 'chat_pedidos', v_chat);
END $$;
COMMENT ON FUNCTION rx_limpeza_prazos() IS 'Prazos do sistema que o workflow 03 apaga todo dia: exclusões do titular (5 anos), pedidos de envio das conversas (12 meses), mini teste (90 dias), cadastro 5 anos depois do fim, cadastro parado há 12 meses (sql/121), chamados de "Precisam de você" (30 dias) as marcas dos leads (12 meses ou sem o lead, sql/124) e o pedido do chat da Maria (a dúvida e o nome quando entregues ou em 30 dias, a linha em 6 meses, sql/125) e o pedido do código de criar a conta (90 dias, sql/138). sql/059, 062, 065, 067, 107, 121, 124, 125 e 138.';
