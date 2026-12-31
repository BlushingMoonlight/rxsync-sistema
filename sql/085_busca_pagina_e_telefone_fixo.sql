-- sql/085: a busca de públicos que pagina pela SerpAPI, o telefone fixo conferido no WhatsApp e o fim do limite por
-- "Créditos por busca" (pedidos do Jean de 01/11/2026, A2; auditoria docs/auditorias/2026-11-01-pedidos-do-jean.md, PJ-06,
-- PJ-13 e PJ-16; DEC-189).
-- O que é:
--   1) rx_prosp_busca_gravar com o 4º parâmetro p_tem_mais (o 50 manda se a resposta da SerpAPI traz
--      serpapi_pagination.next): a página seguinte é pedida enquanto houver mais, e não só quando a página veio cheia
--      (com menos de 20, a busca parava na página 1). A de 3 parâmetros continua, chamando a nova com NULL (regra de antes),
--      para o 50 de antes do Merge não falhar no minuto entre o SQL e o workflow;
--   2) o limite de páginas é o menor entre "Páginas por busca" e a trava de 6 ("Créditos por busca" não limita mais;
--      1 página = 1 crédito): rx_prosp_busca_proxima e rx_prosp_busca_gravar;
--   3) "Telefone fixo" no público (busca.telefone_fixo: descartar, como sempre, ou conferir): com "conferir", o fixo
--      entra com o número de 10 dígitos e origem "fixo" (pontua menos na origem); o 51 já confere o WhatsApp antes da
--      primeira mensagem (sem WhatsApp, nada sai e o lead fica "sem WhatsApp"). Devagar: no máximo 15 fixos por número
--      de prospecção por dia (rx_prosp_travas: fixos_conferir_dia), dentro dos tetos, das janelas e das pausas de
--      sempre (no máximo um por rodada do número);
--   4) cópias: rx_prosp_padrao (do sql/036), rx_prosp_validar (do sql/041), rx_prosp_busca_proxima (do sql/055),
--      rx_prosp_busca_gravar (do sql/058), rx_prosp_lote (do sql/079) e rx_prosp_travas (do sql/031). Só os trechos
--      marcados "sql/085" mudam.
-- Quem usa: workflows 50 (busca) e 51 (disparo); a Central (Prospecção › Públicos).
-- Pode rodar de novo: CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_prosp_travas() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'teto_numero_dia', 40, 'teto_numero_hora', 10, 'aquecimento', jsonb_build_array(10, 20, 30, 40),
    'aquecimento_recomeca_dias', 7, 'janela_inicio', 8, 'janela_fim', 18, 'dias', jsonb_build_array('seg', 'ter', 'qua', 'qui', 'sex'),
    'pausa_min_s', 120, 'lote_max', 3, 'tentativas_max', 3, 'frequencia_max', 3, 'intervalo_lead_dias_uteis', 2,
    'followups_max', 2, 'outra_campanha_dias_min', 60, 'paginas_max', 6, 'mensagem_max', 600, 'ia_mensagens_max', 15,
    'fixos_conferir_dia', 15,   -- sql/085 (DEC-189): telefones fixos conferidos no WhatsApp por número, por dia
    'ia_hora_inicio_min', 7, 'ia_hora_fim_max', 21, 'resposta_max', 600, 'pare_regra_max', 8,
    'palavras_saida_fixas', jsonb_build_array('sair', 'pare', 'parar', 'remover', 'descadastrar', 'não quero'),
    'nunca_dizer_fixo', jsonb_build_array('que é uma pessoa', 'preço diferente da tabela oficial'),
    'link_contratacao', 'https://rxsync.com.br/contratar.html?ref={lead}');
$$;

