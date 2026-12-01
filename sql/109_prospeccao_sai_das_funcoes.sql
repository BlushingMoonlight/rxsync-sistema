-- sql/109: a prospecção sai das funções da Central, sem apagar dado nenhum (DEC-224, #295, PR 1 de 2 do banco).
-- O que é, nesta ordem:
--   1) o preço do token da OpenAI (o custo de IA de Central › Métricas) passa para 2 chaves novas da central_config,
--      preco_mil_tokens_entrada e preco_mil_tokens_saida, só por SQL (não aparecem nos Ajustes), com o valor de hoje
--      copiado da tabela de custos da prospecção; quem muda o preço é a ação nova custo_ia_preco_salvar (nível 1, só com a
--      tela Métricas ligada; o mesmo pedido do botão de antes);
--   2) as 8 chaves da prospecção na central_config ficam desligadas e só por SQL (somem dos Ajustes e não ligam mais);
--      as linhas saem no sql/112, com as tabelas;
--   3) 15 funções da Central são recriadas sem nada da prospecção (telas, ações, níveis, regras, o assistente, a limpeza,
--      o sinal de vida dos workflows 52 e 53, o custo de IA da prospecção e as origens do clique e da campanha no funil
--      completo): rx_central, rx_central_nivel, rx_central_niveis, rx_central_leituras, rx_central_conferir_nivel,
--      rx_central_ia_leituras, rx_central_ia_chaves, rx_central_ia_acoes, rx_central_ia_ler, rx_central_ia_ferramentas,
--      rx_central_ia_prompt, rx_central_ia_propor, rx_central_limpar, rx_central_metricas e
--      rx_central_tela_funil_completo. Cada uma é a cópia da versão valendo (conferida no banco-modelo com todos os sql/
--      até o 108), só sem os trechos da prospecção;
--   4) sai a rx_central_origem_grupo (juntava as origens da prospecção numa linha; ninguém mais a chama).
-- Fica para o sql/112 (o PR que apaga dado em produção e precisa do ok do Jean): as 27 tabelas prosp_*, as funções
--   rx_prosp_* e rx_central_prosp*, os 3 gatilhos, as colunas cadastro.origem_clique e cadastro.origem_campanha e as 8
--   linhas da central_config. Até lá, nada chama essas funções: os workflows 50 a 54 saem no mesmo PR deste arquivo.
-- Quem usa: os workflows 04 (Central), 06 (assistente da Central) e 03 (rx_central_limpar).
-- Pode rodar de novo: CREATE OR REPLACE; as chaves novas entram com ON CONFLICT DO NOTHING (o preço já mudado fica);
--   o UPDATE das chaves da prospecção dá o mesmo resultado; DROP ... IF EXISTS.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) o preço do token da OpenAI
-- O valor de hoje vem da tabela de custos da prospecção (0 quando ainda não foi preenchido).
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql)
SELECT x.chave, COALESCE((SELECT valor FROM prosp_custos WHERE tipo = x.chave), 0)::text, x.descricao, 1, true
  FROM (VALUES ('preco_mil_tokens_entrada', 'Preço de mil tokens de entrada da OpenAI, em reais (custo de IA em Central › Métricas; muda pelo botão da própria tela; DEC-224)'),
               ('preco_mil_tokens_saida', 'Preço de mil tokens de saída da OpenAI, em reais (custo de IA em Central › Métricas; muda pelo botão da própria tela; DEC-224)')) x(chave, descricao)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 2) as chaves da prospecção: desligadas e só por SQL
UPDATE central_config SET valor = 'NAO', so_por_sql = true, atualizado_em = now(),
       descricao = 'Saiu com a prospecção (DEC-224); a linha sai no sql/112.'
 WHERE chave IN ('tela_prospeccao', 'editar_prospeccao', 'editar_numeros_prospeccao', 'prosp_busca', 'prosp_ia', 'prosp_disparo',
                 'prosp_politica_v10', 'prosp_balanceamento');

-- ============================================================ 3) as 15 funções da Central, sem a prospecção

