SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/221 · A trava da publicação no banco: um SQL da pasta sql/ de cada vez (DEC-405; o plano aprovado pelo Jean em
--   15/12/2026, saas-standards orquestrador/fila/publicacao-trava-plano.md, parte 1; o molde é a ml.aplicar_sql da Maria).
-- O que é: a rx_aplicar_sql de novo (a do instalacao/preparar_banco.sql), com uma linha a mais: depois de conferir o
--   token e o nome do arquivo, e antes de olhar o deploy_sql, ela pega a trava pg_advisory_xact_lock(hashtext(
--   'rx_aplicar_sql')), que vale até o fim da transação. Dois pedidos que chegam juntos ao banco (a rodada que a Action deu
--   por perdida ainda rodando quando a seguinte manda o mesmo arquivo) esperam um pelo outro, e o segundo recebe
--   "ja_aplicado", em vez de rodar o SQL ao mesmo tempo e parar na chave do deploy_sql.
--   A espera pela trava tem limite próprio: 4 minutos, menos que os 5 minutos que a Action espera cada resposta
--   (scripts/retentativa.mjs), para a mensagem certa chegar a ela. O SQL mais longo leva até 5 (DEC-122): se o outro
--   passar disso, nada roda agora e a próxima publicação confere.
--   Passou disso, o pedido para com a mensagem "Outra publicação ainda está aplicando um SQL no banco", sem rodar nada;
--   depois da trava, o limite de espera volta ao de antes (cada SQL do 054 em diante põe o seu).
-- Quem usa: o workflow 00 (Aplicar SQL), chamado pela Action "Publicar no banco e no n8n" (scripts/aplicar_sql.mjs).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não. Muda tabela: não.
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_aplicar_sql(token text, arq text, conteudo text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_espera text := current_setting('lock_timeout');
BEGIN
  IF token IS NULL OR token = '' OR NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'deploy_token' AND valor = token) THEN
    RAISE EXCEPTION 'Token de publicação inválido (confira o secret DEPLOY_TOKEN no GitHub).';
  END IF;
  IF arq IS NULL OR arq !~ '^[0-9]{3}_[a-z0-9_]+\.sql$' THEN
    RAISE EXCEPTION 'Nome de arquivo inválido: % (use 001_nome.sql)', arq;
  END IF;
  -- sql/221 (DEC-405): um pedido de cada vez; o segundo espera o primeiro terminar e vê o arquivo já anotado.
  BEGIN
    PERFORM set_config('lock_timeout', '4min', true);
    PERFORM pg_advisory_xact_lock(hashtext('rx_aplicar_sql'));
  EXCEPTION WHEN lock_not_available THEN
    RAISE EXCEPTION 'Outra publicação ainda está aplicando um SQL no banco (esperei 4 minutos). Nada de % rodou agora.', arq;
  END;
  PERFORM set_config('lock_timeout', v_espera, true);
  IF EXISTS (SELECT 1 FROM deploy_sql WHERE arquivo = arq) THEN
    -- Já rodou. Se o conteúdo mudou depois, avisa (um SQL aplicado não roda de novo: crie um arquivo novo).
    RETURN CASE WHEN EXISTS (SELECT 1 FROM deploy_sql WHERE arquivo = arq AND hash = md5(conteudo)) THEN 'ja_aplicado' ELSE 'ja_aplicado_diferente' END;
  END IF;
  EXECUTE conteudo;
  INSERT INTO deploy_sql (arquivo, hash) VALUES (arq, md5(conteudo));
  RETURN 'aplicado';
END $$;
COMMENT ON FUNCTION rx_aplicar_sql(text, text, text) IS 'Workflow 00: aplica um arquivo de sql/ uma vez só, inteiro ou nada, e anota em deploy_sql; um pedido de cada vez (a trava, com até 4 minutos de espera; DEC-405, sql/221).';
