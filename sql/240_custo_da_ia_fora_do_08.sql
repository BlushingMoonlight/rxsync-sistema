-- =====================================================================================================================
-- sql/240 · O custo da IA: entra o que não passa pelo workflow 08 (DEC-430; o passo seguinte da DEC-429, sql/239).
-- O que é, nesta ordem:
--   1) ia_uso.audio_segundos: o áudio transcrito, em segundos (o whisper-1 cobra por minuto de áudio, não por token; a
--      resposta da OpenAI devolve usage.type = "duration" e usage.seconds);
--   2) os preços na central_config, no padrão do sql/239 (dólares por milhão de tokens; o whisper-1 em dólares por minuto,
--      o campo novo "minuto"): o gpt-4o-mini (0,15; 0,60; 0,075; a gravação do cache sem preço à parte na OpenAI, 0,15 =
--      a entrada), o whisper-1 (0,006 por minuto) e o Claude Haiku 5.5 da volta da reserva (0,10; 0,50; 0,01; 0,125, nos
--      pedidos de até 100 mil tokens). Fontes oficiais de 21/12/2026: as páginas dos modelos na OpenAI
--      (developers.openai.com/docs/models/gpt-4o-mini e /api/docs/models/whisper-1) e a de preços da Anthropic
--      (platform.claude.com/docs/en/about-claude/pricing);
--   3) rx_ia_uso_registrar (cópia da do sql/239): aceita as origens 40 (o mini teste do site) e 09 (a volta da reserva)
--      e o audio_segundos; continua sem nunca dar erro;
--   4) rx_ia_custo_mes (cópia da do sql/239): o áudio entra pelo preço por minuto, e as origens 40 e 09 entram em
--      por_origem; o modelo só de áudio precisa só do preço por minuto;
--   5) Métricas (rx_central_metricas) e o "Mudar o preço" (rx_central): a troca no texto da função valendo, como no
--      sql/239: sai o aviso "Ficam de fora..." (agora nada fica de fora) e o "Mudar o preço" aceita o campo "minuto". Se o
--      trecho esperado não estiver lá exatamente uma vez, nada muda e o arquivo para com o erro.
-- Quem grava: o 08 (como antes), o 10 (os nós "Registrar o uso (áudio)" e "Registrar o uso (documento)"), o 40
--   ("Registrar o uso (mini teste)") e o 09 ("Registrar o uso (volta da reserva)"), todos com "continuar se falhar".
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS, ON CONFLICT DO NOTHING, CREATE OR REPLACE, a troca só quando o
--   trecho antigo está lá). Apaga dado: não.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) o áudio em segundos
ALTER TABLE ia_uso ADD COLUMN IF NOT EXISTS audio_segundos bigint NOT NULL DEFAULT 0;
COMMENT ON COLUMN ia_uso.audio_segundos IS 'Segundos de áudio transcrito (o whisper-1 cobra por minuto; a OpenAI devolve usage.seconds). 0 nos modelos de texto (sql/240, DEC-430).';
COMMENT ON COLUMN ia_uso.origem IS 'Quem pediu: 06 (IA da Central), 10 (assistente da clínica, com o áudio e o documento), 13 (assistente de gestão), 40 (mini teste do site) ou 09 (a volta da reserva) (sql/240).';

