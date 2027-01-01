-- 341: o limite da entrada segue quem tenta (DEC-573).
-- O que é: na entrada do painel e da Central, o excesso de tentativas de uma pessoa não fecha mais a porta para as outras.
--   Painel: os limites de código contam por pessoa e rede juntas; a rede por onde a pessoa já entrou e a senha certa têm
--   folga própria; o pedido vindo de outra rede não cancela o código já mandado.
--   Central: 5 erros em 15 minutos seguem bloqueando a rede. O limite geral (20 senhas ou códigos errados em 1 hora) vale só para
--   "Entrar", numa rede por onde o administrador não entrou nos últimos 30 dias; o aparelho lembrado, o código e
--   "Esqueci a senha" obedecem só ao limite da rede.
-- Quem usa: os workflows 29 (rx_painel_preparar, rx_painel) e 04 (rx_central_preparar, rx_central).
-- Pode rodar de novo: sim. Não muda nem apaga dado.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ---------------------------------------------------------------- Painel da clínica
ALTER TABLE painel_desafios ADD COLUMN IF NOT EXISTS ip text NOT NULL DEFAULT '';
COMMENT ON COLUMN painel_desafios.ip IS 'A rede que pediu o código (sql/341, DEC-573): um pedido novo só cancela o código pedido pela mesma rede.';