CREATE OR REPLACE FUNCTION rx_prosp_padrao(p_tipo text) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_tipo
  WHEN 'campanha' THEN jsonb_build_object(
    'marca', '', 'produto', '', 'objetivo', 'positiva', 'link_agenda', '', 'orcamento_msgs_dia', 40, 'creditos_mes', 120,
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
      'repetir', jsonb_build_object('tipo', 'uma_vez', 'dia_semana', 'seg', 'hora', 8), 'creditos_busca', 10, 'nao_repetir_dias', 7,
      'telefone_fixo', 'descartar'),   -- sql/085 (DEC-189): descartar ou conferir no WhatsApp (o 51, antes de mandar)
    'qualificacao', jsonb_build_object('pesos', jsonb_build_object('nota', 40, 'avaliacoes', 25, 'categoria', 20, 'site', 10, 'origem', 5),
      'pontos_min', 50, 'revisar_numero', 'whatsapp'),
    'exclusoes', jsonb_build_object('redes_palavras', '[]'::jsonb, 'rede_min_enderecos', 3, 'concorrentes', '[]'::jsonb),
    'fuso', 'America/Sao_Paulo', 'creditos_mes', 120, 'novos_entram', 'selecionados')
  WHEN 'anuncio' THEN jsonb_build_object(
    'abordagem', '', 'tamanho_max', 400, 'followups', '[]'::jsonb,
    'texto_saida', 'Se não quiser receber mensagens, responda SAIR.',
    'texto_confirmacao', 'Pronto, não vou mais escrever para este número. Obrigada pela atenção!',
    'palavras_proibidas', '[]'::jsonb, 'prompt_proprio', '')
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
    v := rx_prosp_num(c->'creditos_mes'); IF v IS NULL OR v NOT BETWEEN 0 AND 5000 THEN e := array_append(e, 'Créditos do SerpAPI no mês: de 0 a 5.000.'); END IF;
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
    v := rx_prosp_num(b->'creditos_busca'); IF v IS NULL OR v NOT BETWEEN 1 AND 60 THEN e := array_append(e, 'Busca: de 1 a 60 créditos por busca.'); END IF;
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
    IF COALESCE(c->>'prompt_proprio', '') <> '' AND length(c->>'prompt_proprio') NOT BETWEEN 50 AND 8000 THEN e := array_append(e, 'Prompt próprio: de 50 a 8.000 letras (ou vazio para usar o da campanha).'); END IF;
    -- sql/041 (DEC-096): sem valor em reais e sem link de fora, como o texto da campanha.
    s := rx_prosp_prompt_conferir('Prompt próprio', c->>'prompt_proprio');
    IF s <> '' AND length(COALESCE(c->>'prompt_proprio', '')) BETWEEN 50 AND 8000 THEN e := array_append(e, s); END IF;
    c := c || jsonb_build_object('palavras_proibidas', rx_prosp_lista(c->'palavras_proibidas', 50, 60));
  END IF;
  RETURN jsonb_build_object('erros', to_jsonb(e), 'config', c);
END $$;