-- (cópia da versão valendo; sql/109: sem a prospecção)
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
      'niveis', rx_central_niveis()));   -- sql/109 (DEC-224): sem o sinal de vida dos workflows 52 e 53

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
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_nivel(p_acao text, d jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 STABLE
AS $$
BEGIN
  IF p_acao = 'editar_limites' AND upper(btrim(COALESCE(d #>> '{campos,limitar_franquia}', ''))) = 'SIM' THEN RETURN 2; END IF;
  IF p_acao = 'cobranca_teste_definir' AND COALESCE(d ->> 'cliente_id', '') = '' THEN RETURN 2; END IF;
  RETURN (rx_central_niveis() #>> ARRAY['acoes', p_acao])::int;
END $$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_niveis()
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE
AS $$
  SELECT jsonb_build_object(
    'acoes', '{
      "cliente_editar_assistente": 1, "cliente_editar_configuracoes": 1, "cliente_editar_recursos": 1, "editar_limites": 1,
      "franquia_aviso_registrar": 1, "chave_api_limites": 1, "asaas_foto_atualizar": 1,
      "situacao_pausar": 2, "situacao_retomar": 2, "situacao_reativar": 2, "cancelamento_desfazer": 2,
      "link_painel_reenviar": 2, "link_conectar_reenviar": 2, "reenviar_onboarding": 2, "recurso_liberar": 2, "recurso_revogar": 2,
      "cliente_editar_empresa": 2, "chave_api_criar": 2, "aviso_destino_definir": 2, "aviso_destino_desligar": 2, "desfazer": 2,
      "plano_trocar": 3, "situacao_suspender": 3, "cancelamento_agendar": 3, "preco_especial": 3, "cobranca_proxima_data": 3,
      "cobranca_vencimento": 3, "implantacao_isentar": 3, "pagamento_receber_dinheiro": 3, "teste_estender": 3,
      "link_painel_novo": 3, "chave_api_revogar": 3, "cobranca_teste_definir": 3,
      "cliente_excluir": 3, "cliente_excluir_lote": 3, "cliente_marcar_teste": 3,
      "cliente_congelar": 3, "cliente_congelar_renovar": 2, "cliente_descongelar": 3, "cliente_editar_cadastro": 2,
      "custo_ia_preco_salvar": 1,
      "conversas_enviar": 2
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave",
      "nivel_3_senha": "nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas (DEC-095)",
      "conversas_enviar": "nível 2: as conversas, a agenda e os pacientes vão só para o e-mail do cadastro da clínica, também com ela congelada (DEC-131, DEC-206)",
      "cliente_excluir": "nível 3: o nome da clínica. Clínica de teste: apaga na hora. Clínica de verdade: a pedido dela (a_pedido, com o motivo e como ela pediu), apaga na hora e guarda só o mínimo; sem o pedido, encerra hoje (o WhatsApp desconecta na hora) e os dados saem em 15 dias (DEC-190, DEC-205)",
      "cliente_congelar": "nível 3: o nome da clínica; só contratada e no ar, sem cobrança vencida; motivo e combinado obrigatórios; 90 dias (DEC-206)",
      "cliente_congelar_renovar": "nível 2: mais 90 dias (DEC-206)",
      "cliente_descongelar": "nível 3: o nome da clínica; o próximo vencimento (depois de hoje, até 90 dias) e a assinatura nova pela fila (DEC-206)",
      "cliente_editar_cadastro": "nível 2; nível 3 (o nome da clínica) quando o e-mail de entrada do dono muda, com o aviso ao e-mail antigo e ao novo; a modalidade só na clínica de teste (DEC-206, no lugar do cliente_editar_login e do cliente_editar_modalidade da DEC-190)",
      "cliente_excluir_lote": "nível 3: digitar EXCLUIR e o número de clínicas; só clínicas de teste, até 50 (DEC-190)",
      "cliente_marcar_teste": "nível 3: o nome da clínica; só quem nunca pagou (DEC-190)"
    }'::jsonb);
$$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_leituras()
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo',
    'registro', 'chaves_api', 'agregados', 'cliente_sensivel',
    'cliente_painel_historico'];   -- sql/060
$$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_conferir_nivel(p_acao text, d jsonb, p_nivel integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
AS $$
DECLARE c cadastro; v_nome text;
BEGIN
  IF p_nivel IS NULL OR p_nivel <= 1 THEN RETURN NULL; END IF;
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('ok', false, 'nivel', p_nivel, 'mensagem', 'Toque em Confirmar para seguir.');
  END IF;
  IF p_nivel = 2 THEN RETURN NULL; END IF;
  -- sql/083: os Termos v8, do mesmo jeito ("Termos v8").
  IF p_acao = 'ligar_chave_termos_v8' THEN
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca('Termos v8') THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v8).');
    END IF;
    RETURN NULL;
  END IF;
  -- sql/063 (DEC-150): ligar os Termos v7 pede o nome da troca, "Termos v7" (não é de uma clínica).
  IF p_acao = 'ligar_chave_termos_v7' THEN
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca('Termos v7') THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v7).');
    END IF;
    RETURN NULL;
  END IF;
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

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_ia_leituras()
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'funil_completo', 'metricas'];
$$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_ia_chaves()
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
AS $$
  SELECT ARRAY['tela_inicio', 'tela_clientes', 'tela_dinheiro', 'tela_uso', 'tela_sistema', 'tela_sistema_github', 'tela_avisos',
    'tela_funil', 'tela_funil_completo', 'tela_metricas',
    'editar_assistente', 'editar_configuracoes', 'editar_recursos', 'editar_limites', 'editar_onboarding', 'editar_plano',
    'editar_preco', 'editar_cobranca', 'editar_teste', 'editar_situacao',
    'liberar_recursos'];
$$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_ia_acoes()
 RETURNS text[]
 LANGUAGE sql
 STABLE
AS $$
  SELECT ARRAY(SELECT k FROM jsonb_object_keys(rx_central_niveis()->'acoes') k
                WHERE k <> ALL (ARRAY['cliente_editar_empresa', 'chave_api_criar', 'chave_api_revogar', 'chave_api_limites',
                  'aviso_destino_definir', 'aviso_destino_desligar', 'cobranca_teste_definir', 'link_painel_reenviar', 'link_painel_novo',
                  'link_conectar_reenviar',
                  -- sql/109 (DEC-224): o preço do token da IA só pela tela Métricas
                  'custo_ia_preco_salvar',
                  -- sql/090 (DEC-193): as ações da DEC-190 rodam pela rx_central_clinicas, só pela tela
                  'cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste', 'cliente_editar_login', 'cliente_editar_modalidade',
                  -- sql/093 (DEC-205, DEC-206): as ações novas da rx_central_clinicas também só pela tela
                  'cliente_congelar', 'cliente_congelar_renovar', 'cliente_descongelar', 'cliente_editar_cadastro'])
                ORDER BY k) || ARRAY['ligar_chave'];
$$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_ia_ler(p_sessao bigint, p_tela text, p_args jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE a jsonb := COALESCE(p_args, '{}'); v_chave text; r jsonb;
BEGIN
  IF NOT (COALESCE(p_tela, '') = ANY (rx_central_ia_leituras())) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta tela fica fora do assistente.');
  END IF;
  BEGIN
    v_chave := CASE p_tela WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
      WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
      WHEN 'funil' THEN 'tela_funil' WHEN 'funil_completo' THEN 'tela_funil_completo' WHEN 'metricas' THEN 'tela_metricas' END;
    IF rx_central_cfg(v_chave) <> 'SIM' THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta tela está desligada nos Ajustes da Central (' || v_chave || ').');
    END IF;
    r := CASE p_tela
      WHEN 'inicio' THEN rx_central_tela_inicio() WHEN 'clientes' THEN rx_central_tela_clientes()
      WHEN 'cliente' THEN rx_central_tela_cliente(COALESCE(a->>'cliente_id', ''))
      WHEN 'dinheiro' THEN rx_central_tela_dinheiro() WHEN 'uso' THEN rx_central_tela_uso() WHEN 'sistema' THEN rx_central_tela_sistema()
      WHEN 'avisos' THEN rx_central_tela_avisos(a) WHEN 'funil' THEN rx_central_tela_funil()
      WHEN 'funil_completo' THEN rx_central_tela_funil_completo() WHEN 'metricas' THEN rx_central_metricas() END;
  END;
  RETURN rx_central_ia_limpar(COALESCE(r, jsonb_build_object('ok', false, 'mensagem', 'Nada encontrado.')));
END $$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_ia_ferramentas()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  SELECT jsonb_build_array(
    jsonb_build_object('type', 'function', 'function', jsonb_build_object('name', 'ler',
      'description', 'Lê uma tela da Central (os dados já vêm sem CPF, CNPJ, senhas, chaves e dados de pacientes, com e-mails e números mascarados).',
      'parameters', jsonb_build_object('type', 'object', 'properties', jsonb_build_object(
        'tela', jsonb_build_object('type', 'string', 'enum', to_jsonb(rx_central_ia_leituras())),
        'cliente_id', jsonb_build_object('type', 'string', 'description', 'Para a tela "cliente": o código da clínica (CLI-...), da lista "clientes".'),
        'filtro', jsonb_build_object('type', 'string'), 'pagina', jsonb_build_object('type', 'integer')),
        'required', jsonb_build_array('tela')))),
    jsonb_build_object('type', 'function', 'function', jsonb_build_object('name', 'propor',
      'description', 'Propõe uma mudança ao Jean. Não executa: o banco calcula o antes e o depois, e a mudança só roda depois do Confirmar na tela.',
      'parameters', jsonb_build_object('type', 'object', 'properties', jsonb_build_object(
        'acao', jsonb_build_object('type', 'string', 'enum', to_jsonb(rx_central_ia_acoes())),
        'dados', jsonb_build_object('type', 'object', 'description', 'O pedido da ação, como a tela mandaria (ex.: {"cliente_id": "CLI-...", "campos": {...}}). Para ligar_chave: {"chave": ..., "valor": "SIM" ou "NAO"}, só com uma destas chaves: '
          || array_to_string(rx_central_ia_chaves(), ', ') || '.'),
        'resumo', jsonb_build_object('type', 'string', 'description', 'Uma frase que explica a mudança.')),
        'required', jsonb_build_array('acao', 'dados', 'resumo')))));
$$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_ia_prompt()
 RETURNS text
 LANGUAGE sql
 STABLE
AS $$
  SELECT 'Você é o assistente da Central RXSync, a ferramenta interna em que o Jean (dono da RXSync) administra as clínicas clientes. '
    || 'Hoje é ' || to_char(rx_central_hoje(), 'DD/MM/YYYY') || ' (horário de Brasília).' || E'\n\n'
    || 'Regras fixas:' || E'\n'
    || '- Responda em português do Brasil, curto e direto, em tópicos quando ajudar.' || E'\n'
    || '- Use só o que as ferramentas devolverem e diga de que tela veio cada número. Se não souber, diga que não sabe.' || E'\n'
    || '- Para mudar qualquer coisa, use a ferramenta "propor". Nada muda sem o Jean tocar em Confirmar na tela; nunca diga que já mudou.' || E'\n'
    || '- Nunca peça, mostre nem tente descobrir CPF, CNPJ, senhas, chaves, tokens, dados de pacientes nem o texto das conversas do teste ao vivo do site. '
    || 'Os e-mails e números aparecem mascarados de propósito: não tente adivinhar o valor completo.' || E'\n'
    || '- Segurança (senha, sair, aparelhos, acessos), chaves da API e exportar ficam fora: diga ao Jean para usar a tela.' || E'\n'
    || '- Você não dá orientação clínica, diagnóstico nem prescrição.' || E'\n'
    || '- Formato: texto simples para ler no celular. Negrito só com um asterisco de cada lado (*assim*), nunca dois; listas com "• "; sem títulos com # e sem tabelas.' || E'\n'
    -- lugares-ia: começo (gerado pelo scripts/ia_listas.mjs --gravar; não edite à mão)
    || '- Lugares da Central: quando indicar onde fazer algo na Central, use só um destes caminhos, escritos assim: Agregados de pacientes; Ajustes da Central; API (Enterprise); Avisos; Clientes; Crescimento; Financeiro; Métricas; Saúde do sistema; Segurança; Segurança › Registro; Uso e limites. Nunca invente outro caminho; se não souber o lugar, diga para procurar pelo nome na busca da Central.' || E'\n'
    || '- Lugares do painel da clínica (o que a clínica vê em /painel/): quando disser onde a clínica muda algo, use só um destes caminhos (entre parênteses, o que fica em cada lugar): Agenda; Agenda › Ajustes da agenda; Agenda › Ajustes da agenda › Feriados (Bloquear feriados); Agenda › Ajustes da agenda › Horários de atendimento; Agenda › Ajustes da agenda › Integração e planilhas; Agenda › Ajustes da agenda › Integração e planilhas › Importações da agenda; Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema; Agenda › Ajustes da agenda › Integração e planilhas › Link de agendamento do seu sistema (Enviar link de agendamento, Link de agendamento); Agenda › Ajustes da agenda › Integração e planilhas › Reservio (Integração com o Reservio); Agenda › Ajustes da agenda › Médicos e tipos (Agenda por médico); Agenda › Ajustes da agenda › Perguntas antes de agendar (Perguntas antes de agendar); Agenda › Ajustes da agenda › Receber dos pacientes (Mandar o link de pagamento depois de marcar, Link de pagamento da clínica, Frase que vai junto, Valor da consulta, para o Asaas, Mandar também no lembrete); Agenda › Ajustes da agenda › Regras da agenda (Duração da consulta, Intervalo entre consultas, Antecedência mínima, Marcar com até quantos dias, Fuso horário, Agrupar pacientes); Agenda › Documentos; Agenda › Lista de espera; Agenda › Mais › Bloquear horário; Agenda › Nova consulta; Assistente; Assistente › Informações extras (Informações extras); Assistente › Jeito de conversar (Primeira mensagem, Tom de voz, Horário de funcionamento, Horário da equipe, Fora do horário da equipe, Política de privacidade da clínica); Assistente › Limites (Assuntos que ela evita, Palavras proibidas, Números que ela não responde, Regras de linguagem); Assistente › Mensagens automáticas (Lembretes de consulta, Retomar conversa parada, Pesquisa de satisfação, Quando perguntar, Link de avaliação no Google, Avisar retorno vencido, Prazo de retorno padrão, Convidar quem sumiu, Convidar depois de, Limite de avisos por dia); Assistente › O que ela faz (Leitura de fotos e PDFs, Agendamento pela assistente, Resumo do paciente, Fila de espera, Reconhecer quem volta, 1ª vez ou retorno no resumo); Assistente › Perguntas frequentes; Assistente › Sua clínica (Nome da clínica, Apresentação, Serviços e consultas, O que vocês não fazem, Profissionais, Endereço, Como chegar); Assistente › Urgência e equipe (O que é urgência, Resposta de urgência, Telefone de urgência, Quando chamar alguém da equipe, WhatsApp que recebe os avisos, Pausa quando a equipe responde); Assistente › Valores, convênios e regras (Preços, Formas de pagamento, Convênios, Regras de agendamento); Conta; Conta › Acessos recentes; Conta › Assistente de gestão (Assistente de gestão, Números autorizados, Pode fazer alterações, Resumo da agenda no WhatsApp, Dias do resumo); Conta › Baixar meus dados; Conta › Contato e responsável técnico (E-mail da conta, Telefone do responsável, Telefone da recepção, Responsável técnico, Registro no conselho, Quem atende no WhatsApp, Sistema de gestão que vocês usam); Conta › Dados do contrato; Conta › Equipe; Conta › O que mudou no painel; Conta › Plano e pagamento; Conta › WhatsApp da clínica; Hoje; Hoje › Ver resultados; Pacientes; Pacientes › Mais › Organizar: duplicados e importação; Pacientes › Mais › Organizar: duplicados e importação › Importações; Pacientes › Mais › Organizar: duplicados e importação › Importar pacientes; Pacientes › Mais › Organizar: duplicados e importação › Possíveis duplicados; Pacientes › Novo paciente. Nunca invente outro caminho; se o assunto não estiver nesta lista, diga para a clínica procurar pelo nome na lupa do painel.'
    -- lugares-ia: fim
    ;
$$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_ia_propor(p_pedido bigint, p_acao text, p_dados jsonb, p_resumo text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE p central_ia_pedidos; d jsonb := COALESCE(p_dados, '{}'); v_nivel int; v_nome text; v_antes jsonb; v_depois jsonb; v_id bigint; c cadastro;
BEGIN
  SELECT * INTO p FROM central_ia_pedidos WHERE id = p_pedido FOR UPDATE;
  IF p.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Pedido vencido.'); END IF;
  IF jsonb_typeof(d) <> 'object' OR NOT (COALESCE(p_acao, '') = ANY (rx_central_ia_acoes())) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta ação fica fora do assistente: o Jean faz pela tela.');
  END IF;
  -- Só as chaves da lista do que pode (rx_central_ia_chaves) e, mesmo nela, nunca uma "só por SQL".
  IF p_acao = 'ligar_chave' AND (NOT (COALESCE(d->>'chave', '') = ANY (rx_central_ia_chaves()))
     OR NOT EXISTS (SELECT 1 FROM central_config WHERE chave = d->>'chave' AND NOT so_por_sql)) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta chave fica fora do assistente.');
  END IF;
  -- Nada do "nunca" entra numa proposta (nem um CPF ou uma senha que a IA inventasse), e nada mascarado vira dado gravado
  -- (o que a IA viu mascarado não é o valor de verdade).
  IF EXISTS (SELECT 1 FROM jsonb_object_keys(d) k WHERE rx_central_ia_fora(k))
     OR (jsonb_typeof(d->'campos') = 'object' AND EXISTS (SELECT 1 FROM jsonb_object_keys(d->'campos') k WHERE rx_central_ia_fora(k))) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'A proposta mexe num dado que fica fora do assistente: o Jean faz pela tela.');
  END IF;
  IF d::text ~ '•••|\[número oculto\]' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'A proposta tem um dado mascarado: peça ao Jean para preencher na tela.');
  END IF;
  IF cardinality(p.propostas) >= 5 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Limite de 5 propostas por pergunta.'); END IF;
  IF (SELECT count(*) FROM central_ia_propostas WHERE (criada_em AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()) >= 30 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Limite de 30 propostas por dia.');
  END IF;
  d := d - 'confirmacao' - 'confirmacao_nome' - 'confirmacao_cliente';
  FOR v_nome IN SELECT k FROM jsonb_object_keys(d) k WHERE k LIKE '\_%' LOOP d := d - v_nome; END LOOP;
  v_antes := rx_central_ia_antes(p_acao, d);
  IF v_antes ? 'erro_clinica' THEN RETURN jsonb_build_object('ok', false, 'mensagem', v_antes->>'erro_clinica'); END IF;
  v_nivel := CASE WHEN p_acao = 'ligar_chave' THEN 1 ELSE rx_central_nivel(p_acao, d) END;   -- sql/109 (DEC-224): ligar uma chave pelo assistente é sempre um toque
  v_nivel := COALESCE(v_nivel, 1);
  v_nome := '';
  IF v_nivel = 3 THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1;
    v_nome := COALESCE(rx_central_nome(c), '');
  END IF;
  v_depois := CASE WHEN jsonb_typeof(d->'campos') = 'object' THEN jsonb_build_object('campos', d->'campos') || (d - 'campos') ELSE d END;
  INSERT INTO central_ia_propostas (sessao_id, registro_id, acao, dados, resumo, antes, depois, nivel, nome_nivel3)
  VALUES (p.sessao_id, p.registro_id, p_acao, d, left(rx_central_ia_mascarar(COALESCE(p_resumo, '')), 300),
          rx_central_ia_limpar(v_antes), rx_central_ia_limpar(v_depois), v_nivel, COALESCE(v_nome, ''))
  RETURNING id INTO v_id;
  UPDATE central_ia_pedidos SET propostas = propostas || v_id WHERE id = p.id;
  RETURN jsonb_build_object('ok', true, 'proposta_id', v_id, 'nivel', v_nivel, 'antes', rx_central_ia_limpar(v_antes), 'depois', rx_central_ia_limpar(v_depois),
    'mensagem', 'Proposta guardada. Ela só roda depois que o Jean tocar em Confirmar na tela' || CASE WHEN v_nivel = 3 THEN ' e digitar o nome.' ELSE '.' END);
END $$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_limpar()
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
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
  -- sql/041: aparelhos com Face ID (sem uso desde o sql/048) 30 dias depois de desativados; 
  DELETE FROM central_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  -- sql/048: aparelhos lembrados 30 dias depois de vencer ou de serem esquecidos.
  DELETE FROM central_lembrancas WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  RETURN r;
END $$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_metricas()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  WITH c AS (
    SELECT c.*, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado, btrim(c.status) AS st,
           rx_central_valor_mes(c.valor_mensal, c._forma_pagamento) AS v_mes,
           CASE WHEN lower(btrim(c._forma_pagamento)) = 'avista' THEN 'anual_a_vista' WHEN lower(btrim(c._ciclo)) = 'anual' THEN 'anual_parcelado' ELSE 'mensal' END AS tipo,
           rx_central_pagante(c) AS pagante   -- sql/084 (DEC-188)
      FROM cadastro c WHERE COALESCE(btrim(c.interna), '') <> 'SIM'),
  pag AS (SELECT * FROM c WHERE pagante),
  mes AS (SELECT date_trunc('month', rx_central_hoje())::date AS ini),
  tok AS (
    SELECT COALESCE((SELECT sum((detalhe->>'tokens_entrada')::int) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini), 0) AS c_in,
           COALESCE((SELECT sum((detalhe->>'tokens_saida')::int) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini), 0) AS c_out,
           -- sql/109 (DEC-224): o preço fica na central_config
           CASE WHEN rx_central_cfg('preco_mil_tokens_entrada') ~ '^[0-9]+(\.[0-9]+)?$' THEN rx_central_cfg('preco_mil_tokens_entrada')::numeric ELSE 0 END AS pr_in,
           CASE WHEN rx_central_cfg('preco_mil_tokens_saida') ~ '^[0-9]+(\.[0-9]+)?$' THEN rx_central_cfg('preco_mil_tokens_saida')::numeric ELSE 0 END AS pr_out)
  SELECT jsonb_build_object(
    'mrr', jsonb_build_object('total', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag),
      'mensal', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'mensal'),
      'anual_parcelado', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'anual_parcelado'),
      'anual_a_vista_mes', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'anual_a_vista'),
      'regra', 'Clínicas contratadas no ar e as em implantação que já pagaram; o anual à vista entra dividido por 12.'),
    'pagantes_no_ar', (SELECT count(*) FROM pag WHERE ligado),
    'ticket_medio', (SELECT CASE WHEN count(*) > 0 THEN round(sum(v_mes) / count(*), 2) END FROM pag),
    'cancelamentos_mes', (SELECT jsonb_build_object('clinicas', count(*), 'receita_perdida', COALESCE(sum(v_mes), 0)::numeric(12,2),
                            'regra', 'Clínicas contratadas com o cancelamento neste mês (o valor é o que ainda está no cadastro).')
                            FROM c, mes WHERE modal = 'contratado' AND rx_central_dia(cancelar_em) >= mes.ini AND rx_central_dia(cancelar_em) <= rx_central_hoje()),
    'conversao_teste_90d', (SELECT jsonb_build_object('testes', count(*), 'viraram_contrato', count(*) FILTER (WHERE modal = 'contratado'),
                              'percentual', CASE WHEN count(*) > 0 THEN round(100.0 * count(*) FILTER (WHERE modal = 'contratado') / count(*), 1) END,
                              'regra', 'Testes grátis começados nos últimos 90 dias e quantos viraram contrato.')
                              FROM c WHERE btrim(trial_fim) <> '' AND rx_central_dia(data_aceite) > rx_central_hoje() - 90),
    'dias_ate_go_live_90d', (SELECT round(avg(rx_central_dia(data_golive) - rx_central_dia(data_aceite)), 1) FROM c
                               WHERE rx_central_dia(data_golive) > rx_central_hoje() - 90 AND rx_central_dia(data_aceite) IS NOT NULL),
    'custo_ia_mes', (SELECT jsonb_build_object('nome', 'Custo de IA (assistente da Central)',
                       'central', jsonb_build_object('tokens_entrada', c_in, 'tokens_saida', c_out, 'reais', round((c_in / 1000.0) * pr_in + (c_out / 1000.0) * pr_out, 2)),
                       'total_reais', round((c_in / 1000.0) * pr_in + (c_out / 1000.0) * pr_out, 2),
                       'preco_preenchido', pr_in > 0 AND pr_out > 0,
                       'aviso', 'O atendimento das clínicas não entra: o banco só conta as mensagens, não os tokens.',
                       'mensagens_atendimento_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens, mes WHERE dia >= mes.ini))
                       FROM tok),
    'uso_ia_central_mes', (SELECT jsonb_build_object(
                             'perguntas', (SELECT count(*) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini),
                             'propostas', (SELECT count(*) FROM central_ia_propostas, mes WHERE criada_em >= mes.ini),
                             'confirmadas', (SELECT count(*) FROM central_ia_propostas, mes WHERE criada_em >= mes.ini AND situacao = 'confirmada'))));
