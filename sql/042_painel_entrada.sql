-- RXSync: entrada do painel da clínica com e-mail e senha (DEC-097; Lote B do plano de login).
-- O que é:
--   1) quem entra no painel é uma PESSOA (painel_usuarios), presa a uma clínica; por enquanto, só o dono, com o e-mail do
--      cadastro (convidar outras pessoas fica para depois, sem mudar o banco). O e-mail de entrada é separado do e-mail
--      do cadastro (o da cobrança). Mesmo e-mail em duas clínicas é recusado, com mensagem;
--   2) entrar = e-mail + senha (bcrypt, 10 caracteres ou mais) + código de 6 dígitos no e-mail (10 minutos, uma vez só, 5
--      erros); "Criar senha" e "Esqueci a senha" pelo mesmo código. Criar a senha pede o aceite dos Termos v5 ("li e
--      aceito", gravado em aceites_documentos com IP e navegador) e troca o token do painel: o link antigo para na hora
--      (os workflows 10, 13 e 26 continuam, porque leem o token do banco);
--   3) "Lembrar este aparelho": uma lembrança que muda a cada uso (painel_aparelhos guarda só o resumo SHA-256), 30 dias
--      sem uso e 90 no máximo. Folga para falha de rede: enquanto a lembrança nova nunca foi usada, a anterior vale por
--      até 24 horas, só do mesmo tipo de aparelho, e devolve a MESMA nova; fora disso é cópia (desativa e avisa por e-mail);
--   4) sessão: sorteada aqui, guardada só como SHA-256, 8 horas no máximo e 2 horas sem uso; vai no cabeçalho
--      x-rxsync-painel, nunca no endereço. rx_painel_token(sessão, token) dá aos workflows 12, 13, 23, 24 e 32 o token
--      interno da clínica (o da sessão, ou o do link antigo enquanto ele valer);
--   5) limites: 5 tentativas erradas do mesmo IP em 15 minutos bloqueiam o IP por 15 minutos; 10 senhas erradas numa conta
--      em 1 hora fazem a conta pedir o código também no aparelho lembrado (e avisam por e-mail); códigos: 1 por minuto,
--      3 por hora e 10 por dia por pessoa, e 10 por hora por IP;
--   6) conexão do WhatsApp: o link conectar.html só mostra o código antes do go-live (o workflow 23 confere; depois dele, o
--      link só diz "conectado"); o "Reconectar" fica dentro do painel (o código aparece na própria tela, só pela sessão);
--      rx_conexao_pedir e o reenvio da Central recusam depois do go-live;
--   7) Central: "reenviar o link do painel" manda "Entrar no painel" (sem token) e "link novo do painel" encerra os acessos
--      (troca o token, encerra as sessões e as lembranças); nenhum e-mail leva mais autoedicao.html?t=;
--   8) trava de preço da prospecção (DEC-096): a taxa de implantação oficial (R$ 999) entra na lista de preços oficiais.
-- Quem usa: workflow 29 (rx_painel_preparar, rx_painel_envio e rx_painel), 12, 13, 23, 24 e 32 (rx_painel_token), 03
--   (rx_painel_limpar), 24
--   (rx_conexao_pedir), 04 (rx_central_cliente), 52 (rx_prosp_precos_oficiais).
-- Pode rodar de novo sem problema: CREATE ... IF NOT EXISTS e CREATE OR REPLACE FUNCTION; não apaga nem muda dado que já
--   existe.
-- Funções copiadas (só os trechos marcados "sql/042" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_conexao_pedir (sql/040), rx_central_cliente (sql/040), rx_prosp_precos_oficiais (sql/041).
SET client_min_messages = warning;

-- ============================================================ 1) tabelas

-- Quem entra no painel (uma pessoa, presa a uma clínica). Começa só com o dono (o e-mail do cadastro).
CREATE TABLE IF NOT EXISTS painel_usuarios (
  id             bigserial   PRIMARY KEY,                 -- número da pessoa
  cliente_id     text        NOT NULL,                    -- a clínica
  email          text        NOT NULL,                    -- e-mail de entrada (minúsculo; separado do e-mail do cadastro)
  papel          text        NOT NULL DEFAULT 'dono',     -- dono (por enquanto o único)
  senha_hash     text,                                    -- bcrypt da senha (vazio = ainda não criou)
  senha_em       timestamptz,                             -- quando a senha foi criada ou trocada
  criado_em      timestamptz NOT NULL DEFAULT now(),      -- quando a pessoa entrou na lista
  desativado_em  timestamptz                              -- saiu da clínica (não entra mais)
);
CREATE UNIQUE INDEX IF NOT EXISTS painel_usuarios_email ON painel_usuarios (email);
CREATE INDEX IF NOT EXISTS painel_usuarios_cliente ON painel_usuarios (cliente_id);
COMMENT ON TABLE painel_usuarios IS 'Quem entra no painel (DEC-097): uma pessoa por e-mail, presa a uma clínica; por enquanto só o dono.';

-- Código de 6 dígitos (entrar ou criar/trocar a senha) e o desafio que fica na aba que pediu.
CREATE TABLE IF NOT EXISTS painel_desafios (
  id           bigserial   PRIMARY KEY,                   -- número
  hash         text        NOT NULL UNIQUE,               -- SHA-256 do desafio (o desafio não é guardado)
  finalidade   text        NOT NULL,                      -- entrar ou senha
  usuario_id   bigint      NOT NULL,                      -- a pessoa
  codigo_hash  text        NOT NULL,                      -- bcrypt do código (o código não é guardado)
  criado_em    timestamptz NOT NULL DEFAULT now(),        -- quando foi pedido
  expira_em    timestamptz NOT NULL,                      -- criado_em + 10 minutos
  usado_em     timestamptz,                               -- usado, perdido (5 erros), cancelado ou trocado por outro
  tentativas   int         NOT NULL DEFAULT 0             -- códigos errados contra ele (máximo 5)
);
CREATE INDEX IF NOT EXISTS painel_desafios_usuario ON painel_desafios (usuario_id, criado_em);

-- Sessões do painel: 8 horas no máximo, 2 horas sem uso.
CREATE TABLE IF NOT EXISTS painel_sessoes (
  id            bigserial   PRIMARY KEY,                  -- número da sessão
  token_hash    text        NOT NULL UNIQUE,              -- SHA-256 da sessão (a sessão não é guardada)
  usuario_id    bigint      NOT NULL,                     -- a pessoa
  cliente_id    text        NOT NULL,                     -- a clínica
  criada_em     timestamptz NOT NULL DEFAULT now(),       -- entrada
  ultimo_uso_em timestamptz NOT NULL DEFAULT now(),       -- último pedido aceito
  expira_em     timestamptz NOT NULL,                     -- criada_em + 8 horas
  encerrada_em  timestamptz,                              -- saiu, senha trocada, acessos encerrados pela Central ou expirou
  motivo_fim    text        NOT NULL DEFAULT '',          -- sair, senha_nova, central, expirou
  como          text        NOT NULL DEFAULT '',          -- codigo (senha + código), senha_nova ou lembranca
  aparelho_id   bigint,                                   -- lembrança que abriu a sessão
  ip            text        NOT NULL DEFAULT '',          -- IP da entrada
  navegador     text        NOT NULL DEFAULT ''           -- aparelho e navegador, resumido
);
CREATE INDEX IF NOT EXISTS painel_sessoes_usuario ON painel_sessoes (usuario_id) WHERE encerrada_em IS NULL;

-- "Lembrar este aparelho": só o resumo da lembrança atual e o da anterior (folga de 24 horas).
CREATE TABLE IF NOT EXISTS painel_aparelhos (
  id              bigserial   PRIMARY KEY,                -- número
  usuario_id      bigint      NOT NULL,                   -- a pessoa
  atual_hash      text        NOT NULL UNIQUE,            -- SHA-256 da lembrança atual
  atual_pendente  text,                                   -- a lembrança atual, só até ela ser usada (para a folga devolver a mesma)
  anterior_hash   text,                                   -- SHA-256 da lembrança anterior
  anterior_ate    timestamptz,                            -- até quando a anterior vale (folga de 24 horas)
  tipo_aparelho   text        NOT NULL DEFAULT '',        -- iPad, iPhone, Mac… (a folga só vale do mesmo tipo)
  nome            text        NOT NULL DEFAULT '',        -- aparelho e navegador ao lembrar
  criado_em       timestamptz NOT NULL DEFAULT now(),     -- quando foi lembrado (depois de senha + código)
  vence_em        timestamptz NOT NULL,                   -- criado_em + 90 dias
  ultimo_uso_em   timestamptz NOT NULL DEFAULT now(),     -- 30 dias sem uso = vencido
  ultimo_ip       text        NOT NULL DEFAULT '',        -- IP do último uso (aviso de IP novo)
  desativado_em   timestamptz,                            -- esquecido, cópia, senha trocada ou acessos encerrados
  motivo_fim      text        NOT NULL DEFAULT ''         -- sair, copia, senha_nova, central, vencido
);
CREATE INDEX IF NOT EXISTS painel_aparelhos_anterior ON painel_aparelhos (anterior_hash) WHERE anterior_hash IS NOT NULL;

-- Registro do painel (12 meses): entradas, erradas, bloqueios, códigos, senhas, lembranças. Nunca senha, código ou lembrança.
CREATE TABLE IF NOT EXISTS painel_registro (
  id          bigserial   PRIMARY KEY,                    -- número
  quando      timestamptz NOT NULL DEFAULT now(),         -- quando
  evento      text        NOT NULL,                       -- ex.: entrada, entrada_errada, bloqueio, codigo_pedido, senha_criada
  detalhe     jsonb       NOT NULL DEFAULT '{}',          -- o quê (sem segredo)
  usuario_id  bigint,                                     -- a pessoa (vazio = antes de saber quem é)
  cliente_id  text        NOT NULL DEFAULT '',            -- a clínica
  ip          text        NOT NULL DEFAULT '',            -- IP
  navegador   text        NOT NULL DEFAULT ''             -- aparelho e navegador, resumido
);
CREATE INDEX IF NOT EXISTS painel_registro_ip ON painel_registro (ip, quando);
CREATE INDEX IF NOT EXISTS painel_registro_usuario ON painel_registro (usuario_id, evento, quando);

