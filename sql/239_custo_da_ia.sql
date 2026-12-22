-- =====================================================================================================================
-- sql/239 · O custo da IA em reais: mostrar e avisar (DEC-429; decisão do Jean de 21/12/2026).
-- O que é, nesta ordem:
--   1) as chaves do preço na central_config, no mesmo lugar do preço de antes (sql/109) e só por SQL ou pelo
--      "Mudar o preço" de Métricas: o dólar (ia_dolar, reais por dólar; começa com o 5,59 da verba da Maria) e o preço de
--      cada modelo em dólar por milhão de tokens, como os dois fornecedores publicam (ia_preco_<modelo>_entrada, _saida,
--      _cache_leitura e _cache_escrita): o Claude Sonnet 5.5 (2; 10; 0,10; 2,50) e o GPT-5.6 Luna (0,20; 1,20; 0,02; 0,25;
--      a OpenAI cobra a gravação do cache a 1,25x a entrada). Fontes oficiais de 21/12/2026: a página de preços da
--      Anthropic e a do modelo na OpenAI. E o limite do aviso
--      (ia_custo_aviso_reais, 300). As 2 chaves antigas (preco_mil_tokens_*) ficam paradas, com a descrição dizendo isso;
--   2) rx_ia_preco(modelo, campo) e rx_ia_custo_mes(dia): o custo do mês da ia_uso, cada linha pelo preço do modelo que
--      respondeu, em dólar e em reais, por origem (o atendimento das clínicas, o assistente de gestão e o assistente da
--      Central) e por modelo, com a lista dos modelos sem preço;
--   3) rx_central_metricas (cópia da versão valendo: sql/109 com a troca do sql/216): o "Custo de IA" passa a ser o de
--      toda a IA que passa pelo workflow 08, cada provedor pelo seu preço (antes: só o assistente da Central, contado no
--      registro e pago pelo preço da OpenAI mesmo quando o Claude respondia). Os campos de antes continuam (central,
--      total_reais, preco_preenchido, aviso, mensagens_atendimento_mes), para a tela de hoje seguir certa até o PR da tela;
--   4) rx_ia_custo_vigiar(): o aviso "Custo da IA passou de R$ 300" na Central › Avisos (em "Pede ação"), uma vez por mês
--      (a marca em avisos_internos_dia, no dia 1 do mês). Nada é cortado das clínicas;
--   5) rx_ia_uso_registrar (cópia da do sql/168): depois de somar a chamada, chama a rx_ia_custo_vigiar; nunca dá erro;
--   6) o "Mudar o preço" de Métricas (custo_ia_preco_salvar, na rx_central) aceita o dólar e os preços por modelo, e grava
--      o preço de um modelo novo (o que apareceu na ia_uso sem preço). A troca é feita no texto da função valendo: se o
--      trecho esperado não estiver lá exatamente uma vez, nada muda e o arquivo para com o erro.
-- Fica de fora (o próximo passo, nos workflows): o áudio e o documento do 10 (whisper-1 e gpt-4o-mini), o mini teste do
--   40 e a chamada do 09 não passam pelo 08 e não entram na ia_uso; a tela de Métricas mostra isso escrito.
-- Quem usa: o workflow 08 (rx_ia_uso_registrar) e o 04 (Métricas e o "Mudar o preço").
-- Pode rodar de novo: sim (ON CONFLICT DO NOTHING nas chaves, CREATE OR REPLACE, a troca só quando o trecho antigo está lá).
--   Apaga dado: não.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) as chaves do preço
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('ia_dolar', '5.59', 'Reais por dólar, para o custo da IA em Central › Métricas e o aviso do mês (DEC-429; muda pelo "Mudar o preço" de Métricas)', 1, true),
  ('ia_custo_aviso_reais', '300', 'O aviso do custo da IA: quando o mês passa deste valor em reais, um aviso na Central, uma vez por mês; nada é cortado (DEC-429)', 1, true),
  ('ia_preco_claude-sonnet-5-5_entrada', '2', 'Claude Sonnet 5.5: dólares por milhão de tokens de entrada (DEC-429)', 1, true),
  ('ia_preco_claude-sonnet-5-5_saida', '10', 'Claude Sonnet 5.5: dólares por milhão de tokens de saída, com o raciocínio (DEC-429)', 1, true),
  ('ia_preco_claude-sonnet-5-5_cache_leitura', '0.1', 'Claude Sonnet 5.5: dólares por milhão de tokens lidos do cache (DEC-429)', 1, true),
  ('ia_preco_claude-sonnet-5-5_cache_escrita', '2.5', 'Claude Sonnet 5.5: dólares por milhão de tokens gravados no cache de 5 minutos (DEC-429)', 1, true),
  ('ia_preco_gpt-5.6-luna_entrada', '0.2', 'GPT-5.6 Luna: dólares por milhão de tokens de entrada (DEC-429)', 1, true),
  ('ia_preco_gpt-5.6-luna_saida', '1.2', 'GPT-5.6 Luna: dólares por milhão de tokens de saída (DEC-429)', 1, true),
  ('ia_preco_gpt-5.6-luna_cache_leitura', '0.02', 'GPT-5.6 Luna: dólares por milhão de tokens lidos do cache (DEC-429)', 1, true),
  ('ia_preco_gpt-5.6-luna_cache_escrita', '0.25', 'GPT-5.6 Luna: dólares por milhão de tokens gravados no cache (1,25x a entrada; DEC-429)', 1, true)
