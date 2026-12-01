-- sql/110: o aviso interno com o nome novo, sem o mensageiro antigo em nenhum lugar do banco (DEC-225, ADR 0011 do saas-standards, item 5). Nada muda para quem usa.
-- O mensageiro antigo dos avisos não é usado desde o PR 8 da #225 (DEC-179 a DEC-184): todo aviso interno vai pelo /notificar (workflow 02)
-- para a Central › Avisos. Ficaram só nomes e textos antigos. O que é, nesta ordem:
--   1) 22 funções são recriadas, cada uma a cópia da versão valendo (conferida no banco-modelo com todos os sql/ até o
--      109), só com estas trocas:
--      - a chave do texto do aviso interno que as funções devolvem aos workflows passa a se chamar 'aviso_equipe' (o nome antigo era o do mensageiro)
--        (ao montar, ao conferir se existe e ao ler); os workflows leem o nome novo no mesmo PR;
--      - a sessão aberta pela senha + o código passa a ter o rótulo 'email' em central_sessoes.como (o código vai por
--        e-mail desde a DEC-186); as sessões e o registro de antes ficam como estão (dado antigo não se edita);
--      - os comentários que citavam o mensageiro antigo falam do aviso interno.
--      As funções: rx_central_abrir_sessao, rx_central_novo_codigo, rx_central_errou, rx_central_codigo_conferir,
--      rx_central_preparar, rx_central_envio, rx_central_retomar, rx_central, rx_central_editar, rx_central_cliente,
--      rx_central_clinicas, rx_central_extra, rx_central_termos_v9, rx_central_ia, rx_central_conversas_enviar,
--      rx_central_tela_funil, rx_asaas_pedido_resultado, rx_conta_exclusao_confirmar, rx_painel, rx_painel_pausa,
--      rx_mini_teste_criar e rx_resend_assinatura;
--   2) os 7 comentários de tabela e coluna que citavam o mensageiro antigo são reescritos;
--   3) a descrição da chave chatwoot_contatos_antigos (central_config, aparece nos Ajustes da Central) fala da contagem
--      no aviso interno (só o texto; o valor da chave não muda).
-- Fica de fora: as funções da prospecção (rx_prosp_* e rx_central_prosp*), que saem inteiras no sql/112 (DEC-224).
-- Quem usa: os workflows 04 (Central), 29 (entrada do painel), 31 (pedidos ao Asaas) e 40 (mini teste), que leem o
--   aviso_equipe e o mandam ao 02; o 41 chama a rx_resend_assinatura (nela, só um comentário muda).
-- Pode rodar de novo: CREATE OR REPLACE, COMMENT ON e o UPDATE da descrição dão o mesmo resultado; a conferência no fim
--   só lê.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) as 22 funções, com a chave aviso_equipe

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_abrir_sessao(p_como text, p_ip text, p_nav text, p_extra text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE v_token text := rx_central_sorteio(32); v_id bigint;
BEGIN
  -- sql/041 (DEC-095): toda entrada por aqui teve a senha digitada (senha + código, ou senha nova): marca senha_em.
  INSERT INTO central_sessoes (token_hash, expira_em, ip, navegador, como, senha_em)
  VALUES (rx_central_sha(v_token), now() + interval '8 hours', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 80), p_como, now())
  RETURNING id INTO v_id;
  PERFORM rx_central_registrar('entrada', jsonb_build_object('como', p_como), p_ip, p_nav, v_id);
  RETURN jsonb_build_object('sessao', v_token, 'sessao_id', v_id,
    'aviso_equipe', '🔑 Entrada na Central RXSync: ' || rx_central_quando(now()) || E'\n'
      || COALESCE(NULLIF(p_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(p_ip, ''), '?')
      || CASE WHEN p_extra <> '' THEN E'\n' || p_extra ELSE '' END
      || E'\n\n' || 'Se não foi você, abra a Central › Segurança › "Sair de todos os aparelhos" e troque a senha.');
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_novo_codigo(p_finalidade text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  v_desafio text := rx_central_sorteio(24);
  v_cod text := lpad(((('x' || rx_central_sorteio(4))::bit(32)::bigint) % 1000000)::text, 6, '0');
BEGIN
  UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL AND finalidade = p_finalidade;
  -- sql/082 (DEC-180): com o app autenticador ativado, o desafio é conferido pelo código do app (marca 'totp'); nada vai
  -- por e-mail e nenhum código é sorteado.
  IF rx_central_totp_ativo() THEN
    INSERT INTO central_desafios (hash, finalidade, codigo_hash, expira_em) VALUES (rx_central_sha(v_desafio), p_finalidade, 'totp', now() + interval '10 minutes');
    PERFORM rx_central_registrar('codigo_pedido', jsonb_build_object('finalidade', p_finalidade, 'app', true), p_ip, p_nav, NULL);
    RETURN jsonb_build_object('desafio', v_desafio, 'codigo', NULL, 'totp', true);
  END IF;
  INSERT INTO central_desafios (hash, finalidade, codigo_hash, expira_em)
  VALUES (rx_central_sha(v_desafio), p_finalidade, crypt(v_cod, gen_salt('bf', 8)), now() + interval '10 minutes');
  PERFORM rx_central_registrar('codigo_pedido', jsonb_build_object('finalidade', p_finalidade), p_ip, p_nav, NULL);
  RETURN jsonb_build_object('desafio', v_desafio, 'codigo', v_cod);
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_errou(p_motivo text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE v_antes timestamptz := rx_central_bloqueado_ate(p_ip); v_depois timestamptz;
BEGIN
  PERFORM rx_central_registrar('entrada_errada', jsonb_build_object('motivo', p_motivo), p_ip, p_nav, NULL);
  v_depois := rx_central_bloqueado_ate(p_ip);
  IF v_antes IS NULL AND v_depois IS NOT NULL THEN
    PERFORM rx_central_registrar('bloqueio', jsonb_build_object('ate', v_depois), p_ip, p_nav, NULL);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
             'mensagem', 'Muitas tentativas erradas. A entrada fica bloqueada até ' || to_char(v_depois AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') || '.'),
           'aviso_equipe', '🔒 Central RXSync: entrada bloqueada até ' || to_char(v_depois AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI')
             || ' por tentativas erradas.' || E'\n' || 'IP: ' || COALESCE(NULLIF(p_ip, ''), '?') || ' · ' || COALESCE(NULLIF(p_nav, ''), '?')
             || E'\n\n' || 'Se não foi você, a senha pode ter vazado: troque-a em "Esqueci a senha".');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'E-mail, senha ou código não conferem.'));
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_codigo_conferir(p_finalidade text, p_desafio text, p_codigo text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE dz central_desafios; r jsonb; v_cod text := regexp_replace(COALESCE(p_codigo, ''), '\D', '', 'g');
BEGIN
  r := rx_central_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  SELECT * INTO dz FROM central_desafios WHERE hash = rx_central_sha(p_desafio) AND finalidade = p_finalidade FOR UPDATE;
  IF NOT FOUND OR dz.usado_em IS NOT NULL OR dz.expira_em <= now() THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true,
      'mensagem', 'Este código venceu ou já foi usado. Peça outro.'));
  END IF;
  -- sql/082 (DEC-180): desafio do app autenticador: vale o código do app (30 s, um passo antes e um depois, nunca o
  -- mesmo duas vezes) ou um dos 10 códigos de recuperação (uso único).
  IF dz.codigo_hash = 'totp' THEN
    IF rx_central_totp_ok(v_cod) OR rx_central_recuperacao_usar(p_codigo) THEN
      UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
      RETURN NULL;
    END IF;
    v_cod := 'x';   -- errado: segue a contagem de tentativas abaixo
  END IF;
  IF v_cod !~ '^\d{6}$' OR dz.codigo_hash = 'totp' OR crypt(v_cod, dz.codigo_hash) <> dz.codigo_hash THEN
    UPDATE central_desafios SET tentativas = tentativas + 1, usado_em = CASE WHEN tentativas + 1 >= 5 THEN now() END WHERE id = dz.id;
    r := rx_central_errou('codigo', p_ip, p_nav);
    IF dz.tentativas + 1 >= 5 THEN
      PERFORM rx_central_registrar('codigo_perdido', jsonb_build_object('finalidade', p_finalidade), p_ip, p_nav, NULL);
      IF r ? 'aviso_equipe' THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'recomecar', true,
        'mensagem', 'Código errado 5 vezes. Peça um código novo.'));
    END IF;
    RETURN r;
  END IF;
  UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
  RETURN NULL;
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_preparar(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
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
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_envio(p_desafio text, p_ok boolean, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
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
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui mandar o código por e-mail. Tente de novo em instantes.'),
    'aviso_equipe', '⚠️ Central RXSync: o código de entrada não saiu por e-mail (workflow 04). Confira a credencial do Resend no n8n.');
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_retomar(d jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE r jsonb; l central_lembrancas; v_lembr text; v_token text := rx_central_sorteio(32); v_id bigint; v_mudou text := '';
        v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := left(COALESCE(p_nav, ''), 80); v_tipo text := split_part(COALESCE(p_nav, ''), ' · ', 1);
BEGIN
  r := rx_central_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  IF COALESCE(d->>'lembranca', '') !~ '^[0-9a-f]{64}$' OR (SELECT senha_hash FROM central_acesso WHERE id = 1) IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true));
  END IF;
  SELECT * INTO l FROM central_lembrancas WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
  IF FOUND THEN
    v_lembr := rx_central_sorteio(32);
    UPDATE central_lembrancas SET anterior_hash = atual_hash, anterior_ate = now() + interval '24 hours', atual_hash = rx_central_sha(v_lembr), atual_pendente = v_lembr
     WHERE id = l.id;
  ELSE
    -- Folga de rede: a anterior vale enquanto a nova nunca foi usada, por 24 horas, do mesmo tipo de aparelho, e devolve
    -- a MESMA nova (a página não recebeu a resposta anterior). Fora disso, é cópia: esquece o aparelho e avisa.
    SELECT * INTO l FROM central_lembrancas WHERE anterior_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
    IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre com a senha e o código.')); END IF;
    IF l.atual_pendente IS NULL OR l.anterior_ate <= now() OR l.tipo_aparelho <> v_tipo THEN
      UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'copia' WHERE id = l.id;
      PERFORM rx_central_registrar('aparelho_copia', jsonb_build_object('aparelho', l.id), p_ip, p_nav, NULL);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Por segurança, entre de novo com a senha e o código.'),
        'aviso_equipe', '🛑 Central RXSync: um aparelho tentou entrar com uma lembrança antiga (' || COALESCE(NULLIF(p_nav, ''), '?') || ' · IP '
          || COALESCE(NULLIF(p_ip, ''), '?') || '). O aparelho lembrado "' || l.nome || '" foi esquecido. Se não foi você, troque a senha em "Esqueci a senha".');
    END IF;
    v_lembr := l.atual_pendente;
  END IF;
  IF l.vence_em <= now() OR l.ultimo_uso_em <= now() - interval '30 days' THEN
    UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'vencido' WHERE id = l.id;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Este aparelho precisa entrar de novo com a senha e o código.'));
  END IF;
  IF l.ultimo_ip <> v_ip THEN v_mudou := 'IP novo'; END IF;
  IF l.ultimo_nav <> v_nav THEN v_mudou := CASE WHEN v_mudou = '' THEN 'aparelho novo' ELSE 'IP e aparelho novos' END; END IF;
  UPDATE central_lembrancas SET ultimo_uso_em = now(), ultimo_ip = v_ip, ultimo_nav = v_nav WHERE id = l.id;
  INSERT INTO central_sessoes (token_hash, expira_em, ip, navegador, como, lembranca_id, senha_em)
  VALUES (rx_central_sha(v_token), now() + interval '8 hours', v_ip, v_nav, 'lembranca', l.id, l.senha_em)
  RETURNING id INTO v_id;
  PERFORM rx_central_registrar('entrada', jsonb_build_object('como', 'lembranca', 'aparelho', l.id), p_ip, p_nav, v_id);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_token, 'lembranca', v_lembr),
    'aviso_equipe', CASE WHEN v_mudou <> '' THEN '🔑 Entrada na Central RXSync pelo aparelho lembrado (' || v_mudou || '): ' || rx_central_quando(now()) || E'\n'
      || COALESCE(NULLIF(p_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(p_ip, ''), '?') || ' · lembrado como "' || l.nome || '"'
      || E'\n\n' || 'Se não foi você, abra a Central › Segurança › "Sair de todos os aparelhos" e troque a senha.' ELSE '' END);
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_nivel int;
  v_lembr text;   -- sql/048: lembrança do aparelho (DEC-109), no lugar do Face ID
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    -- sql/048 (DEC-109): sem Face ID. A página diz só se a Central já tem senha; a lembrança do aparelho vai pelo retomar.
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL));

  -- sql/048 (DEC-109): aparelho lembrado. A lembrança muda a cada uso; a página guarda a nova e avisa (lembranca_usada).
  ELSIF p_acao = 'retomar' THEN
    RETURN rx_central_retomar(d, v_ip, v_nav);
  ELSIF p_acao = 'lembranca_usada' THEN
    UPDATE central_lembrancas SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('email', v_ip, v_nav);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: lembra o aparelho, sem perguntar
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'aviso_equipe', s->>'aviso_equipe');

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
    PERFORM rx_central_aparelhos_desativar('senha_nova');   -- sql/048: os aparelhos lembrados também saem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: este aparelho fica lembrado
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'aviso_equipe', s->>'aviso_equipe');
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    -- sql/048: "Sair" esquece também este aparelho (a página manda a lembrança dele).
    IF COALESCE((d->>'esquecer')::boolean, false) AND COALESCE(d->>'lembranca', '') <> '' THEN
      UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'sair' WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL;
    END IF;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_aparelhos_desativar('sair_todos');   -- sql/048: os aparelhos lembrados também saem
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'aviso_equipe', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  -- sql/048 (DEC-109): esquecer um aparelho lembrado (Segurança) e digitar a senha de novo (nível 3).
  ELSIF p_acao = 'aparelho_esquecer' THEN
    UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'esquecido'
     WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END AND desativado_em IS NULL;
    PERFORM rx_central_registrar('aparelho_esquecido', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true),
      'aviso_equipe', '📱 Central RXSync: um aparelho lembrado foi esquecido (Segurança), em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'senha_reconfirmar' THEN
    r := rx_central_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF a.senha_hash IS NULL OR crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    UPDATE central_sessoes SET senha_em = now() WHERE id = v_sessao;
    UPDATE central_lembrancas SET senha_em = now() WHERE id = (SELECT lembranca_id FROM central_sessoes WHERE id = v_sessao);   -- sql/048
    PERFORM rx_central_registrar('senha_reconfirmada', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'config' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'chaves', (SELECT jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'descricao', descricao, 'fase', fase, 'so_por_sql', so_por_sql) ORDER BY fase, chave) FROM central_config),
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao),
      'niveis', rx_central_niveis()));   -- sql/109 (DEC-224): sem o sinal de vida dos workflows 52 e 53

  ELSIF p_acao = 'ligar_chave' THEN
    -- Num toque (DEC-066, substitui o CONFIRMAR da DEC-062): registro, aviso interno e "Desfazer" na página (que é
    -- mudar de novo). Chave "só por SQL" continua recusada (DEC-057).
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
    -- sql/063 (DEC-150): ligar os Termos v7 para quem já é cliente é nível 3 (digitar "Termos v7" e, com a última senha
    -- de mais de 12 horas, a senha de novo): a data da troca é gravada uma vez e não tem volta.
    IF k.chave = 'termos_v7' AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_termos_v7', d, 3);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF NOT rx_central_senha_recente(v_sessao) THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
          'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'aviso_equipe', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  -- Níveis de confirmação (DEC-066, sql/030): conferidos aqui, antes de qualquer edição. Passou: o pedido segue para as
  -- funções de sempre (rx_central_cliente e rx_central_editar, sem mudança), com o "CONFIRMAR" e o código da clínica que
  -- elas esperam.
  v_nivel := rx_central_nivel(p_acao, d);
  -- sql/035 (DEC-085): ação sem nível só passa se for uma leitura da lista fixa; edição sem nível é recusada (antes seguia
  -- como nível 1). Ação desconhecida também para aqui.
  IF v_nivel IS NULL AND NOT (p_acao = ANY (rx_central_leituras())) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sem_nivel', true,
      'mensagem', 'Ação inválida ou sem nível de confirmação: recusada.'));
  END IF;
  IF v_nivel IS NOT NULL THEN
    r := rx_central_conferir_nivel(p_acao, d, v_nivel);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    -- sql/041 (DEC-095): nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas.
    IF v_nivel = 3 AND NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
        'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
  END IF;

  -- sql/059 (#67, DEC-131): enviar o histórico das conversas ao e-mail do cadastro (nível 2, já conferido acima).
  IF p_acao = 'conversas_enviar' THEN
    RETURN rx_central_conversas_enviar(d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/109 (DEC-224): o preço do token da OpenAI (Central › Métricas, custo de IA). Antes ficava na tabela de custos que saiu
  -- com a DEC-224; agora fica em 2 chaves da central_config, só por SQL (não aparecem nos Ajustes) e
  -- mudadas só por esta ação (nível 1, já conferido acima). Mesmo pedido de antes: itens = [{tipo, valor}].
  IF p_acao = 'custo_ia_preco_salvar' THEN
    IF rx_central_cfg('tela_metricas') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A tela Métricas está desligada nos Ajustes da Central (tela_metricas).'));
    END IF;
    IF jsonb_typeof(d->'itens') IS DISTINCT FROM 'array' OR jsonb_array_length(d->'itens') = 0 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Nada para salvar.'));
    END IF;
    -- O valor vem como texto (a página manda "0.0015", já com ponto) ou como número; o mesmo tipo duas vezes é recusado.
    IF EXISTS (SELECT 1 FROM jsonb_array_elements(d->'itens') x
                WHERE jsonb_typeof(x) IS DISTINCT FROM 'object'
                   OR COALESCE(x->>'tipo', '') NOT IN ('preco_mil_tokens_entrada', 'preco_mil_tokens_saida')
                   OR x->'valor' IS NULL OR jsonb_typeof(x->'valor') NOT IN ('number', 'string')
                   OR btrim(x->>'valor') !~ '^[0-9]{1,6}(\.[0-9]{1,8})?$'
                   OR btrim(x->>'valor')::numeric > 100000)
       OR (SELECT count(*) <> count(DISTINCT x->>'tipo') FROM jsonb_array_elements(d->'itens') x) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Preço inválido (tipo ou valor).'));
    END IF;
    UPDATE central_config g SET valor = btrim(x->>'valor')::numeric::text, atualizado_em = now()
      FROM jsonb_array_elements(d->'itens') x WHERE g.chave = x->>'tipo';
    PERFORM rx_central_registrar('custo_ia_preco', jsonb_build_object('itens', d->'itens'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Preço salvo.'));
  END IF;

  -- Aba Clientes (sql/029): ações novas e os limites (com as regras da cláusula 11.4). O desfazer das edições novas
  -- fica aqui; o das antigas continua na rx_central_editar.
  IF p_acao IN ('cliente_sensivel', 'cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes',
                'cliente_editar_recursos', 'editar_limites', 'franquia_aviso_registrar', 'recurso_liberar', 'recurso_revogar',
                'plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                'pagamento_receber_dinheiro', 'asaas_foto_atualizar', 'teste_estender', 'cobranca_teste_definir', 'situacao_suspender',
                'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer',
                'link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar', 'chave_api_limites')
     OR (p_acao = 'desfazer' AND EXISTS (SELECT 1 FROM central_registro rg WHERE rg.id = NULLIF(d->>'registro_id', '')::bigint
                                          AND rg.evento = ANY (rx_central_desfaziveis()))) THEN
    BEGIN
      RETURN rx_central_cliente(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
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
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes'
    WHEN 'cliente_painel_historico' THEN 'tela_cliente_completa' END;   -- sql/060 (#184)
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
    WHEN 'agregados' THEN rx_central_tela_agregados()
    WHEN 'cliente_painel_historico' THEN jsonb_build_object('acessos', rx_painel_acessos(d->>'cliente_id', true)) END;   -- sql/060 (#184)
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'aviso_equipe', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_editar(p_acao text, p_dados jsonb, p_sessao bigint, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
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
      'aviso_equipe', '✏️ Central RXSync: limites de ' || rx_central_nome(c) || ' (' || c.cliente_id || ') mudaram.');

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
      'aviso_equipe', '✏️ Central RXSync: onboarding de ' || rx_central_nome(c) || ' (' || c.cliente_id || ') será reenviado.');

  ELSIF p_acao = 'chave_api_criar' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    v_txt := rx_api_chave_criar(c.cliente_id, left(COALESCE(d->>'nome', ''), 60));
    v_id := rx_central_registrar('chave_api_criada', jsonb_build_object('cliente_id', c.cliente_id, 'prefixo', left(v_txt, 10), 'nome', d->>'nome'), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', v_txt, 'prefixo', left(v_txt, 10), 'registro_id', v_id, 'pode_desfazer', true,
        'mensagem', 'Copie a chave agora: ela não aparece de novo.'),
      'aviso_equipe', '🔑 Central RXSync: chave da API criada para ' || rx_central_nome(c) || ' (' || left(v_txt, 10) || '…).');

  ELSIF p_acao = 'chave_api_revogar' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    SELECT * INTO k FROM api_chaves WHERE id = NULLIF(d->>'id', '')::bigint;
    IF NOT FOUND OR k.revogada_em IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave não encontrada ou já revogada.')); END IF;
    v_n := rx_api_chave_revogar(k.prefixo);
    v_id := rx_central_registrar('chave_api_revogada', jsonb_build_object('cliente_id', k.cliente_id, 'prefixo', k.prefixo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'revogadas', v_n, 'registro_id', v_id, 'pode_desfazer', false),
      'aviso_equipe', '🔑 Central RXSync: chave da API ' || k.prefixo || '… revogada (' || k.cliente_id || ').');

  ELSIF p_acao = 'aviso_destino_definir' THEN
    IF rx_central_cfg('editar_avisos_eventos') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    SELECT jsonb_build_object('servidor', substring(url FROM '^https://([^/]+)'), 'ativo', ativo) INTO v_antes FROM avisos_destinos WHERE cliente_id = c.cliente_id;
    v_txt := rx_aviso_destino_definir(c.cliente_id, d->>'url');
    v_depois := jsonb_build_object('servidor', substring(btrim(d->>'url') FROM '^https://([^/]+)'), 'ativo', true);
    v_id := rx_central_registrar('avisos_eventos_destino', jsonb_build_object('cliente_id', c.cliente_id, 'antes', v_antes, 'depois', v_depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'segredo', v_txt, 'antes', v_antes, 'depois', v_depois, 'registro_id', v_id, 'pode_desfazer', false,
        'mensagem', 'Copie o segredo agora e passe ao sistema da clínica: ele não aparece de novo.'),
      'aviso_equipe', '📡 Central RXSync: endereço dos avisos de eventos de ' || rx_central_nome(c) || ' definido (' || COALESCE(v_depois->>'servidor', '?') || ').');

  ELSIF p_acao = 'aviso_destino_desligar' THEN
    IF rx_central_cfg('editar_avisos_eventos') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    IF NOT rx_aviso_destino_desligar(c.cliente_id) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os avisos dessa clínica já estavam desligados.'));
    END IF;
    v_id := rx_central_registrar('avisos_eventos_desligados', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pode_desfazer', false,
        'mensagem', 'Desligado. Para ligar de novo, defina o endereço (gera um segredo novo).'),
      'aviso_equipe', '📡 Central RXSync: avisos de eventos de ' || rx_central_nome(c) || ' desligados.');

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
      'aviso_equipe', '↩️ Central RXSync: edição desfeita (' || rg.evento || ', ' || COALESCE(rg.detalhe->>'cliente_id', '') || ').');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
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
      'aviso_equipe', '↩️ Central RXSync: edição desfeita (' || rg.evento || ', ' || rx_central_nome(c) || ', ' || c.cliente_id || ').');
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
      'aviso_equipe', '🔓 Central RXSync: liberação de "' || lib.recurso || '" revogada para ' || rx_central_nome(c) || ' (' || lib.cliente_id || ').');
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
      'aviso_equipe', '🔑 Central RXSync: limites da chave ' || (r ->> 'prefixo') || '… mudaram (' || (r ->> 'cliente_id') || ').');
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
      'aviso_equipe', '🧪 Central RXSync: clínica de teste da cobrança ' || CASE WHEN COALESCE(d ->> 'cliente_id', '') = '' THEN 'desligada.'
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
      'aviso_equipe', '✏️ Central RXSync: ' || v_grupo || ' de ' || v_nome || ' (' || c.cliente_id || ') mudou: '
        || (SELECT string_agg(x, ', ') FROM jsonb_object_keys(linha) x) || '.');
  END IF;

  -- ---------- aviso de limitação da franquia (cláusula 11.4): o Jean confirma que avisou a clínica
  IF p_acao = 'franquia_aviso_registrar' THEN
    v_id := rx_central_registrar('aviso_limitacao_franquia', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Aviso registrado. A limitação pode ser ligada a partir de ' || to_char(hoje + 15, 'DD/MM/YYYY') || ', se a clínica seguir acima da franquia.'),
      'aviso_equipe', '📣 Central RXSync: aviso de limitação da franquia registrado para ' || v_nome || ' (' || c.cliente_id || ').');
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
      'aviso_equipe', '🔓 Central RXSync: "' || v_txt || '" liberado para ' || v_nome || ' (' || c.cliente_id || ')'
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
      'aviso_equipe', '💳 Central RXSync: ' || CASE WHEN p_acao = 'plano_trocar' THEN 'plano' ELSE 'preço especial' END || ' de ' || v_nome || ' (' || c.cliente_id || '): '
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
      'aviso_equipe', '💳 Central RXSync: ' || v_tg || ' — ' || v_nome || ' (' || c.cliente_id || ').' || CASE WHEN v_ped IS NOT NULL THEN ' Pedido ' || v_ped || ' na fila.' ELSE '' END);
  END IF;

  IF p_acao = 'asaas_foto_atualizar' THEN
    IF NOT rx_asaas_id_ok(c.asaas_cliente_id) THEN RAISE EXCEPTION 'A clínica ainda não tem cadastro no Asaas.'; END IF;
    IF EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = c.cliente_id AND tipo = 'foto' AND status IN ('pendente', 'enviando')) THEN
      RAISE EXCEPTION 'Já há uma atualização da foto na fila.';
    END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'foto', 'GET', '/payments?customer=' || btrim(c.asaas_cliente_id) || '&limit=20', '{}', '{}', 'atualizar a foto', p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pedido_asaas', v_ped, 'mensagem', 'A foto do Asaas é atualizada em até 15 minutos.'));
  END IF;

  -- ---------- estender o teste (DEC-065): até 30 dias a mais no total, com aviso interno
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
      'aviso_equipe', '⏳ Central RXSync: teste de ' || v_nome || ' (' || c.cliente_id || ') estendido em ' || (d ->> 'dias') || ' dia(s), até '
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
      'email_clinica', v_email, 'aviso_equipe', v_tg);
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
    'aviso_equipe', '🔗 Central RXSync: ' || CASE p_acao WHEN 'link_painel_novo' THEN 'todos os acessos ao painel encerrados' WHEN 'link_painel_reenviar' THEN 'instruções do painel reenviadas'
      ELSE 'link de conexão reenviado' END || ' — ' || v_nome || ' (' || c.cliente_id || ').');
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_clinicas(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        c cadastro; r jsonb; v_nome text; v_id bigint; v_res jsonb; v_email jsonb; v_novo text; v_antigo text; u painel_usuarios;
        v_ids text[]; v_nivel int; n int := 0; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
        v_login_muda boolean := false; v_mod text; v_campos jsonb; v_partes text[] := '{}'; v_tg text[] := '{}';
        v_prox date; v_venc date; v_max date; v_ate date; v_dias int; v_valor numeric; v_ciclo text; v_desc text; v_ped bigint; v_antes text;
        v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  -- sql/093 (DEC-205 e DEC-206): congelar, renovar, reativar e o cadastro numa folha só; o e-mail de entrada e a modalidade
  -- (cliente_editar_login e cliente_editar_modalidade, sql/086) saem: passam pelo cliente_editar_cadastro.
  IF p_acao NOT IN ('cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste',
                    'cliente_congelar', 'cliente_congelar_renovar', 'cliente_descongelar', 'cliente_editar_cadastro') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  -- A chave de sempre da situação da clínica (Ajustes da Central); a modalidade e o login são do Cadastro.
  IF rx_central_cfg(CASE WHEN p_acao = 'cliente_editar_cadastro' THEN 'editar_empresa' ELSE 'editar_situacao' END) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true,
      'chave', CASE WHEN p_acao = 'cliente_editar_cadastro' THEN 'editar_empresa' ELSE 'editar_situacao' END, 'mensagem', 'Edição desligada.'));
  END IF;

  -- ---- várias clínicas de teste de uma vez: "EXCLUIR" e o número de clínicas
  IF p_acao = 'cliente_excluir_lote' THEN
    v_ids := ARRAY(SELECT DISTINCT x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'ids') = 'array' THEN d->'ids' ELSE '[]' END) x WHERE x <> '');
    IF cardinality(v_ids) = 0 OR cardinality(v_ids) > 50 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha de 1 a 50 clínicas de teste.'));
    END IF;
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Toque em Confirmar para seguir.'));
    END IF;
    IF upper(btrim(COALESCE(d->>'confirmacao_nome', ''))) <> 'EXCLUIR' OR COALESCE(d->>'quantas', '') <> cardinality(v_ids)::text THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3,
        'mensagem', 'Para confirmar, digite EXCLUIR e o número de clínicas (' || cardinality(v_ids) || ').'));
    END IF;
    IF NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
        'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
    IF EXISTS (SELECT 1 FROM unnest(v_ids) i WHERE NOT EXISTS (SELECT 1 FROM cadastro k WHERE k.cliente_id = i AND btrim(COALESCE(k.interna, '')) = 'SIM')) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só clínicas de teste podem ser excluídas de uma vez. Nada foi apagado.'));
    END IF;
    FOR c IN SELECT * FROM cadastro WHERE cliente_id = ANY (v_ids) AND btrim(COALESCE(status, '')) NOT IN ('Excluir agora', 'Dados apagados') ORDER BY row_number LOOP
      PERFORM rx_clinica_apagar_ja(c, v_sessao);
      n := n + 1;
    END LOOP;
    v_id := rx_central_registrar('clinicas_teste_excluidas', jsonb_build_object('clientes', to_jsonb(v_ids), 'quantas', n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluidas', n,
        'mensagem', CASE WHEN n = 1 THEN '1 clínica de teste excluída.' ELSE n || ' clínicas de teste excluídas.' END
          || ' O WhatsApp e o Chatwoot delas saem agora.'),
      -- sql/093 (DEC-205): o 04 chama o 31 na hora para apagar o que fica fora do banco
      'agora', (SELECT jsonb_agg(jsonb_build_object('cliente_id', i, 'acao', 'apagar')) FROM unnest(v_ids) i),
      'aviso_equipe', '🗑️ Central RXSync: ' || n || ' clínica(s) de teste excluída(s) (' || array_to_string(v_ids, ', ') || ').');
  END IF;

  -- ---- uma clínica
  SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  v_nome := rx_central_nome(c);
  v_nivel := (rx_central_niveis() #>> ARRAY['acoes', p_acao])::int;
  -- sql/093 (DEC-206): no cadastro numa folha só, trocar o e-mail de entrada do dono sobe para o nível 3 (o nome da clínica),
  -- como era no botão sozinho. O e-mail é conferido antes de qualquer gravação.
  IF p_acao = 'cliente_editar_cadastro' THEN
    v_novo := lower(btrim(COALESCE(d->>'login_email', '')));
    IF v_novo <> '' THEN
      SELECT * INTO u FROM painel_usuarios WHERE cliente_id = c.cliente_id AND papel = 'dono' ORDER BY id LIMIT 1;
      IF u.id IS NULL THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica ainda não tem conta no painel (ela nasce no go-live): o e-mail de entrada não muda agora.'));
      END IF;
      IF u.email <> v_novo THEN
        IF v_novo !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' OR length(v_novo) > 200 THEN
          RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'E-mail de entrada inválido.'));
        END IF;
        IF EXISTS (SELECT 1 FROM painel_usuarios WHERE email = v_novo) THEN
          RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail de entrada já entra em outro painel.'));
        END IF;
        v_login_muda := true; v_nivel := 3;
      END IF;
    END IF;
    v_mod := COALESCE(d->>'modalidade', '');
    IF v_mod <> '' AND v_mod <> lower(btrim(COALESCE(c.modalidade, ''))) THEN
      IF btrim(COALESCE(c.interna, '')) <> 'SIM' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A modalidade só muda na clínica de teste.'));
      END IF;
      IF v_mod NOT IN ('teste', 'contratado') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Modalidade: teste ou contratado.'));
      END IF;
    ELSE v_mod := '';
    END IF;
    v_campos := CASE WHEN jsonb_typeof(d->'campos') = 'object' THEN d->'campos' ELSE '{}' END;
    IF v_campos = '{}' AND NOT v_login_muda AND v_mod = '' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Nada mudou.'));
    END IF;
  END IF;
  r := rx_central_conferir_nivel(p_acao, d, v_nivel);
  IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
  IF v_nivel = 3 AND NOT rx_central_senha_recente(v_sessao) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
      'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
  END IF;

  IF p_acao = 'cliente_excluir' THEN
    IF btrim(COALESCE(c.status, '')) IN ('Excluir agora', 'Dados apagados') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta clínica já foi excluída.'));
    END IF;
    IF btrim(COALESCE(c.interna, '')) = 'SIM' THEN
      v_res := rx_clinica_apagar_ja(c, v_sessao);
      v_id := rx_central_registrar('clinica_teste_excluida', jsonb_build_object('cliente_id', c.cliente_id), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluida', true,
          'mensagem', 'Clínica de teste excluída. O WhatsApp e o Chatwoot dela saem agora.'),
        'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'apagar')),
        'aviso_equipe', '🗑️ Central RXSync: clínica de teste ' || v_nome || ' (' || c.cliente_id || ') excluída.');
    END IF;
    IF length(btrim(COALESCE(d->>'motivo', ''))) < 5 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo (5 letras ou mais).'));
    END IF;
    -- sql/093 (DEC-205): a clínica pediu para apagar agora e abriu mão dos 15 dias da cláusula 19.2. Apaga tudo na hora
    -- (o banco aqui; a Evolution e o Chatwoot pelo 31, chamado na hora) e guarda só o mínimo: o cadastro e o aceite (5
    -- anos, DEC-168), o pedido (combinados_comerciais) e o registro da Central.
    IF COALESCE(d->>'a_pedido', '') = 'true' THEN
      IF length(btrim(COALESCE(d->>'combinado', ''))) < 5 THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva como a clínica pediu para apagar agora (por exemplo, "e-mail de 10/11 do dono").'));
      END IF;
      INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
      VALUES (c.cliente_id, 'exclusao_a_pedido', jsonb_build_object('status_antes', btrim(COALESCE(c.status, '')), 'abriu_mao_15_dias', true),
              left(btrim(d->>'motivo'), 300), left(btrim(d->>'combinado'), 300), v_sessao);
      v_email := rx_central_email(c, 'Seus dados na RXSync foram apagados',
        '<p>Como você pediu, a conta de <strong>' || rx_html(v_nome) || '</strong> foi encerrada e os dados de atendimento foram apagados hoje, '
        || '<strong>' || to_char(v_hoje, 'DD/MM/YYYY') || '</strong>: agenda, pacientes, conversas, o painel e a conexão do WhatsApp.</p>'
        || '<p>Ficam guardados só o cadastro do contrato, o registro do aceite dos Termos e o seu pedido, por 5 anos, como a lei pede. '
        || 'O número do WhatsApp continua sendo seu.</p>');
      v_res := rx_clinica_apagar_ja(c, v_sessao);
      v_id := rx_central_registrar('clinica_excluida_a_pedido', jsonb_build_object('cliente_id', c.cliente_id, 'motivo', left(btrim(d->>'motivo'), 300)), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluida', true,
          'mensagem', 'Clínica excluída a pedido dela. Os dados saíram agora; o WhatsApp e o Chatwoot saem em seguida. O cadastro e o aceite ficam guardados 5 anos.'),
        'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'apagar')),
        'email_clinica', v_email,
        'aviso_equipe', '🗑️ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') excluída a pedido dela (dados apagados agora).');
    END IF;
    -- clínica de verdade, sem o pedido: encerra o contrato hoje; os dados saem em 15 dias (cláusula 19.3). Desde o sql/093,
    -- a assistente para e o WhatsApp desconecta na hora (cláusula 19.1); o 31 cancela a assinatura na rodada das 8h10.
    IF btrim(COALESCE(c.status, '')) = 'Cancelado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O contrato desta clínica já foi encerrado. Os dados saem 15 dias depois do encerramento.'));
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', v_hoje::text, 'ativo', 'NAO', 'atualizado_em', v_agora));
    v_email := rx_central_email(c, 'Encerramento da assinatura RXSync',
      '<p>A assinatura de <strong>' || rx_html(v_nome) || '</strong> foi encerrada hoje, <strong>' || to_char(v_hoje, 'DD/MM/YYYY') || '</strong>.</p>'
      || '<p>A assistente parou de atender e o WhatsApp foi desconectado da RXSync. Nos próximos 15 dias, até <strong>' || to_char(v_hoje + 15, 'DD/MM/YYYY')
      || '</strong>, você pode pedir o histórico das conversas, a agenda e os pacientes respondendo este e-mail. Depois disso, os dados de atendimento '
      || 'são apagados. O cadastro e o aceite dos Termos ficam guardados por 5 anos, como a lei pede.</p>');
    v_id := rx_central_registrar('cancelamento_hoje', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('cancelar_em', c.cancelar_em),
              'depois', jsonb_build_object('cancelar_em', v_hoje::text), 'motivo', left(btrim(d->>'motivo'), 300)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'encerrada', true,
        'mensagem', 'Contrato encerrado hoje: a assistente parou e o WhatsApp desconecta agora. Os dados saem em ' || to_char(v_hoje + 15, 'DD/MM/YYYY') || '.'),
      'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'desconectar')),
      'email_clinica', v_email,
      'aviso_equipe', '🛑 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') encerrada hoje pela Central (WhatsApp desconectado agora; dados saem em '
        || to_char(v_hoje + 15, 'DD/MM/YYYY') || ').');
  END IF;

  -- ---- sql/093 (DEC-206): congelar, renovar e reativar
  IF p_acao = 'cliente_congelar' THEN
    IF lower(btrim(COALESCE(c.modalidade, ''))) <> 'contratado' OR btrim(COALESCE(c.status, '')) <> 'Ativo' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só dá para congelar uma clínica contratada e no ar (situação Ativo).'));
    END IF;
    IF btrim(COALESCE(c.cancelar_em, '')) <> '' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O cancelamento está agendado: desfaça antes de congelar.'));
    END IF;
    IF EXISTS (SELECT 1 FROM asaas_fotos f, jsonb_array_elements(CASE WHEN jsonb_typeof(f.cobrancas) = 'array' THEN f.cobrancas ELSE '[]' END) x
                WHERE f.cliente_id = c.cliente_id AND x->>'status' = 'OVERDUE') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Há cobrança vencida: receba ou combine antes de congelar.'));
    END IF;
    IF length(btrim(COALESCE(d->>'motivo', ''))) < 5 OR length(btrim(COALESCE(d->>'combinado', ''))) < 5 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo e como foi combinado com a clínica (5 letras ou mais em cada).'));
    END IF;
    SELECT min((x->>'vencimento')::date) INTO v_prox FROM asaas_fotos f,
           jsonb_array_elements(CASE WHEN jsonb_typeof(f.cobrancas) = 'array' THEN f.cobrancas ELSE '[]' END) x
     WHERE f.cliente_id = c.cliente_id AND x->>'status' = 'PENDING' AND COALESCE(x->>'taxa', 'false') <> 'true'
       AND COALESCE(x->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$';
    v_ate := v_hoje + 90;
    IF rx_asaas_id_ok(btrim(COALESCE(c.asaas_assinatura_id, ''))) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'cancelar_assinatura', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}',
                 jsonb_build_object('asaas_assinatura_id', '', 'asaas_valor', ''), 'Clínica congelada pela Central', v_sessao);
    END IF;
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'congelamento', jsonb_build_object('de', v_hoje, 'ate', v_ate, 'proximo_vencimento', v_prox),
            left(btrim(d->>'motivo'), 300), left(btrim(d->>'combinado'), 300), v_sessao);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Congelado', 'ativo', 'NAO',
      'congelado_em', v_hoje::text, 'congelado_ate', v_ate::text, 'congelado_status_antes', btrim(c.status),
      'congelado_proximo_venc', COALESCE(v_prox::text, ''), 'atualizado_em', v_agora));
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
    v_email := rx_central_email(c, 'Sua conta RXSync foi congelada',
      '<p>Como combinado, a conta de <strong>' || rx_html(v_nome) || '</strong> está congelada desde hoje, <strong>' || to_char(v_hoje, 'DD/MM/YYYY')
      || '</strong>, até <strong>' || to_char(v_ate, 'DD/MM/YYYY') || '</strong>.</p>'
      || '<p>Enquanto ela estiver congelada, não há cobrança, a assistente não atende, o painel fica fechado e o WhatsApp é desconectado da RXSync '
      || '(o número continua seu e funciona normalmente no celular). A agenda, os pacientes, as conversas e a configuração ficam guardados.</p>'
      || '<p>Se precisar dos seus dados nesse período, responda este e-mail: mandamos o histórico das conversas, a agenda e os pacientes em planilha. '
      || 'Para voltar, também é só responder.</p>');
    v_id := rx_central_registrar('clinica_congelada', jsonb_build_object('cliente_id', c.cliente_id, 'ate', v_ate, 'pedido_asaas', v_ped,
              'motivo', left(btrim(d->>'motivo'), 300)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Clínica congelada até ' || to_char(v_ate, 'DD/MM/YYYY') || '. A assinatura do Asaas é cancelada em até 15 minutos e o WhatsApp desconecta agora.'),
      'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'desconectar')),
      'email_clinica', v_email,
      'aviso_equipe', '🧊 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') congelada até ' || to_char(v_ate, 'DD/MM/YYYY') || '.');
  END IF;

  IF p_acao = 'cliente_congelar_renovar' THEN
    IF btrim(COALESCE(c.status, '')) <> 'Congelado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não está congelada.'));
    END IF;
    v_ate := GREATEST(COALESCE(rx_central_dia(c.congelado_ate), v_hoje), v_hoje) + 90;
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'congelamento_renovado', jsonb_build_object('antes', c.congelado_ate, 'depois', v_ate),
            COALESCE(NULLIF(left(btrim(COALESCE(d->>'motivo', '')), 300), ''), 'Renovado pela Central'), left(btrim(COALESCE(d->>'combinado', '')), 300), v_sessao);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'congelado_ate', v_ate::text, 'atualizado_em', v_agora));
    v_id := rx_central_registrar('congelamento_renovado', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('congelado_ate', c.congelado_ate),
              'depois', jsonb_build_object('congelado_ate', v_ate::text)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'mensagem', 'Congelamento renovado até ' || to_char(v_ate, 'DD/MM/YYYY') || '.'),
      'aviso_equipe', '🧊 Central RXSync: congelamento de ' || v_nome || ' (' || c.cliente_id || ') renovado até ' || to_char(v_ate, 'DD/MM/YYYY') || '.');
  END IF;

  IF p_acao = 'cliente_descongelar' THEN
    IF btrim(COALESCE(c.status, '')) <> 'Congelado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não está congelada.'));
    END IF;
    v_venc := CASE WHEN COALESCE(d->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN (d->>'vencimento')::date END;
    -- sql/103 (DEC-215, a D-R1 do pente fino): no plano anual à vista (assinatura anual no Asaas), o limite é o vencimento
    -- sugerido (o que ela tinha mais os dias congelados, a mesma conta da rx_central_tela_cliente), até 12 meses; nos
    -- outros, continua até 90 dias.
    v_max := v_hoje + 90;
    IF lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' AND lower(btrim(COALESCE(c._forma_pagamento, ''))) = 'avista' THEN
      v_max := GREATEST(v_max, LEAST(COALESCE(rx_central_dia(c.congelado_proximo_venc) + (v_hoje - COALESCE(rx_central_dia(c.congelado_em), v_hoje)), v_hoje), v_hoje + 366));
    END IF;
    IF v_venc IS NULL OR v_venc <= v_hoje OR v_venc > v_max THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o próximo vencimento: depois de hoje e até '
        || to_char(v_max, 'DD/MM/YYYY') || CASE WHEN v_max = v_hoje + 90 THEN ' (90 dias).' ELSE ' (o vencimento que ela tinha mais os dias congelados).' END));
    END IF;
    v_valor := rx_central_valor(c.valor_mensal);
    IF COALESCE(v_valor, 0) <= 0 OR NOT rx_asaas_id_ok(btrim(COALESCE(c.asaas_cliente_id, ''))) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não tem valor ou cliente no Asaas: confira a aba Cobrança antes de reativar.'));
    END IF;
    v_dias := GREATEST(v_hoje - COALESCE(rx_central_dia(c.congelado_em), v_hoje), 0);
    v_ciclo := CASE WHEN lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' AND lower(btrim(COALESCE(c._forma_pagamento, ''))) = 'avista' THEN 'YEARLY' ELSE 'MONTHLY' END;
    v_desc := 'RXSync — Plano ' || COALESCE(NULLIF(btrim(c.plano), ''), 'RXSync') || ' ('
      || CASE WHEN v_ciclo = 'YEARLY' THEN 'anual à vista' WHEN lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' THEN 'anual em 12x' ELSE 'mensal' END || ')';
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'assinatura_recriar', 'POST', '/subscriptions',
               jsonb_build_object('customer', btrim(c.asaas_cliente_id), 'billingType', 'UNDEFINED', 'value', v_valor, 'nextDueDate', v_venc::text,
                 'cycle', v_ciclo, 'description', v_desc, 'externalReference', c.cliente_id),
               '{}', 'Clínica reativada pela Central (assinatura nova)', v_sessao);
    v_antes := COALESCE(NULLIF(btrim(c.congelado_status_antes), ''), 'Ativo');
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'congelamento_fim', jsonb_build_object('de', c.congelado_em, 'ate', v_hoje, 'dias', v_dias, 'proximo_vencimento', v_venc),
            COALESCE(NULLIF(left(btrim(COALESCE(d->>'motivo', '')), 300), ''), 'Reativada pela Central'), left(btrim(COALESCE(d->>'combinado', '')), 300), v_sessao);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'status', v_antes,
      'ativo', CASE WHEN v_antes = 'Ativo' THEN 'SIM' ELSE 'NAO' END,
      'congelado_em', '', 'congelado_ate', '', 'congelado_status_antes', '', 'congelado_proximo_venc', '',
      'congelado_dias_total', (COALESCE(NULLIF(regexp_replace(c.congelado_dias_total, '\D', '', 'g'), '')::int, 0) + v_dias)::text,
      'atualizado_em', v_agora));
    v_email := rx_central_email(c, 'Sua conta RXSync foi reativada',
      '<p>A conta de <strong>' || rx_html(v_nome) || '</strong> foi reativada hoje, <strong>' || to_char(v_hoje, 'DD/MM/YYYY') || '</strong>. '
      || 'A próxima mensalidade vence em <strong>' || to_char(v_venc, 'DD/MM/YYYY') || '</strong>: o link de pagamento chega por e-mail.</p>'
      || '<p>O painel já abre de novo. Para a assistente voltar a atender, conecte o WhatsApp no painel: '
      || 'Conta › WhatsApp da clínica › "Reconectar ou trocar o número", e leia o código com o celular da clínica.</p>');
    v_id := rx_central_registrar('clinica_reativada', jsonb_build_object('cliente_id', c.cliente_id, 'dias_congelada', v_dias,
              'proximo_vencimento', v_venc, 'pedido_asaas', v_ped), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Clínica reativada. A assinatura nova é criada no Asaas em até 15 minutos, com vencimento em ' || to_char(v_venc, 'DD/MM/YYYY')
          || '. A clínica conecta o WhatsApp de novo pelo painel.'),
      'email_clinica', v_email,
      'aviso_equipe', '♻️ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') reativada depois de ' || v_dias || ' dia(s) congelada.');
  END IF;

  -- ---- sql/093 (DEC-206): o cadastro numa folha só (contato e empresa, e-mail de entrada do dono e a modalidade da de teste)
  IF p_acao = 'cliente_editar_cadastro' THEN
    IF v_campos <> '{}' THEN
      -- a mesma regra da edição da empresa (rx_central, sql/029): a cópia fixa do aceite antes da 1ª edição
      r := rx_central('cliente_editar_empresa', p_sessao, jsonb_build_object('cliente_id', c.cliente_id, 'campos', v_campos,
             'confirmacao', d->>'confirmacao', 'confirmacao_nome', d->>'confirmacao_nome'), p_ip, p_nav);
      IF COALESCE((r #>> '{resposta,ok}')::boolean, false) IS NOT TRUE THEN RETURN r; END IF;
      v_partes := array_append(v_partes, 'os dados da empresa e do contato'::text);
      IF COALESCE(r->>'aviso_equipe', '') <> '' THEN v_tg := array_append(v_tg, r->>'aviso_equipe'); END IF;
    END IF;
    IF v_login_muda THEN
      v_antigo := u.email;
      UPDATE painel_usuarios SET email = v_novo WHERE id = u.id;
      UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE usuario_id = u.id AND encerrada_em IS NULL;
      DELETE FROM painel_aparelhos WHERE usuario_id = u.id;
      UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = u.id AND usado_em IS NULL;
      v_email := rx_central_email(c, 'O e-mail de entrada no Painel RXSync mudou',
        '<p>O e-mail de entrada do painel de <strong>' || rx_html(v_nome) || '</strong> mudou de <strong>' || rx_html(v_antigo)
        || '</strong> para <strong>' || rx_html(v_novo) || '</strong>, a pedido da clínica.</p>'
        || '<p>A senha continua a mesma. Os aparelhos lembrados saíram: entre de novo com o e-mail novo. Se você não pediu esta troca, responda este e-mail.</p>');
      IF v_email IS NOT NULL THEN v_email := v_email || jsonb_build_object('para', v_antigo, 'cc', v_novo); END IF;
      PERFORM rx_central_registrar('login_dono_trocado', jsonb_build_object('cliente_id', c.cliente_id), v_ip, v_nav, v_sessao);
      v_partes := array_append(v_partes, 'o e-mail de entrada do dono (o aviso vai ao antigo e ao novo)'::text);
      v_tg := array_append(v_tg, ('🔑 Central RXSync: e-mail de entrada do painel de ' || v_nome || ' (' || c.cliente_id || ') trocado.')::text);
    END IF;
    IF v_mod <> '' THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'modalidade', v_mod, 'atualizado_em', v_agora));
      PERFORM rx_central_registrar('modalidade_trocada', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('modalidade', c.modalidade),
                'depois', jsonb_build_object('modalidade', v_mod)), v_ip, v_nav, v_sessao);
      v_partes := array_append(v_partes, 'a modalidade'::text);
    END IF;
    v_id := rx_central_registrar('cadastro_editado', jsonb_build_object('cliente_id', c.cliente_id, 'partes', to_jsonb(v_partes)), v_ip, v_nav, v_sessao);
    -- a resposta da empresa (antes e depois mascarados, o pedido ao Asaas) segue junto, com a mensagem do que mudou
    RETURN jsonb_build_object('resposta', COALESCE(r->'resposta', '{}') || jsonb_build_object('ok', true, 'registro_id', COALESCE((r #>> '{resposta,registro_id}')::bigint, v_id),
        'mensagem', 'Salvo: ' || array_to_string(v_partes, ', ', '') || '.'),
      'email_clinica', v_email,
      'aviso_equipe', array_to_string(v_tg, E'\n'));
  END IF;

  IF p_acao = 'cliente_marcar_teste' THEN
    IF btrim(COALESCE(c.interna, '')) = 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ela já é uma clínica de teste.'));
    END IF;
    IF NOT rx_clinica_nunca_pagou(c) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta clínica já pagou alguma vez: ela não pode virar teste. Para encerrar, use "Excluir a clínica".'));
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'interna', 'SIM', 'atualizado_em', v_agora));
    v_id := rx_central_registrar('clinica_marcada_teste', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('interna', c.interna),
              'depois', jsonb_build_object('interna', 'SIM')), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Marcada como clínica de teste: ela sai dos números e pode ser excluída na hora.'),
      'aviso_equipe', '🧪 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') marcada como clínica de teste.');
  END IF;

  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_extra(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        a central_acesso; r jsonb; seg bytea; v_b32 text; v_cods text[] := '{}'; v_c text; i int; n int; ep text := COALESCE(d->>'endpoint', '');
        v_cats text[] := ARRAY['vendas', 'clientes', 'financeiro', 'alertas', 'suporte', 'painel', 'sistema', 'entradas', 'falhas', 'avx'];
BEGIN
  -- O aparelho pergunta o que há de novo (o service worker, sem sessão): só com a chave da inscrição; só números.
  IF p_acao = 'push_resumo' THEN
    IF NOT EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep AND chave_hash = rx_central_sha(COALESCE(d->>'chave', ''))) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL AND recebido_em > now() - interval '7 days'),
      'por_assunto', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos
                       WHERE lido_em IS NULL AND recebido_em > now() - interval '1 day' GROUP BY 1) t)));
  END IF;
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  -- ---- os Termos v8 para quem já é cliente (sql/083, como a termos_v7 do sql/063): ligar é nível 3 e não tem volta.
  IF p_acao = 'ligar_chave' AND d->>'chave' = 'termos_v8' THEN
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    IF d->>'valor' = 'SIM' AND rx_central_cfg('termos_v8') <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_termos_v8', d, 3);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF NOT rx_central_senha_recente(v_sessao) THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true, 'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
    END IF;
    r := jsonb_build_object('antes', rx_central_cfg('termos_v8'), 'depois', d->>'valor');
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'termos_v8';
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'termos_v8') || r, v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'termos_v8') || r, 'aviso_equipe', '🎚️ Central RXSync: chave "termos_v8" de ' || (r->>'antes') || ' para ' || (r->>'depois') || '.');
  END IF;
  -- ---- a central de avisos (DEC-179)
  IF p_acao = 'avisos_ver' THEN
    IF rx_central_cfg('tela_avisos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_avisos', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', x.id, 'recebido_em', x.recebido_em, 'categoria', x.categoria, 'tipo', x.tipo,
                   'cliente_id', x.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = x.cliente_id LIMIT 1),
                   'texto', x.texto, 'lido', x.lido_em IS NOT NULL) ORDER BY x.recebido_em DESC), '[]')
                 FROM (SELECT * FROM central_avisos
                        WHERE (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria')
                          AND (COALESCE((d->>'nao_lidos')::boolean, false) IS FALSE OR lido_em IS NULL)
                          AND (COALESCE(d->>'busca', '') = '' OR rx_texto_busca(texto || ' ' || tipo) LIKE '%' || rx_texto_busca(d->>'busca') || '%')
                        ORDER BY recebido_em DESC LIMIT 300) x),
      'nao_lidos', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos WHERE lido_em IS NULL GROUP BY 1) t),
      'total_nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL)));
  ELSIF p_acao = 'avisos_lidos' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL
       AND (jsonb_typeof(d->'ids') IS DISTINCT FROM 'array' OR id IN (SELECT x::bigint FROM jsonb_array_elements_text(d->'ids') x WHERE x ~ '^\d{1,18}$'))
       AND (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria');
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'marcados', n));
  ELSIF p_acao = 'aviso_apagar' THEN
    DELETE FROM central_avisos WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', n = 1, 'mensagem', CASE WHEN n = 1 THEN 'Aviso apagado.' ELSE 'Aviso não encontrado.' END));
  ELSIF p_acao = 'avisos_apagar_lidos' THEN
    r := rx_central_conferir_nivel('avisos_apagar_lidos', d, 2);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    DELETE FROM central_avisos WHERE lido_em IS NOT NULL;
    GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM rx_central_registrar('avisos_apagados', jsonb_build_object('quantos', n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'apagados', n, 'mensagem', n || CASE WHEN n = 1 THEN ' aviso apagado.' ELSE ' avisos apagados.' END));
  ELSIF p_acao = 'aviso_teste' THEN
    -- "Mandar alerta de teste": o 04 manda ao 02 como um alerta de verdade (Central, notificação e e-mail dos urgentes).
    PERFORM rx_central_registrar('aviso_teste', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Alerta de teste enviado. Ele chega em Avisos, como notificação e por e-mail.'),
      'aviso_categoria', 'alertas', 'aviso_equipe', '🧪 Alerta de teste da Central (pedido em ' || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') || '). Pode apagar.');

  -- ---- o app autenticador saiu (DEC-186): o código de entrada vai para o e-mail de cadastro.
  ELSIF p_acao IN ('totp_estado', 'totp_iniciar', 'totp_codigos_novos', 'totp_ativar') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'ativo', false,
      'mensagem', 'A Central não usa mais app autenticador: o código de entrada chega no e-mail de cadastro.'));
  ELSE
    -- ---- notificações no aparelho (DEC-181)
    IF p_acao = 'push_chave' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', rx_central_cfg('push_vapid_publica') <> '', 'publica', rx_central_cfg('push_vapid_publica'),
        'inscrito', EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep), 'assuntos', (SELECT to_jsonb(assuntos) FROM central_push WHERE endpoint = ep),
        'mensagem', CASE WHEN rx_central_cfg('push_vapid_publica') = '' THEN 'As notificações ficam prontas em até 1 hora (o servidor prepara a chave). Tente de novo depois.' END));
    ELSIF p_acao = 'push_inscrever' THEN
      IF NOT rx_push_endpoint_ok(ep) OR COALESCE(d->>'chave', '') !~ '^[A-Za-z0-9_-]{32,64}$' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este aparelho não aceita notificações daqui.'));
      END IF;
      INSERT INTO central_push (endpoint, chave_hash, aparelho, assuntos, sessao_id)
      VALUES (ep, rx_central_sha(d->>'chave'), v_nav,
              ARRAY(SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'assuntos') = 'array' THEN d->'assuntos' ELSE '[]' END) x WHERE x = ANY (v_cats)), v_sessao)
      ON CONFLICT (endpoint) DO UPDATE SET chave_hash = EXCLUDED.chave_hash, aparelho = EXCLUDED.aparelho, assuntos = EXCLUDED.assuntos, sessao_id = EXCLUDED.sessao_id, falhas = 0;
      PERFORM rx_central_registrar('notificacoes_ligadas', jsonb_build_object('aparelho', v_nav), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações ligadas neste aparelho.'));
    ELSIF p_acao = 'push_sair' THEN
      DELETE FROM central_push WHERE endpoint = ep;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações desligadas neste aparelho.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_termos_v9(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav); r jsonb;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF p_acao <> 'ligar_chave' OR d->>'chave' IS DISTINCT FROM 'termos_v9' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
  IF d->>'valor' = 'SIM' AND rx_central_cfg('termos_v9') <> 'SIM' THEN
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Toque em Confirmar para seguir.'));
    END IF;
    IF rx_texto_busca(COALESCE(d->>'confirmacao_nome', '')) <> rx_texto_busca('Termos v9') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v9).'));
    END IF;
    IF NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true, 'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
  END IF;
  r := jsonb_build_object('antes', rx_central_cfg('termos_v9'), 'depois', d->>'valor');
  UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'termos_v9';
  PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'termos_v9') || r, v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'termos_v9') || r, 'aviso_equipe', '🎚️ Central RXSync: chave "termos_v9" de ' || (r->>'antes') || ' para ' || (r->>'depois') || '.');
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_ia(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        v_txt text; v_reg bigint; v_id bigint; pr central_ia_propostas; v_hist jsonb := '[]'; h jsonb; r jsonb; v_max bigint; k central_config;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  -- Prazos (como o 03 faria): pedidos de mais de 10 minutos e propostas de mais de 12 meses saem; as abertas vencidas fecham.
  DELETE FROM central_ia_pedidos WHERE criado_em < now() - interval '10 minutes';
  DELETE FROM central_ia_propostas WHERE criada_em < now() - interval '12 months';
  UPDATE central_ia_propostas SET situacao = 'vencida' WHERE situacao = 'aberta' AND vence_em < now();

  IF p_acao = 'metricas' THEN
    IF rx_central_cfg('tela_metricas') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_metricas', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', rx_central_metricas()));
  END IF;

  -- Ligar o assistente é nível 2 e só com a Política v18 no ar; desligar é um toque (DEC-145).
  IF p_acao = 'ligar_chave' THEN
    SELECT * INTO k FROM central_config WHERE chave = 'tela_assistente' FOR UPDATE;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    IF d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_tela_assistente', d, 2);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF rx_central_cfg('assistente_politica') <> 'SIM' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O assistente só liga com a Política v18 no ar (DEC-145).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'tela_assistente';
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'tela_assistente', 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'tela_assistente', 'antes', k.valor, 'depois', d->>'valor'),
      'aviso_equipe', '🎚️ Central RXSync: chave "tela_assistente" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  IF rx_central_cfg('assistente_politica') <> 'SIM' OR rx_central_cfg('tela_assistente') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_assistente', 'mensagem', 'O assistente está desligado.'));
  END IF;

  IF p_acao = 'assistente_perguntar' THEN
    v_txt := btrim(COALESCE(d->>'texto', ''));
    IF v_txt = '' OR length(v_txt) > 500 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva a pergunta (até 500 letras).'));
    END IF;
    v_txt := rx_central_ia_mascarar(v_txt);   -- o que o Jean digitar com CPF, telefone ou e-mail também sai mascarado
    r := NULL;
    IF rx_central_ia_limite() IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'limite', true, 'mensagem', rx_central_ia_limite()));
    END IF;
    -- Até 6 falas anteriores desta conversa (a página manda; cada uma com até 1.000 letras, mascaradas).
    IF jsonb_typeof(d->'historico') = 'array' THEN
      FOR h IN SELECT x FROM jsonb_array_elements(d->'historico') WITH ORDINALITY t(x, i) ORDER BY i DESC LIMIT 6 LOOP
        IF h->>'papel' IN ('jean', 'assistente') AND btrim(COALESCE(h->>'texto', '')) <> '' THEN
          v_hist := jsonb_build_array(jsonb_build_object('role', CASE WHEN h->>'papel' = 'jean' THEN 'user' ELSE 'assistant' END,
            'content', left(rx_central_ia_mascarar(h->>'texto'), 1000))) || v_hist;
        END IF;
      END LOOP;
    END IF;
    v_reg := rx_central_registrar('assistente_pergunta', jsonb_build_object('texto', left(v_txt, 500), 'via', 'assistente'), v_ip, v_nav, v_sessao);
    INSERT INTO central_ia_pedidos (sessao_id, registro_id, mensagens)
    VALUES (v_sessao, v_reg, jsonb_build_array(jsonb_build_object('role', 'system', 'content', rx_central_ia_prompt())) || v_hist
                             || jsonb_build_array(jsonb_build_object('role', 'user', 'content', v_txt)))
    RETURNING id INTO v_id;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true), 'pedido_assistente', v_id);
  END IF;

  -- Propostas: só da mesma sessão que perguntou.
  SELECT * INTO pr FROM central_ia_propostas
   WHERE id = CASE WHEN COALESCE(d->>'proposta_id', '') ~ '^\d{1,18}$' THEN (d->>'proposta_id')::bigint END AND sessao_id = v_sessao;
  IF pr.id IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Proposta não encontrada.'));
  END IF;
  IF p_acao = 'proposta_ver' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'proposta', jsonb_build_object('id', pr.id, 'acao', pr.acao, 'resumo', pr.resumo,
      'antes', pr.antes, 'depois', pr.depois, 'nivel', pr.nivel, 'nome_nivel3', pr.nome_nivel3, 'situacao', pr.situacao, 'vence_em', pr.vence_em)));
  END IF;
  IF pr.situacao <> 'aberta' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta proposta já foi ' || pr.situacao || '.'));
  END IF;
  IF p_acao = 'proposta_descartar' THEN
    UPDATE central_ia_propostas SET situacao = 'descartada', decidida_em = now() WHERE id = pr.id;
    PERFORM rx_central_registrar('assistente_proposta', jsonb_build_object('proposta', pr.id, 'acao', pr.acao, 'situacao', 'descartada', 'via', 'assistente'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Proposta descartada.'));
  END IF;
  IF p_acao = 'proposta_confirmar' THEN
    -- Roda pela rx_central, como o botão: o mesmo nível (a página manda o Confirmar e, no nível 3, o nome), as mesmas chaves.
    SELECT COALESCE(max(id), 0) INTO v_max FROM central_registro;
    r := rx_central(pr.acao, p_sessao, pr.dados || jsonb_strip_nulls(jsonb_build_object('confirmacao', d->>'confirmacao', 'confirmacao_nome', d->>'confirmacao_nome')), p_ip, p_nav);
    IF COALESCE((r #>> '{resposta,ok}')::boolean, false) THEN
      UPDATE central_ia_propostas SET situacao = 'confirmada', decidida_em = now() WHERE id = pr.id;
      UPDATE central_registro SET detalhe = detalhe || jsonb_build_object('via', 'assistente', 'proposta', pr.id) WHERE id > v_max AND sessao_id = v_sessao;
      PERFORM rx_central_registrar('assistente_proposta', jsonb_build_object('proposta', pr.id, 'acao', pr.acao, 'situacao', 'confirmada', 'via', 'assistente'), v_ip, v_nav, v_sessao);
    END IF;
    RETURN r;
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'aviso_equipe', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_conversas_enviar(d jsonb, p_sessao bigint, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE c cadastro; v_id bigint;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  IF btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os dados desta clínica já foram apagados: não há conversas para enviar.'));
  END IF;
  IF btrim(COALESCE(c.email, '')) !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O cadastro não tem um e-mail válido.'));
  END IF;
  IF COALESCE(NULLIF(btrim(c.inbox_id_whatsapp), ''), NULLIF(btrim(c.inbox_id), ''), NULLIF(btrim(c.inbox_id_teste), '')) IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não tem caixa de conversas no Chatwoot.'));
  END IF;
  IF EXISTS (SELECT 1 FROM conversas_envios WHERE cliente_id = c.cliente_id AND situacao IN ('na_fila', 'montando')) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já há um envio na fila para esta clínica.'));
  END IF;
  INSERT INTO conversas_envios (cliente_id) VALUES (c.cliente_id) RETURNING id INTO v_id;
  PERFORM rx_central_registrar('conversas_enviar', jsonb_build_object('cliente_id', c.cliente_id, 'pedido', v_id), p_ip, p_nav, p_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pedido', v_id,
      'mensagem', 'Pedido na fila: em até 15 minutos o arquivo das conversas vai para o e-mail do cadastro (' || rx_painel_mascarar(c.email) || '). Ele não passa pela Central.'),
    'aviso_equipe', '💬 Central: envio das conversas de ' || rx_central_nome(c) || ' (' || c.cliente_id || ') pedido. O arquivo vai só para o e-mail do cadastro.');
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_central_tela_funil()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  SELECT rx_central_funil_dias(30) || jsonb_build_object(
    'pedidos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criado_em', criado_em, 'nome', nome, 'clinica', clinica, 'email', email,
                  'telefone', telefone, 'sistema_atual', sistema_atual, 'plano_interesse', plano_interesse) ORDER BY criado_em DESC), '[]')
                  FROM (SELECT * FROM pedidos_demonstracao ORDER BY criado_em DESC LIMIT 50) t),
    -- sql/059 (DEC-134): os mini testes, com os dados que não vão no aviso interno.
    'mini_testes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criado_em', criado_em, 'clinica', clinica,
                  'especialidade', COALESCE(config->>'rotulo', especialidade), 'profissionais', profissionais, 'telefone', telefone,
                  'origem', left(COALESCE(origem, ''), 200), 'mensagens', n_msgs, 'agendamento', agendamento, 'conversa', historico)
                  ORDER BY criado_em DESC), '[]')
                  FROM (SELECT * FROM mini_teste WHERE criado_em > now() - interval '90 days' ORDER BY criado_em DESC LIMIT 50) t));