-- ============================================================ 2) apoio

CREATE OR REPLACE FUNCTION rx_painel_registrar(p_evento text, p_detalhe jsonb, p_usuario bigint, p_cliente text, p_ip text, p_nav text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO painel_registro (evento, detalhe, usuario_id, cliente_id, ip, navegador)
  VALUES (p_evento, COALESCE(p_detalhe, '{}'), p_usuario, COALESCE(p_cliente, ''), left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 80));
$$;

-- Limpeza do painel (todo dia, workflow 03, e a cada pedido de código): registro 12 meses; desafios 1 dia depois de
-- vencer; sessões e lembranças 30 dias depois do fim; as pessoas (e-mail e senha) de clínica que não existe mais ou com
-- os dados apagados (25 e 31), com os desafios, sessões e lembranças delas.
CREATE OR REPLACE FUNCTION rx_painel_limpar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM painel_usuarios u WHERE NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = u.cliente_id AND btrim(c.status) <> 'Dados apagados');
  DELETE FROM painel_desafios z WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = z.usuario_id);
  DELETE FROM painel_sessoes s WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = s.usuario_id);
  DELETE FROM painel_aparelhos a WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = a.usuario_id);
  DELETE FROM painel_registro WHERE quando < now() - interval '12 months';
  DELETE FROM painel_desafios WHERE expira_em < now() - interval '1 day';
  DELETE FROM painel_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '2 hours')) < now() - interval '30 days';
  DELETE FROM painel_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
$$;

-- Bloqueio por IP: 5 erradas em 15 minutos bloqueiam o IP por 15 minutos (NULL = livre).
CREATE OR REPLACE FUNCTION rx_painel_bloqueado_ate(p_ip text) RETURNS timestamptz LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN count(*) >= 5 THEN max(quando) + interval '15 minutes' END
    FROM painel_registro WHERE evento = 'entrada_errada' AND ip = left(COALESCE(p_ip, ''), 80) AND quando > now() - interval '15 minutes';