ON CONFLICT (chave) DO NOTHING;

UPDATE central_config SET descricao = 'Parada desde a DEC-429: o custo da IA usa o ia_dolar e os ia_preco_* (dólar por milhão de tokens, por modelo)'
 WHERE chave IN ('preco_mil_tokens_entrada', 'preco_mil_tokens_saida') AND descricao NOT LIKE 'Parada desde a DEC-429%';

-- ============================================================ 2) o preço e o custo do mês
CREATE OR REPLACE FUNCTION rx_ia_preco(p_modelo text, p_campo text) RETURNS numeric LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN v ~ '^[0-9]{1,6}(\.[0-9]{1,8})?$' THEN v::numeric END
    FROM (SELECT (SELECT valor FROM central_config WHERE chave = 'ia_preco_' || p_modelo || '_' || p_campo) AS v) x;
$$;
COMMENT ON FUNCTION rx_ia_preco(text, text) IS 'O preço de um modelo em dólares por milhão de tokens (campo: entrada, saida, cache_leitura ou cache_escrita), da central_config (ia_preco_<modelo>_<campo>); nulo sem preço (sql/239, DEC-429).';

-- O custo do mês de p_dia (o mês de hoje, sem argumento), da ia_uso. Modelo sem os 4 preços: custo 0 e entra em sem_preco.
CREATE OR REPLACE FUNCTION rx_ia_custo_mes(p_dia date DEFAULT NULL) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH mes AS (SELECT date_trunc('month', COALESCE(p_dia, rx_central_hoje()))::date AS ini),
  dolar AS (SELECT CASE WHEN rx_central_cfg('ia_dolar') ~ '^[0-9]{1,6}(\.[0-9]{1,8})?$' THEN rx_central_cfg('ia_dolar')::numeric ELSE 0 END AS r),
  u AS (
    SELECT u.origem, u.provedor, u.modelo, sum(u.chamadas) AS chamadas, sum(u.entrada) AS entrada, sum(u.saida) AS saida,
           sum(u.cache_leitura) AS cache_leitura, sum(u.cache_escrita) AS cache_escrita
      FROM ia_uso u, mes WHERE u.dia >= mes.ini AND u.dia < (mes.ini + interval '1 month')::date
     GROUP BY 1, 2, 3),
  p AS (
    SELECT u.*, rx_ia_preco(u.modelo, 'entrada') AS pe, rx_ia_preco(u.modelo, 'saida') AS ps,
           rx_ia_preco(u.modelo, 'cache_leitura') AS pcl, rx_ia_preco(u.modelo, 'cache_escrita') AS pce FROM u),
  c AS (
    SELECT p.*, (pe IS NOT NULL AND ps IS NOT NULL AND pcl IS NOT NULL AND pce IS NOT NULL) AS tem_preco,
           COALESCE((entrada * pe + saida * ps + cache_leitura * pcl + cache_escrita * pce) / 1000000.0, 0) AS usd
      FROM p),
  o AS (
    SELECT x.origem, x.nome, x.ordem, COALESCE(sum(c.usd), 0) AS usd, COALESCE(sum(c.chamadas), 0) AS chamadas,
           COALESCE(sum(c.entrada + c.cache_leitura + c.cache_escrita), 0) AS tokens_entrada, COALESCE(sum(c.saida), 0) AS tokens_saida
      FROM (VALUES ('10', 'Atendimento das clínicas', 1), ('13', 'Assistente de gestão', 2), ('06', 'Assistente da Central', 3)) x(origem, nome, ordem)
      LEFT JOIN c ON c.origem = x.origem GROUP BY 1, 2, 3)
  SELECT jsonb_build_object(
    'mes', to_char((SELECT ini FROM mes), 'YYYY-MM'),
    'dolar', (SELECT r FROM dolar),
    'total_dolares', round((SELECT COALESCE(sum(usd), 0) FROM c), 2),
    'total_reais', round((SELECT COALESCE(sum(usd), 0) FROM c) * (SELECT r FROM dolar), 2),
    'por_origem', (SELECT jsonb_agg(jsonb_build_object('origem', origem, 'nome', nome, 'chamadas', chamadas, 'tokens_entrada', tokens_entrada,
                     'tokens_saida', tokens_saida, 'reais', round(usd * (SELECT r FROM dolar), 2)) ORDER BY ordem) FROM o),
    'por_modelo', (SELECT COALESCE(jsonb_agg(jsonb_build_object('modelo', modelo, 'provedor', provedor, 'reais', round(r_usd * (SELECT r FROM dolar), 2),
                     'tem_preco', tem_preco) ORDER BY r_usd DESC, modelo), '[]')
                     FROM (SELECT modelo, provedor, sum(usd) AS r_usd, bool_and(tem_preco) AS tem_preco FROM c GROUP BY 1, 2) m),
    'sem_preco', (SELECT COALESCE(jsonb_agg(DISTINCT modelo), '[]') FROM c WHERE NOT tem_preco),
    'preco_preenchido', (SELECT r FROM dolar) > 0 AND NOT EXISTS (SELECT 1 FROM c WHERE NOT tem_preco));
