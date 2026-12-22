-- RXSync: datalog da demonstração sob medida do antigo cliente (site; Datalog A).
-- O que é: o registro de uso da demonstração (quem abriu o quê, em qual aparelho, quanto tempo, o que tocou e o que
--   perguntou), as versões do escopo salvas ("Salvar e enviar à RXSync") e as respostas do questionário.
--   Tudo tem o prefixo demo_ para poder ser removido de uma vez depois da negociação (veja o fim deste cabeçalho).
--   Horários gravados no horário de São Paulo (timestamp sem fuso), do jeito que o Jean lê.
-- Quem usa: workflow 42 (Site - Datalog da demo):
--   demo_gravar_eventos  recebe os lotes de eventos do site (no máximo 50 por envio);
--   demo_salvar          grava uma versão nova do escopo ou do questionário (nunca apaga a anterior);
--   demo_ler             devolve tudo para a página do datalog, só com a chave de leitura certa.
--   As três nunca dão erro: qualquer problema volta como ok = false.
-- Chave de leitura: gerada aqui mesmo, aleatória, e guardada em demo_config. Para pegar no Adminer:
--   SELECT valor FROM demo_config WHERE chave = 'chave_leitura';
-- Pode rodar de novo sem problema: só CREATE ... IF NOT EXISTS, CREATE OR REPLACE e INSERT ... ON CONFLICT DO NOTHING;
--   não apaga nada e não troca a chave.
-- Para remover tudo depois (no Adminer, depois de desligar e apagar o workflow 42):
--   DROP FUNCTION IF EXISTS demo_gravar_eventos(jsonb, text, text), demo_salvar(jsonb, text, text), demo_ler(text),
--     demo_texto(text, integer), demo_codigo(text), demo_usuario(text);
--   DROP TABLE IF EXISTS demo_eventos, demo_dispositivos, demo_escopo, demo_respostas, demo_config;
SET client_min_messages = warning;

-- Configuração da demonstração. Hoje só a chave de leitura da página do datalog.
CREATE TABLE IF NOT EXISTS demo_config (
  chave     text      PRIMARY KEY,                                                -- nome da configuração (ex.: 'chave_leitura')
  valor     text      NOT NULL,                                                   -- valor
  criado_em timestamp NOT NULL DEFAULT (now() AT TIME ZONE 'America/Sao_Paulo')   -- quando foi criada (São Paulo)
);
INSERT INTO demo_config (chave, valor)
VALUES ('chave_leitura', 'demo_' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''))
ON CONFLICT (chave) DO NOTHING;

-- Aparelhos que abriram a demonstração (um por navegador; o código fica guardado no próprio navegador).
CREATE TABLE IF NOT EXISTS demo_dispositivos (
  aparelho     text      PRIMARY KEY,               -- código do aparelho (gerado e guardado no navegador)
  usuario      text      NOT NULL DEFAULT '',       -- último usuário escolhido na home (admin, o do médico ou convidado)
  navegador    text      NOT NULL DEFAULT '',       -- navegador (user-agent, cortado em 300 letras)
  primeiro_ip  text      NOT NULL DEFAULT '',       -- IP da primeira visita (cabeçalho x-forwarded-for)
  ultimo_ip    text      NOT NULL DEFAULT '',       -- IP mais recente
  primeira_vez timestamp NOT NULL,                  -- primeiro evento recebido (São Paulo)
  ultima_vez   timestamp NOT NULL,                  -- último evento recebido (São Paulo)
  eventos      integer   NOT NULL DEFAULT 0         -- quantos eventos este aparelho já mandou
);

