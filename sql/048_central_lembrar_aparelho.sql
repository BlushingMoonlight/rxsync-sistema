-- RXSync: Central sem Face ID, com "Lembrar este aparelho" (DEC-109, substitui a DEC-095).
-- O que é:
--   1) central_lembrancas: o mesmo esquema do painel das clínicas (sql/042). Depois da entrada com senha + código no
--      Telegram (ou da senha nova), a Central lembra o aparelho sem perguntar: a página guarda uma lembrança (64 letras)
--      e o banco guarda só o SHA-256. A lembrança muda a cada uso; enquanto a nova nunca foi usada, a anterior vale por
--      24 horas, do mesmo tipo de aparelho, e devolve a MESMA nova (folga para falha de rede). Fora disso, é cópia:
--      o aparelho é esquecido e o Telegram avisa. Vale 30 dias sem uso e 90 dias no máximo;
--   2) abrir a Central de novo no aparelho lembrado entra direto (rx_central_retomar). Aviso no Telegram só quando o IP
--      ou o aparelho mudam. O nível 3 continua pedindo a senha depois de 12 horas (senha_em da lembrança, copiada para a
--      sessão e atualizada em senha_reconfirmar);
--   3) "Sair" esquece este aparelho; "Sair de todos", senha nova e rx_central_reiniciar (pela rx_central_aparelhos_desativar)
--      esquecem todos; Segurança › Aparelhos lista e esquece os lembrados;
--   4) o Face ID sai: as ações retomar_desafio, aparelho_desafio e aparelho_ativar deixam de existir, e os aparelhos com
--      Face ID que ainda estavam ativos são desativados (motivo face_id_removido). A tabela central_aparelhos e as funções
--      rx_central_faceid_rp, rx_central_faceid_desafio, rx_central_faceid_gastar, rx_central_aparelho_chave e
--      rx_central_faceid_falta ficam sem uso (o banco só acrescenta, DEC-015) e podem sair num SQL futuro; a limpeza do
--      03 apaga as linhas de central_aparelhos 30 dias depois.
-- Quem usa: workflow 04 (rx_central, rx_central_tela_sessoes, rx_central_retomar) e 03 (rx_central_limpar).
-- Pode rodar de novo sem problema: CREATE TABLE IF NOT EXISTS, ADD COLUMN IF NOT EXISTS, CREATE OR REPLACE FUNCTION e a
--   desativação, que só pega aparelho ainda ativo.
-- Funções copiadas (só os trechos marcados "sql/048" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_central (sql/043), rx_central_retomar, rx_central_senha_recente, rx_central_aparelhos_desativar,
--   rx_central_aparelhos_lista, rx_central_tela_sessoes e rx_central_limpar (sql/041).
SET client_min_messages = warning;

-- ============================================================ 1) aparelhos lembrados

-- "Lembrar este aparelho" da Central: só o resumo da lembrança atual e o da anterior (folga de 24 horas).
CREATE TABLE IF NOT EXISTS central_lembrancas (
  id              bigserial   PRIMARY KEY,                -- número do aparelho (aparece em Segurança › Aparelhos)
  atual_hash      text        NOT NULL UNIQUE,            -- SHA-256 da lembrança atual
  atual_pendente  text,                                   -- a lembrança atual, só até ela ser usada (para a folga devolver a mesma)
  anterior_hash   text,                                   -- SHA-256 da lembrança anterior
  anterior_ate    timestamptz,                            -- até quando a anterior vale (folga de 24 horas)
  tipo_aparelho   text        NOT NULL DEFAULT '',        -- iPad, iPhone, Mac… (a folga só vale do mesmo tipo)
  nome            text        NOT NULL DEFAULT '',        -- aparelho e navegador ao lembrar (ex.: iPad · Safari (app))
  criado_em       timestamptz NOT NULL DEFAULT now(),     -- quando foi lembrado (depois de senha + código ou senha nova)
  vence_em        timestamptz NOT NULL,                   -- criado_em + 90 dias: depois, senha + código de novo
  ultimo_uso_em   timestamptz NOT NULL DEFAULT now(),     -- última entrada pela lembrança (30 dias sem uso = vencido)
  ultimo_ip       text        NOT NULL DEFAULT '',        -- IP do último uso (aviso de IP novo)
  ultimo_nav      text        NOT NULL DEFAULT '',        -- aparelho e navegador do último uso (aviso de aparelho novo)
  senha_em        timestamptz,                            -- última vez que a senha foi digitada neste aparelho (nível 3, 12 horas)
  desativado_em   timestamptz,                            -- esquecido, sair, cópia, senha nova, sair de todos, reinício ou vencido
  motivo_fim      text        NOT NULL DEFAULT ''         -- esquecido, sair, copia, senha_nova, sair_todos, reinicio, vencido
);
CREATE INDEX IF NOT EXISTS central_lembrancas_anterior ON central_lembrancas (anterior_hash) WHERE anterior_hash IS NOT NULL;
COMMENT ON TABLE central_lembrancas IS 'Aparelhos lembrados da Central (DEC-109): só o SHA-256 da lembrança; a linha sai 30 dias depois de vencer ou ser esquecida.';