$$;
COMMENT ON FUNCTION rx_ia_custo_mes(date) IS 'O custo da IA de um mês (o de hoje, sem argumento), da ia_uso: cada linha pelo preço do modelo que respondeu (rx_ia_preco), em dólar e em reais (ia_dolar), por origem (10, 13 e 06) e por modelo, com os modelos sem preço (sql/239, DEC-429). Quem usa: rx_central_metricas e rx_ia_custo_vigiar.';

-- ============================================================ 3) Métricas: o custo de toda a IA do 08
-- (cópia da versão valendo: sql/109 com a troca do sql/216; muda só o custo_ia_mes e sai o "tok", que só ele usava)
CREATE OR REPLACE FUNCTION rx_central_metricas()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  WITH c AS (
    SELECT c.*, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado, btrim(c.status) AS st,
           rx_central_valor_mes(c.valor_mensal, c._forma_pagamento) AS v_mes,
           CASE WHEN lower(btrim(c._forma_pagamento)) = 'avista' THEN 'anual_a_vista' WHEN lower(btrim(c._ciclo)) = 'anual' THEN 'anual_parcelado' ELSE 'mensal' END AS tipo,
           rx_central_pagante(c) AS pagante   -- sql/084 (DEC-188)
      FROM cadastro c WHERE rx_clinica_nos_totais(c)),
  pag AS (SELECT * FROM c WHERE pagante),
  mes AS (SELECT date_trunc('month', rx_central_hoje())::date AS ini),
  ia AS (SELECT rx_ia_custo_mes() AS x)   -- sql/239 (DEC-429)
  SELECT jsonb_build_object(
    'mrr', jsonb_build_object('total', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag),
      'mensal', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'mensal'),
      'anual_parcelado', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'anual_parcelado'),
      'anual_a_vista_mes', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'anual_a_vista'),
      'regra', 'Clínicas contratadas no ar e as em implantação que já pagaram; o anual à vista entra dividido por 12.'),
    'pagantes_no_ar', (SELECT count(*) FROM pag WHERE ligado),
    'ticket_medio', (SELECT CASE WHEN count(*) > 0 THEN round(sum(v_mes) / count(*), 2) END FROM pag),
    'cancelamentos_mes', (SELECT jsonb_build_object('clinicas', count(*), 'receita_perdida', COALESCE(sum(v_mes), 0)::numeric(12,2),
                            'regra', 'Clínicas contratadas com o cancelamento neste mês (o valor é o que ainda está no cadastro).')
                            FROM c, mes WHERE modal = 'contratado' AND rx_central_dia(cancelar_em) >= mes.ini AND rx_central_dia(cancelar_em) <= rx_central_hoje()),
    'conversao_teste_90d', (SELECT jsonb_build_object('testes', count(*), 'viraram_contrato', count(*) FILTER (WHERE modal = 'contratado'),
                              'percentual', CASE WHEN count(*) > 0 THEN round(100.0 * count(*) FILTER (WHERE modal = 'contratado') / count(*), 1) END,
                              'regra', 'Testes grátis começados nos últimos 90 dias e quantos viraram contrato.')
                              FROM c WHERE btrim(trial_fim) <> '' AND rx_central_dia(data_aceite) > rx_central_hoje() - 90),
    'dias_ate_go_live_90d', (SELECT round(avg(rx_central_dia(data_golive) - rx_central_dia(data_aceite)), 1) FROM c
                               WHERE rx_central_dia(data_golive) > rx_central_hoje() - 90 AND rx_central_dia(data_aceite) IS NOT NULL),
    -- sql/239 (DEC-429): toda a IA do 08, cada provedor pelo seu preço; "central" é a linha do assistente da Central.
    'custo_ia_mes', (SELECT ia.x || jsonb_build_object('nome', 'Custo de IA do mês',
                       'central', (SELECT e - 'origem' - 'nome' FROM jsonb_array_elements(ia.x->'por_origem') e WHERE e->>'origem' = '06'),
                       'limite_aviso_reais', CASE WHEN rx_central_cfg('ia_custo_aviso_reais') ~ '^[0-9]{1,7}(\.[0-9]{1,2})?$' THEN rx_central_cfg('ia_custo_aviso_reais')::numeric END,
                       'aviso', 'Ficam de fora, por enquanto: o áudio e o documento do atendimento, o mini teste do site e a volta da reserva (não passam pelo mesmo caminho da IA).',
                       'mensagens_atendimento_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens, mes WHERE dia >= mes.ini))
                       FROM ia),
    'uso_ia_central_mes', (SELECT jsonb_build_object(
                             'perguntas', (SELECT count(*) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini),
                             'propostas', (SELECT count(*) FROM central_ia_propostas, mes WHERE criada_em >= mes.ini),
                             'confirmadas', (SELECT count(*) FROM central_ia_propostas, mes WHERE criada_em >= mes.ini AND situacao = 'confirmada'))));