-- Eventos: páginas e telas abertas (com o tempo), toques, troca de estilo, mudanças no escopo, perguntas nos chats.
CREATE TABLE IF NOT EXISTS demo_eventos (
  id          bigserial PRIMARY KEY,                                                -- número do evento
  quando      timestamp NOT NULL,                                                   -- quando aconteceu no aparelho (São Paulo)
  recebido_em timestamp NOT NULL DEFAULT (now() AT TIME ZONE 'America/Sao_Paulo'),  -- quando chegou ao servidor (São Paulo)
  usuario     text      NOT NULL DEFAULT '',                                        -- admin, o do médico ou convidado
  aparelho    text      NOT NULL DEFAULT '',                                        -- código do aparelho
  sessao      text      NOT NULL DEFAULT '',                                        -- código da sessão (uma por abertura da demonstração)
  ip          text      NOT NULL DEFAULT '',                                        -- IP (cabeçalho x-forwarded-for)
  navegador   text      NOT NULL DEFAULT '',                                        -- navegador (user-agent, cortado)
  pagina      text      NOT NULL DEFAULT '',                                        -- home, app, painel, escopo, questionario
  tela        text      NOT NULL DEFAULT '',                                        -- tela aberta (ex.: agenda, central-paciente)
  acao        text      NOT NULL DEFAULT '',                                        -- o que aconteceu (ex.: abriu, saiu, tocou, estilo, pergunta)
  detalhe     jsonb     NOT NULL DEFAULT '{}'::jsonb                                -- detalhes (tempo na tela, texto do botão, pergunta etc.)
);
CREATE INDEX IF NOT EXISTS demo_eventos_quando  ON demo_eventos (quando);
CREATE INDEX IF NOT EXISTS demo_eventos_usuario ON demo_eventos (usuario, quando);

-- Escopo salvo: cada "Salvar e enviar à RXSync" vira uma versão nova; nada é apagado.
CREATE TABLE IF NOT EXISTS demo_escopo (
  id            bigserial PRIMARY KEY,                                                -- número da versão salva
  quando        timestamp NOT NULL DEFAULT (now() AT TIME ZONE 'America/Sao_Paulo'),  -- quando foi salva (São Paulo)
  usuario       text      NOT NULL DEFAULT '',                                        -- quem salvou
  aparelho      text      NOT NULL DEFAULT '',                                        -- de qual aparelho
  sessao        text      NOT NULL DEFAULT '',                                        -- em qual sessão
  ip            text      NOT NULL DEFAULT '',                                        -- IP (cabeçalho x-forwarded-for)
  navegador     text      NOT NULL DEFAULT '',                                        -- navegador (user-agent, cortado)
  versao_escopo text      NOT NULL DEFAULT '',                                        -- versão do escopo na página (ex.: '7')
  marcacoes     jsonb     NOT NULL DEFAULT '{}'::jsonb,                               -- incluir, dúvida e tirar de cada item
  anotacoes     jsonb     NOT NULL DEFAULT '{}'::jsonb,                               -- anotações por item
  desligados    jsonb     NOT NULL DEFAULT '[]'::jsonb,                               -- itens tirados (apagados na demonstração)
  total         jsonb     NOT NULL DEFAULT '{}'::jsonb                                -- total da página na hora de salvar
);

-- Respostas do questionário: cada envio vira uma versão nova; nada é apagado.
CREATE TABLE IF NOT EXISTS demo_respostas (
  id        bigserial PRIMARY KEY,                                                -- número do envio
  quando    timestamp NOT NULL DEFAULT (now() AT TIME ZONE 'America/Sao_Paulo'),  -- quando foi enviado (São Paulo)
  usuario   text      NOT NULL DEFAULT '',                                        -- quem respondeu
  aparelho  text      NOT NULL DEFAULT '',                                        -- de qual aparelho
  sessao    text      NOT NULL DEFAULT '',                                        -- em qual sessão
  ip        text      NOT NULL DEFAULT '',                                        -- IP (cabeçalho x-forwarded-for)
  navegador text      NOT NULL DEFAULT '',                                        -- navegador (user-agent, cortado)
  respostas jsonb     NOT NULL DEFAULT '{}'::jsonb                                -- respostas, por número da pergunta
);

