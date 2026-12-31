SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/211 · O passo certo para a clínica nova sem agenda em sistema (DEC-395).
-- O que é: o e-mail "Sua conta na RXSync foi criada" e o aviso "Teste novo" diziam que o próximo passo era só contar
--   sobre a clínica e conectar o WhatsApp. Para quem tem a agenda no papel, o passo certo é cadastrar quem atende e lançar
--   as consultas já marcadas antes de conectar: a assistente oferece só o que está livre no painel. No cadastro ainda não
--   se sabe onde está a agenda, então o texto diz os dois passos; quem decide é a pergunta "As consultas já marcadas", no
--   primeiro acesso do painel (rxsync, painel/primeiro.js). Aqui, só a rx_conta_confirmar_ind (cópia da versão valendo,
--   sql/203), com os dois textos novos; o resto da função não muda.
-- Quem usa: o workflow 29 (Entrada do painel, ação conta_confirmar do cadastro progressivo).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- rx_conta_confirmar_ind copiada do sql/203. Mudança (sql/211, DEC-395): o e-mail da conta criada e o aviso "Teste novo"
-- dizem lançar as consultas já marcadas antes de conectar o WhatsApp.
CREATE OR REPLACE FUNCTION public.rx_conta_confirmar_ind(p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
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
    || CASE WHEN btrim(COALESCE(c.chave_interna, '')) = '' THEN jsonb_build_object('chave_interna', rx_token_28()) ELSE '{}' END;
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
      || '<p>Agora, no painel: conte sobre a clínica e quem atende; lance as consultas que já estão marcadas (se a agenda está no papel ou num caderno, em Agenda › Nova consulta, ou mande fotos das páginas respondendo este e-mail, e a equipe lança); e só então conecte o WhatsApp. A assistente oferece aos pacientes só os horários livres no painel. O teste grátis de 7 dias começa quando a assistente entrar no ar.</p>'
      || '<p><strong>Sem cartão e sem cobrança automática.</strong> Antes de o teste acabar, avisamos. Se quiser continuar, você escolhe o plano e paga pelo painel; se não quiser, a assistente é pausada e nada é cobrado.</p>'
      || '<p><a href="https://rxsync.com.br/painel/">Entrar no painel</a></p>'
      || '<p style="font-size:14px;color:#4A545A">Seu código: ' || rx_html(c.cliente_id) || '. Termos de Uso aceitos: <a href="https://rxsync.com.br/termos/'
      || rx_html(a->>'versao_termos') || '.html">versão ' || rx_html(a->>'versao_termos') || '</a>, em '
      || rx_html(regexp_replace(COALESCE(a->>'data_aceite', ''), '^(\d{4})-(\d{2})-(\d{2}) (\d{2}:\d{2}).*$', '\3/\2/\1 às \4')) || '. Guarde este e-mail.</p>'
      || '<p>Qualquer dúvida, responda aqui mesmo. Uma pessoa lê.</p>'),
    'email_jean', rx_conta_email_jean(c.cliente_id, true),
    'aviso', '🧪 Teste novo (cadastro novo, conta criada)' || chr(10) || chr(10) || 'Cliente: ' || c.cliente_id || chr(10)
      || 'Sem plano: a clínica escolhe no pagar. O teste libera o Gestão.' || chr(10) || chr(10)
      || 'Próximo passo da clínica, no painel: contar sobre ela e quem atende, lançar as consultas já marcadas (agenda de papel: em Agenda › Nova consulta, ou fotos para a equipe lançar) e só então conectar o WhatsApp. O painel pergunta pelas consultas antes do número. Os 7 dias contam do go-live.');
END $function$;
