-- Fase 4 (DEC-233 e DEC-234; plano docs/planos/2026-12-01-fase4.md, seções 4.5 a 4.7): grava no banco novo as linhas que
-- o workflow 07 leu no banco de hoje, numa transação só. Quem usa: o 07 (ação "copiar"), depois da montagem; o
-- scripts/fase4_teste.mjs. Não fica no sql/ porque não é do produto: sai no PR 6 do plano. Pode rodar de novo.
--
-- dados: {"tabelas": {"<tabela>": [linhas]}, "contadores": [{"nome", "valor"}], "vem": {"<tabela>": n}, "esvaziar": [tabelas]}
-- fora:  as clínicas que não vêm (a CLI-903 e a interna de hoje), para conferir o zero no fim.
-- Devolve só números e nomes de tabela: nenhuma linha sai daqui.
CREATE OR REPLACE FUNCTION rx_fase4_gravar(dados jsonb, fora text[]) RETURNS jsonb LANGUAGE plpgsql AS $f$
DECLARE
  tabelas text[] := ARRAY(SELECT jsonb_object_keys(dados->'tabelas') ORDER BY 1);
  ordem text[]; t text; n bigint; origem text; gravado text; relatorio jsonb := '[]'::jsonb; c jsonb;
  v_interna text; sobrou bigint; problemas jsonb := '[]'::jsonb;