ALTER TABLE central_sessoes ADD COLUMN IF NOT EXISTS lembranca_id bigint;   -- aparelho lembrado que abriu a sessão (ou que ela lembrou); vazio = nenhum
COMMENT ON COLUMN central_sessoes.lembranca_id IS 'Aparelho lembrado (central_lembrancas) que abriu a sessão ou que foi lembrado nela (DEC-109); vazio = nenhum.';
COMMENT ON COLUMN central_sessoes.aparelho_id IS 'Sem uso desde o sql/048 (era o aparelho com Face ID, DEC-095, substituída pela DEC-109).';
COMMENT ON TABLE central_aparelhos IS 'Sem uso desde o sql/048 (Face ID, DEC-095, substituída pela DEC-109); as linhas saem pela limpeza do 03.';

-- O Face ID sai: aparelhos que ainda estavam ativos ficam desativados.
UPDATE central_aparelhos SET desativado_em = now(), motivo_fim = 'face_id_removido' WHERE desativado_em IS NULL;

-- Lembra o aparelho desta sessão (logo depois da senha + código ou da senha nova). Devolve a lembrança em claro: só a
-- página guarda (localStorage 'central_lembranca'); o banco fica com o SHA-256.
CREATE OR REPLACE FUNCTION rx_central_lembrar(p_sessao bigint, p_ip text, p_nav text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := rx_central_sorteio(32); v_id bigint;
BEGIN
  INSERT INTO central_lembrancas (atual_hash, atual_pendente, tipo_aparelho, nome, vence_em, ultimo_ip, ultimo_nav, senha_em)
  VALUES (rx_central_sha(v), v, split_part(COALESCE(p_nav, ''), ' · ', 1), left(COALESCE(p_nav, ''), 80), now() + interval '90 days',
          left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 80), (SELECT senha_em FROM central_sessoes WHERE id = p_sessao))
  RETURNING id INTO v_id;
  UPDATE central_sessoes SET lembranca_id = v_id WHERE id = p_sessao;
  PERFORM rx_central_registrar('aparelho_lembrado', jsonb_build_object('aparelho', v_id), p_ip, p_nav, p_sessao);
  RETURN v;
END $$;

-- Entrar pelo aparelho lembrado (no lugar do Face ID do sql/041). d.lembranca = 64 letras guardadas pela página.
-- Devolve {resposta: {ok, sessao, lembranca} ou {ok: false, esquecer, mensagem}, telegram?}.
CREATE OR REPLACE FUNCTION rx_central_retomar(d jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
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
        'telegram', '🛑 Central RXSync: um aparelho tentou entrar com uma lembrança antiga (' || COALESCE(NULLIF(p_nav, ''), '?') || ' · IP '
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
    'telegram', CASE WHEN v_mudou <> '' THEN '🔑 Entrada na Central RXSync pelo aparelho lembrado (' || v_mudou || '): ' || rx_central_quando(now()) || E'\n'
      || COALESCE(NULLIF(p_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(p_ip, ''), '?') || ' · lembrado como "' || l.nome || '"'
      || E'\n\n' || 'Se não foi você, abra a Central › Segurança › "Sair de todos os aparelhos" e troque a senha.' ELSE '' END);
END $$;

-- A senha foi digitada nas últimas 12 horas nesta sessão (ou no aparelho lembrado que a abriu)? Nível 3 exige.
-- (Cópia do sql/041; sql/048: o aparelho lembrado no lugar do Face ID.)
CREATE OR REPLACE FUNCTION rx_central_senha_recente(p_sessao bigint) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT GREATEST(s.senha_em, l.senha_em) > now() - interval '12 hours'
                     FROM central_sessoes s LEFT JOIN central_lembrancas l ON l.id = s.lembranca_id WHERE s.id = p_sessao), false);
