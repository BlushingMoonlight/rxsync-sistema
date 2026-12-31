-- RXSync: Central RXSync (painel do administrador em rxsync.com.br/central/), parte do banco. DEC-053 a DEC-060.
-- O que é:
--   1) as tabelas da Central: acesso (senha e estado do primeiro acesso), desafios de entrada, códigos de recuperação,
--      sessões, registro de acessos e edições, chaves de ligar e desligar telas, avisos e falhas recebidos dos workflows
--      01 e 02 (sem o texto), pedidos de demonstração (workflow 41), estado do WhatsApp e do GitHub (workflow 05) e a foto
--      diária dos indicadores;
--   2) as funções rx_central_*: o workflow 04 chama SEMPRE uma função fixa (nunca SQL montado com o pedido). A sessão é
--      sorteada aqui (gen_random_bytes) e o banco guarda só o resumo (SHA-256). A senha e os códigos de recuperação ficam
--      só como resumo bcrypt (crypt, pgcrypto). O código de 6 dígitos é conferido pelo nó TOTP do workflow 04, com o
--      segredo numa credencial do n8n (DEC-054): o segredo nunca entra neste banco;
--   3) os prazos: registro 12 meses, avisos e falhas 90 dias, pedidos de demonstração 180 dias, indicadores 25 meses
--      (rx_central_limpar, chamada todo dia pelo workflow 03).
-- Telas das fases 2 e 3, todas as edições e a tela de agregados de pacientes começam DESLIGADAS (central_config). O Jean
-- liga cada uma pela própria Central (com o código de 6 dígitos), menos a de agregados de pacientes, que só liga por SQL
-- num PR, depois da análise jurídica (DEC-057).
-- Quem usa: workflows 01 (falhas), 02 (avisos), 03 (limpeza), 04 (Central), 05 (coleta) e 41 (pedidos de demonstração).
-- Pode rodar de novo sem problema: só CREATE ... IF NOT EXISTS, CREATE OR REPLACE FUNCTION e INSERT ... ON CONFLICT DO
-- NOTHING; não apaga nada e não muda chave já ligada ou desligada.
-- Desbloqueio de emergência (senha ou autenticador perdidos e sem códigos de recuperação): um SQL novo num PR com
-- SELECT rx_central_reiniciar(); — apaga a senha, os códigos e as sessões e libera um novo primeiro acesso (pelo Telegram).
SET client_min_messages = warning;
CREATE EXTENSION IF NOT EXISTS pgcrypto;   -- já existe desde sql/historico/09 (crypt, gen_salt, gen_random_bytes)

-- ============================================================ tabelas