$$;

-- ============================================================ 4) o aviso do mês
CREATE OR REPLACE FUNCTION rx_reais_texto(p numeric) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(translate(to_char(round(COALESCE(p, 0), 2), 'FM999999990.00'), '.', ','), '(\d)(?=(\d{3})+,)', '\1.', 'g');
$$;
COMMENT ON FUNCTION rx_reais_texto(numeric) IS 'Um valor em reais no jeito brasileiro (1.234,56), sem depender do idioma do banco (sql/239, DEC-429). Quem usa: rx_ia_custo_vigiar.';
CREATE OR REPLACE FUNCTION rx_ia_custo_vigiar() RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_lim numeric; v jsonb; v_total numeric; n int; v_partes text;
BEGIN
  -- os valores no jeito brasileiro (1.234,56), sem depender do idioma do banco
  IF rx_central_cfg('ia_custo_aviso_reais') !~ '^[0-9]{1,7}(\.[0-9]{1,2})?$' THEN RETURN false; END IF;
  v_lim := rx_central_cfg('ia_custo_aviso_reais')::numeric;
  IF v_lim <= 0 THEN RETURN false; END IF;
  -- Já avisou neste mês: nada a fazer (a conta não roda).
  IF EXISTS (SELECT 1 FROM avisos_internos_dia WHERE assunto = 'ia_custo_mes' AND dia = date_trunc('month', rx_central_hoje())::date) THEN RETURN false; END IF;
  v := rx_ia_custo_mes();
  v_total := (v->>'total_reais')::numeric;
  IF v_total IS NULL OR v_total <= v_lim THEN RETURN false; END IF;
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('ia_custo_mes', date_trunc('month', rx_central_hoje())::date)
  ON CONFLICT DO NOTHING RETURNING 1 INTO n;
  IF n IS NULL THEN RETURN false; END IF;   -- outra chamada avisou ao mesmo tempo
  SELECT string_agg((e->>'nome') || ': R$ ' || rx_reais_texto((e->>'reais')::numeric), '; ' ORDER BY ord)
    INTO v_partes FROM jsonb_array_elements(v->'por_origem') WITH ORDINALITY AS t(e, ord);
  PERFORM rx_central_aviso_gravar('financeiro', 'ia_custo_mes', '',
    'O custo da IA passou de R$ ' || rx_reais_texto(v_lim) || ' neste mês: R$ ' || rx_reais_texto(v_total) || ' até agora ('
    || COALESCE(v_partes, '') || '). Nada foi cortado das clínicas. O detalhe está em Métricas.'
    || CASE WHEN jsonb_array_length(v->'sem_preco') > 0 THEN ' Há modelo sem preço, fora da soma.' ELSE '' END, NULL);
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_ia_custo_vigiar() IS 'O aviso do custo da IA (sql/239, DEC-429): quando o mês passa do ia_custo_aviso_reais (R$ 300), grava o aviso ia_custo_mes na Central (Pede ação), uma vez por mês (avisos_internos_dia, dia 1 do mês). Nada é cortado. Quem usa: rx_ia_uso_registrar.';