BEGIN
  -- Toda tabela pedida existe aqui (a montagem é a mesma do banco de hoje).
  FOREACH t IN ARRAY tabelas LOOP
    IF to_regclass('public.' || quote_ident(t)) IS NULL THEN RAISE EXCEPTION 'A tabela % não existe no banco novo', t; END IF;
  END LOOP;
  -- A ordem da gravação: quem é referenciado antes de quem referencia (as ligações do próprio banco).
  WITH RECURSIVE dep AS (
    SELECT c.relname::text AS tab, 0 AS nivel FROM pg_class c JOIN pg_namespace s ON s.oid = c.relnamespace
      WHERE s.nspname = 'public' AND c.relname::text = ANY (tabelas)
    UNION ALL
    SELECT f.conrelid::regclass::text, d.nivel + 1 FROM pg_constraint f JOIN dep d ON f.confrelid::regclass::text = d.tab
      WHERE f.contype = 'f' AND f.conrelid::regclass::text = ANY (tabelas) AND f.conrelid <> f.confrelid AND d.nivel < 20)
  SELECT array_agg(x.tab ORDER BY x.nivel, x.tab) INTO ordem FROM (SELECT dep.tab, max(dep.nivel) AS nivel FROM dep GROUP BY dep.tab) x;

  -- A clínica interna que a montagem criou fica (DEC-233, Q-F4-6): guardada antes de esvaziar, gravada de volta no fim.
  SELECT c.cliente_id INTO v_interna FROM cadastro c WHERE c.interna = 'SIM' LIMIT 1;
  DROP TABLE IF EXISTS fase4_interna;
  CREATE TEMP TABLE fase4_interna ON COMMIT DROP AS SELECT * FROM cadastro c WHERE c.interna = 'SIM';

  -- Os gatilhos de quem recebe cópia ficam desligados do esvaziamento até o fim da gravação (4.5, passo 0).
  FOREACH t IN ARRAY tabelas LOOP EXECUTE format('ALTER TABLE %I DISABLE TRIGGER USER', t); END LOOP;
  EXECUTE 'TRUNCATE ' || (SELECT string_agg(format('%I', x), ', ') FROM unnest(tabelas) x);

  FOREACH t IN ARRAY ordem LOOP
    EXECUTE format('INSERT INTO %I SELECT * FROM jsonb_populate_recordset(NULL::%I, $1)', t, t) USING dados->'tabelas'->t;
    GET DIAGNOSTICS n = ROW_COUNT;
    -- A impressão digital, nos dois lados, no mesmo banco e na mesma sessão (o mesmo fuso): o que chegou e o que ficou.
    EXECUTE format('SELECT md5(coalesce(string_agg(j, ''|'' ORDER BY j), '''')) FROM (SELECT to_jsonb(x)::text AS j FROM jsonb_populate_recordset(NULL::%I, $1) x) y', t)
      INTO origem USING dados->'tabelas'->t;
    EXECUTE format('SELECT md5(coalesce(string_agg(j, ''|'' ORDER BY j), '''')) FROM (SELECT to_jsonb(x)::text AS j FROM %I x) y', t) INTO gravado;
    relatorio := relatorio || jsonb_build_object('tabela', t, 'vem', coalesce((dados->'vem'->>t)::bigint, -1),
      'chegou', jsonb_array_length(coalesce(dados->'tabelas'->t, '[]'::jsonb)), 'gravadas', n,
      'igual', origem = gravado AND n = coalesce((dados->'vem'->>t)::bigint, -1));
  END LOOP;

  -- Os contadores: o valor atual do banco de hoje (4.6).
  FOR c IN SELECT * FROM jsonb_array_elements(coalesce(dados->'contadores', '[]'::jsonb)) LOOP
    IF to_regclass('public.' || quote_ident(c->>'nome')) IS NOT NULL THEN
      IF c->>'valor' IS NULL THEN PERFORM setval(quote_ident(c->>'nome'), 1, false);
      ELSE PERFORM setval(quote_ident(c->>'nome'), (c->>'valor')::bigint, true); END IF;
    END IF;
  END LOOP;

  -- A interna da montagem de volta, com número novo (o dela pode já ser de uma clínica que veio).
  IF v_interna IS NOT NULL AND EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = v_interna) THEN
    RAISE EXCEPTION 'A clínica interna da montagem (%) tem o mesmo código de uma clínica que veio do banco de hoje', v_interna;
  END IF;
  IF v_interna IS NOT NULL THEN
    INSERT INTO cadastro SELECT (jsonb_populate_record(NULL::cadastro,
      to_jsonb(i) || jsonb_build_object('row_number', nextval(pg_get_serial_sequence('cadastro', 'row_number'))))).* FROM fase4_interna i;
  END IF;

  FOREACH t IN ARRAY tabelas LOOP EXECUTE format('ALTER TABLE %I ENABLE TRIGGER USER', t); END LOOP;

  -- As tabelas que não recebem cópia nascem vazias (4.5, passo 3): o que a montagem deixou nelas sai (menos o deploy_sql).
  FOR t IN SELECT jsonb_array_elements_text(coalesce(dados->'esvaziar', '[]'::jsonb)) LOOP
    CONTINUE WHEN t = 'deploy_sql' OR to_regclass('public.' || quote_ident(t)) IS NULL;
    EXECUTE format('DELETE FROM %I', t);
    GET DIAGNOSTICS n = ROW_COUNT;
    IF n > 0 THEN relatorio := relatorio || jsonb_build_object('tabela', t, 'vem', 0, 'chegou', 0, 'gravadas', 0, 'igual', true, 'da_montagem_saiu', n); END IF;
  END LOOP;

  -- O zero das clínicas que não vêm (DEC-234): nenhuma linha delas em nenhuma tabela com o código da clínica.
  FOR t IN SELECT table_name FROM information_schema.columns WHERE table_schema = 'public' AND column_name = 'cliente_id' LOOP
    EXECUTE format('SELECT count(*) FROM %I WHERE cliente_id = ANY ($1) AND cliente_id IS DISTINCT FROM $2', t) INTO sobrou USING fora, v_interna;
    IF sobrou > 0 THEN problemas := problemas || jsonb_build_object('tabela', t, 'linhas_de_quem_nao_vem', sobrou); END IF;
  END LOOP;
  -- E onde o código da clínica mora fora da coluna cliente_id: o registro da Central (detalhe) e o estado dos workflows.
  SELECT count(*) INTO sobrou FROM central_registro r WHERE r.detalhe->>'cliente_id' = ANY (fora) AND r.detalhe->>'cliente_id' IS DISTINCT FROM v_interna;
  IF sobrou > 0 THEN problemas := problemas || jsonb_build_object('tabela', 'central_registro', 'linhas_de_quem_nao_vem', sobrou); END IF;
  SELECT count(*) INTO sobrou FROM estado_workflows e, unnest(fora) f(c) WHERE f.c IS DISTINCT FROM v_interna AND (e.chave LIKE '%' || f.c || '%' OR e.valor::text LIKE '%' || f.c || '%');
  IF sobrou > 0 THEN problemas := problemas || jsonb_build_object('tabela', 'estado_workflows', 'linhas_de_quem_nao_vem', sobrou); END IF;
  IF jsonb_array_length(problemas) > 0 OR EXISTS (SELECT 1 FROM jsonb_array_elements(relatorio) r WHERE NOT (r->>'igual')::boolean) THEN
    RAISE EXCEPTION 'A cópia não bateu (nada ficou gravado): %', jsonb_build_object('tabelas', (SELECT jsonb_agg(r) FROM jsonb_array_elements(relatorio) r WHERE NOT (r->>'igual')::boolean), 'zero', problemas)::text;
  END IF;
  RETURN jsonb_build_object('tabelas', relatorio, 'interna_da_montagem', v_interna IS NOT NULL);
EXCEPTION WHEN OTHERS THEN
  -- Os erros desta função levam só números e nomes. Um erro do Postgres numa linha (tipo, chave repetida) pode trazer o
  -- valor da linha na mensagem: ele vira só a tabela e o código do erro, e nada fica gravado.
  IF SQLERRM LIKE 'A cópia não bateu%' OR SQLERRM LIKE 'A tabela %' OR SQLERRM LIKE 'A clínica interna%' THEN RAISE; END IF;
  RAISE EXCEPTION 'A cópia falhou na tabela % (código do erro %): nada ficou gravado', coalesce(t, '?'), SQLSTATE;
END $f$;