$$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_asaas_pedido_resultado(p_id bigint, p_ok boolean, p_resumo text, p_cobrancas jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE p central_pedidos_asaas; c cadastro; v_nome text; v_sub text;
BEGIN
  SELECT * INTO p FROM central_pedidos_asaas WHERE id = p_id FOR UPDATE;
  IF NOT FOUND OR p.status <> 'enviando' THEN RETURN jsonb_build_object('aviso_equipe', ''); END IF;
  UPDATE central_pedidos_asaas SET status = CASE WHEN p_ok THEN 'feito' ELSE 'falhou' END, feito_em = now(),
         resposta = left(COALESCE(p_resumo, ''), 300) WHERE id = p_id;
  SELECT * INTO c FROM cadastro WHERE cliente_id = p.cliente_id ORDER BY row_number LIMIT 1;
  v_nome := CASE WHEN c.cliente_id IS NULL THEN p.cliente_id ELSE rx_central_nome(c) END;
  IF p_ok AND p.tipo = 'foto' THEN
    PERFORM rx_asaas_foto_gravar(p.cliente_id, true, p_cobrancas);
    RETURN jsonb_build_object('aviso_equipe', '');
  END IF;
  IF p_ok AND p.efeito <> '{}' THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', p.efeito || jsonb_build_object('cliente_id', p.cliente_id));
  END IF;
  -- sql/093: a assinatura recriada ao reativar (o resumo é "ok ACTIVE sub_…")
  IF p_ok AND p.tipo = 'assinatura_recriar' THEN
    v_sub := substring(COALESCE(p_resumo, '') FROM '(sub_[A-Za-z0-9_-]{3,60})');
    IF v_sub IS NOT NULL THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', p.cliente_id, 'asaas_assinatura_id', v_sub,
        'asaas_valor', COALESCE(p.corpo ->> 'value', '')));
    END IF;
  END IF;
  PERFORM rx_central_registrar('pedido_asaas_' || CASE WHEN p_ok THEN 'feito' ELSE 'falhou' END,
    jsonb_build_object('cliente_id', p.cliente_id, 'pedido_id', p.id, 'tipo', p.tipo), '', '31', NULL);
  RETURN jsonb_build_object('aviso_equipe',
    CASE WHEN p_ok THEN '💳 Central RXSync: pedido ao Asaas feito (' || p.tipo || ') para ' || v_nome || ' (' || p.cliente_id || ').'
         ELSE '⚠️ Central RXSync: pedido ao Asaas FALHOU (' || p.tipo || ') para ' || v_nome || ' (' || p.cliente_id || '). Veja a ficha da clínica.' END);
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_conta_exclusao_confirmar(p_link text, p_ip text, p_nav text, p_ua text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE e conta_exclusoes; k jsonb; c cadastro; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_nome text; v_res text; v_fim date; v_apagar date;
        v_msg text; v_email text; v_tg text; v_ip text := left(COALESCE(p_ip, ''), 80);
BEGIN
  SELECT * INTO e FROM conta_exclusoes WHERE id = (rx_conta_exclusao_achar(p_link)).id FOR UPDATE;
  IF e.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale. Peça outro no painel: Conta › Plano e pagamento.')); END IF;
  IF e.confirmado_em IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'usado', true, 'mensagem', 'Este link já foi usado.')); END IF;
  IF e.anulado_em IS NOT NULL OR e.expira_em <= now() THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link venceu (ou um pedido mais novo o substituiu). Peça outro no painel: Conta › Plano e pagamento.'));
  END IF;
  k := rx_conta_exclusao_caso(e.cliente_id);
  IF k ? 'recusa' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', k->>'recusa')); END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = e.cliente_id ORDER BY row_number LIMIT 1;
  v_nome := rx_painel_nome(e.cliente_id);
  v_fim := (k->>'fim')::date; v_apagar := (k->>'apagar')::date;
  IF k->>'caso' = 'interna' THEN
    v_res := 'interna_simulado';
    v_msg := 'Confirmação registrada (clínica interna: simulado, nada foi cancelado).';
    v_tg := '🧪 Exclusão da conta confirmada (SIMULADO, clínica interna)' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')';
  ELSIF k->>'caso' = 'teste' THEN
    v_res := 'teste_encerrado';
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', e.cliente_id, 'status', 'Teste encerrado', 'ativo', 'NAO',
      'trial_fim', v_hoje::text) || CASE WHEN btrim(COALESCE(c.asaas_cobranca_em, '')) = '' THEN jsonb_build_object('asaas_cobranca_em', 'teste encerrado pelo cliente') ELSE '{}' END);
    -- Pagamento do teste já gerado e ainda não pago: a fila do Asaas (workflow 31, a cada 15 minutos) cancela.
    IF btrim(COALESCE(c.asaas_assinatura_id, '')) ~ '^[A-Za-z0-9_-]{1,64}$' THEN
      PERFORM rx_asaas_pedido_criar(e.cliente_id, 'assinatura_cancelar', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}', '{}', 'exclusão da conta pelo painel (teste)', NULL);
    END IF;
    IF btrim(COALESCE(c.asaas_taxa_id, '')) ~ '^[A-Za-z0-9_-]{1,64}$' THEN
      PERFORM rx_asaas_pedido_criar(e.cliente_id, 'cobranca_cancelar', 'DELETE', '/payments/' || btrim(c.asaas_taxa_id), '{}', '{}', 'exclusão da conta pelo painel (teste)', NULL);
    END IF;
    v_msg := 'Teste encerrado. A assistente foi desligada e nada será cobrado. Os dados são apagados a partir de ' || to_char(v_apagar, 'DD/MM/YYYY') || '.';
    v_tg := '👋 Teste encerrado pelo cliente (exclusão da conta confirmada pelo link)' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')'
      || E'\nAssistente desligada. Nada será cobrado.'
      || CASE WHEN btrim(COALESCE(c.asaas_assinatura_id, '')) <> '' OR btrim(COALESCE(c.asaas_taxa_id, '')) <> '' THEN E'\nCobranças em aberto no Asaas: canceladas pela fila (confira na Central).' ELSE '' END;
  ELSIF k->>'caso' = 'anual' THEN
    v_res := 'pedido_equipe';
    v_msg := 'Pedido confirmado. Como o seu plano é anual, a nossa equipe vai falar com você sobre as condições do encerramento.';
    v_tg := '🚨 Pedido de cancelamento e exclusão da conta (plano ANUAL), confirmado pelo link' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')'
      || E'\n\nPlano anual tem permanência: confira a recomposição da cláusula 18.4 com o cliente. Depois de combinar, escreva a data final em cancelar_em.';
  ELSIF k->>'caso' = 'sem_golive' THEN
    v_res := 'encerrado_agora';
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', e.cliente_id, 'cancelar_em', v_hoje::text, 'ativo', 'NAO'));
    IF btrim(COALESCE(c.asaas_assinatura_id, '')) ~ '^[A-Za-z0-9_-]{1,64}$' THEN
      PERFORM rx_asaas_pedido_criar(e.cliente_id, 'assinatura_cancelar', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}', '{}', 'exclusão da conta pelo painel (sem go-live)', NULL);
    END IF;
    v_msg := 'Contrato encerrado hoje. Não haverá novas cobranças. Os dados são apagados a partir de ' || to_char(v_apagar, 'DD/MM/YYYY') || '.';
    v_tg := '👋 Contratado SEM go-live pediu para sair (exclusão da conta confirmada pelo link)' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')'
      || E'\ncancelar_em = hoje: o 31 encerra na rodada das 8h10; a assinatura no Asaas é cancelada pela fila em até 15 minutos.'
      || CASE WHEN (k->>'arrependimento')::boolean THEN E'\nAté 7 dias do aceite: devolução INTEGRAL do que foi pago em até 10 dias (cláusula 4.8). Estorne no Asaas.'
              ELSE E'\nMais de 7 dias do aceite: decida caso a caso o que foi pago e fale com o cliente (#73).' END;
  ELSE
    v_res := 'cancelar_em';
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', e.cliente_id, 'cancelar_em', v_fim::text));
    v_msg := 'Cancelamento agendado para ' || to_char(v_fim, 'DD/MM/YYYY') || '. Enviamos a confirmação por e-mail.';
    v_tg := '👋 Cancelamento e exclusão da conta confirmados pelo link' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')'
      || E'\nEncerra em ' || to_char(v_fim, 'DD/MM/YYYY') || ' (cancelar_em preenchido; o workflow 31 executa). Dados apagados a partir de ' || to_char(v_apagar, 'DD/MM/YYYY') || '.';
  END IF;
  UPDATE conta_exclusoes SET confirmado_em = now(), confirmado_ip = v_ip, confirmado_ua = left(COALESCE(p_ua, ''), 300), caso = k->>'caso',
         resultado = v_res, fim_contrato = v_fim, apagar_em = v_apagar WHERE id = e.id;
  PERFORM rx_painel_registrar('conta_exclusao_confirmada', jsonb_build_object('caso', k->>'caso', 'resultado', v_res), e.usuario_id, e.cliente_id, p_ip, p_nav);
  v_email := CASE WHEN k->>'caso' = 'interna' THEN NULL ELSE COALESCE(NULLIF(btrim(c.email), ''), e.email) END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'caso', k->>'caso', 'resultado', v_res, 'mensagem', v_msg),
    'categoria', 'clientes', 'aviso_equipe', v_tg,
    'email_aviso', CASE WHEN v_email IS NOT NULL THEN rx_painel_email(v_email, CASE WHEN v_res = 'pedido_equipe' THEN 'Recebemos o seu pedido de cancelamento — ' ELSE 'Cancelamento confirmado — ' END || v_nome,
      '<p>Recebemos a confirmação do cancelamento e da exclusão da conta de <strong>' || rx_html(v_nome) || '</strong>, feita em '
      || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY "às" HH24:MI') || '.</p><p>' || rx_html(k->>'texto') || '</p>'
      || '<p>Quer uma cópia do histórico de conversas? Responda este e-mail em até 15 dias do encerramento (cláusula 19.2).</p>'
      || '<p>Este e-mail confirma o recebimento do seu pedido (cláusula 21.4). Se não foi você, responda este e-mail agora.</p>') END);
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_painel(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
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
      'aviso_equipe', CASE WHEN v_primeira AND v_equipe THEN '👥 Painel: uma pessoa da equipe de ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.'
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

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_painel_pausa(p_acao text, u painel_usuarios, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE c cadastro; v_nome text; v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI'); v_quem text;
        v_estado jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = u.cliente_id ORDER BY row_number LIMIT 1 FOR UPDATE;
  v_nome := rx_painel_nome(u.cliente_id);
  v_quem := CASE WHEN u.papel = 'equipe' THEN 'uma pessoa da equipe' ELSE 'o dono' END;
  v_estado := jsonb_build_object('ativo', upper(btrim(c.ativo)) = 'SIM', 'pausada_pelo_painel', btrim(c.pausa_painel_em) <> '',
    'pausada_em', NULLIF(btrim(c.pausa_painel_em), ''), 'status', btrim(c.status),
    'pode_pausar', upper(btrim(c.ativo)) = 'SIM' AND btrim(c.status) = 'Ativo',
    'pode_retomar', upper(btrim(c.ativo)) <> 'SIM' AND btrim(c.pausa_painel_em) <> '' AND btrim(c.status) = 'Ativo');
  IF p_acao = 'assistente_estado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || v_estado);
  END IF;
  IF btrim(c.status) <> 'Ativo' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      'A assistente ainda não está no ar (ou a conta está ' || lower(COALESCE(NULLIF(btrim(c.status), ''), 'sem situação')) || '): fale com a RXSync respondendo um e-mail nosso.') || v_estado);
  END IF;
  IF p_acao = 'assistente_pausar' THEN
    IF upper(btrim(c.ativo)) <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está pausada.') || v_estado);
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'NAO',
      'pausa_painel_em', v_agora, 'pausa_painel_por', u.id::text, 'atualizado_em', v_agora));
    PERFORM rx_painel_registrar('assistente_pausada', '{}', u.id, u.cliente_id, p_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ativo', false, 'pausada_pelo_painel', true, 'pausada_em', v_agora,
        'pode_pausar', false, 'pode_retomar', true,
        'mensagem', 'Assistente pausada. As mensagens dos pacientes continuam chegando para a equipe responder; lembretes e avisos automáticos também param. A mensalidade continua (cláusula 8.4).'),
      'aviso_equipe', '⏸️ Painel: a assistente de ' || v_nome || ' (' || c.cliente_id || ') foi PAUSADA pelo painel (' || v_quem || ').');
  END IF;
  -- assistente_retomar
  IF upper(btrim(c.ativo)) = 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está atendendo.') || v_estado);
  END IF;
  IF btrim(c.pausa_painel_em) = '' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      'A assistente foi pausada pela RXSync, não pelo painel: para ela voltar, fale com a RXSync respondendo um e-mail nosso.') || v_estado);
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'SIM', 'atualizado_em', v_agora));
  PERFORM rx_painel_registrar('assistente_retomada', '{}', u.id, u.cliente_id, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ativo', true, 'pausada_pelo_painel', false, 'pode_pausar', true, 'pode_retomar', false,
      'mensagem', 'A assistente voltou a atender.'),
    'aviso_equipe', '▶️ Painel: a assistente de ' || v_nome || ' (' || c.cliente_id || ') voltou a atender pelo painel (' || v_quem || ').');
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_mini_teste_criar(p_telefone text, p_clinica text, p_especialidade text, p_profissionais jsonb, p_config jsonb, p_agenda jsonb, p_origem text, p_ip text)
 RETURNS TABLE(id text, por_telefone integer, por_ip integer, total integer, avisar_teto boolean)
 LANGUAGE plpgsql