-- A pessoa já entrou por esta rede nos últimos 90 dias?
CREATE OR REPLACE FUNCTION rx_painel_rede_conhecida(p_usuario bigint, p_ip text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE(btrim(p_ip), '') <> '' AND EXISTS (SELECT 1 FROM painel_registro
    WHERE evento = 'entrada' AND usuario_id = p_usuario AND ip = left(p_ip, 80) AND quando > now() - interval '90 days');
$$;
COMMENT ON FUNCTION rx_painel_rede_conhecida(bigint, text) IS 'A pessoa já entrou no painel por esta rede nos últimos 90 dias (sql/341, DEC-573).';

-- Limites de código. Por pessoa E rede: 1 por minuto, 3 por hora, 10 por dia (5 numa rede nova). Por rede: 10 por hora.
-- Por pessoa, somando todas as redes: 20 por dia; com a senha certa ou numa rede conhecida, 40. Mensagem de recusa ou NULL.
DROP FUNCTION IF EXISTS rx_painel_codigo_limite(bigint, text);
CREATE OR REPLACE FUNCTION rx_painel_codigo_limite(p_usuario bigint, p_ip text, p_com_senha boolean) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE n_min int; n_hora int; n_dia int; n_total int; n_ip int; v_ip text := left(COALESCE(p_ip, ''), 80);
        v_folga boolean := COALESCE(p_com_senha, false) OR rx_painel_rede_conhecida(p_usuario, p_ip);
BEGIN
  SELECT count(*) FILTER (WHERE ip = v_ip AND quando > now() - interval '1 minute'), count(*) FILTER (WHERE ip = v_ip AND quando > now() - interval '1 hour'),
         count(*) FILTER (WHERE ip = v_ip), count(*)
    INTO n_min, n_hora, n_dia, n_total FROM painel_registro WHERE evento = 'codigo_pedido' AND usuario_id = p_usuario AND quando > now() - interval '1 day';
  SELECT count(*) INTO n_ip FROM painel_registro WHERE evento = 'codigo_pedido' AND ip = v_ip AND quando > now() - interval '1 hour';
  IF n_min >= 1 THEN RETURN 'Espere 1 minuto para pedir outro código.'; END IF;
  IF n_hora >= 3 OR n_ip >= 10 THEN RETURN 'Já foram pedidos muitos códigos nesta hora. Espere um pouco.'; END IF;
  IF n_dia >= (CASE WHEN v_folga THEN 10 ELSE 5 END) OR n_total >= (CASE WHEN v_folga THEN 40 ELSE 20 END) THEN
    RETURN 'Já foram pedidos muitos códigos hoje. Entre com a senha ou tente amanhã.';
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_painel_codigo_limite(bigint, text, boolean) IS 'Limites de código do painel (DEC-097, DEC-573; sql/341): por pessoa e rede juntas, com folga para a senha certa e a rede conhecida. Mensagem de recusa ou NULL.';

-- (cópia da versão valendo, a do sql/042; sql/341: só o código pedido pela mesma rede cai)
CREATE OR REPLACE FUNCTION public.rx_painel_novo_codigo(p_usuario bigint, p_finalidade text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE v_desafio text := rx_central_sorteio(24); v_cod text := lpad(((('x' || rx_central_sorteio(4))::bit(32)::bigint) % 1000000)::text, 6, '0');
BEGIN
  UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = p_usuario AND finalidade = p_finalidade AND usado_em IS NULL AND ip = left(COALESCE(p_ip, ''), 80);
  INSERT INTO painel_desafios (hash, finalidade, usuario_id, codigo_hash, expira_em, ip)
  VALUES (rx_central_sha(v_desafio), p_finalidade, p_usuario, crypt(v_cod, gen_salt('bf', 8)), now() + interval '10 minutes', left(COALESCE(p_ip, ''), 80));
  PERFORM rx_painel_registrar('codigo_pedido', jsonb_build_object('finalidade', p_finalidade), p_usuario, NULL, p_ip, p_nav);
  RETURN jsonb_build_object('desafio', v_desafio, 'codigo', v_cod);
END $function$;

-- (cópia da versão valendo; sql/341: o código certo cancela os outros abertos da mesma pessoa e finalidade)
CREATE OR REPLACE FUNCTION public.rx_painel_codigo_conferir(p_finalidade text, p_desafio text, p_codigo text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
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
  UPDATE painel_desafios SET usado_em = now() WHERE usado_em IS NULL AND usuario_id = dz.usuario_id AND finalidade = dz.finalidade;
  RETURN jsonb_build_object('usuario_id', dz.usuario_id);
END $function$;

-- (cópia da versão valendo, a do sql/203; sql/341: o limite sabe se a senha conferiu)
CREATE OR REPLACE FUNCTION public.rx_painel_preparar(p_acao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE d jsonb := COALESCE(p_dados, '{}'); u painel_usuarios; r jsonb; c jsonb; v_msg text; v_email text := lower(btrim(COALESCE(d->>'email', '')));
        v_cli text; dono jsonb; v_nome text; n int := 0; eq painel_usuarios;
BEGIN
  PERFORM rx_painel_limpar();
  r := rx_painel_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  IF p_acao = 'entrar' THEN
    SELECT * INTO u FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
    IF NOT FOUND OR u.senha_hash IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN RETURN rx_painel_errou('email', u.id, p_ip, p_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), u.senha_hash) <> u.senha_hash THEN RETURN rx_painel_errou('senha', u.id, p_ip, p_nav); END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip, true);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'entrar', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'mensagem', 'Mandamos um código de 6 dígitos para ' || rx_painel_mascarar(u.email) || '. Ele vale 10 minutos.',
      'email_codigo', rx_painel_email(u.email, 'Código para entrar no painel — ' || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código para entrar no painel: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Ele vale 10 minutos e só serve uma vez. Pedido de ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho')) || '.</p>'
        || '<p>Se não foi você, alguém sabe a sua senha: troque-a em "Esqueci a senha" no painel.</p>'));
  END IF;
  -- sql/136 (DEC-270, Q-CP1-1): entrar só com o e-mail e o código, sem senha (a senha fica opcional). O e-mail sem painel
  -- recebe a mesma resposta (com um desafio que não vale nada) e conta como tentativa errada, como no senha_pedir. A
  -- pessoa da equipe que ainda não criou a senha entra pelo convite (senha_pedir), como antes.
  IF p_acao = 'entrar_email' THEN
    SELECT * INTO u FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
    -- Sem pessoa no painel ainda: o dono nasce pelo e-mail do cadastro (a rx_painel_dono, como no senha_pedir). O e-mail
    -- em mais de uma clínica, ou o dono que não pode nascer, recebe a resposta de sempre (nada é contado pela tela).
    IF u.id IS NULL AND v_email <> '' THEN
      SELECT min(cliente_id), count(*) INTO v_cli, n FROM (SELECT DISTINCT cliente_id FROM cadastro WHERE lower(btrim(email)) = v_email AND btrim(chave_interna) <> '') x;
      IF n = 1 THEN
        dono := rx_painel_dono(v_cli);
        IF NOT (dono ? 'motivo') THEN
          SELECT * INTO u FROM painel_usuarios WHERE id = (dono->>'usuario_id')::bigint;
          IF u.email <> v_email THEN u := NULL; END IF;
        END IF;
      END IF;
    END IF;
    IF u.id IS NULL OR NOT rx_painel_aberto(u.cliente_id) OR (u.papel = 'equipe' AND u.senha_hash IS NULL) THEN
      r := rx_painel_errou('email', NULL, p_ip, p_nav);
      IF rx_painel_bloqueado_ate(p_ip) IS NOT NULL THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.'));
    END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip, false);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'entrar', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.',
      'email_codigo', rx_painel_email(u.email, 'Código para entrar no painel — ' || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código para entrar no painel: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Ele vale 10 minutos e só serve uma vez. Pedido de ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho')) || '.</p>'
        || '<p>Se não foi você, ignore este e-mail: sem o código, ninguém entra.</p>'));
  END IF;
  -- sql/100 (DEC-212): saiu o "senha_pedir_link" (criar a senha pela faixa do link antigo).
  IF p_acao = 'senha_pedir' THEN
    -- sql/051: a pessoa da equipe cria ou troca a própria senha pelo e-mail dela (o convite vale 7 dias).
    SELECT * INTO eq FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL AND papel = 'equipe';
    IF eq.id IS NULL THEN
      SELECT cliente_id INTO v_cli FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
      IF v_cli IS NULL THEN
        SELECT min(cliente_id), count(*) INTO v_cli, n FROM (SELECT DISTINCT cliente_id FROM cadastro WHERE lower(btrim(email)) = v_email AND v_email <> '' AND btrim(chave_interna) <> '') x;
        IF n > 1 THEN
          RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail está no cadastro de mais de uma clínica. Fale com a RXSync para separar.'));
        END IF;
      END IF;
    ELSIF rx_painel_equipe_situacao(eq) <> 'convite_vencido' THEN
      u := eq;
    END IF;
    IF v_cli IS NOT NULL THEN
      dono := rx_painel_dono(v_cli);
      IF dono ? 'motivo' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', dono->>'motivo')); END IF;
      SELECT * INTO u FROM painel_usuarios WHERE id = (dono->>'usuario_id')::bigint;
      -- Pelo e-mail digitado, só o e-mail da própria pessoa recebe o código.
      IF u.email <> v_email THEN u := NULL; END IF;
    END IF;
    IF u.id IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN
      -- Responde igual ao e-mail certo (com um desafio que não vale nada) e conta como tentativa errada.
      r := rx_painel_errou('email', NULL, p_ip, p_nav);
      IF rx_painel_bloqueado_ate(p_ip) IS NOT NULL THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.'));
    END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip, false);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'senha', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'primeira', u.senha_hash IS NULL,
      'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.',
      'email_codigo', rx_painel_email(u.email, CASE WHEN u.senha_hash IS NULL THEN 'Código para criar a senha do painel — ' ELSE 'Código para trocar a senha do painel — ' END || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Use-o no painel para ' || CASE WHEN u.senha_hash IS NULL THEN 'criar' ELSE 'trocar' END || ' a senha. Ele vale 10 minutos e só serve uma vez.</p>'
        || '<p>Se não foi você, ignore: sem o código, a senha não muda.</p>'));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $function$;

