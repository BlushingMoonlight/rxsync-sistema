SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/274 · O CRM dos leads com a Maria, só pela API (DEC-486; o contrato: docs/api/rxsync-maria.v1.json).
-- O que é:
--   1) rx_crm_receber (o workflow 42, chave de escrita): crm.contato, crm.atividade, crm.adiada e crm.preco;
--   2) rx_crm_agenda (o workflow 43, chave de leitura): as ações do dia e a conferência;
--   3) rx_crm_esquecer: "pare" e "esquecer" apagam na hora os dados da pessoa no CRM e nas fontes do site; o 46 (a
--      rx_maria_pessoa_saiu) passa a aceitar o LEAD- e a apagar;
--   4) rx_maria_estado (o 49) com o LEAD- e a etapa do CRM, sem campo novo.
-- Tudo desligado: sem SIM em crm_maria, o 42 e o 43 respondem 503, o 46 e o 49 fazem o de antes e nada é apagado.
-- crm_procurados, à parte: sem ela, quem a Maria procurou é recusado (403) e nada é guardado.
-- Pode rodar de novo: sim. Apaga dado: não ao rodar; com crm_maria ligada, apaga os dados de quem pede para sair.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) pequenas conferências do contrato
CREATE OR REPLACE FUNCTION rx_crm_campo_a_mais(p jsonb, p_campos text[]) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT k FROM jsonb_object_keys(p) k WHERE NOT k = ANY (p_campos) ORDER BY k LIMIT 1;
$$;
COMMENT ON FUNCTION rx_crm_campo_a_mais(jsonb, text[]) IS 'O primeiro campo fora da lista do contrato; nulo quando não há (sql/274, DEC-486).';

CREATE OR REPLACE FUNCTION rx_crm_resposta(p_codigo int, p_corpo jsonb) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('codigo', p_codigo, 'corpo', p_corpo);
$$;
COMMENT ON FUNCTION rx_crm_resposta(int, jsonb) IS 'O código HTTP e o corpo que o 42 e o 43 devolvem (sql/274, DEC-486).';