$$;
CREATE OR REPLACE FUNCTION rx_painel_resposta_bloqueio(p_ip text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_painel_bloqueado_ate(p_ip) IS NOT NULL THEN jsonb_build_object('resposta', jsonb_build_object('ok', false,
    'mensagem', 'Muitas tentativas erradas. Tente de novo às ' || to_char(rx_painel_bloqueado_ate(p_ip) AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') || '.')) END;
$$;
CREATE OR REPLACE FUNCTION rx_painel_errou(p_motivo text, p_usuario bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_antes timestamptz := rx_painel_bloqueado_ate(p_ip);
BEGIN
  PERFORM rx_painel_registrar('entrada_errada', jsonb_build_object('motivo', p_motivo), p_usuario, NULL, p_ip, p_nav);
  IF v_antes IS NULL AND rx_painel_bloqueado_ate(p_ip) IS NOT NULL THEN
    PERFORM rx_painel_registrar('bloqueio', jsonb_build_object('ate', rx_painel_bloqueado_ate(p_ip)), p_usuario, NULL, p_ip, p_nav);
  END IF;
  RETURN COALESCE(rx_painel_resposta_bloqueio(p_ip), jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'E-mail, senha ou código não conferem.')));
END $$;

-- 10 senhas erradas na conta em 1 hora: o aparelho lembrado também passa a pedir o código.
CREATE OR REPLACE FUNCTION rx_painel_conta_presa(p_usuario bigint) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT count(*) >= 10 FROM painel_registro WHERE usuario_id = p_usuario AND evento = 'entrada_errada' AND detalhe->>'motivo' = 'senha' AND quando > now() - interval '1 hour';
$$;

CREATE OR REPLACE FUNCTION rx_painel_mascarar(p_email text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN position('@' IN COALESCE(p_email, '')) > 1 THEN left(p_email, 1) || '•••' || substr(p_email, position('@' IN p_email)) ELSE '•••' END;
$$;

-- E-mail que o workflow 29 manda pelo Resend (o destino é sempre o do banco).
CREATE OR REPLACE FUNCTION rx_painel_email(p_para text, p_assunto text, p_corpo text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN lower(btrim(COALESCE(p_para, ''))) ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' THEN jsonb_build_object('para', lower(btrim(p_para)), 'assunto', p_assunto,
    'html', '<div style="font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif;max-width:560px;margin:0 auto;color:#334155;line-height:1.6">' || p_corpo
      || '<p style="font-size:12px;color:#94a3b8;margin-top:32px;border-top:1px solid #e2e8f0;padding-top:16px">RXSync Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78</p></div>') END;
$$;

-- Nome da clínica para os e-mails.
CREATE OR REPLACE FUNCTION rx_painel_nome(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT rx_central_nome(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), 'sua clínica');
$$;

-- O dono da clínica no painel: a pessoa com o e-mail do cadastro (cria na primeira vez). Recusa (NULL + motivo) quando o
-- e-mail do cadastro é inválido ou aparece em outra clínica (no cadastro ou como pessoa de outra clínica).
CREATE OR REPLACE FUNCTION rx_painel_dono(p_cliente text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; u painel_usuarios; v_email text;
BEGIN
  SELECT * INTO u FROM painel_usuarios WHERE cliente_id = p_cliente AND papel = 'dono' AND desativado_em IS NULL ORDER BY id LIMIT 1;
  IF FOUND THEN RETURN jsonb_build_object('usuario_id', u.id, 'email', u.email); END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  v_email := lower(btrim(COALESCE(c.email, '')));
  IF v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' THEN
    RETURN jsonb_build_object('motivo', 'O e-mail do cadastro não é válido. Fale com a RXSync para corrigir.');
  END IF;
  IF EXISTS (SELECT 1 FROM cadastro x WHERE lower(btrim(x.email)) = v_email AND x.cliente_id <> p_cliente AND btrim(x.status) <> 'Dados apagados')
     OR EXISTS (SELECT 1 FROM painel_usuarios p WHERE p.email = v_email AND p.cliente_id <> p_cliente) THEN
    RETURN jsonb_build_object('motivo', 'Este e-mail está no cadastro de mais de uma clínica. Fale com a RXSync para separar.');
  END IF;
  INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES (p_cliente, v_email, 'dono') RETURNING * INTO u;
  RETURN jsonb_build_object('usuario_id', u.id, 'email', u.email, 'novo', true);
END $$;

-- Painel aberto para a clínica? (o painel nasce no go-live, com o token, e fecha quando o 25 ou o 31 apagam o token).
CREATE OR REPLACE FUNCTION rx_painel_aberto(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(token_autoedicao) <> '');
$$;

-- Código novo (o anterior da mesma finalidade e pessoa cai). Devolve {desafio, codigo} em claro (o código só vai no e-mail).
CREATE OR REPLACE FUNCTION rx_painel_novo_codigo(p_usuario bigint, p_finalidade text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_desafio text := rx_central_sorteio(24); v_cod text := lpad(((('x' || rx_central_sorteio(4))::bit(32)::bigint) % 1000000)::text, 6, '0');
BEGIN
  UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = p_usuario AND finalidade = p_finalidade AND usado_em IS NULL;
  INSERT INTO painel_desafios (hash, finalidade, usuario_id, codigo_hash, expira_em)
  VALUES (rx_central_sha(v_desafio), p_finalidade, p_usuario, crypt(v_cod, gen_salt('bf', 8)), now() + interval '10 minutes');
  PERFORM rx_painel_registrar('codigo_pedido', jsonb_build_object('finalidade', p_finalidade), p_usuario, NULL, p_ip, p_nav);
  RETURN jsonb_build_object('desafio', v_desafio, 'codigo', v_cod);
END $$;

-- Limites de código: 1 por minuto, 3 por hora e 10 por dia por pessoa; 10 por hora por IP. Mensagem de recusa ou NULL.
CREATE OR REPLACE FUNCTION rx_painel_codigo_limite(p_usuario bigint, p_ip text) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE n_min int; n_hora int; n_dia int; n_ip int;
BEGIN
  SELECT count(*) FILTER (WHERE quando > now() - interval '1 minute'), count(*) FILTER (WHERE quando > now() - interval '1 hour'), count(*)
    INTO n_min, n_hora, n_dia FROM painel_registro WHERE evento = 'codigo_pedido' AND usuario_id = p_usuario AND quando > now() - interval '1 day';
  SELECT count(*) INTO n_ip FROM painel_registro WHERE evento = 'codigo_pedido' AND ip = left(COALESCE(p_ip, ''), 80) AND quando > now() - interval '1 hour';
  IF n_min >= 1 THEN RETURN 'Espere 1 minuto para pedir outro código.'; END IF;
  IF n_hora >= 3 OR n_ip >= 10 THEN RETURN 'Já foram pedidos muitos códigos nesta hora. Espere um pouco.'; END IF;
  IF n_dia >= 10 THEN RETURN 'Já foram pedidos 10 códigos hoje. Tente amanhã.'; END IF;
  RETURN NULL;
END $$;

-- Confere desafio + código. Devolve {usuario_id} se conferiu (e gasta o código) ou {resposta} de recusa.
CREATE OR REPLACE FUNCTION rx_painel_codigo_conferir(p_finalidade text, p_desafio text, p_codigo text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE dz painel_desafios; r jsonb; v_cod text := regexp_replace(COALESCE(p_codigo, ''), '\D', '', 'g');
BEGIN
  r := rx_painel_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  SELECT * INTO dz FROM painel_desafios WHERE hash = rx_central_sha(COALESCE(p_desafio, '')) AND finalidade = p_finalidade FOR UPDATE;
  IF NOT FOUND OR dz.usado_em IS NOT NULL OR dz.expira_em <= now() THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true, 'mensagem', 'Este código venceu ou já foi usado. Peça outro.'));
  END IF;
  IF v_cod !~ '^\d{6}$' OR crypt(v_cod, dz.codigo_hash) <> dz.codigo_hash THEN
    UPDATE painel_desafios SET tentativas = tentativas + 1, usado_em = CASE WHEN tentativas + 1 >= 5 THEN now() END WHERE id = dz.id;
    r := rx_painel_errou('codigo', dz.usuario_id, p_ip, p_nav);
    IF dz.tentativas + 1 >= 5 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true, 'mensagem', 'Código errado 5 vezes. Peça um código novo.'));
    END IF;
    RETURN r;
  END IF;
  UPDATE painel_desafios SET usado_em = now() WHERE id = dz.id;
  RETURN jsonb_build_object('usuario_id', dz.usuario_id);
END $$;

-- Abre uma sessão (só aqui ela existe em claro).
CREATE OR REPLACE FUNCTION rx_painel_abrir_sessao(p_usuario bigint, p_como text, p_aparelho bigint, p_ip text, p_nav text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_token text := rx_central_sorteio(32); u painel_usuarios;
BEGIN
  SELECT * INTO u FROM painel_usuarios WHERE id = p_usuario;
  INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como, aparelho_id, ip, navegador)
  VALUES (rx_central_sha(v_token), u.id, u.cliente_id, now() + interval '8 hours', p_como, p_aparelho, left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 80));
  PERFORM rx_painel_registrar('entrada', jsonb_build_object('como', p_como), u.id, u.cliente_id, p_ip, p_nav);
  RETURN v_token;
END $$;

-- Lembrança nova do aparelho (90 dias; 30 sem uso). Devolve a lembrança em claro (só a página guarda).
CREATE OR REPLACE FUNCTION rx_painel_lembrar(p_usuario bigint, p_ip text, p_nav text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := rx_central_sorteio(32);
BEGIN
  INSERT INTO painel_aparelhos (usuario_id, atual_hash, atual_pendente, tipo_aparelho, nome, vence_em, ultimo_ip)
  VALUES (p_usuario, rx_central_sha(v), v, split_part(COALESCE(p_nav, ''), ' · ', 1), left(COALESCE(p_nav, ''), 80), now() + interval '90 days', left(COALESCE(p_ip, ''), 80));
  PERFORM rx_painel_registrar('aparelho_lembrado', '{}', p_usuario, NULL, p_ip, p_nav);
  RETURN v;
END $$;

-- Sessão → clínica (confere prazo, pessoa ativa e painel aberto; anota o uso). NULL = não vale.
CREATE OR REPLACE FUNCTION rx_painel_sessao_cliente(p_sessao text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE s painel_sessoes;
BEGIN
  IF COALESCE(p_sessao, '') !~ '^[0-9a-f]{64}$' THEN RETURN NULL; END IF;
  SELECT * INTO s FROM painel_sessoes WHERE token_hash = rx_central_sha(p_sessao);
  IF NOT FOUND OR s.encerrada_em IS NOT NULL THEN RETURN NULL; END IF;
  IF now() > s.expira_em OR now() > s.ultimo_uso_em + interval '2 hours'
     OR NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE id = s.usuario_id AND desativado_em IS NULL) OR NOT rx_painel_aberto(s.cliente_id) THEN
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'expirou' WHERE id = s.id;
    RETURN NULL;
  END IF;
  UPDATE painel_sessoes SET ultimo_uso_em = now() WHERE id = s.id;
  RETURN s.cliente_id;
END $$;

-- O token interno da clínica para os workflows do painel: o da sessão (cabeçalho x-rxsync-painel) ou o do link antigo,
-- enquanto ele valer (até a clínica criar a senha, que troca o token). NULL = nenhum dos dois vale.
CREATE OR REPLACE FUNCTION rx_painel_token(p_sessao text, p_token text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_cli text := rx_painel_sessao_cliente(p_sessao); v text;
BEGIN
  IF v_cli IS NOT NULL THEN
    SELECT btrim(token_autoedicao) INTO v FROM cadastro WHERE cliente_id = v_cli AND btrim(token_autoedicao) <> '' ORDER BY row_number LIMIT 1;
    RETURN v;
  END IF;
  IF COALESCE(btrim(p_token), '') !~ '^[A-Za-z0-9]{28}$' THEN RETURN NULL; END IF;
  SELECT btrim(token_autoedicao) INTO v FROM cadastro WHERE btrim(token_autoedicao) = btrim(p_token) ORDER BY row_number LIMIT 1;
  RETURN v;
END $$;

-- ============================================================ 3) workflow 29: ações que mandam um código por e-mail

-- entrar (e-mail + senha), senha_pedir (criar ou trocar a senha pelo e-mail) e senha_pedir_link (criar a senha pela faixa
-- do link antigo: o código vai para o e-mail do cadastro). Devolve {resposta} quando já dá para responder, ou
-- {desafio, email_codigo: {para, assunto, html}} para o 29 mandar o e-mail e depois chamar rx_painel_envio.
CREATE OR REPLACE FUNCTION rx_painel_preparar(p_acao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); u painel_usuarios; r jsonb; c jsonb; v_msg text; v_email text := lower(btrim(COALESCE(d->>'email', '')));
        v_cli text; dono jsonb; v_nome text; n int := 0;
BEGIN
  PERFORM rx_painel_limpar();
  r := rx_painel_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  IF p_acao = 'entrar' THEN
    SELECT * INTO u FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
    IF NOT FOUND OR u.senha_hash IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN RETURN rx_painel_errou('email', u.id, p_ip, p_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), u.senha_hash) <> u.senha_hash THEN RETURN rx_painel_errou('senha', u.id, p_ip, p_nav); END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'entrar', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'mensagem', 'Mandamos um código de 6 dígitos para ' || rx_painel_mascarar(u.email) || '. Ele vale 10 minutos.',
      'email_codigo', rx_painel_email(u.email, 'Código para entrar no painel — ' || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código para entrar no painel: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Ele vale 10 minutos e só serve uma vez. Pedido de ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho')) || '.</p>'
        || '<p>Se não foi você, alguém sabe a sua senha: troque-a em "Esqueci a senha" no painel.</p>'));
  END IF;
  IF p_acao IN ('senha_pedir', 'senha_pedir_link') THEN
    IF p_acao = 'senha_pedir_link' THEN
      SELECT cliente_id INTO v_cli FROM cadastro WHERE btrim(token_autoedicao) = btrim(COALESCE(d->>'token', '')) AND btrim(COALESCE(d->>'token', '')) ~ '^[A-Za-z0-9]{28}$' ORDER BY row_number LIMIT 1;
      IF v_cli IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale mais. Entre com o e-mail e a senha, ou toque em "Esqueci a senha".')); END IF;
    ELSE
      SELECT cliente_id INTO v_cli FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
      IF v_cli IS NULL THEN
        SELECT min(cliente_id), count(*) INTO v_cli, n FROM (SELECT DISTINCT cliente_id FROM cadastro WHERE lower(btrim(email)) = v_email AND v_email <> '' AND btrim(token_autoedicao) <> '') x;
        IF n > 1 THEN
          RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail está no cadastro de mais de uma clínica. Fale com a RXSync para separar.'));
        END IF;
      END IF;
    END IF;
    IF v_cli IS NOT NULL THEN
      dono := rx_painel_dono(v_cli);
      IF dono ? 'motivo' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', dono->>'motivo')); END IF;
      SELECT * INTO u FROM painel_usuarios WHERE id = (dono->>'usuario_id')::bigint;
      -- Pelo e-mail digitado, só o e-mail da própria pessoa recebe o código.
      IF p_acao = 'senha_pedir' AND u.email <> v_email THEN u := NULL; END IF;
    END IF;
    IF u.id IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN
      -- Responde igual ao e-mail certo (com um desafio que não vale nada) e conta como tentativa errada.
      r := rx_painel_errou('email', NULL, p_ip, p_nav);
      IF rx_painel_bloqueado_ate(p_ip) IS NOT NULL THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.'));
    END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'senha', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'primeira', u.senha_hash IS NULL,
      'mensagem', CASE WHEN p_acao = 'senha_pedir_link' THEN 'Mandamos um código de 6 dígitos para o e-mail do cadastro (' || rx_painel_mascarar(u.email) || '). Ele vale 10 minutos.'
                       ELSE 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.' END,
      'email_codigo', rx_painel_email(u.email, CASE WHEN u.senha_hash IS NULL THEN 'Código para criar a senha do painel — ' ELSE 'Código para trocar a senha do painel — ' END || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Use-o no painel para ' || CASE WHEN u.senha_hash IS NULL THEN 'criar' ELSE 'trocar' END || ' a senha. Ele vale 10 minutos e só serve uma vez.</p>'
        || '<p>Se não foi você, ignore: sem o código, a senha não muda.</p>'));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- Depois do e-mail do código: p_ok = o Resend aceitou. Se falhou, o código é cancelado e a página recebe uma mensagem.
CREATE OR REPLACE FUNCTION rx_painel_envio(p_desafio text, p_ok boolean, p_mensagem text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE dz painel_desafios;
BEGIN
  SELECT * INTO dz FROM painel_desafios WHERE hash = rx_central_sha(COALESCE(p_desafio, '')) AND usado_em IS NULL FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui mandar o código. Tente de novo.')); END IF;
  IF p_ok THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', p_desafio, 'mensagem', p_mensagem, 'primeira', NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE id = dz.usuario_id AND senha_hash IS NOT NULL))); END IF;
  UPDATE painel_desafios SET usado_em = now() WHERE id = dz.id;
  PERFORM rx_painel_registrar('codigo_nao_enviado', '{}', dz.usuario_id, NULL, '', '');
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui mandar o código por e-mail. Tente de novo em instantes.'));
END $$;

-- ============================================================ 4) workflow 29: o resto (código digitado, senha nova, aparelho lembrado, sair)

-- Devolve {resposta, email_aviso?, telegram?} (telegram: a primeira senha de uma clínica, para o Jean saber). d._ua (navegador inteiro, para o aceite) só o 29 põe.
CREATE OR REPLACE FUNCTION rx_painel(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); r jsonb; u painel_usuarios; ap painel_aparelhos; s painel_sessoes; v_sessao text; v_lembr text;
        v_tipo text := split_part(COALESCE(p_nav, ''), ' · ', 1); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean;
