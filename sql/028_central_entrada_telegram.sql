-- RXSync: Central RXSync, entrada simplificada (DEC-062, substitui a DEC-054).
-- O que é:
--   1) sai a entrada antiga (senha + código do app Senhas, nó TOTP do workflow 04, credencial "TOTP Central", 10 códigos
--      de recuperação e primeiro acesso com código de 8 dígitos): saem as tabelas central_primeiro_codigo e
--      central_recuperacao (vazias: a entrada antiga nunca foi usada) e as colunas do autenticador em central_acesso;
--   2) entra a entrada nova: e-mail (só o nome de usuário, conferido aqui contra central_acesso.usuario) + senha (bcrypt,
--      mínimo 12 caracteres) + código de 6 dígitos sorteado aqui e mandado pelo workflow 04 DIRETO no chat particular do
--      Jean com o bot (nunca pelo 02). O código vale 10 minutos, uma vez só, 5 erros no máximo, e só funciona junto com o
--      desafio que fica na aba que pediu. O banco guarda só o bcrypt do código e o SHA-256 do desafio;
--   3) primeira senha e "Esqueci a senha" pelo mesmo código no Telegram (finalidade "senha"), com limites: 1 pedido por
--      minuto, 3 por hora e 10 por dia; suspenso por 24 horas depois de 3 códigos perdidos (5 erros cada). Nesse caminho o
--      Telegram é um fator só (DEC-062). Senha nova encerra todas as sessões e já entra;
--   4) ligar ou desligar uma chave passa a ser uma ação direta com "CONFIRMAR" (sem código), com aviso no Telegram. A
--      chave tela_agregados_pacientes continua recusada (só por SQL num PR, DEC-057).
-- Quem usa: workflow 04 (rx_central, rx_central_preparar, rx_central_envio) e 03 (rx_central_limpar).
-- Pode rodar de novo sem problema: só IF EXISTS / IF NOT EXISTS, CREATE OR REPLACE FUNCTION e UPDATE que não sobrescreve
-- o usuário já gravado. Na primeira vez, para (e não muda nada) se a entrada antiga tiver sido usada: senha, sessão,
-- código de primeiro acesso ou código de recuperação gravados.
-- Desbloqueio de emergência (sem acesso ao Telegram): um SQL novo num PR com SELECT rx_central_reiniciar(); — apaga a
-- senha e encerra as sessões; a senha nova se cria de novo pelo código no Telegram.
SET client_min_messages = warning;

-- ============================================================ conferência: a entrada antiga nunca foi usada

DO $$
DECLARE t text; v_tem boolean;
BEGIN
  -- Consulta montada aqui (EXECUTE) porque, ao rodar de novo, as duas tabelas já não existem.
  FOREACH t IN ARRAY ARRAY['central_primeiro_codigo', 'central_recuperacao'] LOOP
    IF to_regclass(t) IS NOT NULL THEN
      EXECUTE format('SELECT EXISTS (SELECT 1 FROM %I)', t) INTO v_tem;
      IF v_tem THEN RAISE EXCEPTION 'sql/028: % não está vazia (a entrada antiga foi usada). Nada foi mudado.', t; END IF;
    END IF;
  END LOOP;
  -- Só na primeira vez (a coluna concluido_em sai neste arquivo).
  IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'central_acesso' AND column_name = 'concluido_em') THEN
    IF EXISTS (SELECT 1 FROM central_acesso WHERE senha_hash IS NOT NULL) OR EXISTS (SELECT 1 FROM central_sessoes) THEN
      RAISE EXCEPTION 'sql/028: já existe senha ou sessão da entrada antiga. Nada foi mudado.';
    END IF;
  END IF;
END $$;

-- ============================================================ funções que saem

DROP FUNCTION IF EXISTS rx_central_concluir(text, text, boolean, bigint, jsonb, text, text);  -- conferia o código do nó TOTP
DROP FUNCTION IF EXISTS rx_central_novo_desafio(text, int, bigint);                         -- trocada por rx_central_novo_codigo

-- ============================================================ tabelas