$$;

-- Esquece todos os aparelhos (Sair de todos, senha nova, reinício). Cópia do sql/041; sql/048: os lembrados.
CREATE OR REPLACE FUNCTION rx_central_aparelhos_desativar(p_motivo text) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = p_motivo WHERE desativado_em IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  UPDATE central_aparelhos SET desativado_em = now(), motivo_fim = p_motivo WHERE desativado_em IS NULL;
  RETURN n;
END $$;

-- Lista para Segurança › Aparelhos (sem a lembrança). Cópia do sql/041; sql/048: os lembrados.
CREATE OR REPLACE FUNCTION rx_central_aparelhos_lista() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'criado_em', criado_em, 'ultimo_uso_em', ultimo_uso_em,
           'vence_em', LEAST(vence_em, ultimo_uso_em + interval '30 days'), 'ultimo_ip', ultimo_ip, 'ultimo_nav', ultimo_nav) ORDER BY ultimo_uso_em DESC), '[]')
    FROM central_lembrancas WHERE desativado_em IS NULL AND vence_em > now() AND ultimo_uso_em > now() - interval '30 days';
$$;

-- Segurança (cópia do sql/041). sql/048: os aparelhos lembrados e qual deles é o desta sessão.
CREATE OR REPLACE FUNCTION rx_central_tela_sessoes(p_sessao bigint) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('sessoes', COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criada_em', criada_em, 'ultimo_uso_em', ultimo_uso_em,
           'expira_em', LEAST(expira_em, ultimo_uso_em + interval '30 minutes'), 'ip', ip, 'navegador', navegador, 'como', como,
           'esta', id = p_sessao) ORDER BY criada_em DESC), '[]'),
         'senha_trocada_em', (SELECT senha_trocada_em FROM central_acesso WHERE id = 1),
         'aparelhos', rx_central_aparelhos_lista(),   -- sql/048: aparelhos lembrados (DEC-109)
         'aparelho_esta', (SELECT lembranca_id FROM central_sessoes WHERE id = p_sessao))
  FROM central_sessoes WHERE encerrada_em IS NULL AND expira_em > now() AND ultimo_uso_em > now() - interval '30 minutes';
$$;

-- Limpeza da Central (cópia do sql/041). sql/048: aparelhos lembrados 30 dias depois de vencer ou de serem esquecidos.
CREATE OR REPLACE FUNCTION rx_central_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'; n int;
BEGIN
  DELETE FROM central_registro WHERE quando < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('registro', n);
  DELETE FROM central_avisos WHERE recebido_em < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos', n);
  DELETE FROM central_falhas WHERE quando < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('falhas', n);
  DELETE FROM pedidos_demonstracao WHERE criado_em < now() - interval '180 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_demonstracao', n);
  DELETE FROM indicadores_dia WHERE dia < rx_central_hoje() - interval '25 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('indicadores', n);
  DELETE FROM central_desafios WHERE expira_em < now() - interval '1 day';
  -- Aba Clientes (sql/029): pedidos ao Asaas 12 meses; foto e liberações de clínica com os dados apagados (DEC-038).
  DELETE FROM central_pedidos_asaas WHERE criado_em < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_asaas', n);
  DELETE FROM asaas_fotos f USING cadastro c WHERE c.cliente_id = f.cliente_id AND btrim(c.status) = 'Dados apagados';
  DELETE FROM recursos_liberados l USING cadastro c WHERE c.cliente_id = l.cliente_id AND btrim(c.status) = 'Dados apagados';
  -- Sessões: a linha sai 30 dias depois do fim (a entrada e a saída continuam no registro, 12 meses).
  DELETE FROM central_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '30 minutes')) < now() - interval '30 days';
  -- sql/041: aparelhos com Face ID (sem uso desde o sql/048) 30 dias depois de desativados; pedidos de teste da IA com 1 hora.
  DELETE FROM central_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  DELETE FROM prosp_simulacoes WHERE criado_em < now() - interval '1 hour';
  -- sql/048: aparelhos lembrados 30 dias depois de vencer ou de serem esquecidos.
  DELETE FROM central_lembrancas WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  RETURN r;