-- ---------------------------------------------------------------- Central
-- O bloqueio da rede: 5 erros em 15 minutos (o que era; o limite geral passou para a rx_central_bloqueado_geral).
CREATE OR REPLACE FUNCTION rx_central_bloqueado_ate(p_ip text) RETURNS timestamptz LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN count(*) >= 5 THEN max(quando) + interval '15 minutes' END
    FROM central_registro WHERE evento = 'entrada_errada' AND ip = left(COALESCE(p_ip, ''), 80) AND quando > now() - interval '15 minutes';
$$;
COMMENT ON FUNCTION rx_central_bloqueado_ate(text) IS 'Até quando esta rede está bloqueada na entrada da Central (5 erros em 15 minutos); NULL = livre (DEC-058, DEC-573).';

-- O limite geral: 20 senhas ou códigos errados em 1 hora, somando as redes (o e-mail errado não conta). NULL = livre, ou uma
-- rede por onde o administrador entrou nos últimos 30 dias.
CREATE OR REPLACE FUNCTION rx_central_bloqueado_geral(p_ip text) RETURNS timestamptz LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN count(*) >= 20 AND NOT EXISTS (SELECT 1 FROM central_registro e WHERE COALESCE(btrim(p_ip), '') <> '' AND e.evento = 'entrada'
           AND e.ip = left(p_ip, 80) AND e.quando > now() - interval '30 days') THEN max(quando) + interval '15 minutes' END
    FROM central_registro WHERE evento = 'entrada_errada' AND detalhe->>'motivo' <> 'email' AND quando > now() - interval '1 hour';