-- ============================================================ 2) o que a Maria escreve (42)
CREATE OR REPLACE FUNCTION rx_crm_receber(p_chave text, p_corpo jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_sha text; v_tipo text; v_ev uuid; v_em timestamptz; v_conteudo text; b crm_recebidos; l crm_leads; j crm_leads; d jsonb; pes jsonb; px jsonb; k text; v text;
  v_tel text; v_chave text; v_ref text; v_novo boolean := false; v_mudou boolean := false; v_velha boolean := false; v_procurada boolean; v_fora boolean; v_carga boolean;
  v_campos constant text[] := ARRAY['versao', 'tipo', 'evento_id', 'ocorrido_em', 'lead', 'pessoa', 'dados'];
  v_acoes constant text[] := ARRAY['abrir', 'responder', 'retorno', 'mandar_link', 'ajudar_a_configurar', 'voltar_a_falar', 'conferir_pagamento', 'ligar', 'outra'];
  v_hoje date := rx_central_hoje();
BEGIN
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_saida_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$' OR COALESCE(rx_central_cfg('crm_maria'), '') <> 'SIM' THEN RETURN rx_crm_resposta(503, '{"erro": "desligado"}'); END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN RETURN rx_crm_resposta(401, '{"erro": "chave"}'); END IF;
  -- Uma de cada vez, com a rodada do CRM: a conta do limite, o repetido e a versão ficam certos.
  PERFORM pg_advisory_xact_lock(hashtext('rx_crm'));
  IF (SELECT count(*) FROM crm_recebidos WHERE recebido_em > now() - interval '1 minute') >= 120 THEN RETURN rx_crm_resposta(429, '{"erro": "limite", "tente_depois_min": 1}'); END IF;

  -- O envelope
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 4096 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "corpo"}'); END IF;
  k := rx_crm_campo_a_mais(p_corpo, v_campos);
  IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', left(k, 40))); END IF;
  IF jsonb_typeof(p_corpo->'tipo') IS DISTINCT FROM 'string' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "tipo"}'); END IF;
  v_tipo := p_corpo->>'tipo';
  IF v_tipo NOT IN ('crm.contato', 'crm.atividade', 'crm.adiada', 'crm.preco') THEN RETURN rx_crm_resposta(403, '{"erro": "tipo_nao_permitido"}'); END IF;
  IF p_corpo->'versao' IS DISTINCT FROM '1'::jsonb THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "versao"}'); END IF;
  IF COALESCE(p_corpo->>'evento_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "evento_id"}'); END IF;
  v_ev := (p_corpo->>'evento_id')::uuid;
  IF COALESCE(p_corpo->>'ocorrido_em', '') !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "ocorrido_em"}'); END IF;
  BEGIN v_em := (p_corpo->>'ocorrido_em')::timestamptz;
  EXCEPTION WHEN OTHERS THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "ocorrido_em"}'); END;
  IF v_em > now() + interval '10 minutes' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "ocorrido_em"}'); END IF;
  v_em := LEAST(v_em, clock_timestamp());
  d := p_corpo->'dados';
  IF jsonb_typeof(d) IS DISTINCT FROM 'object' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados"}'); END IF;

  -- O repetido
  v_conteudo := encode(sha256(convert_to(p_corpo::text, 'UTF8')), 'hex');
  SELECT * INTO b FROM crm_recebidos WHERE evento_id = v_ev;
  IF FOUND THEN
    IF b.conteudo <> v_conteudo THEN RETURN rx_crm_resposta(409, '{"erro": "evento_id_repetido"}'); END IF;
    SELECT * INTO l FROM crm_leads WHERE id = b.lead_id;
    IF NOT FOUND THEN RETURN rx_crm_resposta(410, '{"erro": "saiu"}'); END IF;
    RETURN rx_crm_resposta(200, jsonb_build_object('recebido', true, 'evento_id', v_ev, 'duplicado', true, 'lead', l.codigo, 'retrato', rx_crm_retrato(l)));
  END IF;

  IF v_tipo = 'crm.contato' THEN
    -- ---------------------------------------- a pessoa
    IF p_corpo ? 'lead' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "lead"}'); END IF;
    pes := p_corpo->'pessoa';
    IF jsonb_typeof(pes) IS DISTINCT FROM 'object' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "pessoa"}'); END IF;
    k := rx_crm_campo_a_mais(pes, ARRAY['telefone', 'nome', 'clinica', 'cidade', 'especialidade']);
    IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'pessoa.' || left(k, 40))); END IF;
    FOREACH k IN ARRAY ARRAY['nome', 'clinica', 'cidade', 'especialidade'] LOOP
      IF COALESCE(jsonb_typeof(pes->k), 'null') NOT IN ('null', 'string') OR length(pes->>k) > 120 THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'pessoa.' || k)); END IF;
    END LOOP;
    IF COALESCE(pes->>'telefone', '') !~ '^55\d{10,11}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "pessoa.telefone"}'); END IF;
    v_tel := pes->>'telefone';
    k := rx_crm_campo_a_mais(d, ARRAY['origem', 'origem_detalhe', 'base_legal', 'ref_externa', 'junto_de', 'carga']);
    IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || left(k, 40))); END IF;
    IF COALESCE(d->>'origem', '') NOT IN ('procurada', 'site', 'chat', 'cadastro', 'teste_ao_vivo', 'demonstracao', 'indicacao', 'escreveu_primeiro') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.origem"}'); END IF;
    IF COALESCE(d->>'base_legal', '') NOT IN ('legitimo_interesse', 'pedido_do_titular', 'consentimento', 'contrato') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.base_legal"}'); END IF;
    IF d->>'origem_detalhe' IS NOT NULL AND d->>'origem_detalhe' NOT IN ('google', 'instagram', 'site', 'indicacao', 'outro') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.origem_detalhe"}'); END IF;
    IF COALESCE(jsonb_typeof(d->'ref_externa'), 'null') NOT IN ('null', 'string') OR length(d->>'ref_externa') > 100 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.ref_externa"}'); END IF;
    IF COALESCE(jsonb_typeof(d->'carga'), 'null') NOT IN ('null', 'boolean') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.carga"}'); END IF;
    v_carga := COALESCE((d->>'carga')::boolean, false);
    IF d->>'junto_de' IS NOT NULL THEN
      SELECT * INTO j FROM crm_leads WHERE codigo = d->>'junto_de';
      IF NOT FOUND THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.junto_de"}'); END IF;
    END IF;
    v_ref := btrim(COALESCE(d->>'ref_externa', ''));
    IF rx_maria_bloqueado(NULLIF(v_ref, ''), v_tel) THEN RETURN rx_crm_resposta(410, '{"erro": "saiu"}'); END IF;
    v_chave := rx_lead_chave(v_tel, NULL);
    -- Quem ela procurou: só com a chave própria, que espera a Política nova. Quem já está aqui por conta própria segue valendo.
    v_procurada := d->>'origem' = 'procurada' OR d->>'base_legal' = 'legitimo_interesse';
    v_fora := v_procurada AND COALESCE(rx_central_cfg('crm_procurados'), '') <> 'SIM';
    PERFORM rx_crm_sincronizar();
    SELECT * INTO l FROM crm_leads x WHERE x.chave = v_chave OR (v_ref <> '' AND (x.cliente_id = v_ref OR v_ref = ANY (SELECT substr(r, 3) FROM unnest(x.refs) r)))
     ORDER BY (x.chave = v_chave) DESC, x.id LIMIT 1;
    IF NOT FOUND THEN
      IF v_fora THEN RETURN rx_crm_resposta(403, '{"erro": "procurados_desligado"}'); END IF;
      v_novo := true;
      INSERT INTO crm_leads (chave, da_maria, telefone, nome, clinica, cidade, especialidade, origem, origem_detalhe, base_legal, veio_sozinha, contato_em, primeiro_em, dono, acao_id, acao, acao_nota, acao_em)
      VALUES (v_chave, true, v_tel, NULLIF(btrim(pes->>'nome'), ''), NULLIF(btrim(pes->>'clinica'), ''), NULLIF(btrim(pes->>'cidade'), ''), NULLIF(btrim(pes->>'especialidade'), ''),
              d->>'origem', d->>'origem_detalhe', d->>'base_legal', NOT v_procurada, v_em, v_em,
              -- Na carga, ninguém nasce sem próxima ação: até a Maria mandar a dela, o Jean decide.
              CASE WHEN v_carga THEN 'jean' ELSE 'maria' END, CASE WHEN v_carga THEN nextval('crm_acao_seq') END, CASE WHEN v_carga THEN 'outra' END,
              CASE WHEN v_carga THEN 'Decidir o próximo passo' END, CASE WHEN v_carga THEN v_hoje END)
      RETURNING * INTO l;
    ELSIF NOT v_fora THEN
      UPDATE crm_leads x SET da_maria = true, telefone = COALESCE(x.telefone, v_tel), nome = COALESCE(x.nome, NULLIF(btrim(pes->>'nome'), '')), clinica = COALESCE(x.clinica, NULLIF(btrim(pes->>'clinica'), '')),
             cidade = COALESCE(x.cidade, NULLIF(btrim(pes->>'cidade'), '')), especialidade = COALESCE(x.especialidade, NULLIF(btrim(pes->>'especialidade'), '')),
             veio_sozinha = x.veio_sozinha OR NOT v_procurada, contato_em = GREATEST(x.contato_em, v_em), primeiro_em = LEAST(x.primeiro_em, v_em)
       WHERE x.id = l.id;
    END IF;
    IF j.id IS NOT NULL AND COALESCE(j.junto_de, j.id) <> l.id THEN
      UPDATE crm_leads x SET junto_de = COALESCE(j.junto_de, j.id) WHERE x.id = l.id;
      UPDATE crm_leads x SET junto_de = COALESCE(j.junto_de, j.id) WHERE x.junto_de = l.id;
    END IF;
  ELSE
    -- ---------------------------------------- o que aconteceu
    IF p_corpo ? 'pessoa' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "pessoa"}'); END IF;
    IF COALESCE(p_corpo->>'lead', '') !~ '^LEAD-\d{6,18}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "lead"}'); END IF;
    SELECT * INTO l FROM crm_leads WHERE codigo = p_corpo->>'lead' FOR UPDATE;
    IF rx_maria_bloqueado(p_corpo->>'lead', NULL) THEN RETURN rx_crm_resposta(410, '{"erro": "saiu"}'); END IF;
    IF l.id IS NULL THEN RETURN rx_crm_resposta(404, '{"erro": "lead_desconhecido"}'); END IF;

    IF v_tipo = 'crm.preco' THEN
      k := rx_crm_campo_a_mais(d, ARRAY['valor', 'plano', 'ciclo']);
      IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || left(k, 40))); END IF;
      IF NOT d ? 'valor' OR jsonb_typeof(d->'valor') NOT IN ('null', 'number') OR (d->>'valor')::numeric NOT BETWEEN 0.01 AND 100000 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.valor"}'); END IF;
      IF d->>'plano' IS NOT NULL AND d->>'plano' NOT IN ('essencial', 'gestao', 'enterprise') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.plano"}'); END IF;
      IF d->>'ciclo' IS NOT NULL AND d->>'ciclo' NOT IN ('mensal', 'anual') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.ciclo"}'); END IF;
      v_mudou := (l.preco_combinado, l.preco_plano, l.preco_ciclo) IS DISTINCT FROM ((d->>'valor')::numeric(12,2), CASE WHEN d->>'valor' IS NOT NULL THEN d->>'plano' END, CASE WHEN d->>'valor' IS NOT NULL THEN d->>'ciclo' END);
      UPDATE crm_leads SET preco_combinado = (d->>'valor')::numeric, preco_plano = CASE WHEN d->>'valor' IS NOT NULL THEN d->>'plano' END,
             preco_ciclo = CASE WHEN d->>'valor' IS NOT NULL THEN d->>'ciclo' END WHERE id = l.id;

    ELSIF v_tipo = 'crm.adiada' THEN
      k := rx_crm_campo_a_mais(d, ARRAY['acao_id', 'motivo']);
      IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || left(k, 40))); END IF;
      IF COALESCE(d->>'acao_id', '') !~ '^\d{1,18}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.acao_id"}'); END IF;
      IF COALESCE(d->>'motivo', '') NOT IN ('prospeccao_pausada', 'fora_do_horario', 'recesso', 'limite_do_dia', 'segurada', 'parar_tudo', 'numero_da_assistente') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.motivo"}'); END IF;
      IF l.acao_id IS DISTINCT FROM (d->>'acao_id')::bigint THEN v_velha := true;
      ELSE UPDATE crm_leads SET acao_parada_por = d->>'motivo', acao_adiada_em = now() WHERE id = l.id; END IF;

    ELSE   -- crm.atividade
      k := rx_crm_campo_a_mais(d, ARRAY['quem', 'o_que', 'assunto', 'tentativa', 'tentativas_max', 'acao_feita', 'proxima', 'motivo', 'versao_lida', 'carga']);
      IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || left(k, 40))); END IF;
      IF COALESCE(d->>'quem', '') NOT IN ('maria', 'pessoa') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.quem"}'); END IF;
      v := COALESCE(d->>'o_que', '');
      IF v NOT IN ('escreveu', 'passou_ao_jean', 'fim_das_tentativas', 'respondeu', 'so_robo', 'sem_interesse', 'agora_nao')
         OR (d->>'quem' = 'maria') <> (v IN ('escreveu', 'passou_ao_jean', 'fim_das_tentativas')) THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.o_que"}'); END IF;
      IF d->>'assunto' IS NOT NULL AND d->>'assunto' NOT IN ('abertura', 'retorno', 'duvida', 'preco', 'link', 'teste', 'configuracao', 'fim_do_teste', 'outro') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.assunto"}'); END IF;
      IF d->>'motivo' IS NOT NULL AND (v <> 'sem_interesse' OR d->>'motivo' NOT IN ('nao_quis', 'preco', 'ja_tem_outro', 'falta_funcao', 'nao_e_o_publico')) THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.motivo"}'); END IF;
      FOREACH k IN ARRAY ARRAY['tentativa', 'tentativas_max', 'versao_lida'] LOOP
        IF COALESCE(jsonb_typeof(d->k), 'null') NOT IN ('null', 'number') OR COALESCE(d->>k, '0') !~ '^\d{1,8}$' THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || k)); END IF;
      END LOOP;
      IF COALESCE(jsonb_typeof(d->'acao_feita'), 'null') NOT IN ('null', 'number') OR COALESCE(d->>'acao_feita', '0') !~ '^\d{1,18}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.acao_feita"}'); END IF;
      IF COALESCE(jsonb_typeof(d->'carga'), 'null') NOT IN ('null', 'boolean') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.carga"}'); END IF;
      v_carga := COALESCE((d->>'carga')::boolean, false);
      px := NULLIF(d->'proxima', 'null'::jsonb);
      IF px IS NOT NULL THEN
        IF jsonb_typeof(px) <> 'object' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.proxima"}'); END IF;
        k := rx_crm_campo_a_mais(px, ARRAY['acao', 'dono', 'em']);
        IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.proxima.' || left(k, 40))); END IF;
        IF NOT COALESCE(px->>'acao' = ANY (v_acoes), false) THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.proxima.acao"}'); END IF;
        IF COALESCE(px->>'dono', '') NOT IN ('maria', 'jean') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.proxima.dono"}'); END IF;
        IF COALESCE(px->>'em', '') !~ '^\d{4}-\d{2}-\d{2}$' OR rx_central_dia(px->>'em') IS NULL OR rx_central_dia(px->>'em') > v_hoje + 400 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.proxima.em"}'); END IF;
      END IF;
      IF (px IS NOT NULL OR COALESCE(d->>'acao_feita', '') <> '') AND d->>'versao_lida' IS NULL THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.versao_lida"}'); END IF;

      -- O que aconteceu fica sempre.
      INSERT INTO crm_atividades (lead_id, evento_id, em, quem, o_que, assunto, motivo)
      VALUES (l.id, v_ev, v_em, d->>'quem', v, d->>'assunto', CASE WHEN v = 'sem_interesse' THEN COALESCE(d->>'motivo', 'nao_quis') END);
      UPDATE crm_leads x SET contato_em = GREATEST(x.contato_em, v_em),
             pessoa_em = CASE WHEN v IN ('respondeu', 'sem_interesse', 'agora_nao') THEN GREATEST(x.pessoa_em, v_em) ELSE x.pessoa_em END,
             conversou_em = CASE WHEN v IN ('respondeu', 'sem_interesse', 'agora_nao') THEN GREATEST(x.conversou_em, v_em) ELSE x.conversou_em END,
             pediu_preco = x.pediu_preco OR COALESCE(v = 'respondeu' AND d->>'assunto' IN ('preco', 'link'), false),
             tentativa = COALESCE((d->>'tentativa')::int, x.tentativa), tentativas_max = COALESCE((d->>'tentativas_max')::int, x.tentativas_max),
             -- O encerrado: o que a pessoa disse, ou o fim das tentativas com quem ainda não tem conta. Chegando fora de ordem, não muda nada.
             perdido_em = CASE WHEN (v = 'sem_interesse' OR (v = 'fim_das_tentativas' AND x.etapa_codigo IN ('procurado', 'chegou', 'conversa'))) AND v_em >= COALESCE(GREATEST(x.pessoa_em, x.perdido_em, x.reaberto_em), '-infinity') THEN v_em ELSE x.perdido_em END,
             motivo = CASE WHEN (v = 'sem_interesse' OR (v = 'fim_das_tentativas' AND x.etapa_codigo IN ('procurado', 'chegou', 'conversa'))) AND v_em >= COALESCE(GREATEST(x.pessoa_em, x.perdido_em, x.reaberto_em), '-infinity')
                           THEN CASE WHEN v = 'sem_interesse' THEN COALESCE(d->>'motivo', 'nao_quis') ELSE 'sem_resposta' END ELSE x.motivo END
       WHERE x.id = l.id;
      -- A próxima ação: não vale por cima do que o Jean mudou depois do que ela leu, nem para quem só o Jean pode chamar.
      IF px IS NOT NULL OR COALESCE(d->>'acao_feita', '') <> '' THEN
        v_velha := (d->>'versao_lida')::int < l.versao_jean OR (l.so_jean AND px->>'dono' = 'maria');
        IF NOT v_velha AND (px IS NOT NULL OR l.acao_id = (d->>'acao_feita')::bigint) AND NOT (v_carga AND px IS NOT NULL AND (px->>'em')::date < v_hoje) THEN
          UPDATE crm_leads SET acao_id = CASE WHEN px IS NOT NULL THEN nextval('crm_acao_seq') END, acao = px->>'acao', acao_nota = NULL, acao_em = (px->>'em')::date,
                 dono = COALESCE(px->>'dono', dono), acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
          v_mudou := true;
        END IF;
      ELSIF v = 'passou_ao_jean' AND NOT (l.dono = 'jean' AND l.acao IS NOT NULL) THEN
        UPDATE crm_leads SET dono = 'jean', acao_id = nextval('crm_acao_seq'), acao = 'responder', acao_nota = NULL, acao_em = v_hoje, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
        v_mudou := true;
      ELSIF v IN ('sem_interesse', 'fim_das_tentativas', 'agora_nao') AND l.dono = 'maria' AND l.acao IS NOT NULL THEN
        UPDATE crm_leads SET acao_id = NULL, acao = NULL, acao_nota = NULL, acao_em = NULL, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
        v_mudou := true;
      END IF;
    END IF;
  END IF;

  INSERT INTO crm_recebidos (evento_id, conteudo, tipo, lead_id) VALUES (v_ev, v_conteudo, v_tipo, l.id);
  PERFORM rx_crm_publicar(l.id, v_mudou);
  UPDATE crm_leads SET versao_maria = versao WHERE id = l.id RETURNING * INTO l;   -- ela recebe este retrato agora
  IF v_velha THEN RETURN rx_crm_resposta(409, jsonb_build_object('erro', 'versao_velha', 'evento_id', v_ev, 'lead', l.codigo, 'retrato', rx_crm_retrato(l))); END IF;
  RETURN rx_crm_resposta(202, jsonb_build_object('recebido', true, 'evento_id', v_ev, 'duplicado', false, 'lead', l.codigo, 'retrato', rx_crm_retrato(l))
                              || CASE WHEN v_tipo = 'crm.contato' THEN jsonb_build_object('novo', v_novo) ELSE '{}' END);