END $$;

-- ============================================================ 2) a Central (cópia do sql/043)

-- sql/048 (DEC-109): sem as ações do Face ID (retomar_desafio, aparelho_desafio, aparelho_ativar); retomar e
-- lembranca_usada pela lembrança do aparelho; entrar_codigo e senha_nova lembram o aparelho; sair esquece este aparelho.
CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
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
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: lembra o aparelho, sem perguntar
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'telegram', s->>'telegram');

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
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'telegram', s->>'telegram');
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
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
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
      'telegram', '📱 Central RXSync: um aparelho lembrado foi esquecido (Segurança), em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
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
      'niveis', rx_central_niveis(),
      'prosp_motor', rx_prosp_motor()));   -- sql/035: sinal de vida do 52 e do 53 nos Ajustes

  ELSIF p_acao = 'ligar_chave' THEN
    -- Num toque (DEC-066, substitui o CONFIRMAR da DEC-062): registro, aviso no Telegram e "Desfazer" na página (que é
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
    -- Prospecção (DEC-078, DEC-072): desligar é um toque; ligar a busca e a IA é nível 2; ligar o disparo é nível 3 (digitar
    -- "Disparo de prospecção") e só depois da Política v10 publicada e do teste de balanceamento (chaves só por SQL).
    IF k.chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_' || k.chave, d, CASE WHEN k.chave = 'prosp_disparo' THEN 3 ELSE 2 END);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF k.chave = 'prosp_disparo' AND NOT rx_central_senha_recente(v_sessao) THEN   -- sql/041 (DEC-095)
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
          'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
      IF k.chave = 'prosp_disparo' AND (rx_central_cfg('prosp_politica_v10') <> 'SIM' OR rx_central_cfg('prosp_balanceamento') <> 'SIM') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'O disparo só liga depois da Política de Privacidade v10 publicada e do teste de balanceamento (DEC-072).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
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

  -- sql/041 (DEC-096): ver o prompt inteiro, o prompt que uma resposta usou e "Testar conversa".
  IF p_acao IN ('prosp_prompt_ver', 'prosp_prompt_texto', 'prosp_simular') THEN
    RETURN rx_central_prosp_prompt(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/043 (DEC-098): Revisar conversas (leitura) e Sugerir melhorias (nível 2, já conferido acima).
  IF p_acao IN ('prosp_conversas', 'prosp_sugerir') THEN
    RETURN rx_central_prosp_conversas(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- Prospecção (sql/031, DEC-069 a DEC-079): telas e edições de Marketing › Prospecção. A chave de cada parte e as regras
  -- ficam na rx_central_prosp; o nível já foi conferido acima.
  IF p_acao IN ('prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
                'prosp_relatorio', 'prosp_buscas', 'prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar',
                'prosp_duplicar', 'prosp_regra_salvar', 'prosp_regra_ligar', 'prosp_anotar', 'prosp_custos_salvar',
                'prosp_relatorio_salvar', 'prosp_numero_situacao', 'prosp_lead_aprovar', 'prosp_lead_marcar', 'prosp_lead_assumir',
                'prosp_ligar', 'prosp_apagar_rascunho', 'prosp_numero_criar', 'prosp_numero_qr', 'prosp_numero_desconectar',
                'prosp_numero_webhook', 'prosp_numero_teto', 'prosp_buscar_agora', 'prosp_leads_aprovar_todos',
                'prosp_lead_nao_contatar', 'prosp_lead_devolver', 'prosp_exportar', 'prosp_encerrar', 'prosp_numero_apagar',
                'prosp_publicos', 'prosp_publico', 'prosp_publico_salvar', 'prosp_publico_renomear', 'prosp_publico_duplicar', 'prosp_publico_buscar', 'prosp_publico_contato_marcar', 'prosp_publico_contatos_lote', 'prosp_publico_arquivar', 'prosp_creditos_teto_salvar') THEN   -- sql/036: públicos
    BEGIN
      RETURN rx_central_prosp(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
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
