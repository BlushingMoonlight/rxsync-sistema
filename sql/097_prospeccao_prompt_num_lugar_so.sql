-- sql/097: o prompt da IA da prospecção num lugar só (DEC-211, etapa E3 da prospecção mais simples).
-- O que é:
--   1) sai o prompt próprio do anúncio: vale um prompt por campanha (o texto da campanha, ou o montado pelos campos), com
--      as regras fixas sempre no fim (rx_prosp_regras_fixas, que não muda). rx_prosp_prompt_base e rx_prosp_prompt_alvo
--      ignoram o anúncio; rx_prosp_salvar, rx_prosp_padrao e rx_prosp_validar não guardam mais o prompt_proprio (e o tiram
--      das configurações antigas ao salvar);
--   2) para ANTES de mudar qualquer coisa se algum anúncio que não está encerrado tiver um prompt próprio: aí o Jean decide
--      se o texto vira o da campanha (a mensagem do erro diz quantos e quais);
--   3) prosp_prompt_ver com versoes = SIM devolve as versões do texto do prompt da campanha, para a página Prompt da IA
--      mostrar e "Voltar a esta versão" (que salva pela prosp_campanha_salvar de sempre e vira uma versão nova). Não é ação
--      nova: o Porteiro do 04, a rx_central e o assistente da Central não mudam;
--   4) o "Testar conversa" (prosp_simular) usa só a campanha.
-- Quem usa: workflow 04 (Central) e o pedido à IA das respostas (rx_prosp_ia_preparar, chamada pelo workflow 52, que não
--   muda: ela já usa a rx_prosp_prompt). A segurança não muda (regras fixas, barreiras de pessoa e de preço).
-- Pode rodar de novo: sim (CREATE OR REPLACE; a conferência do item 2 não acha nada na segunda vez).
-- Funções copiadas (só os trechos marcados "sql/097" ou as linhas tiradas mudam; um SQL futuro parte desta versão):
--   rx_prosp_prompt_base, rx_prosp_prompt_alvo e rx_central_prosp_prompt (do sql/041), rx_prosp_salvar (do sql/036),
--   rx_prosp_padrao e rx_prosp_validar (do sql/095).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 2) anúncio com prompt próprio: para e o Jean decide

DO $$
DECLARE v_lista text;
BEGIN
  SELECT string_agg(a.id || ' (' || a.nome || ')', ', ' ORDER BY a.id) INTO v_lista
    FROM prosp_anuncios a JOIN prosp_versoes v ON v.tipo = 'anuncio' AND v.objeto_id = a.id AND v.versao = a.versao
   WHERE a.situacao <> 'encerrado' AND COALESCE(v.config->>'prompt_proprio', '') <> '';
  IF v_lista IS NOT NULL THEN
    RAISE EXCEPTION 'sql/097 parado: estes anúncios têm prompt próprio: %. Decida se o texto vira o "Texto do prompt" da campanha (ou encerre o anúncio) antes de aplicar.', v_lista;
  END IF;
END $$;

-- ============================================================ funções copiadas

