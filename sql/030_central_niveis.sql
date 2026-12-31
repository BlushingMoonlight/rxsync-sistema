-- 030_central_niveis.sql
-- O que é: o redesenho da Central RXSync (DEC-066 a DEC-068), a parte do servidor.
--   1. Liga/desliga das chaves num toque: a ação ligar_chave deixa de pedir CONFIRMAR (DEC-066 substitui esse item da
--      DEC-062). Continua indo para o registro e para o Telegram; chave "só por SQL" continua recusada (DEC-057).
--   2. Confirmação em 3 níveis pelo risco, conferida aqui, no servidor (não só na página):
--        nível 1 = só o botão Salvar (nada a conferir);
--        nível 2 = antes/depois + botão Confirmar (a página manda confirmacao = 'CONFIRMAR', sem o Jean digitar);
--        nível 3 = além disso, o nome da clínica digitado (confirmacao_nome), sem diferença de maiúsculas e acentos.
--      A tabela de níveis (rx_central_niveis) é uma só: a ação config a devolve para a página.
--   3. Chaves padrão (DEC-067): liga as telas só de leitura e as edições de baixo risco. Só LIGA (nunca desliga) e roda
--      uma vez só (marca no registro da Central): rodar de novo não religa o que o Jean desligou depois.
-- Quem usa: workflow 04 (Central), pela rx_central. As funções rx_central_cliente (sql/029) e rx_central_editar
-- (sql/027) não mudam: o roteador confere o nível e passa o pedido adiante como antes.
-- Pode rodar de novo: sim (CREATE OR REPLACE; as chaves padrão só na primeira vez).
-- Entre o Merge deste SQL e o da página nova, as ações de nível 3 da página antiga são recusadas (ela não manda o
-- nome da clínica). Decisão do Jean (redesenho, pergunta 6).

-- ============================================================ níveis

-- Nível de cada ação que muda algo. As que não estão aqui (telas, entrada, sair) não têm nível.
-- Duas regras dependem do pedido: "limitar na franquia" = SIM sobe editar_limites para o nível 2, e limpar a clínica de
-- teste da cobrança (cliente_id vazio) é nível 2.
CREATE OR REPLACE FUNCTION rx_central_niveis() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'acoes', '{
      "cliente_editar_assistente": 1, "cliente_editar_configuracoes": 1, "cliente_editar_recursos": 1, "editar_limites": 1,
      "franquia_aviso_registrar": 1, "chave_api_limites": 1, "asaas_foto_atualizar": 1,
      "situacao_pausar": 2, "situacao_retomar": 2, "situacao_reativar": 2, "cancelamento_desfazer": 2,
      "link_painel_reenviar": 2, "link_conectar_reenviar": 2, "reenviar_onboarding": 2, "recurso_liberar": 2, "recurso_revogar": 2,
      "cliente_editar_empresa": 2, "chave_api_criar": 2, "aviso_destino_definir": 2, "aviso_destino_desligar": 2, "desfazer": 2,
      "plano_trocar": 3, "situacao_suspender": 3, "cancelamento_agendar": 3, "preco_especial": 3, "cobranca_proxima_data": 3,
      "cobranca_vencimento": 3, "implantacao_isentar": 3, "pagamento_receber_dinheiro": 3, "teste_estender": 3,
      "link_painel_novo": 3, "chave_api_revogar": 3, "cobranca_teste_definir": 3
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave"
    }'::jsonb);
$$;

