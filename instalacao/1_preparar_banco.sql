-- Rodar UMA vez no Adminer. Prepara o Postgres para receber os SQL que vêm do GitHub.
-- Cada arquivo da pasta sql/ roda uma única vez, inteiro ou nada (se der erro, nada fica pela metade).

CREATE TABLE IF NOT EXISTS deploy_sql (
  arquivo     text PRIMARY KEY,             -- nome do arquivo em sql/ (ex.: 001_feriados_extras.sql)
  hash        text NOT NULL,                -- md5 do conteúdo aplicado
  aplicado_em timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION rx_aplicar_sql(arq text, conteudo text) RETURNS text LANGUAGE plpgsql AS $f$
BEGIN
  IF arq IS NULL OR arq !~ '^[0-9]{3}_[a-z0-9_]+\.sql$' THEN
    RAISE EXCEPTION 'Nome de arquivo inválido: % (use 001_nome.sql)', arq;
  END IF;
  IF EXISTS (SELECT 1 FROM deploy_sql WHERE arquivo = arq) THEN
    -- Já rodou. Se o conteúdo mudou depois, avisa (um SQL aplicado não roda de novo: crie um arquivo novo).
    RETURN CASE WHEN EXISTS (SELECT 1 FROM deploy_sql WHERE arquivo = arq AND hash = md5(conteudo)) THEN 'ja_aplicado' ELSE 'ja_aplicado_diferente' END;
  END IF;
  EXECUTE conteudo;
  INSERT INTO deploy_sql (arquivo, hash) VALUES (arq, md5(conteudo));
  RETURN 'aplicado';
END $f$;