-- Texto curto e limpo: sem caracteres de controle, cortado no tamanho pedido.
CREATE OR REPLACE FUNCTION demo_texto(p_valor text, p_max integer) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT left(btrim(regexp_replace(COALESCE(p_valor, ''), '[[:cntrl:]]', ' ', 'g')), p_max);
$$;

-- Código de aparelho ou de sessão: só letras, números e hífen, até 64.
CREATE OR REPLACE FUNCTION demo_codigo(p_valor text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT left(regexp_replace(COALESCE(p_valor, ''), '[^A-Za-z0-9-]', '', 'g'), 64);
$$;

-- Usuário da demonstração: admin, o do médico ou convidado (qualquer outro vira 'outro').
CREATE OR REPLACE FUNCTION demo_usuario(p_valor text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN lower(COALESCE(p_valor, '')) IN ('admin', 'medico', 'convidado') THEN lower(p_valor) ELSE 'outro' END;
$$;

-- Grava um lote de eventos. p_lote: {usuario, aparelho, sessao, eventos: [{t (milissegundos), pagina, tela, acao, detalhe}]}.
-- Limites: 50 eventos por envio, detalhe de até 2.000 letras, 100 mil eventos por dia no total.
-- O horário do aparelho só vale se estiver entre 2 dias atrás e 5 minutos à frente; fora disso, vale o horário de chegada.
CREATE OR REPLACE FUNCTION demo_gravar_eventos(p_lote jsonb, p_ip text, p_navegador text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_agora     timestamp := now() AT TIME ZONE 'America/Sao_Paulo';
  v_usuario   text;
  v_aparelho  text;
  v_sessao    text;
  v_ip        text := demo_texto(split_part(COALESCE(p_ip, ''), ',', 1), 60);
  v_navegador text := demo_texto(p_navegador, 300);
  v_gravados  integer := 0;
BEGIN
  IF p_lote IS NULL OR jsonb_typeof(p_lote) <> 'object' OR jsonb_typeof(p_lote->'eventos') <> 'array' THEN
    RETURN json_build_object('ok', false, 'motivo', 'formato');
  END IF;
  v_usuario  := demo_usuario(p_lote->>'usuario');
  v_aparelho := demo_codigo(p_lote->>'aparelho');
  v_sessao   := demo_codigo(p_lote->>'sessao');
  IF v_aparelho = '' THEN RETURN json_build_object('ok', false, 'motivo', 'aparelho'); END IF;
  IF (SELECT count(*) FROM demo_eventos WHERE recebido_em > v_agora - interval '1 day') >= 100000 THEN
    RETURN json_build_object('ok', false, 'motivo', 'limite');
  END IF;

  INSERT INTO demo_eventos (quando, usuario, aparelho, sessao, ip, navegador, pagina, tela, acao, detalhe)
  SELECT
    CASE WHEN e.t BETWEEN extract(epoch FROM now() - interval '2 days') * 1000 AND extract(epoch FROM now() + interval '5 minutes') * 1000
         THEN to_timestamp(e.t / 1000.0) AT TIME ZONE 'America/Sao_Paulo' ELSE v_agora END,
    v_usuario, v_aparelho, v_sessao, v_ip, v_navegador,
    demo_texto(e.ev->>'pagina', 40), demo_texto(e.ev->>'tela', 120), demo_texto(e.ev->>'acao', 60),
    CASE WHEN jsonb_typeof(e.ev->'detalhe') = 'object' AND length((e.ev->'detalhe')::text) <= 2000 THEN e.ev->'detalhe'
         WHEN jsonb_typeof(e.ev->'detalhe') = 'string' THEN jsonb_build_object('texto', left(e.ev->>'detalhe', 2000))
         WHEN e.ev ? 'detalhe' THEN jsonb_build_object('cortado', left((e.ev->'detalhe')::text, 2000))
         ELSE '{}'::jsonb END
  FROM (
    SELECT x.ev, CASE WHEN jsonb_typeof(x.ev->'t') = 'number' THEN (x.ev->>'t')::numeric ELSE NULL END AS t
    FROM jsonb_array_elements(p_lote->'eventos') WITH ORDINALITY AS x(ev, n)
    WHERE x.n <= 50 AND jsonb_typeof(x.ev) = 'object'
  ) e;
  GET DIAGNOSTICS v_gravados = ROW_COUNT;

  INSERT INTO demo_dispositivos (aparelho, usuario, navegador, primeiro_ip, ultimo_ip, primeira_vez, ultima_vez, eventos)
  VALUES (v_aparelho, v_usuario, v_navegador, v_ip, v_ip, v_agora, v_agora, v_gravados)
  ON CONFLICT (aparelho) DO UPDATE SET usuario = EXCLUDED.usuario, navegador = EXCLUDED.navegador, ultimo_ip = EXCLUDED.ultimo_ip,
    ultima_vez = EXCLUDED.ultima_vez, eventos = demo_dispositivos.eventos + EXCLUDED.eventos;

  RETURN json_build_object('ok', true, 'gravados', v_gravados);
EXCEPTION WHEN OTHERS THEN
  RETURN json_build_object('ok', false, 'motivo', 'interno');
END;
$$;

-- Grava uma versão nova do escopo ou do questionário. p_dados: {tipo: 'escopo' ou 'questionario', usuario, aparelho, sessao, ...}.
-- Escopo: versao, marcacoes, anotacoes, desligados, total. Questionário: respostas. Até 100 mil letras por envio
-- e 500 envios por dia no total. Devolve o número e o horário (São Paulo) da versão gravada.
CREATE OR REPLACE FUNCTION demo_salvar(p_dados jsonb, p_ip text, p_navegador text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_agora     timestamp := now() AT TIME ZONE 'America/Sao_Paulo';
  v_tipo      text;
  v_ip        text := demo_texto(split_part(COALESCE(p_ip, ''), ',', 1), 60);
  v_navegador text := demo_texto(p_navegador, 300);
  v_id        bigint;
BEGIN
  IF p_dados IS NULL OR jsonb_typeof(p_dados) <> 'object' OR length(p_dados::text) > 100000 THEN
    RETURN json_build_object('ok', false, 'motivo', 'formato');
  END IF;
  v_tipo := p_dados->>'tipo';
  IF (SELECT count(*) FROM demo_escopo WHERE quando > v_agora - interval '1 day')
   + (SELECT count(*) FROM demo_respostas WHERE quando > v_agora - interval '1 day') >= 500 THEN
    RETURN json_build_object('ok', false, 'motivo', 'limite');
  END IF;
  IF v_tipo = 'escopo' THEN
    INSERT INTO demo_escopo (quando, usuario, aparelho, sessao, ip, navegador, versao_escopo, marcacoes, anotacoes, desligados, total)
    VALUES (v_agora, demo_usuario(p_dados->>'usuario'), demo_codigo(p_dados->>'aparelho'), demo_codigo(p_dados->>'sessao'), v_ip, v_navegador,
      demo_texto(p_dados->>'versao', 10),
      CASE WHEN jsonb_typeof(p_dados->'marcacoes') = 'object' THEN p_dados->'marcacoes' ELSE '{}'::jsonb END,
      CASE WHEN jsonb_typeof(p_dados->'anotacoes') = 'object' THEN p_dados->'anotacoes' ELSE '{}'::jsonb END,
      CASE WHEN jsonb_typeof(p_dados->'desligados') = 'array' THEN p_dados->'desligados' ELSE '[]'::jsonb END,
      CASE WHEN jsonb_typeof(p_dados->'total') = 'object' THEN p_dados->'total' ELSE '{}'::jsonb END)
    RETURNING id INTO v_id;
  ELSIF v_tipo = 'questionario' THEN
    INSERT INTO demo_respostas (quando, usuario, aparelho, sessao, ip, navegador, respostas)
    VALUES (v_agora, demo_usuario(p_dados->>'usuario'), demo_codigo(p_dados->>'aparelho'), demo_codigo(p_dados->>'sessao'), v_ip, v_navegador,
      CASE WHEN jsonb_typeof(p_dados->'respostas') = 'object' THEN p_dados->'respostas' ELSE '{}'::jsonb END)
    RETURNING id INTO v_id;
  ELSE
    RETURN json_build_object('ok', false, 'motivo', 'tipo');
  END IF;
  RETURN json_build_object('ok', true, 'tipo', v_tipo, 'id', v_id, 'quando', to_char(v_agora, 'DD/MM/YYYY HH24:MI'));
EXCEPTION WHEN OTHERS THEN
  RETURN json_build_object('ok', false, 'motivo', 'interno');
END;
$$;

-- Tudo para a página do datalog, só com a chave certa (senão devolve NULL e o workflow não manda nada).
-- Eventos: os 50 mil mais recentes. Horários em texto no formato AAAA-MM-DD HH:MM:SS (São Paulo).
CREATE OR REPLACE FUNCTION demo_ler(p_chave text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE
  v_chave text;
BEGIN
  SELECT valor INTO v_chave FROM demo_config WHERE chave = 'chave_leitura';
  IF v_chave IS NULL OR COALESCE(p_chave, '') = '' OR p_chave <> v_chave THEN RETURN NULL; END IF;
  RETURN jsonb_build_object(
    'agora', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'),
    'dispositivos', COALESCE((SELECT jsonb_agg(jsonb_build_object('aparelho', d.aparelho, 'usuario', d.usuario, 'navegador', d.navegador,
        'primeiro_ip', d.primeiro_ip, 'ultimo_ip', d.ultimo_ip, 'primeira_vez', to_char(d.primeira_vez, 'YYYY-MM-DD HH24:MI:SS'),
        'ultima_vez', to_char(d.ultima_vez, 'YYYY-MM-DD HH24:MI:SS'), 'eventos', d.eventos) ORDER BY d.ultima_vez DESC) FROM demo_dispositivos d), '[]'::jsonb),
    'eventos', COALESCE((SELECT jsonb_agg(jsonb_build_array(e.id, to_char(e.quando, 'YYYY-MM-DD HH24:MI:SS'), e.usuario, e.aparelho, e.sessao,
        e.ip, e.pagina, e.tela, e.acao, e.detalhe) ORDER BY e.quando, e.id)
      FROM (SELECT * FROM demo_eventos ORDER BY quando DESC, id DESC LIMIT 50000) e), '[]'::jsonb),
    'escopo', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', s.id, 'quando', to_char(s.quando, 'YYYY-MM-DD HH24:MI:SS'), 'usuario', s.usuario,
        'aparelho', s.aparelho, 'sessao', s.sessao, 'ip', s.ip, 'versao', s.versao_escopo, 'marcacoes', s.marcacoes, 'anotacoes', s.anotacoes,
        'desligados', s.desligados, 'total', s.total) ORDER BY s.id) FROM demo_escopo s), '[]'::jsonb),
    'respostas', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', r.id, 'quando', to_char(r.quando, 'YYYY-MM-DD HH24:MI:SS'), 'usuario', r.usuario,
        'aparelho', r.aparelho, 'sessao', r.sessao, 'ip', r.ip, 'respostas', r.respostas) ORDER BY r.id) FROM demo_respostas r), '[]'::jsonb),
    'colunas_eventos', jsonb_build_array('id', 'quando', 'usuario', 'aparelho', 'sessao', 'ip', 'pagina', 'tela', 'acao', 'detalhe')
  );
EXCEPTION WHEN OTHERS THEN
  RETURN NULL;
END;
$$;
