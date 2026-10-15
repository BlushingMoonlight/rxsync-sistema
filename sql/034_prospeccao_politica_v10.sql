-- 034_prospeccao_politica_v10.sql
-- O que é: a Política de Privacidade v10 publicada no site (15/10/2026, rxsync #47) e o teste de balanceamento assinado
--   pelo Jean (encarregado; revisão jurídica: não feita). Antes de liberar as duas chaves, cada promessa da v10 que ainda
--   não era trava no banco passa a ser (DEC-083):
--   1. Órgãos públicos: lista fixa (rx_prosp_orgao_publico), conferida em toda busca, que a Central não tira.
--   2. A IA nunca diz ser uma pessoa: a resposta que diz (ou dá a entender) é barrada e a conversa passa para o Jean.
--   3. Sinal de vida do 52 (respostas e SAIR) e do 53 (prazos de guarda): sem sinal recente, o disparo para sozinho.
--   4. Telegram só com códigos: a legenda de uma foto ou o nome de um documento não vão mais no aviso.
--   5. Escopo amplo da v10: o prompt da IA fala de "empresas e profissionais que atendem com hora marcada".
--   No fim, prosp_politica_v10 e prosp_balanceamento = SIM. O disparo (prosp_disparo) continua NAO: só o Jean liga, pela
--   Central (nível 3).
-- Quem usa: workflows 50 (busca), 51 (lote, pelo rx_prosp_disparo_liberado), 52 (respostas, IA e sinal), 53 (rotina do dia
--   e sinal) e 04 (Central, tela inicial). Nenhum workflow muda.
-- Pode rodar de novo: sim (CREATE TABLE IF NOT EXISTS, CREATE OR REPLACE FUNCTION, UPDATE com o mesmo valor).
-- As funções copiadas do sql/032 (busca, resposta recebida, prompt, resultado da IA, rotina do dia) e do sql/033 (tela
-- inicial) só mudam no trecho marcado "sql/034". Um SQL futuro que mexer nelas precisa partir desta versão.

-- ============================================================ 3. sinal de vida do 52 e do 53

CREATE TABLE IF NOT EXISTS prosp_sinais (
  workflow   text        PRIMARY KEY CHECK (workflow IN ('52', '53')), -- 52 = rodada de 15 minutos; 53 = rotina do dia (limpeza)
  em         timestamptz NOT NULL                                      -- última vez que o workflow rodou (relógio da prospecção)
);
COMMENT ON TABLE prosp_sinais IS 'Sinal de vida dos workflows 52 e 53 da prospecção: sem sinal recente, o disparo para (sql/034, DEC-083).';
COMMENT ON COLUMN prosp_sinais.workflow IS '52 = rodada de 15 minutos (respostas, SAIR e IA); 53 = rotina do dia (prazos de guarda)';
COMMENT ON COLUMN prosp_sinais.em IS 'última vez que o workflow rodou (rx_prosp_agora)';

CREATE OR REPLACE FUNCTION rx_prosp_sinal(p_workflow text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO prosp_sinais (workflow, em) VALUES (p_workflow, rx_prosp_agora())
  ON CONFLICT (workflow) DO UPDATE SET em = EXCLUDED.em;
$$;

-- O motor está vivo? O 52 rodou nos últimos 30 minutos (a rodada é de 15) e o 53 fez a rotina do dia nas últimas 48 horas.
CREATE OR REPLACE FUNCTION rx_prosp_motor_vivo() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM prosp_sinais WHERE workflow = '52' AND em > rx_prosp_agora() - interval '30 minutes')
     AND EXISTS (SELECT 1 FROM prosp_sinais WHERE workflow = '53' AND em > rx_prosp_agora() - interval '48 hours');
$$;

-- O disparo só sai com as três chaves e o motor vivo (sem o 52, o SAIR não chegaria; sem o 53, nada seria apagado).
CREATE OR REPLACE FUNCTION rx_prosp_disparo_liberado() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_central_cfg('prosp_disparo') = 'SIM' AND rx_central_cfg('prosp_politica_v10') = 'SIM' AND rx_central_cfg('prosp_balanceamento') = 'SIM'
     AND rx_prosp_motor_vivo();
$$;

-- Leads esperando a IA (cópia do sql/032): a rodada de 15 minutos do 52 chama esta função; agora ela deixa o sinal do 52.
-- Deixou de ser STABLE (grava o sinal).
CREATE OR REPLACE FUNCTION rx_prosp_ia_pendentes() RETURNS TABLE (lead_id text, msg_id bigint) LANGUAGE plpgsql AS $$
BEGIN
  PERFORM rx_prosp_sinal('52');   -- sql/034
  RETURN QUERY
  SELECT l.id, (SELECT max(m.id) FROM prosp_mensagens m WHERE m.lead_id = l.id AND m.direcao = 'entrou')
    FROM prosp_leads l
   WHERE rx_central_cfg('prosp_ia') = 'SIM' AND l.ia_pendente_desde < rx_prosp_agora() - interval '1 minute'
     AND l.situacao IN ('respondeu', 'positivo') AND l.assumido_em IS NULL
     AND (l.ia_trabalhando_desde IS NULL OR l.ia_trabalhando_desde < rx_prosp_agora() - interval '3 minutes')
   ORDER BY l.ia_pendente_desde LIMIT 10;
END $$;

CREATE OR REPLACE FUNCTION rx_prosp_rotina_dia() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ontem date := rx_prosp_hoje() - 1; v_foto int; v_limpo jsonb; s jsonb;
BEGIN
  v_foto := rx_prosp_foto_dia(v_ontem);
  v_limpo := rx_prosp_limpar();
  PERFORM rx_prosp_sinal('53');   -- sinal de vida do 53: a limpeza rodou (sql/034)
  SELECT jsonb_object_agg(k, v) INTO s FROM (
    SELECT e.key AS k, sum(e.value::numeric) AS v FROM prosp_indicadores_dia i, jsonb_each_text(i.numeros->'total') e WHERE i.dia = v_ontem GROUP BY 1) t;
  IF COALESCE((s->>'enviados')::int, 0) + COALESCE((s->>'responderam')::int, 0) + COALESCE((s->>'followups')::int, 0) > 0 THEN
    PERFORM rx_prosp_aviso('📊 Prospecção, ' || to_char(v_ontem, 'DD/MM') || ': ' || COALESCE(s->>'enviados', '0') || ' abordagens, '
      || COALESCE(s->>'followups', '0') || ' follow-ups, ' || COALESCE(s->>'entregues', '0') || ' entregues, ' || COALESCE(s->>'responderam', '0') || ' responderam, '
      || COALESCE(s->>'positivas', '0') || ' positivas, ' || COALESCE(s->>'cadastros', '0') || ' cadastros, ' || COALESCE(s->>'sairam', '0') || ' pediram para sair.');
  END IF;
  RETURN jsonb_build_object('foto', v_foto, 'limpeza', v_limpo);
END $$;

-- Tela inicial (cópia do sql/033) com o sinal de vida: "motor" diz se o disparo pode sair e quando o 52 e o 53 rodaram.
CREATE OR REPLACE FUNCTION rx_prosp_resumo_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'ultimos_7_dias', rx_prosp_relatorio(jsonb_build_object('de', (rx_prosp_hoje() - 6)::text, 'nivel', 'campanha'))->'linhas',
    'para_aprovar', (SELECT count(*) FROM prosp_leads WHERE situacao = 'para_aprovar'),
    'com_voce', (SELECT count(*) FROM prosp_leads WHERE situacao = 'com_voce'),
    'na_fila', (SELECT count(*) FROM prosp_leads WHERE situacao = 'na_fila'),
    'avisos_na_fila', (SELECT count(*) FROM prosp_avisos WHERE enviado_em IS NULL AND tentativas < 5),
    'disparo_liberado', rx_prosp_disparo_liberado(),
    'custos', (SELECT COALESCE(jsonb_object_agg(tipo, jsonb_build_object('valor', valor, 'descricao', descricao, 'atualizado_em', atualizado_em)), '{}') FROM prosp_custos),
    'motor', jsonb_build_object('vivo', rx_prosp_motor_vivo(),                                     -- sql/034
      'sinal_52', (SELECT em FROM prosp_sinais WHERE workflow = '52'), 'sinal_53', (SELECT em FROM prosp_sinais WHERE workflow = '53')));