AS $$
DECLARE v_tel int; v_ip int; v_total int; v_id uuid; v_teto boolean := false; v_hash text := md5(COALESCE(p_ip, '') || ':rxsync');
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_mini_teste_criar'));
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  SELECT count(*) FILTER (WHERE m.telefone = p_telefone), count(*) FILTER (WHERE m.ip_hash = v_hash AND COALESCE(p_ip, '') <> ''), count(*)
    INTO v_tel, v_ip, v_total FROM mini_teste m WHERE m.criado_em > now() - interval '24 hours';
  IF v_tel < 3 AND v_ip < 8 AND v_total < 300 THEN
    INSERT INTO mini_teste (telefone, clinica, especialidade, profissionais, config, agenda, origem, ip_hash)
    VALUES (p_telefone, p_clinica, p_especialidade, p_profissionais, p_config, p_agenda, p_origem, v_hash) RETURNING mini_teste.id INTO v_id;
  ELSIF v_total >= 300 THEN
    -- Teto de 300 testes em 24 horas: o primeiro pedido recusado do dia (horário de Brasília) manda o aviso interno (sql/024).
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('mini_teste_teto', (now() AT TIME ZONE 'America/Sao_Paulo')::date)
    ON CONFLICT DO NOTHING RETURNING true INTO v_teto;
  END IF;
  RETURN QUERY SELECT v_id::text, v_tel, v_ip, v_total, COALESCE(v_teto, false);