-- ============================================================ 2) os preços
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('ia_preco_gpt-4o-mini_entrada', '0.15', 'GPT-4o mini (o documento do 10): dólares por milhão de tokens de entrada (DEC-430)', 1, true),
  ('ia_preco_gpt-4o-mini_saida', '0.6', 'GPT-4o mini: dólares por milhão de tokens de saída (DEC-430)', 1, true),
  ('ia_preco_gpt-4o-mini_cache_leitura', '0.075', 'GPT-4o mini: dólares por milhão de tokens lidos do cache (DEC-430)', 1, true),
  ('ia_preco_gpt-4o-mini_cache_escrita', '0.15', 'GPT-4o mini: a gravação do cache não tem preço à parte, vale a entrada (DEC-430)', 1, true),
  ('ia_preco_whisper-1_minuto', '0.006', 'Whisper (o áudio do 10): dólares por minuto de áudio (DEC-430)', 1, true),
  ('ia_preco_claude-haiku-5-5_entrada', '0.1', 'Claude Haiku 5.5 (a volta da reserva do 09): dólares por milhão de tokens de entrada, pedidos de até 100 mil tokens (DEC-430)', 1, true),
  ('ia_preco_claude-haiku-5-5_saida', '0.5', 'Claude Haiku 5.5: dólares por milhão de tokens de saída (DEC-430)', 1, true),
  ('ia_preco_claude-haiku-5-5_cache_leitura', '0.01', 'Claude Haiku 5.5: dólares por milhão de tokens lidos do cache (DEC-430)', 1, true),
  ('ia_preco_claude-haiku-5-5_cache_escrita', '0.125', 'Claude Haiku 5.5: dólares por milhão de tokens gravados no cache de 5 minutos (DEC-430)', 1, true)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 3) a soma aceita o 40, o 09 e o áudio
