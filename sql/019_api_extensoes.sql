-- RXSync: API para extensões, núcleo (Projeto 1, Lote 5, itens 33, 34 e 36).
-- O que é: as chaves de acesso da API (uma clínica Enterprise pode ter até 2 ativas), o registro de cada uso e as
--   funções que criam, revogam e conferem uma chave. A chave inteira só aparece uma vez, na hora em que é criada;
--   o banco guarda só a versão embaralhada (SHA-256, função própria do Postgres, sem extensão nova) e o começo
--   da chave (prefixo), para a equipe reconhecer qual é qual.
--   rx_api_autorizar confere a chave, o plano (Enterprise e cliente ativo) e os limites de chamadas (por minuto e
--   por dia, guardados em cada chave; só contam as chamadas aceitas) e registra o uso. Nunca dá erro: qualquer falha volta como erro 'interno'.
-- Quem usa: workflow 26 (API para extensões) chama rx_api_autorizar em toda chamada; workflow 03 apaga o registro
--   de uso com mais de 90 dias. A equipe da RXSync cria e revoga chaves pelo Adminer:
--   SELECT rx_api_chave_criar('CLIENTE-ID', 'nome da chave');   SELECT rx_api_chave_revogar('rx_1234567');
-- Pode rodar de novo sem problema: só CREATE ... IF NOT EXISTS e CREATE OR REPLACE; não apaga nada.
SET client_min_messages = warning;

-- Chaves de acesso (item 36). Revogar não apaga: a linha fica, com revogada_em preenchido.
CREATE TABLE IF NOT EXISTS api_chaves (
  id             bigserial   PRIMARY KEY,                 -- código da chave
  cliente_id     text        NOT NULL,                    -- a clínica dona da chave (só ela é vista pela API)
  prefixo        text        NOT NULL,                    -- começo da chave ("rx_" + 7 letras), para reconhecer qual é qual
  hash           text        NOT NULL UNIQUE,             -- SHA-256 da chave inteira, em hexadecimal (a chave não é guardada)
  nome           text        NOT NULL DEFAULT '',         -- apelido dado pela equipe (ex.: "Painel Enterprise")
  limite_minuto  integer     NOT NULL DEFAULT 60,         -- chamadas permitidas por minuto
  limite_dia     integer     NOT NULL DEFAULT 5000,       -- chamadas permitidas por dia (últimas 24 horas)
  criada_em      timestamptz NOT NULL DEFAULT now(),      -- quando foi criada
  revogada_em    timestamptz,                             -- quando foi revogada; vazio = ativa
  ultimo_uso_em  timestamptz                              -- último uso aceito
);
CREATE INDEX IF NOT EXISTS api_chaves_cliente ON api_chaves (cliente_id);

-- Registro de cada uso (item 36): toda chamada, aceita ou recusada. Apagado depois de 90 dias (workflow 03).
CREATE TABLE IF NOT EXISTS api_uso (
  id          bigserial   PRIMARY KEY,                    -- código do registro
  chave_id    bigint,                                     -- a chave usada (api_chaves.id); vazio = chave que não existe
  cliente_id  text,                                       -- a clínica da chave; vazio = chave que não existe
  acao        text        NOT NULL DEFAULT '',            -- a ação pedida (ex.: paciente_consultar)
  resultado   text        NOT NULL DEFAULT '',            -- ok, chave, plano, limite ou interno
  criado_em   timestamptz NOT NULL DEFAULT now()          -- quando a chamada chegou
);
CREATE INDEX IF NOT EXISTS api_uso_chave ON api_uso (chave_id, criado_em);
CREATE INDEX IF NOT EXISTS api_uso_criado ON api_uso (criado_em);

-- Cria uma chave para a clínica e devolve a chave inteira (a única vez em que ela aparece).
-- Só para clínica com plano Enterprise e no máximo 2 chaves ativas por clínica.
CREATE OR REPLACE FUNCTION rx_api_chave_criar(p_cliente text, p_nome text DEFAULT '') RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
  v_chave text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = p_cliente AND btrim(COALESCE(c.plano, '')) ~* '^enterprise') THEN
    RAISE EXCEPTION 'A clínica % não existe ou não está no plano Enterprise.', p_cliente;
  END IF;
  IF (SELECT count(*) FROM api_chaves k WHERE k.cliente_id = p_cliente AND k.revogada_em IS NULL) >= 2 THEN
    RAISE EXCEPTION 'A clínica % já tem 2 chaves ativas. Revogue uma antes (rx_api_chave_revogar).', p_cliente;
  END IF;
  v_chave := 'rx_' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  INSERT INTO api_chaves (cliente_id, prefixo, hash, nome)
  VALUES (p_cliente, left(v_chave, 10), encode(sha256(convert_to(v_chave, 'UTF8')), 'hex'), COALESCE(p_nome, ''));
  RETURN v_chave;
END;
$$;

-- Revoga a(s) chave(s) ativa(s) com esse prefixo e devolve quantas foram revogadas.
CREATE OR REPLACE FUNCTION rx_api_chave_revogar(p_prefixo text) RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE
  v_n integer;
BEGIN
  UPDATE api_chaves SET revogada_em = now() WHERE prefixo = p_prefixo AND revogada_em IS NULL;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
END;
$$;

-- Confere uma chamada da API e registra o uso. Devolve {"ok": true, "cliente_id", "chave_id", "uso_id"} ou
-- {"ok": false, "erro": "chave" | "plano" | "limite" | "interno"}. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_api_autorizar(p_chave text, p_acao text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_acao   text := left(COALESCE(p_acao, ''), 60);
  v_k      api_chaves%ROWTYPE;
  v_erro   text := '';
  v_uso    bigint;
BEGIN
  SELECT * INTO v_k FROM api_chaves k
  WHERE k.hash = encode(sha256(convert_to(COALESCE(p_chave, ''), 'UTF8')), 'hex') AND k.revogada_em IS NULL;
  IF NOT FOUND THEN
    INSERT INTO api_uso (chave_id, cliente_id, acao, resultado) VALUES (NULL, NULL, v_acao, 'chave');
    RETURN json_build_object('ok', false, 'erro', 'chave');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = v_k.cliente_id
                   AND btrim(COALESCE(c.plano, '')) ~* '^enterprise' AND upper(btrim(COALESCE(c.ativo, ''))) = 'SIM') THEN
    v_erro := 'plano';
  ELSIF (SELECT count(*) FROM api_uso u WHERE u.chave_id = v_k.id AND u.resultado = 'ok' AND u.criado_em > now() - interval '1 minute') >= v_k.limite_minuto
     OR (SELECT count(*) FROM api_uso u WHERE u.chave_id = v_k.id AND u.resultado = 'ok' AND u.criado_em > now() - interval '1 day') >= v_k.limite_dia THEN
    v_erro := 'limite';
  END IF;

  INSERT INTO api_uso (chave_id, cliente_id, acao, resultado) VALUES (v_k.id, v_k.cliente_id, v_acao, CASE WHEN v_erro = '' THEN 'ok' ELSE v_erro END)
  RETURNING id INTO v_uso;
  IF v_erro <> '' THEN
    RETURN json_build_object('ok', false, 'erro', v_erro);
  END IF;
  UPDATE api_chaves SET ultimo_uso_em = now() WHERE id = v_k.id;
  RETURN json_build_object('ok', true, 'cliente_id', v_k.cliente_id, 'chave_id', v_k.id, 'uso_id', v_uso);
EXCEPTION WHEN others THEN
  RETURN json_build_object('ok', false, 'erro', 'interno');
END;
$$;