END $$;
COMMENT ON FUNCTION rx_crm_receber(text, jsonb) IS 'O que a Maria escreve no CRM (o workflow 42): confere a chave, os campos do contrato, o limite e o repetido; grava o fato e devolve o retrato (sql/274, DEC-486). Nunca o texto da conversa. Desligada sem SIM em crm_maria.';

-- ============================================================ 3) o que a Maria lê (43)
CREATE OR REPLACE FUNCTION rx_crm_agenda(p_chave text, p_corpo jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_sha text; v_tipo text; v_ate date; v_de bigint := 0; k text; r jsonb; n int; v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00';
BEGIN
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_estado_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$' OR v_sha = COALESCE((SELECT valor FROM config_segredos WHERE nome = 'maria_saida_chave_sha256'), '')
     OR COALESCE(rx_central_cfg('crm_maria'), '') <> 'SIM' THEN RETURN rx_crm_resposta(503, '{"erro": "desligado"}'); END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN RETURN rx_crm_resposta(401, '{"erro": "chave"}'); END IF;
  -- O mesmo limite da outra leitura dela (o 49): 60 por minuto, com a mesma trava.
  PERFORM pg_advisory_xact_lock(hashtext('rx_maria_estado|limite'));
  IF (SELECT count(*) FROM maria_estado_registro WHERE chamado_em > now() - interval '1 minute') >= 60 THEN RETURN rx_crm_resposta(429, '{"erro": "limite", "tente_depois_min": 1}'); END IF;
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 2048 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "corpo"}'); END IF;
  v_tipo := COALESCE(p_corpo->>'tipo', '');
  IF v_tipo NOT IN ('agenda', 'conferir') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "tipo"}'); END IF;
  k := rx_crm_campo_a_mais(p_corpo, CASE v_tipo WHEN 'agenda' THEN ARRAY['tipo', 'ate'] ELSE ARRAY['tipo', 'depois_de'] END);
  IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', left(k, 40))); END IF;
  INSERT INTO maria_estado_registro (tipo, resultado) VALUES (v_tipo, 200);
  IF v_tipo = 'agenda' THEN
    IF COALESCE(p_corpo->>'ate', '') !~ '^\d{4}-\d{2}-\d{2}$' OR rx_central_dia(p_corpo->>'ate') IS NULL THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "ate"}'); END IF;
    v_ate := LEAST(rx_central_dia(p_corpo->>'ate'), rx_central_hoje());
    PERFORM rx_crm_sincronizar();   -- quem pagou, criou a conta ou saiu nos últimos minutos não pode vir com a etapa velha
    SELECT COALESCE(jsonb_agg(jsonb_build_object('acao_id', (y.l).acao_id, 'lead', (y.l).codigo, 'acao', (y.l).acao, 'em', (y.l).acao_em, 'retrato', rx_crm_retrato(y.l)) ORDER BY o) FILTER (WHERE o <= 50), '[]'), count(*)
      INTO r, n FROM (SELECT x AS l, row_number() OVER (ORDER BY x.acao_adiada_em NULLS FIRST, x.acao_em, x.id) AS o FROM crm_leads x
                       WHERE x.dono = 'maria' AND NOT x.so_jean AND x.acao_id IS NOT NULL AND x.acao_em <= v_ate AND x.relacao = 'lead' AND x.etapa_codigo <> 'perdido') y;
    RETURN rx_crm_resposta(200, jsonb_build_object('tipo', 'agenda', 'ate', v_ate, 'acoes', r, 'mais', n > 50, 'consultado_em', v_agora));
  END IF;
  IF p_corpo->>'depois_de' IS NOT NULL THEN
    IF p_corpo->>'depois_de' !~ '^LEAD-\d{6,18}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "depois_de"}'); END IF;
    v_de := substr(p_corpo->>'depois_de', 6)::bigint;
  END IF;
  SELECT COALESCE(jsonb_agg(jsonb_build_object('lead', y.codigo, 'versao', y.versao) ORDER BY y.id) FILTER (WHERE y.o <= 500), '[]'), count(*)
    INTO r, n FROM (SELECT x.id, x.codigo, x.versao, row_number() OVER (ORDER BY x.id) AS o FROM crm_leads x WHERE x.id > v_de AND NOT x.so_jean) y;
  RETURN rx_crm_resposta(200, jsonb_build_object('tipo', 'conferir', 'leads', r, 'total', (SELECT count(*) FROM crm_leads WHERE NOT so_jean), 'mais', n > 500, 'consultado_em', v_agora));