-- (cópia da do sql/239; mudam só as linhas marcadas "sql/240")
CREATE OR REPLACE FUNCTION rx_ia_uso_registrar(p jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  v_origem text := left(regexp_replace(COALESCE(p->>'origem', ''), '[^0-9]', '', 'g'), 2);
  v_prov text := CASE WHEN p->>'provedor' IN ('claude', 'openai') THEN p->>'provedor' ELSE 'outro' END;
  v_modelo text := left(regexp_replace(COALESCE(p->>'modelo', ''), '[^a-zA-Z0-9._-]', '', 'g'), 60);
  n bigint;
BEGIN
  IF v_origem NOT IN ('06', '10', '13', '40', '09') THEN RETURN false; END IF;   -- sql/240: o 40 e o 09
  INSERT INTO ia_uso AS u (dia, origem, provedor, modelo, chamadas, falhas, entrada, saida, cache_leitura, cache_escrita, audio_segundos)
  VALUES (rx_central_hoje(), v_origem, v_prov, v_modelo,
          CASE WHEN (p->>'ok')::boolean IS TRUE THEN 1 ELSE 0 END, CASE WHEN (p->>'ok')::boolean IS TRUE THEN 0 ELSE 1 END,
          GREATEST(COALESCE((p->>'entrada')::bigint, 0), 0), GREATEST(COALESCE((p->>'saida')::bigint, 0), 0),
          GREATEST(COALESCE((p->>'cache_leitura')::bigint, 0), 0), GREATEST(COALESCE((p->>'cache_escrita')::bigint, 0), 0),
          GREATEST(COALESCE(ceil((p->>'audio_segundos')::numeric)::bigint, 0), 0))   -- sql/240: o áudio, arredondado para cima
  ON CONFLICT (dia, origem, provedor, modelo) DO UPDATE SET
    chamadas = u.chamadas + EXCLUDED.chamadas, falhas = u.falhas + EXCLUDED.falhas, entrada = u.entrada + EXCLUDED.entrada,
    saida = u.saida + EXCLUDED.saida, cache_leitura = u.cache_leitura + EXCLUDED.cache_leitura, cache_escrita = u.cache_escrita + EXCLUDED.cache_escrita,
    audio_segundos = u.audio_segundos + EXCLUDED.audio_segundos;   -- sql/240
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
COMMENT ON FUNCTION rx_ia_uso_registrar(jsonb) IS 'Soma uma chamada da IA no consumo do dia (sql/168, DEC-321; as origens 40 e 09 e o áudio em segundos desde o sql/240, DEC-430) e confere o aviso do custo do mês (sql/239, DEC-429): só números; nunca dá erro. Quem usa: os workflows 08, 10 (o áudio e o documento), 40 e 09 ("Registrar o uso").';

-- ============================================================ 4) o custo do mês com o áudio, o 40 e o 09
-- (cópia da do sql/239; mudam só as linhas marcadas "sql/240")
CREATE OR REPLACE FUNCTION rx_ia_custo_mes(p_dia date DEFAULT NULL) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH mes AS (SELECT date_trunc('month', COALESCE(p_dia, rx_central_hoje()))::date AS ini),
  dolar AS (SELECT CASE WHEN rx_central_cfg('ia_dolar') ~ '^[0-9]{1,6}(\.[0-9]{1,8})?$' THEN rx_central_cfg('ia_dolar')::numeric ELSE 0 END AS r),
  u AS (
    SELECT u.origem, u.provedor, u.modelo, sum(u.chamadas) AS chamadas, sum(u.entrada) AS entrada, sum(u.saida) AS saida,
           sum(u.cache_leitura) AS cache_leitura, sum(u.cache_escrita) AS cache_escrita, sum(u.audio_segundos) AS audio_segundos
      FROM ia_uso u, mes WHERE u.dia >= mes.ini AND u.dia < (mes.ini + interval '1 month')::date
     GROUP BY 1, 2, 3),
  p AS (
    SELECT u.*, rx_ia_preco(u.modelo, 'entrada') AS pe, rx_ia_preco(u.modelo, 'saida') AS ps,
           rx_ia_preco(u.modelo, 'cache_leitura') AS pcl, rx_ia_preco(u.modelo, 'cache_escrita') AS pce,
           rx_ia_preco(u.modelo, 'minuto') AS pmin FROM u),   -- sql/240: o preço por minuto de áudio
  c AS (
    -- sql/240: o modelo de áudio (com o preço por minuto, ou com segundos gravados) precisa do preço por minuto e, se
    -- também tiver tokens, dos 4 preços; o de texto, dos 4 preços (como no sql/239).
    SELECT p.*,
           CASE WHEN pmin IS NOT NULL OR audio_segundos > 0
                THEN pmin IS NOT NULL AND ((entrada + saida + cache_leitura + cache_escrita) = 0
                     OR (pe IS NOT NULL AND ps IS NOT NULL AND pcl IS NOT NULL AND pce IS NOT NULL))
                ELSE (pe IS NOT NULL AND ps IS NOT NULL AND pcl IS NOT NULL AND pce IS NOT NULL) END AS tem_preco,
           COALESCE((entrada * pe + saida * ps + cache_leitura * pcl + cache_escrita * pce) / 1000000.0, 0)
             + COALESCE(audio_segundos * pmin / 60.0, 0) AS usd
      FROM p),
  o AS (
    SELECT x.origem, x.nome, x.ordem, COALESCE(sum(c.usd), 0) AS usd, COALESCE(sum(c.chamadas), 0) AS chamadas,
           COALESCE(sum(c.entrada + c.cache_leitura + c.cache_escrita), 0) AS tokens_entrada, COALESCE(sum(c.saida), 0) AS tokens_saida,
           COALESCE(sum(c.audio_segundos), 0) AS audio_segundos
      FROM (VALUES ('10', 'Atendimento das clínicas', 1), ('13', 'Assistente de gestão', 2), ('06', 'Assistente da Central', 3),
                   ('40', 'Mini teste do site', 4), ('09', 'Volta da reserva', 5)) x(origem, nome, ordem)   -- sql/240: o 40 e o 09
      LEFT JOIN c ON c.origem = x.origem GROUP BY 1, 2, 3)
  SELECT jsonb_build_object(
    'mes', to_char((SELECT ini FROM mes), 'YYYY-MM'),
    'dolar', (SELECT r FROM dolar),
    'total_dolares', round((SELECT COALESCE(sum(usd), 0) FROM c), 2),
    'total_reais', round((SELECT COALESCE(sum(usd), 0) FROM c) * (SELECT r FROM dolar), 2),
    'por_origem', (SELECT jsonb_agg(jsonb_build_object('origem', origem, 'nome', nome, 'chamadas', chamadas, 'tokens_entrada', tokens_entrada,
                     'tokens_saida', tokens_saida, 'audio_segundos', audio_segundos, 'reais', round(usd * (SELECT r FROM dolar), 2)) ORDER BY ordem) FROM o),
    'por_modelo', (SELECT COALESCE(jsonb_agg(jsonb_build_object('modelo', modelo, 'provedor', provedor, 'reais', round(r_usd * (SELECT r FROM dolar), 2),
                     'tem_preco', tem_preco) ORDER BY r_usd DESC, modelo), '[]')
                     FROM (SELECT modelo, provedor, sum(usd) AS r_usd, bool_and(tem_preco) AS tem_preco FROM c GROUP BY 1, 2) m),
    'sem_preco', (SELECT COALESCE(jsonb_agg(DISTINCT modelo), '[]') FROM c WHERE NOT tem_preco),
    'preco_preenchido', (SELECT r FROM dolar) > 0 AND NOT EXISTS (SELECT 1 FROM c WHERE NOT tem_preco));