DROP TABLE IF EXISTS central_primeiro_codigo;   -- código de 8 dígitos do primeiro acesso: o primeiro acesso agora é "Criar senha"
DROP TABLE IF EXISTS central_recuperacao;       -- códigos de recuperação: sem app autenticador, não há o que recuperar

-- Acesso do administrador (uma linha só). Sem senha = "Criar senha" liberado (pelo código no Telegram).
ALTER TABLE central_acesso
  ADD COLUMN IF NOT EXISTS usuario          text NOT NULL DEFAULT '',  -- e-mail do administrador (nome de usuário; só muda por SQL num PR)
  ADD COLUMN IF NOT EXISTS senha_trocada_em timestamptz,               -- última vez que a senha foi criada ou trocada
  DROP COLUMN IF EXISTS autenticador_em,
  DROP COLUMN IF EXISTS concluido_em,
  DROP COLUMN IF EXISTS ultimo_passo_totp;
COMMENT ON COLUMN central_acesso.usuario IS 'E-mail do administrador, usado só como nome de usuário (DEC-062). Muda só por SQL num PR.';
COMMENT ON COLUMN central_acesso.senha_trocada_em IS 'Última vez que a senha foi criada ou trocada pelo código no Telegram.';
COMMENT ON COLUMN central_acesso.senha_hash IS 'bcrypt da senha (crypt, custo 12). Vazio = "Criar senha" liberado.';
UPDATE central_acesso SET usuario = 'jean@rxsync.com.br', atualizado_em = now() WHERE id = 1 AND usuario = '';

-- Desafio + código: o desafio fica na aba que pediu; o código vai só para o Telegram. Os dois juntos entram ou trocam a senha.
ALTER TABLE central_desafios
  ADD COLUMN IF NOT EXISTS codigo_hash text NOT NULL DEFAULT '',     -- bcrypt do código de 6 dígitos (o código não é guardado)
  DROP COLUMN IF EXISTS sessao_id;                                   -- era da finalidade "ligar" (agora sem código)
DELETE FROM central_desafios WHERE codigo_hash = '';                 -- desafios da entrada antiga (sem código), se houver
COMMENT ON COLUMN central_desafios.codigo_hash IS 'bcrypt do código de 6 dígitos mandado no Telegram (DEC-062).';
COMMENT ON COLUMN central_desafios.finalidade IS 'entrar (depois da senha certa) ou senha (criar ou trocar a senha).';
COMMENT ON COLUMN central_desafios.expira_em IS 'criado_em + 10 minutos.';
COMMENT ON COLUMN central_desafios.tentativas IS 'Códigos errados digitados contra ele (no 5º, o código se perde).';
COMMENT ON COLUMN central_sessoes.como IS 'telegram (senha + código) ou senha_nova (criou ou trocou a senha).';
COMMENT ON COLUMN central_sessoes.motivo_fim IS 'sair, sair_todos, encerrada, expirou, senha_nova ou reinicio.';

-- ============================================================ funções de apoio

-- Tentativa errada: anota e diz se o bloqueio começou agora (para avisar uma vez só no Telegram). DEC-058.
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
             || E'\n\n' || 'Se não foi você, a senha pode ter vazado: troque-a em "Esqueci a senha".');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'E-mail, senha ou código não conferem.'));
END $$;

