CREATE OR REPLACE FUNCTION rx_fase4(op text, t text, arq text) RETURNS jsonb LANGUAGE plpgsql AS $f$
-- Fase 4 (DEC-233; plano docs/planos/2026-12-01-fase4.md, seção 4.3): a montagem do banco novo pelo workflow 07.
-- op 'executar': roda o arquivo t inteiro (ou nada) e, se arq vier (um sql/NNN_*.sql), grava no deploy_sql o nome e o
-- resumo, como o 00 grava (rx_aplicar_sql), para o 00 do n8n novo ver tudo como já aplicado.
-- op 'aplicados': a lista do deploy_sql (vazia se a tabela ainda não existe).
DECLARE r jsonb;
BEGIN
  IF op = 'executar' THEN
    EXECUTE t;
    IF coalesce(arq, '') <> '' THEN
      IF arq !~ '^[0-9]{3}_[a-z0-9_]+\.sql$' THEN RAISE EXCEPTION 'Nome de arquivo inválido: %', arq; END IF;
      INSERT INTO deploy_sql (arquivo, hash) VALUES (arq, md5(t));
    END IF;
    RETURN jsonb_build_object('ok', true);
  ELSIF op = 'aplicados' THEN
    IF to_regclass('public.deploy_sql') IS NULL THEN RETURN '[]'::jsonb; END IF;
    EXECUTE 'SELECT coalesce(jsonb_agg(jsonb_build_object(''arquivo'', arquivo, ''hash'', hash) ORDER BY arquivo), ''[]''::jsonb) FROM deploy_sql' INTO r;
    RETURN r;
  END IF;
  RAISE EXCEPTION 'Operação desconhecida: %', op;
END $f$;