CREATE OR REPLACE FUNCTION rx_prosp_busca_proxima() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE b prosp_buscas; pb prosp_publicos; cfg jsonb; v_lim int; agora timestamptz := rx_prosp_agora(); v_teto_pb int;
BEGIN
  IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN jsonb_build_object('busca_id', NULL); END IF;
  -- sql/055 (DEC-124): uma rodada por vez daqui até o fim da transação. Com o 50 a cada 30 segundos, duas rodadas
  -- não agendam a mesma busca (o NOT EXISTS do rx_prosp_buscas_agendar não trava) nem conferem os créditos juntas.
  PERFORM pg_advisory_xact_lock(hashtext('rx_prosp_busca_proxima'));
  PERFORM rx_prosp_buscas_agendar();
  UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora, rodando_desde = NULL
   WHERE situacao = 'rodando' AND rodando_desde < agora - interval '20 minutes';
  SELECT * INTO b FROM prosp_buscas WHERE situacao IN ('pedida', 'rodando') AND rodando_desde IS NULL ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED;
  IF b.id IS NULL THEN RETURN jsonb_build_object('busca_id', NULL); END IF;
  SELECT * INTO pb FROM prosp_publicos WHERE id = b.publico_id;
  cfg := (SELECT config FROM prosp_versoes WHERE tipo = 'publico' AND objeto_id = pb.id AND versao = b.versao) -> 'busca';
  -- sql/085 (DEC-189): "Créditos por busca" não limita mais (1 página = 1 crédito): só as páginas e a trava de 6.
  v_lim := LEAST(b.paginas, (rx_prosp_travas()->>'paginas_max')::int);
  IF pb.id IS NULL OR pb.situacao <> 'ativo' OR cfg IS NULL OR b.paginas_feitas >= v_lim THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN b.paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora WHERE id = b.id;
    RETURN jsonb_build_object('busca_id', NULL, 'outra', true);
  END IF;
  v_teto_pb := COALESCE((rx_prosp_config('publico', pb.id)->>'creditos_mes')::int, 0);
  IF rx_prosp_creditos_publico_mes(pb.id) + 1 > v_teto_pb OR rx_prosp_creditos_total_mes() + 1 > rx_prosp_creditos_teto() THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN b.paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora,
      contagens = rx_prosp_mais(contagens, 'sem_creditos') WHERE id = b.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: busca ' || b.id || ' do público ' || pb.id || ' parada: ' ||
      CASE WHEN rx_prosp_creditos_publico_mes(pb.id) + 1 > v_teto_pb THEN 'o público chegou ao limite de créditos do SerpAPI no mês.'
           ELSE 'o teto geral de créditos do SerpAPI no mês foi atingido.' END);
    RETURN jsonb_build_object('busca_id', NULL);
  END IF;
  UPDATE prosp_buscas SET situacao = 'rodando', rodando_desde = agora WHERE id = b.id;
  RETURN jsonb_build_object('busca_id', b.id, 'pagina', b.paginas_feitas + 1,
    'q', btrim(b.termo || CASE WHEN b.lugar <> '' THEN ' em ' || b.lugar ELSE '' END),
    'start', b.paginas_feitas * 20, 'hl', COALESCE(cfg->>'idioma', 'pt-br'), 'gl', COALESCE(cfg->>'pais', 'br'),
    'll', CASE WHEN COALESCE(cfg->>'coordenadas', '') <> '' THEN '@' || (cfg->>'coordenadas') || ',' || (cfg->>'zoom') || 'z' ELSE '' END);
END $$;