-- Resposta de bloqueio (NULL = livre).
CREATE OR REPLACE FUNCTION rx_central_resposta_bloqueio(p_ip text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v_ate timestamptz := rx_central_bloqueado_ate(p_ip);
BEGIN
  IF v_ate IS NULL THEN RETURN NULL; END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
    'mensagem', 'Entrada bloqueada até ' || to_char(v_ate AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') || '.'));
END $$;

-- Novo código: cancela o anterior da mesma finalidade (só o último vale), sorteia o desafio (fica na aba) e o código de
-- 6 dígitos (vai só para o Telegram), guarda só os resumos e anota o pedido. Devolve {desafio, codigo} em claro.
CREATE OR REPLACE FUNCTION rx_central_novo_codigo(p_finalidade text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_desafio text := rx_central_sorteio(24);
  v_cod text := lpad(((('x' || rx_central_sorteio(4))::bit(32)::bigint) % 1000000)::text, 6, '0');
BEGIN
  UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL AND finalidade = p_finalidade;
  INSERT INTO central_desafios (hash, finalidade, codigo_hash, expira_em)
  VALUES (rx_central_sha(v_desafio), p_finalidade, crypt(v_cod, gen_salt('bf', 8)), now() + interval '10 minutes');
  PERFORM rx_central_registrar('codigo_pedido', jsonb_build_object('finalidade', p_finalidade), p_ip, p_nav, NULL);
  RETURN jsonb_build_object('desafio', v_desafio, 'codigo', v_cod);
END $$;

-- Limites de "Criar senha" / "Esqueci a senha" (DEC-062): devolve a mensagem de recusa ou NULL (pode pedir).
-- 1 pedido por minuto, 3 por hora, 10 por dia; suspenso por 24 horas depois de 3 códigos perdidos (5 erros cada).
CREATE OR REPLACE FUNCTION rx_central_senha_limite() RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE v_ate timestamptz; n_min int; n_hora int; n_dia int;
BEGIN
  SELECT CASE WHEN count(*) >= 3 THEN max(quando) + interval '24 hours' END INTO v_ate
    FROM central_registro WHERE evento = 'codigo_perdido' AND detalhe->>'finalidade' = 'senha' AND quando > now() - interval '24 hours';
  IF v_ate IS NOT NULL THEN
    RETURN '"Esqueci a senha" está suspenso até ' || to_char(v_ate AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI')
      || ' (3 códigos perdidos por erro).';
  END IF;
  SELECT count(*) FILTER (WHERE quando > now() - interval '1 minute'), count(*) FILTER (WHERE quando > now() - interval '1 hour'), count(*)
    INTO n_min, n_hora, n_dia
    FROM central_registro WHERE evento = 'codigo_pedido' AND detalhe->>'finalidade' = 'senha' AND quando > now() - interval '1 day';
  IF n_min >= 1 THEN RETURN 'Espere 1 minuto para pedir outro código.'; END IF;
  IF n_hora >= 3 THEN RETURN 'Já foram pedidos 3 códigos nesta hora. Espere um pouco.'; END IF;
  IF n_dia >= 10 THEN RETURN 'Já foram pedidos 10 códigos hoje. Tente amanhã.'; END IF;
  RETURN NULL;
END $$;

-- Confere desafio + código. Devolve NULL se conferiu (e gasta o código) ou a resposta de recusa.
-- Código errado conta como tentativa errada (DEC-058); no 5º erro o código se perde (e, na finalidade "senha", conta
-- para a suspensão de 24 horas).
CREATE OR REPLACE FUNCTION rx_central_codigo_conferir(p_finalidade text, p_desafio text, p_codigo text, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE dz central_desafios; r jsonb; v_cod text := regexp_replace(COALESCE(p_codigo, ''), '\D', '', 'g');
BEGIN
  r := rx_central_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  SELECT * INTO dz FROM central_desafios WHERE hash = rx_central_sha(p_desafio) AND finalidade = p_finalidade FOR UPDATE;
  IF NOT FOUND OR dz.usado_em IS NOT NULL OR dz.expira_em <= now() THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true,
      'mensagem', 'Este código venceu ou já foi usado. Peça outro.'));
  END IF;
  IF v_cod !~ '^\d{6}$' OR crypt(v_cod, dz.codigo_hash) <> dz.codigo_hash THEN
    UPDATE central_desafios SET tentativas = tentativas + 1, usado_em = CASE WHEN tentativas + 1 >= 5 THEN now() END WHERE id = dz.id;
    r := rx_central_errou('codigo', p_ip, p_nav);
    IF dz.tentativas + 1 >= 5 THEN
      PERFORM rx_central_registrar('codigo_perdido', jsonb_build_object('finalidade', p_finalidade), p_ip, p_nav, NULL);
      IF r ? 'telegram' THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true,
        'mensagem', 'Código errado 5 vezes. Peça um código novo.'));
    END IF;
    RETURN r;
  END IF;
  UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
  RETURN NULL;
END $$;

-- Mensagem que a página mostra quando o código foi pedido.
CREATE OR REPLACE FUNCTION rx_central_msg_codigo(p_finalidade text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_finalidade
    WHEN 'entrar' THEN 'Mandei um código de 6 dígitos no seu Telegram. Ele vale 10 minutos.'
    ELSE 'Se o e-mail estiver certo, o código chega no seu Telegram em instantes. Ele vale 10 minutos.' END;
$$;

-- ============================================================ entrada (workflow 04)

-- Ações que mandam um código no Telegram: entrar (e-mail + senha) e senha_pedir (criar ou trocar a senha).
-- Devolve {resposta, telegram?} quando já dá para responder, ou {desafio, codigo_telegram} para o 04 mandar o código
-- DIRETO no chat particular (nó "Mandar código no Telegram") e depois chamar rx_central_envio. O código nunca volta
-- para a página. O e-mail da página só é comparado com central_acesso.usuario; nunca decide para onde algo vai.
CREATE OR REPLACE FUNCTION rx_central_preparar(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  a central_acesso; d jsonb := COALESCE(p_dados, '{}'); r jsonb; c jsonb; v_msg text;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80);
  v_email text := lower(btrim(COALESCE(d->>'email', '')));
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;
  r := rx_central_resposta_bloqueio(v_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;

  IF p_acao = 'entrar' THEN
    IF a.senha_hash IS NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'criar_senha', true,
        'mensagem', 'A Central ainda não tem senha. Toque em "Criar senha".'));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN RETURN rx_central_errou('email', v_ip, v_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    c := rx_central_novo_codigo('entrar', v_ip, v_nav);
    RETURN jsonb_build_object('desafio', c->>'desafio',
      'codigo_telegram', '🔐 Central RXSync: código de entrada ' || (c->>'codigo') || ' (vale 10 minutos).' || E'\n'
        || 'Pedido de ' || COALESCE(NULLIF(v_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(v_ip, ''), '?')
        || E'\n\n' || 'Não passe este código a ninguém. Se não foi você, alguém sabe a sua senha: troque-a em "Esqueci a senha".');

  ELSIF p_acao = 'senha_pedir' THEN
    v_msg := rx_central_senha_limite();
    IF v_msg IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN
      -- Conta como tentativa errada, mas responde igual ao e-mail certo (com um desafio que não vale nada).
      r := rx_central_errou('email', v_ip, v_nav);
      IF r ? 'telegram' THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', rx_central_msg_codigo('senha')));
    END IF;
    c := rx_central_novo_codigo('senha', v_ip, v_nav);
    RETURN jsonb_build_object('desafio', c->>'desafio',
      'codigo_telegram', '🔐 Central RXSync: código para ' || CASE WHEN a.senha_hash IS NULL THEN 'criar' ELSE 'trocar' END
        || ' a senha: ' || (c->>'codigo') || ' (vale 10 minutos).' || E'\n'
        || 'Pedido de ' || COALESCE(NULLIF(v_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(v_ip, ''), '?')
        || E'\n\n' || 'Não passe este código a ninguém. Se não foi você, ignore: sem o código a senha não muda.');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- Depois do nó "Mandar código no Telegram": p_ok = o Telegram aceitou. Se falhou, o código é cancelado (não conta como
-- tentativa errada) e a página recebe uma mensagem simples.
CREATE OR REPLACE FUNCTION rx_central_envio(p_desafio text, p_ok boolean, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE dz central_desafios; v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80);
BEGIN
  SELECT * INTO dz FROM central_desafios WHERE hash = rx_central_sha(p_desafio) AND usado_em IS NULL FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui mandar o código. Tente de novo.'));
  END IF;
  IF p_ok THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', p_desafio, 'mensagem', rx_central_msg_codigo(dz.finalidade)));
  END IF;
  UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
  PERFORM rx_central_registrar('codigo_nao_enviado', jsonb_build_object('finalidade', dz.finalidade), v_ip, v_nav, NULL);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui mandar o código pelo Telegram. Tente de novo em instantes.'),
    'telegram', '⚠️ Central RXSync: o código não saiu pelo Telegram (workflow 04). Confira a credencial "Telegram account" no n8n.');
END $$;

-- Segurança: aparelhos conectados (sem os códigos de recuperação, que saíram).
CREATE OR REPLACE FUNCTION rx_central_tela_sessoes(p_sessao bigint) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('sessoes', COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criada_em', criada_em, 'ultimo_uso_em', ultimo_uso_em,
           'expira_em', LEAST(expira_em, ultimo_uso_em + interval '30 minutes'), 'ip', ip, 'navegador', navegador, 'como', como,
           'esta', id = p_sessao) ORDER BY criada_em DESC), '[]'),
         'senha_trocada_em', (SELECT senha_trocada_em FROM central_acesso WHERE id = 1))
  FROM central_sessoes WHERE encerrada_em IS NULL AND expira_em > now() AND ultimo_uso_em > now() - interval '30 minutes';
