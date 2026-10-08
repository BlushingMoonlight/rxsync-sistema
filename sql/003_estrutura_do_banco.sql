-- Gera um retrato da ESTRUTURA do banco (tabelas, colunas, índices, restrições, funções e views) para o GitHub.
-- Só estrutura: nenhum dado de cliente ou paciente sai daqui. Protegido pelo mesmo token da publicação.
CREATE OR REPLACE FUNCTION rx_estrutura_banco(token text) RETURNS text LANGUAGE plpgsql STABLE AS $f$
DECLARE saida text := ''; r record; cols text; extra text;
BEGIN
  IF token IS NULL OR token = '' OR NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'deploy_token' AND valor = token) THEN
    RAISE EXCEPTION 'Token inválido';
  END IF;
  saida := '-- Estrutura do banco RXSync (gerada automaticamente; não rodar). Fuso do servidor: ' || current_setting('TimeZone') || E'\n\n';
  -- Tabelas
  FOR r IN SELECT c.oid, c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p') ORDER BY c.relname LOOP
    SELECT string_agg('  ' || quote_ident(a.attname) || ' ' || format_type(a.atttypid, a.atttypmod)
             || CASE WHEN a.attnotnull THEN ' NOT NULL' ELSE '' END
             || COALESCE(' DEFAULT ' || pg_get_expr(d.adbin, d.adrelid), ''), E',\n' ORDER BY a.attnum)
      INTO cols FROM pg_attribute a LEFT JOIN pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum
     WHERE a.attrelid = r.oid AND a.attnum > 0 AND NOT a.attisdropped;
    SELECT string_agg(E',\n  CONSTRAINT ' || quote_ident(conname) || ' ' || pg_get_constraintdef(oid), '' ORDER BY conname)
      INTO extra FROM pg_constraint WHERE conrelid = r.oid AND contype IN ('p', 'u', 'f', 'c', 'x');
    saida := saida || 'CREATE TABLE ' || quote_ident(r.relname) || E' (\n' || COALESCE(cols, '') || COALESCE(extra, '') || E'\n);\n';
    SELECT string_agg(i.indexdef || ';', E'\n' ORDER BY i.indexname) INTO extra FROM pg_indexes i
     WHERE i.schemaname = 'public' AND i.tablename = r.relname
       AND NOT EXISTS (SELECT 1 FROM pg_constraint k WHERE k.conname = i.indexname AND k.contype IN ('p', 'u', 'x'));
    IF extra IS NOT NULL THEN saida := saida || extra || E'\n'; END IF;
    saida := saida || E'\n';
  END LOOP;
  -- Views
  FOR r IN SELECT c.relname, pg_get_viewdef(c.oid, true) AS def FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public' AND c.relkind = 'v' ORDER BY c.relname LOOP
    saida := saida || 'CREATE VIEW ' || quote_ident(r.relname) || E' AS\n' || r.def || E'\n\n';
  END LOOP;
  -- Funções criadas por nós (sem as das extensões, como a pgcrypto)
  FOR r IN SELECT p.oid FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = 'public' AND p.prokind IN ('f', 'p')
              AND NOT EXISTS (SELECT 1 FROM pg_depend dp WHERE dp.objid = p.oid AND dp.deptype = 'e')
            ORDER BY p.proname, pg_get_function_identity_arguments(p.oid) LOOP
    saida := saida || pg_get_functiondef(r.oid) || E';\n\n';
  END LOOP;
  -- Extensões
  SELECT string_agg('CREATE EXTENSION IF NOT EXISTS ' || quote_ident(extname) || ';', E'\n' ORDER BY extname) INTO extra
    FROM pg_extension WHERE extname <> 'plpgsql';
  IF extra IS NOT NULL THEN saida := saida || extra || E'\n'; END IF;
  RETURN saida;
END $f$;