$$;

-- ============================================================ 1. órgãos públicos (lista fixa)

-- Nome ou categoria do Maps de órgão público. Lista fixa: muda só por SQL (a Central não tira nenhuma). Compara palavras
-- inteiras, sem acento e em minúsculas (rx_texto_busca), como as palavras que excluem do conjunto.
CREATE OR REPLACE FUNCTION rx_prosp_orgao_publico(p_nome text, p_tipos text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT EXISTS (SELECT 1 FROM unnest(ARRAY[
      'prefeitura', 'prefeitura municipal', 'secretaria municipal', 'secretaria estadual', 'secretaria de saude', 'secretaria da saude',
      'ministerio', 'governo', 'orgao governamental', 'orgao publico', 'escritorio do governo', 'government office', 'city government office',
      'camara municipal', 'camara dos vereadores', 'assembleia legislativa', 'tribunal', 'forum', 'defensoria', 'ministerio publico', 'procuradoria',
      'policia', 'delegacia', 'corpo de bombeiros', 'detran', 'inss', 'receita federal', 'cartorio eleitoral',
      'sus', 'ubs', 'unidade basica', 'posto de saude', 'centro de saude', 'upa', 'caps', 'samu', 'policlinica municipal',
      'hospital municipal', 'hospital estadual', 'hospital federal', 'hospital universitario', 'hospital regional', 'hospital publico',
      'universidade federal', 'universidade estadual', 'instituto federal', 'escola municipal', 'escola estadual', 'creche municipal',
      'cras', 'creas', 'conselho tutelar', 'autarquia', 'fundacao municipal', 'consorcio intermunicipal']) w
    WHERE (' ' || rx_texto_busca(COALESCE(p_nome, '') || ' ' || COALESCE(p_tipos, '')) || ' ') LIKE ('% ' || w || ' %'));
$$;

CREATE OR REPLACE FUNCTION rx_prosp_busca_gravar(p_busca bigint, p_resultados jsonb, p_falhou boolean) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  b prosp_buscas; j prosp_conjuntos; cfg jsonb; bu jsonb; q jsonb; ex jsonb; p jsonb; r jsonb; tel jsonb; c jsonb := '{}';
  v_tel text; v_origem text; v_nome text; v_tipo text; v_tipos text; v_nota numeric; v_av int; v_site text; v_pontos numeric;
  v_cidade text; v_bairro text; v_end text; v_vistos text[] := '{}'; v_sit text; v_motivo text; v_redes text[]; v_wame text;
  v_qtd int := 0; agora timestamptz := rx_prosp_agora(); v_termo text;
BEGIN
  SELECT * INTO b FROM prosp_buscas WHERE id = p_busca FOR UPDATE;
  IF b.id IS NULL OR b.situacao <> 'rodando' THEN RETURN jsonb_build_object('ok', false); END IF;
  IF COALESCE(p_falhou, false) OR jsonb_typeof(p_resultados) <> 'array' THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora, rodando_desde = NULL,
      creditos = creditos + 1, contagens = rx_prosp_mais(contagens, 'paginas_com_erro') WHERE id = b.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: busca ' || b.id || ' do conjunto ' || b.conjunto_id || ' falhou no SerpAPI.');
    RETURN jsonb_build_object('ok', false);
  END IF;
  SELECT * INTO j FROM prosp_conjuntos WHERE id = b.conjunto_id;
  cfg := (SELECT config FROM prosp_versoes WHERE tipo = 'conjunto' AND objeto_id = j.id AND versao = b.versao);
  bu := cfg->'busca'; q := cfg->'qualificacao'; ex := cfg->'exclusoes'; p := q->'pesos';
  v_termo := rx_texto_busca(b.termo);
  -- Redes: o mesmo nome em N ou mais endereços nesta página ou já guardado neste conjunto.
  SELECT COALESCE(array_agg(n), '{}') INTO v_redes FROM (
    SELECT n FROM (SELECT rx_texto_busca(x->>'titulo') AS n FROM jsonb_array_elements(p_resultados) x
                   UNION ALL SELECT rx_texto_busca(nome) FROM prosp_leads WHERE conjunto_id = j.id) t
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
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(bu->'palavras_excluem') x WHERE (' ' || rx_texto_busca(v_nome || ' ' || v_tipos) || ' ') LIKE ('% ' || rx_texto_busca(x) || ' %')) THEN 'palavra'
      WHEN bu->>'tem_site' = 'sim' AND v_site = '' THEN 'site'
      WHEN bu->>'tem_site' = 'nao' AND v_site <> '' AND v_wame IS NULL THEN 'site'
      WHEN rx_texto_busca(v_nome) = ANY (v_redes)
        OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(ex->'redes_palavras') x WHERE (' ' || rx_texto_busca(v_nome) || ' ') LIKE ('% ' || rx_texto_busca(x) || ' %')) THEN 'rede'
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(ex->'concorrentes') x WHERE position(rx_texto_busca(x) IN rx_texto_busca(v_nome)) > 0 OR position(lower(x) IN v_site) > 0) THEN 'concorrente'
      WHEN v_tel = ANY (v_vistos) THEN 'repetido'
      WHEN EXISTS (SELECT 1 FROM prosp_leads WHERE telefone = v_tel OR (COALESCE(r->>'place_id', '') <> '' AND place_id = r->>'place_id')) THEN 'ja_na_base'
    END;
    IF v_motivo IS NULL THEN v_motivo := rx_prosp_tel_excluido(v_tel); END IF;
    IF v_motivo IS NULL AND EXISTS (SELECT 1 FROM prosp_abordados WHERE resumo = rx_prosp_tel_resumo(v_tel)
                                     AND ultima > rx_prosp_hoje() - (ex->>'outra_campanha_dias')::int) THEN v_motivo := 'abordado'; END IF;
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
    v_sit := CASE WHEN (q->>'revisao_manual')::boolean OR (tel->>'sit' = 'revisar' AND q->>'revisar_numero' = 'manual') THEN 'para_aprovar' ELSE 'na_fila' END;
    INSERT INTO prosp_leads (id, campanha_id, conjunto_id, numero_id, busca_id, place_id, nome, telefone, cidade, bairro, nicho, nota, avaliacoes,
                             categoria, pontos, situacao, numero_revisar, origem_telefone, criado_em, apagar_em)
    VALUES (rx_prosp_codigo_lead(), j.campanha_id, j.id, j.numero_id, b.id, NULLIF(left(COALESCE(r->>'place_id', ''), 200), ''), v_nome, v_tel,
            v_cidade, v_bairro, left(b.termo, 60), v_nota, v_av, v_tipo, round(v_pontos)::int, v_sit, tel->>'sit' = 'revisar', v_origem,
            agora, rx_prosp_hoje() + 90)
    ON CONFLICT DO NOTHING;
    IF FOUND THEN c := rx_prosp_mais(c, 'novos'); v_vistos := v_vistos || v_tel; ELSE c := rx_prosp_mais(c, 'ja_na_base'); END IF;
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