$$;

-- ============================================================ a função que o workflow 04 chama

-- Todas as ações que não mandam código. Devolve {resposta, telegram?}. A lista de ações é fechada (a mesma do
-- "Porteiro" do 04; o verificar.mjs confere).
CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean;
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL));

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');

  ELSIF p_acao = 'senha_nova' THEN
    -- A senha é conferida antes do código: senha curta não gasta tentativa.
    IF length(COALESCE(d->>'senha', '')) < 12 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 12 caracteres.'));
    END IF;
    r := rx_central_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    v_primeira := a.senha_hash IS NULL;
    UPDATE central_acesso SET senha_hash = crypt(d->>'senha', gen_salt('bf', 12)), senha_trocada_em = now(), atualizado_em = now() WHERE id = 1;
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE encerrada_em IS NULL;
    UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;   -- códigos de entrada pendentes também caem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');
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
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao)));

  ELSIF p_acao = 'ligar_chave' THEN
    -- Sem código (DEC-062): só "CONFIRMAR", como nas edições. Chave "só por SQL" continua recusada (DEC-057).
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Digite CONFIRMAR para confirmar.'));
    END IF;
    SELECT * INTO k FROM central_config WHERE chave = d->>'chave' FOR UPDATE;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave desconhecida.'));
    END IF;
    IF k.so_por_sql THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta chave só muda por SQL num pull request (DEC-057).'));
    END IF;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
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