-- Acesso do administrador (uma linha só). Sem senha = primeiro acesso liberado.
CREATE TABLE IF NOT EXISTS central_acesso (
  id                 int         PRIMARY KEY DEFAULT 1 CHECK (id = 1), -- sempre 1 (um administrador)
  senha_hash         text,                                -- bcrypt da senha (crypt); vazio = primeiro acesso liberado
  autenticador_em    timestamptz,                         -- quando o código de 6 dígitos foi confirmado
  concluido_em       timestamptz,                         -- fim do primeiro acesso; depois disso ele não volta pela internet
  ultimo_passo_totp  bigint      NOT NULL DEFAULT 0,      -- último intervalo de 30 s aceito (o mesmo código não vale duas vezes)
  atualizado_em      timestamptz NOT NULL DEFAULT now()   -- última mudança
);
INSERT INTO central_acesso (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

-- Código de primeiro acesso mandado pelo Telegram (8 dígitos, 10 minutos, uso único).
CREATE TABLE IF NOT EXISTS central_primeiro_codigo (
  id          bigserial   PRIMARY KEY,                    -- número interno
  codigo_hash text        NOT NULL,                       -- bcrypt do código (o código não é guardado)
  criado_em   timestamptz NOT NULL DEFAULT now(),         -- quando foi pedido
  expira_em   timestamptz NOT NULL,                       -- criado_em + 10 minutos
  usado_em    timestamptz,                                -- quando foi usado
  tentativas  int         NOT NULL DEFAULT 0              -- códigos errados digitados contra ele (máximo 5)
);

-- Desafio entre a senha e o código de 6 dígitos: prova, no banco, que a senha foi conferida antes do código.
CREATE TABLE IF NOT EXISTS central_desafios (
  id          bigserial   PRIMARY KEY,                    -- número interno
  hash        text        NOT NULL UNIQUE,                -- SHA-256 do desafio (o desafio não é guardado)
  finalidade  text        NOT NULL,                       -- entrar, primeiro (confirmar o autenticador) ou ligar (ligar ou desligar uma chave)
  sessao_id   bigint,                                     -- sessão que pediu (só na finalidade ligar)
  criado_em   timestamptz NOT NULL DEFAULT now(),         -- quando foi criado
  expira_em   timestamptz NOT NULL,                       -- validade (2 minutos; 30 no primeiro acesso)
  usado_em    timestamptz,                                -- quando foi usado
  tentativas  int         NOT NULL DEFAULT 0              -- códigos errados contra ele
);

-- Códigos de recuperação (10, mostrados uma vez só no primeiro acesso).
CREATE TABLE IF NOT EXISTS central_recuperacao (
  id          bigserial   PRIMARY KEY,                    -- número interno
  codigo_hash text        NOT NULL,                       -- bcrypt do código
  criado_em   timestamptz NOT NULL DEFAULT now(),         -- quando foi criado
  usado_em    timestamptz                                 -- quando foi usado (cada um vale uma vez)
);

-- Sessões: 8 horas no máximo, ou 30 minutos sem uso.
CREATE TABLE IF NOT EXISTS central_sessoes (
  id            bigserial   PRIMARY KEY,                  -- número da sessão (aparece na lista de aparelhos)
  token_hash    text        NOT NULL UNIQUE,              -- SHA-256 da sessão (a sessão não é guardada)
  criada_em     timestamptz NOT NULL DEFAULT now(),       -- entrada
  ultimo_uso_em timestamptz NOT NULL DEFAULT now(),       -- último pedido aceito
  expira_em     timestamptz NOT NULL,                     -- criada_em + 8 horas
  encerrada_em  timestamptz,                              -- saiu, foi encerrada por outro aparelho ou expirou
  motivo_fim    text        NOT NULL DEFAULT '',          -- sair, sair_todos, encerrada, reinicio
  ip            text        NOT NULL DEFAULT '',          -- IP da entrada
  navegador     text        NOT NULL DEFAULT '',          -- aparelho e navegador, resumido (ex.: iPad · Safari)
  como          text        NOT NULL DEFAULT ''           -- codigo, recuperacao ou primeiro
);

-- Registro de entradas, saídas, tentativas erradas e edições (12 meses).
CREATE TABLE IF NOT EXISTS central_registro (
  id          bigserial   PRIMARY KEY,                    -- número do registro (usado no "desfazer")
  quando      timestamptz NOT NULL DEFAULT now(),         -- quando aconteceu
  evento      text        NOT NULL,                       -- ex.: entrada, entrada_errada, saida, bloqueio, edicao_limites
  detalhe     jsonb       NOT NULL DEFAULT '{}',          -- o quê; nas edições, antes e depois (nunca senha, código ou chave)
  ip          text        NOT NULL DEFAULT '',            -- IP de quem fez
  navegador   text        NOT NULL DEFAULT '',            -- aparelho e navegador, resumido
  sessao_id   bigint,                                     -- sessão que fez (vazio = antes de entrar)
  desfeito_em timestamptz                                 -- quando a edição foi desfeita
);
CREATE INDEX IF NOT EXISTS central_registro_quando ON central_registro (quando);
CREATE INDEX IF NOT EXISTS central_registro_ip ON central_registro (ip, evento, quando);

-- Chaves de ligar e desligar telas e edições, e ajustes da Central.
CREATE TABLE IF NOT EXISTS central_config (
  chave         text        PRIMARY KEY,                  -- nome da chave (ex.: tela_dinheiro)
  valor         text        NOT NULL,                     -- SIM ou NAO (ou o valor do ajuste)
  descricao     text        NOT NULL DEFAULT '',          -- o que a chave liga, em português
  fase          int         NOT NULL DEFAULT 1,           -- fase do plano (1, 2 ou 3)
  so_por_sql    boolean     NOT NULL DEFAULT false,       -- true = não muda pela Central (só por SQL num PR)
  atualizado_em timestamptz NOT NULL DEFAULT now()        -- última mudança
);
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('tela_inicio',              'SIM', 'Início: o que precisa de você, números do dia, funil de 30 dias e últimos avisos', 1, false),
  ('tela_clientes',            'SIM', 'Clientes: lista e ficha', 1, false),
  ('tela_dinheiro',            'SIM', 'Dinheiro: pagantes, receita do mês, atrasos, suspensos e cancelamentos', 1, false),
  ('tela_uso',                 'SIM', 'Uso e limites: mensagens do mês × franquia', 1, false),
  ('tela_sistema',             'SIM', 'Sistema: falhas, publicações, WhatsApp, integrações e avisos de eventos', 1, false),
  ('tela_avisos',              'SIM', 'Avisos: o que aconteceu, com quem e quando (sem o texto)', 1, false),
  ('tela_funil',               'SIM', 'Funil: pedidos de demonstração, mini testes e cadastros dos últimos 30 dias', 1, false),
  ('tela_sessoes',             'SIM', 'Segurança: aparelhos conectados e "Sair de todos"', 1, false),
  ('tela_funil_completo',      'NAO', 'Funil completo: origem, conversão do teste, tempo até o go-live, cadastros parados', 2, false),
  ('tela_sistema_github',      'NAO', 'Sistema: Actions e Issues do GitHub', 2, false),
  ('tela_registro',            'NAO', 'Segurança: registro de entradas e edições', 2, false),
  ('tela_chaves_api',          'NAO', 'Segurança: chaves da API (Enterprise) e uso dos últimos 7 dias', 2, false),
  ('tela_agregados_pacientes', 'NAO', 'Agregados de pacientes (contagens e médias por clínica): só depois da análise jurídica', 2, true),
  ('editar_limites',           'NAO', 'Editar franquia, limitar franquia e limite diário do assistente de gestão', 3, false),
  ('editar_onboarding',        'NAO', 'Reenviar o link de onboarding', 3, false),
  ('editar_chaves_api',        'NAO', 'Criar e revogar chaves da API', 3, false),
  ('editar_avisos_eventos',    'NAO', 'Definir e desligar o endereço dos avisos de eventos', 3, false),
  ('asaas_ambiente',           'sandbox', 'Ambiente do Asaas mostrado na tela Dinheiro (sandbox ou producao); muda no PR que sair do sandbox (#66)', 1, true)
ON CONFLICT (chave) DO NOTHING;

-- Avisos que passaram pelo workflow 02: só categoria, tipo e clínica. O texto fica só no Telegram (DEC-055).
CREATE TABLE IF NOT EXISTS central_avisos (
  id           bigserial   PRIMARY KEY,                   -- número interno
  recebido_em  timestamptz NOT NULL DEFAULT now(),        -- quando o 02 recebeu
  categoria    text        NOT NULL,                      -- vendas, clientes, financeiro, alertas, suporte, painel ou sistema
  tipo         text        NOT NULL DEFAULT 'outro',      -- tipo reconhecido pelo começo do texto (lista fixa no 02)
  cliente_id   text        NOT NULL DEFAULT ''            -- clínica citada no aviso (CLI-...), se houver
);
CREATE INDEX IF NOT EXISTS central_avisos_quando ON central_avisos (recebido_em);
CREATE INDEX IF NOT EXISTS central_avisos_cliente ON central_avisos (cliente_id, recebido_em);

-- Falhas de workflow avisadas pelo 01: sem a mensagem de erro (DEC-056).
CREATE TABLE IF NOT EXISTS central_falhas (
  id           bigserial   PRIMARY KEY,                   -- número interno
  quando       timestamptz NOT NULL DEFAULT now(),        -- quando o 01 recebeu a falha
  workflow     text        NOT NULL DEFAULT '',           -- nome do workflow que falhou
  no           text        NOT NULL DEFAULT '',           -- último nó executado
  execucao_id  text        NOT NULL DEFAULT ''            -- número da execução no n8n (vazio quando a falha é no gatilho)
);
CREATE INDEX IF NOT EXISTS central_falhas_quando ON central_falhas (quando);

-- Pedidos de demonstração do formulário do site (workflow 41). 180 dias (Política v9, seção 8).
CREATE TABLE IF NOT EXISTS pedidos_demonstracao (
  id               bigserial   PRIMARY KEY,               -- número do pedido
  criado_em        timestamptz NOT NULL DEFAULT now(),    -- quando chegou
  nome             text        NOT NULL DEFAULT '',       -- nome de quem pediu
  clinica          text        NOT NULL DEFAULT '',       -- nome da clínica
  email            text        NOT NULL DEFAULT '',       -- e-mail
  telefone         text        NOT NULL DEFAULT '',       -- WhatsApp, só dígitos
  sistema_atual    text        NOT NULL DEFAULT '',       -- sistema de gestão que usa hoje
  plano_interesse  text        NOT NULL DEFAULT ''        -- plano de interesse
);
CREATE INDEX IF NOT EXISTS pedidos_demonstracao_criado ON pedidos_demonstracao (criado_em);

-- Estado do WhatsApp de cada clínica no ar, perguntado à Evolution a cada 10 minutos (workflow 05).
CREATE TABLE IF NOT EXISTS central_whatsapp (
  cliente_id     text        PRIMARY KEY,                 -- a clínica
  estado         text        NOT NULL DEFAULT '',         -- open (conectado), close, connecting, erro ou desconhecido
  desde          timestamptz NOT NULL DEFAULT now(),      -- desde quando está nesse estado
  verificado_em  timestamptz NOT NULL DEFAULT now()       -- última pergunta à Evolution
);

-- Última foto do GitHub (Actions e Issues), mandada pela Action "Central: dados do GitHub" (workflow 05).
CREATE TABLE IF NOT EXISTS central_github (
  id           int         PRIMARY KEY DEFAULT 1 CHECK (id = 1), -- sempre 1
  dados        jsonb       NOT NULL DEFAULT '{}',         -- últimas execuções das Actions e contagem de Issues e PRs abertos
  recebido_em  timestamptz NOT NULL DEFAULT now()         -- quando chegou
);

-- Foto diária dos indicadores (workflow 05, 23h50). 25 meses.
CREATE TABLE IF NOT EXISTS indicadores_dia (
  dia        date        PRIMARY KEY,                     -- o dia (horário de Brasília)
  dados      jsonb       NOT NULL DEFAULT '{}',           -- números do dia (só contagens e valores, sem dado pessoal)
  criado_em  timestamptz NOT NULL DEFAULT now()           -- quando a foto foi tirada (a última do dia vale)
);

-- ============================================================ funções de apoio

-- Data guardada como texto em dois formatos (#86): AAAA-MM-DD... ou dd/mm/aaaa... Vazio ou outro formato = NULL.
CREATE OR REPLACE FUNCTION rx_central_dia(p text) RETURNS date LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE m text[];
BEGIN
  m := regexp_match(btrim(COALESCE(p, '')), '^(\d{4})-(\d{2})-(\d{2})');
  IF m IS NOT NULL THEN RETURN make_date(m[1]::int, m[2]::int, m[3]::int); END IF;
  m := regexp_match(btrim(COALESCE(p, '')), '^(\d{1,2})/(\d{1,2})/(\d{4})');
  IF m IS NOT NULL THEN RETURN make_date(m[3]::int, m[2]::int, m[1]::int); END IF;
  RETURN NULL;
EXCEPTION WHEN others THEN RETURN NULL;
END $$;

-- Valor em reais guardado como texto ("R$ 1.234,56", "1234.56"): o mesmo jeito do workflow 31.
CREATE OR REPLACE FUNCTION rx_central_valor(p text) RETURNS numeric LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE s text := regexp_replace(COALESCE(p, ''), '[^0-9.,]', '', 'g');
BEGIN
  IF s = '' THEN RETURN 0; END IF;
  IF position(',' IN s) > 0 THEN s := replace(replace(s, '.', ''), ',', '.'); END IF;
  RETURN round(s::numeric, 2);
EXCEPTION WHEN others THEN RETURN 0;
END $$;

-- Nome da clínica para mostrar.
CREATE OR REPLACE FUNCTION rx_central_nome(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT COALESCE(NULLIF(btrim(c.nome_exibicao), ''), NULLIF(btrim(c._nome_fantasia), ''), NULLIF(btrim(c.razao_social), ''), c.cliente_id);
$$;

-- Valor de uma chave da Central (vazio se não existir).
CREATE OR REPLACE FUNCTION rx_central_cfg(p_chave text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT valor FROM central_config WHERE chave = p_chave), '');
$$;

-- Hoje no horário de Brasília.
CREATE OR REPLACE FUNCTION rx_central_hoje() RETURNS date LANGUAGE sql STABLE AS $$
  SELECT (now() AT TIME ZONE 'America/Sao_Paulo')::date;
$$;

-- Data e hora de Brasília para os avisos do Telegram (ex.: 14/10 22:31).
CREATE OR REPLACE FUNCTION rx_central_quando(p timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT to_char(p AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI');
$$;

-- Anota no registro e devolve o número.
CREATE OR REPLACE FUNCTION rx_central_registrar(p_evento text, p_detalhe jsonb, p_ip text, p_nav text, p_sessao bigint)
RETURNS bigint LANGUAGE sql AS $$
  INSERT INTO central_registro (evento, detalhe, ip, navegador, sessao_id)
  VALUES (p_evento, COALESCE(p_detalhe, '{}'), left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 80), p_sessao)
  RETURNING id;
$$;

-- Bloqueio de entrada: 5 tentativas erradas do mesmo IP em 15 minutos bloqueiam esse IP por 15 minutos; 20 erradas no
-- total em 1 hora bloqueiam todo mundo por 15 minutos (DEC-058). Devolve até quando está bloqueado (NULL = livre).
CREATE OR REPLACE FUNCTION rx_central_bloqueado_ate(p_ip text) RETURNS timestamptz LANGUAGE plpgsql STABLE AS $$
DECLARE v_ip timestamptz; v_geral timestamptz;
BEGIN
  SELECT CASE WHEN count(*) >= 5 THEN max(quando) + interval '15 minutes' END INTO v_ip
    FROM central_registro WHERE evento = 'entrada_errada' AND ip = COALESCE(p_ip, '') AND quando > now() - interval '15 minutes';
  SELECT CASE WHEN count(*) >= 20 THEN max(quando) + interval '15 minutes' END INTO v_geral
    FROM central_registro WHERE evento = 'entrada_errada' AND quando > now() - interval '1 hour';
  RETURN NULLIF(GREATEST(COALESCE(v_ip, '-infinity'), COALESCE(v_geral, '-infinity')), '-infinity');
END $$;

-- Tentativa errada: anota e diz se o bloqueio começou agora (para avisar uma vez só no Telegram).
CREATE OR REPLACE FUNCTION rx_central_errou(p_motivo text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_antes timestamptz := rx_central_bloqueado_ate(p_ip); v_depois timestamptz;
BEGIN
  PERFORM rx_central_registrar('entrada_errada', jsonb_build_object('motivo', p_motivo), p_ip, p_nav, NULL);
  v_depois := rx_central_bloqueado_ate(p_ip);
  IF v_antes IS NULL AND v_depois IS NOT NULL THEN
    PERFORM rx_central_registrar('bloqueio', jsonb_build_object('ate', v_depois), p_ip, p_nav, NULL);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
             'mensagem', 'Muitas tentativas erradas. A entrada fica bloqueada até ' || to_char(v_depois AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') || '.'),
           'telegram', '🔒 Central RXSync: entrada bloqueada até ' || to_char(v_depois AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI')
             || ' por tentativas erradas.' || E'\n' || 'IP: ' || COALESCE(NULLIF(p_ip, ''), '?') || ' · ' || COALESCE(NULLIF(p_nav, ''), '?')
             || E'\n\n' || 'Se não foi você, a senha pode ter vazado: troque-a pelo desbloqueio de emergência.');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Senha ou código não conferem.'));
END $$;

-- Sorteio: texto hexadecimal de n bytes aleatórios (gen_random_bytes; nunca random()).
CREATE OR REPLACE FUNCTION rx_central_sorteio(p_bytes int) RETURNS text LANGUAGE sql VOLATILE AS $$
  SELECT encode(gen_random_bytes(p_bytes), 'hex');
$$;

CREATE OR REPLACE FUNCTION rx_central_sha(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT encode(sha256(convert_to(COALESCE(p, ''), 'UTF8')), 'hex');
$$;

-- Abre uma sessão e devolve a sessão (só aqui ela existe em claro) e o aviso de entrada para o Telegram (DEC-059).
CREATE OR REPLACE FUNCTION rx_central_abrir_sessao(p_como text, p_ip text, p_nav text, p_extra text DEFAULT '')
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_token text := rx_central_sorteio(32); v_id bigint;
BEGIN
  INSERT INTO central_sessoes (token_hash, expira_em, ip, navegador, como)
  VALUES (rx_central_sha(v_token), now() + interval '8 hours', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 80), p_como)
  RETURNING id INTO v_id;
  PERFORM rx_central_registrar('entrada', jsonb_build_object('como', p_como), p_ip, p_nav, v_id);
  RETURN jsonb_build_object('sessao', v_token, 'sessao_id', v_id,
    'telegram', '🔑 Entrada na Central RXSync: ' || rx_central_quando(now()) || E'\n'
      || COALESCE(NULLIF(p_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(p_ip, ''), '?')
      || CASE WHEN p_extra <> '' THEN E'\n' || p_extra ELSE '' END
      || E'\n\n' || 'Se não foi você, abra a Central › Segurança › "Sair de todos os aparelhos" e troque a senha.');
END $$;

-- Confere a sessão: 8 horas no máximo e 30 minutos sem uso. Devolve o número da sessão ou NULL.
CREATE OR REPLACE FUNCTION rx_central_sessao(p_token text) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE s central_sessoes;
BEGIN
  IF COALESCE(p_token, '') !~ '^[0-9a-f]{64}$' THEN RETURN NULL; END IF;
  SELECT * INTO s FROM central_sessoes WHERE token_hash = rx_central_sha(p_token);
  IF NOT FOUND OR s.encerrada_em IS NOT NULL THEN RETURN NULL; END IF;
  IF now() > s.expira_em OR now() > s.ultimo_uso_em + interval '30 minutes' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'expirou' WHERE id = s.id;
    RETURN NULL;
  END IF;
  UPDATE central_sessoes SET ultimo_uso_em = now() WHERE id = s.id;
  RETURN s.id;
END $$;

-- Novo desafio (devolve o desafio em claro; o banco guarda só o resumo).
CREATE OR REPLACE FUNCTION rx_central_novo_desafio(p_finalidade text, p_minutos int, p_sessao bigint) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v text := rx_central_sorteio(24);
BEGIN
  INSERT INTO central_desafios (hash, finalidade, sessao_id, expira_em)
  VALUES (rx_central_sha(v), p_finalidade, p_sessao, now() + make_interval(mins => p_minutos));
  RETURN v;
END $$;

-- Aparelho e navegador resumidos, a partir do User-Agent (o 04 já manda resumido; aqui só corta).
CREATE OR REPLACE FUNCTION rx_central_nav(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT left(regexp_replace(COALESCE(p, ''), '[^[:alnum:] ·./()-]', '', 'g'), 60);
$$;

-- ============================================================ entrada (workflow 04)

-- Passo 1 das ações que pedem o código de 6 dígitos: entrar, primeiro_confirmar e ligar_chave.
-- Devolve {resposta, telegram?} quando já dá para responder, ou {precisa_totp: true, desafio} para o 04 conferir o código.
CREATE OR REPLACE FUNCTION rx_central_preparar(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  a central_acesso; d jsonb := COALESCE(p_dados, '{}'); v_ate timestamptz; v_sessao bigint; r record; v_ok boolean := false;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80);
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;
  IF p_acao = 'entrar' THEN
    IF a.concluido_em IS NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'primeiro_acesso', true, 'mensagem', 'Faça o primeiro acesso.'));
    END IF;
    v_ate := rx_central_bloqueado_ate(v_ip);
    IF v_ate IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Entrada bloqueada até ' || to_char(v_ate AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') || '.'));
    END IF;
    IF a.senha_hash IS NULL OR crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN
      RETURN rx_central_errou('senha', v_ip, v_nav);
    END IF;
    -- Código de recuperação no lugar do código de 6 dígitos: entra na hora (cada código vale uma vez).
    IF COALESCE(d->>'recuperacao', '') <> '' THEN
      FOR r IN SELECT * FROM central_recuperacao WHERE usado_em IS NULL LOOP
        IF crypt(upper(btrim(d->>'recuperacao')), r.codigo_hash) = r.codigo_hash THEN
          UPDATE central_recuperacao SET usado_em = now() WHERE id = r.id;
          v_ok := true; EXIT;
        END IF;
      END LOOP;
      IF NOT v_ok THEN RETURN rx_central_errou('recuperacao', v_ip, v_nav); END IF;
      DECLARE s jsonb; v_restam int;
      BEGIN
        SELECT count(*) INTO v_restam FROM central_recuperacao WHERE usado_em IS NULL;
        s := rx_central_abrir_sessao('recuperacao', v_ip, v_nav, 'Com código de recuperação (restam ' || v_restam || ').');
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'recuperacao_restam', v_restam),
                                  'telegram', s->>'telegram');
      END;
    END IF;
    RETURN jsonb_build_object('precisa_totp', true, 'desafio', rx_central_novo_desafio('entrar', 2, NULL));
  ELSIF p_acao = 'primeiro_confirmar' THEN
    -- O desafio veio do passo "primeiro_senha" (vale 30 minutos, até 5 códigos errados).
    IF a.concluido_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O primeiro acesso já foi feito.'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM central_desafios WHERE hash = rx_central_sha(d->>'desafio') AND finalidade = 'primeiro'
                   AND usado_em IS NULL AND expira_em > now() AND tentativas < 5) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true,
        'mensagem', 'Este primeiro acesso venceu. Peça um código novo pelo Telegram e comece de novo.'));
    END IF;
    RETURN jsonb_build_object('precisa_totp', true, 'desafio', d->>'desafio');
  ELSIF p_acao = 'ligar_chave' THEN
    v_sessao := rx_central_sessao(p_sessao);
    IF v_sessao IS NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM central_config WHERE chave = d->>'chave') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave desconhecida.'));
    END IF;
    IF (SELECT so_por_sql FROM central_config WHERE chave = d->>'chave') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta chave só muda por SQL num pull request (DEC-057).'));
    END IF;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    RETURN jsonb_build_object('precisa_totp', true, 'desafio', rx_central_novo_desafio('ligar', 2, v_sessao));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- Passo 2: o 04 conferiu o código de 6 dígitos com o nó TOTP. p_ok: true (confere), false (não confere) ou NULL
