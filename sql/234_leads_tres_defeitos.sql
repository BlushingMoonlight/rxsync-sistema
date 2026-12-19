SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/234 · Três defeitos dos Leads da Central (DEC-425; pendências dos #525, #511 e #509).
-- O que é:
--   1) rx_central_leads (a do sql/232, só o trecho marcado "sql/234"): a clínica ligada a dois leads (um pelo telefone, outro
--      pelo e-mail) aparece uma vez só na etapa, a de atividade mais nova, e a contagem sai da mesma conta (antes contava
--      duas). O lead aberto e a Maria (rx_leads_funil) não mudam.
--   2) rx_cadastro_conta_igual (a do sql/213): a clínica interna (interna = 'SIM', a CLI-000) nunca é "a conta igual".
--   3) rx_lead_do_telefone (nova) e rx_conta_pedir_ind (a do sql/139, só o trecho marcado "sql/234"): o cadastro novo acha o
--      lead de antes também pelo telefone (só dígitos). Motivo do defeito: a rx_conta_pedir só olhava o e-mail, e o lead de
--      antes (do chat, da Maria ou com outro e-mail) tinha outro e-mail ou nenhum; a regra de um teste por WhatsApp ignora o
--      lead de propósito, então nada o juntava e nascia outro cadastro. A regra é a da conta igual (rx_cadastro_tel_chave:
--      telefone de dígitos todos iguais não casa), só lead sem aceite e só quando é um lead só (dois leads com o mesmo
--      telefone: não junta, para não misturar pessoas). O e-mail do pedido vira o do lead, como no lead achado pelo e-mail.
-- Quem usa: workflow 04 (Leads, "Excluir a clínica") e workflow 20 (criar a conta, conta_pedir).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) uma clínica, uma linha nos Leads
-- (cópia da versão valendo, do sql/232; o trecho marcado "sql/234")
CREATE OR REPLACE FUNCTION rx_central_leads(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        v_lead text; v_visao text; v_desde int; l record; v_id bigint; v_reg bigint; rg record; v_motivo text; r jsonb;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF rx_central_cfg('tela_leads') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_leads', 'mensagem', 'Esta tela está desligada.'));
  END IF;

  IF p_acao = 'leads' THEN
    -- sql/224 (DEC-407): o funil inteiro, uma etapa por pessoa (rx_leads_funil), com o Em teste e o Contratou.
    v_visao := CASE WHEN d->>'visao' IN ('conversa', 'teste', 'contratou', 'encerrados') THEN d->>'visao' ELSE 'sem_resposta' END;
    -- sql/232 (DEC-422): o "Ver mais": a lista vem de 100 em 100, a partir de "desde" (0 na primeira), e diz se há mais.
    v_desde := CASE WHEN COALESCE(d->>'desde', '') ~ '^\d{1,6}$' THEN (d->>'desde')::int ELSE 0 END;
    -- sql/234 (DEC-425): uma linha por clínica (a ligada a dois leads, um pelo telefone e outro pelo e-mail, vinha duas vezes):
    -- fica a de atividade mais nova, e a contagem e a lista saem da mesma conta.
    WITH x AS MATERIALIZED (SELECT DISTINCT ON (COALESCE(f.cliente_id, f.lead)) f.* FROM rx_leads_funil() f
                             ORDER BY COALESCE(f.cliente_id, f.lead), f.ultimo DESC, f.lead)
    SELECT jsonb_build_object(
      'visao', v_visao,
      'desde', v_desde,
      'mais', (SELECT count(*) FROM x WHERE x.etapa = CASE v_visao WHEN 'encerrados' THEN 'encerrado' ELSE v_visao END) > v_desde + 100,
      'contagem', jsonb_build_object(
        'sem_resposta', (SELECT count(*) FROM x WHERE x.etapa = 'sem_resposta'),
        'sem_resposta_24h', (SELECT count(*) FROM x WHERE x.etapa = 'sem_resposta' AND x.ultimo < now() - interval '24 hours'),
        'conversa', (SELECT count(*) FROM x WHERE x.etapa = 'conversa'),
        'teste', (SELECT count(*) FROM x WHERE x.etapa = 'teste'),
        'contratou', (SELECT count(*) FROM x WHERE x.etapa = 'contratou'),
        'encerrados', (SELECT count(*) FROM x WHERE x.etapa = 'encerrado')),
      'leads', COALESCE((SELECT jsonb_agg(rx_lead_item(to_jsonb(y)) || jsonb_build_object('etapa', y.etapa, 'situacao', y.situacao) ORDER BY y.ord)
                           FROM (SELECT z.*, row_number() OVER (ORDER BY CASE WHEN v_visao = 'sem_resposta' THEN z.ultimo END ASC, z.ultimo DESC, z.lead) AS ord FROM (SELECT * FROM x z WHERE z.etapa = CASE v_visao WHEN 'encerrados' THEN 'encerrado' ELSE v_visao END
                                  -- sql/232: a mesma ordem de antes, com o lead no fim para o "Ver mais" não repetir nem pular ninguém.
                                  ORDER BY CASE WHEN v_visao = 'sem_resposta' THEN z.ultimo END ASC, z.ultimo DESC, z.lead
                                  OFFSET v_desde LIMIT 100) z) y), '[]'))
      INTO r;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  IF p_acao = 'lead' THEN
    v_lead := rx_lead_resolver(btrim(COALESCE(d->>'id', '')));
    SELECT * INTO l FROM rx_leads() x WHERE x.lead = v_lead;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead não existe mais (os dados saem no prazo da Política).'));
    END IF;
    r := rx_lead_item(to_jsonb(l))
      -- sql/224 (DEC-407): a etapa no funil e a situação da clínica (nulas no lead que saiu do funil: a clínica não conta).
      || COALESCE((SELECT jsonb_build_object('etapa', f.etapa, 'situacao', f.situacao) FROM rx_leads_funil() f WHERE f.lead = v_lead), '{}')
      || jsonb_build_object(
      'fontes_detalhe', (SELECT COALESCE(jsonb_agg(jsonb_build_object('fonte', f.fonte, 'ref', f.ref, 'criado_em', f.criado_em, 'nome', f.nome,
                                 'clinica', f.clinica, 'telefone', f.telefone, 'email', f.email, 'origem', f.origem, 'aceite_whatsapp', f.aceite_whatsapp,
                                 'detalhe', f.detalhe
                                 -- a conversa do teste só aqui, no lead aberto (pesada para a lista).
                                 || CASE WHEN f.fonte = 'teste' THEN jsonb_build_object('conversa', (SELECT m.historico FROM mini_teste m WHERE m.id::text = f.ref)) ELSE '{}' END)
                                 ORDER BY f.criado_em DESC), '[]') FROM rx_leads_fontes() f WHERE f.lead = v_lead),
      -- A linha do tempo: o que a pessoa fez, o que a Maria recebeu e as marcas do Jean (as desfeitas não aparecem).
      'linha', (SELECT COALESCE(jsonb_agg(t.x ORDER BY t.quando DESC), '[]') FROM (
          SELECT f.criado_em AS quando, jsonb_build_object('quando', f.criado_em, 'tipo', f.fonte) AS x FROM rx_leads_fontes() f WHERE f.lead = v_lead
          UNION ALL
          SELECT s.criado_em, jsonb_build_object('quando', s.criado_em, 'tipo', 'maria_avisada') FROM rx_leads_fontes() f
            JOIN maria_saida s ON s.tipo = f.maria_tipo AND s.ref_externa = f.ref WHERE f.lead = v_lead
          UNION ALL
          SELECT s.fim_em, jsonb_build_object('quando', s.fim_em, 'tipo', CASE WHEN s.estado = 'entregue' THEN 'maria_recebeu' ELSE 'maria_nao_recebeu' END,
                                              'codigo', s.ultimo_codigo) FROM rx_leads_fontes() f
            JOIN maria_saida s ON s.tipo = f.maria_tipo AND s.ref_externa = f.ref WHERE f.lead = v_lead AND s.fim_em IS NOT NULL
          UNION ALL
          SELECT m.criado_em, jsonb_build_object('quando', m.criado_em, 'tipo', 'marca_' || m.estado, 'motivo', m.motivo, 'por', m.por)
            FROM leads_marcas m WHERE m.fontes && l.refs AND m.desfeito_em IS NULL
             AND NOT (m.por = 'maria' AND m.motivo IS DISTINCT FROM 'parou')
          UNION ALL
          -- sql/182 (DEC-341): o que a Maria fez com o lead (a situação e a hora em que aconteceu, sem o texto da conversa).
          SELECT e.quando, jsonb_build_object('quando', e.quando, 'tipo', 'maria_' || e.situacao) FROM rx_lead_maria_eventos(l.refs) e) t));
    PERFORM rx_central_registrar('viu_lead', jsonb_build_object('lead', left(v_lead, 8)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  IF p_acao IN ('lead_marcar', 'lead_encerrar') THEN
    v_lead := rx_lead_resolver(btrim(COALESCE(d->>'id', '')));
    SELECT * INTO l FROM rx_leads() x WHERE x.lead = v_lead;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead não existe mais.'));
    END IF;
    IF l.motivo = 'cliente' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead já é cliente: o que fazer fica na ficha da clínica.'));
    END IF;
    IF p_acao = 'lead_encerrar' THEN
      v_motivo := d->>'motivo';
      IF v_motivo IS NULL OR v_motivo NOT IN ('nao_quis', 'parou', 'sem_retorno') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o motivo.'));
      END IF;
    END IF;
    INSERT INTO leads_marcas (lead, estado, motivo, por, fontes) VALUES (v_lead, CASE WHEN p_acao = 'lead_marcar' THEN 'conversa' ELSE 'encerrado' END, v_motivo, 'jean', l.refs)
      RETURNING id INTO v_id;
    v_reg := rx_central_registrar(CASE WHEN p_acao = 'lead_marcar' THEN 'lead_marcado' ELSE 'lead_encerrado' END,
                                  jsonb_build_object('marca_id', v_id, 'lead', left(v_lead, 8), 'motivo', v_motivo), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_reg, 'pode_desfazer', true,
      'mensagem', CASE WHEN p_acao = 'lead_marcar' THEN 'Marcado como em conversa.' ELSE 'Lead encerrado.' END));
  END IF;

  -- O "Desfazer" da mensagem rápida (a ação geral desfazer, que o 04 manda para cá quando o registro é de um lead).
  IF p_acao = 'desfazer' THEN
    SELECT * INTO rg FROM central_registro WHERE id = NULLIF(d->>'registro_id', '')::bigint AND evento IN ('lead_marcado', 'lead_encerrado');
    IF NOT FOUND OR rg.desfeito_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não há o que desfazer.'));
    END IF;
    UPDATE leads_marcas SET desfeito_em = now() WHERE id = (rg.detalhe->>'marca_id')::bigint AND desfeito_em IS NULL;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    PERFORM rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Desfeito.'));
  END IF;

  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'aviso_equipe', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
COMMENT ON FUNCTION rx_central_leads(text, text, jsonb, text, text) IS 'A seção Leads da Central (sql/124, DEC-264): leads (a lista de uma etapa do funil, de 100 em 100 com o "Ver mais" desde o sql/232, DEC-422, uma linha por clínica e a contagem pela mesma conta desde o sql/234, DEC-425, e as etapas Em teste e Contratou desde o sql/224, DEC-407), lead (um lead, com as fontes e a linha do tempo, com o que a Maria fez desde o sql/182), lead_marcar ("Já respondi", sem confirmação), lead_encerrar (com o motivo) e o desfazer das duas. O workflow 04 manda para cá.';

-- ============================================================ 2) a clínica interna nunca é a conta igual
-- (a do sql/213, com o trecho marcado "sql/234")
CREATE OR REPLACE FUNCTION rx_cadastro_conta_igual(p cadastro) RETURNS cadastro LANGUAGE sql STABLE AS $$
  SELECT x.* FROM cadastro x
   WHERE x.cliente_id <> p.cliente_id
     AND btrim(COALESCE(x.status, '')) NOT IN ('', 'Lead sem aceite', 'Excluir agora', 'Dados apagados', 'Cancelado')
     -- sql/234 (DEC-425): a clínica interna (a CLI-000) nunca é a conta igual.
     AND btrim(COALESCE(x.interna, '')) <> 'SIM' AND x.cliente_id <> 'CLI-000'
     AND (   (rx_cadastro_tel_chave(p.telefone) IS NOT NULL AND rx_cadastro_tel_chave(p.telefone) IN (rx_cadastro_tel_chave(x.telefone), rx_cadastro_tel_chave(x.numero_whatsapp)))
          OR (rx_cadastro_tel_chave(p.numero_whatsapp) IS NOT NULL AND rx_cadastro_tel_chave(p.numero_whatsapp) IN (rx_cadastro_tel_chave(x.telefone), rx_cadastro_tel_chave(x.numero_whatsapp)))
          OR (btrim(COALESCE(p.email, '')) <> '' AND (lower(btrim(p.email)) = lower(btrim(COALESCE(x.email, '')))
                OR EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.cliente_id = x.cliente_id AND u.papel = 'dono' AND u.email = lower(btrim(p.email))))))
   ORDER BY x.row_number LIMIT 1;
