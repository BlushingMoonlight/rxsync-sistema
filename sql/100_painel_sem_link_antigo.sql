-- sql/100: o fim do link antigo do painel, o "?t=" (#268, par 1; DEC-212, que conclui a DEC-159 e substitui a DEC-137).
-- O painel da clínica só abre com e-mail, senha e código (a sessão). O token que vinha no endereço não vale mais em lugar
-- nenhum; a coluna cadastro.token_autoedicao continua, só como chave interna da clínica (nunca mais aceita de fora).
-- O que é:
--   1) as funções que conferem quem pede, SEM o token (versões novas, com menos um parâmetro): rx_painel_token(sessão),
--      rx_painel_papel(sessão), rx_painel_pode(sessão, ação, dados), rx_painel_cadastro_gravar(linha, sessão, ação),
--      rx_painel_cliente(sessão, código, clínica) e rx_conexao_achar(token da conexão, sessão);
--   2) EM DOIS TEMPOS: as assinaturas antigas (com o token) continuam existindo até os workflows novos subirem, mas já
--      ignoram o token (chamam as novas). Elas são apagadas no SQL do par 2 da #268. Assim o painel não cai entre a
--      aplicação deste arquivo e a publicação dos workflows;
--   3) rx_painel_acao (copiada do sql/051): o registro não grava mais a via "link" (as linhas antigas ficam, 12 meses);
--   4) rx_painel_preparar (copiada do sql/051): sai a ação senha_pedir_link (criar a senha pela faixa do link antigo);
--   5) os e-mails com rxsync.com.br/painel/ escrito direto e sem "o link antigo": rx_painel (copiada do sql/060),
--      rx_painel_equipe_convidar (copiada do sql/051) e rx_central_cliente (copiada do sql/079; os e-mails das ações
--      "Reenviar o endereço do painel" e "Encerrar todos os acessos", que mantêm os identificadores link_painel_reenviar
--      e link_painel_novo); rx_email_moldura (copiada do sql/065) sem a rx_email_painel_novo, que é apagada;
--   6) sai o "reenviar o link do painel" (órfão do painel antigo): a rx_painel_reenvio e a tabela painel_reenvios;
--      rx_painel_limpar (copiada do sql/059) sem ela;
--   7) sai a chave painel_link_antigo da central_config.
-- Quem usa: workflows 12, 13, 23, 24, 29 e 32 (o painel), 04 (a Central) e 03 (a limpeza).
-- Pode rodar de novo: CREATE OR REPLACE, DROP ... IF EXISTS e DELETE de uma linha.
-- Antes de aplicar: nenhuma clínica ativa sem a senha do dono (a consulta 1 da #268).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) quem pede, só pela sessão

-- A chave interna da clínica da sessão do painel (ou NULL). Copiada do sql/060, sem o ramo do token do link.
CREATE OR REPLACE FUNCTION rx_painel_token(p_sessao text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_cli text := rx_painel_sessao_cliente(p_sessao); v text;
BEGIN
  IF v_cli IS NULL THEN RETURN NULL; END IF;
  SELECT btrim(token_autoedicao) INTO v FROM cadastro WHERE cliente_id = v_cli AND btrim(token_autoedicao) <> '' ORDER BY row_number LIMIT 1;
  RETURN v;
END $$;
COMMENT ON FUNCTION rx_painel_token(text) IS 'A chave interna (token_autoedicao) da clínica da sessão do painel, ou NULL. Só a sessão vale (sql/100, DEC-212): o token que vinha no endereço não é mais aceito.';

-- Papel de quem pede: dono ou equipe, pela sessão. Copiada do sql/051, sem o "dono pelo link antigo".
CREATE OR REPLACE FUNCTION rx_painel_papel(p_sessao text) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE u painel_usuarios := rx_painel_pessoa(p_sessao);
BEGIN
  IF u.id IS NOT NULL THEN RETURN CASE WHEN u.papel = 'equipe' THEN 'equipe' ELSE 'dono' END; END IF;
  RETURN NULL;
END $$;

-- O que a equipe não pode fazer (a mensagem da recusa, ou NULL). Copiada do sql/051; o token nunca foi usado aqui.
CREATE OR REPLACE FUNCTION rx_painel_pode(p_sessao text, p_acao text, p_dados jsonb) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE u painel_usuarios := rx_painel_pessoa(p_sessao); c jsonb; k text; v_mudou text[] := '{}'; d jsonb := COALESCE(p_dados, '{}');
BEGIN
  IF u.id IS NULL OR u.papel <> 'equipe' THEN RETURN NULL; END IF;
  IF rx_painel_acao_nivel(COALESCE(p_acao, '')) <> 'todos' THEN
    RETURN 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.';
  END IF;
  IF p_acao = 'salvar' AND jsonb_typeof(d) = 'object' THEN
    SELECT to_jsonb(x) INTO c FROM cadastro x WHERE x.cliente_id = u.cliente_id ORDER BY x.row_number LIMIT 1;
    FOR k IN SELECT jsonb_object_keys(rx_painel_campos_so_dono()) LOOP
      IF d ? k AND rx_painel_campo_norm(k, d->>k) IS DISTINCT FROM rx_painel_campo_norm(k, c->>k) THEN
        v_mudou := v_mudou || (rx_painel_campos_so_dono()->>k);
      END IF;
    END LOOP;
    IF cardinality(v_mudou) > 0 THEN
      RETURN 'Só o dono da conta pode mudar: ' || array_to_string(v_mudou, ', ') || '. Nada foi salvo.';
    END IF;
  END IF;
  RETURN NULL;
END $$;

-- Grava o cadastro pelo painel, conferindo de novo quem pede. Copiada do sql/051, sem o token.
CREATE OR REPLACE FUNCTION rx_painel_cadastro_gravar(p_linha jsonb, p_sessao text, p_acao text) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE u painel_usuarios := rx_painel_pessoa(p_sessao); v_msg text;
BEGIN
  IF u.id IS NOT NULL AND COALESCE(p_linha->>'cliente_id', '') <> u.cliente_id THEN
    RAISE EXCEPTION 'painel: a linha não é da clínica da sessão';
  END IF;
  v_msg := rx_painel_pode(p_sessao, p_acao, p_linha);
  IF v_msg IS NOT NULL THEN RAISE EXCEPTION 'painel: %', v_msg; END IF;
  -- A equipe nunca grava os campos do dono, nem iguais (o mesmo e-mail em maiúsculas, por exemplo).
  IF u.papel = 'equipe' THEN
    RETURN rx_tabela_atualizar('cadastro', 'cliente_id', p_linha - ARRAY(SELECT jsonb_object_keys(rx_painel_campos_so_dono())));
  END IF;
  RETURN rx_tabela_atualizar('cadastro', 'cliente_id', p_linha);
END $$;

-- A clínica de quem fala com o 13: a sessão do painel; senão o código de uso único que o 10 pediu (o dono pelo
-- WhatsApp). Copiada do sql/062, sem o token do link.
CREATE OR REPLACE FUNCTION rx_painel_cliente(p_sessao text, p_codigo text, p_cliente text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_tok text;
BEGIN
  IF btrim(COALESCE(p_sessao, '')) <> '' THEN v_tok := rx_painel_token(p_sessao);
  ELSIF btrim(COALESCE(p_codigo, '')) <> '' THEN v_tok := rx_painel_codigo_usar(p_codigo, '13', 'dono', p_cliente);
  END IF;
  IF v_tok IS NULL THEN RETURN NULL; END IF;
  RETURN (SELECT cliente_id FROM cadastro WHERE btrim(token_autoedicao) = v_tok ORDER BY row_number LIMIT 1);
END $$;

-- A clínica do /conectar: pela sessão do painel (via "painel": o "Reconectar" de dentro do painel) ou pelo token do link
-- de conexão (via "conexao", com o prazo). Copiada do sql/040; o token do painel não vale mais aqui.
CREATE OR REPLACE FUNCTION rx_conexao_achar(p_token text, p_sessao text)
RETURNS TABLE (cliente_id text, via text, prazo_ok boolean, vale_ate timestamptz) LANGUAGE plpgsql AS $$
DECLARE v_cli text := rx_painel_sessao_cliente(NULLIF(p_sessao, ''));
BEGIN
  IF v_cli IS NOT NULL THEN
    RETURN QUERY SELECT v_cli, 'painel'::text, false, NULL::timestamptz;
    RETURN;
  END IF;
  RETURN QUERY
  SELECT c.cliente_id, 'conexao'::text, c.conexao_link_ate > now(), c.conexao_link_ate
    FROM cadastro c
   WHERE btrim(COALESCE(p_token, '')) ~ '^[A-Za-z0-9]{28}$' AND btrim(c.token_conexao) = btrim(p_token)
   ORDER BY c.row_number LIMIT 1;
END $$;

-- ============================================================ 2) as assinaturas antigas, até o par 2 (ignoram o token)
CREATE OR REPLACE FUNCTION rx_painel_token(p_sessao text, p_token text) RETURNS text LANGUAGE sql AS $$ SELECT rx_painel_token(p_sessao); $$;
CREATE OR REPLACE FUNCTION rx_painel_papel(p_sessao text, p_token text) RETURNS text LANGUAGE sql STABLE AS $$ SELECT rx_painel_papel(p_sessao); $$;
CREATE OR REPLACE FUNCTION rx_painel_pode(p_sessao text, p_token text, p_acao text, p_dados jsonb) RETURNS text LANGUAGE sql STABLE AS $$ SELECT rx_painel_pode(p_sessao, p_acao, p_dados); $$;
CREATE OR REPLACE FUNCTION rx_painel_cadastro_gravar(p_linha jsonb, p_sessao text, p_token text, p_acao text) RETURNS integer LANGUAGE sql AS $$ SELECT rx_painel_cadastro_gravar(p_linha, p_sessao, p_acao); $$;
CREATE OR REPLACE FUNCTION rx_painel_cliente(p_sessao text, p_token text, p_codigo text, p_cliente text) RETURNS text LANGUAGE sql AS $$ SELECT rx_painel_cliente(p_sessao, p_codigo, p_cliente); $$;
-- A rx_conexao_achar(token) antiga fica como está até o par 2: o "Reconectar" do painel, no workflow 23 ainda não
-- publicado, chega a ela com a chave interna da sessão.
COMMENT ON FUNCTION rx_painel_token(text, text) IS 'Assinatura antiga (sql/100, DEC-212): ignora o token e chama a rx_painel_token(sessão). Sai no par 2 da #268.';
COMMENT ON FUNCTION rx_painel_papel(text, text) IS 'Assinatura antiga (sql/100, DEC-212): ignora o token. Sai no par 2 da #268.';
COMMENT ON FUNCTION rx_painel_pode(text, text, text, jsonb) IS 'Assinatura antiga (sql/100, DEC-212): ignora o token. Sai no par 2 da #268.';
COMMENT ON FUNCTION rx_painel_cadastro_gravar(jsonb, text, text, text) IS 'Assinatura antiga (sql/100, DEC-212): ignora o token. Sai no par 2 da #268.';
COMMENT ON FUNCTION rx_painel_cliente(text, text, text, text) IS 'Assinatura antiga (sql/100, DEC-212): ignora o token. Sai no par 2 da #268.';
COMMENT ON FUNCTION rx_conexao_achar(text) IS 'Assinatura antiga (sql/040), ainda com o token do painel: só o workflow 23 de antes do sql/100 a chama. Sai no par 2 da #268.';

-- ============================================================ 3) o registro sem a via "link"
-- rx_painel_acao copiada do sql/051. Mudança (sql/100): as vias são sessao, assistente e api (outro texto vira sessao).
CREATE OR REPLACE FUNCTION rx_painel_acao(p_cliente text, p_sessao text, p_acao text, p_via text, p_ip text, p_nav text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_usuario bigint; v_papel text := ''; v_via text := CASE WHEN p_via IN ('sessao', 'assistente', 'api') THEN p_via ELSE 'sessao' END;
BEGIN
  IF COALESCE(btrim(p_cliente), '') = '' OR COALESCE(p_acao, '') !~ '^[a-z_]{1,40}$' THEN RETURN; END IF;
  IF COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN
    SELECT s.usuario_id, u.papel INTO v_usuario, v_papel FROM painel_sessoes s LEFT JOIN painel_usuarios u ON u.id = s.usuario_id
     WHERE s.token_hash = rx_central_sha(p_sessao) AND s.cliente_id = btrim(p_cliente);
  END IF;
  PERFORM rx_painel_registrar('acao',
    jsonb_build_object('acao', p_acao, 'via', v_via, 'papel', COALESCE(v_papel, '')),   -- sql/051: papel
    v_usuario, btrim(p_cliente), p_ip, p_nav);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_painel_acao: %', SQLERRM;
END $$;

-- ============================================================ 4) a entrada sem o "senha_pedir_link"
-- rx_painel_preparar copiada do sql/051. Mudança (sql/100): só "entrar" e "senha_pedir".
CREATE OR REPLACE FUNCTION rx_painel_preparar(p_acao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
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
  -- sql/100 (DEC-212): saiu o "senha_pedir_link" (criar a senha pela faixa do link antigo).
  IF p_acao = 'senha_pedir' THEN
    -- sql/051: a pessoa da equipe cria ou troca a própria senha pelo e-mail dela (o convite vale 7 dias).
    SELECT * INTO eq FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL AND papel = 'equipe';
    IF eq.id IS NULL THEN
      SELECT cliente_id INTO v_cli FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
      IF v_cli IS NULL THEN
        SELECT min(cliente_id), count(*) INTO v_cli, n FROM (SELECT DISTINCT cliente_id FROM cadastro WHERE lower(btrim(email)) = v_email AND v_email <> '' AND btrim(token_autoedicao) <> '') x;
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
    v_msg := rx_painel_codigo_limite(u.id, p_ip);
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
END $$;

-- ============================================================ 5) os e-mails com rxsync.com.br/painel/
-- rx_painel copiada do sql/060. Mudança (sql/100): o endereço novo no e-mail da senha; saem "o link antigo do painel
-- deixou de funcionar" (e-mail) e "o link antigo parou" (aviso).
CREATE OR REPLACE FUNCTION rx_painel(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); r jsonb; u painel_usuarios; ap painel_aparelhos; s painel_sessoes; v_sessao text; v_lembr text;
        v_tipo text := split_part(COALESCE(p_nav, ''), ' · ', 1); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_equipe boolean;
BEGIN
  IF p_acao = 'entrar_codigo' THEN
    r := rx_painel_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint;
    v_sessao := rx_painel_abrir_sessao(u.id, 'codigo', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
      'email_aviso', rx_painel_email(u.email, 'Novo acesso ao painel — ' || rx_painel_nome(u.cliente_id),
        '<p>Houve uma entrada no painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> com e-mail, senha e código, em ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho'))
        || ' (IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?')) || ').</p><p>Se não foi você, troque a senha em "Esqueci a senha" no painel e responda este e-mail.</p>'));

  ELSIF p_acao = 'senha_nova' THEN
    IF length(COALESCE(d->>'senha', '')) < 10 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 10 caracteres.'));
    END IF;
    -- Termos: aceitos na primeira senha (e por quem ainda não aceitou). Conferido antes de gastar o código.
    -- sql/050: vale a versão vigente ou a anterior que a página ainda mostra (rx_termos_vigente()->'aceitas'); grava a que veio.
    SELECT p.* INTO u FROM painel_desafios z JOIN painel_usuarios p ON p.id = z.usuario_id WHERE z.hash = rx_central_sha(COALESCE(d->>'desafio', '')) AND z.finalidade = 'senha';
    -- sql/051: a pessoa da equipe, na primeira senha, marca que leu os Termos (fica no painel_registro, não em
    -- aceites_documentos: quem contrata é a clínica, pelo dono).
    -- sql/059 (N-05): no fim do contrato (só baixar e sair), a senha não pede os Termos.
    IF u.id IS NOT NULL AND NOT rx_painel_so_baixar(u.cliente_id) AND ((u.papel = 'equipe' AND u.senha_hash IS NULL) OR (u.papel <> 'equipe' AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao IN (SELECT jsonb_array_elements_text(rx_termos_vigente()->'aceitas')))))
       AND (COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR NOT (rx_termos_vigente()->'aceitas') ? COALESCE(d->>'versao_termos', '')) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'termos', true, 'mensagem', 'Para criar a senha, marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente()->>'versao') || ').'));
    END IF;
    r := rx_painel_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint FOR UPDATE;
    v_primeira := u.senha_hash IS NULL;
    v_equipe := u.papel = 'equipe';   -- sql/051
    UPDATE painel_usuarios SET senha_hash = crypt(d->>'senha', gen_salt('bf', 10)), senha_em = now() WHERE id = u.id;
    -- sql/050: grava a versão que a pessoa aceitou na tela (a vigente ou a anterior), se ainda não estiver gravada.
    IF v_equipe AND v_primeira THEN
      PERFORM rx_painel_registrar('termos_ciente', jsonb_build_object('versao', d->>'versao_termos'), u.id, u.cliente_id, v_ip, p_nav);   -- sql/051
    ELSIF NOT v_equipe AND COALESCE((d->>'aceite_termos')::boolean, false) AND (rx_termos_vigente()->'aceitas') ? COALESCE(d->>'versao_termos', '')
       AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (u.cliente_id, 'termos', d->>'versao_termos', 'painel_senha', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
    END IF;
    -- A senha nova encerra as outras sessões e lembranças da pessoa; a primeira senha troca o token do painel (o link
    -- antigo para na hora; os workflows 10, 13 e 26 leem o token novo do banco).
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND encerrada_em IS NULL;
    UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND desativado_em IS NULL;
    IF v_primeira AND NOT v_equipe AND NOT rx_painel_so_baixar(u.cliente_id) THEN   -- sql/051: só a primeira senha do dono troca o token; sql/059: nunca no fim do contrato
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', u.cliente_id, 'token_autoedicao', rx_token_28()));
    END IF;
    PERFORM rx_painel_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', u.id, u.cliente_id, v_ip, p_nav);
    v_sessao := rx_painel_abrir_sessao(u.id, 'senha_nova', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'primeira', v_primeira, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
      'email_aviso', rx_painel_email(u.email, CASE WHEN v_primeira THEN 'Senha do painel criada — ' ELSE 'Senha do painel trocada — ' END || rx_painel_nome(u.cliente_id),
        '<p>A senha do painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> foi ' || CASE WHEN v_primeira THEN 'criada' ELSE 'trocada' END
        || '. A partir de agora, entre em <a href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a> com este e-mail e a senha'
        || CASE WHEN v_primeira THEN '' ELSE '; os outros aparelhos saíram do painel' END || '.</p>'
        || '<p>Se não foi você, responda este e-mail.</p>'),
      'telegram', CASE WHEN v_primeira AND v_equipe THEN '👥 Painel: uma pessoa da equipe de ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.'
                       WHEN v_primeira THEN '🔐 Painel: ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.' END);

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
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)));   -- sql/059

  ELSIF p_acao = 'lembranca_usada' THEN
    -- A página guardou a lembrança nova: daí em diante a anterior não vale mais (fim da folga).
    UPDATE painel_aparelhos SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  -- sql/050: Termos novos para quem já é cliente (DEC-107, DEC-113). Só com a sessão do painel.
  ELSIF p_acao = 'termos_estado' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);   -- aqui, o cliente da sessão
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    -- sql/059 (N-05, DEC-131): contrato ou teste encerrado: o painel só baixa os dados e sai (nada de Termos).
    IF rx_painel_so_baixar(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'so_baixar', true, 'papel', u.papel,
        'mensagem', 'O contrato terminou. Até os dados serem apagados (15 dias depois do fim), o painel só baixa a agenda e os pacientes, em Conta › Baixar meus dados.'));
    END IF;
    -- sql/051: a equipe não aceita os Termos pela clínica (nem o aceite tácito): para ela, nada pendente. O papel vai
    -- junto, para o painel esconder o que é só do dono.
    IF u.papel = 'equipe' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'versao', rx_termos_vigente()->>'versao', 'papel', 'equipe'));
    END IF;
    r := rx_painel_termos(v_sessao, v_ip, p_nav);
    IF r IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    RETURN jsonb_build_object('resposta', r || jsonb_build_object('ok', true, 'papel', 'dono'));

  ELSIF p_acao = 'termos_aceitar' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);   -- aqui, o cliente da sessão
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF rx_painel_so_baixar(v_sessao) THEN   -- sql/059
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    IF u.papel = 'equipe' THEN   -- sql/051: só o dono aceita os Termos pela clínica
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta aceita os Termos pela clínica.'));
    END IF;
    IF COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR COALESCE(d->>'versao_termos', '') <> (rx_termos_vigente()->>'versao') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente()->>'versao') || ').'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = v_sessao AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (v_sessao, 'termos', d->>'versao_termos', 'painel_nova_versao', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
      PERFORM rx_painel_registrar('termos_aceitos', jsonb_build_object('versao', d->>'versao_termos'), u.id, v_sessao, v_ip, p_nav);   -- sql/051: a pessoa
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'versao', d->>'versao_termos'));

  -- sql/051: só com a sessão do dono: equipe (DEC-115), pedido de exclusão da conta (DEC-114) e "Baixar meus dados".
  ELSIF p_acao IN ('equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar') THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF u.id IS NULL OR (u.papel <> 'dono' AND rx_painel_acao_nivel(p_acao) <> 'todos') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
    END IF;
    -- sql/059 (N-05): no fim do contrato, só o "Baixar meus dados".
    IF rx_painel_so_baixar(v_sessao) AND p_acao <> 'dados_exportar' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    IF p_acao = 'equipe_listar' THEN RETURN jsonb_build_object('resposta', rx_painel_equipe_listar(u)); END IF;
    IF p_acao = 'equipe_convidar' THEN RETURN rx_painel_equipe_convidar(u, d->>'email', v_ip, p_nav); END IF;
    IF p_acao = 'equipe_remover' THEN
      RETURN rx_painel_equipe_remover(u, CASE WHEN COALESCE(d->>'pessoa', '') ~ '^\d{1,18}$' THEN (d->>'pessoa')::bigint END, v_ip, p_nav);
    END IF;
    IF p_acao = 'conta_exclusao_pedir' THEN RETURN rx_conta_exclusao_pedir(u, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', rx_painel_dados_exportar(u, d->>'parte', CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN (d->>'pagina')::int ELSE 0 END, v_ip, p_nav));

  -- sql/051: o link de exclusão da conta (sem sessão; vem do e-mail). Link que não existe conta como tentativa errada do IP.
  ELSIF p_acao IN ('conta_exclusao_ver', 'conta_exclusao_confirmar') THEN
    r := rx_painel_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF (rx_conta_exclusao_achar(d->>'link')).id IS NULL THEN
      PERFORM rx_painel_errou('exclusao_link', NULL, v_ip, p_nav);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale. Peça outro no painel: Conta › Plano e pagamento.'));
    END IF;
    IF p_acao = 'conta_exclusao_ver' THEN RETURN rx_conta_exclusao_ver(d->>'link'); END IF;
    RETURN rx_conta_exclusao_confirmar(d->>'link', v_ip, p_nav, COALESCE(d->>'_ua', p_nav));

  -- sql/060 (#183, N-11, DEC-136): "Pausar a assistente" pelo painel, para o dono e a equipe (Termos, Anexo I, item 1).
  -- sql/060 (#184, N-14, DEC-136): Conta › Acessos recentes, só o dono, sem o IP.
  ELSIF p_acao = 'acessos_recentes' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF u.papel <> 'dono' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'acessos', rx_painel_acessos(v_sessao, false)));

  ELSIF p_acao IN ('assistente_estado', 'assistente_pausar', 'assistente_retomar') THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF rx_painel_so_baixar(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    RETURN rx_painel_pausa(p_acao, u, v_ip, p_nav);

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

-- rx_painel_equipe_convidar copiada do sql/051. Mudança (sql/100): o endereço novo no convite.
CREATE OR REPLACE FUNCTION rx_painel_equipe_convidar(p_dono painel_usuarios, p_email text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_email text := lower(btrim(COALESCE(p_email, ''))); x painel_usuarios; n int; v_nome text := rx_painel_nome(p_dono.cliente_id);
BEGIN
  IF v_email !~ '^[^[:space:]@#]+@[^[:space:]@#]+\.[^[:space:]@#]+$' OR length(v_email) > 160 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Digite um e-mail válido.'));
  END IF;
  SELECT * INTO x FROM painel_usuarios WHERE email = v_email;
  IF x.id IS NOT NULL AND x.cliente_id <> p_dono.cliente_id THEN
    -- Convite vencido em outra clínica não prende o e-mail: a linha antiga é guardada com outro nome (o registro fica).
    IF x.papel = 'equipe' AND (x.desativado_em IS NOT NULL OR rx_painel_equipe_situacao(x) = 'convite_vencido') THEN
      UPDATE painel_usuarios SET email = email || '#saiu-' || id, desativado_em = COALESCE(desativado_em, now()) WHERE id = x.id;
      x := NULL;
    ELSE
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail já entra no painel de outra clínica. Use outro e-mail.'));
    END IF;
  END IF;
  IF EXISTS (SELECT 1 FROM cadastro c WHERE lower(btrim(c.email)) = v_email AND btrim(COALESCE(c.status, '')) <> 'Dados apagados') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      CASE WHEN EXISTS (SELECT 1 FROM cadastro c WHERE lower(btrim(c.email)) = v_email AND c.cliente_id = p_dono.cliente_id)
           THEN 'Este é o e-mail do cadastro da clínica (o do dono). Convide o e-mail da pessoa.'
           ELSE 'Este e-mail está no cadastro de outra clínica. Use outro e-mail.' END));
  END IF;
  IF x.id IS NOT NULL AND (x.papel = 'dono' OR (x.desativado_em IS NULL AND x.senha_hash IS NOT NULL)) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta pessoa já entra no painel.'));
  END IF;
  SELECT count(*) INTO n FROM painel_usuarios u WHERE u.cliente_id = p_dono.cliente_id AND u.papel = 'equipe' AND u.desativado_em IS NULL
     AND u.id IS DISTINCT FROM x.id AND rx_painel_equipe_situacao(u) <> 'convite_vencido';
  IF n >= 3 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A equipe já tem 3 pessoas. Remova alguém antes de convidar outra.'));
  END IF;
  SELECT count(*) INTO n FROM painel_registro WHERE cliente_id = p_dono.cliente_id AND evento = 'equipe_convite' AND quando > now() - interval '1 day';
  IF n >= 10 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram 10 convites hoje. Tente amanhã.'));
  END IF;
  IF x.id IS NOT NULL THEN
    -- Convite de novo para quem já esteve na lista desta clínica (removida ou com convite vencido): começa do zero.
    UPDATE painel_usuarios SET papel = 'equipe', senha_hash = NULL, senha_em = NULL, desativado_em = NULL, criado_em = now(), convidado_por = p_dono.id
     WHERE id = x.id RETURNING * INTO x;
    UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = x.id AND usado_em IS NULL;
  ELSE
    INSERT INTO painel_usuarios (cliente_id, email, papel, convidado_por) VALUES (p_dono.cliente_id, v_email, 'equipe', p_dono.id) RETURNING * INTO x;
  END IF;
  PERFORM rx_painel_registrar('equipe_convite', jsonb_build_object('pessoa', x.id), p_dono.id, p_dono.cliente_id, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Convite enviado para ' || v_email || '. Ele vale 7 dias.'),
    'email_aviso', rx_painel_email(v_email, 'Convite para o painel da RXSync — ' || v_nome,
      '<p style="font-size:18px;color:#0f172a"><strong>Este e-mail entrou na equipe de ' || rx_html(v_nome) || ' no painel da RXSync.</strong></p>'
      || '<p>Para entrar, abra <a href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a>, toque em "Criar senha" e use este e-mail. '
      || 'Um código de 6 dígitos chega aqui para confirmar. O convite vale 7 dias.</p>'
      || '<p>Na equipe, você cuida da agenda, dos pacientes e das configurações da assistente. Plano e pagamento, equipe, exclusão da conta e os dados de contato ficam só com o dono.</p>'
      || '<p>Se você não esperava este convite, ignore este e-mail.</p>'));
END $$;

-- rx_central_cliente copiada do sql/079. Mudança (sql/100): os e-mails de "Reenviar o endereço do painel" e de "Encerrar
-- todos os acessos" com o endereço novo e sem "o link antigo".
CREATE OR REPLACE FUNCTION rx_central_cliente(p_acao text, p_dados jsonb, p_sessao bigint, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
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
    -- sql/100 (DEC-212): "Reenviar o endereço do painel" (link_painel_reenviar) explica como entrar; "Encerrar todos os
    -- acessos" (link_painel_novo) troca a chave interna da clínica e tira as sessões e os aparelhos lembrados. A senha
    -- continua a mesma. Os identificadores das ações não mudam (o registro da Central guarda o histórico por eles).
    IF p_acao = 'link_painel_novo' THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'token_autoedicao', rx_token_28(), 'atualizado_em', agora_txt));
      UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
      UPDATE painel_aparelhos a SET desativado_em = now(), motivo_fim = 'central'
        FROM painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = c.cliente_id AND a.desativado_em IS NULL;
    END IF;
    v_email := rx_central_email(c, CASE WHEN p_acao = 'link_painel_novo' THEN 'Acessos ao Painel RXSync encerrados' ELSE 'Como entrar no Painel RXSync' END,
      CASE WHEN p_acao = 'link_painel_novo'
        THEN '<p>A pedido, encerramos todos os acessos abertos ao Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>: quem estava dentro saiu e os aparelhos lembrados não entram mais.</p>'
        ELSE '<p>Para entrar no Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>:</p>' END
      || '<p><a href="https://rxsync.com.br/painel/">Entrar no painel</a></p>'
      || '<p>Entre com este e-mail e a senha. No primeiro acesso, toque em "Criar senha": um código chega neste e-mail. Esqueceu a senha? Toque em "Esqueci a senha".</p>');
  ELSIF p_acao = 'link_conectar_reenviar' THEN
    IF btrim(c.token_conexao) = '' THEN RAISE EXCEPTION 'A clínica não tem link de conexão (ele nasce no fim do onboarding).'; END IF;
    -- sql/042: depois do go-live, a clínica reconecta pelo painel (Conta › WhatsApp da clínica, botão "Reconectar ou trocar o número").
    IF btrim(c.data_golive) <> '' THEN RAISE EXCEPTION 'Depois do go-live, a clínica reconecta pelo próprio painel (Conta › WhatsApp da clínica, botão "Reconectar ou trocar o número").'; END IF;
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
    'telegram', '🔗 Central RXSync: ' || CASE p_acao WHEN 'link_painel_novo' THEN 'todos os acessos ao painel encerrados' WHEN 'link_painel_reenviar' THEN 'instruções do painel reenviadas'
      ELSE 'link de conexão reenviado' END || ' — ' || v_nome || ' (' || c.cliente_id || ').');