-- ============================================================ 5) a soma de cada chamada chama o aviso
-- (cópia da do sql/168; muda só a linha marcada "sql/239")
CREATE OR REPLACE FUNCTION rx_ia_uso_registrar(p jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  v_origem text := left(regexp_replace(COALESCE(p->>'origem', ''), '[^0-9]', '', 'g'), 2);
  v_prov text := CASE WHEN p->>'provedor' IN ('claude', 'openai') THEN p->>'provedor' ELSE 'outro' END;
  v_modelo text := left(regexp_replace(COALESCE(p->>'modelo', ''), '[^a-zA-Z0-9._-]', '', 'g'), 60);
  n bigint;
BEGIN
  IF v_origem NOT IN ('06', '10', '13') THEN RETURN false; END IF;
  INSERT INTO ia_uso AS u (dia, origem, provedor, modelo, chamadas, falhas, entrada, saida, cache_leitura, cache_escrita)
  VALUES (rx_central_hoje(), v_origem, v_prov, v_modelo,
          CASE WHEN (p->>'ok')::boolean IS TRUE THEN 1 ELSE 0 END, CASE WHEN (p->>'ok')::boolean IS TRUE THEN 0 ELSE 1 END,
          GREATEST(COALESCE((p->>'entrada')::bigint, 0), 0), GREATEST(COALESCE((p->>'saida')::bigint, 0), 0),
          GREATEST(COALESCE((p->>'cache_leitura')::bigint, 0), 0), GREATEST(COALESCE((p->>'cache_escrita')::bigint, 0), 0))
  ON CONFLICT (dia, origem, provedor, modelo) DO UPDATE SET
    chamadas = u.chamadas + EXCLUDED.chamadas, falhas = u.falhas + EXCLUDED.falhas, entrada = u.entrada + EXCLUDED.entrada,
    saida = u.saida + EXCLUDED.saida, cache_leitura = u.cache_leitura + EXCLUDED.cache_leitura, cache_escrita = u.cache_escrita + EXCLUDED.cache_escrita;
  -- A limpeza dos 13 meses, uma vez por dia (a primeira chamada do dia grava a marca em avisos_internos_dia).
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('ia_uso_limpeza', rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING 1 INTO n;
  IF n IS NOT NULL THEN DELETE FROM ia_uso WHERE dia < rx_central_hoje() - interval '13 months'; END IF;
  -- sql/239 (DEC-429): o aviso do mês, no próprio bloco: um erro dele nunca desfaz a soma na ia_uso.
  BEGIN
    PERFORM rx_ia_custo_vigiar();
  EXCEPTION WHEN others THEN NULL;
  END;
  RETURN true;
EXCEPTION WHEN others THEN RETURN false;
END $$;
COMMENT ON FUNCTION rx_ia_uso_registrar(jsonb) IS 'Soma uma chamada da IA no consumo do dia (sql/168, DEC-321) e confere o aviso do custo do mês (sql/239, DEC-429): só números; nunca dá erro. Quem usa: workflow 08 ("Registrar o uso").';

-- ============================================================ 6) o "Mudar o preço" de Métricas aceita o dólar e os preços por modelo
DO $$
DECLARE
  v_def text; t text[];
  trocas text[][] := ARRAY[
    ARRAY[$a$COALESCE(x->>'tipo', '') NOT IN ('preco_mil_tokens_entrada', 'preco_mil_tokens_saida')$a$,
          $b$NOT (COALESCE(x->>'tipo', '') IN ('preco_mil_tokens_entrada', 'preco_mil_tokens_saida', 'ia_dolar') OR COALESCE(x->>'tipo', '') ~ '^ia_preco_[a-z0-9][a-z0-9._-]{0,59}_(entrada|saida|cache_leitura|cache_escrita)$') /* sql/239 */$b$],
    ARRAY[$a$    UPDATE central_config g SET valor = btrim(x->>'valor')::numeric::text, atualizado_em = now()
      FROM jsonb_array_elements(d->'itens') x WHERE g.chave = x->>'tipo';$a$,
          $b$    -- sql/239 (DEC-429): o preço de um modelo novo entra (só por SQL, como os outros); as outras chaves só mudam.
    INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql)
    SELECT x->>'tipo', btrim(x->>'valor')::numeric::text, 'Preço do modelo em dólares por milhão de tokens, salvo em Métricas (DEC-429)', 1, true
      FROM jsonb_array_elements(d->'itens') x WHERE x->>'tipo' LIKE 'ia\_preco\_%'
    ON CONFLICT (chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
    UPDATE central_config g SET valor = btrim(x->>'valor')::numeric::text, atualizado_em = now()
      FROM jsonb_array_elements(d->'itens') x WHERE g.chave = x->>'tipo' AND x->>'tipo' NOT LIKE 'ia\_preco\_%';$b$]];
BEGIN
  v_def := pg_get_functiondef('rx_central(text,text,jsonb,text,text)'::regprocedure);
  IF position('/* sql/239 */' IN v_def) > 0 THEN RETURN; END IF;   -- já tem a troca (rodou antes)
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    IF (length(v_def) - length(replace(v_def, t[1], ''))) / length(t[1]) <> 1 THEN
      RAISE EXCEPTION 'sql/239: o trecho do custo_ia_preco_salvar não está uma vez só na rx_central; nada foi mudado';
    END IF;
    v_def := replace(v_def, t[1], t[2]);
  END LOOP;
  EXECUTE v_def;
END $$;

SELECT rx_leitura_liberar();