-- (o nó TOTP falhou: credencial "TOTP Central" ausente ou errada; não conta como tentativa errada).
-- p_passo: o intervalo de 30 s do código (o mesmo código não é aceito duas vezes, RFC 6238).
CREATE OR REPLACE FUNCTION rx_central_concluir(p_acao text, p_desafio text, p_ok boolean, p_passo bigint, p_dados jsonb,
                                               p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  dz central_desafios; a central_acesso; d jsonb := COALESCE(p_dados, '{}'); s jsonb; v_codigos text[] := '{}';
  v_cod text; i int; v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_antes text;
  v_letras text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; b bytea;
  v_finalidade text;
BEGIN
  v_finalidade := CASE p_acao WHEN 'entrar' THEN 'entrar' WHEN 'primeiro_confirmar' THEN 'primeiro' WHEN 'ligar_chave' THEN 'ligar' ELSE '?' END;
  SELECT * INTO dz FROM central_desafios WHERE hash = rx_central_sha(p_desafio) AND usado_em IS NULL AND expira_em > now()
    FOR UPDATE;
  IF NOT FOUND OR dz.finalidade <> v_finalidade THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O tempo para digitar o código acabou. Tente de novo.'));
  END IF;
  IF p_ok IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
      'mensagem', 'O n8n não conseguiu calcular o código (credencial "TOTP Central"). Confira a credencial no n8n.'),
      'telegram', '⚠️ Central RXSync: o nó TOTP do workflow 04 falhou. Confira a credencial "TOTP Central" no n8n.');
  END IF;
  SELECT * INTO a FROM central_acesso WHERE id = 1 FOR UPDATE;
  IF NOT p_ok OR p_passo <= a.ultimo_passo_totp THEN
    IF dz.finalidade = 'primeiro' THEN
      UPDATE central_desafios SET tentativas = tentativas + 1 WHERE id = dz.id;
    ELSE
      UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
    END IF;
    IF p_ok AND p_passo <= a.ultimo_passo_totp THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este código já foi usado. Espere o próximo (30 segundos).'));
    END IF;
    RETURN rx_central_errou('codigo', v_ip, v_nav);
  END IF;
  UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
  UPDATE central_acesso SET ultimo_passo_totp = p_passo, atualizado_em = now() WHERE id = 1;

  IF dz.finalidade = 'entrar' THEN
    s := rx_central_abrir_sessao('codigo', v_ip, v_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');

  ELSIF dz.finalidade = 'primeiro' THEN
    -- Fim do primeiro acesso: autenticador confirmado, 10 códigos de recuperação (mostrados uma vez só) e a sessão.
    FOR i IN 1..10 LOOP
      b := gen_random_bytes(8); v_cod := '';
      FOR k IN 0..7 LOOP v_cod := v_cod || substr(v_letras, (get_byte(b, k) % 32) + 1, 1); END LOOP;
      v_cod := left(v_cod, 4) || '-' || right(v_cod, 4);
      v_codigos := v_codigos || v_cod;
      INSERT INTO central_recuperacao (codigo_hash) VALUES (crypt(v_cod, gen_salt('bf', 10)));
    END LOOP;
    UPDATE central_acesso SET autenticador_em = now(), concluido_em = now(), atualizado_em = now() WHERE id = 1;
    UPDATE central_primeiro_codigo SET usado_em = COALESCE(usado_em, now());
    PERFORM rx_central_registrar('primeiro_acesso_concluido', '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('primeiro', v_ip, v_nav, 'Primeiro acesso concluído. O primeiro acesso agora está desligado.');
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'recuperacao', to_jsonb(v_codigos)),
                              'telegram', s->>'telegram');

  ELSE  -- ligar
    IF dz.sessao_id IS NULL OR NOT EXISTS (SELECT 1 FROM central_sessoes WHERE id = dz.sessao_id AND encerrada_em IS NULL) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
    END IF;
    SELECT valor INTO v_antes FROM central_config WHERE chave = d->>'chave' AND NOT so_por_sql;
    IF NOT FOUND OR COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave ou valor inválido.'));
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = d->>'chave';
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', d->>'chave', 'antes', v_antes, 'depois', d->>'valor'),
                                 v_ip, v_nav, dz.sessao_id);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', d->>'chave', 'antes', v_antes, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || (d->>'chave') || '" de ' || v_antes || ' para ' || (d->>'valor') || '.');
  END IF;