END $$;

-- (cópia da versão valendo; sql/110: a chave do aviso interno passa a se chamar aviso_equipe)
CREATE OR REPLACE FUNCTION rx_resend_assinatura(p_id text, p_hora text, p_corpo_b64 text, p_assinatura text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  v_seg text; v_modo text; v_motivo text; v_corpo bytea; v_chave bytea; v_calc text; v_avisar boolean := false;
  v_dia text := to_char(rx_central_hoje(), 'YYYY-MM-DD'); v_k text; v_seguir boolean;
BEGIN
  SELECT valor INTO v_seg FROM config_segredos WHERE nome = 'resend_webhook_segredo';
  SELECT valor INTO v_modo FROM config_segredos WHERE nome = 'resend_webhook_modo';
  v_modo := CASE WHEN lower(btrim(COALESCE(v_modo, ''))) = 'recusar' THEN 'recusar' ELSE 'observar' END;
  IF btrim(COALESCE(v_seg, '')) = '' THEN v_motivo := 'sem_segredo';
  ELSIF btrim(COALESCE(p_assinatura, '')) = '' OR btrim(COALESCE(p_hora, '')) = '' OR btrim(COALESCE(p_id, '')) = '' THEN v_motivo := 'sem_assinatura';
  ELSIF btrim(p_hora) !~ '^[0-9]{9,11}$' THEN v_motivo := 'hora_invalida';
  ELSIF abs(extract(epoch FROM now())::bigint - btrim(p_hora)::bigint) > 300 THEN v_motivo := 'fora_do_prazo';
  ELSIF COALESCE(p_corpo_b64, '') = '' THEN v_motivo := 'sem_corpo';
  ELSE
    BEGIN
      v_corpo := decode(p_corpo_b64, 'base64');
      v_chave := decode(regexp_replace(btrim(v_seg), '^whsec_', ''), 'base64');
    EXCEPTION WHEN others THEN v_motivo := 'corpo_ilegivel';
    END;
    IF v_motivo IS NULL THEN
      v_calc := encode(hmac(convert_to(btrim(p_id) || '.' || btrim(p_hora) || '.', 'UTF8') || v_corpo, v_chave, 'sha256'), 'base64');
      IF NOT EXISTS (SELECT 1 FROM regexp_split_to_table(btrim(p_assinatura), '\s+') s WHERE s = 'v1,' || v_calc) THEN
        v_motivo := 'assinatura_errada';
      END IF;
    END IF;
  END IF;
  v_seguir := v_motivo IS NULL OR v_motivo = 'sem_segredo' OR v_modo = 'observar';
  -- Contagem do dia (Adminer: SELECT chave, valor FROM estado_workflows WHERE workflow = '41_assinatura').
  v_k := COALESCE(v_motivo, 'ok');
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('41_assinatura', v_dia, jsonb_build_object(v_k, 1))
  ON CONFLICT (workflow, chave) DO UPDATE
    SET valor = estado_workflows.valor || jsonb_build_object(v_k, COALESCE((estado_workflows.valor->>v_k)::int, 0) + 1), atualizado_em = now();
  DELETE FROM estado_workflows WHERE workflow = '41_assinatura' AND atualizado_em < now() - interval '30 days';
  -- sql/070 (S16): sem o segredo cadastrado não há aviso interno (a recusa foi abandonada, DEC-160); a contagem continua.
  IF v_motivo IS NOT NULL AND v_motivo <> 'sem_segredo' THEN
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('resend_' || v_motivo, rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING true INTO v_avisar;
  END IF;
  RETURN jsonb_build_object('seguir', v_seguir, 'motivo', COALESCE(v_motivo, 'ok'), 'modo', v_modo, 'avisar', COALESCE(v_avisar, false),
    'texto', CASE
      WHEN v_motivo IS NULL THEN ''
      WHEN v_motivo = 'sem_segredo' THEN '🔐 Webhook do Resend (workflow 41): o segredo ainda não foi cadastrado (config_segredos, '
        || 'resend_webhook_segredo). Os e-mails seguem sem conferir a assinatura. Roteiro no README ("Segredo do webhook do Resend").'
      ELSE '🔐 Webhook do Resend (workflow 41): aviso de e-mail com ' || CASE v_motivo
          WHEN 'sem_assinatura' THEN 'a assinatura faltando'
          WHEN 'hora_invalida' THEN 'a hora da assinatura ilegível'
          WHEN 'fora_do_prazo' THEN 'a assinatura de mais de 5 minutos'
          WHEN 'sem_corpo' THEN 'o corpo cru faltando (a opção "Raw Body" do Webhook do 41)'
          WHEN 'corpo_ilegivel' THEN 'o corpo ou o segredo ilegível'
          ELSE 'a assinatura errada' END
        || CASE WHEN v_modo = 'recusar' THEN '. Foi descartado.'
                ELSE '. Modo observar: seguiu como antes. Se isso aparecer com os e-mails de verdade, NÃO mude para recusar.' END
        || ' Aviso 1 vez por dia; a contagem do dia está em estado_workflows (41_assinatura).'
    END);
END $$;

-- ============================================================ 2) os comentários
COMMENT ON TABLE integracao_pendencias IS 'O que a equipe precisa fazer à mão no Reservio, porque a API não cancela, não muda nem bloqueia (DEC-173, R-05, R-11). Sem dado do paciente: o nome vem da consulta (agendamento_id). O 12 avisa (WhatsApp de alertas da clínica ou, sem ele, aviso interno na Central › Avisos, sem dado de paciente) e o painel mostra até a equipe tocar em "Já fiz no Reservio" ou o Reservio mostrar a reserva cancelada. A resolvida sai depois de 30 dias.';
COMMENT ON COLUMN integracao_pendencias.avisado_em IS 'Quando o 12 mandou o aviso (WhatsApp de alertas da clínica ou aviso interno).';
COMMENT ON COLUMN central_acesso.senha_trocada_em IS 'Última vez que a senha foi criada ou trocada pelo código de 6 dígitos (por e-mail desde a DEC-186).';
COMMENT ON COLUMN central_acesso.totp_segredo IS 'Segredo do app autenticador da Central, cifrado com a central_totp_chave (DEC-180, sql/082). Vazio = a entrada é pelo código de 6 dígitos (por e-mail desde a DEC-186).';
COMMENT ON COLUMN central_desafios.codigo_hash IS 'bcrypt do código de 6 dígitos mandado por e-mail (DEC-062, DEC-186).';
COMMENT ON COLUMN central_sessoes.como IS 'Como a sessão começou: email (senha + código por e-mail; as de antes do sql/110 guardam o nome antigo), senha_nova (criou ou trocou a senha) ou lembranca (aparelho lembrado, sql/048).';
COMMENT ON COLUMN central_avisos.texto IS 'Texto do aviso interno, com os números longos mascarados pelo 02 (DEC-179, sql/082). Guardado 90 dias (workflow 03) ou até o Jean apagar.';

-- ============================================================ 3) a descrição da chave dos contatos antigos do Chatwoot
UPDATE central_config SET descricao = replace(descricao, 'ver a contagem no ' || 'Tele' || 'gram', 'ver a contagem no aviso interno (Central › Avisos)')
 WHERE chave = 'chatwoot_contatos_antigos' AND descricao LIKE '%ver a contagem no ' || 'Tele' || 'gram%';