CREATE OR REPLACE FUNCTION rx_central_nivel(p_acao text, d jsonb) RETURNS int LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_acao = 'editar_limites' AND upper(btrim(COALESCE(d #>> '{campos,limitar_franquia}', ''))) = 'SIM' THEN 2
    WHEN p_acao = 'cobranca_teste_definir' AND COALESCE(d ->> 'cliente_id', '') = '' THEN 2
    ELSE (rx_central_niveis() #>> ARRAY['acoes', p_acao])::int END;
$$;

-- Confere o nível. Devolve NULL quando pode seguir, ou a resposta de recusa (sem dado pessoal).
CREATE OR REPLACE FUNCTION rx_central_conferir_nivel(p_acao text, d jsonb, p_nivel int) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_nome text;
BEGIN
  IF p_nivel IS NULL OR p_nivel <= 1 THEN RETURN NULL; END IF;
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('ok', false, 'nivel', p_nivel, 'mensagem', 'Toque em Confirmar para seguir.');
  END IF;
  IF p_nivel = 2 THEN RETURN NULL; END IF;
  -- Nível 3: o nome da clínica que a ação muda (na chave da API, a clínica dona da chave).
  IF p_acao = 'chave_api_revogar' THEN
    SELECT x.* INTO c FROM api_chaves k JOIN cadastro x ON x.cliente_id = k.cliente_id
     WHERE k.id = CASE WHEN COALESCE(d ->> 'id', '') ~ '^\d{1,18}$' THEN (d ->> 'id')::bigint END ORDER BY x.row_number LIMIT 1;
  ELSE
    SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d ->> 'cliente_id', '') ORDER BY row_number LIMIT 1;
  END IF;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Clínica não encontrada.'); END IF;
  v_nome := rx_central_nome(c);
  IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
    RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome da clínica (' || v_nome || ').');
  END IF;
  RETURN NULL;
END $$;

-- ============================================================ chaves padrão (DEC-067): só liga, e só na primeira vez

DO $$
DECLARE k text; v_antes text;
BEGIN
  IF EXISTS (SELECT 1 FROM central_registro WHERE evento = 'chaves_padrao' AND detalhe ->> 'sql' = '030') THEN RETURN; END IF;
  FOREACH k IN ARRAY ARRAY[
    -- telas só de leitura
    'tela_inicio', 'tela_clientes', 'tela_dinheiro', 'tela_uso', 'tela_sistema', 'tela_avisos', 'tela_funil', 'tela_sessoes',
    'tela_funil_completo', 'tela_sistema_github', 'tela_registro', 'tela_chaves_api', 'tela_cliente_completa', 'tela_cliente_asaas',
    -- edições de baixo risco
    'editar_assistente', 'editar_configuracoes', 'editar_recursos', 'editar_limites', 'editar_onboarding', 'editar_links', 'liberar_recursos'
  ] LOOP
    SELECT valor INTO v_antes FROM central_config WHERE chave = k AND NOT so_por_sql;
    IF v_antes = 'NAO' THEN
      UPDATE central_config SET valor = 'SIM', atualizado_em = now() WHERE chave = k;
      PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k, 'antes', 'NAO', 'depois', 'SIM', 'como', 'sql/030 (chaves padrão)'), '', 'sql/030', NULL);
    END IF;
  END LOOP;
  -- Ficam como estão (desligadas até o Jean ligar): tela_cliente_sensivel; editar_plano, editar_preco, editar_cobranca,
  -- editar_teste, editar_situacao, editar_empresa (até o teste no sandbox); editar_chaves_api e editar_avisos_eventos.
  -- Só por SQL: tela_agregados_pacientes (DEC-057), cobranca_teste_cliente, asaas_ambiente.
  PERFORM rx_central_registrar('chaves_padrao', jsonb_build_object('sql', '030'), '', 'sql/030', NULL);
END $$;

-- ============================================================ rx_central (sql/029) com o toggle num toque e os níveis

CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_nivel int;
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
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao),
      'niveis', rx_central_niveis()));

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
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  -- Níveis de confirmação (DEC-066, sql/030): conferidos aqui, antes de qualquer edição. Passou: o pedido segue para as
  -- funções de sempre (rx_central_cliente e rx_central_editar, sem mudança), com o "CONFIRMAR" e o código da clínica que
  -- elas esperam.
  v_nivel := rx_central_nivel(p_acao, d);
  IF v_nivel IS NOT NULL THEN
    r := rx_central_conferir_nivel(p_acao, d, v_nivel);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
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