BEGIN
  IF p_acao = 'entrar_codigo' THEN
    r := rx_painel_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint;
    v_sessao := rx_painel_abrir_sessao(u.id, 'codigo', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr),
      'email_aviso', rx_painel_email(u.email, 'Novo acesso ao painel — ' || rx_painel_nome(u.cliente_id),
        '<p>Houve uma entrada no painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> com e-mail, senha e código, em ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho'))
        || ' (IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?')) || ').</p><p>Se não foi você, troque a senha em "Esqueci a senha" no painel e responda este e-mail.</p>'));

  ELSIF p_acao = 'senha_nova' THEN
    IF length(COALESCE(d->>'senha', '')) < 10 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 10 caracteres.'));
    END IF;
    -- Termos v5: aceitos na primeira senha (e por quem ainda não aceitou). Conferido antes de gastar o código.
    SELECT p.* INTO u FROM painel_desafios z JOIN painel_usuarios p ON p.id = z.usuario_id WHERE z.hash = rx_central_sha(COALESCE(d->>'desafio', '')) AND z.finalidade = 'senha';
    IF u.id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao = '2026-10-v5')
       AND (COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR COALESCE(d->>'versao_termos', '') <> '2026-10-v5') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'termos', true, 'mensagem', 'Para criar a senha, marque que leu e aceita os Termos de Uso (versão 2026-10-v5).'));
    END IF;
    r := rx_painel_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint FOR UPDATE;
    v_primeira := u.senha_hash IS NULL;
    UPDATE painel_usuarios SET senha_hash = crypt(d->>'senha', gen_salt('bf', 10)), senha_em = now() WHERE id = u.id;
    IF NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao = '2026-10-v5') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (u.cliente_id, 'termos', '2026-10-v5', 'painel_senha', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
    END IF;
    -- A senha nova encerra as outras sessões e lembranças da pessoa; a primeira senha troca o token do painel (o link
    -- antigo para na hora; os workflows 10, 13 e 26 leem o token novo do banco).
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND encerrada_em IS NULL;
    UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND desativado_em IS NULL;
    IF v_primeira THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', u.cliente_id, 'token_autoedicao', rx_token_28()));
    END IF;
    PERFORM rx_painel_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', u.id, u.cliente_id, v_ip, p_nav);
    v_sessao := rx_painel_abrir_sessao(u.id, 'senha_nova', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'primeira', v_primeira),
      'email_aviso', rx_painel_email(u.email, CASE WHEN v_primeira THEN 'Senha do painel criada — ' ELSE 'Senha do painel trocada — ' END || rx_painel_nome(u.cliente_id),
        '<p>A senha do painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> foi ' || CASE WHEN v_primeira THEN 'criada' ELSE 'trocada' END
        || '. A partir de agora, entre em <a href="https://rxsync.com.br/autoedicao.html">rxsync.com.br/autoedicao.html</a> com este e-mail e a senha'
        || CASE WHEN v_primeira THEN '; o link antigo do painel deixou de funcionar' ELSE '; os outros aparelhos saíram do painel' END || '.</p>'
        || '<p>Se não foi você, responda este e-mail.</p>'),
      'telegram', CASE WHEN v_primeira THEN '🔐 Painel: ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha; o link antigo parou.' END);

  ELSIF p_acao = 'retomar' THEN
    -- Aparelho lembrado. Folga de rede: enquanto a lembrança nova nunca foi usada, a anterior vale por 24 horas, do mesmo
    -- tipo de aparelho, e devolve a MESMA nova. Fora disso, a anterior é cópia: desativa e avisa.
    r := rx_painel_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF COALESCE(d->>'lembranca', '') !~ '^[0-9a-f]{64}$' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true)); END IF;
    SELECT * INTO ap FROM painel_aparelhos WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
    IF FOUND THEN
      v_lembr := rx_central_sorteio(32);
      UPDATE painel_aparelhos SET anterior_hash = atual_hash, anterior_ate = now() + interval '24 hours', atual_hash = rx_central_sha(v_lembr), atual_pendente = v_lembr
       WHERE id = ap.id;
    ELSE
      SELECT * INTO ap FROM painel_aparelhos WHERE anterior_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
      IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre com o e-mail e a senha.')); END IF;
      IF ap.atual_pendente IS NULL OR ap.anterior_ate <= now() OR ap.tipo_aparelho <> v_tipo THEN
        UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'copia' WHERE id = ap.id;
        SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
        PERFORM rx_painel_registrar('aparelho_copia', jsonb_build_object('aparelho', ap.id), u.id, u.cliente_id, v_ip, p_nav);
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Por segurança, entre de novo com o e-mail e a senha.'),
          'email_aviso', rx_painel_email(u.email, 'Acesso bloqueado num aparelho — ' || rx_painel_nome(u.cliente_id),
            '<p>Um aparelho tentou entrar no painel com uma lembrança antiga (' || rx_html(COALESCE(NULLIF(p_nav, ''), '?')) || ', IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?'))
            || '). Por segurança, o "Lembrar este aparelho" foi desligado nele: entre de novo com o e-mail e a senha.</p><p>Se não foi você, troque a senha em "Esqueci a senha".</p>'));
      END IF;
      v_lembr := ap.atual_pendente;   -- a mesma nova (a página não recebeu a resposta anterior)
    END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
    IF u.desativado_em IS NOT NULL OR u.senha_hash IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'O painel desta conta está fechado.'));
    END IF;
    IF ap.vence_em <= now() OR ap.ultimo_uso_em <= now() - interval '30 days' OR rx_painel_conta_presa(u.id) THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'vencido' WHERE id = ap.id;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre de novo com o e-mail e a senha (o aparelho lembrado venceu).'));
    END IF;
    UPDATE painel_aparelhos SET ultimo_uso_em = now(), ultimo_ip = v_ip WHERE id = ap.id;
    v_sessao := rx_painel_abrir_sessao(u.id, 'lembranca', ap.id, v_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr));

  ELSIF p_acao = 'lembranca_usada' THEN
    -- A página guardou a lembrança nova: daí em diante a anterior não vale mais (fim da folga).
    UPDATE painel_aparelhos SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'sair' THEN
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE token_hash = rx_central_sha(COALESCE(p_sessao, '')) AND encerrada_em IS NULL RETURNING * INTO s;
    IF COALESCE((d->>'esquecer')::boolean, false) AND COALESCE(d->>'lembranca', '') <> '' THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'sair' WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL;
    END IF;
    IF s.id IS NOT NULL THEN PERFORM rx_painel_registrar('saida', '{}', s.usuario_id, s.cliente_id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'));
END $$;

-- ============================================================ 5) link de conexão novo só até o go-live (copiada do sql/040)

-- rx_conexao_pedir copiada do sql/040. Mudança (sql/042): recusa depois do go-live.