CREATE OR REPLACE FUNCTION rx_prosp_prompt_base(camp jsonb, an jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  -- sql/097 (DEC-211): um prompt por campanha. O anúncio não tem mais prompt próprio (o parâmetro fica para quem já chama).
  SELECT CASE WHEN COALESCE(camp #>> '{ia,prompt_texto}', '') <> '' THEN jsonb_build_object('texto', camp #>> '{ia,prompt_texto}', 'origem', 'campanha')
              ELSE jsonb_build_object('texto', rx_prosp_prompt_montado(camp), 'origem', 'montado') END;
$$;
CREATE OR REPLACE FUNCTION rx_prosp_prompt_alvo(d jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE camp jsonb; r jsonb := COALESCE(d->'rascunho', '{}');
BEGIN
  camp := rx_prosp_config('campanha', COALESCE(d->>'campanha_id', ''));
  IF camp IS NULL THEN RETURN NULL; END IF;
  IF jsonb_typeof(r->'ia') = 'object' THEN camp := jsonb_set(camp, '{ia}', COALESCE(camp->'ia', '{}') || (r->'ia')); END IF;
  -- sql/097 (DEC-211): só a campanha; o anúncio não tem mais prompt próprio.
  RETURN jsonb_build_object('campanha', camp, 'anuncio', '{}'::jsonb);
END $$;
CREATE OR REPLACE FUNCTION rx_central_prosp_prompt(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE alvo jsonb; camp jsonb; an jsonb; b jsonb; v_prompt text; v_hist jsonb := '[]'; m jsonb; n int := 0; v_id bigint; v_usadas int;
        v_contato text; ct jsonb := COALESCE(d->'contato', '{}');
BEGIN
  IF rx_central_cfg('tela_prospeccao') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_prospeccao', 'mensagem', 'A prospecção está desligada na Central.'));
  END IF;
  IF p_acao = 'prosp_prompt_texto' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'texto',
      (SELECT texto FROM prosp_prompts WHERE id = CASE WHEN COALESCE(d->>'prompt_id', '') ~ '^\d{1,12}$' THEN (d->>'prompt_id')::bigint END)));
  END IF;
  alvo := rx_prosp_prompt_alvo(d);
  IF alvo IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Campanha ou anúncio não encontrado.')); END IF;
  camp := alvo->'campanha'; an := alvo->'anuncio';
  b := rx_prosp_prompt_base(camp, an);
  -- sql/097 (DEC-211): as versões do texto do prompt da campanha (para "Voltar a esta versão" na página Prompt da IA).
  IF p_acao = 'prosp_prompt_ver' AND COALESCE(d->>'versoes', '') = 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'versoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'versao', v.versao, 'criada_em', v.criada_em, 'criada_por', v.criada_por, 'motivo', v.motivo,
        'texto', COALESCE(v.config #>> '{ia,prompt_texto}', ''),
        'montado', COALESCE(v.config #>> '{ia,prompt_texto}', '') = '') ORDER BY v.versao DESC), '[]')
      FROM prosp_versoes v WHERE v.tipo = 'campanha' AND v.objeto_id = d->>'campanha_id')));
  END IF;
  IF p_acao = 'prosp_prompt_ver' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'editavel', b, 'montado', rx_prosp_prompt_montado(camp), 'fixas', ltrim(rx_prosp_regras_fixas(camp), E'\n'),
      'completo', rx_prosp_prompt(camp, an),
      'contato_modelo', rx_prosp_contato_texto('[negócio]', '[nicho]', '[cidade]', '[código do contato]'),
      'modelo', rx_prosp_modelo_ia(), 'max_tokens', 400, 'memoria', 20,
      'aviso', '"Nunca diga", "Escrita" e o tamanho, dentro das regras fixas, vêm dos campos da campanha; os preços, dos preços oficiais.'));
  END IF;
  -- prosp_simular: a conversa de teste fica só na página; aqui só passa para montar o pedido.
  IF rx_central_cfg('editar_prospeccao') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'editar_prospeccao', 'mensagem', 'As edições da prospecção estão desligadas.'));
  END IF;
  SELECT count(*) INTO v_usadas FROM central_registro WHERE evento = 'prosp_simulacao' AND quando > date_trunc('day', now() AT TIME ZONE 'America/Sao_Paulo') AT TIME ZONE 'America/Sao_Paulo';
  IF v_usadas >= 100 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram 100 respostas de teste hoje. Tente amanhã.'));
  END IF;
  IF jsonb_typeof(d->'historico') <> 'array' OR jsonb_array_length(d->'historico') NOT BETWEEN 1 AND 30 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A conversa de teste precisa ter de 1 a 30 mensagens.'));
  END IF;
  FOR m IN SELECT x FROM jsonb_array_elements(d->'historico') x LOOP
    IF COALESCE(m->>'role', '') NOT IN ('user', 'assistant') OR length(COALESCE(m->>'content', '')) NOT BETWEEN 1 AND 600 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Cada mensagem de teste tem de 1 a 600 letras.'));
    END IF;
    IF m->>'role' = 'user' THEN n := n + 1; END IF;
    v_hist := v_hist || jsonb_build_array(jsonb_build_object('role', m->>'role', 'content', m->>'content'));
  END LOOP;
  IF n > 15 OR (d->'historico'->-1->>'role') <> 'user' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'No máximo 15 mensagens do contato, e a última precisa ser dele.'));
  END IF;
  v_prompt := rx_prosp_prompt(camp, an);
  v_contato := rx_prosp_contato_texto(left(btrim(COALESCE(NULLIF(ct->>'nome', ''), 'Clínica Exemplo')), 80), left(btrim(COALESCE(ct->>'nicho', '')), 60),
                                      left(btrim(COALESCE(ct->>'cidade', '')), 60), 'PX-TESTE');
  INSERT INTO prosp_simulacoes (campanha_id, anuncio_id, pedido, sessao_id)
  VALUES (d->>'campanha_id', '', rx_prosp_ia_pedido(v_prompt, v_contato, v_hist), p_sessao) RETURNING id INTO v_id;
  PERFORM rx_central_registrar('prosp_simulacao', jsonb_build_object('campanha', d->>'campanha_id', 'origem', b->>'origem'), p_ip, p_nav, p_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'origem', b->>'origem'), 'pedido_simulacao', v_id);
END $$;