$$;
COMMENT ON FUNCTION rx_cadastro_conta_igual(cadastro) IS 'A conta da mesma clínica de um lead (sql/212 e sql/213, DEC-396): outro cadastro que passou do lead e não saiu (fora "Excluir agora", "Dados apagados" e "Cancelado"), com o mesmo telefone ou WhatsApp da clínica (rx_cadastro_tel_chave: sem o telefone de dígitos todos iguais) ou o mesmo e-mail (do cadastro ou de entrada do dono). O nome do representante não casa sozinho (sql/213). A clínica interna nunca é a conta igual (sql/234, DEC-425). Nula se não houver. Quem usa: rx_central_clinicas (cliente_excluir).';

-- ============================================================ 3) o lead de antes, pelo telefone
CREATE OR REPLACE FUNCTION rx_lead_do_telefone(p_tel text) RETURNS cadastro LANGUAGE sql STABLE AS $$
  WITH l AS (
    SELECT x.* FROM cadastro x
     WHERE rx_cadastro_tel_chave(p_tel) IS NOT NULL
       AND btrim(COALESCE(x.status, '')) = 'Lead sem aceite' AND btrim(COALESCE(x.data_aceite, '')) = ''
       AND btrim(COALESCE(x.interna, '')) <> 'SIM' AND x.cliente_id <> 'CLI-000'
       AND rx_cadastro_tel_chave(p_tel) IN (rx_cadastro_tel_chave(x.telefone), rx_cadastro_tel_chave(x.numero_whatsapp))
  )
  SELECT l.* FROM l WHERE (SELECT count(*) FROM l) = 1