END $$;
COMMENT ON FUNCTION rx_crm_agenda(text, jsonb) IS 'O que a Maria lê do CRM (o workflow 43): as ações dela que vencem, até 50, e a lista de códigos e versões para conferir, até 500 (sql/274, DEC-486). Sem nome nem contato. Estar na agenda não é licença para escrever: as travas são dela.';

-- ============================================================ 4) "pare" e "esquecer"
CREATE OR REPLACE FUNCTION rx_crm_esquecer(p_id bigint, p_motivo text, p_por text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE p record; v_id uuid := gen_random_uuid(); v_refs text[]; v_codigos text[]; v_sha text; v_conta boolean;
BEGIN
  SELECT * INTO p FROM rx_crm_pessoas(p_id);
  IF NOT FOUND THEN RETURN false; END IF;
  v_refs := (p.l).refs;
  v_conta := btrim(COALESCE((p.c).data_aceite, '')) <> '';
  SELECT COALESCE(array_agg(DISTINCT x), '{}') INTO v_codigos FROM (SELECT substr(r, 3) FROM unnest(v_refs) r UNION ALL SELECT (p.l).cliente_id) t(x) WHERE x IS NOT NULL;
  -- O Jean marcou: a Maria precisa saber, e apagar do lado dela. O aviso entra na fila antes do bloqueio, só com os códigos.
  IF p_por = 'jean' AND rx_central_cfg('crm_maria') = 'SIM' THEN
    INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (v_id, 'crm.saiu', (p.l).codigo,
      jsonb_build_object('versao', 1, 'evento_id', v_id, 'tipo', 'crm.saiu', 'ocorrido_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00',
                         'ref_externa', (p.l).codigo, 'dados', jsonb_build_object('motivo', p_motivo, 'refs', to_jsonb(v_codigos)))) ON CONFLICT DO NOTHING;
  END IF;
  -- O que ainda ia à Maria sobre a pessoa sai da fila; o bloqueio fica para sempre, só com códigos que não deixam ler o número.
  UPDATE maria_saida s SET estado = 'saiu', corpo = NULL, fim_em = now() WHERE s.estado = 'pendente' AND s.tipo <> 'crm.saiu'
     AND (s.ref_externa = (p.l).codigo OR s.ref_externa = ANY (v_codigos) OR rx_maria_telefone_sha(s.corpo #>> '{pessoa,telefone}') = ANY (SELECT rx_maria_telefone_sha(f) FROM unnest(rx_maria_telefone_formas(p.telefone)) f));
  INSERT INTO maria_bloqueados (tipo, valor, motivo) SELECT 'ref', x, p_motivo FROM unnest(v_codigos || (p.l).codigo) x ON CONFLICT (tipo, valor) DO NOTHING;
  FOR v_sha IN SELECT rx_maria_telefone_sha(t) FROM (VALUES (p.telefone), ((p.l).telefone)) v(t) LOOP
    IF v_sha IS NOT NULL THEN INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('telefone', v_sha, p_motivo) ON CONFLICT (tipo, valor) DO NOTHING; END IF;
  END LOOP;
  -- As fontes do site: sai quem é a pessoa e o que ela escreveu; fica a linha, com a data, para as contagens.
  UPDATE pedidos_demonstracao SET nome = '', clinica = '', email = '', telefone = '', sistema_atual = '' WHERE 'p-' || id = ANY (v_refs);
  UPDATE chat_pedidos SET nome = NULL, telefone = '', duvida = NULL, atraso_avisado_em = COALESCE(atraso_avisado_em, now()) WHERE 'h-' || codigo = ANY (v_refs);
  UPDATE mini_teste SET telefone = '', clinica = '', profissionais = '[]', historico = '[]', config = '{}', agendamento = NULL WHERE 't-' || id = ANY (v_refs);
  IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'mini_teste' AND column_name = 'nome') THEN
    EXECUTE 'UPDATE mini_teste SET nome = '''' WHERE ''t-'' || id = ANY ($1)' USING v_refs;   -- a coluna é do sql/265
  END IF;
  -- O cadastro parado antes do aceite também; quem tem conta segue as regras do contrato, e só as mensagens dela param.
  UPDATE cadastro SET representante_nome = '', email = '', telefone = '', numero_whatsapp = '', dono_whatsapp = '', _nome_fantasia = '', razao_social = '', nome_exibicao = '', cnpj = '', representante_cpf = ''
   WHERE 'c-' || cliente_id = ANY (v_refs) AND btrim(COALESCE(data_aceite, '')) = '' AND btrim(COALESCE(status, '')) = 'Lead sem aceite';
  DELETE FROM maria_lead_eventos WHERE ref_externa = ANY (v_codigos);
  DELETE FROM crm_leads WHERE id = p_id;   -- leva as atividades junto
  INSERT INTO crm_saidas AS s (dia, motivo, n) VALUES (rx_central_hoje(), 'parou', 1) ON CONFLICT (dia, motivo) DO UPDATE SET n = s.n + 1;
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_crm_esquecer(bigint, text, text) IS 'A pessoa pediu para parar ou ser esquecida (sql/274, DEC-486): apaga o lead, as atividades e o contato dela nas fontes do site, bloqueia pelo código que não deixa ler o número e conta 1 em Perdidos. Quem tem conta segue as regras do contrato. Quem usa: o 46 e a Central ("Pediu para não chamar"). Não tem volta.';

CREATE OR REPLACE FUNCTION rx_crm_saiu_pela_maria(p_ref text, p_telefone text, p_motivo text) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE v_id bigint; n int := 0;
BEGIN
  IF rx_central_cfg('crm_maria') <> 'SIM' THEN RETURN 0; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_crm'));
  FOR v_id IN SELECT l.id FROM crm_leads l WHERE l.codigo = p_ref OR l.cliente_id = p_ref OR p_ref = ANY (SELECT substr(r, 3) FROM unnest(l.refs) r)
                OR l.chave = rx_lead_chave(p_telefone, NULL) LOOP
    IF rx_crm_esquecer(v_id, p_motivo, 'maria') THEN n := n + 1; END IF;
  END LOOP;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_crm_saiu_pela_maria(text, text, text) IS 'O 46 recebeu a saída: apaga a pessoa do CRM e das fontes do site, só com a crm_maria ligada (sql/274, DEC-486).';

-- (cópia do sql/134; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_maria_ref_telefone(p_ref text) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE v text;
BEGIN
  SELECT c.telefone INTO v FROM cadastro c WHERE c.cliente_id = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  SELECT h.telefone INTO v FROM chat_pedidos h WHERE h.codigo = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  IF p_ref ~ '^\d{1,18}$' THEN
    SELECT d.telefone INTO v FROM pedidos_demonstracao d WHERE d.id::text = p_ref;
    IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  END IF;
  -- sql/274 (DEC-486): o código do CRM.
  IF p_ref ~ '^LEAD-\d{6,18}$' THEN
    SELECT p.telefone INTO v FROM rx_crm_pessoas((SELECT l.id FROM crm_leads l WHERE l.codigo = p_ref)) p WHERE (p.l).codigo = p_ref;
    IF FOUND THEN RETURN COALESCE(v, ''); END IF;
    RETURN NULL;
  END IF;
  SELECT m.telefone INTO v FROM mini_teste m WHERE m.id::text = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_ref_telefone(text) IS 'O telefone da pessoa pelo código Desde o sql/274, também o LEAD- do CRM.';

-- (cópia do sql/250; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_maria_pessoa_saiu(p_chave text, p_corpo jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  v_sha text; v_conteudo text; v_antes text; v_ref text; v_motivo text; v_tel text; v_tel_sha text; k text;
  v_campos constant text[] := ARRAY['dados', 'evento_id', 'ocorrido_em', 'pessoa', 'ref_externa', 'tipo', 'versao'];
  r_campo constant jsonb := '{"erro": "campo"}';
BEGIN
  -- Desligado: sem o SHA-256 da chave, nada é conferido nem gravado (a Maria tenta de novo depois).
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_saida_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$' THEN RETURN jsonb_build_object('codigo', 503, 'corpo', '{"erro": "desligado"}'::jsonb); END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN
    RETURN jsonb_build_object('codigo', 401, 'corpo', '{"erro": "chave"}'::jsonb);
  END IF;
  IF (SELECT count(*) FROM maria_saiu_recebidos WHERE recebido_em > now() - interval '1 minute') >= 60 THEN
    RETURN jsonb_build_object('codigo', 429, 'corpo', '{"erro": "limite", "tente_depois_min": 1}'::jsonb);
  END IF;
  -- Os campos: exatamente os do contrato, nenhum a mais.
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 16384 THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "corpo"}');
  END IF;
  FOR k IN SELECT jsonb_object_keys(p_corpo) LOOP
    IF NOT k = ANY (v_campos) THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', k)); END IF;
  END LOOP;
  FOREACH k IN ARRAY v_campos LOOP
    IF NOT p_corpo ? k THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', k)); END IF;
  END LOOP;
  IF jsonb_typeof(p_corpo->'tipo') <> 'string' THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "tipo"}'); END IF;
  IF p_corpo->>'tipo' <> 'pessoa.saiu' THEN RETURN jsonb_build_object('codigo', 403, 'corpo', '{"erro": "tipo_nao_permitido"}'::jsonb); END IF;
  IF p_corpo->'versao' <> '1'::jsonb THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "versao"}'); END IF;
  IF jsonb_typeof(p_corpo->'evento_id') <> 'string' OR p_corpo->>'evento_id' !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "evento_id"}');
  END IF;
  IF jsonb_typeof(p_corpo->'ocorrido_em') <> 'string' OR p_corpo->>'ocorrido_em' !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
  END IF;
  BEGIN
    PERFORM (p_corpo->>'ocorrido_em')::timestamptz;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
  END;
  v_ref := btrim(p_corpo->>'ref_externa');
  IF jsonb_typeof(p_corpo->'ref_externa') <> 'string' OR btrim(v_ref) = '' OR length(v_ref) > 100 THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ref_externa"}');
  END IF;
  IF jsonb_typeof(p_corpo->'pessoa') <> 'object' OR (SELECT count(*) FROM jsonb_object_keys(p_corpo->'pessoa')) <> 1
     OR jsonb_typeof(p_corpo->'pessoa'->'telefone_hmac') IS DISTINCT FROM 'string' OR p_corpo#>>'{pessoa,telefone_hmac}' !~ '^[0-9a-f]{64}$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "pessoa"}');
  END IF;
  v_motivo := p_corpo#>>'{dados,motivo}';
  IF jsonb_typeof(p_corpo->'dados') <> 'object' OR (SELECT count(*) FROM jsonb_object_keys(p_corpo->'dados')) <> 1
     OR jsonb_typeof(p_corpo->'dados'->'motivo') IS DISTINCT FROM 'string' OR v_motivo NOT IN ('pare', 'esquecer') THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "dados"}');
  END IF;

  -- O repetido: o mesmo conteúdo é ignorado (200); outro conteúdo com o mesmo evento_id é recusado (409).
  v_conteudo := encode(sha256(convert_to(p_corpo::text, 'UTF8')), 'hex');
  PERFORM pg_advisory_xact_lock(hashtext('maria_saiu:' || (p_corpo->>'evento_id')));
  SELECT conteudo INTO v_antes FROM maria_saiu_recebidos WHERE evento_id = (p_corpo->>'evento_id')::uuid;
  IF FOUND THEN
    IF v_antes = v_conteudo THEN
      RETURN jsonb_build_object('codigo', 200, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', true));
    END IF;
    RETURN jsonb_build_object('codigo', 409, 'corpo', '{"erro": "evento_id_repetido"}'::jsonb);
  END IF;

  -- Achar a pessoa pelo código. O HMAC do telefone usa a chave da Maria, que a RXSync não tem: não serve para achar a
  -- pessoa e não é guardado (só entra no resumo do conteúdo). O código que a RXSync não conhece recebe 202 e nada muda.
  v_tel := rx_maria_ref_telefone(v_ref);
  INSERT INTO maria_saiu_recebidos (evento_id, conteudo, ref_externa, motivo, achou)
  VALUES ((p_corpo->>'evento_id')::uuid, v_conteudo, v_ref, v_motivo, v_tel IS NOT NULL);
  IF v_tel IS NOT NULL THEN
    INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', v_ref, v_motivo) ON CONFLICT (tipo, valor) DO NOTHING;
    v_tel_sha := rx_maria_telefone_sha(v_tel);
    IF v_tel_sha IS NOT NULL THEN
      INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('telefone', v_tel_sha, v_motivo) ON CONFLICT (tipo, valor) DO NOTHING;
    END IF;
    -- O que ainda ia à Maria sobre essa pessoa sai da fila, no estado próprio "saiu" (sem aviso: não é falha), e o
    -- pedido do chat dela não vira o alerta "a Maria não recebeu" (a rx_chat_atrasados pula quem já tem a marca).
    UPDATE chat_pedidos h SET atraso_avisado_em = now() WHERE h.codigo = v_ref AND h.atraso_avisado_em IS NULL;
    -- sql/250 (DEC-448): o mesmo número com ou sem o 9 é a mesma pessoa.
    UPDATE maria_saida s SET estado = 'saiu', corpo = NULL, fim_em = now()
     WHERE s.estado = 'pendente'
       AND (s.ref_externa = v_ref OR rx_maria_telefone_sha(s.corpo #>> '{pessoa,telefone}') = ANY (SELECT rx_maria_telefone_sha(f) FROM unnest(rx_maria_telefone_formas(v_tel)) f));
    -- sql/274 (DEC-486): com o CRM ligado, os dados da pessoa saem na hora. Se falhar, nada fica pela metade: a Maria tenta de novo.
    PERFORM rx_crm_saiu_pela_maria(v_ref, v_tel, v_motivo);
  END IF;
  DELETE FROM maria_saiu_recebidos WHERE recebido_em < now() - interval '90 days';
  RETURN jsonb_build_object('codigo', 202, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', false));
END $$;

-- ============================================================ 5) o estado (49)
CREATE OR REPLACE FUNCTION rx_crm_etapa_da_ref(p_ref text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_central_cfg('crm_maria') = 'SIM' THEN (SELECT l.etapa_codigo FROM crm_leads l
    WHERE l.cliente_id = p_ref OR p_ref = ANY (SELECT substr(r, 3) FROM unnest(l.refs) r) ORDER BY (l.cliente_id = p_ref) DESC NULLS LAST, l.id LIMIT 1) END;
$$;
COMMENT ON FUNCTION rx_crm_etapa_da_ref(text) IS 'A etapa do CRM para um código que a RXSync já mandou à Maria; nula com a crm_maria desligada (sql/274, DEC-486): as duas portas dizem a mesma etapa.';

CREATE OR REPLACE FUNCTION rx_crm_estado(p_codigo text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('tipo', 'lead', 'ref', l.codigo,
    'etapa', CASE WHEN l.relacao = 'cliente' THEN 'contratou' WHEN l.etapa_codigo = 'perdido' THEN 'encerrado' WHEN l.cliente_id IS NOT NULL THEN 'teste'
                  WHEN l.conversou_em IS NOT NULL THEN 'conversa' ELSE 'sem_resposta' END,
    'maria_ultimo', NULL, 'maria_ultimo_em', NULL, 'tem_conta', l.cliente_id IS NOT NULL, 'parou', false, 'relacao', l.relacao, 'etapa_codigo', l.etapa_codigo,
    'consultado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00')
    FROM crm_leads l WHERE l.codigo = p_codigo AND rx_central_cfg('crm_maria') = 'SIM' AND NOT l.so_jean AND NOT rx_maria_bloqueado(l.codigo, NULL);
$$;
COMMENT ON FUNCTION rx_crm_estado(text) IS 'O estado de um lead pelo LEAD-, com os mesmos campos dos outros códigos (sql/274, DEC-486). Quem usa: rx_maria_estado.';

-- (cópia do sql/260; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_maria_estado(p_tipo text, p_ref text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $$
DECLARE
  v_ref text := btrim(COALESCE(p_ref, '')); c cadastro; l record; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
  v_etapa text; v_aviso date; v_susp date; v_cob text := 'em_dia'; v_dias int; v_canc date; v_ult date; w record; m record;
  c2 cadastro; v_achou boolean := false; v_conversa boolean;   -- sql/260
  v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00';
BEGIN
  IF v_ref = '' OR length(v_ref) > 100 OR p_tipo NOT IN ('clinica', 'lead') THEN RETURN NULL; END IF;
  -- sql/274 (DEC-486): o código do CRM.
  IF p_tipo = 'lead' AND v_ref ~ '^LEAD-\d{6,18}$' THEN RETURN rx_crm_estado(v_ref); END IF;
  -- Só quem a Maria já conhece (Q-API-4): o código passou pela maria_saida e a pessoa não pediu para parar.
  IF NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.ref_externa = v_ref)
     OR rx_maria_bloqueado(v_ref, rx_maria_ref_telefone(v_ref))
     OR EXISTS (SELECT 1 FROM maria_saida s WHERE s.ref_externa = v_ref AND rx_maria_bloqueado(NULL, s.corpo #>> '{pessoa,telefone}')) THEN
    RETURN NULL;
  END IF;

  IF p_tipo = 'clinica' THEN
    SELECT * INTO c FROM cadastro x WHERE x.cliente_id = v_ref ORDER BY x.row_number LIMIT 1;
    IF NOT FOUND OR NOT rx_clinica_nos_totais(c) THEN RETURN NULL; END IF;
    v_etapa := CASE
      WHEN btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN 'Dados apagados'
      WHEN btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Excluir agora') THEN 'Cancelada'
      WHEN btrim(COALESCE(c.status, '')) = 'Teste encerrado' THEN 'Teste encerrado'
      WHEN btrim(COALESCE(c.status, '')) = 'Suspenso' THEN 'Suspensa'
      WHEN btrim(COALESCE(c.status, '')) = 'Congelado' THEN 'Congelada'
      WHEN btrim(COALESCE(c.status, '')) IN ('Lead sem aceite', 'Aguardando dados', 'Aceite registrado') THEN 'Aguardando dados'
      WHEN rx_teste_em_curso(c) THEN 'Em teste'
      WHEN btrim(COALESCE(c.data_golive, '')) <> '' THEN 'No ar'
      ELSE 'Em implantação' END;
    IF v_etapa = 'Dados apagados' THEN
      RETURN jsonb_build_object('tipo', 'clinica', 'ref', v_ref, 'etapa', v_etapa,
        'relacao', 'lead', 'etapa_codigo', 'perdido',   -- sql/260
        'consultado_em', v_agora);
    END IF;
    -- A cobrança (Q-API-3): só o estado e os dias, nunca o valor nem o link. O atraso conta do aviso de atraso que o 31
    -- grava no 5º dia (Cláusula 11.7) e some quando a clínica paga; a suspensão por atraso, do 10º dia.
    v_aviso := rx_maria_data(c.inadimplencia_aviso);
    v_susp := CASE WHEN btrim(COALESCE(c.status, '')) = 'Suspenso' AND lower(btrim(COALESCE(c.suspensao_motivo, ''))) IN ('', 'inadimplencia')
                   THEN rx_maria_data(c.suspenso_em) END;
    -- sql/256 (DEC-455): quem paga por fora do Asaas nunca está em atraso para a Maria (o 31 já não avisa nem suspende, DEC-223).
    IF upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM' THEN v_aviso := NULL; v_susp := NULL; END IF;
    IF lower(btrim(COALESCE(c.modalidade, ''))) <> 'contratado' AND v_aviso IS NULL AND v_susp IS NULL THEN
      v_cob := 'sem_cobranca';
    ELSIF v_aviso IS NOT NULL THEN
      v_cob := 'atrasada'; v_dias := GREATEST(5, v_hoje - v_aviso + 5);
    ELSIF v_susp IS NOT NULL THEN
      v_cob := 'atrasada'; v_dias := GREATEST(10, v_hoje - v_susp + 10);
    END IF;
    -- O cancelamento: o agendado (cancelar_em) ou o confirmado pelo painel e não anulado.
    v_canc := COALESCE(rx_maria_data(c.cancelar_em),
                       (SELECT (max(x.confirmado_em) AT TIME ZONE 'America/Sao_Paulo')::date FROM conta_exclusoes x
                         WHERE x.cliente_id = v_ref AND x.confirmado_em IS NOT NULL AND x.anulado_em IS NULL));
    SELECT u.dia INTO v_ult FROM uso_mensagens u WHERE u.cliente_id = v_ref AND COALESCE(u.recebidas, 0) > 0 ORDER BY u.dia DESC LIMIT 1;
    SELECT x.estado, x.desde INTO w FROM central_whatsapp x WHERE x.cliente_id = v_ref;
    RETURN jsonb_build_object(
      'tipo', 'clinica', 'ref', v_ref, 'etapa', v_etapa,
      'plano', rx_central_plano(c),
      'teste_fim', CASE WHEN lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' THEN to_char(rx_maria_data(c.trial_fim), 'YYYY-MM-DD') END,
      'whatsapp_conectado', COALESCE(w.estado = 'open', false),
      'whatsapp_desde', CASE WHEN w.estado IS NOT NULL THEN to_char(w.desde AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD') END,
      'no_ar_desde', to_char(rx_maria_data(c.data_golive), 'YYYY-MM-DD'),
      'cobranca', v_cob,
      'cobranca_dias_atraso', v_dias,
      'cancelamento_pedido', v_canc IS NOT NULL,
      'cancelamento_em', to_char(v_canc, 'YYYY-MM-DD'),
      'ultima_mensagem_ha_dias', v_hoje - v_ult,
      -- sql/260 (DEC-463): os códigos fixos, ao lado da etapa por extenso, que não muda.
      'relacao', COALESCE(rx_relacao(c), 'lead'),
      'etapa_codigo', COALESCE(rx_crm_etapa_da_ref(v_ref), rx_clinica_etapa_codigo(c)),   -- sql/274: a do CRM, quando ligado
      'consultado_em', v_agora);
  END IF;

  -- O lead: a etapa do funil da Central (rx_leads_funil, DEC-407), o que a Maria registrou por último, se tem conta e se
  -- parou. As refs do funil levam o prefixo da fonte (p-, t-, c- ou h-).
  SELECT f.etapa, f.motivo, f.cliente_id, f.marca_id, f.refs INTO l FROM rx_leads_funil() f
   WHERE EXISTS (SELECT 1 FROM unnest(f.refs) r WHERE substr(r, 3) = v_ref) LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  SELECT e.situacao, e.ocorrido_em INTO m FROM maria_lead_eventos e WHERE e.ref_externa = v_ref ORDER BY e.ocorrido_em DESC LIMIT 1;
  -- sql/260 (DEC-463): com a conta, os códigos são os da clínica. Sem ela, "conversa" só quando a pessoa respondeu à Maria
  -- ou o Jean marcou a conversa: a etapa por extenso vira "conversa" também quando só a Maria escreveu (sql/182).
  IF l.cliente_id IS NOT NULL THEN
    SELECT * INTO c2 FROM cadastro x WHERE x.cliente_id = l.cliente_id ORDER BY x.row_number LIMIT 1;
    v_achou := FOUND;
  END IF;
  v_conversa := EXISTS (SELECT 1 FROM maria_lead_eventos e JOIN unnest(l.refs) r ON substr(r, 3) = e.ref_externa
                         WHERE e.situacao IN ('respondeu', 'pediu_link', 'virou_teste'))
             OR (l.etapa = 'conversa' AND EXISTS (SELECT 1 FROM leads_marcas k WHERE k.id = l.marca_id AND k.por IS DISTINCT FROM 'maria'));
  RETURN jsonb_build_object(
    'tipo', 'lead', 'ref', v_ref, 'etapa', l.etapa,
    'maria_ultimo', m.situacao,
    'maria_ultimo_em', to_char(m.ocorrido_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || CASE WHEN m.ocorrido_em IS NOT NULL THEN '-03:00' END,
    'tem_conta', l.cliente_id IS NOT NULL,
    'parou', COALESCE(l.motivo = 'parou', false),
    'relacao', CASE WHEN v_achou THEN COALESCE(rx_relacao(c2), 'lead') ELSE 'lead' END,
    'etapa_codigo', CASE WHEN rx_crm_etapa_da_ref(v_ref) IS NOT NULL THEN rx_crm_etapa_da_ref(v_ref)   -- sql/274: a do CRM, quando ligado
                         WHEN v_achou THEN rx_clinica_etapa_codigo(c2)
                         WHEN l.etapa = 'encerrado' THEN 'perdido'
                         WHEN v_conversa THEN 'conversa'
                         ELSE 'chegou' END,
    'consultado_em', v_agora);
END $$;
REVOKE EXECUTE ON FUNCTION rx_maria_estado(text, text) FROM PUBLIC;

SELECT rx_leitura_liberar();