$$;
COMMENT ON FUNCTION rx_ia_custo_mes(date) IS 'O custo da IA de um mês (o de hoje, sem argumento), da ia_uso: cada linha pelo preço do modelo que respondeu (rx_ia_preco; o áudio pelo preço por minuto desde o sql/240), em dólar e em reais (ia_dolar), por origem (10, 13, 06, 40 e 09) e por modelo, com os modelos sem preço (sql/239, DEC-429; sql/240, DEC-430). Quem usa: rx_central_metricas e rx_ia_custo_vigiar.';

-- ============================================================ 5) Métricas sem o "fica de fora" e o "Mudar o preço" com o minuto
DO $$
DECLARE
  v_def text; t text[];
  f_metricas text[][] := ARRAY[
    ARRAY[$a$'aviso', 'Ficam de fora, por enquanto: o áudio e o documento do atendimento, o mini teste do site e a volta da reserva (não passam pelo mesmo caminho da IA).',$a$,
          $b$'aviso', 'Entra toda a IA: o atendimento das clínicas (com o áudio e o documento), os dois assistentes, o mini teste do site e a volta da reserva.' /* sql/240 */,$b$]];
  f_central text[][] := ARRAY[
    ARRAY[$a$_(entrada|saida|cache_leitura|cache_escrita)$') /* sql/239 */$a$,
          $b$_(entrada|saida|cache_leitura|cache_escrita|minuto)$') /* sql/239 */ /* sql/240 */$b$]];
BEGIN
  v_def := pg_get_functiondef('rx_central_metricas()'::regprocedure);
  IF position('/* sql/240 */' IN v_def) = 0 THEN
    FOREACH t SLICE 1 IN ARRAY f_metricas LOOP
      IF (length(v_def) - length(replace(v_def, t[1], ''))) / length(t[1]) <> 1 THEN
        RAISE EXCEPTION 'sql/240: o aviso do custo da IA não está uma vez só na rx_central_metricas; nada foi mudado';
      END IF;
      v_def := replace(v_def, t[1], t[2]);
    END LOOP;
    EXECUTE v_def;
  END IF;
  v_def := pg_get_functiondef('rx_central(text,text,jsonb,text,text)'::regprocedure);
  IF position('/* sql/240 */' IN v_def) = 0 THEN
    FOREACH t SLICE 1 IN ARRAY f_central LOOP
      IF (length(v_def) - length(replace(v_def, t[1], ''))) / length(t[1]) <> 1 THEN
        RAISE EXCEPTION 'sql/240: o trecho do custo_ia_preco_salvar não está uma vez só na rx_central; nada foi mudado';
      END IF;
      v_def := replace(v_def, t[1], t[2]);
    END LOOP;
    EXECUTE v_def;
  END IF;
END $$;

SELECT rx_leitura_liberar();
