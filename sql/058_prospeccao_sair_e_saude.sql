-- RXSync: prospecção · o SAIR que sempre vale, um envio por vez, a IA e a classificação sem dado do contato, e só saúde
--   (#157, #162, #149; DEC-132 e DEC-133; pacote 4a do PR 1 de 22/10/2026).
-- O que é:
--   1) rx_prosp_quer_sair (nova regra, M-02 e M-04): palavra solta (SAIR, PARE, PARAR, STOP, REMOVER, DESCADASTRAR) só vale
--      como mensagem curta; as frases comuns de saída ("não quero mais receber", "não me mande mais", "me tira da lista",
--      "para de me mandar", "remove meu número"…) valem em qualquer lugar. "Não quero perder mais pacientes" não é SAIR.
--      É a mesma regra do "parar" das clínicas (11, 14 e retomada do 10, DEC-123), com as frases da prospecção a mais;
--   2) rx_prosp_recebida (cópia do sql/034): M-02, sem IA (desligada, conversa com o Jean, recusou, limite) o Jean é avisado
--      de TODA mensagem nova (antes, só da primeira); M-03, o SAIR de um número sem lead (apagado pelo prazo) que já
--      recebeu mensagem (`prosp_abordados`) grava o "não contatar", sem guardar a mensagem; M-06, só quem continua na
--      conversa tem o prazo esticado para 180 dias (quem saiu ou cadastrou fica com os 30 dias);
--   3) rx_prosp_ia_resultado (cópia do sql/041), M-01: se o contato saiu, recusou, cadastrou ou o Jean assumiu enquanto a
--      OpenAI respondia, a resposta não sai (só o consumo de tokens fica, numa linha interna, sem texto);
--   4) rx_prosp_lote (cópia do sql/036) e rx_prosp_envio_resultado (cópia do sql/032), M-08: o lote pula o lead que tem
--      mensagem pendente ou de envio incerto; envio sem resposta da Evolution (tempo esgotado) ou que o 51 não devolveu em
--      15 minutos vira "incerto": não se repete sozinho, e o Jean é avisado para conferir no celular do número;
--   5) rx_prosp_classificar_pendentes (cópia do sql/032), M-05 e N-10: a conversa vai à OpenAI pela
--      rx_prosp_texto_sem_dados (sem telefone, e-mail, link com o código, código e nome do negócio);
--      rx_prosp_classificacao_gravar (cópia do sql/032), M-10: resposta vazia ou sem etapa válida não grava classificação;
--      tenta de novo na rodada seguinte e, na 3ª falha, desiste sem inventar nada (contagem em estado_workflows);
--   6) rx_prosp_tokens_resultado (cópia do sql/031), M-09: o teste do token só grava "recusado" com 401 ou 403; falha
--      passageira (tempo esgotado, 5xx) deixa para a rodada seguinte;
--   7) rx_prosp_regras_fixas (cópia do sql/049), M-07: o prompt cita a permanência de 12 meses do anual;
--   8) só saúde (#149, DEC-133): rx_prosp_prompt_montado (cópia do sql/041) fala de clínicas, consultórios e profissionais
--      de saúde; rx_prosp_fora_da_saude (nova, lista fixa: salão, barbearia, cabeleireiro, manicure, estúdio de beleza,
--      tatuagem…) exclui na busca (rx_prosp_busca_gravar, cópia do sql/036) e de novo no lote;
--   9) rx_prosp_limpar (cópia do sql/036), S-06 (#158): o resumo de "quem já recebeu" sai com 13 meses, como diz a
--      Política (antes, 400 dias).
-- Quem usa: workflows 50 (busca), 51 (lote e resultado), 52 (recebida, IA), 53 (classificação, limpeza) e 54 (token).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE FUNCTION; não muda dado.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão; só os trechos marcados "sql/058" mudam):
--   rx_prosp_recebida (sql/034), rx_prosp_ia_resultado (sql/041), rx_prosp_lote, rx_prosp_busca_gravar, rx_prosp_limpar,
--   rx_prosp_contato_situacao e rx_prosp_publico_numeros (sql/036), rx_prosp_envio_resultado, rx_prosp_classificar_pendentes e rx_prosp_classificacao_gravar (sql/032),
--   rx_prosp_tokens_resultado (sql/031), rx_prosp_regras_fixas (sql/049), rx_prosp_prompt_montado (sql/041).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) o SAIR (M-02, M-04)

-- Pedido para não receber mais (DEC-073, DEC-132). Palavra solta só como mensagem curta (até "eu quero sair, por favor");
-- frase de saída em qualquer lugar. As palavras próprias da campanha (ia.palavras_saida) continuam valendo em qualquer
-- lugar, como antes; as da lista fixa (rx_prosp_travas) seguem esta regra.
CREATE OR REPLACE FUNCTION rx_prosp_quer_sair(p_texto text, p_palavras jsonb) RETURNS boolean LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE t text := btrim(regexp_replace(regexp_replace(rx_texto_busca(COALESCE(p_texto, '')), '[^a-z0-9 ]', ' ', 'g'), '\s+', ' ', 'g'));
BEGIN
  IF t = '' THEN RETURN false; END IF;
  -- Palavra solta, mensagem curta (a mesma regra do 11, do 14 e da retomada do 10, DEC-123).
  IF t ~ '^(eu )?(quero )?(sair|parar|pare|stop|descadastrar|remover|chega)( (por favor|pf|pfv|obrigad[oa]))?$' THEN RETURN true; END IF;
  -- "Não quero" sozinho (da lista fixa) também; no meio da frase ("não quero perder pacientes") não.
  IF t ~ '^(nao|nao nao) (quero|obrigad[oa])( (obrigad[oa]|por favor|pf))?$' THEN RETURN true; END IF;
  -- Frase de saída em qualquer lugar da mensagem.
  IF t ~ '(nao (quero|queremos|desejo) (mais )?(receber|ser contatad|que (me )?(mande|mandem|envie|enviem|chame|chamem|procure|procurem))|nao quero mais (esses |estes |essas |estas |suas |tuas )?(avisos|mensagens|msg|contato)|(pare|parem|para|parar) de (me )?(mandar|enviar|escrever|chamar|procurar)|nao (me )?(mande|mandem|envie|enviem|escreva|escrevam|chame|chamem|procure|procurem) mais|descadastr|(me )?(tire|tirem|tira|tirar|remova|removam|remove|remover|apague|apaguem|apagar|exclua|excluam|excluir) (o )?(meu )?(numero|contato|telefone|whats|whatsapp)|(me )?(tire|tirem|tira|tirar|remova|removam|remove|remover) (meu numero |meu contato )?(da|dessa|desta|de sua|da sua) lista(?! de espera)|nao entre(m)? mais em contato)' THEN
    RETURN true;
  END IF;
  -- Palavras próprias da campanha (fora da lista fixa): em qualquer lugar, como antes.
  RETURN EXISTS (SELECT 1 FROM jsonb_array_elements_text(COALESCE(p_palavras, '[]')) w
                  WHERE btrim(w) <> '' AND NOT (rx_texto_busca(w) IN (SELECT rx_texto_busca(f) FROM jsonb_array_elements_text(rx_prosp_travas()->'palavras_saida_fixas') f))
                    AND (' ' || t || ' ') LIKE ('% ' || rx_texto_busca(w) || ' %'));
END $$;

-- ============================================================ 2) mensagem recebida (M-02, M-03, M-06)