END $$;

-- ============================================================ telas (leitura)

-- Funil por dia: pedidos de demonstração, mini testes, cadastros (teste e contratação) e go-lives.
CREATE OR REPLACE FUNCTION rx_central_funil_dias(p_dias int) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH dias AS (SELECT generate_series(rx_central_hoje() - (p_dias - 1), rx_central_hoje(), interval '1 day')::date AS dia),
  c AS (SELECT * FROM cadastro WHERE COALESCE(btrim(interna), '') <> 'SIM')
  SELECT jsonb_build_object(
    'totais', jsonb_build_object(
      'pedidos_demonstracao', (SELECT count(*) FROM pedidos_demonstracao WHERE (criado_em AT TIME ZONE 'America/Sao_Paulo')::date > rx_central_hoje() - p_dias),
      'mini_testes', (SELECT count(*) FROM mini_teste WHERE (criado_em AT TIME ZONE 'America/Sao_Paulo')::date > rx_central_hoje() - p_dias),
      'mini_testes_com_consulta', (SELECT count(*) FROM mini_teste WHERE agendamento IS NOT NULL AND (criado_em AT TIME ZONE 'America/Sao_Paulo')::date > rx_central_hoje() - p_dias),
      'cadastros_teste', (SELECT count(*) FROM c WHERE rx_central_dia(data_aceite) > rx_central_hoje() - p_dias AND lower(btrim(modalidade)) = 'teste'),
      'cadastros_contratacao', (SELECT count(*) FROM c WHERE rx_central_dia(data_aceite) > rx_central_hoje() - p_dias AND lower(btrim(modalidade)) <> 'teste'),
      'go_lives', (SELECT count(*) FROM c WHERE rx_central_dia(data_golive) > rx_central_hoje() - p_dias)),
    'por_dia', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'dia', d.dia,
        'pedidos', (SELECT count(*) FROM pedidos_demonstracao WHERE (criado_em AT TIME ZONE 'America/Sao_Paulo')::date = d.dia),
        'mini_testes', (SELECT count(*) FROM mini_teste WHERE (criado_em AT TIME ZONE 'America/Sao_Paulo')::date = d.dia),
        'cadastros', (SELECT count(*) FROM c WHERE rx_central_dia(data_aceite) = d.dia),
        'go_lives', (SELECT count(*) FROM c WHERE rx_central_dia(data_golive) = d.dia)) ORDER BY d.dia), '[]') FROM dias d));
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.*, rx_central_nome(c) AS nome, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado,
           btrim(c.status) AS st
      FROM cadastro c WHERE COALESCE(btrim(c.status), '') <> 'Dados apagados' AND COALESCE(btrim(c.interna), '') <> 'SIM'
  ), mes AS (
    SELECT cliente_id, sum(recebidas + enviadas)::int AS n FROM uso_mensagens
     WHERE dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date GROUP BY 1
  ), franquia AS (
    SELECT c.cliente_id, c.nome, COALESCE(m.n, 0) AS usadas,
           COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000) AS franquia
      FROM c LEFT JOIN mes m USING (cliente_id) WHERE c.ligado
  )
  SELECT jsonb_build_object(
    'pendencias', jsonb_build_object(
      'whatsapp_fora', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', w.cliente_id, 'nome', c.nome, 'estado', w.estado, 'desde', w.desde) ORDER BY w.desde), '[]')
                          FROM central_whatsapp w JOIN c USING (cliente_id) WHERE w.estado <> 'open' AND c.ligado),
      'suspensos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(suspenso_em))), '[]')
                      FROM c WHERE btrim(suspenso_em) <> '' AND st NOT IN ('Cancelado')),
      'aviso_atraso', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(inadimplencia_aviso))), '[]')
                         FROM c WHERE btrim(inadimplencia_aviso) <> '' AND btrim(suspenso_em) = ''),
      'onboarding_vencido', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'venceu', rx_central_dia(onboarding_expira))), '[]')
                               FROM c WHERE st = 'Aguardando dados' AND rx_central_dia(onboarding_expira) < rx_central_hoje()),
      'franquia_80', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'usadas', usadas, 'franquia', franquia) ORDER BY usadas::numeric / franquia DESC), '[]')
                        FROM franquia WHERE usadas >= franquia * 0.8),
      'falhas_24h', (SELECT count(*) FROM central_falhas WHERE quando > now() - interval '24 hours'),
      'integracoes_com_erro', (SELECT count(*) FROM integracoes_agenda i JOIN c USING (cliente_id) WHERE i.ativo AND COALESCE(i.ultimo_erro, '') <> ''),
      'avisos_eventos_desistidos_7d', (SELECT count(*) FROM avisos_saida WHERE status = 'desistiu' AND criado_em > now() - interval '7 days'),
      'pedidos_demonstracao_7d', (SELECT count(*) FROM pedidos_demonstracao WHERE criado_em > now() - interval '7 days'),
      'cancelamentos_agendados', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'em', rx_central_dia(cancelar_em))), '[]')
                                    FROM c WHERE rx_central_dia(cancelar_em) IS NOT NULL AND st <> 'Cancelado')
    ),
    'numeros', jsonb_build_object(
      'pagantes_no_ar', (SELECT count(*) FROM c WHERE modal = 'contratado' AND ligado),
      'receita_mensal', (SELECT COALESCE(sum(CASE WHEN lower(btrim(_forma_pagamento)) = 'avista' THEN rx_central_valor(valor_mensal) / 12 ELSE rx_central_valor(valor_mensal) END), 0)::numeric(12,2)
                           FROM c WHERE modal = 'contratado' AND ligado),
      'em_teste', (SELECT count(*) FROM c WHERE modal = 'teste' AND ligado),
      'em_implantacao', (SELECT count(*) FROM c WHERE modal = 'contratado' AND btrim(data_golive) = '' AND st IN ('Pago', 'Aguardando dados', 'Em implantação')),
      'mensagens_hoje', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens WHERE dia = rx_central_hoje()),
      'falhas_hoje', (SELECT count(*) FROM central_falhas WHERE (quando AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()),
      'avisos_hoje', (SELECT count(*) FROM central_avisos WHERE (recebido_em AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()),
      'asaas_ambiente', rx_central_cfg('asaas_ambiente')
    ),
    'funil_30d', rx_central_funil_dias(30),
    'ultimos_avisos', (SELECT COALESCE(jsonb_agg(x ORDER BY x->>'recebido_em' DESC), '[]') FROM (
                         SELECT jsonb_build_object('recebido_em', a.recebido_em, 'categoria', a.categoria, 'tipo', a.tipo, 'cliente_id', a.cliente_id,
                                                   'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = a.cliente_id LIMIT 1)) AS x
                           FROM central_avisos a ORDER BY a.recebido_em DESC LIMIT 10) t)
  );
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_clientes() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH mes AS (
    SELECT cliente_id, sum(recebidas + enviadas)::int AS n FROM uso_mensagens
     WHERE dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date GROUP BY 1)
  SELECT jsonb_build_object('clientes', COALESCE(jsonb_agg(jsonb_build_object(
      'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'plano', btrim(c.plano), 'status', btrim(c.status),
      'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
      'aceite', rx_central_dia(c.data_aceite), 'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim),
      'onboarding', btrim(c.onboarding_status), 'mensagens_mes', COALESCE(m.n, 0),
      'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
      'whatsapp', (SELECT w.estado FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id))
      ORDER BY btrim(c.status) = 'Dados apagados', rx_central_nome(c)), '[]'))
  FROM cadastro c LEFT JOIN mes m USING (cliente_id);
$$;

-- Ficha de uma clínica. Nunca devolve token, CPF, CNPJ, chave ou segredo.
CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  v := jsonb_build_object(
    'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'razao_social', c.razao_social, 'representante', c.representante_nome,
    'email', c.email, 'telefone', c.telefone, 'plano', btrim(c.plano), 'status', btrim(c.status),
    'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
    'valor_mensal', rx_central_valor(c.valor_mensal), 'valor_setup', rx_central_valor(c.valor_setup), 'ciclo', c._ciclo,
    'forma_pagamento', c._forma_pagamento, 'aceite', rx_central_dia(c.data_aceite), 'versao_termos', c.versao_termos,
    'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim), 'onboarding', btrim(c.onboarding_status),
    'onboarding_expira', rx_central_dia(c.onboarding_expira), 'cancelar_em', rx_central_dia(c.cancelar_em),
    'suspenso_em', rx_central_dia(c.suspenso_em), 'aviso_atraso_em', rx_central_dia(c.inadimplencia_aviso),
    'ultimo_pagamento', rx_central_dia(c.asaas_ultimo_pagamento), 'origem', c._origem, 'sistema_gestao', c.sistema_gestao,
    'cidade', btrim(c._cidade) || CASE WHEN btrim(c._uf) <> '' THEN '/' || btrim(c._uf) ELSE '' END,
    'limites', jsonb_build_object('franquia_mensagens', c.franquia_mensagens, 'limitar_franquia', c.limitar_franquia,
                                  'dono_limite_dia', c.dono_limite_dia, 'relac_limite_dia', c.relac_limite_dia),
    'funcoes', jsonb_build_object('documentos', c.func_documentos, 'agendamento', c.func_agendamento, 'briefing', c.func_briefing,
      'lembretes', c.func_lembretes, 'fila', c.func_fila, 'feriados', c.func_feriados, 'reservio', c.func_reservio,
      'regras_linguagem', c.func_regras_linguagem, 'reconhecer', c.func_reconhecer, 'tipo_visita', c.func_tipo_visita,
      'empilhamento', c.func_empilhamento, 'medicos', c.func_medicos, 'preconsulta', c.func_preconsulta,
      'retorno', c.func_retorno, 'reativacao', c.func_reativacao, 'pesquisa', c.pesquisa_ativa,
      'assistente_dono', c.assistente_dono_ativa, 'link_agendamento', c.link_agendamento_ativo),
    'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
    'mensagens_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens WHERE cliente_id = c.cliente_id
                        AND dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date),
    'uso_30d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'recebidas', recebidas, 'enviadas', enviadas) ORDER BY dia), '[]')
                  FROM uso_mensagens WHERE cliente_id = c.cliente_id AND dia > rx_central_hoje() - 30),
    'medicos_ativos', (SELECT count(*) FROM medicos WHERE cliente_id = c.cliente_id AND ativo),
    'whatsapp', (SELECT to_jsonb(w) - 'cliente_id' FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id),
    'integracao', (SELECT jsonb_build_object('plataforma', plataforma, 'ativo', ativo, 'status', status, 'ultima_sync', ultima_sync,
                                             'ultimo_erro', ultimo_erro) FROM integracoes_agenda WHERE cliente_id = c.cliente_id LIMIT 1),
    'chaves_api_ativas', (SELECT count(*) FROM api_chaves WHERE cliente_id = c.cliente_id AND revogada_em IS NULL),
    'avisos_eventos', (SELECT jsonb_build_object('ativo', ativo, 'servidor', substring(url FROM '^https://([^/]+)'), 'atualizado_em', atualizado_em)
                         FROM avisos_destinos WHERE cliente_id = c.cliente_id),
    'ultimos_avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('recebido_em', recebido_em, 'categoria', categoria, 'tipo', tipo) ORDER BY recebido_em DESC), '[]')
                         FROM (SELECT * FROM central_avisos WHERE cliente_id = c.cliente_id ORDER BY recebido_em DESC LIMIT 20) t),
    'pode_reenviar_onboarding', btrim(c.status) = 'Aguardando dados' AND btrim(c.interna) <> 'SIM');
  IF rx_central_cfg('tela_agregados_pacientes') = 'SIM' THEN
    v := v || jsonb_build_object('pacientes', (SELECT count(*) FROM pacientes WHERE cliente_id = c.cliente_id));
  END IF;
  RETURN jsonb_build_object('ok', true, 'cliente', v);