-- ============================================================ limpeza e emergência

-- Workflow 03: prazos de guarda da Central (DEC-053). Sem central_primeiro_codigo, que saiu.
CREATE OR REPLACE FUNCTION rx_central_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'; n int;
BEGIN
  DELETE FROM central_registro WHERE quando < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('registro', n);
  DELETE FROM central_avisos WHERE recebido_em < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos', n);
  DELETE FROM central_falhas WHERE quando < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('falhas', n);
  DELETE FROM pedidos_demonstracao WHERE criado_em < now() - interval '180 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_demonstracao', n);
  DELETE FROM indicadores_dia WHERE dia < rx_central_hoje() - interval '25 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('indicadores', n);
  DELETE FROM central_desafios WHERE expira_em < now() - interval '1 day';
  -- Sessões: a linha sai 30 dias depois do fim (a entrada e a saída continuam no registro, 12 meses).
  DELETE FROM central_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '30 minutes')) < now() - interval '30 days';
  RETURN r;
END $$;

-- Desbloqueio de emergência: SÓ por um SQL novo num PR (nunca pelo 04). Apaga a senha, cancela os códigos e encerra as
-- sessões; a senha nova se cria de novo em "Criar senha", com o código no Telegram.
CREATE OR REPLACE FUNCTION rx_central_reiniciar() RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  UPDATE central_acesso SET senha_hash = NULL, atualizado_em = now() WHERE id = 1;
  UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'reinicio' WHERE encerrada_em IS NULL;
  UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;
  PERFORM rx_central_registrar('reinicio_por_sql', '{}', '', 'SQL', NULL);
  RETURN true;
END $$;
