-- =====================================================================================================================
-- sql/371 · O custo da IA por clínica, e a gravação de 1 hora pelo preço dela (DEC-611).
-- O que é, nesta ordem:
--   1) ia_uso.cache_escrita_1h: a parte da cache_escrita gravada por 1 hora. A Anthropic cobra 2x a entrada por ela (a de 5
--      minutos, 1,25x): platform.claude.com/docs/en/build-with-claude/prompt-caching, lida em 01/01/2027;
--   2) ia_uso_clinica: a mesma soma, por dia e por clínica (o atendimento e o assistente de gestão). Só números, nenhum texto
--      e nenhum paciente; apagada depois de 13 meses e junto com os dados da clínica;
--   3) rx_ia_uso_registrar (cópia da do sql/240) grava as duas; aceita cliente_id ou caixa (a caixa do Chatwoot, no áudio);
--   4) rx_ia_custo_mes (cópia da do sql/240) usa o preço da gravação de 1 hora;
--   5) rx_clinica_apagar: uma linha a mais, no texto da função valendo; se o trecho não estiver lá uma vez só, nada muda.
-- Quem usa: os workflows 08, 10 (o áudio e o documento), 40 e 09; o orquestrador lê a ia_uso_clinica.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_ia_uso_registrar e rx_ia_custo_mes.
-- Pode rodar de novo: sim. Apaga dado: não.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a gravação de 1 hora
ALTER TABLE ia_uso ADD COLUMN IF NOT EXISTS cache_escrita_1h bigint NOT NULL DEFAULT 0;
COMMENT ON COLUMN ia_uso.cache_escrita_1h IS 'A parte da cache_escrita gravada por 1 hora, que custa 2x a entrada (sql/371, DEC-611). Já está dentro da cache_escrita.';

-- ============================================================ 2) o consumo por clínica
CREATE TABLE IF NOT EXISTS ia_uso_clinica (
  dia              date    NOT NULL,             -- o dia da chamada (Brasília)
  cliente_id       text    NOT NULL,             -- a clínica
  origem           text    NOT NULL,             -- 10 (assistente da clínica, com o áudio e o documento) ou 13 (assistente de gestão)
  modelo           text    NOT NULL,             -- o modelo que respondeu
  chamadas         integer NOT NULL DEFAULT 0,   -- chamadas que responderam
  falhas           integer NOT NULL DEFAULT 0,   -- chamadas que falharam
  entrada          bigint  NOT NULL DEFAULT 0,   -- tokens de entrada sem cache
  saida            bigint  NOT NULL DEFAULT 0,   -- tokens de saída
  cache_leitura    bigint  NOT NULL DEFAULT 0,   -- tokens lidos do cache
  cache_escrita    bigint  NOT NULL DEFAULT 0,   -- tokens gravados no cache (com os de 1 hora)
  cache_escrita_1h bigint  NOT NULL DEFAULT 0,   -- a parte gravada por 1 hora
  audio_segundos   bigint  NOT NULL DEFAULT 0,   -- segundos de áudio transcrito
  PRIMARY KEY (dia, cliente_id, origem, modelo)
);
COMMENT ON TABLE ia_uso_clinica IS 'O consumo da IA por dia e por clínica (sql/371, DEC-611): só números, sem texto nem paciente. Apagado depois de 13 meses e com os dados da clínica.';
COMMENT ON COLUMN ia_uso_clinica.dia IS 'O dia da chamada, em Brasília.';
COMMENT ON COLUMN ia_uso_clinica.cliente_id IS 'A clínica (cadastro.cliente_id).';
COMMENT ON COLUMN ia_uso_clinica.origem IS 'Quem pediu: 10 (assistente da clínica, com o áudio e o documento) ou 13 (assistente de gestão).';
COMMENT ON COLUMN ia_uso_clinica.modelo IS 'O modelo que respondeu.';
COMMENT ON COLUMN ia_uso_clinica.chamadas IS 'Chamadas que responderam.';
COMMENT ON COLUMN ia_uso_clinica.falhas IS 'Chamadas que falharam.';
COMMENT ON COLUMN ia_uso_clinica.entrada IS 'Tokens de entrada sem cache.';
COMMENT ON COLUMN ia_uso_clinica.saida IS 'Tokens de saída, com o raciocínio do modelo.';
COMMENT ON COLUMN ia_uso_clinica.cache_leitura IS 'Tokens lidos do cache.';
COMMENT ON COLUMN ia_uso_clinica.cache_escrita IS 'Tokens gravados no cache, com os de 1 hora.';
COMMENT ON COLUMN ia_uso_clinica.cache_escrita_1h IS 'A parte da cache_escrita gravada por 1 hora.';
COMMENT ON COLUMN ia_uso_clinica.audio_segundos IS 'Segundos de áudio transcrito.';