$$;
COMMENT ON FUNCTION rx_central_bloqueado_geral(text) IS 'O limite geral da entrada da Central (20 senhas ou códigos errados em 1 hora), só para "Entrar" e só em rede não conhecida (sql/341, DEC-573).';

-- (cópia da versão valendo, a do sql/110; sql/341: o aviso e a mensagem olham os dois limites)
CREATE OR REPLACE FUNCTION public.rx_central_errou(p_motivo text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE v_antes timestamptz := GREATEST(rx_central_bloqueado_ate(p_ip), rx_central_bloqueado_geral(p_ip)); v_depois timestamptz;
BEGIN
  PERFORM rx_central_registrar('entrada_errada', jsonb_build_object('motivo', p_motivo), p_ip, p_nav, NULL);
  v_depois := GREATEST(rx_central_bloqueado_ate(p_ip), rx_central_bloqueado_geral(p_ip));
  IF v_antes IS NULL AND v_depois IS NOT NULL THEN
    PERFORM rx_central_registrar('bloqueio', jsonb_build_object('ate', v_depois), p_ip, p_nav, NULL);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
             'mensagem', 'Muitas tentativas erradas. A entrada fica bloqueada até ' || to_char(v_depois AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') || '.'),
           'aviso_equipe', '🔒 Central RXSync: entrada bloqueada até ' || to_char(v_depois AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI')
             || ' por tentativas erradas.' || E'\n' || 'IP: ' || COALESCE(NULLIF(p_ip, ''), '?') || ' · ' || COALESCE(NULLIF(p_nav, ''), '?')
             || E'\n\n' || 'Se não foi você, a senha pode ter vazado: troque-a em "Esqueci a senha".');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'E-mail, senha ou código não conferem.'));
END $function$;

-- (cópia da versão valendo, a do sql/110; sql/341: o limite geral só em "Entrar")
CREATE OR REPLACE FUNCTION public.rx_central_preparar(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE
  a central_acesso; d jsonb := COALESCE(p_dados, '{}'); r jsonb; c jsonb; v_msg text;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80);
  v_email text := lower(btrim(COALESCE(d->>'email', '')));
BEGIN
  -- sql/059 (S-04): um pedido de código por vez (entrar, criar ou trocar a senha). Dois pedidos ao mesmo tempo passavam
  -- os dois pelo limite e deixavam dois códigos valendo; agora o segundo espera o primeiro e vê o limite dele.
  SELECT * INTO a FROM central_acesso WHERE id = 1 FOR UPDATE;
  r := rx_central_resposta_bloqueio(v_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;

  IF p_acao = 'entrar' THEN
    -- sql/341 (DEC-573): o limite geral vale só aqui; quem já entrou por esta rede e o aparelho lembrado não param.
    IF rx_central_bloqueado_geral(v_ip) IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Entrada bloqueada até '
        || to_char(rx_central_bloqueado_geral(v_ip) AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') || '.'));
    END IF;
    IF a.senha_hash IS NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'criar_senha', true,
        'mensagem', 'A Central ainda não tem senha. Toque em "Criar senha".'));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN RETURN rx_central_errou('email', v_ip, v_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    c := rx_central_novo_codigo('entrar', v_ip, v_nav);
    -- sql/083 (DEC-186): o código vai para o e-mail de cadastro (workflow 04, "Mandar código por e-mail").
    RETURN jsonb_build_object('desafio', c->>'desafio', 'codigo_email', rx_central_codigo_email('entrar', c->>'codigo', v_nav, v_ip, false));

  ELSIF p_acao = 'senha_pedir' THEN
    v_msg := rx_central_senha_limite();
    IF v_msg IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN
      -- Conta como tentativa errada, mas responde igual ao e-mail certo (com um desafio que não vale nada).
      r := rx_central_errou('email', v_ip, v_nav);
      IF r ? 'aviso_equipe' THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', rx_central_msg_codigo('senha')));
    END IF;
    c := rx_central_novo_codigo('senha', v_ip, v_nav);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'codigo_email', rx_central_codigo_email('senha', c->>'codigo', v_nav, v_ip, a.senha_hash IS NULL));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $function$;

-- A leitura do orquestrador ganha a coluna nova (DEC-355).
SELECT rx_leitura_liberar();
