-- Rodar UMA vez: aplicado pelo 07 na montagem do banco `rxsync` (Fase 4) ou no terminal do Postgres. Prepara o Postgres para receber os SQL que vêm do GitHub.
-- Cada arquivo da pasta sql/ roda uma única vez, inteiro ou nada (se der erro, nada fica pela metade).
-- Troque TROQUE_PELO_TOKEN pelo mesmo valor do secret DEPLOY_TOKEN do GitHub.

CREATE TABLE IF NOT EXISTS config_segredos (nome text PRIMARY KEY, valor text NOT NULL);
INSERT INTO config_segredos (nome, valor) VALUES ('deploy_token', 'TROQUE_PELO_TOKEN')
ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;

CREATE TABLE IF NOT EXISTS deploy_sql (
  arquivo     text PRIMARY KEY,
  hash        text NOT NULL,
  aplicado_em timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION rx_aplicar_sql(token text, arq text, conteudo text) RETURNS text LANGUAGE plpgsql AS $f$
BEGIN
  IF token IS NULL OR token = '' OR NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'deploy_token' AND valor = token) THEN
    RAISE EXCEPTION 'Token de publicação inválido (confira o secret DEPLOY_TOKEN no GitHub).';
  END IF;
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