CREATE OR REPLACE FUNCTION rx_prosp_salvar(p_tipo text, d jsonb, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_id text := btrim(COALESCE(d->>'id', '')); v_nome text := btrim(COALESCE(d->>'nome', '')); o jsonb; v jsonb; v_cfg jsonb; v_antes jsonb;
  v_pai text; v_camp jsonb; v_num int; v_versao int;
BEGIN
  IF length(v_nome) NOT BETWEEN 3 AND 80 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Nome: de 3 a 80 letras.'); END IF;
  IF p_tipo = 'conjunto' AND jsonb_typeof(d->'config') = 'object' AND (d->'config' ? 'busca' OR d->'config' ? 'qualificacao') THEN   -- sql/036
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta página é de antes dos Públicos: atualize a página (a busca agora fica em Prospecção › Públicos).');
  END IF;
  IF v_id <> '' THEN
    o := rx_prosp_obj(p_tipo, v_id);
    IF o IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Não encontrei ' || v_id || '.'); END IF;
    IF o->>'situacao' = 'encerrada' OR o->>'situacao' = 'encerrado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', v_id || ' está encerrado: duplique para usar de novo.'); END IF;
    IF o->>'situacao' = 'arquivado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', v_id || ' está arquivado: duplique para usar de novo.'); END IF;
    v_pai := o->>'pai';
  ELSE
    v_pai := btrim(COALESCE(d->>CASE p_tipo WHEN 'conjunto' THEN 'campanha_id' WHEN 'anuncio' THEN 'conjunto_id' ELSE 'x' END, ''));
  END IF;
  IF p_tipo = 'conjunto' THEN
    IF rx_prosp_obj('campanha', v_pai) IS NULL OR rx_prosp_obj('campanha', v_pai)->>'situacao' = 'encerrada' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Campanha não encontrada ou encerrada.'); END IF;
    IF COALESCE(d->>'numero_id', '') <> '' THEN
      SELECT id INTO v_num FROM prosp_numeros WHERE id = CASE WHEN d->>'numero_id' ~ '^\d{1,9}$' THEN (d->>'numero_id')::int END AND situacao <> 'apagado';
      IF v_num IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Número de WhatsApp não encontrado (ou apagado).'); END IF;
    END IF;
  ELSIF p_tipo = 'anuncio' THEN
    IF rx_prosp_obj('conjunto', v_pai) IS NULL OR rx_prosp_obj('conjunto', v_pai)->>'situacao' = 'encerrado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Conjunto não encontrado ou encerrado.'); END IF;
    v_camp := rx_prosp_config('campanha', rx_prosp_obj('conjunto', v_pai)->>'pai');
  END IF;
  v := rx_prosp_validar(p_tipo, d->'config', v_camp);
  IF jsonb_array_length(v->'erros') > 0 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Confira: ' || (SELECT string_agg(x, ' ') FROM jsonb_array_elements_text(v->'erros') x), 'erros', v->'erros');
  END IF;
  v_cfg := v->'config';
  IF v_id = '' THEN
    v_id := CASE p_tipo WHEN 'campanha' THEN 'CMP-' || lpad(nextval('prosp_seq_campanha')::text, 4, '0')
                        WHEN 'conjunto' THEN 'CJ-' || lpad(nextval('prosp_seq_conjunto')::text, 4, '0')
                        WHEN 'publico' THEN 'PB-' || lpad(nextval('prosp_seq_publico')::text, 4, '0')   -- sql/036
                        ELSE 'AN-' || lpad(nextval('prosp_seq_anuncio')::text, 4, '0') END;
    IF p_tipo = 'campanha' THEN INSERT INTO prosp_campanhas (id, nome) VALUES (v_id, v_nome);
    ELSIF p_tipo = 'conjunto' THEN INSERT INTO prosp_conjuntos (id, campanha_id, nome, numero_id) VALUES (v_id, v_pai, v_nome, v_num);
    ELSIF p_tipo = 'publico' THEN INSERT INTO prosp_publicos (id, nome) VALUES (v_id, v_nome);   -- sql/036
    ELSE INSERT INTO prosp_anuncios (id, conjunto_id, nome) VALUES (v_id, v_pai, v_nome); END IF;
    v_versao := 1;
  ELSE
    v_antes := rx_prosp_config(p_tipo, v_id);
    IF v_antes = v_cfg AND o->>'nome' = v_nome AND (p_tipo <> 'conjunto' OR (o->>'numero_id')::int IS NOT DISTINCT FROM v_num) THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Nada mudou.');
    END IF;
    v_versao := (o->>'versao')::int + 1;
    IF p_tipo = 'campanha' THEN UPDATE prosp_campanhas SET nome = v_nome, versao = v_versao, atualizada_em = now() WHERE id = v_id;
    ELSIF p_tipo = 'conjunto' THEN UPDATE prosp_conjuntos SET nome = v_nome, versao = v_versao, numero_id = v_num, atualizado_em = now() WHERE id = v_id;
    ELSIF p_tipo = 'publico' THEN UPDATE prosp_publicos SET nome = v_nome, versao = v_versao, atualizado_em = now() WHERE id = v_id;   -- sql/036
    ELSE UPDATE prosp_anuncios SET nome = v_nome, versao = v_versao, atualizado_em = now() WHERE id = v_id; END IF;
  END IF;
  INSERT INTO prosp_versoes (tipo, objeto_id, versao, config, motivo, criada_por)
  VALUES (p_tipo, v_id, v_versao, v_cfg, left(btrim(COALESCE(d->>'motivo', '')), 300), left(COALESCE(p_nav, ''), 80));
  RETURN jsonb_build_object('ok', true, 'id', v_id, 'versao', v_versao, 'mudancas', rx_prosp_diferenca(v_antes, v_cfg));