-- ============================================================ 3) a soma grava também por clínica
-- (cópia da do sql/240; muda só o marcado "sql/371")
CREATE OR REPLACE FUNCTION rx_ia_uso_registrar(p jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  v_origem text := left(regexp_replace(COALESCE(p->>'origem', ''), '[^0-9]', '', 'g'), 2);
  v_prov text := CASE WHEN p->>'provedor' IN ('claude', 'openai') THEN p->>'provedor' ELSE 'outro' END;
  v_modelo text := left(regexp_replace(COALESCE(p->>'modelo', ''), '[^a-zA-Z0-9._-]', '', 'g'), 60);
  n bigint;
  v_cli text;   -- sql/371: a clínica (pelo código ou, no áudio e no documento, pela caixa do Chatwoot)
  v_e1h bigint := LEAST(GREATEST(COALESCE((p->>'cache_escrita_1h')::bigint, 0), 0), GREATEST(COALESCE((p->>'cache_escrita')::bigint, 0), 0));
BEGIN
  IF v_origem NOT IN ('06', '10', '13', '40', '09') THEN RETURN false; END IF;   -- sql/240: o 40 e o 09
  INSERT INTO ia_uso AS u (dia, origem, provedor, modelo, chamadas, falhas, entrada, saida, cache_leitura, cache_escrita, audio_segundos, cache_escrita_1h)
  VALUES (rx_central_hoje(), v_origem, v_prov, v_modelo,
          CASE WHEN (p->>'ok')::boolean IS TRUE THEN 1 ELSE 0 END, CASE WHEN (p->>'ok')::boolean IS TRUE THEN 0 ELSE 1 END,
          GREATEST(COALESCE((p->>'entrada')::bigint, 0), 0), GREATEST(COALESCE((p->>'saida')::bigint, 0), 0),
          GREATEST(COALESCE((p->>'cache_leitura')::bigint, 0), 0), GREATEST(COALESCE((p->>'cache_escrita')::bigint, 0), 0),
          GREATEST(COALESCE(ceil((p->>'audio_segundos')::numeric)::bigint, 0), 0), v_e1h)   -- sql/240: o áudio, arredondado para cima; sql/371: a gravação de 1 hora
  ON CONFLICT (dia, origem, provedor, modelo) DO UPDATE SET
    chamadas = u.chamadas + EXCLUDED.chamadas, falhas = u.falhas + EXCLUDED.falhas, entrada = u.entrada + EXCLUDED.entrada,
    saida = u.saida + EXCLUDED.saida, cache_leitura = u.cache_leitura + EXCLUDED.cache_leitura, cache_escrita = u.cache_escrita + EXCLUDED.cache_escrita,
    audio_segundos = u.audio_segundos + EXCLUDED.audio_segundos,   -- sql/240
    cache_escrita_1h = u.cache_escrita_1h + EXCLUDED.cache_escrita_1h;   -- sql/371
  -- A limpeza dos 13 meses, uma vez por dia (a primeira chamada do dia grava a marca em avisos_internos_dia).
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('ia_uso_limpeza', rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING 1 INTO n;
  IF n IS NOT NULL THEN
    DELETE FROM ia_uso WHERE dia < rx_central_hoje() - interval '13 months';
    DELETE FROM ia_uso_clinica WHERE dia < rx_central_hoje() - interval '13 months';   -- sql/371
  END IF;
  -- sql/371 (DEC-611): a mesma soma por clínica, no próprio bloco: um erro aqui nunca desfaz a soma geral.
  BEGIN
    SELECT c.cliente_id INTO v_cli FROM cadastro c
     WHERE c.cliente_id = NULLIF(btrim(p->>'cliente_id'), '')
        OR (NULLIF(btrim(p->>'cliente_id'), '') IS NULL AND NULLIF(btrim(p->>'caixa'), '') IS NOT NULL
            AND btrim(p->>'caixa') IN (btrim(c.inbox_id), btrim(c.inbox_id_teste)))
     ORDER BY (upper(btrim(c.ativo)) = 'SIM') DESC NULLS LAST, c.row_number LIMIT 1;
    IF v_cli IS NOT NULL THEN
      INSERT INTO ia_uso_clinica AS u (dia, cliente_id, origem, modelo, chamadas, falhas, entrada, saida, cache_leitura, cache_escrita, cache_escrita_1h, audio_segundos)
      VALUES (rx_central_hoje(), v_cli, v_origem, v_modelo,
              CASE WHEN (p->>'ok')::boolean IS TRUE THEN 1 ELSE 0 END, CASE WHEN (p->>'ok')::boolean IS TRUE THEN 0 ELSE 1 END,
              GREATEST(COALESCE((p->>'entrada')::bigint, 0), 0), GREATEST(COALESCE((p->>'saida')::bigint, 0), 0),
              GREATEST(COALESCE((p->>'cache_leitura')::bigint, 0), 0), GREATEST(COALESCE((p->>'cache_escrita')::bigint, 0), 0), v_e1h,
              GREATEST(COALESCE(ceil((p->>'audio_segundos')::numeric)::bigint, 0), 0))
      ON CONFLICT (dia, cliente_id, origem, modelo) DO UPDATE SET
        chamadas = u.chamadas + EXCLUDED.chamadas, falhas = u.falhas + EXCLUDED.falhas, entrada = u.entrada + EXCLUDED.entrada,
        saida = u.saida + EXCLUDED.saida, cache_leitura = u.cache_leitura + EXCLUDED.cache_leitura, cache_escrita = u.cache_escrita + EXCLUDED.cache_escrita,
        cache_escrita_1h = u.cache_escrita_1h + EXCLUDED.cache_escrita_1h, audio_segundos = u.audio_segundos + EXCLUDED.audio_segundos;
    END IF;
  EXCEPTION WHEN others THEN NULL;
  END;
  -- sql/239 (DEC-429): o aviso do mês, no próprio bloco: um erro dele nunca desfaz a soma na ia_uso.
  BEGIN
    PERFORM rx_ia_custo_vigiar();
  EXCEPTION WHEN others THEN NULL;
  END;
  RETURN true;
EXCEPTION WHEN others THEN RETURN false;
END $$;
COMMENT ON FUNCTION rx_ia_uso_registrar(jsonb) IS 'Soma uma chamada da IA no consumo do dia (ia_uso) e, com a clínica conhecida (cliente_id ou caixa), na ia_uso_clinica (sql/371, DEC-611); confere o aviso do custo do mês (sql/239, DEC-429): só números; nunca dá erro. Quem usa: os workflows 08, 10 (o áudio e o documento), 40 e 09 ("Registrar o uso").';

-- ============================================================ 4) o custo do mês com a gravação de 1 hora
-- (cópia da do sql/240; muda só o marcado "sql/371")
CREATE OR REPLACE FUNCTION rx_ia_custo_mes(p_dia date DEFAULT NULL) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH mes AS (SELECT date_trunc('month', COALESCE(p_dia, rx_central_hoje()))::date AS ini),
  dolar AS (SELECT CASE WHEN rx_central_cfg('ia_dolar') ~ '^[0-9]{1,6}(\.[0-9]{1,8})?$' THEN rx_central_cfg('ia_dolar')::numeric ELSE 0 END AS r),
  u AS (
    SELECT u.origem, u.provedor, u.modelo, sum(u.chamadas) AS chamadas, sum(u.entrada) AS entrada, sum(u.saida) AS saida,
           sum(u.cache_leitura) AS cache_leitura, sum(u.cache_escrita) AS cache_escrita, sum(u.audio_segundos) AS audio_segundos,
           sum(u.cache_escrita_1h) AS cache_escrita_1h   -- sql/371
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
           COALESCE((entrada * pe + saida * ps + cache_leitura * pcl + (cache_escrita - cache_escrita_1h) * pce
                     + cache_escrita_1h * 2 * pe) / 1000000.0, 0)   -- sql/371: gravar por 1 hora custa 2x a entrada
            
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
COMMENT ON FUNCTION rx_ia_custo_mes(date) IS 'O custo da IA de um mês (o de hoje, sem argumento), da ia_uso: cada linha pelo preço do modelo que respondeu (rx_ia_preco; o áudio por minuto; a gravação de 1 hora a 2x a entrada, sql/371), em dólar e em reais (ia_dolar), por origem e por modelo, com os modelos sem preço (sql/239, sql/240, DEC-611). Quem usa: rx_central_metricas e rx_ia_custo_vigiar.';

-- ============================================================ 5) apagar a clínica apaga o consumo dela
DO $$
DECLARE
  v_def text := pg_get_functiondef('rx_clinica_apagar(text)'::regprocedure);
  a text := '  DELETE FROM uso_mensagens         WHERE cliente_id = p_cliente_id;';
BEGIN
  IF position('ia_uso_clinica' IN v_def) = 0 THEN
    IF (length(v_def) - length(replace(v_def, a, ''))) / length(a) <> 1 THEN
      RAISE EXCEPTION 'sql/371: o trecho do uso_mensagens não está uma vez só na rx_clinica_apagar; nada foi mudado';
    END IF;
    EXECUTE replace(v_def, a, '  DELETE FROM ia_uso_clinica        WHERE cliente_id = p_cliente_id;   -- sql/371' || chr(10) || a);
  END IF;
END $$;

SELECT rx_leitura_liberar();