$$;
COMMENT ON FUNCTION rx_lead_do_telefone(text) IS 'O lead sem aceite de um telefone (sql/234, DEC-425): o cadastro "Lead sem aceite" com o mesmo telefone ou WhatsApp (rx_cadastro_tel_chave: sem o telefone de dígitos todos iguais), fora a clínica interna; nulo se não houver ou se houver mais de um. Quem usa: rx_conta_pedir_ind (criar a conta).';

-- rx_conta_pedir_ind copiada do sql/139 (a rx_conta_pedir do sql/149 chama esta). Mudança (sql/234, DEC-425): o lead pelo telefone.
CREATE OR REPLACE FUNCTION rx_conta_pedir_ind(p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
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
  -- sql/234 (DEC-425): sem cadastro com este e-mail, o lead de antes pelo telefone (só dígitos; o telefone genérico não casa,
  -- e só vale se for um lead sem aceite, um só: a mesma regra da conta igual, rx_cadastro_tel_chave).
  IF c.cliente_id IS NULL THEN SELECT * INTO c FROM rx_lead_do_telefone(v_tel); END IF;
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
COMMENT ON FUNCTION rx_conta_pedir_ind(jsonb, text, text) IS 'O criar a conta, passo 1, do sql/139 (com outro nome desde o sql/149): a rx_conta_pedir parte dele. Desde o sql/234 (DEC-425) acha o lead de antes também pelo telefone (rx_lead_do_telefone), quando nenhum cadastro tem o e-mail do pedido.';