END $$;

CREATE OR REPLACE FUNCTION rx_prosp_padrao(p_tipo text) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_tipo
  WHEN 'campanha' THEN jsonb_build_object(
    'marca', '', 'produto', '', 'objetivo', 'positiva', 'link_agenda', '', 'orcamento_msgs_dia', 40,
    'inicio', '', 'fim', '', 'limite_total', 2000, 'atribuicao_dias', 30,
    'ia', jsonb_build_object('ligada', true, 'tom', 'próximo, curto, sem pressão', 'objetivo_texto', 'levar ao teste grátis pelo link',
      'objecoes', '[]'::jsonb, 'nunca_dizer', '[]'::jsonb, 'passar_para_voce', 'quando pedir uma pessoa, orçamento personalizado ou contrato',
      'tamanho_max', 350, 'regras_escrita', jsonb_build_array('sem travessão', 'sem lista', 'no máximo um emoji', 'no máximo três linhas'),
      'max_mensagens', 8, 'hora_inicio', 8, 'hora_fim', 20, 'palavras_saida', '[]'::jsonb,
      'avisar', jsonb_build_object('fechou', true, 'interessado', true, 'pediu_voce', true, 'recusou', false, 'saiu', true)))
  WHEN 'conjunto' THEN jsonb_build_object(
    'publicos', '[]'::jsonb,   -- sql/036: os públicos que o conjunto usa (PB-…), do mesmo fuso da entrega
    'exclusoes', jsonb_build_object('outra_campanha_dias', 90),
    'entrega', jsonb_build_object('dias', jsonb_build_array('seg', 'ter', 'qua', 'qui', 'sex'), 'janelas', jsonb_build_array(jsonb_build_array('09:00', '11:30'), jsonb_build_array('14:00', '17:30')),
      'fuso', 'America/Sao_Paulo', 'lote', 1, 'pausa_min_s', 180, 'pausa_max_s', 540, 'teto_dia', 20, 'ordem', 'pontuacao',
      'tentativas', 2, 'intervalo_tentativa_dias', 1),
    'frequencia', jsonb_build_object('max_mensagens', 3, 'intervalo_dias_uteis', 2),
    'aprendizado_min', 100)
  WHEN 'publico' THEN jsonb_build_object(   -- sql/036
    'busca', jsonb_build_object('termos', '[]'::jsonb, 'lugares', '[]'::jsonb, 'coordenadas', '', 'zoom', 14, 'idioma', 'pt-br', 'pais', 'br',
      'paginas', 3, 'nota_min', 4.0, 'nota_max', 5.0, 'sem_nota', 'descartar', 'avaliacoes_min', 10, 'categorias_aceitas', '[]'::jsonb,
      'categorias_excluidas', '[]'::jsonb, 'palavras_excluem', jsonb_build_array('hospital', 'rede', 'franquia', 'UBS', 'SUS', 'prefeitura', 'laboratório'),
      'tem_site', 'tanto_faz', 'so_celular', true, 'aceitar_wame', true, 'so_aberto', true,
      'repetir', jsonb_build_object('tipo', 'uma_vez', 'dia_semana', 'seg', 'hora', 8), 'nao_repetir_dias', 7,
      'telefone_fixo', 'descartar'),   -- sql/085 (DEC-189): descartar ou conferir no WhatsApp (o 51, antes de mandar)
    'qualificacao', jsonb_build_object('pesos', jsonb_build_object('nota', 40, 'avaliacoes', 25, 'categoria', 20, 'site', 10, 'origem', 5),
      'pontos_min', 50, 'revisar_numero', 'whatsapp'),
    'exclusoes', jsonb_build_object('redes_palavras', '[]'::jsonb, 'rede_min_enderecos', 3, 'concorrentes', '[]'::jsonb),
    'fuso', 'America/Sao_Paulo', 'creditos_mes', 120, 'novos_entram', 'selecionados')
  WHEN 'anuncio' THEN jsonb_build_object(
    'abordagem', '', 'tamanho_max', 400, 'followups', '[]'::jsonb,
    'texto_saida', 'Se não quiser receber mensagens, responda SAIR.',
    'texto_confirmacao', 'Pronto, não vou mais escrever para este número. Obrigada pela atenção!',
    'palavras_proibidas', '[]'::jsonb)
  END;
$$;