-- rx_prosp_recebida copiada do sql/034. Mudanças (sql/058): os trechos marcados.
CREATE OR REPLACE FUNCTION rx_prosp_recebida(p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  n prosp_numeros; s prosp_numeros_segredos; l prosp_leads; v_jid text; v_tel text; v_texto text; v_tipo text; camp jsonb; an jsonb; v_msg bigint;
  v_estado text; agora timestamptz := rx_prosp_agora(); v_env jsonb;
BEGIN
  SELECT * INTO n FROM prosp_numeros WHERE instancia = lower(btrim(COALESCE(p->>'instancia', ''))) AND instancia ~ '^prospec-[a-z0-9-]{2,30}$';
  IF n.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'motivo', 'instancia'); END IF;
  SELECT * INTO s FROM prosp_numeros_segredos WHERE numero_id = n.id;
  IF COALESCE(s.webhook_segredo_hash, '') = '' OR rx_central_sha(COALESCE(p->>'segredo', '')) <> s.webhook_segredo_hash THEN
    RETURN jsonb_build_object('ok', false, 'motivo', 'segredo');
  END IF;

  -- Conexão: a mesma regra da vigia do 54 (queda pausa os conjuntos do número e avisa). 403 = número bloqueado.
  IF p->>'evento' = 'connection.update' THEN
    v_estado := lower(COALESCE(p->>'estado', ''));
    PERFORM rx_prosp_numero_mudar(n.id, CASE WHEN v_estado = 'close' AND p->>'codigo' = '403' THEN 'banido' ELSE rx_prosp_situacao_de(v_estado, n.situacao) END, v_estado);
    RETURN jsonb_build_object('ok', true);
  END IF;

  -- Entrega e leitura das nossas mensagens (E).
  IF p->>'evento' = 'messages.update' THEN
    UPDATE prosp_mensagens SET entregue_em = COALESCE(entregue_em, agora),
      lida_em = CASE WHEN upper(COALESCE(p->>'status', '')) IN ('READ', 'PLAYED') THEN COALESCE(lida_em, agora) ELSE lida_em END
    WHERE evolution_id = COALESCE(p->>'id', '') AND evolution_id <> '' AND numero_id = n.id AND direcao = 'saiu'
      AND upper(COALESCE(p->>'status', '')) IN ('DELIVERY_ACK', 'READ', 'PLAYED')
    RETURNING lead_id INTO v_tel;
    IF v_tel IS NOT NULL THEN
      UPDATE prosp_leads SET entregue_em = COALESCE(entregue_em, agora),
        lida_em = CASE WHEN upper(p->>'status') IN ('READ', 'PLAYED') THEN COALESCE(lida_em, agora) ELSE lida_em END WHERE id = v_tel;
    END IF;
    RETURN jsonb_build_object('ok', true);
  END IF;
  IF p->>'evento' <> 'messages.upsert' THEN RETURN jsonb_build_object('ok', true, 'ignorado', 'evento'); END IF;

  -- Mensagem: só conversa individual (grupos, status e canais ficam de fora). O jid "@lid" vem com o número no jid_alt.
  v_jid := CASE WHEN COALESCE(p->>'jid', '') ~ '@s\.whatsapp\.net$' THEN p->>'jid' WHEN COALESCE(p->>'jid_alt', '') ~ '@s\.whatsapp\.net$' THEN p->>'jid_alt' ELSE '' END;
  IF v_jid = '' THEN RETURN jsonb_build_object('ok', true, 'ignorado', 'nao_individual'); END IF;
  -- Eco das nossas mensagens (o 51 e o 52 já gravaram).
  IF COALESCE(p->>'id', '') <> '' AND EXISTS (SELECT 1 FROM prosp_mensagens WHERE evolution_id = p->>'id' AND numero_id = n.id) THEN
    RETURN jsonb_build_object('ok', true, 'ignorado', 'repetida');
  END IF;
  -- Casa pelo jid exato; senão, pelo número completo (com o 9) dentro deste número de prospecção (DEC-074).
  SELECT * INTO l FROM prosp_leads WHERE numero_id = n.id AND jid = v_jid ORDER BY enviada_em DESC NULLS LAST LIMIT 1 FOR UPDATE;
  IF l.id IS NULL THEN
    v_tel := rx_prosp_tel_do_jid(v_jid);
    SELECT * INTO l FROM prosp_leads WHERE numero_id = n.id AND telefone = v_tel AND v_tel <> '' AND enviada_em IS NOT NULL ORDER BY enviada_em DESC LIMIT 1 FOR UPDATE;
  END IF;
  -- sql/058 (M-03): número sem lead (apagado pelo prazo) que já recebeu mensagem nossa e pede para sair: grava o "não
  -- contatar" (só o resumo do número), sem guardar a mensagem. Sem resposta (não há lead para mandar a confirmação).
  IF l.id IS NULL THEN
    v_tel := rx_prosp_tel_do_jid(v_jid);
    IF v_tel <> '' AND COALESCE(p->>'tipo', '') IN ('', 'texto') AND rx_prosp_quer_sair(left(COALESCE(p->>'texto', ''), 2000), rx_prosp_travas()->'palavras_saida_fixas')
       AND EXISTS (SELECT 1 FROM prosp_abordados WHERE resumo = rx_prosp_tel_resumo(v_tel)) THEN
      INSERT INTO prosp_nao_contatar (resumo, origem) VALUES (rx_prosp_tel_resumo(v_tel), 'pediu_na_conversa') ON CONFLICT (resumo) DO NOTHING;
      PERFORM rx_prosp_aviso('🚫 Prospecção: um número que já tinha recebido mensagem (o lead saiu pelo prazo) pediu para sair: não contatar, para sempre.');
      RETURN jsonb_build_object('ok', true, 'ignorado', 'desconhecido', 'nao_contatar', true);
    END IF;
    RETURN jsonb_build_object('ok', true, 'ignorado', 'desconhecido');
  END IF;
  IF l.jid = '' THEN UPDATE prosp_leads SET jid = v_jid WHERE id = l.id; END IF;

  v_tipo := CASE WHEN p->>'tipo' IN ('texto', 'audio', 'imagem', 'documento') THEN p->>'tipo' ELSE 'outro' END;
  v_texto := left(btrim(COALESCE(p->>'texto', '')), 2000);
  IF v_texto = '' THEN v_texto := CASE v_tipo WHEN 'audio' THEN '[áudio]' WHEN 'imagem' THEN '[imagem]' WHEN 'documento' THEN '[documento]' ELSE '[mensagem]' END; END IF;

  -- Mensagem escrita pelo Jean no próprio celular do número: a conversa passa para ele (a IA para).
  IF COALESCE((p->>'de_mim')::boolean, false) THEN
    INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, direcao, autor, dia, hora, nicho, cidade, texto, tipo,
                                 evolution_id, situacao, criada_em)
    VALUES (l.id, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.anuncio_versao, n.id, 'saiu', 'voce', rx_prosp_hoje(),
            extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'), l.nicho, l.cidade, v_texto, v_tipo, left(COALESCE(p->>'id', ''), 120), 'enviada', agora);
    UPDATE prosp_leads SET assumido_em = COALESCE(assumido_em, agora), ultimo_contato_em = agora, ia_pendente_desde = NULL, proximo_envio_em = NULL,
      situacao = CASE WHEN situacao IN ('enviado', 'respondeu', 'positivo') THEN 'com_voce' ELSE situacao END WHERE id = l.id;
    RETURN jsonb_build_object('ok', true, 'gravada', 'voce');
  END IF;

  INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, direcao, autor, dia, hora, nicho, cidade, texto, tipo,
                               evolution_id, situacao, criada_em)
  VALUES (l.id, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.anuncio_versao, n.id, 'entrou', 'lead', rx_prosp_hoje(),
          extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'), l.nicho, l.cidade, v_texto, v_tipo, left(COALESCE(p->>'id', ''), 120), 'recebida', agora)
  RETURNING id INTO v_msg;
  UPDATE prosp_leads SET respondeu_em = COALESCE(respondeu_em, agora), ultimo_contato_em = agora, proximo_envio_em = NULL,
    situacao = CASE WHEN situacao = 'enviado' THEN 'respondeu' ELSE situacao END,
    -- sql/058 (M-06): só quem continua na conversa ganha os 180 dias; quem saiu ou cadastrou fica com os 30 dias.
    apagar_em = CASE WHEN situacao IN ('enviado', 'respondeu', 'positivo', 'com_voce', 'recusou')
                     THEN GREATEST(COALESCE(apagar_em, rx_prosp_hoje()), rx_prosp_hoje() + 180) ELSE apagar_em END
  WHERE id = l.id RETURNING * INTO l;
  camp := rx_prosp_config('campanha', l.campanha_id);
  an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);

  -- SAIR: vale em qualquer situação (menos quem já saiu), com ou sem IA. Confirma uma vez, curto.
  IF l.situacao <> 'saiu' AND v_tipo = 'texto' AND rx_prosp_quer_sair(v_texto, (rx_prosp_travas()->'palavras_saida_fixas') || COALESCE(camp #> '{ia,palavras_saida}', '[]')) THEN
    l := rx_prosp_sair(l.id, 'pediu_na_conversa');
    PERFORM rx_prosp_avisar_lead(l, 'saiu', '🚫 Prospecção: pediu para sair (não contatar, para sempre).');
    v_env := rx_prosp_reservar(l, 'sistema', COALESCE(NULLIF(btrim(an->>'texto_confirmacao'), ''), 'Pronto, não vou mais escrever para este número.'), NULL, NULL, NULL);
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead', 'envio', v_env);
  END IF;
  -- Quem já saiu: só grava. Recusou, virou cadastro ou está com o Jean: grava e avisa o Jean de toda mensagem nova
  -- (sql/058, M-02: um pedido de saída escrito de outro jeito chega a ele).
  IF l.situacao = 'saiu' THEN RETURN jsonb_build_object('ok', true, 'gravada', 'lead'); END IF;
  IF l.situacao NOT IN ('respondeu', 'positivo') OR l.assumido_em IS NOT NULL THEN
    PERFORM rx_prosp_avisar_lead(l, '', '💬 Prospecção: mensagem nova numa conversa que está com você (ou encerrada); responda pelo celular do número.');
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead');
  END IF;
  -- Áudio, imagem ou documento: a IA não lê; passa para o Jean.
  IF v_tipo <> 'texto' THEN
    UPDATE prosp_leads SET situacao = 'com_voce', ia_pendente_desde = NULL, pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    -- No Telegram, só o tipo (a legenda de uma foto ou o nome de um documento podem ter nome ou telefone; sql/034).
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: mandou ' || CASE v_tipo WHEN 'audio' THEN 'um áudio' WHEN 'imagem' THEN 'uma imagem' WHEN 'documento' THEN 'um documento' ELSE 'uma mensagem que não é texto' END || '; a conversa passou para você.');
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead');
  END IF;
  -- IA desligada (chave ou campanha): avisa toda mensagem nova (sql/058, M-02; antes, só a primeira) e a conversa fica com o Jean.
  IF rx_central_cfg('prosp_ia') <> 'SIM' OR NOT COALESCE((camp #>> '{ia,ligada}')::boolean, true) THEN
    PERFORM rx_prosp_avisar_lead(l, '', CASE WHEN l.respondeu_em = agora THEN '💬 Prospecção: respondeu' ELSE '💬 Prospecção: mensagem nova' END
                                        || ' (a IA está desligada; responda pelo celular do número).');
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead');
  END IF;
  -- Limite de mensagens da IA: passa para o Jean.
  IF l.ia_mensagens >= LEAST((camp #>> '{ia,max_mensagens}')::int, (rx_prosp_travas()->>'ia_mensagens_max')::int) THEN
    UPDATE prosp_leads SET situacao = 'com_voce', ia_pendente_desde = NULL WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: a IA chegou ao limite de mensagens; a conversa passou para você.');
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead');
  END IF;
  UPDATE prosp_leads SET ia_pendente_desde = COALESCE(ia_pendente_desde, agora) WHERE id = l.id;
  RETURN jsonb_build_object('ok', true, 'gravada', 'lead', 'ia', jsonb_build_object('lead_id', l.id, 'msg_id', v_msg));
END $$;


-- ============================================================ 3) resposta da IA depois do SAIR (M-01)

-- rx_prosp_ia_resultado copiada do sql/041. Mudança (sql/058): o trecho marcado.
CREATE OR REPLACE FUNCTION rx_prosp_ia_resultado(p_lead text, p_prompt bigint, p_resposta jsonb, p_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  l prosp_leads; camp jsonb; an jsonb; v_txt text; v_bruto text; v_in int; v_out int; v_marca text := ''; v_env jsonb; agora timestamptz := rx_prosp_agora();
  lim jsonb;
BEGIN
  SELECT * INTO l FROM prosp_leads WHERE id = p_lead FOR UPDATE;
  IF l.id IS NULL THEN RETURN jsonb_build_object('envio', NULL); END IF;
  camp := rx_prosp_config('campanha', l.campanha_id);
  an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
  v_bruto := btrim(COALESCE(p_resposta #>> '{choices,0,message,content}', ''));
  v_in := (p_resposta #>> '{usage,prompt_tokens}')::int; v_out := (p_resposta #>> '{usage,completion_tokens}')::int;
  IF COALESCE(p_erro, '') <> '' OR v_bruto = '' THEN
    UPDATE prosp_leads SET ia_trabalhando_desde = NULL, ia_falhas = ia_falhas + 1,
      ia_pendente_desde = CASE WHEN ia_falhas + 1 < 3 THEN agora END,
      situacao = CASE WHEN ia_falhas + 1 >= 3 THEN 'com_voce' ELSE situacao END WHERE id = l.id RETURNING * INTO l;
    IF l.situacao = 'com_voce' THEN PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '⚠️ Prospecção: a IA falhou 3 vezes; a conversa passou para você.'); END IF;
    RETURN jsonb_build_object('envio', NULL);
  END IF;
  -- sql/058 (M-01): o contato saiu, recusou ou cadastrou, ou o Jean assumiu, enquanto a OpenAI respondia: a resposta não
  -- sai. Fica só o consumo (linha interna, sem texto e sem lead), para o custo da campanha.
  IF l.situacao NOT IN ('respondeu', 'positivo') OR l.assumido_em IS NOT NULL THEN
    UPDATE prosp_leads SET ia_trabalhando_desde = NULL, ia_pendente_desde = NULL WHERE id = l.id;
    IF v_in IS NOT NULL THEN
      INSERT INTO prosp_mensagens (lead_id, campanha_id, direcao, autor, dia, hora, texto, situacao, erro, tokens_entrada, tokens_saida, criada_em)
      VALUES (NULL, l.campanha_id, 'saiu', 'sistema', rx_prosp_hoje(), extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'),
              NULL, 'interna', 'ia_descartada', v_in, v_out, agora);
    END IF;
    RETURN jsonb_build_object('envio', NULL, 'descartada', l.situacao);
  END IF;
  -- sql/041 (DEC-096): a limpeza (marcas, links de fora, tamanho) é a mesma do "Testar conversa" (rx_prosp_ia_limpar).
  lim := rx_prosp_ia_limpar(v_bruto, camp);
  v_marca := lim->>'marca'; v_txt := lim->>'texto';
  UPDATE prosp_leads SET ia_trabalhando_desde = NULL, ia_falhas = 0, ia_mensagens = ia_mensagens + 1 WHERE id = l.id RETURNING * INTO l;
  IF v_marca = 'SAIR' THEN
    l := rx_prosp_sair(l.id, 'pediu_na_conversa');
    PERFORM rx_prosp_avisar_lead(l, 'saiu', '🚫 Prospecção: pediu para sair (não contatar, para sempre).');
    RETURN jsonb_build_object('marca', v_marca, 'envio', rx_prosp_reservar(l, 'sistema', COALESCE(NULLIF(btrim(an->>'texto_confirmacao'), ''), 'Pronto, não vou mais escrever para este número.'), NULL, NULL, NULL));
  ELSIF v_marca = 'RECUSOU' THEN
    UPDATE prosp_leads SET situacao = 'recusou', recusou_em = COALESCE(recusou_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'recusou', '👋 Prospecção: recusou.');
  ELSIF v_marca = 'HUMANO' THEN
    UPDATE prosp_leads SET situacao = 'com_voce', pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: pediu uma pessoa; a conversa passou para você.');
  ELSIF v_marca = 'FECHOU' THEN
    UPDATE prosp_leads SET situacao = 'positivo', positiva_em = COALESCE(positiva_em, agora), pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'fechou', '🎯 Prospecção: quer contratar (recebeu o link).');
  ELSIF v_marca = 'INTERESSE' AND l.positiva_em IS NULL THEN
    UPDATE prosp_leads SET situacao = 'positivo', positiva_em = agora WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'interessado', '✨ Prospecção: mostrou interesse.');
  END IF;
  -- Chegou ao limite de mensagens da IA: esta é a última; a conversa passa para o Jean.
  IF l.situacao IN ('respondeu', 'positivo') AND l.ia_mensagens >= LEAST((camp #>> '{ia,max_mensagens}')::int, (rx_prosp_travas()->>'ia_mensagens_max')::int) THEN
    UPDATE prosp_leads SET situacao = 'com_voce' WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: a IA chegou ao limite de mensagens; a conversa passou para você.');
  END IF;
  -- Política v10 (seção 3.1): a resposta que diz (ou dá a entender) que é uma pessoa não sai; a conversa passa para o Jean (sql/034).
  IF rx_prosp_diz_ser_pessoa(v_txt) THEN
    UPDATE prosp_leads SET situacao = CASE WHEN situacao IN ('respondeu', 'positivo') THEN 'com_voce' ELSE situacao END, ia_pendente_desde = NULL WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🛑 Prospecção: a resposta da IA dizia ser uma pessoa e não foi enviada; a conversa passou para você.');
    RETURN jsonb_build_object('marca', v_marca, 'envio', NULL, 'barrada', 'diz_ser_pessoa');
  END IF;
  -- sql/041 (DEC-096): resposta com valor em reais fora dos preços oficiais não sai; a conversa passa para o Jean.
  IF rx_prosp_preco_fora(v_txt) THEN
    UPDATE prosp_leads SET situacao = CASE WHEN situacao IN ('respondeu', 'positivo') THEN 'com_voce' ELSE situacao END, ia_pendente_desde = NULL WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🛑 Prospecção: a resposta da IA citava um preço fora dos oficiais e não foi enviada; a conversa passou para você.');
    RETURN jsonb_build_object('marca', v_marca, 'envio', NULL, 'barrada', 'preco');
  END IF;
  v_env := rx_prosp_reservar(l, 'ia', v_txt, p_prompt, v_in, v_out);
  RETURN jsonb_build_object('marca', v_marca, 'envio', v_env);
END $$;


-- ============================================================ 4) um envio por vez (M-08) e só saúde no lote (#149)

-- rx_prosp_lote copiada do sql/036. Mudanças (sql/058): os trechos marcados.
CREATE OR REPLACE FUNCTION rx_prosp_lote() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  t jsonb := rx_prosp_travas(); agora timestamptz := rx_prosp_agora(); v_hoje date := rx_prosp_hoje(); n prosp_numeros; j prosp_conjuntos;
  l prosp_leads; cfg jsonb; camp jsonb; en jsonb; an jsonb; v_token text; v_teto int; v_texto text; v_autor text; v_msg bigint;
  v_anuncio text; v_versao int; out jsonb := '[]'; v_ini timestamptz := (v_hoje::timestamp AT TIME ZONE 'America/Sao_Paulo'); v_excl text; v_pausa int; ct record;
BEGIN
  -- Reserva que o 51 não devolveu em 15 minutos (caiu no meio): sql/058 (M-08), envio incerto. Não se repete sozinho: o
  -- lead para de receber até o Jean conferir no celular do número (Central › Leads), e o Telegram avisa.
  WITH incertas AS (
    UPDATE prosp_mensagens SET situacao = 'falhou', erro = 'incerto: sem resposta do 51'
     WHERE situacao = 'pendente' AND criada_em < agora - interval '15 minutes' RETURNING lead_id)
  UPDATE prosp_leads SET proximo_envio_em = NULL WHERE id IN (SELECT lead_id FROM incertas WHERE lead_id IS NOT NULL);
  IF FOUND THEN
    PERFORM rx_prosp_aviso('⚠️ Prospecção: um envio ficou sem resposta do workflow 51 (pode ter saído). O lead não recebe mais nada sozinho; confira no celular do número e veja na Central › Marketing › Leads.');
  END IF;
  IF NOT rx_prosp_disparo_liberado() THEN RETURN out; END IF;
  FOR n IN SELECT * FROM prosp_numeros WHERE situacao = 'conectado' AND ligado AND token_aceito IS DISTINCT FROM false
             AND instancia ~ '^prospec-[a-z0-9-]{2,30}$' AND (proximo_envio_em IS NULL OR proximo_envio_em <= agora) ORDER BY id FOR UPDATE SKIP LOCKED LOOP
    SELECT token INTO v_token FROM prosp_numeros_segredos WHERE numero_id = n.id;
    CONTINUE WHEN COALESCE(v_token, '') = '';
    -- Tetos do número: o do aquecimento (10, 20, 30, 40) e o próprio, nunca acima de 40 por dia e 10 por hora.
    v_teto := rx_prosp_teto_numero(n);
    CONTINUE WHEN rx_prosp_contam(n.id, NULL, NULL, v_ini) >= v_teto OR rx_prosp_contam(n.id, NULL, NULL, agora - interval '1 hour') >= (t->>'teto_numero_hora')::int;
    <<conjuntos>>
    FOR j IN SELECT cj.* FROM prosp_conjuntos cj JOIN prosp_campanhas ca ON ca.id = cj.campanha_id
              WHERE cj.numero_id = n.id AND cj.situacao = 'ativo' AND ca.situacao = 'ativa'
              ORDER BY rx_prosp_contam(NULL, cj.id, NULL, v_ini), cj.id LOOP
      cfg := rx_prosp_config('conjunto', j.id); camp := rx_prosp_config('campanha', j.campanha_id); en := cfg->'entrega';
      CONTINUE WHEN cfg IS NULL OR camp IS NULL;
      CONTINUE WHEN COALESCE(camp->>'inicio', '') <> '' AND v_hoje < (camp->>'inicio')::date;
      CONTINUE WHEN COALESCE(camp->>'fim', '') <> '' AND v_hoje > (camp->>'fim')::date;
      CONTINUE WHEN NOT rx_prosp_na_janela(en, agora);
      CONTINUE WHEN rx_prosp_contam(NULL, j.id, NULL, v_ini) >= LEAST(COALESCE(j.teto_reduzido, (en->>'teto_dia')::int), (en->>'teto_dia')::int);
      CONTINUE WHEN rx_prosp_contam(NULL, NULL, j.campanha_id, v_ini) >= (camp->>'orcamento_msgs_dia')::int;
      CONTINUE WHEN (camp->>'limite_total')::int > 0 AND rx_prosp_contam(NULL, NULL, j.campanha_id, NULL) >= (camp->>'limite_total')::int;
      v_texto := NULL;
      -- 1) Follow-up vencido (mesmo número, mesmo anúncio e versão; o anúncio continua ativo).
      FOR l IN SELECT x.* FROM prosp_leads x JOIN prosp_anuncios a ON a.id = x.anuncio_id AND a.situacao = 'ativo'
                WHERE x.conjunto_id = j.id AND x.numero_id = n.id AND x.situacao = 'enviado' AND x.mensagens_enviadas >= 1
                  AND x.proximo_envio_em <= agora
                  -- sql/058 (M-08): nunca com mensagem pendente ou de envio incerto
                  AND NOT EXISTS (SELECT 1 FROM prosp_mensagens pm WHERE pm.lead_id = x.id AND pm.direcao = 'saiu'
                                   AND (pm.situacao = 'pendente' OR pm.erro LIKE 'incerto%'))
                  ORDER BY x.proximo_envio_em LIMIT 3 FOR UPDATE OF x SKIP LOCKED LOOP
        v_excl := rx_prosp_tel_excluido(l.telefone);
        IF v_excl IS NOT NULL THEN UPDATE prosp_leads SET proximo_envio_em = NULL, motivo = v_excl WHERE id = l.id; CONTINUE; END IF;
        an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
        IF an->'followups'->(l.mensagens_enviadas - 1) IS NULL OR l.mensagens_enviadas >= LEAST((cfg #>> '{frequencia,max_mensagens}')::int, (t->>'frequencia_max')::int) THEN
          UPDATE prosp_leads SET proximo_envio_em = NULL WHERE id = l.id; CONTINUE;
        END IF;
        v_texto := rx_prosp_preencher(an->'followups'->(l.mensagens_enviadas - 1)->>'texto', l, camp->>'marca');
        v_autor := 'followup'; v_anuncio := l.anuncio_id; v_versao := l.anuncio_versao;
        EXIT;
      END LOOP;
      -- 2) Lead novo da fila (pontuação ou sorteio), conferido de novo contra o "não contatar", clientes e outra campanha.
      IF v_texto IS NULL THEN
        FOR l IN SELECT x.* FROM prosp_leads x WHERE x.conjunto_id = j.id AND x.situacao = 'na_fila' AND (x.proximo_envio_em IS NULL OR x.proximo_envio_em <= agora)
                    AND NOT EXISTS (SELECT 1 FROM prosp_mensagens pm WHERE pm.lead_id = x.id AND pm.direcao = 'saiu'
                                     AND (pm.situacao = 'pendente' OR pm.erro LIKE 'incerto%'))   -- sql/058 (M-08)
                  ORDER BY CASE WHEN en->>'ordem' = 'sorteio' THEN random() * 100 ELSE 100 - x.pontos END, x.criado_em LIMIT 5 FOR UPDATE SKIP LOCKED LOOP
          v_excl := rx_prosp_tel_excluido(l.telefone);
          IF v_excl IS NULL AND rx_prosp_fora_da_saude(l.nome, l.categoria) THEN v_excl := 'fora_da_saude'; END IF;   -- sql/058 (#149)
          IF v_excl IS NULL AND EXISTS (SELECT 1 FROM prosp_abordados WHERE resumo = rx_prosp_tel_resumo(l.telefone) AND campanha_id <> l.campanha_id
                                         AND ultima > v_hoje - (cfg #>> '{exclusoes,outra_campanha_dias}')::int) THEN v_excl := 'abordado'; END IF;
          IF v_excl IS NOT NULL THEN UPDATE prosp_leads SET situacao = 'descartado', motivo = v_excl WHERE id = l.id; CONTINUE; END IF;
          v_anuncio := rx_prosp_sortear_anuncio(j.id);
          IF v_anuncio IS NULL THEN EXIT; END IF;   -- conjunto sem anúncio ativo: passa para o próximo conjunto
          SELECT versao INTO v_versao FROM prosp_anuncios WHERE id = v_anuncio;
          an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = v_anuncio AND versao = v_versao);
          UPDATE prosp_leads SET anuncio_id = v_anuncio, anuncio_versao = v_versao, numero_id = n.id WHERE id = l.id RETURNING * INTO l;
          v_texto := rx_prosp_preencher(an->>'abordagem', l, camp->>'marca'); v_autor := 'disparo';
          EXIT;
        END LOOP;
      END IF;
      -- 3) sql/036 (DEC-088): um contato disponível dos públicos do conjunto (pontuação ou sorteio). Tudo é conferido de
      --    novo aqui: público ativo e do fuso da entrega, prazo do contato, "não contatar", clientes, demonstração e mini
      --    teste, órgãos públicos e os dias do conjunto desde a última abordagem. O lead nasce agora; o telefone é único,
      --    então se outro conjunto pegou o mesmo contato, este pula (o mesmo contato nunca fica em dois conjuntos).
      IF v_texto IS NULL THEN
        v_anuncio := rx_prosp_sortear_anuncio(j.id);
        IF v_anuncio IS NOT NULL THEN
          FOR ct IN SELECT c.*, pc.publico_id, pc.busca_id FROM prosp_publico_contatos pc
                      JOIN prosp_contatos c ON c.id = pc.contato_id
                      JOIN prosp_publicos p ON p.id = pc.publico_id AND p.situacao = 'ativo'
                     WHERE pc.selecionado AND pc.publico_id IN (SELECT jsonb_array_elements_text(COALESCE(cfg->'publicos', '[]')))
                       AND rx_prosp_fuso_grupo(rx_prosp_config('publico', p.id)->>'fuso') = rx_prosp_fuso_grupo(en->>'fuso')
                       AND c.apagar_em > v_hoje
                       AND NOT EXISTS (SELECT 1 FROM prosp_leads x WHERE x.telefone = c.telefone OR (c.place_id IS NOT NULL AND x.place_id = c.place_id))
                       AND NOT EXISTS (SELECT 1 FROM prosp_abordados a WHERE a.resumo = rx_prosp_tel_resumo(c.telefone)
                                        AND a.ultima > v_hoje - GREATEST((cfg #>> '{exclusoes,outra_campanha_dias}')::int, (t->>'outra_campanha_dias_min')::int))
                     ORDER BY CASE WHEN en->>'ordem' = 'sorteio' THEN random() * 100 ELSE 100 - c.pontos END, c.encontrado_em
                     LIMIT 5 FOR UPDATE OF pc SKIP LOCKED LOOP
            v_excl := rx_prosp_tel_excluido(ct.telefone);
            IF v_excl IS NULL AND rx_prosp_orgao_publico(ct.nome, ct.categoria) THEN v_excl := 'orgao_publico'; END IF;
            IF v_excl IS NULL AND rx_prosp_fora_da_saude(ct.nome, ct.categoria) THEN v_excl := 'fora_da_saude'; END IF;   -- sql/058 (#149)
            IF v_excl IS NOT NULL THEN   -- bloqueado para sempre: sai da seleção deste público (aparece como bloqueado)
              UPDATE prosp_publico_contatos SET selecionado = false, mudou_em = agora WHERE publico_id = ct.publico_id AND contato_id = ct.id;
              CONTINUE;
            END IF;
            SELECT versao INTO v_versao FROM prosp_anuncios WHERE id = v_anuncio;
            INSERT INTO prosp_leads (id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, busca_id, publico_id, place_id, nome, telefone,
                                     cidade, bairro, nicho, nota, avaliacoes, categoria, pontos, situacao, numero_revisar, origem_telefone, criado_em, apagar_em)
            VALUES (rx_prosp_codigo_lead(), j.campanha_id, j.id, v_anuncio, v_versao, n.id, ct.busca_id, ct.publico_id, ct.place_id, ct.nome, ct.telefone,
                    ct.cidade, ct.bairro, ct.nicho, ct.nota, ct.avaliacoes, ct.categoria, ct.pontos, 'na_fila', ct.numero_revisar, ct.origem_telefone, agora, ct.apagar_em)
            ON CONFLICT DO NOTHING RETURNING * INTO l;
            CONTINUE WHEN l.id IS NULL;
            an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = v_anuncio AND versao = v_versao);
            v_texto := rx_prosp_preencher(an->>'abordagem', l, camp->>'marca'); v_autor := 'disparo';
            EXIT;
          END LOOP;
        END IF;
      END IF;
      CONTINUE WHEN v_texto IS NULL OR v_texto = '';
      v_texto := left(v_texto || E'\n\n' || btrim(an->>'texto_saida'), (t->>'mensagem_max')::int + 200);
      INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, direcao, autor, dia, hora, nicho, cidade,
                                   texto, situacao, criada_em)
      VALUES (l.id, l.campanha_id, l.conjunto_id, v_anuncio, v_versao, n.id, 'saiu', v_autor, v_hoje, extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'),
              l.nicho, l.cidade, v_texto, 'pendente', agora)
      RETURNING id INTO v_msg;
      -- Pausa: dentro do lote, 20 a 40 segundos; no fim do lote, a pausa sorteada do conjunto (nunca menos que a trava).
      IF j.rodada_enviadas + 1 < (en->>'lote')::int THEN
        UPDATE prosp_conjuntos SET rodada_enviadas = rodada_enviadas + 1 WHERE id = j.id; v_pausa := 20 + floor(random() * 21)::int;
      ELSE
        UPDATE prosp_conjuntos SET rodada_enviadas = 0 WHERE id = j.id;
        v_pausa := GREATEST((t->>'pausa_min_s')::int, (en->>'pausa_min_s')::int + floor(random() * GREATEST(0, (en->>'pausa_max_s')::int - (en->>'pausa_min_s')::int + 1))::int);
      END IF;
      UPDATE prosp_numeros SET proximo_envio_em = agora + make_interval(secs => v_pausa) WHERE id = n.id;
      out := out || jsonb_build_object('msg_id', v_msg, 'instancia', n.instancia, 'token', v_token, 'texto', v_texto,
        'numero', CASE WHEN l.jid <> '' THEN split_part(l.jid, '@', 1) ELSE l.telefone END, 'conferir', l.jid = '');
      EXIT conjuntos;
    END LOOP;
  END LOOP;
  RETURN out;
END $$;


-- rx_prosp_envio_resultado copiada do sql/032. Mudança (sql/058): o trecho marcado.
CREATE OR REPLACE FUNCTION rx_prosp_envio_resultado(p_msg bigint, p_ok boolean, p_evolution_id text, p_jid text, p_erro text, p_status int)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE m prosp_mensagens; l prosp_leads; n prosp_numeros; cfg jsonb; v_m int; v_falhas int; g prosp_regras; agora timestamptz := rx_prosp_agora();
BEGIN
  SELECT * INTO m FROM prosp_mensagens WHERE id = p_msg AND situacao = 'pendente' FOR UPDATE;
  IF m.id IS NULL THEN RETURN jsonb_build_object('ok', false); END IF;
  SELECT * INTO l FROM prosp_leads WHERE id = m.lead_id FOR UPDATE;
  SELECT * INTO n FROM prosp_numeros WHERE id = m.numero_id;
  cfg := rx_prosp_config('conjunto', m.conjunto_id);
  IF COALESCE(p_ok, false) THEN
    UPDATE prosp_mensagens SET situacao = 'enviada', evolution_id = left(COALESCE(p_evolution_id, ''), 120) WHERE id = m.id;
    IF n.token_aceito IS NULL THEN
      UPDATE prosp_numeros SET token_aceito = true, token_testado_em = now() WHERE id = n.id;
      PERFORM rx_prosp_aviso('✅ Prospecção: a Evolution aceitou o token da instância ' || n.instancia || ' no primeiro envio.');
    END IF;
    IF l.id IS NOT NULL AND m.autor IN ('disparo', 'followup') THEN
      v_m := l.mensagens_enviadas + 1;
      UPDATE prosp_leads SET mensagens_enviadas = v_m, situacao = CASE WHEN situacao = 'na_fila' THEN 'enviado' ELSE situacao END,
        enviada_em = COALESCE(enviada_em, agora), ultimo_contato_em = agora, tentativas = 0,
        jid = CASE WHEN jid = '' AND COALESCE(p_jid, '') ~ '^\d{10,15}@s\.whatsapp\.net$' THEN p_jid ELSE jid END,
        apagar_em = GREATEST(COALESCE(apagar_em, rx_prosp_hoje()), rx_prosp_hoje() + 90)
      WHERE id = l.id RETURNING * INTO l;
      UPDATE prosp_leads SET proximo_envio_em = rx_prosp_proximo_followup(l, v_m) WHERE id = l.id;
      INSERT INTO prosp_abordados (resumo, ultima, campanha_id) VALUES (rx_prosp_tel_resumo(l.telefone), rx_prosp_hoje(), l.campanha_id)
      ON CONFLICT (resumo) DO UPDATE SET ultima = EXCLUDED.ultima, campanha_id = EXCLUDED.campanha_id;
    ELSIF l.id IS NOT NULL THEN
      UPDATE prosp_leads SET ultimo_contato_em = agora WHERE id = l.id;
    END IF;
    RETURN jsonb_build_object('ok', true);
  END IF;
  -- sql/058 (M-08): sem resposta da Evolution (tempo esgotado, sem código HTTP) a mensagem pode ter saído. Fica "incerto":
  -- o lead não recebe mais nada sozinho (nem nova tentativa nem follow-up) até o Jean conferir, e o Telegram avisa.
  IF COALESCE(p_status, 0) = 0 AND COALESCE(p_erro, '') <> 'sem_whatsapp' AND m.autor IN ('disparo', 'followup') THEN
    UPDATE prosp_mensagens SET situacao = 'falhou', erro = 'incerto: sem resposta da Evolution' WHERE id = m.id;
    IF l.id IS NOT NULL THEN
      UPDATE prosp_leads SET proximo_envio_em = NULL WHERE id = l.id;
      -- Pode ter chegado: conta como "já recebeu" (60 dias entre campanhas e o SAIR depois do prazo valem).
      INSERT INTO prosp_abordados (resumo, ultima, campanha_id) VALUES (rx_prosp_tel_resumo(l.telefone), rx_prosp_hoje(), l.campanha_id)
      ON CONFLICT (resumo) DO UPDATE SET ultima = EXCLUDED.ultima, campanha_id = EXCLUDED.campanha_id;
    END IF;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: a Evolution não respondeu a um envio (pode ter saído). O lead ' || COALESCE(l.id, '?')
                           || ' não recebe mais nada sozinho; confira no celular do número e veja na Central › Marketing › Leads.');
    RETURN jsonb_build_object('ok', false, 'incerto', true);
  END IF;
  UPDATE prosp_mensagens SET situacao = 'falhou', erro = left(COALESCE(NULLIF(p_erro, ''), 'falhou'), 80) WHERE id = m.id;
  IF p_status IN (401, 403) THEN
    -- Token da instância recusado: o número para de enviar e o Jean decide (a alternativa da DEC-071: o 54 envia).
    UPDATE prosp_numeros SET token_aceito = false, token_testado_em = now(), ligado = false WHERE id = n.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: a Evolution RECUSOU o token da instância ' || n.instancia || ' (HTTP ' || p_status || '). O número foi pausado; nada sai por ele até decidir a alternativa (DEC-071).');
    RETURN jsonb_build_object('ok', false);
  END IF;
  IF l.id IS NOT NULL AND p_erro = 'sem_whatsapp' AND m.autor = 'disparo' THEN
    UPDATE prosp_leads SET situacao = 'sem_whatsapp', motivo = 'número sem WhatsApp', proximo_envio_em = NULL WHERE id = l.id;
  ELSIF l.id IS NOT NULL AND m.autor IN ('disparo', 'followup') THEN
    UPDATE prosp_leads SET tentativas = tentativas + 1,
      situacao = CASE WHEN m.autor = 'disparo' AND tentativas + 1 > (cfg #>> '{entrega,tentativas}')::int THEN 'falhou' ELSE situacao END,
      proximo_envio_em = CASE WHEN tentativas + 1 > (cfg #>> '{entrega,tentativas}')::int THEN NULL
                              ELSE (rx_prosp_somar_dias_uteis(rx_prosp_hoje(), GREATEST(1, COALESCE((cfg #>> '{entrega,intervalo_tentativa_dias}')::int, 1))) + time '09:00')
                                   AT TIME ZONE COALESCE(cfg #>> '{entrega,fuso}', 'America/Sao_Paulo') END
    WHERE id = l.id;
  END IF;
  -- Falhas seguidas no conjunto (regra fixa "fixa_falhas" e as do Jean com a mesma métrica): pausa o conjunto.
  SELECT count(*) INTO v_falhas FROM (
    SELECT situacao, sum(CASE WHEN situacao = 'enviada' THEN 1 ELSE 0 END) OVER (ORDER BY id DESC) AS boas
      FROM prosp_mensagens WHERE conjunto_id = m.conjunto_id AND direcao = 'saiu' AND situacao IN ('enviada', 'falhou') AND erro <> 'sem_whatsapp') x
   WHERE boas = 0;
  FOR g IN SELECT * FROM prosp_regras WHERE ligada AND metrica = 'falhas_seguidas' AND nivel = 'conjunto' AND alvo_id IN ('', m.conjunto_id) ORDER BY fixa DESC, id LOOP
    IF v_falhas > g.valor THEN PERFORM rx_prosp_pausar_conjunto(m.conjunto_id, g.id, v_falhas, v_falhas || ' falhas seguidas no envio'); EXIT; END IF;
  END LOOP;
  RETURN jsonb_build_object('ok', false);
END $$;


-- ============================================================ 5) classificação sem dado do contato (M-05, N-10) e sem inventar (M-10)

-- rx_prosp_classificar_pendentes copiada do sql/032. Mudanças (sql/058): os trechos marcados.
CREATE OR REPLACE FUNCTION rx_prosp_classificar_pendentes() RETURNS TABLE (lead_id text, pedido jsonb) LANGUAGE sql AS $$
  SELECT l.id, jsonb_build_object('model', rx_prosp_modelo_ia(), 'reasoning_effort', 'none', 'max_completion_tokens', 300,
      'response_format', jsonb_build_object('type', 'json_object'),
      'messages', jsonb_build_array(
        jsonb_build_object('role', 'system', 'content', 'Classifique a conversa de prospecção abaixo. Responda só um JSON {"etapa": "...", "objecoes": ["..."], "motivo_recusa": "..."} '
          || 'usando SÓ estas listas: ' || rx_prosp_listas_classificacao()::text || '. etapa = onde a conversa parou.'),
        jsonb_build_object('role', 'user', 'content', (
          SELECT string_agg(CASE WHEN m.direcao = 'entrou' THEN 'Contato: ' ELSE 'Assistente: ' END
                            || rx_prosp_texto_sem_dados(m.texto, l.nome), E'\n' ORDER BY m.id)   -- sql/058 (M-05)
            FROM (SELECT * FROM prosp_mensagens WHERE prosp_mensagens.lead_id = l.id AND texto IS NOT NULL ORDER BY id DESC LIMIT 30) m))))
    FROM prosp_leads l
   WHERE rx_central_cfg('prosp_ia') = 'SIM' AND l.classificado_em IS NULL AND l.respondeu_em IS NOT NULL AND l.nome <> ''
     AND NOT EXISTS (SELECT 1 FROM estado_workflows e WHERE e.workflow = '53_classificar' AND e.chave = l.id
                       AND e.atualizado_em > rx_prosp_agora() - interval '1 hour')   -- sql/058 (M-10): falhou há pouco, espera
     AND (l.situacao IN ('saiu', 'recusou', 'cadastrou', 'cliente', 'com_voce') OR l.ultimo_contato_em < rx_prosp_agora() - interval '7 days')
   ORDER BY l.ultimo_contato_em LIMIT 5;
$$;


-- rx_prosp_classificacao_gravar copiada do sql/032. Mudanças (sql/058): o trecho marcado.
CREATE OR REPLACE FUNCTION rx_prosp_classificacao_gravar(p_lead text, p_resposta jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE l prosp_leads; j jsonb; li jsonb := rx_prosp_listas_classificacao(); v_etapa text; v_obj text[]; v_mot text; v_tok int; v_falhas int;
BEGIN
  SELECT * INTO l FROM prosp_leads WHERE id = p_lead AND classificado_em IS NULL FOR UPDATE;
  IF l.id IS NULL THEN RETURN false; END IF;
  BEGIN j := (p_resposta #>> '{choices,0,message,content}')::jsonb; EXCEPTION WHEN OTHERS THEN j := '{}'; END;
  j := COALESCE(j, '{}');
  v_tok := (p_resposta #>> '{usage,prompt_tokens}')::int;
  -- O consumo da classificação entra no custo da campanha (linha de sistema, sem texto e sem lead), mesmo quando a
  -- resposta não serve (sql/058).
  IF v_tok IS NOT NULL THEN
    INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, numero_id, direcao, autor, dia, hora, nicho, cidade, texto, situacao, erro, tokens_entrada, tokens_saida, criada_em)
    VALUES (NULL, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.numero_id, 'saiu', 'sistema', rx_prosp_hoje(), extract(hour FROM rx_prosp_agora() AT TIME ZONE 'America/Sao_Paulo'),
            l.nicho, l.cidade, NULL, 'interna', 'classificacao', v_tok, (p_resposta #>> '{usage,completion_tokens}')::int, rx_prosp_agora());
  END IF;
  -- sql/058 (M-10): resposta vazia, fora do formato ou sem etapa válida não vira classificação (antes, uma de mentira pelas
  -- datas). Tenta de novo em 1 hora; na 3ª falha, desiste sem gravar nada (o lead fica sem classificação).
  IF NOT (li->'etapa' ? COALESCE(j->>'etapa', '')) THEN
    INSERT INTO estado_workflows (workflow, chave, valor, atualizado_em) VALUES ('53_classificar', l.id, jsonb_build_object('falhas', 1), rx_prosp_agora())
    ON CONFLICT (workflow, chave) DO UPDATE SET valor = jsonb_build_object('falhas', COALESCE((estado_workflows.valor->>'falhas')::int, 0) + 1), atualizado_em = rx_prosp_agora()
    RETURNING (valor->>'falhas')::int INTO v_falhas;
    IF v_falhas >= 3 THEN
      UPDATE prosp_leads SET classificado_em = rx_prosp_agora() WHERE id = l.id;
      DELETE FROM estado_workflows WHERE workflow = '53_classificar' AND chave = l.id;
    END IF;
    RETURN false;
  END IF;
  DELETE FROM estado_workflows WHERE workflow = '53_classificar' AND chave = l.id;
  v_etapa := j->>'etapa';
  SELECT COALESCE(array_agg(DISTINCT CASE WHEN li->'objecoes' ? x THEN x ELSE 'outro' END), '{}') INTO v_obj
    FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(j->'objecoes') = 'array' THEN j->'objecoes' ELSE '[]' END) x;
  v_mot := CASE WHEN li->'motivo_recusa' ? COALESCE(j->>'motivo_recusa', '') THEN COALESCE(j->>'motivo_recusa', '') ELSE 'outro' END;
  INSERT INTO prosp_classificacoes (campanha_id, conjunto_id, anuncio_id, nicho, cidade, faixa_nota, etapa, objecoes, motivo_recusa, mensagens_ia, passou_para_voce, dia)
  VALUES (l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.nicho, l.cidade, rx_prosp_faixa_nota(l.nota), v_etapa, v_obj, v_mot, l.ia_mensagens,
          l.assumido_em IS NOT NULL OR l.situacao = 'com_voce', rx_prosp_hoje());
  UPDATE prosp_leads SET classificado_em = rx_prosp_agora() WHERE id = l.id;
  RETURN true;
END $$;


-- ============================================================ 6) teste do token (M-09)

-- rx_prosp_tokens_resultado copiada do sql/031. Mudanças (sql/058): o trecho marcado e os textos do aviso.
CREATE OR REPLACE FUNCTION rx_prosp_tokens_resultado(p_lista jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE x jsonb; k int := 0; n prosp_numeros;
BEGIN
  FOR x IN SELECT value FROM jsonb_array_elements(COALESCE(p_lista, '[]'::jsonb)) LOOP
    -- sql/058 (M-09): "recusado" só com 401 ou 403. Sem o código (versão antiga do 54) vale o "ok" de antes; falha
    -- passageira (tempo esgotado, 5xx) não grava nada e o número é testado de novo na rodada seguinte.
    CONTINUE WHEN NOT COALESCE((x->>'ok')::boolean, false) AND x ? 'status' AND COALESCE(x->>'status', '') NOT IN ('401', '403');
    UPDATE prosp_numeros SET token_aceito = (x->>'ok')::boolean, token_testado_em = now()
     WHERE id = NULLIF(x->>'numero_id', '')::int AND token_aceito IS NULL RETURNING * INTO n;
    IF n.id IS NOT NULL THEN
      k := k + 1;
      PERFORM rx_prosp_aviso(CASE WHEN n.token_aceito THEN '✅ Prospecção: a Evolution aceitou o token da instância ' || n.instancia || '.'
        ELSE '⚠️ Prospecção: a Evolution RECUSOU o token da instância ' || n.instancia || ' (HTTP 401/403). Nada sai por ele até decidir a alternativa (DEC-071).' END);
    END IF;
  END LOOP;
  RETURN k;
END $$;


-- ============================================================ 7) prompt: permanência do anual (M-07) e só saúde (#149)

-- rx_prosp_regras_fixas copiada do sql/049. Mudança (sql/058): a permanência de 12 meses do anual.
CREATE OR REPLACE FUNCTION rx_prosp_regras_fixas(camp jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT E'\n\nREGRAS QUE NUNCA MUDAM:'
    || E'\n- Você é uma assistente virtual (inteligência artificial). Nunca diga nem dê a entender que é uma pessoa. Se perguntarem, diga que é a assistente virtual.'
    || E'\n- Preços oficiais (nunca dê outro preço, desconto ou condição): Essencial R$ ' || rx_preco_oficial('essencial', 'mensal', '') || '/mês ou, no plano anual, R$ '
    || rx_preco_oficial('essencial', 'anual', 'parcelado') || '/mês (R$ ' || rx_preco_oficial('essencial', 'anual', 'avista') || ' à vista); Gestão R$ '
    || rx_preco_oficial('gestao', 'mensal', '') || '/mês ou, no plano anual, R$ ' || rx_preco_oficial('gestao', 'anual', 'parcelado') || '/mês (R$ '
    || rx_preco_oficial('gestao', 'anual', 'avista') || ' à vista). Enterprise: sob consulta (passe para uma pessoa).'
    -- sql/049: a implantação e o teste grátis (DEC-110)
    || E'\n- Implantação: no plano mensal, R$ ' || rx_taxa_implantacao() || ', uma vez só. Quem começa pelo teste grátis só paga a implantação se continuar, junto com a primeira mensalidade. No plano anual não há implantação, e ele tem permanência de 12 meses (quem sai antes paga a recomposição prevista nos Termos de Uso). Quando falar do preço do plano mensal, diga também a implantação.'
    || E'\n- Teste grátis: 7 dias, sem cartão, contados a partir do dia em que a assistente entra no ar no WhatsApp do cliente. Nada é cobrado sem o cliente confirmar.'
    || E'\n- Link: só o link de contratação que vem nos dados do contato. Nenhum outro link.'
    || E'\n- Nunca diga: ' || (SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(camp #> '{ia,nunca_dizer}', '[]')) x) || '.'
    || E'\n- Escrita: ' || COALESCE((SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(camp #> '{ia,regras_escrita}', '[]')) x), '') || '. No máximo '
    || COALESCE(camp #>> '{ia,tamanho_max}', '350') || ' letras.'
    || E'\n- Se a pessoa pedir para não receber mais mensagens, responda só [SAIR].'
    || E'\n- No fim da resposta, quando couber, ponha UMA marca: [INTERESSE] quando mostrar interesse; [FECHOU] quando disser que vai contratar ou pedir o link;'
    || ' [HUMANO] quando pedir uma pessoa ou quando a conversa precisar de uma pessoa; [RECUSOU] quando recusar. A marca não aparece para a pessoa.';
$$;


-- rx_prosp_prompt_montado copiada do sql/041. Mudança (sql/058): o público é só da saúde (DEC-133).
CREATE OR REPLACE FUNCTION rx_prosp_prompt_montado(camp jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'Você é a assistente virtual da ' || (camp->>'marca') || '. Você conversa pelo WhatsApp com clínicas, consultórios e profissionais de saúde que atendem com hora marcada e que receberam '
      || 'uma mensagem nossa e responderam.' || E'\n\nO que oferecemos:\n' || (camp->>'produto')
      || E'\n\nSeu objetivo: ' || COALESCE(camp #>> '{ia,objetivo_texto}', '') || '.'
      || E'\nTom: ' || COALESCE(camp #>> '{ia,tom}', '') || '.'
      || CASE WHEN jsonb_array_length(COALESCE(camp #> '{ia,objecoes}', '[]')) > 0 THEN E'\n\nComo responder às objeções:\n- ' || (SELECT string_agg(x, E'\n- ') FROM jsonb_array_elements_text(camp #> '{ia,objecoes}') x) ELSE '' END
      || E'\n\nPasse a conversa para uma pessoa da equipe ' || COALESCE(camp #>> '{ia,passar_para_voce}', 'quando pedirem uma pessoa') || '.'
      || CASE WHEN COALESCE(camp->>'link_agenda', '') <> '' THEN E'\nSe quiserem conversar com uma pessoa, ofereça a agenda: ' || (camp->>'link_agenda') ELSE '' END;
$$;


-- ============================================================ 8) só saúde na busca (#149, DEC-133)

-- Negócio que não é de saúde pela lista fixa (nome ou categoria do Google Maps). Como a lista de órgãos públicos, não se
-- tira pela Central. Estética e depilação ficam de fora da lista: muitas são clínicas.
CREATE OR REPLACE FUNCTION rx_prosp_fora_da_saude(p_nome text, p_tipos text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT EXISTS (SELECT 1 FROM unnest(ARRAY[
      'salao', 'salao de beleza', 'beauty salon', 'hair salon', 'barbearia', 'barber shop', 'barbershop', 'barbeiro',
      'cabeleireiro', 'cabeleireira', 'hairdresser', 'manicure', 'pedicure', 'esmalteria', 'nail salon', 'nail', 'nails',
      'studio de beleza', 'estudio de beleza', 'espaco de beleza', 'maquiagem', 'makeup', 'sobrancelha', 'cilios', 'lash',
      'tatuagem', 'tattoo', 'piercing', 'pet shop', 'petshop', 'banho e tosa', 'academia', 'gym', 'escola', 'auto escola',
      'oficina', 'restaurante', 'loja']) w
    WHERE (' ' || rx_texto_busca(COALESCE(p_nome, '') || ' ' || COALESCE(p_tipos, '')) || ' ') LIKE ('% ' || w || ' %'));
$$;

-- rx_prosp_contato_situacao e rx_prosp_publico_numeros copiadas do sql/036. Mudança (sql/058): "fora da saúde" é bloqueado,
-- como órgão público (os contatos já guardados aparecem assim na Central e não entram nos conjuntos).
CREATE OR REPLACE FUNCTION rx_prosp_contato_situacao(c prosp_contatos, p_selecionado boolean) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN rx_prosp_tel_excluido(c.telefone) IS NOT NULL THEN rx_prosp_tel_excluido(c.telefone)
    WHEN rx_prosp_orgao_publico(c.nome, c.categoria) THEN 'orgao_publico'
    WHEN rx_prosp_fora_da_saude(c.nome, c.categoria) THEN 'fora_da_saude'   -- sql/058 (#149)
    WHEN NOT p_selecionado THEN 'tirado'
    WHEN EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone AND l.situacao IN ('na_fila', 'para_aprovar', 'enviado', 'respondeu', 'positivo', 'com_voce')) THEN 'em_conjunto'
    WHEN EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone) THEN 'abordado'
    WHEN EXISTS (SELECT 1 FROM prosp_abordados a WHERE a.resumo = rx_prosp_tel_resumo(c.telefone)
                  AND a.ultima > rx_prosp_hoje() - (rx_prosp_travas()->>'outra_campanha_dias_min')::int) THEN 'abordado'
    ELSE 'disponivel' END;
$$;


CREATE OR REPLACE FUNCTION rx_prosp_publico_numeros(p_publico text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH s AS (SELECT c.apagar_em, rx_prosp_contato_situacao(c, pc.selecionado) AS sit,
                    EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone) AS lead
               FROM prosp_publico_contatos pc JOIN prosp_contatos c ON c.id = pc.contato_id WHERE pc.publico_id = p_publico)
  SELECT jsonb_build_object('tamanho', count(*), 'disponiveis', count(*) FILTER (WHERE sit = 'disponivel'),
    'em_conjunto', count(*) FILTER (WHERE sit = 'em_conjunto'), 'abordados', count(*) FILTER (WHERE sit = 'abordado'),
    'tirados', count(*) FILTER (WHERE sit = 'tirado'), 'bloqueados', count(*) FILTER (WHERE sit IN ('nao_contatar', 'cliente', 'demonstracao', 'orgao_publico', 'fora_da_saude')),
    'expiram_7d', count(*) FILTER (WHERE NOT lead AND apagar_em <= rx_prosp_hoje() + 7),
    'expira_em_dias', min(apagar_em - rx_prosp_hoje()) FILTER (WHERE NOT lead AND apagar_em <= rx_prosp_hoje() + 7))
  FROM s;
$$;


-- rx_prosp_busca_gravar copiada do sql/036. Mudança (sql/058): a linha marcada.
CREATE OR REPLACE FUNCTION rx_prosp_busca_gravar(p_busca bigint, p_resultados jsonb, p_falhou boolean) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  b prosp_buscas; pb prosp_publicos; cfg jsonb; bu jsonb; q jsonb; ex jsonb; p jsonb; r jsonb; tel jsonb; c jsonb := '{}';
  v_tel text; v_origem text; v_nome text; v_tipo text; v_tipos text; v_nota numeric; v_av int; v_site text; v_pontos numeric;
  v_cidade text; v_bairro text; v_end text; v_vistos text[] := '{}'; v_sit text; v_motivo text; v_redes text[]; v_wame text;
  v_qtd int := 0; agora timestamptz := rx_prosp_agora(); v_termo text; v_uf text; v_ct bigint; v_sel boolean; v_grupo text; v_novo boolean;
BEGIN
  SELECT * INTO b FROM prosp_buscas WHERE id = p_busca FOR UPDATE;
  IF b.id IS NULL OR b.situacao <> 'rodando' THEN RETURN jsonb_build_object('ok', false); END IF;
  IF COALESCE(p_falhou, false) OR jsonb_typeof(p_resultados) <> 'array' THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora, rodando_desde = NULL,
      creditos = creditos + 1, contagens = rx_prosp_mais(contagens, 'paginas_com_erro') WHERE id = b.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: busca ' || b.id || ' do público ' || COALESCE(b.publico_id, '?') || ' falhou no SerpAPI.');
    RETURN jsonb_build_object('ok', false);
  END IF;
  -- sql/036: a busca é do público; a configuração é a da versão que pediu a busca.
  SELECT * INTO pb FROM prosp_publicos WHERE id = b.publico_id;
  cfg := (SELECT config FROM prosp_versoes WHERE tipo = 'publico' AND objeto_id = pb.id AND versao = b.versao);
  IF pb.id IS NULL OR cfg IS NULL THEN UPDATE prosp_buscas SET situacao = 'falhou', feita_em = agora, rodando_desde = NULL WHERE id = b.id; RETURN jsonb_build_object('ok', false); END IF;
  v_grupo := rx_prosp_fuso_grupo(cfg->>'fuso');
  -- Contatos novos entram tirados quando a configuração pede ou quando um conjunto ativo usa o público (DEC-088).
  v_sel := cfg->>'novos_entram' = 'selecionados' AND NOT rx_prosp_publico_em_uso(pb.id);
  bu := cfg->'busca'; q := cfg->'qualificacao'; ex := cfg->'exclusoes'; p := q->'pesos';
  v_termo := rx_texto_busca(b.termo);
  -- Redes: o mesmo nome em N ou mais endereços nesta página ou já guardado neste público.
  SELECT COALESCE(array_agg(n), '{}') INTO v_redes FROM (
    SELECT n FROM (SELECT rx_texto_busca(x->>'titulo') AS n FROM jsonb_array_elements(p_resultados) x
                   UNION ALL SELECT rx_texto_busca(ct.nome) FROM prosp_publico_contatos x JOIN prosp_contatos ct ON ct.id = x.contato_id WHERE x.publico_id = pb.id) t
    WHERE n <> '' GROUP BY n HAVING count(*) >= (ex->>'rede_min_enderecos')::int) t2;
  FOR r IN SELECT value FROM jsonb_array_elements(p_resultados) LOOP
    v_qtd := v_qtd + 1;
    c := rx_prosp_mais(c, 'achados');
    v_nome := left(btrim(COALESCE(r->>'titulo', '')), 120); v_site := lower(left(COALESCE(r->>'site', ''), 300));
    v_tipo := left(COALESCE(r->>'tipo', ''), 80);
    v_tipos := rx_texto_busca(v_tipo || ' ' || COALESCE((SELECT string_agg(x, ' ') FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(r->'tipos') = 'array' THEN r->'tipos' ELSE '[]' END) x), ''));
    v_nota := rx_prosp_num(r->'nota'); v_av := COALESCE(rx_prosp_num(r->'avaliacoes'), 0)::int;
    -- Telefone: o do Maps; se não for celular, o do link wa.me no campo "site" do próprio Maps (quando o conjunto aceita).
    tel := rx_prosp_tel(r->>'telefone'); v_origem := 'maps';
    v_wame := substring(v_site from '(?:wa\.me/|api\.whatsapp\.com/send/?\?phone=)\+?(\d{10,13})');
    IF tel->>'sit' <> 'ok' AND (bu->>'aceitar_wame')::boolean AND v_wame IS NOT NULL AND rx_prosp_tel(v_wame)->>'sit' IN ('ok', 'revisar') THEN
      tel := rx_prosp_tel(v_wame); v_origem := 'wame';
    END IF;
    v_tel := tel->>'tel';
    -- Filtros (o negócio descartado só conta; não é guardado).
    v_motivo := CASE
      WHEN tel->>'sit' IN ('fixo', 'invalido') THEN tel->>'sit'
      WHEN tel->>'sit' = 'revisar' AND q->>'revisar_numero' = 'descartar' THEN 'revisar'
      WHEN COALESCE((r->>'fechado')::boolean, false) AND (bu->>'so_aberto')::boolean THEN 'fechado'
      WHEN v_nota IS NULL AND bu->>'sem_nota' = 'descartar' THEN 'nota'
      WHEN v_nota IS NOT NULL AND (v_nota < (bu->>'nota_min')::numeric OR v_nota > (bu->>'nota_max')::numeric) THEN 'nota'
      WHEN v_av < (bu->>'avaliacoes_min')::int THEN 'avaliacoes'
      WHEN jsonb_array_length(bu->'categorias_aceitas') > 0 AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements_text(bu->'categorias_aceitas') x WHERE position(rx_texto_busca(x) IN v_tipos) > 0) THEN 'categoria'
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(bu->'categorias_excluidas') x WHERE position(rx_texto_busca(x) IN v_tipos) > 0) THEN 'categoria'
      WHEN rx_prosp_orgao_publico(v_nome, v_tipos) THEN 'orgao_publico'          -- lista fixa (sql/034); não se tira pela Central
      WHEN rx_prosp_fora_da_saude(v_nome, v_tipos) THEN 'fora_da_saude'          -- sql/058 (#149, DEC-133): só saúde; lista fixa
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(bu->'palavras_excluem') x WHERE (' ' || rx_texto_busca(v_nome || ' ' || v_tipos) || ' ') LIKE ('% ' || rx_texto_busca(x) || ' %')) THEN 'palavra'
      WHEN bu->>'tem_site' = 'sim' AND v_site = '' THEN 'site'
      WHEN bu->>'tem_site' = 'nao' AND v_site <> '' AND v_wame IS NULL THEN 'site'
      WHEN rx_texto_busca(v_nome) = ANY (v_redes)
        OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(ex->'redes_palavras') x WHERE (' ' || rx_texto_busca(v_nome) || ' ') LIKE ('% ' || rx_texto_busca(x) || ' %')) THEN 'rede'
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(ex->'concorrentes') x WHERE position(rx_texto_busca(x) IN rx_texto_busca(v_nome)) > 0 OR position(lower(x) IN v_site) > 0) THEN 'concorrente'
      WHEN v_tel = ANY (v_vistos) THEN 'repetido'
      -- sql/036: o fuso do público (pelo estado do endereço); um negócio de outro fuso não entra (DEC-088, opção A).
      WHEN rx_prosp_uf_grupo(COALESCE(substring(COALESCE(r->>'endereco', '') from ' - ([A-Z]{2})\M'), '')) NOT IN ('', v_grupo) THEN 'outro_fuso'
    END;
    IF v_motivo IS NULL THEN v_motivo := rx_prosp_tel_excluido(v_tel); END IF;
    IF v_motivo IS NULL AND EXISTS (SELECT 1 FROM prosp_abordados WHERE resumo = rx_prosp_tel_resumo(v_tel)
                                     AND ultima > rx_prosp_hoje() - (rx_prosp_travas()->>'outra_campanha_dias_min')::int) THEN v_motivo := 'abordado'; END IF;
    IF v_motivo IS NOT NULL THEN c := rx_prosp_mais(c, v_motivo); CONTINUE; END IF;
    -- Pontuação (0 a 100) com os pesos do conjunto: nota (3 a 5), avaliações (escala log até 200), categoria (o termo
    -- aparece na categoria do Maps), site e origem do telefone (Maps vale mais que wa.me).
    v_pontos := (p->>'nota')::numeric * COALESCE(LEAST(1, GREATEST(0, (v_nota - 3) / 2)), 0.5)
              + (p->>'avaliacoes')::numeric * LEAST(1, ln(1 + v_av) / ln(201))
              + (p->>'categoria')::numeric * CASE WHEN v_termo <> '' AND position(v_termo IN v_tipos) > 0 THEN 1 ELSE 0.5 END
              + (p->>'site')::numeric * CASE WHEN v_site <> '' THEN 1 ELSE 0 END
              + (p->>'origem')::numeric * CASE WHEN v_origem = 'maps' THEN 1 ELSE 0.5 END;
    IF v_pontos < (q->>'pontos_min')::numeric THEN c := rx_prosp_mais(c, 'pontos'); CONTINUE; END IF;
    -- Bairro e cidade do endereço ("R. X, 123 - Batel, Curitiba - PR, 80000-000"); o endereço não é guardado.
    v_end := COALESCE(r->>'endereco', '');
    v_bairro := left(btrim(COALESCE(substring(v_end from ' - ([^,-]+), [^,]+ - [A-Z]{2}\M'), '')), 60);
    v_cidade := left(btrim(COALESCE(substring(v_end from ',\s*([^,-]+?)\s*-\s*[A-Z]{2}\M'), NULLIF(b.lugar, ''), '')), 60);
    v_uf := COALESCE(substring(v_end from ' - ([A-Z]{2})\M'), '');
    -- sql/036: grava o CONTATO (uma linha por telefone; achar de novo não muda a data nem o prazo) e o põe no público.
    INSERT INTO prosp_contatos (place_id, nome, telefone, cidade, bairro, uf, nicho, nota, avaliacoes, categoria, pontos, numero_revisar, origem_telefone,
                                encontrado_em, apagar_em)
    VALUES (NULLIF(left(COALESCE(r->>'place_id', ''), 200), ''), v_nome, v_tel, v_cidade, v_bairro, v_uf, left(b.termo, 60), v_nota, v_av, v_tipo,
            round(v_pontos)::int, tel->>'sit' = 'revisar', v_origem, agora, rx_prosp_hoje() + 90)
    ON CONFLICT DO NOTHING RETURNING id INTO v_ct;
    v_novo := v_ct IS NOT NULL;
    IF v_novo THEN c := rx_prosp_mais(c, 'novos');
    ELSE SELECT id INTO v_ct FROM prosp_contatos WHERE telefone = v_tel OR (COALESCE(r->>'place_id', '') <> '' AND place_id = r->>'place_id') ORDER BY telefone = v_tel DESC LIMIT 1; END IF;
    v_vistos := v_vistos || v_tel;
    CONTINUE WHEN v_ct IS NULL;
    INSERT INTO prosp_publico_contatos (publico_id, contato_id, selecionado, busca_id, entrou_em)
    VALUES (pb.id, v_ct, v_sel AND NOT (tel->>'sit' = 'revisar' AND q->>'revisar_numero' = 'manual'), b.id, agora)
    ON CONFLICT DO NOTHING;
    IF NOT FOUND THEN c := rx_prosp_mais(c, 'ja_no_publico');
    ELSIF NOT v_novo THEN c := rx_prosp_mais(c, 'de_outro_publico'); END IF;
  END LOOP;
  -- Página cheia (20) e ainda dentro do limite: a próxima rodada pede a página seguinte.
  UPDATE prosp_buscas SET paginas_feitas = paginas_feitas + 1, creditos = creditos + 1, rodando_desde = NULL,
    contagens = (SELECT COALESCE(jsonb_object_agg(k, COALESCE((prosp_buscas.contagens->>k)::int, 0) + COALESCE((c->>k)::int, 0)), '{}')
                   FROM (SELECT jsonb_object_keys(prosp_buscas.contagens || c) AS k) kk),
    situacao = CASE WHEN v_qtd >= 20 AND paginas_feitas + 1 < LEAST(paginas, (bu->>'creditos_busca')::int, (rx_prosp_travas()->>'paginas_max')::int) THEN 'rodando' ELSE 'feita' END,
    feita_em = CASE WHEN v_qtd >= 20 AND paginas_feitas + 1 < LEAST(paginas, (bu->>'creditos_busca')::int, (rx_prosp_travas()->>'paginas_max')::int) THEN NULL ELSE agora END
  WHERE id = b.id;
  RETURN jsonb_build_object('ok', true, 'contagens', c);
END $$;


-- ============================================================ 9) prazo de "quem já recebeu" (S-06, #158)

-- rx_prosp_limpar copiada do sql/036. Mudança (sql/058): a linha marcada.
CREATE OR REPLACE FUNCTION rx_prosp_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ids text[]; k_leads int; k_msg int; k_outros int := 0; x int; v_hoje date := rx_prosp_hoje(); k_contatos int;
BEGIN
  SELECT COALESCE(array_agg(id), '{}') INTO v_ids FROM prosp_leads
   WHERE apagar_em <= v_hoje                                                          -- prazo do lead (90, 180 ou 30 dias)
      OR (enviada_em IS NULL AND criado_em < rx_prosp_agora() - interval '90 days');  -- achado e nunca abordado
  UPDATE prosp_mensagens SET texto = NULL WHERE lead_id = ANY (v_ids) AND texto IS NOT NULL;
  DELETE FROM prosp_leads WHERE id = ANY (v_ids);
  GET DIAGNOSTICS k_leads = ROW_COUNT;
  -- sql/036: o contato que nunca virou lead sai 90 dias depois de encontrado, mesmo num público; o que virou lead fica
  -- enquanto o lead existir (e sai na limpeza seguinte à do lead).
  DELETE FROM prosp_contatos c WHERE c.apagar_em <= v_hoje AND NOT EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone);
  GET DIAGNOSTICS k_contatos = ROW_COUNT;
  DELETE FROM prosp_mensagens WHERE criada_em < now() - interval '25 months';
  GET DIAGNOSTICS k_msg = ROW_COUNT;
  DELETE FROM prosp_classificacoes WHERE criada_em < now() - interval '25 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_indicadores_dia WHERE dia < v_hoje - interval '25 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_anotacoes WHERE criada_em < now() - interval '25 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_buscas WHERE pedida_em < now() - interval '25 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_regras_disparos WHERE criado_em < now() - interval '12 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_abordados WHERE ultima < v_hoje - interval '13 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;   -- sql/058 (S-06): 13 meses, como a Política
  DELETE FROM prosp_avisos WHERE (enviado_em IS NOT NULL OR tentativas >= 5) AND criado_em < now() - interval '30 days'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_numeros_pedidos WHERE criado_em < now() - interval '30 days'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  RETURN jsonb_build_object('leads', k_leads, 'contatos', k_contatos, 'mensagens', k_msg, 'outros', k_outros);
END $$;

