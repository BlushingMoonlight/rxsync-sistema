-- ============================================================================================================
-- sql/365 · A caixa do WhatsApp do site com o texto novo (DEC-602)
-- O que é: a caixa passa a dizer "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela."
--   (aprovado pelo Jean em 01/01/2027). O texto exato continua gravado em cada aceite, com a hora, e a Maria recebe a versão dele:
--   "2027-01-v2" para quem viu o texto novo, "2026-12-v1" para quem viu o de antes. Nenhum aceite já gravado muda.
--   A página manda a versão da caixa que mostrou (aceite_whatsapp_versao), e o servidor grava o texto daquela versão. Sem ela, ou com
--   outra, é uma página de antes, ainda aberta ou guardada no navegador: grava o texto de antes. Texto mandado pela página nunca vale.
-- Quem usa: o cadastro do site (o workflow 20, pela rx_conta_pedir) e os eventos à Maria (o 44). O teste ao vivo (40) e o pedido de
--   demonstração (41) têm a mesma regra no próprio workflow.
-- De antes: a rx_maria_evento do sql/265 e a rx_conta_pedir_ind do sql/139 com o trecho do sql/312, iguais fora o texto e a versão.
-- Pode rodar de novo.
-- ============================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- O texto da caixa de cada versão. Versão vazia ou desconhecida: o de antes.
CREATE OR REPLACE FUNCTION rx_aceite_texto(p_versao text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p_versao = '2027-01-v2' THEN 'Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela.'
              ELSE 'Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela.' END
$$;
COMMENT ON FUNCTION rx_aceite_texto(text) IS 'O texto da caixa do WhatsApp do site, pela versão que a página mostrou; sem versão, o de antes (DEC-602, sql/365).';

-- O caminho de volta: a versão, pelo texto gravado no aceite.
CREATE OR REPLACE FUNCTION rx_aceite_versao(p_texto text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p_texto = rx_aceite_texto('2027-01-v2') THEN '2027-01-v2' ELSE '2026-12-v1' END
$$;
COMMENT ON FUNCTION rx_aceite_versao(text) IS 'A versão do texto da caixa do WhatsApp do site, pelo texto gravado no aceite (DEC-602, sql/365).';

CREATE OR REPLACE FUNCTION rx_maria_evento(p_tipo text, p_ref text)
 RETURNS uuid
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_ligados text[]; v_corpo jsonb; v_id uuid := gen_random_uuid(); c record; m record; d record; h record; v_agora text;
  -- A caixa de antes da DEC-602. A de agora é outra versão (rx_aceite_versao), pelo texto que a pessoa viu.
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
      'consentimento', jsonb_build_object('whatsapp', COALESCE(c.aceite_whatsapp, '') = 'SIM', 'texto_versao', rx_aceite_versao(c.aceite_whatsapp_texto),
                                          'marcado_em', CASE WHEN COALESCE(c.aceite_whatsapp, '') = 'SIM' AND COALESCE(c.aceite_whatsapp_em, '') <> ''
                                                             THEN replace(c.aceite_whatsapp_em, ' ', 'T') || '-03:00' END),
      'dados', CASE WHEN p_tipo = 'ficha.iniciada' THEN jsonb_build_object('plano', c.plano, 'ciclo', NULLIF(c._ciclo, ''))
                    ELSE jsonb_build_object('plano', c.plano, 'status', c.status) END);
  ELSIF p_tipo = 'mini_teste.concluido' THEN
    SELECT * INTO m FROM mini_teste WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(m.nome), ''), 'telefone', NULLIF(rx_maria_telefone(m.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(m.clinica), '')),
      'origem', jsonb_build_object('canal', 'mini_teste', 'pagina', NULLIF(left(COALESCE(m.origem, ''), 300), ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', m.aceite_whatsapp, 'texto_versao', rx_aceite_versao(m.aceite_whatsapp_texto),
                                          'marcado_em', CASE WHEN m.aceite_whatsapp THEN to_char(m.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      -- sql/265 (DEC-475): na clínica de exemplo, a especialidade é a que a pessoa pediu fazendo o papel do paciente, e quem
      -- atende é inventado: não vão, para a Maria não tomar um nem outro como sendo da clínica dela. O teste de antes, sim.
      'dados', CASE WHEN m.config ? 'areas' THEN jsonb_build_object('especialidade', NULL, 'profissionais', '[]'::jsonb)
                    ELSE jsonb_build_object('especialidade', m.especialidade, 'profissionais', m.profissionais) END);
  ELSIF p_tipo = 'formulario.enviado' THEN
    SELECT * INTO d FROM pedidos_demonstracao WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(d.nome), ''), 'telefone', NULLIF(rx_maria_telefone(d.telefone), ''), 'email', NULLIF(d.email, '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(d.clinica), '')),
      'origem', jsonb_build_object('canal', 'demonstracao', 'pagina', NULLIF(d.origem, ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', d.aceite_whatsapp, 'texto_versao', rx_aceite_versao(d.aceite_whatsapp_texto),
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
END $function$;

CREATE OR REPLACE FUNCTION rx_conta_pedir_ind(p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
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
  -- sql/312 (DEC-536): o que ficou preso numa linha já apagada de quem parou antes da conta sai dela, e a linha não conta.
  UPDATE cadastro SET representante_nome = '', email = '', telefone = '', aceite_whatsapp = '', aceite_whatsapp_em = '', aceite_whatsapp_texto = ''
   WHERE lower(btrim(email)) = v_email AND btrim(COALESCE(status, '')) = 'Dados apagados' AND btrim(COALESCE(expurgo_em, '')) <> ''
     AND btrim(COALESCE(data_aceite, '')) = '' AND lower(btrim(COALESCE(modalidade, ''))) <> 'teste' AND btrim(COALESCE(data_golive, '')) = '';
  -- A linha fica travada até o fim: a limpeza que estiver apagando termina antes, e a que vier depois vê a data de hoje.
  SELECT * INTO c FROM cadastro WHERE lower(btrim(email)) = v_email ORDER BY row_number LIMIT 1 FOR UPDATE;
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
         'aceite_whatsapp_texto', CASE WHEN d->>'aceite_whatsapp' IN ('true', 'SIM') THEN rx_aceite_texto(d->>'aceite_whatsapp_versao') ELSE 'NAO' END)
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
END $function$;

COMMENT ON COLUMN cadastro.aceite_whatsapp IS 'SIM = marcou a caixa do cadastro, desmarcada: "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela." (até 01/01/2027, com outro texto: o que a pessoa viu está em aceite_whatsapp_texto; DEC-259 e DEC-602, sql/365).';
COMMENT ON COLUMN mini_teste.aceite_whatsapp IS 'Marcou a caixa "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela." (até 01/01/2027, com outro texto: o que a pessoa viu está em aceite_whatsapp_texto; DEC-259 e DEC-602, sql/365).';
COMMENT ON COLUMN pedidos_demonstracao.aceite_whatsapp IS 'Marcou a caixa "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela." (até 01/01/2027, com outro texto: o que a pessoa viu está em aceite_whatsapp_texto; DEC-259 e DEC-602, sql/365).';

SELECT rx_leitura_liberar();