END $$;

-- rx_email_moldura copiada do sql/065. Mudança (sql/100): o corpo não passa mais pela rx_email_painel_novo (todo e-mail
-- do banco já escreve rxsync.com.br/painel/).
CREATE OR REPLACE FUNCTION rx_email_moldura(p_corpo text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT '<div style="font-family:Arial,Helvetica,sans-serif;max-width:600px;margin:0 auto;padding:24px 16px;background:#FFFFFF;color:#15191C;font-size:16px;line-height:1.5">'
    || '<table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin:0 0 24px"><tr>'
    || '<td style="vertical-align:middle;padding:0 10px 0 0"><img src="https://rxsync.com.br/assets/email/rxsync-email.png" width="32" height="32" alt="" style="display:block;border:0"></td>'
    || '<td style="vertical-align:middle;font-family:Arial,Helvetica,sans-serif;font-size:18px;font-weight:bold;color:#15191C">RXSync</td></tr></table>'
    || rx_email_visual(p_corpo) || '</div>';
$$;
DROP FUNCTION IF EXISTS rx_email_painel_novo(text);

-- ============================================================ 6) sai o "reenviar o link do painel"
-- rx_painel_limpar copiada do sql/059. Mudança (sql/100): sem a painel_reenvios.
CREATE OR REPLACE FUNCTION rx_painel_limpar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM painel_usuarios u WHERE NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = u.cliente_id AND btrim(c.status) <> 'Dados apagados');
  DELETE FROM painel_desafios z WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = z.usuario_id);
  DELETE FROM painel_sessoes s WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = s.usuario_id);
  DELETE FROM painel_aparelhos a WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = a.usuario_id);
  DELETE FROM painel_registro WHERE quando < now() - interval '12 months';
  DELETE FROM painel_desafios WHERE expira_em < now() - interval '1 day';
  DELETE FROM painel_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '2 hours')) < now() - interval '30 days';
  DELETE FROM painel_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  -- sql/051: pedidos de exclusão da conta (DEC-114)
  DELETE FROM conta_exclusoes WHERE confirmado_em IS NULL AND pedido_em < now() - interval '12 months';
  DELETE FROM conta_exclusoes e WHERE e.confirmado_em IS NOT NULL
     AND COALESCE(e.fim_contrato, (e.confirmado_em AT TIME ZONE 'America/Sao_Paulo')::date) < (now() AT TIME ZONE 'America/Sao_Paulo')::date - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = e.cliente_id AND btrim(COALESCE(c.status, '')) NOT IN ('Cancelado', 'Dados apagados', 'Teste encerrado'));
  -- sql/059 (N-03, DEC-134): quem saiu da equipe, 30 dias depois da remoção; o convite vencido (7 dias sem senha), 7 dias
  -- depois de vencer. Com as sessões, lembranças e desafios da pessoa. O painel_registro guarda só o número dela.
  DELETE FROM painel_usuarios WHERE papel = 'equipe' AND desativado_em IS NOT NULL AND desativado_em < now() - interval '30 days';
  DELETE FROM painel_usuarios WHERE papel = 'equipe' AND desativado_em IS NULL AND senha_hash IS NULL AND criado_em < now() - interval '14 days';
  DELETE FROM painel_desafios z WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = z.usuario_id);
  DELETE FROM painel_sessoes s WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = s.usuario_id);
  DELETE FROM painel_aparelhos a WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = a.usuario_id);
$$;
DROP FUNCTION IF EXISTS rx_painel_reenvio(text, text);
DROP TABLE IF EXISTS painel_reenvios;

-- ============================================================ 7) sai a chave do link antigo
DELETE FROM central_config WHERE chave = 'painel_link_antigo';