CREATE OR REPLACE FUNCTION rx_prosp_validar(p_tipo text, p_cfg jsonb, p_campanha jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  t jsonb := rx_prosp_travas(); c jsonb; e text[] := '{}'; v numeric; v2 numeric; j jsonb; i int; s text; ia jsonb;
  b jsonb; q jsonb; en jsonb; fq jsonb; ex jsonb; f jsonb; marca text; pb prosp_publicos; v_pbs jsonb;
BEGIN
  IF p_tipo NOT IN ('campanha', 'conjunto', 'anuncio', 'publico') THEN RETURN jsonb_build_object('erros', jsonb_build_array('tipo inválido'), 'config', '{}'::jsonb); END IF;
  c := rx_prosp_juntar(rx_prosp_padrao(p_tipo), CASE WHEN jsonb_typeof(p_cfg) = 'object' THEN p_cfg ELSE '{}'::jsonb END);

  IF p_tipo = 'campanha' THEN
    marca := btrim(COALESCE(c->>'marca', ''));
    IF length(marca) NOT BETWEEN 1 AND 40 THEN e := array_append(e, 'Marca: de 1 a 40 letras.'); END IF;
    IF length(btrim(COALESCE(c->>'produto', ''))) NOT BETWEEN 20 AND 1500 THEN e := array_append(e, 'Produto: de 20 a 1.500 letras (é o que a IA conta).'); END IF;
    IF COALESCE(c->>'objetivo', '') NOT IN ('resposta', 'positiva', 'cadastro', 'pagamento') THEN e := array_append(e, 'Objetivo: resposta, positiva, cadastro ou pagamento.'); END IF;
    IF COALESCE(c->>'link_agenda', '') <> '' AND c->>'link_agenda' !~ '^https://[^[:space:]]{4,300}$' THEN e := array_append(e, 'Link da agenda: começa com https://.'); END IF;
    v := rx_prosp_num(c->'orcamento_msgs_dia'); IF v IS NULL OR v NOT BETWEEN 1 AND 400 THEN e := array_append(e, 'Mensagens por dia: de 1 a 400 (o teto de cada número vale por cima).'); END IF;
    v := rx_prosp_num(c->'limite_total'); IF v IS NULL OR v NOT BETWEEN 0 AND 100000 THEN e := array_append(e, 'Limite total de mensagens: de 0 a 100.000.'); END IF;
    v := rx_prosp_num(c->'atribuicao_dias'); IF v IS NULL OR v NOT BETWEEN 1 AND 90 THEN e := array_append(e, 'Janela de atribuição: de 1 a 90 dias.'); END IF;
    IF COALESCE(c->>'inicio', '') <> '' AND c->>'inicio' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Início: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'fim', '') <> '' AND c->>'fim' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Fim: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'inicio', '') ~ '^\d{4}-\d{2}-\d{2}$' AND COALESCE(c->>'fim', '') ~ '^\d{4}-\d{2}-\d{2}$' AND (c->>'fim')::date < (c->>'inicio')::date THEN e := array_append(e, 'O fim vem antes do início.'); END IF;
    ia := c->'ia';
    v := rx_prosp_num(ia->'tamanho_max'); IF v IS NULL OR v < 50 OR v > (t->>'resposta_max')::int THEN e := array_append(e, ('IA: tamanho máximo de 50 a ' || (t->>'resposta_max') || ' letras.')); END IF;
    v := rx_prosp_num(ia->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'ia_mensagens_max')::int THEN e := array_append(e, ('IA: de 1 a ' || (t->>'ia_mensagens_max') || ' mensagens antes de passar para você.')); END IF;
    v := rx_prosp_num(ia->'hora_inicio'); v2 := rx_prosp_num(ia->'hora_fim');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'ia_hora_inicio_min')::int OR v2 > (t->>'ia_hora_fim_max')::int OR v >= v2 THEN
      e := array_append(e, ('IA: horário entre ' || (t->>'ia_hora_inicio_min') || 'h e ' || (t->>'ia_hora_fim_max') || 'h (nunca de madrugada).'));
    END IF;
    -- sql/041 (DEC-096): o texto inteiro do prompt da campanha (vazio = o texto montado pelos campos).
    s := rx_prosp_prompt_conferir('Texto do prompt da campanha', ia->>'prompt_texto');
    IF s <> '' THEN e := array_append(e, s); END IF;
    ia := ia || jsonb_build_object('prompt_texto', COALESCE(ia->>'prompt_texto', ''),
      'palavras_saida', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'palavras_saida_fixas') || rx_prosp_lista(ia->'palavras_saida', 40, 40)) w),
      'nunca_dizer', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'nunca_dizer_fixo') || rx_prosp_lista(ia->'nunca_dizer', 30, 200)) w),
      'objecoes', rx_prosp_lista(ia->'objecoes', 15, 400), 'regras_escrita', rx_prosp_lista(ia->'regras_escrita', 20, 200),
      'ligada', COALESCE((ia->>'ligada')::boolean, true));
    c := c || jsonb_build_object('ia', ia, 'marca', marca, 'produto', left(btrim(COALESCE(c->>'produto', '')), 1500));

  ELSIF p_tipo = 'publico' THEN   -- sql/036: a busca, os filtros e a qualificação que ficavam no conjunto
    b := c->'busca';
    b := b || jsonb_build_object('termos', rx_prosp_lista(b->'termos', 10, 60), 'lugares', rx_prosp_lista(b->'lugares', 20, 80),
      'categorias_aceitas', rx_prosp_lista(b->'categorias_aceitas', 30, 80), 'categorias_excluidas', rx_prosp_lista(b->'categorias_excluidas', 30, 80),
      'palavras_excluem', rx_prosp_lista(b->'palavras_excluem', 50, 60));
    IF jsonb_array_length(b->'termos') = 0 THEN e := array_append(e, 'Busca: pelo menos um termo.'); END IF;
    IF jsonb_array_length(b->'lugares') = 0 AND COALESCE(b->>'coordenadas', '') = '' THEN e := array_append(e, 'Busca: pelo menos uma cidade ou bairro (ou coordenadas).'); END IF;
    IF COALESCE(b->>'coordenadas', '') <> '' AND b->>'coordenadas' !~ '^-?\d{1,2}\.\d+,-?\d{1,3}\.\d+$' THEN e := array_append(e, 'Busca: coordenadas no formato -25.43,-49.27.'); END IF;
    v := rx_prosp_num(b->'zoom'); IF v IS NULL OR v NOT BETWEEN 10 AND 18 THEN e := array_append(e, 'Busca: zoom de 10 (cidade) a 18 (quarteirão).'); END IF;
    v := rx_prosp_num(b->'paginas'); IF v IS NULL OR v < 1 OR v > (t->>'paginas_max')::int THEN e := array_append(e, ('Busca: de 1 a ' || (t->>'paginas_max') || ' páginas.')); END IF;
    v := rx_prosp_num(b->'nota_min'); v2 := rx_prosp_num(b->'nota_max');
    IF v IS NULL OR v2 IS NULL OR v < 0 OR v2 > 5 OR v > v2 THEN e := array_append(e, 'Busca: nota mínima e máxima entre 0 e 5.'); END IF;
    IF COALESCE(b->>'sem_nota', '') NOT IN ('aceitar', 'descartar') THEN e := array_append(e, 'Busca: sem nota = aceitar ou descartar.'); END IF;
    v := rx_prosp_num(b->'avaliacoes_min'); IF v IS NULL OR v < 0 OR v > 10000 THEN e := array_append(e, 'Busca: avaliações mínimas de 0 a 10.000.'); END IF;
    IF COALESCE(b->>'tem_site', '') NOT IN ('sim', 'nao', 'tanto_faz') THEN e := array_append(e, 'Busca: tem site = sim, não ou tanto faz.'); END IF;
    -- sql/085 (DEC-189): o telefone fixo descartado (como sempre) ou conferido no WhatsApp pelo 51, devagar e com limite.
    IF COALESCE(b->>'telefone_fixo', '') NOT IN ('descartar', 'conferir') THEN e := array_append(e, 'Busca: telefone fixo = descartar ou conferir no WhatsApp.'); END IF;
    IF COALESCE(b #>> '{repetir,tipo}', '') NOT IN ('uma_vez', 'semanal') THEN e := array_append(e, 'Busca: repetir = uma vez ou toda semana.'); END IF;
    v := rx_prosp_num(b->'nao_repetir_dias'); IF v IS NULL OR v < 7 THEN e := array_append(e, 'Busca: não repetir o mesmo termo e lugar antes de 7 dias.'); END IF;
    q := c->'qualificacao';
    SELECT sum(rx_prosp_num(value)) INTO v FROM jsonb_each(q->'pesos');
    IF v IS DISTINCT FROM 100 THEN e := array_append(e, 'Qualificação: os pesos da pontuação somam 100.'); END IF;
    v := rx_prosp_num(q->'pontos_min'); IF v IS NULL OR v NOT BETWEEN 0 AND 100 THEN e := array_append(e, 'Qualificação: pontuação mínima de 0 a 100.'); END IF;
    IF COALESCE(q->>'revisar_numero', '') NOT IN ('whatsapp', 'manual', 'descartar') THEN e := array_append(e, 'Qualificação: número "revisar" = conferir no WhatsApp, deixar tirado ou descartar.'); END IF;
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'rede_min_enderecos'); IF v IS NULL OR v NOT BETWEEN 2 AND 50 THEN e := array_append(e, 'Exclusões: rede = o mesmo nome em 2 a 50 endereços.'); END IF;
    ex := ex || jsonb_build_object('redes_palavras', rx_prosp_lista(ex->'redes_palavras', 50, 60), 'concorrentes', rx_prosp_lista(ex->'concorrentes', 100, 120));
    IF NOT (COALESCE(c->>'fuso', '') = ANY (rx_prosp_fusos())) THEN e := array_append(e, 'Fuso do Brasil (o público só junta cidades de um fuso).'); END IF;
    v := rx_prosp_num(c->'creditos_mes'); IF v IS NULL OR v NOT BETWEEN 0 AND 5000 THEN e := array_append(e, 'Créditos do SerpAPI no mês (este público): de 0 a 5.000.'); END IF;
    IF COALESCE(c->>'novos_entram', '') NOT IN ('selecionados', 'tirados') THEN e := array_append(e, 'Contatos novos entram selecionados ou tirados.'); END IF;
    c := c || jsonb_build_object('busca', b, 'exclusoes', ex);

  ELSIF p_tipo = 'conjunto' THEN
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'outra_campanha_dias'); IF v IS NULL OR v < (t->>'outra_campanha_dias_min')::int THEN e := array_append(e, ('Exclusões: abordado por outra campanha há pelo menos ' || (t->>'outra_campanha_dias_min') || ' dias.')); END IF;
    en := c->'entrega';
    IF jsonb_typeof(en->'dias') <> 'array' OR jsonb_array_length(en->'dias') = 0
       OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(en->'dias') d WHERE NOT (t->'dias') ? d) THEN
      e := array_append(e, 'Entrega: só dias úteis (seg a sex).');
    END IF;
    IF jsonb_typeof(en->'janelas') <> 'array' OR jsonb_array_length(en->'janelas') = 0 THEN e := array_append(e, 'Entrega: pelo menos uma janela de horário.');
    ELSE
      FOR j IN SELECT value FROM jsonb_array_elements(en->'janelas') LOOP
        IF jsonb_typeof(j) <> 'array' OR (j->>0) !~ '^\d{2}:\d{2}$' OR (j->>1) !~ '^\d{2}:\d{2}$' OR (j->>0) >= (j->>1)
           OR (j->>0) < lpad((t->>'janela_inicio'), 2, '0') || ':00' OR (j->>1) > lpad((t->>'janela_fim'), 2, '0') || ':00' THEN
          e := array_append(e, ('Entrega: janelas dentro de ' || (t->>'janela_inicio') || 'h–' || (t->>'janela_fim') || 'h, no formato 09:00–11:30.')); EXIT;
        END IF;
      END LOOP;
    END IF;
    IF NOT (COALESCE(en->>'fuso', '') = ANY (rx_prosp_fusos())) THEN e := array_append(e, 'Entrega: fuso do Brasil.'); END IF;
    v := rx_prosp_num(en->'lote'); IF v IS NULL OR v < 1 OR v > (t->>'lote_max')::int THEN e := array_append(e, ('Entrega: lote de 1 a ' || (t->>'lote_max') || '.')); END IF;
    v := rx_prosp_num(en->'pausa_min_s'); v2 := rx_prosp_num(en->'pausa_max_s');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'pausa_min_s')::int OR v2 < v OR v2 > 3600 THEN e := array_append(e, ('Entrega: pausa sorteada de ' || (t->>'pausa_min_s') || ' s a 1 hora.')); END IF;
    v := rx_prosp_num(en->'teto_dia'); IF v IS NULL OR v < 1 OR v > (t->>'teto_numero_dia')::int THEN e := array_append(e, ('Entrega: teto do conjunto de 1 a ' || (t->>'teto_numero_dia') || ' (o do número vale por cima).')); END IF;
    IF COALESCE(en->>'ordem', '') NOT IN ('pontuacao', 'sorteio') THEN e := array_append(e, 'Entrega: ordem = pontuação ou sorteio.'); END IF;
    v := rx_prosp_num(en->'tentativas'); IF v IS NULL OR v < 0 OR v > (t->>'tentativas_max')::int THEN e := array_append(e, ('Entrega: de 0 a ' || (t->>'tentativas_max') || ' tentativas.')); END IF;
    fq := c->'frequencia';
    v := rx_prosp_num(fq->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'frequencia_max')::int THEN e := array_append(e, ('Frequência: de 1 a ' || (t->>'frequencia_max') || ' mensagens por lead.')); END IF;
    v := rx_prosp_num(fq->'intervalo_dias_uteis'); IF v IS NULL OR v < (t->>'intervalo_lead_dias_uteis')::int THEN e := array_append(e, ('Frequência: pelo menos ' || (t->>'intervalo_lead_dias_uteis') || ' dias úteis entre mensagens ao mesmo lead.')); END IF;
    v := rx_prosp_num(c->'aprendizado_min'); IF v IS NULL OR v NOT BETWEEN 30 AND 2000 THEN e := array_append(e, 'Fase de aprendizado: de 30 a 2.000 envios por anúncio.'); END IF;
    -- sql/036: os públicos (até 10), cada um existente, ativo e do fuso da entrega (DEC-088, opção A do fuso).
    v_pbs := (SELECT COALESCE(jsonb_agg(DISTINCT x), '[]') FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(c->'publicos') = 'array' THEN c->'publicos' ELSE '[]' END) x WHERE btrim(x) <> '');
    IF jsonb_array_length(v_pbs) > 10 THEN e := array_append(e, 'Públicos: no máximo 10 por conjunto.'); END IF;
    FOR s IN SELECT jsonb_array_elements_text(v_pbs) LOOP
      SELECT * INTO pb FROM prosp_publicos WHERE id = s;
      IF pb.id IS NULL THEN e := array_append(e, ('Público ' || s || ' não existe.')); CONTINUE; END IF;
      IF pb.situacao <> 'ativo' THEN e := array_append(e, ('O público ' || s || ' está arquivado.')); END IF;
      IF rx_prosp_fuso_grupo(rx_prosp_config('publico', s)->>'fuso') <> rx_prosp_fuso_grupo(en->>'fuso') THEN
        e := array_append(e, ('O público ' || s || ' é de outro fuso: o conjunto só usa públicos do fuso da entrega.'));
      END IF;
    END LOOP;
    c := c || jsonb_build_object('publicos', v_pbs, 'exclusoes', jsonb_build_object('outra_campanha_dias', ex->'outra_campanha_dias'));

  ELSE -- anúncio (revisão automática)
    v := rx_prosp_num(c->'tamanho_max'); IF v IS NULL OR v < 100 OR v > (t->>'mensagem_max')::int THEN e := array_append(e, ('Tamanho máximo de 100 a ' || (t->>'mensagem_max') || ' letras.')); v := (t->>'mensagem_max')::int; END IF;
    IF btrim(COALESCE(c->>'texto_saida', '')) !~ '\mSAIR\M' THEN e := array_append(e, 'O texto de saída precisa ter a palavra SAIR (não dá para tirar).'); END IF;
    IF length(btrim(COALESCE(c->>'texto_confirmacao', ''))) NOT BETWEEN 10 AND 300 THEN e := array_append(e, 'Confirmação do descadastro: de 10 a 300 letras.'); END IF;
    s := rx_prosp_revisar_texto(c->>'abordagem', c->>'texto_saida', v::int, c->'palavras_proibidas');
    IF s <> '' THEN e := array_append(e, ('Abordagem recusada: ' || s || '.')); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ 'assistente virtual' THEN e := array_append(e, 'Abordagem recusada: precisa dizer que é a assistente virtual.'); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ '(google|maps)' THEN e := array_append(e, 'Abordagem recusada: precisa dizer de onde veio o contato (ex.: "vi no Google Maps").'); END IF;
    marca := btrim(COALESCE(p_campanha->>'marca', ''));
    IF COALESCE(c->>'abordagem', '') !~ '\{marca\}' AND (marca = '' OR position(lower(marca) IN lower(COALESCE(c->>'abordagem', ''))) = 0) THEN
      e := array_append(e, 'Abordagem recusada: precisa ter a marca ({marca} ou o nome dela).');
    END IF;
    IF jsonb_typeof(c->'followups') <> 'array' OR jsonb_array_length(c->'followups') > (t->>'followups_max')::int THEN
      e := array_append(e, ('No máximo ' || (t->>'followups_max') || ' follow-ups.'));
    ELSE
      i := 0;
      FOR f IN SELECT value FROM jsonb_array_elements(c->'followups') LOOP
        i := i + 1;
        v2 := rx_prosp_num(f->'dias_uteis');
        IF v2 IS NULL OR v2 < (t->>'intervalo_lead_dias_uteis')::int OR v2 > 30 THEN e := array_append(e, ('Follow-up ' || i || ': de ' || (t->>'intervalo_lead_dias_uteis') || ' a 30 dias úteis.')); END IF;
        s := rx_prosp_revisar_texto(f->>'texto', c->>'texto_saida', v::int, c->'palavras_proibidas');
        IF s <> '' THEN e := array_append(e, ('Follow-up ' || i || ' recusado: ' || s || '.')); END IF;
      END LOOP;
    END IF;
    c := c || jsonb_build_object('palavras_proibidas', rx_prosp_lista(c->'palavras_proibidas', 50, 60));
  END IF;
  -- sql/095 (DEC-211): os créditos da campanha e os créditos por busca não existem mais (saem também das configurações antigas).
  IF p_tipo = 'campanha' THEN c := c - 'creditos_mes';
  ELSIF p_tipo = 'publico' THEN c := jsonb_set(c, '{busca}', COALESCE(c->'busca', '{}'::jsonb) - 'creditos_busca');
  ELSIF p_tipo = 'anuncio' THEN c := c - 'prompt_proprio';   -- sql/097 (DEC-211): um prompt por campanha
  END IF;
  RETURN jsonb_build_object('erros', to_jsonb(e), 'config', c);
END $$;