$$;

-- (cópia da versão valendo; sql/109: sem a prospecção)
CREATE OR REPLACE FUNCTION rx_central_tela_funil_completo()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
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
       SELECT COALESCE(NULLIF(left(btrim(COALESCE(_origem, '')), 60), ''), '(sem origem)') AS o, count(*) AS n FROM c GROUP BY 1) t),   -- sql/109 (DEC-224): a origem como veio, sem agrupar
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
COMMENT ON FUNCTION rx_central_ia_acoes() IS 'As ações que o assistente da Central pode propor: as da tabela de níveis, menos as que ficam só na tela (chaves da API, links, o preço do token da IA e, desde o sql/090, DEC-193, as da DEC-190: excluir, marcar como teste, e-mail de entrada e modalidade) (sql/061, sql/090, sql/109).';

-- ============================================================ 4) a rx_central_origem_grupo (sem CASCADE)
DROP FUNCTION IF EXISTS rx_central_origem_grupo(text);

-- ============================================================ 5) conferência (desfaz tudo se falhar)
DO $$
DECLARE v_sobra text;
BEGIN
  -- Nenhuma função fora das da própria prospecção (rx_prosp_*, rx_central_prosp*, que saem no sql/112) cita a prospecção
  -- nem as colunas de origem que saem.
  SELECT string_agg(p.oid::regprocedure::text, ', ' ORDER BY 1) INTO v_sobra
    FROM pg_proc p JOIN pg_namespace s ON s.oid = p.pronamespace
   WHERE s.nspname = 'public' AND p.proname NOT LIKE 'rx\_prosp\_%' AND p.proname NOT LIKE 'rx\_central\_prosp%'
     AND (regexp_replace(p.prosrc, '-- lugares-ia: começo.*-- lugares-ia: fim', '') ~* 'prosp|origem_clique|origem_campanha');
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/109: função de fora da prospecção ainda cita a prospecção: %. Nada foi aplicado.', v_sobra; END IF;

  IF (SELECT count(*) FROM central_config WHERE chave IN ('preco_mil_tokens_entrada', 'preco_mil_tokens_saida') AND so_por_sql) <> 2 THEN
    RAISE EXCEPTION 'sql/109: faltam as chaves do preço do token da IA. Nada foi aplicado.';
  END IF;
  IF EXISTS (SELECT 1 FROM central_config WHERE chave IN ('tela_prospeccao', 'editar_prospeccao', 'editar_numeros_prospeccao', 'prosp_busca',
               'prosp_ia', 'prosp_disparo', 'prosp_politica_v10', 'prosp_balanceamento') AND (valor <> 'NAO' OR NOT so_por_sql)) THEN
    RAISE EXCEPTION 'sql/109: sobrou chave da prospecção ligada ou mudável pelos Ajustes. Nada foi aplicado.';
  END IF;
  IF (rx_central_niveis() #>> '{acoes,custo_ia_preco_salvar}') IS DISTINCT FROM '1' THEN
    RAISE EXCEPTION 'sql/109: a ação custo_ia_preco_salvar está sem o nível 1. Nada foi aplicado.';
  END IF;
  IF 'custo_ia_preco_salvar' = ANY (rx_central_ia_acoes()) THEN
    RAISE EXCEPTION 'sql/109: o assistente não pode propor o preço do token. Nada foi aplicado.';
  END IF;
END $$;