-- ============================================================ 4) conferência (desfaz tudo se falhar)
DO $$
DECLARE v_sobra text;
BEGIN
  -- Nenhuma função fora das da prospecção (rx_prosp_*, rx_central_prosp*, que saem no sql/112) cita o mensageiro antigo.
  SELECT string_agg(p.oid::regprocedure::text, ', ' ORDER BY 1) INTO v_sobra
    FROM pg_proc p JOIN pg_namespace s ON s.oid = p.pronamespace
   WHERE s.nspname = 'public' AND p.proname NOT LIKE 'rx\_prosp\_%' AND p.proname NOT LIKE 'rx\_central\_prosp%'
     AND p.prosrc ~* ('tele' || 'gram');
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/110: função ainda cita o mensageiro antigo: %. Nada foi aplicado.', v_sobra; END IF;

  -- Nenhum comentário do banco (tabela, coluna, função) cita o mensageiro antigo.
  SELECT string_agg(d.classoid::regclass::text || ' ' || d.objoid || '.' || d.objsubid, ', ') INTO v_sobra
    FROM pg_description d WHERE d.description ~* ('tele' || 'gram');
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/110: comentário ainda cita o mensageiro antigo: %. Nada foi aplicado.', v_sobra; END IF;

  -- Nenhuma chave da Central cita o mensageiro antigo (nome, valor ou descrição).
  SELECT string_agg(chave, ', ' ORDER BY chave) INTO v_sobra FROM central_config
   WHERE chave ~* ('tele' || 'gram') OR valor ~* ('tele' || 'gram') OR COALESCE(descricao, '') ~* ('tele' || 'gram');
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/110: chave da Central ainda cita o mensageiro antigo: %. Nada foi aplicado.', v_sobra; END IF;

  -- A entrada pela senha + código abre a sessão com o rótulo novo e devolve o aviso na chave nova.
  IF position('rx_central_abrir_sessao(''email''' IN (SELECT prosrc FROM pg_proc WHERE oid = 'rx_central(text,text,jsonb,text,text)'::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'sql/110: a rx_central não abre a sessão com o rótulo email. Nada foi aplicado.';
  END IF;
  IF position('''aviso_equipe''' IN (SELECT prosrc FROM pg_proc WHERE oid = 'rx_central_abrir_sessao(text,text,text,text)'::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'sql/110: a rx_central_abrir_sessao não devolve o aviso_equipe. Nada foi aplicado.';
  END IF;
END $$;