END $$;

-- Dinheiro: as mesmas regras do resumo do dia do workflow 31 (sem a clínica interna e sem cadastros apagados).
-- Atraso detalhado (dias e valor) vem do Asaas e fica no resumo do Telegram; aqui aparecem os avisos de suspensão e as
-- suspensões gravados no cadastro.
CREATE OR REPLACE FUNCTION rx_central_tela_dinheiro() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.*, rx_central_nome(c) AS nome, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado,
           btrim(c.status) AS st, rx_central_valor(c.valor_mensal) AS v,
           CASE WHEN lower(btrim(c._forma_pagamento)) = 'avista' THEN rx_central_valor(c.valor_mensal) / 12 ELSE rx_central_valor(c.valor_mensal) END AS v_mes
      FROM cadastro c WHERE COALESCE(btrim(c.status), '') NOT IN ('Dados apagados', 'Cancelado') AND COALESCE(btrim(c.interna), '') <> 'SIM')
  SELECT jsonb_build_object(
    'asaas_ambiente', rx_central_cfg('asaas_ambiente'),
    'pagantes_no_ar', (SELECT count(*) FROM c WHERE modal = 'contratado' AND ligado),
    'receita_mensal', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM c WHERE modal = 'contratado' AND ligado),
    'em_teste', (SELECT count(*) FROM c WHERE modal = 'teste' AND ligado),
    'em_implantacao', (SELECT count(*) FROM c WHERE modal = 'contratado' AND btrim(data_golive) = '' AND st IN ('Pago', 'Aguardando dados', 'Em implantação')),
    'pagantes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'plano', btrim(plano), 'valor_mensal', v,
                   'valor_no_mes', round(v_mes, 2), 'ciclo', _ciclo, 'forma', _forma_pagamento, 'ultimo_pagamento', rx_central_dia(asaas_ultimo_pagamento))
                   ORDER BY v_mes DESC), '[]') FROM c WHERE modal = 'contratado' AND ligado),
    'testes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'plano', btrim(plano), 'fim_teste', rx_central_dia(trial_fim))
                 ORDER BY rx_central_dia(trial_fim)), '[]') FROM c WHERE modal = 'teste' AND ligado),
    'aviso_atraso', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(inadimplencia_aviso))), '[]')
                       FROM c WHERE btrim(inadimplencia_aviso) <> '' AND btrim(suspenso_em) = ''),
    'suspensos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(suspenso_em))), '[]')
                    FROM c WHERE btrim(suspenso_em) <> ''),
    'cancelamentos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'em', rx_central_dia(cancelar_em))
                        ORDER BY rx_central_dia(cancelar_em)), '[]') FROM c WHERE rx_central_dia(cancelar_em) IS NOT NULL),
    'receita_12_meses', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'receita_mensal', dados->'receita_mensal', 'pagantes', dados->'pagantes_no_ar') ORDER BY dia), '[]')
                           FROM indicadores_dia WHERE dia > rx_central_hoje() - 365 AND extract(day FROM dia + 1) = 1));
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_uso() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH mes AS (
    SELECT cliente_id, sum(recebidas + enviadas)::int AS n FROM uso_mensagens
     WHERE dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date GROUP BY 1),
  c AS (SELECT c.*, rx_central_nome(c) AS nome FROM cadastro c
         WHERE COALESCE(btrim(c.status), '') NOT IN ('Dados apagados', 'Cancelado') AND upper(btrim(c.ativo)) = 'SIM')
  SELECT jsonb_build_object(
    'dia_do_mes', extract(day FROM rx_central_hoje()), 'dias_no_mes', extract(day FROM (date_trunc('month', rx_central_hoje()) + interval '1 month - 1 day')),
    'clinicas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', c.cliente_id, 'nome', c.nome, 'plano', btrim(c.plano),
        'mensagens_mes', COALESCE(m.n, 0), 'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
        'franquia_padrao', btrim(c.franquia_mensagens) = '', 'limitar_franquia', upper(btrim(c.limitar_franquia)) = 'SIM',
        'dono_limite_dia', c.dono_limite_dia, 'relac_limite_dia', c.relac_limite_dia, 'interna', btrim(c.interna) = 'SIM')
        ORDER BY COALESCE(m.n, 0)::numeric / COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000) DESC), '[]')
      FROM c LEFT JOIN mes m USING (cliente_id)),
    'total_30d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'mensagens', n) ORDER BY dia), '[]') FROM (
                    SELECT dia, sum(recebidas + enviadas)::int AS n FROM uso_mensagens WHERE dia > rx_central_hoje() - 30 GROUP BY dia) t));
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_sistema() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'falhas_por_workflow_7d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('workflow', workflow, 'falhas', n, 'ultima', ultima) ORDER BY n DESC), '[]') FROM (
                                 SELECT workflow, count(*) AS n, max(quando) AS ultima FROM central_falhas WHERE quando > now() - interval '7 days' GROUP BY 1) t),
    'ultimas_falhas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('quando', quando, 'workflow', workflow, 'no', no, 'execucao_id', execucao_id) ORDER BY quando DESC), '[]')
                         FROM (SELECT * FROM central_falhas ORDER BY quando DESC LIMIT 20) t),
    'sql_aplicados', (SELECT COALESCE(jsonb_agg(jsonb_build_object('arquivo', arquivo, 'aplicado_em', aplicado_em) ORDER BY aplicado_em DESC), '[]')
                        FROM (SELECT * FROM deploy_sql ORDER BY aplicado_em DESC LIMIT 5) t),
    'ultimo_aviso_recebido', (SELECT max(recebido_em) FROM central_avisos),
    'ultima_foto_indicadores', (SELECT max(criado_em) FROM indicadores_dia),
    'whatsapp', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', w.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = w.cliente_id LIMIT 1),
                   'estado', w.estado, 'desde', w.desde, 'verificado_em', w.verificado_em) ORDER BY w.estado = 'open', w.desde), '[]') FROM central_whatsapp w),
    'integracoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', i.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = i.cliente_id LIMIT 1),
                      'plataforma', i.plataforma, 'ativo', i.ativo, 'status', i.status, 'ultima_sync', i.ultima_sync, 'ultimo_erro', i.ultimo_erro)), '[]')
                      FROM integracoes_agenda i),
    'avisos_eventos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'pendentes', p, 'desistidos_7d', d, 'enviados_7d', e)), '[]') FROM (
                         SELECT cliente_id, count(*) FILTER (WHERE status = 'pendente') AS p,
                                count(*) FILTER (WHERE status = 'desistiu' AND criado_em > now() - interval '7 days') AS d,
                                count(*) FILTER (WHERE status = 'enviado' AND criado_em > now() - interval '7 days') AS e
                           FROM avisos_saida GROUP BY 1) t),
    'github', CASE WHEN rx_central_cfg('tela_sistema_github') = 'SIM'
                   THEN (SELECT jsonb_build_object('dados', dados, 'recebido_em', recebido_em) FROM central_github WHERE id = 1) END);
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_avisos(p_dados jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('avisos', COALESCE(jsonb_agg(jsonb_build_object('recebido_em', a.recebido_em, 'categoria', a.categoria,
           'tipo', a.tipo, 'cliente_id', a.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = a.cliente_id LIMIT 1))
           ORDER BY a.recebido_em DESC), '[]'),
         'por_categoria_7d', (SELECT COALESCE(jsonb_object_agg(categoria, n), '{}') FROM (
           SELECT categoria, count(*) AS n FROM central_avisos WHERE recebido_em > now() - interval '7 days' GROUP BY 1) t))
  FROM (SELECT * FROM central_avisos
         WHERE (COALESCE(p_dados->>'categoria', '') = '' OR categoria = p_dados->>'categoria')
           AND (COALESCE(p_dados->>'cliente_id', '') = '' OR cliente_id = p_dados->>'cliente_id')
         ORDER BY recebido_em DESC LIMIT 200) a;
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_funil() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT rx_central_funil_dias(30) || jsonb_build_object(
    'pedidos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criado_em', criado_em, 'nome', nome, 'clinica', clinica, 'email', email,
                  'telefone', telefone, 'sistema_atual', sistema_atual, 'plano_interesse', plano_interesse) ORDER BY criado_em DESC), '[]')
                  FROM (SELECT * FROM pedidos_demonstracao ORDER BY criado_em DESC LIMIT 50) t));