-- Sorteia um token de conexão novo (o anterior para na hora); o gatilho dá o prazo. Devolve {ok, link, ate} ou
-- {ok: false, mensagem}. Só para quem já tem link (ele nasce no fim do onboarding).
CREATE OR REPLACE FUNCTION rx_conexao_pedir(p_cliente_id text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_tok text := rx_token_28(); v_ate timestamptz;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cadastro.cliente_id = p_cliente_id ORDER BY row_number LIMIT 1;
  IF NOT FOUND OR btrim(c.token_conexao) = '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Ainda não há conexão de WhatsApp para esta conta. Fale com a RXSync.');
  END IF;
  -- sql/042: depois do go-live, a conexão é refeita dentro do painel (o link conectar.html não vale mais).
  IF btrim(c.data_golive) <> '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Para reconectar o WhatsApp, use o botão "Reconectar" aqui no painel (Conta › WhatsApp): o código aparece na própria tela.');
  END IF;
  UPDATE cadastro SET token_conexao = v_tok WHERE cadastro.cliente_id = c.cliente_id RETURNING conexao_link_ate INTO v_ate;
  RETURN jsonb_build_object('ok', true, 'link', 'https://rxsync.com.br/conectar.html?t=' || v_tok, 'ate', v_ate,
    'ate_texto', to_char(v_ate AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI'));
END $$;

-- ============================================================ 6) Central: e-mails do painel sem token (copiada do sql/040)

-- rx_central_cliente copiada do sql/040. Mudanças (marcadas "sql/042"): link_painel_reenviar manda "Entrar no painel" sem
-- token; link_painel_novo troca o token e encerra as sessões e os aparelhos lembrados do painel; link_conectar_reenviar
-- recusa depois do go-live.
CREATE OR REPLACE FUNCTION rx_central_cliente(p_acao text, p_dados jsonb, p_sessao bigint, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); c cadastro; rec jsonb; v_grupo text; v_chave text; k text; r jsonb; linha jsonb := '{}';
  antes jsonb := '{}'; depois jsonb := '{}'; v_id bigint; v_txt text; v_num numeric; v_dia date; v_ped bigint; rg central_registro;
  v_nome text; v_teste boolean; cob jsonb; v_plano text; v_valor text; lib recursos_liberados; v_motivo text := btrim(COALESCE(d ->> 'motivo', ''));
  v_combinado text := btrim(COALESCE(d ->> 'combinado', '')); hoje date := rx_central_hoje(); v_email jsonb; v_tg text;
  agora_txt text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
  v_ate_txt text;   -- sql/040: até quando o link de conexão novo vale
  COBRANCA text[] := ARRAY['plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                           'pagamento_receber_dinheiro', 'teste_estender', 'asaas_foto_atualizar'];
BEGIN
  -- ---------- tela de dados sensíveis (só leitura)
  IF p_acao = 'cliente_sensivel' THEN
    IF rx_central_cfg('tela_cliente_sensivel') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_cliente_sensivel', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
    PERFORM rx_central_registrar('viu_dados_sensiveis', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', rx_central_ficha_sensivel(c)));
  END IF;

  -- ---------- desfazer (só os eventos desta função)
  IF p_acao = 'desfazer' THEN
    IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;
    SELECT * INTO rg FROM central_registro WHERE id = NULLIF(d ->> 'registro_id', '')::bigint FOR UPDATE;
    IF NOT FOUND OR rg.desfeito_em IS NOT NULL OR NOT rg.evento = ANY (rx_central_desfaziveis()) THEN RAISE EXCEPTION 'Nada para desfazer.'; END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = rg.detalhe ->> 'cliente_id' ORDER BY row_number LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
    IF rg.evento = 'recurso_liberado' THEN
      UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = 'desfeito pela Central'
       WHERE id = (rg.detalhe ->> 'liberacao_id')::bigint AND revogado_em IS NULL;
    ELSE
      -- Só desfaz se ninguém mudou esses campos depois (senão, desfaça primeiro a edição mais nova).
      FOR k IN SELECT jsonb_object_keys(rg.detalhe -> 'depois') LOOP
        IF COALESCE(to_jsonb(c) ->> k, '') <> COALESCE(rg.detalhe #>> ARRAY['depois', k], '') THEN
          RAISE EXCEPTION 'O campo "%" mudou de novo depois desta edição. Desfaça primeiro a edição mais nova.', k;
        END IF;
      END LOOP;
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', (rg.detalhe -> 'antes') || jsonb_build_object('cliente_id', c.cliente_id, 'atualizado_em', agora_txt));
    END IF;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    v_id := rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento, 'cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '↩️ Central RXSync: edição desfeita (' || rg.evento || ', ' || rx_central_nome(c) || ', ' || c.cliente_id || ').');
  END IF;

  -- ---------- a partir daqui: toda ação muda algo
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;

  -- Recurso: revogar pelo número da liberação
  IF p_acao = 'recurso_revogar' THEN
    IF rx_central_cfg('liberar_recursos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'liberar_recursos', 'mensagem', 'Edição desligada.'));
    END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = left(v_motivo, 300)
     WHERE id = NULLIF(d ->> 'id', '')::bigint AND revogado_em IS NULL RETURNING * INTO lib;
    IF lib.id IS NULL THEN RAISE EXCEPTION 'Liberação não encontrada ou já revogada.'; END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = lib.cliente_id ORDER BY row_number LIMIT 1;
    v_id := rx_central_registrar('recurso_revogado', jsonb_build_object('cliente_id', lib.cliente_id, 'recurso', lib.recurso, 'liberacao_id', lib.id, 'motivo', v_motivo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '🔓 Central RXSync: liberação de "' || lib.recurso || '" revogada para ' || rx_central_nome(c) || ' (' || lib.cliente_id || ').');
  END IF;

  -- Chave da API (Enterprise): limites por minuto e por dia
  IF p_acao = 'chave_api_limites' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'editar_chaves_api', 'mensagem', 'Edição desligada.'));
    END IF;
    IF COALESCE(d ->> 'limite_minuto', '') !~ '^\d{1,3}$' OR (d ->> 'limite_minuto')::int NOT BETWEEN 1 AND 600
       OR COALESCE(d ->> 'limite_dia', '') !~ '^\d{1,6}$' OR (d ->> 'limite_dia')::int NOT BETWEEN 1 AND 100000 THEN
      RAISE EXCEPTION 'Limites: por minuto de 1 a 600, por dia de 1 a 100.000.';
    END IF;
    SELECT jsonb_build_object('cliente_id', cliente_id, 'prefixo', prefixo, 'antes', jsonb_build_object('limite_minuto', limite_minuto, 'limite_dia', limite_dia))
      INTO r FROM api_chaves WHERE id = NULLIF(d ->> 'id', '')::bigint AND revogada_em IS NULL;
    IF r IS NULL THEN RAISE EXCEPTION 'Chave não encontrada ou revogada.'; END IF;
    UPDATE api_chaves SET limite_minuto = (d ->> 'limite_minuto')::int, limite_dia = (d ->> 'limite_dia')::int WHERE id = (d ->> 'id')::bigint;
    v_id := rx_central_registrar('chave_api_limites', r || jsonb_build_object('depois', jsonb_build_object('limite_minuto', (d ->> 'limite_minuto')::int, 'limite_dia', (d ->> 'limite_dia')::int)), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '🔑 Central RXSync: limites da chave ' || (r ->> 'prefixo') || '… mudaram (' || (r ->> 'cliente_id') || ').');
  END IF;

  -- Clínica de teste da cobrança (sandbox)
  -- Clínica de teste da cobrança: nela, plano e cobrança mudam mesmo com as chaves desligadas. Por isso pede CONFIRMAR
  -- e o nome da clínica digitado, e só aceita clínica NOVA de teste: nunca uma que já pagou ou que é cliente de verdade
  -- (Ativo, Pago ou Suspenso com modalidade contratado). Limpar (cliente_id vazio) pede só CONFIRMAR.
  IF p_acao = 'cobranca_teste_definir' THEN
    IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;
    IF COALESCE(d ->> 'cliente_id', '') <> '' THEN
      SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
      IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
      IF btrim(c.interna) = 'SIM' THEN RAISE EXCEPTION 'A clínica interna não tem cobrança (DEC-020): use uma clínica de teste criada pelo contratar.html.'; END IF;
      IF btrim(c.status) = 'Dados apagados' THEN RAISE EXCEPTION 'Os dados desta clínica já foram apagados.'; END IF;
      v_nome := rx_central_nome(c);
      IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
        RAISE EXCEPTION 'Digite o nome da clínica (%) para confirmar.', v_nome;
      END IF;
      IF btrim(COALESCE(c.asaas_ultimo_pagamento, '')) <> '' THEN
        RAISE EXCEPTION 'Esta clínica já teve pagamento confirmado: não pode ser a clínica de teste da cobrança. Crie uma clínica nova pelo contratar.html.';
      END IF;
      IF lower(btrim(c.status)) IN ('ativo', 'pago', 'suspenso') AND lower(btrim(c.modalidade)) = 'contratado' THEN
        RAISE EXCEPTION 'Esta clínica é cliente de verdade (% e contratado): não pode ser a clínica de teste da cobrança. Crie uma clínica nova pelo contratar.html.', btrim(c.status);
      END IF;
    END IF;
    v_txt := rx_central_cfg('cobranca_teste_cliente');
    UPDATE central_config SET valor = COALESCE(d ->> 'cliente_id', ''), atualizado_em = now() WHERE chave = 'cobranca_teste_cliente';
    v_id := rx_central_registrar('cobranca_teste_cliente', jsonb_build_object('cliente_id', COALESCE(d ->> 'cliente_id', ''), 'antes', v_txt), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '🧪 Central RXSync: clínica de teste da cobrança ' || CASE WHEN COALESCE(d ->> 'cliente_id', '') = '' THEN 'desligada.'
        ELSE 'agora é ' || (d ->> 'cliente_id') || ' (' || v_nome || '). Plano e cobrança dela mudam mesmo com as chaves desligadas.' END);
  END IF;

  -- ---------- ações sobre uma clínica
  SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
  IF btrim(c.status) = 'Dados apagados' THEN RAISE EXCEPTION 'Os dados desta clínica já foram apagados.'; END IF;
  rec := rx_recursos(c); v_nome := rx_central_nome(c);
  v_teste := rx_central_cfg('cobranca_teste_cliente') = c.cliente_id;

  -- Chave de cada ação (as de plano e cobrança também valem para a clínica de teste da cobrança).
  v_chave := CASE
    WHEN p_acao = 'cliente_editar_empresa' THEN 'editar_empresa' WHEN p_acao = 'cliente_editar_assistente' THEN 'editar_assistente'
    WHEN p_acao = 'cliente_editar_configuracoes' THEN 'editar_configuracoes' WHEN p_acao = 'cliente_editar_recursos' THEN 'editar_recursos'
    WHEN p_acao IN ('editar_limites', 'franquia_aviso_registrar') THEN 'editar_limites'
    WHEN p_acao = 'recurso_liberar' THEN 'liberar_recursos'
    WHEN p_acao = 'plano_trocar' THEN 'editar_plano' WHEN p_acao = 'preco_especial' THEN 'editar_preco'
    WHEN p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar', 'pagamento_receber_dinheiro') THEN 'editar_cobranca'
    WHEN p_acao = 'asaas_foto_atualizar' THEN 'tela_cliente_asaas'
    WHEN p_acao = 'teste_estender' THEN 'editar_teste'
    WHEN p_acao IN ('situacao_suspender', 'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer') THEN 'editar_situacao'
    WHEN p_acao IN ('link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar') THEN 'editar_links' END;
  IF v_chave IS NULL THEN RAISE EXCEPTION 'Ação inválida.'; END IF;
  IF rx_central_cfg(v_chave) <> 'SIM' AND NOT (v_teste AND (p_acao = ANY (COBRANCA) OR v_chave = 'editar_situacao')) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_chave, 'mensagem', 'Edição desligada.'));
  END IF;
  IF p_acao = ANY (COBRANCA) AND btrim(c.interna) = 'SIM' THEN RAISE EXCEPTION 'A clínica interna não tem cobrança (DEC-020).'; END IF;

  -- ---------- edições do cadastro por grupo
  IF p_acao IN ('cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes', 'cliente_editar_recursos', 'editar_limites') THEN
    v_grupo := CASE p_acao WHEN 'cliente_editar_empresa' THEN 'empresa' WHEN 'cliente_editar_assistente' THEN 'assistente'
      WHEN 'cliente_editar_configuracoes' THEN 'configuracoes' WHEN 'cliente_editar_recursos' THEN 'recursos' ELSE 'limites' END;
    IF jsonb_typeof(d -> 'campos') IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Nada para salvar.'; END IF;
    FOR k IN SELECT jsonb_object_keys(d -> 'campos') LOOP
      IF NOT k = ANY (rx_central_campos(v_grupo)) THEN RAISE EXCEPTION 'O campo "%" não é editável aqui.', k; END IF;
      r := rx_central_validar(k, d -> 'campos' ->> k, c, rec);
      IF NOT (r ->> 'ok')::boolean THEN RAISE EXCEPTION '%', r ->> 'mensagem'; END IF;
      IF (r ->> 'valor') IS DISTINCT FROM COALESCE(to_jsonb(c) ->> k, '') THEN
        linha := linha || jsonb_build_object(k, r ->> 'valor');
        antes := antes || jsonb_build_object(k, COALESCE(to_jsonb(c) ->> k, ''));
        depois := depois || jsonb_build_object(k, r ->> 'valor');
      END IF;
    END LOOP;
    IF linha = '{}' THEN RAISE EXCEPTION 'Nada mudou.'; END IF;
    -- "Limitar franquia" só nas condições da cláusula 11.4.
    IF linha ->> 'limitar_franquia' = 'SIM' THEN
      v_txt := rx_central_pode_limitar(c);
      IF v_txt IS NOT NULL THEN RAISE EXCEPTION '%', v_txt; END IF;
    END IF;
    IF v_grupo = 'empresa' THEN
      -- Cópia fixa do aceite antes da primeira edição dos dados da empresa (se ainda não houver).
      INSERT INTO aceites_registro (cliente_id, razao_social, cnpj, tipo_pessoa, representante_nome, representante_cpf, email, telefone,
                                    endereco_faturamento, data_aceite, versao_termos, ip_aceite, aceite_dpa, aceite_termos, user_agent,
                                    plano, valor_mensal, valor_setup, ciclo, forma_pagamento)
      VALUES (c.cliente_id, c.razao_social, c.cnpj, c._tipo_pessoa, c.representante_nome, c.representante_cpf, c.email, c.telefone,
              c.endereco_faturamento, c.data_aceite, c.versao_termos, c.ip_aceite, c.aceite_dpa, c._aceite_termos, c._user_agent,
              c.plano, c.valor_mensal, c.valor_setup, c._ciclo, c._forma_pagamento)
      ON CONFLICT (cliente_id) DO NOTHING;
      -- No registro, CPF e CNPJ vão mascarados.
      SELECT jsonb_object_agg(e.key, rx_central_mascara(e.key, e.value #>> '{}')) INTO antes FROM jsonb_each(antes) e;
      SELECT jsonb_object_agg(e.key, rx_central_mascara(e.key, e.value #>> '{}')) INTO depois FROM jsonb_each(depois) e;
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha || jsonb_build_object('cliente_id', c.cliente_id, 'atualizado_em', agora_txt));
    -- E-mail novo também vai para o cliente no Asaas (como o painel faz).
    IF v_grupo = 'empresa' AND linha ? 'email' AND rx_asaas_id_ok(c.asaas_cliente_id) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'atualizar_email', 'POST', '/customers/' || btrim(c.asaas_cliente_id),
                                     jsonb_build_object('email', linha ->> 'email'), '{}', 'e-mail da empresa mudou na Central', p_sessao);
    END IF;
    v_id := rx_central_registrar('edicao_' || v_grupo, jsonb_build_object('cliente_id', c.cliente_id, 'campos', (SELECT jsonb_agg(x) FROM jsonb_object_keys(linha) x),
              'antes', antes, 'depois', depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', antes, 'depois', depois, 'registro_id', v_id,
        'pode_desfazer', v_grupo <> 'empresa', 'pedido_asaas', v_ped),
      'telegram', '✏️ Central RXSync: ' || v_grupo || ' de ' || v_nome || ' (' || c.cliente_id || ') mudou: '
        || (SELECT string_agg(x, ', ') FROM jsonb_object_keys(linha) x) || '.');
  END IF;

  -- ---------- aviso de limitação da franquia (cláusula 11.4): o Jean confirma que avisou a clínica
  IF p_acao = 'franquia_aviso_registrar' THEN
    v_id := rx_central_registrar('aviso_limitacao_franquia', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Aviso registrado. A limitação pode ser ligada a partir de ' || to_char(hoje + 15, 'DD/MM/YYYY') || ', se a clínica seguir acima da franquia.'),
      'telegram', '📣 Central RXSync: aviso de limitação da franquia registrado para ' || v_nome || ' (' || c.cliente_id || ').');
  END IF;

  -- ---------- liberar recurso de outro plano (DEC-063; os do Enterprise não entram)
  IF p_acao = 'recurso_liberar' THEN
    v_txt := COALESCE(d ->> 'recurso', '');
    IF NOT v_txt = ANY (rx_recursos_liberaveis()) THEN RAISE EXCEPTION 'Este recurso não pode ser liberado (os do Enterprise só com a troca de plano).'; END IF;
    IF NOT rx_plano_essencial(c.plano) THEN RAISE EXCEPTION 'O plano desta clínica já inclui esse recurso.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF COALESCE(d ->> 'ate', '') <> '' THEN
      v_dia := rx_central_dia(d ->> 'ate');
      IF v_dia IS NULL OR v_dia <= hoje THEN RAISE EXCEPTION 'A data de fim precisa ser depois de hoje.'; END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM recursos_liberados WHERE cliente_id = c.cliente_id AND recurso = v_txt AND revogado_em IS NULL AND (ate IS NULL OR ate >= hoje)) THEN
      RAISE EXCEPTION 'Esse recurso já está liberado para esta clínica.';
    END IF;
    -- Liberação vencida (com data de fim no passado) sai do caminho para a nova entrar.
    UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = 'venceu' WHERE cliente_id = c.cliente_id AND recurso = v_txt AND revogado_em IS NULL;
    INSERT INTO recursos_liberados (cliente_id, recurso, motivo, ate, sessao_id) VALUES (c.cliente_id, v_txt, left(v_motivo, 300), v_dia, p_sessao) RETURNING * INTO lib;
    v_id := rx_central_registrar('recurso_liberado', jsonb_build_object('cliente_id', c.cliente_id, 'recurso', v_txt, 'ate', v_dia, 'motivo', v_motivo, 'liberacao_id', lib.id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pode_desfazer', true, 'liberacao_id', lib.id,
        'mensagem', 'Liberado. O botão do recurso continua valendo: se estiver desligado, ligue em "Recursos".'),
      'telegram', '🔓 Central RXSync: "' || v_txt || '" liberado para ' || v_nome || ' (' || c.cliente_id || ')'
        || CASE WHEN v_dia IS NULL THEN ', sem data de fim.' ELSE ' até ' || to_char(v_dia, 'DD/MM/YYYY') || '.' END);
  END IF;

  -- ---------- plano e preço (DEC-064)
  IF p_acao IN ('plano_trocar', 'preco_especial') THEN
    IF btrim(c.status) IN ('Cancelado') THEN RAISE EXCEPTION 'Assinatura encerrada.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF p_acao = 'plano_trocar' THEN
      v_plano := CASE lower(btrim(COALESCE(d ->> 'plano', ''))) WHEN 'essencial' THEN 'Essencial' WHEN 'gestao' THEN 'Gestao' WHEN 'enterprise' THEN 'Enterprise' END;
      IF v_plano IS NULL THEN RAISE EXCEPTION 'Plano inválido (Essencial, Gestao ou Enterprise).'; END IF;
      IF v_plano = btrim(c.plano) THEN RAISE EXCEPTION 'A clínica já está nesse plano.'; END IF;
      IF v_plano = 'Enterprise' THEN
        v_num := rx_central_valor(d ->> 'valor');
        IF v_num <= 0 OR v_num > 100000 THEN RAISE EXCEPTION 'No Enterprise, informe o valor da proposta.'; END IF;
        IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica (proposta aceita).'; END IF;
        v_valor := rx_valor_txt(v_num);
      ELSE
        v_valor := rx_preco_oficial(v_plano, c._ciclo, c._forma_pagamento);
      END IF;
    ELSE
      v_plano := btrim(c.plano);
      v_num := rx_central_valor(d ->> 'valor');
      IF v_num <= 0 OR v_num > 100000 THEN RAISE EXCEPTION 'Valor inválido.'; END IF;
      IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica (obrigatório no preço especial).'; END IF;
      v_valor := rx_valor_txt(v_num);
      IF rx_central_valor(v_valor) = rx_central_valor(c.valor_mensal) THEN RAISE EXCEPTION 'O valor é o mesmo de hoje.'; END IF;
    END IF;
    antes := jsonb_build_object('plano', c.plano, 'valor_mensal', c.valor_mensal);
    depois := jsonb_build_object('plano', v_plano, 'valor_mensal', v_valor);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'plano', v_plano, 'valor_mensal', v_valor, 'atualizado_em', agora_txt));
    -- Com assinatura no Asaas: o 31 atualiza o valor (fila) e grava asaas_valor; sem: vale na primeira cobrança.
    IF rx_asaas_id_ok(c.asaas_assinatura_id) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'atualizar_valor', 'POST', '/subscriptions/' || btrim(c.asaas_assinatura_id),
                 jsonb_build_object('value', rx_central_valor(v_valor), 'updatePendingPayments', true),
                 jsonb_build_object('asaas_valor', rx_central_valor(v_valor)::text), v_motivo, p_sessao);
    END IF;
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, CASE WHEN p_acao = 'plano_trocar' THEN 'troca_plano' ELSE 'preco_especial' END,
            jsonb_build_object('antes', antes, 'depois', depois, 'pedido_asaas', v_ped), left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_id := rx_central_registrar(CASE WHEN p_acao = 'plano_trocar' THEN 'plano_trocado' ELSE 'preco_especial' END,
              jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', depois, 'pedido_asaas', v_ped), p_ip, p_nav, p_sessao);
    v_email := rx_central_email(c, 'Sua assinatura RXSync mudou',
      '<p>Conforme combinado com a nossa equipe, a assinatura de <strong>' || rx_html(v_nome) || '</strong> mudou'
      || CASE WHEN p_acao = 'plano_trocar' THEN ' para o plano <strong>' || CASE v_plano WHEN 'Gestao' THEN 'Gestão Inteligente' ELSE v_plano END || '</strong>' ELSE '' END
      || '. Novo valor: <strong>R$ ' || rx_html(v_valor) || '</strong>' || CASE WHEN v_ped IS NOT NULL THEN ', a partir da próxima cobrança em aberto' ELSE ', na primeira cobrança' END
      || '.</p><p>Este e-mail é o registro da alteração.</p>');
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', antes, 'depois', depois, 'registro_id', v_id, 'pode_desfazer', false, 'pedido_asaas', v_ped),
      'email_clinica', v_email,
      'telegram', '💳 Central RXSync: ' || CASE WHEN p_acao = 'plano_trocar' THEN 'plano' ELSE 'preço especial' END || ' de ' || v_nome || ' (' || c.cliente_id || '): '
        || btrim(c.plano) || ' R$ ' || c.valor_mensal || ' → ' || v_plano || ' R$ ' || v_valor || '.' || CASE WHEN v_ped IS NOT NULL THEN ' Asaas na fila (pedido ' || v_ped || ').' ELSE '' END);
  END IF;

  -- ---------- cobrança no Asaas (DEC-064): tudo vira pedido na fila
  IF p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar', 'pagamento_receber_dinheiro') AND length(v_motivo) < 5 THEN
    RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).';
  END IF;
  IF p_acao IN ('cobranca_vencimento', 'pagamento_receber_dinheiro') THEN
    -- A cobrança precisa estar na foto do Asaas, desta clínica, em aberto.
    SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x
     WHERE f.cliente_id = c.cliente_id AND x ->> 'id' = COALESCE(d ->> 'cobranca_id', '') LIMIT 1;
    IF cob IS NULL OR NOT rx_asaas_id_ok(cob ->> 'id') THEN RAISE EXCEPTION 'Cobrança não encontrada na foto do Asaas desta clínica. Atualize a foto.'; END IF;
    IF cob ->> 'status' NOT IN ('PENDING', 'OVERDUE') THEN RAISE EXCEPTION 'Esta cobrança não está em aberto (%).', cob ->> 'status'; END IF;
  END IF;

  IF p_acao = 'cobranca_proxima_data' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje OR v_dia > hoje + 60 THEN RAISE EXCEPTION 'Data entre amanhã e 60 dias.'; END IF;
    IF NOT rx_asaas_id_ok(c.asaas_assinatura_id) THEN RAISE EXCEPTION 'A clínica ainda não tem assinatura no Asaas.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'proxima_cobranca', 'POST', '/subscriptions/' || btrim(c.asaas_assinatura_id),
               jsonb_build_object('nextDueDate', v_dia::text), '{}', v_motivo, p_sessao);
    v_tg := 'próxima cobrança para ' || to_char(v_dia, 'DD/MM/YYYY');
  ELSIF p_acao = 'cobranca_vencimento' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje OR v_dia > hoje + 60 THEN RAISE EXCEPTION 'Data entre amanhã e 60 dias.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'mudar_vencimento', 'POST', '/payments/' || (cob ->> 'id'),
               jsonb_build_object('dueDate', v_dia::text), '{}', v_motivo, p_sessao);
    v_tg := 'vencimento da cobrança ' || (cob ->> 'id') || ' para ' || to_char(v_dia, 'DD/MM/YYYY');
  ELSIF p_acao = 'pagamento_receber_dinheiro' THEN
    v_num := COALESCE(NULLIF(rx_central_valor(d ->> 'valor'), 0), rx_central_valor(cob ->> 'valor'));
    v_dia := COALESCE(rx_central_dia(d ->> 'data'), hoje);
    IF v_dia > hoje OR v_dia < hoje - 60 THEN RAISE EXCEPTION 'Data do pagamento: hoje ou até 60 dias atrás.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'receber_dinheiro', 'POST', '/payments/' || (cob ->> 'id') || '/receiveInCash',
               jsonb_build_object('paymentDate', v_dia::text, 'value', v_num, 'notifyCustomer', false), '{}', v_motivo, p_sessao);
    v_tg := 'cobrança ' || (cob ->> 'id') || ' recebida em dinheiro (R$ ' || rx_valor_txt(v_num) || ')';
  ELSIF p_acao = 'implantacao_isentar' THEN
    IF rx_central_valor(c.valor_setup) = 0 THEN RAISE EXCEPTION 'A implantação já está isenta.'; END IF;
    IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica.'; END IF;
    IF rx_asaas_id_ok(c.asaas_taxa_id) THEN
      SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x WHERE f.cliente_id = c.cliente_id AND x ->> 'id' = btrim(c.asaas_taxa_id) LIMIT 1;
      IF cob IS NULL THEN RAISE EXCEPTION 'A taxa já foi criada no Asaas e não está na foto. Atualize a foto e tente de novo.'; END IF;
      IF cob ->> 'status' NOT IN ('PENDING', 'OVERDUE') THEN RAISE EXCEPTION 'A taxa não está em aberto (%): estorno fica fora da Central.', cob ->> 'status'; END IF;
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'cancelar_cobranca', 'DELETE', '/payments/' || btrim(c.asaas_taxa_id), '{}', '{}', v_motivo, p_sessao);
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'valor_setup', '0', 'atualizado_em', agora_txt));
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'isencao_implantacao', jsonb_build_object('antes', c.valor_setup, 'pedido_asaas', v_ped), left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_tg := 'implantação isenta (antes R$ ' || c.valor_setup || ')';
  END IF;
  IF p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'pagamento_receber_dinheiro', 'implantacao_isentar') THEN
    v_id := rx_central_registrar(p_acao, jsonb_build_object('cliente_id', c.cliente_id, 'pedido_asaas', v_ped, 'motivo', v_motivo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pedido_asaas', v_ped,
        'mensagem', CASE WHEN v_ped IS NULL THEN 'Pronto.' ELSE 'Pedido na fila: o Asaas é atualizado em até 15 minutos. Acompanhe em "Pedidos ao Asaas".' END),
      'telegram', '💳 Central RXSync: ' || v_tg || ' — ' || v_nome || ' (' || c.cliente_id || ').' || CASE WHEN v_ped IS NOT NULL THEN ' Pedido ' || v_ped || ' na fila.' ELSE '' END);
  END IF;

  IF p_acao = 'asaas_foto_atualizar' THEN
    IF NOT rx_asaas_id_ok(c.asaas_cliente_id) THEN RAISE EXCEPTION 'A clínica ainda não tem cadastro no Asaas.'; END IF;
    IF EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = c.cliente_id AND tipo = 'foto' AND status IN ('pendente', 'enviando')) THEN
      RAISE EXCEPTION 'Já há uma atualização da foto na fila.';
    END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'foto', 'GET', '/payments?customer=' || btrim(c.asaas_cliente_id) || '&limit=20', '{}', '{}', 'atualizar a foto', p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pedido_asaas', v_ped, 'mensagem', 'A foto do Asaas é atualizada em até 15 minutos.'));
  END IF;

  -- ---------- estender o teste (DEC-065): até 30 dias a mais no total, com aviso no Telegram
  IF p_acao = 'teste_estender' THEN
    IF lower(btrim(c.modalidade)) <> 'teste' THEN RAISE EXCEPTION 'A clínica não está em teste.'; END IF;
    IF btrim(c.status) NOT IN ('Ativo', 'Teste encerrado') OR rx_central_dia(c.trial_fim) IS NULL OR btrim(c.data_golive) = '' THEN
      RAISE EXCEPTION 'Só dá para estender um teste que já foi ao ar (com data de fim).';
    END IF;
    IF COALESCE(d ->> 'dias', '') !~ '^\d{1,2}$' OR (d ->> 'dias')::int NOT BETWEEN 1 AND 30 THEN RAISE EXCEPTION 'Dias: de 1 a 30.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF (SELECT COALESCE(sum((detalhe ->> 'dias')::int), 0) FROM combinados_comerciais WHERE cliente_id = c.cliente_id AND tipo = 'extensao_teste')
       + (d ->> 'dias')::int > 30 THEN
      RAISE EXCEPTION 'O teste só pode ganhar até 30 dias a mais no total.';
    END IF;
    v_dia := GREATEST(rx_central_dia(c.trial_fim), hoje - 1) + (d ->> 'dias')::int;
    -- Se a cobrança do fim do teste já foi criada, o vencimento dela vai junto (pela fila; precisa estar na foto).
    IF btrim(c.asaas_cobranca_em) <> '' AND rx_asaas_id_ok(c.asaas_assinatura_id) THEN
      SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x
       WHERE f.cliente_id = c.cliente_id AND x ->> 'assinatura' = btrim(c.asaas_assinatura_id) AND x ->> 'status' IN ('PENDING', 'OVERDUE')
       ORDER BY x ->> 'vencimento' LIMIT 1;
      IF cob IS NULL THEN RAISE EXCEPTION 'A cobrança do fim do teste já existe e não está na foto do Asaas. Atualize a foto e tente de novo.'; END IF;
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'mudar_vencimento', 'POST', '/payments/' || (cob ->> 'id'), jsonb_build_object('dueDate', v_dia::text), '{}', v_motivo, p_sessao);
    END IF;
    antes := jsonb_build_object('trial_fim', c.trial_fim, 'status', c.status, 'ativo', c.ativo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'trial_fim', v_dia::text, 'atualizado_em', agora_txt, 'expurgo_aviso', '')
          -- Sem o aviso de fim, o 25 avisa de novo 2 dias antes e o 30 não cobra antes disso (o pedido feito no painel fica).
          || CASE WHEN btrim(c.trial_aviso) !~ '^painel ' THEN jsonb_build_object('trial_aviso', '') ELSE '{}' END
          || CASE WHEN btrim(c.status) = 'Teste encerrado' THEN jsonb_build_object('status', 'Ativo', 'ativo', 'SIM') ELSE '{}' END;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha);
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'extensao_teste', jsonb_build_object('dias', (d ->> 'dias')::int, 'antes', c.trial_fim, 'depois', v_dia, 'pedido_asaas', v_ped),
            left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_id := rx_central_registrar('teste_estendido', jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em', 'pedido_asaas', v_ped), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pedido_asaas', v_ped,
        'mensagem', 'Teste até ' || to_char(v_dia, 'DD/MM/YYYY') || '.'),
      'telegram', '⏳ Central RXSync: teste de ' || v_nome || ' (' || c.cliente_id || ') estendido em ' || (d ->> 'dias') || ' dia(s), até '
        || to_char(v_dia, 'DD/MM/YYYY') || '.' || CASE WHEN btrim(c.status) = 'Teste encerrado' THEN ' A assistente voltou a atender.' ELSE '' END);
  END IF;

  -- ---------- situação (DEC-065)
  IF p_acao IN ('situacao_suspender', 'cancelamento_agendar') AND COALESCE(d ->> 'confirmacao_cliente', '') <> c.cliente_id THEN
    RAISE EXCEPTION 'Para confirmar, digite o código da clínica (%).', c.cliente_id;
  END IF;
  IF p_acao = 'situacao_suspender' THEN
    IF COALESCE(d ->> 'suspensao_motivo', '') NOT IN ('equipe', 'inadimplencia') THEN RAISE EXCEPTION 'Motivo da suspensão: equipe ou inadimplencia.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF btrim(c.status) IN ('Suspenso', 'Cancelado', 'Teste encerrado') THEN RAISE EXCEPTION 'A clínica já está %.', btrim(c.status); END IF;
    antes := jsonb_build_object('status', c.status, 'ativo', c.ativo, 'suspenso_em', c.suspenso_em, 'suspensao_motivo', c.suspensao_motivo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Suspenso', 'ativo', 'NAO', 'suspenso_em', hoje::text,
                                'suspensao_motivo', d ->> 'suspensao_motivo', 'atualizado_em', agora_txt);
    v_tg := '⛔ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') SUSPENSA (' || (d ->> 'suspensao_motivo') || '). A assistente parou de atender.';
  ELSIF p_acao = 'situacao_reativar' THEN
    IF btrim(c.status) <> 'Suspenso' THEN RAISE EXCEPTION 'A clínica não está suspensa.'; END IF;
    antes := jsonb_build_object('status', c.status, 'ativo', c.ativo, 'suspenso_em', c.suspenso_em, 'suspensao_motivo', c.suspensao_motivo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Ativo', 'ativo', 'SIM', 'suspenso_em', '', 'suspensao_motivo', '',
                                'inadimplencia_aviso', '', 'atualizado_em', agora_txt);
    v_tg := '✅ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') reativada. A assistente voltou a atender.';
  ELSIF p_acao = 'situacao_pausar' THEN
    -- Pausa a pedido da clínica (cláusula 8.4): só desliga o atendimento automático; a mensalidade continua.
    IF upper(btrim(c.ativo)) <> 'SIM' THEN RAISE EXCEPTION 'A assistente já está parada.'; END IF;
    antes := jsonb_build_object('ativo', c.ativo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'NAO', 'atualizado_em', agora_txt);
    v_tg := '⏸️ Central RXSync: assistente de ' || v_nome || ' (' || c.cliente_id || ') PAUSADA a pedido (cláusula 8.4).';
  ELSIF p_acao = 'situacao_retomar' THEN
    IF upper(btrim(c.ativo)) = 'SIM' THEN RAISE EXCEPTION 'A assistente já está atendendo.'; END IF;
    IF btrim(c.status) IN ('Suspenso', 'Teste encerrado', 'Cancelado') THEN RAISE EXCEPTION 'A clínica está %: use "Reativar" (ou estenda o teste).', btrim(c.status); END IF;
    antes := jsonb_build_object('ativo', c.ativo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'SIM', 'atualizado_em', agora_txt);
    v_tg := '▶️ Central RXSync: assistente de ' || v_nome || ' (' || c.cliente_id || ') voltou a atender.';
  ELSIF p_acao = 'cancelamento_agendar' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje THEN RAISE EXCEPTION 'A data do cancelamento precisa ser depois de hoje.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF btrim(c.status) = 'Cancelado' OR rx_central_dia(c.cancelar_em) IS NOT NULL THEN RAISE EXCEPTION 'Já há cancelamento agendado ou feito.'; END IF;
    antes := jsonb_build_object('cancelar_em', c.cancelar_em);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', v_dia::text, 'atualizado_em', agora_txt);
    v_email := rx_central_email(c, 'Encerramento da assinatura RXSync agendado',
      '<p>O encerramento da assinatura de <strong>' || rx_html(v_nome) || '</strong> foi agendado para <strong>' || to_char(v_dia, 'DD/MM/YYYY') || '</strong>.</p>');
    v_tg := '🗓️ Central RXSync: cancelamento de ' || v_nome || ' (' || c.cliente_id || ') agendado para ' || to_char(v_dia, 'DD/MM/YYYY') || ' (o 31 executa).';
  ELSIF p_acao = 'cancelamento_desfazer' THEN
    v_dia := rx_central_dia(c.cancelar_em);
    IF v_dia IS NULL THEN RAISE EXCEPTION 'Não há cancelamento agendado.'; END IF;
    IF v_dia <= hoje OR btrim(c.status) = 'Cancelado' THEN RAISE EXCEPTION 'O cancelamento já foi processado.'; END IF;
    antes := jsonb_build_object('cancelar_em', c.cancelar_em);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', '', 'atualizado_em', agora_txt);
    v_email := rx_central_email(c, 'Cancelamento desfeito — RXSync',
      '<p>O encerramento da assinatura de <strong>' || rx_html(v_nome) || '</strong> que estava agendado foi desfeito. Tudo continua como antes.</p>');
    v_tg := '↩️ Central RXSync: cancelamento de ' || v_nome || ' (' || c.cliente_id || ') desfeito.';
  END IF;
  IF p_acao IN ('situacao_suspender', 'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer') THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha);
    v_id := rx_central_registrar(p_acao, jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em', 'motivo', v_motivo),
              p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em'),
      'email_clinica', v_email, 'telegram', v_tg);
  END IF;

  -- ---------- links (DEC-065): o e-mail vai sempre para o e-mail do cadastro; o token nunca volta para a página
  IF p_acao IN ('link_painel_reenviar', 'link_painel_novo') THEN
    IF btrim(c.token_autoedicao) = '' THEN RAISE EXCEPTION 'A clínica ainda não tem painel (ele nasce no go-live).'; END IF;
    -- sql/042 (DEC-097): o e-mail não leva mais o token. "Reenviar" explica como entrar; "link novo" encerra os acessos
    -- (token novo: o link antigo para; sessões e aparelhos lembrados do painel saem). A senha continua a mesma.
    IF p_acao = 'link_painel_novo' THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'token_autoedicao', rx_token_28(), 'atualizado_em', agora_txt));
      UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
      UPDATE painel_aparelhos a SET desativado_em = now(), motivo_fim = 'central'
        FROM painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = c.cliente_id AND a.desativado_em IS NULL;
    END IF;
    v_email := rx_central_email(c, CASE WHEN p_acao = 'link_painel_novo' THEN 'Acessos ao Painel RXSync encerrados' ELSE 'Como entrar no Painel RXSync' END,
      CASE WHEN p_acao = 'link_painel_novo'
        THEN '<p>A pedido, encerramos todos os acessos abertos ao Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>: o link antigo e os aparelhos lembrados não entram mais.</p>'
        ELSE '<p>Para entrar no Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>:</p>' END
      || '<p><a href="https://rxsync.com.br/autoedicao.html">Entrar no painel</a></p>'
      || '<p>Entre com este e-mail e a senha. No primeiro acesso, toque em "Criar senha": um código chega neste e-mail. Esqueceu a senha? Toque em "Esqueci a senha".</p>');
  ELSIF p_acao = 'link_conectar_reenviar' THEN
    IF btrim(c.token_conexao) = '' THEN RAISE EXCEPTION 'A clínica não tem link de conexão (ele nasce no fim do onboarding).'; END IF;
    -- sql/042: depois do go-live, a clínica reconecta pelo painel (Conta › WhatsApp › Reconectar).
    IF btrim(c.data_golive) <> '' THEN RAISE EXCEPTION 'Depois do go-live, a clínica reconecta pelo próprio painel (Conta › WhatsApp › Reconectar).'; END IF;
    -- sql/040 (DEC-094): token novo a cada envio (o link anterior para); o gatilho rx_conexao_prazo dá o prazo
    -- (7 dias; sql/042: só antes do go-live).
    v_txt := rx_token_28();
    UPDATE cadastro SET token_conexao = v_txt WHERE cliente_id = c.cliente_id
      RETURNING to_char(conexao_link_ate AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI') INTO v_ate_txt;
    v_email := rx_central_email(c, 'Seu link para conectar o WhatsApp — RXSync',
      '<p>Este é o link para conectar o WhatsApp de <strong>' || rx_html(v_nome) || '</strong> à RXSync:</p>'
      || '<p><a href="https://rxsync.com.br/conectar.html?t=' || v_txt || '">Conectar o WhatsApp</a></p>'
      || '<p>O link vale até ' || COALESCE(v_ate_txt, '?') || ' (horário de Brasília) e só mostra o código com o WhatsApp desconectado. '
      || 'Os links anteriores pararam de funcionar. Se precisar de outro, responda este e-mail.</p>');   -- sql/042: antes do go-live não há painel
  END IF;
  IF v_email IS NULL THEN RAISE EXCEPTION 'O e-mail do cadastro é inválido: corrija em "Empresa" antes.'; END IF;
  v_id := rx_central_registrar(CASE p_acao WHEN 'link_painel_novo' THEN 'token_painel_novo' ELSE 'link_reenviado' END,
            jsonb_build_object('cliente_id', c.cliente_id, 'link', CASE WHEN p_acao = 'link_conectar_reenviar' THEN 'conectar' ELSE 'painel' END), p_ip, p_nav, p_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'mensagem', CASE p_acao WHEN 'link_conectar_reenviar' THEN 'Pronto: o link vai para o e-mail do cadastro.' ELSE 'Pronto: o aviso vai para o e-mail do cadastro.' END),
    'email_clinica', v_email,
    'telegram', '🔗 Central RXSync: ' || CASE p_acao WHEN 'link_painel_novo' THEN 'acessos do painel encerrados (token novo)' WHEN 'link_painel_reenviar' THEN 'instruções do painel reenviadas'
      ELSE 'link de conexão reenviado' END || ' — ' || v_nome || ' (' || c.cliente_id || ').');
END $$;

-- ============================================================ 7) trava de preço da prospecção

-- rx_prosp_precos_oficiais copiada do sql/041. Mudança (sql/042): a taxa de implantação oficial do plano mensal (R$ 999,
-- a mesma do workflow 20; no anual ela é zero) também é um preço oficial, para a trava não barrar a IA quando ela citar.
CREATE OR REPLACE FUNCTION rx_prosp_precos_oficiais() RETURNS numeric[] LANGUAGE sql STABLE AS $$
  SELECT array_agg(rx_prosp_valor_reais(rx_preco_oficial(p, c, f)))
           || ARRAY[999.00::numeric]   -- sql/042: taxa de implantação oficial (mensal)
    FROM (VALUES ('essencial', 'mensal', ''), ('essencial', 'anual', 'parcelado'), ('essencial', 'anual', 'avista'),
                 ('gestao', 'mensal', ''), ('gestao', 'anual', 'parcelado'), ('gestao', 'anual', 'avista')) x(p, c, f);
$$;