-- ============================================================ 4. Telegram só com códigos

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
  IF l.id IS NULL THEN RETURN jsonb_build_object('ok', true, 'ignorado', 'desconhecido'); END IF;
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
    apagar_em = GREATEST(COALESCE(apagar_em, rx_prosp_hoje()), rx_prosp_hoje() + 180)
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
  -- Quem já saiu, recusou, virou cadastro ou está com o Jean: só grava.
  IF l.situacao NOT IN ('respondeu', 'positivo') OR l.assumido_em IS NOT NULL THEN RETURN jsonb_build_object('ok', true, 'gravada', 'lead'); END IF;
  -- Áudio, imagem ou documento: a IA não lê; passa para o Jean.
  IF v_tipo <> 'texto' THEN
    UPDATE prosp_leads SET situacao = 'com_voce', ia_pendente_desde = NULL, pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    -- No Telegram, só o tipo (a legenda de uma foto ou o nome de um documento podem ter nome ou telefone; sql/034).
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: mandou ' || CASE v_tipo WHEN 'audio' THEN 'um áudio' WHEN 'imagem' THEN 'uma imagem' WHEN 'documento' THEN 'um documento' ELSE 'uma mensagem que não é texto' END || '; a conversa passou para você.');
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead');
  END IF;
  -- IA desligada (chave ou campanha): avisa a primeira resposta e a conversa fica com o Jean.
  IF rx_central_cfg('prosp_ia') <> 'SIM' OR NOT COALESCE((camp #>> '{ia,ligada}')::boolean, true) THEN
    IF l.respondeu_em = agora THEN PERFORM rx_prosp_avisar_lead(l, '', '💬 Prospecção: respondeu (a IA está desligada; responda pelo celular do número).'); END IF;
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

-- ============================================================ 2 e 5. IA: escopo amplo e nunca dizer que é uma pessoa

-- A resposta diz (ou dá a entender) que é uma pessoa? Conservadora: na dúvida, barra (a conversa passa para o Jean).
-- Antes, tira a negação honesta ("não sou uma pessoa"), que a IA usa quando perguntam.
CREATE OR REPLACE FUNCTION rx_prosp_diz_ser_pessoa(p_texto text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(rx_texto_busca(COALESCE(p_texto, '')), '\mnao (sou )?(uma |um )?(pessoa|humana|humano|gente)\M', ' ', 'g') ~ ('(\m(eu )?sou (uma |um )?(pessoa|humana|humano|gente|atendente humana?|funcionaria|funcionario|vendedora|vendedor|consultora|consultor)\M'
    || '|\mnao sou (uma |um )?(robo|bot|ia|inteligencia artificial|assistente virtual|maquina|programa|automatica|automatico)\M'
    || '|\m(pessoa|gente) de verdade\M|\mser humano\M|\msou real\M)');
$$;

CREATE OR REPLACE FUNCTION rx_prosp_prompt(camp jsonb, an jsonb) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE ia jsonb := camp->'ia'; v text;
BEGIN
  IF COALESCE(an->>'prompt_proprio', '') <> '' THEN
    v := an->>'prompt_proprio';
  ELSE
    v := 'Você é a assistente virtual da ' || (camp->>'marca') || '. Você conversa pelo WhatsApp com empresas e profissionais que atendem com hora marcada (como clínicas, consultórios e salões) que receberam '
      || 'uma mensagem nossa e responderam.' || E'\n\nO que oferecemos:\n' || (camp->>'produto')
      || E'\n\nSeu objetivo: ' || COALESCE(ia->>'objetivo_texto', '') || '.'
      || E'\nTom: ' || COALESCE(ia->>'tom', '') || '.'
      || CASE WHEN jsonb_array_length(COALESCE(ia->'objecoes', '[]')) > 0 THEN E'\n\nComo responder às objeções:\n- ' || (SELECT string_agg(x, E'\n- ') FROM jsonb_array_elements_text(ia->'objecoes') x) ELSE '' END
      || E'\n\nPasse a conversa para uma pessoa da equipe ' || COALESCE(ia->>'passar_para_voce', 'quando pedirem uma pessoa') || '.'
      || CASE WHEN COALESCE(camp->>'link_agenda', '') <> '' THEN E'\nSe quiserem conversar com uma pessoa, ofereça a agenda: ' || (camp->>'link_agenda') ELSE '' END;
  END IF;
  RETURN v || E'\n\nREGRAS QUE NUNCA MUDAM:'
    || E'\n- Você é uma assistente virtual (inteligência artificial). Nunca diga nem dê a entender que é uma pessoa. Se perguntarem, diga que é a assistente virtual.'
    || E'\n- Preços oficiais (nunca dê outro preço, desconto ou condição): Essencial R$ ' || rx_preco_oficial('essencial', 'mensal', '') || '/mês ou, no plano anual, R$ '
    || rx_preco_oficial('essencial', 'anual', 'parcelado') || '/mês (R$ ' || rx_preco_oficial('essencial', 'anual', 'avista') || ' à vista); Gestão R$ '
    || rx_preco_oficial('gestao', 'mensal', '') || '/mês ou, no plano anual, R$ ' || rx_preco_oficial('gestao', 'anual', 'parcelado') || '/mês (R$ '
    || rx_preco_oficial('gestao', 'anual', 'avista') || ' à vista). Enterprise: sob consulta (passe para uma pessoa).'
    || E'\n- Link: só o link de contratação que vem nos dados do contato. Nenhum outro link.'
    || E'\n- Nunca diga: ' || (SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(ia->'nunca_dizer', '[]')) x) || '.'
    || E'\n- Escrita: ' || COALESCE((SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(ia->'regras_escrita', '[]')) x), '') || '. No máximo '
    || COALESCE(ia->>'tamanho_max', '350') || ' letras.'
    || E'\n- Se a pessoa pedir para não receber mais mensagens, responda só [SAIR].'
    || E'\n- No fim da resposta, quando couber, ponha UMA marca: [INTERESSE] quando mostrar interesse; [FECHOU] quando disser que vai contratar ou pedir o link;'
    || ' [HUMANO] quando pedir uma pessoa ou quando a conversa precisar de uma pessoa; [RECUSOU] quando recusar. A marca não aparece para a pessoa.';
END $$;

CREATE OR REPLACE FUNCTION rx_prosp_ia_resultado(p_lead text, p_prompt bigint, p_resposta jsonb, p_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  l prosp_leads; camp jsonb; an jsonb; v_txt text; v_bruto text; v_max int; v_in int; v_out int; v_marca text := ''; v_env jsonb; agora timestamptz := rx_prosp_agora();
  v_corte int;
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
  v_marca := CASE WHEN v_bruto ~* '\[SAIR\]' THEN 'SAIR' WHEN v_bruto ~* '\[RECUSOU\]' THEN 'RECUSOU' WHEN v_bruto ~* '\[HUMANO\]' THEN 'HUMANO'
                  WHEN v_bruto ~* '\[FECHOU\]' THEN 'FECHOU' WHEN v_bruto ~* '\[INTERESSE\]' THEN 'INTERESSE' ELSE '' END;
  -- Limpeza: tira as marcas e qualquer link que não seja do rxsync.com.br; corta no tamanho da campanha, no fim de frase.
  v_txt := regexp_replace(v_bruto, '\[(SAIR|RECUSOU|HUMANO|FECHOU|INTERESSE)\]', '', 'gi');
  v_txt := regexp_replace(v_txt, '(https?://|www\.)(?!(www\.)?rxsync\.com\.br)[^[:space:]]+', '', 'gi');
  v_txt := btrim(regexp_replace(regexp_replace(v_txt, '[ \t]{2,}', ' ', 'g'), '\n{3,}', E'\n\n', 'g'));
  v_max := LEAST(COALESCE((camp #>> '{ia,tamanho_max}')::int, 350), (rx_prosp_travas()->>'resposta_max')::int);
  IF length(v_txt) > v_max THEN
    v_corte := length(substring(left(v_txt, v_max) from '^(.*[.!?])'));
    v_txt := CASE WHEN v_corte >= v_max / 2 THEN left(v_txt, v_corte) ELSE left(v_txt, v_max) END;
  END IF;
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
  v_env := rx_prosp_reservar(l, 'ia', v_txt, p_prompt, v_in, v_out);
  RETURN jsonb_build_object('marca', v_marca, 'envio', v_env);
END $$;

-- ============================================================ chaves (DEC-072): Política v10 publicada e balanceamento assinado

-- O disparo continua desligado: prosp_disparo não muda aqui (só o Jean liga, pela Central, nível 3).
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('prosp_politica_v10', 'prosp_balanceamento') AND valor IS DISTINCT FROM 'SIM';