$$;

-- Fase 2: funil completo (só contagens; nada de telefone do mini teste).
CREATE OR REPLACE FUNCTION rx_central_tela_funil_completo() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (SELECT c.*, rx_central_nome(c) AS nome FROM cadastro c WHERE COALESCE(btrim(c.interna), '') <> 'SIM')
  SELECT jsonb_build_object(
    'funil_90d', rx_central_funil_dias(90),
    'mini_teste_por_origem_90d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'testes', n, 'com_consulta', a) ORDER BY n DESC), '[]') FROM (
       SELECT COALESCE(NULLIF(left(regexp_replace(COALESCE(origem, ''), '^https?://', ''), 60), ''), '(sem origem)') AS o,
              count(*) AS n, count(*) FILTER (WHERE agendamento IS NOT NULL) AS a
         FROM mini_teste WHERE criado_em > now() - interval '90 days' GROUP BY 1 ORDER BY 2 DESC LIMIT 20) t),
    'mini_teste_por_especialidade_90d', (SELECT COALESCE(jsonb_object_agg(especialidade, n), '{}') FROM (
       SELECT especialidade, count(*) AS n FROM mini_teste WHERE criado_em > now() - interval '90 days' GROUP BY 1) t),
    'cadastros_por_origem', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'cadastros', n) ORDER BY n DESC), '[]') FROM (
       SELECT COALESCE(NULLIF(left(btrim(_origem), 60), ''), '(sem origem)') AS o, count(*) AS n FROM c GROUP BY 1) t),
    'testes_que_viraram_contrato', (SELECT count(*) FROM c WHERE lower(btrim(modalidade)) = 'contratado' AND btrim(trial_fim) <> ''),
    'testes_encerrados_sem_contrato', (SELECT count(*) FROM c WHERE lower(btrim(modalidade)) = 'teste' AND btrim(status) IN ('Teste encerrado', 'Dados apagados')),
    'dias_ate_go_live_media', (SELECT round(avg(rx_central_dia(data_golive) - rx_central_dia(data_aceite)), 1) FROM c
                                WHERE rx_central_dia(data_golive) IS NOT NULL AND rx_central_dia(data_aceite) IS NOT NULL),
    'cadastros_parados', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'status', btrim(status),
                            'aceite', rx_central_dia(data_aceite), 'dias', rx_central_hoje() - rx_central_dia(data_aceite)) ORDER BY rx_central_dia(data_aceite)), '[]')
                            FROM c WHERE btrim(data_golive) = '' AND btrim(status) IN ('Pago', 'Aguardando dados', 'Em implantação', 'Aceite registrado')
                              AND rx_central_dia(data_aceite) < rx_central_hoje() - 14),
    'onboarding_vencido', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'venceu', rx_central_dia(onboarding_expira))), '[]')
                             FROM c WHERE btrim(status) = 'Aguardando dados' AND rx_central_dia(onboarding_expira) < rx_central_hoje()));
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_sessoes(p_sessao bigint) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('sessoes', COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criada_em', criada_em, 'ultimo_uso_em', ultimo_uso_em,
           'expira_em', LEAST(expira_em, ultimo_uso_em + interval '30 minutes'), 'ip', ip, 'navegador', navegador, 'como', como,
           'esta', id = p_sessao) ORDER BY criada_em DESC), '[]'),
         'recuperacao_restam', (SELECT count(*) FROM central_recuperacao WHERE usado_em IS NULL))
  FROM central_sessoes WHERE encerrada_em IS NULL AND expira_em > now() AND ultimo_uso_em > now() - interval '30 minutes';
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_registro() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('registro', COALESCE(jsonb_agg(jsonb_build_object('id', id, 'quando', quando, 'evento', evento, 'detalhe', detalhe,
           'ip', ip, 'navegador', navegador, 'sessao_id', sessao_id, 'desfeito_em', desfeito_em) ORDER BY quando DESC), '[]'))
  FROM (SELECT * FROM central_registro ORDER BY quando DESC LIMIT 300) t;
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_chaves_api() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('chaves', COALESCE(jsonb_agg(jsonb_build_object('id', k.id, 'cliente_id', k.cliente_id,
           'nome_clinica', (SELECT rx_central_nome(c) FROM cadastro c WHERE c.cliente_id = k.cliente_id LIMIT 1),
           'prefixo', k.prefixo, 'nome', k.nome, 'criada_em', k.criada_em, 'revogada_em', k.revogada_em, 'ultimo_uso_em', k.ultimo_uso_em,
           'limite_minuto', k.limite_minuto, 'limite_dia', k.limite_dia,
           'uso_7d', (SELECT COALESCE(jsonb_object_agg(resultado, n), '{}') FROM (
                        SELECT resultado, count(*) AS n FROM api_uso u WHERE u.chave_id = k.id AND u.criado_em > now() - interval '7 days' GROUP BY 1) t))
           ORDER BY k.revogada_em IS NOT NULL, k.criada_em DESC), '[]'),
         'chaves_desconhecidas_7d', (SELECT count(*) FROM api_uso WHERE chave_id IS NULL AND criado_em > now() - interval '7 days'))
  FROM api_chaves k;
$$;

-- Agregados de pacientes: só contagens e médias por clínica. DESLIGADA até a análise jurídica do Jean (DEC-057).
CREATE OR REPLACE FUNCTION rx_central_tela_agregados() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('clinicas', COALESCE(jsonb_agg(jsonb_build_object('cliente_id', c.cliente_id, 'nome', rx_central_nome(c),
      'pacientes', (SELECT count(*) FROM pacientes p WHERE p.cliente_id = c.cliente_id),
      'consultas_30d_ia', (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = c.cliente_id AND a.criado_por = 'ia' AND a.criado_em > now() - interval '30 days'),
      'consultas_30d_equipe', (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = c.cliente_id AND a.criado_por = 'manual' AND a.criado_em > now() - interval '30 days'),
      'lista_espera_ativa', (SELECT count(*) FROM fila_espera f WHERE f.cliente_id = c.cliente_id AND f.status IN ('aguardando', 'oferecida')),
      'documentos_30d', (SELECT count(*) FROM documentos_recebidos d WHERE d.cliente_id = c.cliente_id AND d.recebido_em > now() - interval '30 days'),
      'preconsulta_30d', (SELECT count(*) FROM respostas_preconsulta r WHERE r.cliente_id = c.cliente_id AND r.respondido_em > now() - interval '30 days'),
      'pesquisa_nota_media_90d', (SELECT round(avg(a.pesquisa_nota), 1) FROM agendamentos a WHERE a.cliente_id = c.cliente_id AND a.pesquisa_nota IS NOT NULL
                                    AND a.pesquisa_respondida_em > now() - interval '90 days'),
      'relacionamento_30d', (SELECT count(*) FROM relacionamento_envios e WHERE e.cliente_id = c.cliente_id AND e.enviado_em > now() - interval '30 days'))
      ORDER BY rx_central_nome(c)), '[]'))
  FROM cadastro c WHERE COALESCE(btrim(c.status), '') NOT IN ('Dados apagados') AND upper(btrim(c.ativo)) = 'SIM';
$$;

-- ============================================================ edições (fase 3, desligadas no começo)

CREATE OR REPLACE FUNCTION rx_central_editar(p_acao text, p_dados jsonb, p_sessao bigint, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); c cadastro; v_antes jsonb; v_depois jsonb; v_id bigint; v_txt text; v_n int; k api_chaves;
  rg central_registro;