CREATE OR REPLACE FUNCTION rx_prosp_busca_gravar(p_busca bigint, p_resultados jsonb, p_falhou boolean, p_tem_mais boolean) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  b prosp_buscas; pb prosp_publicos; cfg jsonb; bu jsonb; q jsonb; ex jsonb; p jsonb; r jsonb; tel jsonb; c jsonb := '{}';
  v_tel text; v_origem text; v_nome text; v_tipo text; v_tipos text; v_nota numeric; v_av int; v_site text; v_pontos numeric;
  v_cidade text; v_bairro text; v_end text; v_vistos text[] := '{}'; v_sit text; v_motivo text; v_redes text[]; v_wame text;
  v_qtd int := 0; agora timestamptz := rx_prosp_agora(); v_termo text; v_uf text; v_ct bigint; v_sel boolean; v_grupo text; v_novo boolean;
  v_dig text; v_seguir boolean; v_lim int;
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
    -- sql/085 (DEC-189): telefone fixo com "conferir no WhatsApp": entra com o número de 10 dígitos (55 + DDD + 8); o 51
    -- confere antes de mandar a primeira mensagem (sem WhatsApp = não sai nada) e só alguns por dia (rx_prosp_lote).
    IF tel->>'sit' = 'fixo' AND bu->>'telefone_fixo' = 'conferir' THEN
      v_dig := regexp_replace(regexp_replace(COALESCE(r->>'telefone', ''), '\D', '', 'g'), '^(55(?=\d{10}$))?0*', '');
      IF length(v_dig) = 10 THEN tel := jsonb_build_object('tel', '55' || v_dig, 'sit', 'fixo_conferir'); v_origem := 'fixo'; END IF;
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
              + (p->>'origem')::numeric * CASE WHEN v_origem = 'maps' THEN 1 WHEN v_origem = 'fixo' THEN 0.25 ELSE 0.5 END;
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
    IF v_novo THEN c := rx_prosp_mais(c, 'novos'); IF v_origem = 'fixo' THEN c := rx_prosp_mais(c, 'fixo_conferir'); END IF;
    ELSE SELECT id INTO v_ct FROM prosp_contatos WHERE telefone = v_tel OR (COALESCE(r->>'place_id', '') <> '' AND place_id = r->>'place_id') ORDER BY telefone = v_tel DESC LIMIT 1; END IF;
    v_vistos := v_vistos || v_tel;
    CONTINUE WHEN v_ct IS NULL;
    INSERT INTO prosp_publico_contatos (publico_id, contato_id, selecionado, busca_id, entrou_em)
    VALUES (pb.id, v_ct, v_sel AND NOT (tel->>'sit' = 'revisar' AND q->>'revisar_numero' = 'manual'), b.id, agora)
    ON CONFLICT DO NOTHING;
    IF NOT FOUND THEN c := rx_prosp_mais(c, 'ja_no_publico');
    ELSIF NOT v_novo THEN c := rx_prosp_mais(c, 'de_outro_publico'); END IF;
  END LOOP;
  -- sql/085 (DEC-189): a página seguinte é pedida quando a SerpAPI diz que há mais (serpapi_pagination.next, que o 50
  -- manda em p_tem_mais), e não só quando a página veio cheia: com zoom alto ou poucos resultados, o Google devolve menos
  -- de 20 e ainda tem mais. Sem a informação (NULL), vale a regra de antes (página cheia). Página vazia sempre para.
  -- O limite é o menor entre as páginas do público e a trava de 6 ("Créditos por busca" não limita mais).
  v_lim := LEAST(b.paginas, (rx_prosp_travas()->>'paginas_max')::int);
  v_seguir := v_qtd > 0 AND COALESCE(p_tem_mais, v_qtd >= 20) AND b.paginas_feitas + 1 < v_lim;
  UPDATE prosp_buscas SET paginas_feitas = paginas_feitas + 1, creditos = creditos + 1, rodando_desde = NULL,
    contagens = (SELECT COALESCE(jsonb_object_agg(k, COALESCE((prosp_buscas.contagens->>k)::int, 0) + COALESCE((c->>k)::int, 0)), '{}')
                   FROM (SELECT jsonb_object_keys(prosp_buscas.contagens || c) AS k) kk),
    situacao = CASE WHEN v_seguir THEN 'rodando' ELSE 'feita' END,
    feita_em = CASE WHEN v_seguir THEN NULL ELSE agora END
  WHERE id = b.id;
  RETURN jsonb_build_object('ok', true, 'contagens', c);
END $$;

-- A de 3 parâmetros (o 50 de antes deste PR): a regra de antes (página cheia).
CREATE OR REPLACE FUNCTION rx_prosp_busca_gravar(p_busca bigint, p_resultados jsonb, p_falhou boolean) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_prosp_busca_gravar(p_busca, p_resultados, p_falhou, NULL::boolean);
$$;

CREATE OR REPLACE FUNCTION rx_prosp_lote()
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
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
    PERFORM rx_prosp_aviso('⚠️ Prospecção: um envio ficou sem resposta do workflow 51 (pode ter saído). O lead não recebe mais nada sozinho; confira no celular do número e veja na Central › Prospecção › Leads.');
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
          -- sql/085 (DEC-189): telefone fixo a conferir no WhatsApp só até o limite do número no dia (travas:
          -- fixos_conferir_dia), e no máximo um por rodada do número (a pausa do conjunto vale entre eles).
          FOR ct IN SELECT c.*, pc.publico_id, pc.busca_id FROM prosp_publico_contatos pc
                      JOIN prosp_contatos c ON c.id = pc.contato_id
                      JOIN prosp_publicos p ON p.id = pc.publico_id AND p.situacao = 'ativo'
                     WHERE pc.selecionado AND pc.publico_id IN (SELECT jsonb_array_elements_text(COALESCE(cfg->'publicos', '[]')))
                       AND rx_prosp_fuso_grupo(rx_prosp_config('publico', p.id)->>'fuso') = rx_prosp_fuso_grupo(en->>'fuso')
                       AND c.apagar_em > v_hoje
                       AND (c.origem_telefone <> 'fixo' OR (SELECT count(*) FROM prosp_leads fx WHERE fx.numero_id = n.id AND fx.origem_telefone = 'fixo'
                                                              AND fx.criado_em >= v_ini) < (t->>'fixos_conferir_dia')::int)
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