BEGIN
  IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Digite CONFIRMAR para confirmar.'));
  END IF;

  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'aviso_destino_definir', 'aviso_destino_desligar') THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = d->>'cliente_id' ORDER BY row_number LIMIT 1;
    IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  END IF;

  IF p_acao = 'editar_limites' THEN
    IF rx_central_cfg('editar_limites') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    IF COALESCE(d->>'franquia_mensagens', '') !~ '^\d{0,7}$' OR COALESCE(d->>'dono_limite_dia', '') !~ '^\d{0,4}$'
       OR COALESCE(d->>'limitar_franquia', '') NOT IN ('', 'SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Use só números (ou vazio) e SIM/NAO.'));
    END IF;
    v_antes := jsonb_build_object('franquia_mensagens', c.franquia_mensagens, 'limitar_franquia', c.limitar_franquia, 'dono_limite_dia', c.dono_limite_dia);
    v_depois := jsonb_build_object('franquia_mensagens', COALESCE(d->>'franquia_mensagens', ''), 'limitar_franquia', COALESCE(d->>'limitar_franquia', ''),
                                   'dono_limite_dia', COALESCE(d->>'dono_limite_dia', ''));
    UPDATE cadastro SET franquia_mensagens = v_depois->>'franquia_mensagens', limitar_franquia = v_depois->>'limitar_franquia',
                        dono_limite_dia = v_depois->>'dono_limite_dia', atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
     WHERE cliente_id = c.cliente_id;
    v_id := rx_central_registrar('edicao_limites', jsonb_build_object('cliente_id', c.cliente_id, 'antes', v_antes, 'depois', v_depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', v_antes, 'depois', v_depois, 'registro_id', v_id, 'pode_desfazer', true),
      'telegram', '✏️ Central RXSync: limites de ' || rx_central_nome(c) || ' (' || c.cliente_id || ') mudaram.');

  ELSIF p_acao = 'reenviar_onboarding' THEN
    -- Volta a clínica ao estado que o workflow 20 (ou o pagamento, no 30) deixa: "Em teste" ou "Pago", sem token. O
    -- workflow 21 gera um link novo (o antigo deixa de valer) e manda o e-mail em até 10 minutos.
    IF rx_central_cfg('editar_onboarding') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    IF btrim(c.status) <> 'Aguardando dados' OR btrim(c.interna) = 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só dá para reenviar quando a clínica está em "Aguardando dados".'));
    END IF;
    v_antes := jsonb_build_object('status', c.status, 'onboarding_status', c.onboarding_status, 'onboarding_expira', c.onboarding_expira, 'tinha_link', btrim(c.token_onboarding) <> '');
    v_txt := CASE WHEN lower(btrim(c.modalidade)) = 'teste' THEN 'Em teste' ELSE 'Pago' END;
    UPDATE cadastro SET status = v_txt, token_onboarding = '', onboarding_status = 'Nao enviado', onboarding_expira = '',
                        atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
     WHERE cliente_id = c.cliente_id;
    v_depois := jsonb_build_object('status', v_txt, 'onboarding_status', 'Nao enviado', 'onboarding_expira', '', 'tinha_link', false);
    v_id := rx_central_registrar('reenvio_onboarding', jsonb_build_object('cliente_id', c.cliente_id, 'antes', v_antes, 'depois', v_depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', v_antes, 'depois', v_depois, 'registro_id', v_id, 'pode_desfazer', false,
        'mensagem', 'Pronto. O workflow 21 manda o link novo em até 10 minutos; o link antigo deixou de valer.'),
      'telegram', '✏️ Central RXSync: onboarding de ' || rx_central_nome(c) || ' (' || c.cliente_id || ') será reenviado.');

  ELSIF p_acao = 'chave_api_criar' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    v_txt := rx_api_chave_criar(c.cliente_id, left(COALESCE(d->>'nome', ''), 60));
    v_id := rx_central_registrar('chave_api_criada', jsonb_build_object('cliente_id', c.cliente_id, 'prefixo', left(v_txt, 10), 'nome', d->>'nome'), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', v_txt, 'prefixo', left(v_txt, 10), 'registro_id', v_id, 'pode_desfazer', true,
        'mensagem', 'Copie a chave agora: ela não aparece de novo.'),
      'telegram', '🔑 Central RXSync: chave da API criada para ' || rx_central_nome(c) || ' (' || left(v_txt, 10) || '…).');

  ELSIF p_acao = 'chave_api_revogar' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    SELECT * INTO k FROM api_chaves WHERE id = NULLIF(d->>'id', '')::bigint;
    IF NOT FOUND OR k.revogada_em IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave não encontrada ou já revogada.')); END IF;
    v_n := rx_api_chave_revogar(k.prefixo);
    v_id := rx_central_registrar('chave_api_revogada', jsonb_build_object('cliente_id', k.cliente_id, 'prefixo', k.prefixo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'revogadas', v_n, 'registro_id', v_id, 'pode_desfazer', false),
      'telegram', '🔑 Central RXSync: chave da API ' || k.prefixo || '… revogada (' || k.cliente_id || ').');

  ELSIF p_acao = 'aviso_destino_definir' THEN
    IF rx_central_cfg('editar_avisos_eventos') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    SELECT jsonb_build_object('servidor', substring(url FROM '^https://([^/]+)'), 'ativo', ativo) INTO v_antes FROM avisos_destinos WHERE cliente_id = c.cliente_id;
    v_txt := rx_aviso_destino_definir(c.cliente_id, d->>'url');
    v_depois := jsonb_build_object('servidor', substring(btrim(d->>'url') FROM '^https://([^/]+)'), 'ativo', true);
    v_id := rx_central_registrar('avisos_eventos_destino', jsonb_build_object('cliente_id', c.cliente_id, 'antes', v_antes, 'depois', v_depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'segredo', v_txt, 'antes', v_antes, 'depois', v_depois, 'registro_id', v_id, 'pode_desfazer', false,
        'mensagem', 'Copie o segredo agora e passe ao sistema da clínica: ele não aparece de novo.'),
      'telegram', '📡 Central RXSync: endereço dos avisos de eventos de ' || rx_central_nome(c) || ' definido (' || COALESCE(v_depois->>'servidor', '?') || ').');

  ELSIF p_acao = 'aviso_destino_desligar' THEN
    IF rx_central_cfg('editar_avisos_eventos') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    IF NOT rx_aviso_destino_desligar(c.cliente_id) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os avisos dessa clínica já estavam desligados.'));
    END IF;
    v_id := rx_central_registrar('avisos_eventos_desligados', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pode_desfazer', false,
        'mensagem', 'Desligado. Para ligar de novo, defina o endereço (gera um segredo novo).'),
      'telegram', '📡 Central RXSync: avisos de eventos de ' || rx_central_nome(c) || ' desligados.');

  ELSIF p_acao = 'desfazer' THEN
    SELECT * INTO rg FROM central_registro WHERE id = NULLIF(d->>'registro_id', '')::bigint FOR UPDATE;
    IF NOT FOUND OR rg.desfeito_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Nada para desfazer.'));
    END IF;
    IF rg.evento = 'edicao_limites' AND rx_central_cfg('editar_limites') = 'SIM' THEN
      UPDATE cadastro SET franquia_mensagens = rg.detalhe#>>'{antes,franquia_mensagens}', limitar_franquia = rg.detalhe#>>'{antes,limitar_franquia}',
                          dono_limite_dia = rg.detalhe#>>'{antes,dono_limite_dia}' WHERE cliente_id = rg.detalhe->>'cliente_id';
    ELSIF rg.evento = 'chave_api_criada' AND rx_central_cfg('editar_chaves_api') = 'SIM' THEN
      PERFORM rx_api_chave_revogar(rg.detalhe->>'prefixo');
    ELSE
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta edição não pode ser desfeita.'));
    END IF;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    v_id := rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento, 'cliente_id', rg.detalhe->>'cliente_id'), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '↩️ Central RXSync: edição desfeita (' || rg.evento || ', ' || COALESCE(rg.detalhe->>'cliente_id', '') || ').');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- ============================================================ a função que o workflow 04 chama

-- Todas as ações sem o código de 6 dígitos. Devolve {resposta, telegram?}. A lista de ações é fechada (a mesma do
-- "Porteiro" do 04; o verificar.mjs confere).
CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_cod text; v_tela text; r jsonb; pc central_primeiro_codigo;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_desafio text;
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'primeiro_acesso', a.concluido_em IS NULL,
                                                             'falta_autenticador', a.senha_hash IS NOT NULL AND a.concluido_em IS NULL));

  ELSIF p_acao = 'primeiro_pedir' THEN
    IF a.concluido_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O primeiro acesso já foi feito.'));
    END IF;
    IF (SELECT count(*) FROM central_primeiro_codigo WHERE criado_em > now() - interval '1 hour') >= 3 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram pedidos 3 códigos nesta hora. Espere um pouco.'));
    END IF;
    v_cod := lpad(((('x' || rx_central_sorteio(4))::bit(32)::bigint) % 100000000)::text, 8, '0');
    UPDATE central_primeiro_codigo SET usado_em = now() WHERE usado_em IS NULL;   -- só o último vale
    INSERT INTO central_primeiro_codigo (codigo_hash, expira_em) VALUES (crypt(v_cod, gen_salt('bf', 8)), now() + interval '10 minutes');
    PERFORM rx_central_registrar('primeiro_codigo_pedido', '{}', v_ip, v_nav, NULL);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Mandei o código pelo Telegram. Ele vale 10 minutos.'),
      'telegram', '🔐 Central RXSync: código de primeiro acesso ' || v_cod || ' (vale 10 minutos).' || E'\n'
        || 'Pedido de ' || COALESCE(NULLIF(v_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(v_ip, ''), '?')
        || E'\n\n' || 'Se não foi você, ignore: sem o código ninguém entra.');

  ELSIF p_acao = 'primeiro_senha' THEN
    IF a.concluido_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O primeiro acesso já foi feito.'));
    END IF;
    IF rx_central_bloqueado_ate(v_ip) IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Muitas tentativas erradas. Espere 15 minutos.'));
    END IF;
    SELECT * INTO pc FROM central_primeiro_codigo WHERE usado_em IS NULL AND expira_em > now() ORDER BY id DESC LIMIT 1 FOR UPDATE;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Código vencido. Peça outro.'));
    END IF;
    IF crypt(COALESCE(d->>'codigo', ''), pc.codigo_hash) <> pc.codigo_hash THEN
      UPDATE central_primeiro_codigo SET tentativas = tentativas + 1, usado_em = CASE WHEN tentativas + 1 >= 5 THEN now() END WHERE id = pc.id;
      RETURN rx_central_errou('primeiro_codigo', v_ip, v_nav);
    END IF;
    IF length(COALESCE(d->>'senha', '')) < 12 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 12 caracteres.'));
    END IF;
    UPDATE central_primeiro_codigo SET usado_em = now() WHERE id = pc.id;
    UPDATE central_acesso SET senha_hash = crypt(d->>'senha', gen_salt('bf', 12)), atualizado_em = now() WHERE id = 1;
    PERFORM rx_central_registrar('primeiro_senha_criada', '{}', v_ip, v_nav, NULL);
    v_desafio := rx_central_novo_desafio('primeiro', 30, NULL);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', v_desafio,
      'mensagem', 'Senha criada. Agora configure o código de 6 dígitos (30 minutos).'));
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  ELSIF p_acao = 'config' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'chaves', (SELECT jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'descricao', descricao, 'fase', fase, 'so_por_sql', so_por_sql) ORDER BY fase, chave) FROM central_config),
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao),
      'recuperacao_restam', (SELECT count(*) FROM central_recuperacao WHERE usado_em IS NULL)));
  END IF;

  -- Edições (fase 3)
  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'chave_api_revogar', 'aviso_destino_definir',
                'aviso_destino_desligar', 'desfazer') THEN
    BEGIN
      RETURN rx_central_editar(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Telas (leitura)
  v_tela := CASE p_acao WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
    WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
    WHEN 'funil' THEN 'tela_funil' WHEN 'sessoes' THEN 'tela_sessoes' WHEN 'funil_completo' THEN 'tela_funil_completo'
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes' END;
  IF v_tela IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF rx_central_cfg(v_tela) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_tela, 'mensagem', 'Esta tela está desligada.'));
  END IF;
  r := CASE p_acao
    WHEN 'inicio' THEN rx_central_tela_inicio()
    WHEN 'clientes' THEN rx_central_tela_clientes()
    WHEN 'cliente' THEN rx_central_tela_cliente(d->>'cliente_id')
    WHEN 'dinheiro' THEN rx_central_tela_dinheiro()
    WHEN 'uso' THEN rx_central_tela_uso()
    WHEN 'sistema' THEN rx_central_tela_sistema()
    WHEN 'avisos' THEN rx_central_tela_avisos(d)
    WHEN 'funil' THEN rx_central_tela_funil()
    WHEN 'sessoes' THEN rx_central_tela_sessoes(v_sessao)
    WHEN 'funil_completo' THEN rx_central_tela_funil_completo()
    WHEN 'registro' THEN rx_central_tela_registro()
    WHEN 'chaves_api' THEN rx_central_tela_chaves_api()
    WHEN 'agregados' THEN rx_central_tela_agregados() END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;

-- ============================================================ gravações dos outros workflows

-- Workflow 02: um aviso que passou pelo Telegram (só categoria, tipo e clínica; nunca o texto).
CREATE OR REPLACE FUNCTION rx_central_aviso_gravar(p_categoria text, p_tipo text, p_cliente text) RETURNS boolean LANGUAGE sql AS $$
  INSERT INTO central_avisos (categoria, tipo, cliente_id)
  VALUES (left(COALESCE(NULLIF(p_categoria, ''), 'sistema'), 20), left(COALESCE(NULLIF(p_tipo, ''), 'outro'), 60), left(COALESCE(p_cliente, ''), 40))
  RETURNING true;
$$;

-- Workflow 01: uma falha (sem a mensagem de erro).
CREATE OR REPLACE FUNCTION rx_central_falha_gravar(p_workflow text, p_no text, p_execucao text) RETURNS boolean LANGUAGE sql AS $$
  INSERT INTO central_falhas (workflow, no, execucao_id) VALUES (left(COALESCE(p_workflow, ''), 120), left(COALESCE(p_no, ''), 120), left(COALESCE(p_execucao, ''), 40))
  RETURNING true;
$$;

-- Workflow 41: um pedido de demonstração. No máximo 30 por hora (o formulário é público); o resto não é gravado (o
-- Telegram sai do mesmo jeito).
CREATE OR REPLACE FUNCTION rx_central_pedido_gravar(p jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  IF (SELECT count(*) FROM pedidos_demonstracao WHERE criado_em > now() - interval '1 hour') >= 30 THEN RETURN false; END IF;
  INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, sistema_atual, plano_interesse)
  VALUES (left(COALESCE(p->>'nome', ''), 120), left(COALESCE(p->>'clinica', ''), 120), left(lower(COALESCE(p->>'email', '')), 160),
          left(regexp_replace(COALESCE(p->>'telefone', ''), '\D', '', 'g'), 20), left(COALESCE(p->>'sistema_atual', ''), 60),
          left(COALESCE(p->>'plano_interesse', ''), 60));
  RETURN true;
END $$;

-- Workflow 05: estado do WhatsApp. "desde" muda só quando o estado muda. Clínicas fora da lista saem.
CREATE OR REPLACE FUNCTION rx_central_whatsapp_gravar(p_lista jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE e jsonb; n int := 0;
BEGIN
  FOR e IN SELECT * FROM jsonb_array_elements(COALESCE(p_lista, '[]')) LOOP
    INSERT INTO central_whatsapp (cliente_id, estado) VALUES (e->>'cliente_id', left(COALESCE(e->>'estado', 'desconhecido'), 20))
    ON CONFLICT (cliente_id) DO UPDATE SET
      desde = CASE WHEN central_whatsapp.estado = EXCLUDED.estado THEN central_whatsapp.desde ELSE now() END,
      estado = EXCLUDED.estado, verificado_em = now();
    n := n + 1;
  END LOOP;
  DELETE FROM central_whatsapp WHERE cliente_id NOT IN (SELECT e2->>'cliente_id' FROM jsonb_array_elements(COALESCE(p_lista, '[]')) e2);
  RETURN n;
END $$;

-- Workflow 05: foto do GitHub mandada pela Action.
CREATE OR REPLACE FUNCTION rx_central_github_gravar(p jsonb) RETURNS boolean LANGUAGE sql AS $$
  INSERT INTO central_github (id, dados, recebido_em) VALUES (1, COALESCE(p, '{}'), now())
  ON CONFLICT (id) DO UPDATE SET dados = EXCLUDED.dados, recebido_em = now()
  RETURNING true;
$$;

-- Workflow 05: foto diária dos indicadores (só números).
CREATE OR REPLACE FUNCTION rx_central_foto_dia() RETURNS date LANGUAGE plpgsql AS $$
DECLARE i jsonb := rx_central_tela_inicio(); f jsonb := rx_central_funil_dias(1);
BEGIN
  INSERT INTO indicadores_dia (dia, dados) VALUES (rx_central_hoje(), (i->'numeros') - 'asaas_ambiente' || jsonb_build_object(
    'clientes_por_status', (SELECT jsonb_object_agg(s, n) FROM (SELECT COALESCE(NULLIF(btrim(status), ''), '(vazio)') AS s, count(*) AS n
                              FROM cadastro WHERE COALESCE(btrim(interna), '') <> 'SIM' GROUP BY 1) t),
    'funil_do_dia', f->'totais',
    'avisos_por_categoria', (SELECT COALESCE(jsonb_object_agg(categoria, n), '{}') FROM (SELECT categoria, count(*) AS n FROM central_avisos
                               WHERE (recebido_em AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje() GROUP BY 1) t),
    'whatsapp_fora', (SELECT count(*) FROM central_whatsapp WHERE estado <> 'open')))
  ON CONFLICT (dia) DO UPDATE SET dados = EXCLUDED.dados, criado_em = now();
  RETURN rx_central_hoje();
END $$;

-- Workflow 03: prazos de guarda da Central (DEC-053).
CREATE OR REPLACE FUNCTION rx_central_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'; n int;
BEGIN
  DELETE FROM central_registro WHERE quando < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('registro', n);
  DELETE FROM central_avisos WHERE recebido_em < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos', n);
  DELETE FROM central_falhas WHERE quando < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('falhas', n);
  DELETE FROM pedidos_demonstracao WHERE criado_em < now() - interval '180 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_demonstracao', n);
  DELETE FROM indicadores_dia WHERE dia < rx_central_hoje() - interval '25 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('indicadores', n);
  DELETE FROM central_desafios WHERE expira_em < now() - interval '1 day';
  DELETE FROM central_primeiro_codigo WHERE expira_em < now() - interval '1 day';
  -- Sessões: a linha sai 30 dias depois do fim (a entrada e a saída continuam no registro, 12 meses).
  DELETE FROM central_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '30 minutes')) < now() - interval '30 days';
  RETURN r;
END $$;

-- Desbloqueio de emergência: SÓ por um SQL novo num PR (nunca pelo 04). Apaga senha, códigos de recuperação e sessões e
-- libera um novo primeiro acesso (com código pelo Telegram). O segredo do autenticador fica na credencial do n8n: no
-- novo primeiro acesso, cole a chave nova nela.
CREATE OR REPLACE FUNCTION rx_central_reiniciar() RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  UPDATE central_acesso SET senha_hash = NULL, autenticador_em = NULL, concluido_em = NULL, atualizado_em = now() WHERE id = 1;
  UPDATE central_recuperacao SET usado_em = now() WHERE usado_em IS NULL;
  UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'reinicio' WHERE encerrada_em IS NULL;
  UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;
  PERFORM rx_central_registrar('reinicio_por_sql', '{}', '', 'SQL', NULL);
  RETURN true;
END $$;
