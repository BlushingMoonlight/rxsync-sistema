-- sql/098: a campanha em 5 passos e "Ligar a campanha" numa confirmação só (DEC-211, etapa E4 da prospecção mais simples).
-- O que é:
--   1) prosp_campanha_nova (nível 1, chave editar_prospeccao): o público, a campanha, o conjunto e a primeira mensagem
--      nascem juntos, em rascunho, numa transação só, pela mesma conferência de sempre (rx_prosp_salvar e rx_prosp_validar).
--      O fuso é perguntado uma vez: o do público vale para a entrega do conjunto. Nada é ligado aqui;
--   2) prosp_ligar_tudo (nível 3: o nome da campanha e, com a última senha de mais de 12 horas, a senha de novo): liga a
--      campanha, os conjuntos e as mensagens que não estão encerrados, os números dos conjuntos (só conectados) e as chaves
--      prosp_busca, prosp_ia e prosp_disparo que faltarem, com as mesmas travas do ligar_chave (o disparo só com a Política
--      v10 e o balanceamento, chaves só por SQL). O número continua nascendo pausado: quem liga é esta ação;
--   3) as duas ações ficam fora do assistente da Central (rx_central_ia_acoes): só pela tela.
-- A segurança do envio não muda: a rx_prosp_lote (workflow 51) continua conferindo as janelas, os tetos, o aquecimento,
--   o "não contatar", o SAIR, os 60 dias entre campanhas e o sinal de vida do 52 e do 53.
-- Quem usa: workflow 04 (Central, pela rx_central → rx_central_prosp).
-- Pode rodar de novo: sim (CREATE OR REPLACE).
-- Funções copiadas (só os trechos marcados "sql/098" mudam; um SQL futuro parte desta versão):
--   rx_central, rx_central_niveis, rx_central_ia_acoes e rx_central_prosp (do sql/095), rx_prosp_nome_nivel3 (do sql/031).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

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
    -- sql/056 (DEC-125): ligar os links de demonstração é nível 2 e só depois da Política v17 publicada (chave só por SQL).
    IF k.chave = 'demo_links' AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_demo_links', d, 2);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF rx_central_cfg('demo_politica_v17') <> 'SIM' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'Os links de demonstração só ligam depois da Política de Privacidade v17 publicada (DEC-125).'));
      END IF;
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
  IF p_acao = 'prosp_conversas' THEN   -- sql/095 (DEC-211): sem o Sugerir melhorias
    RETURN rx_central_prosp_conversas(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/059 (#67, DEC-131): enviar o histórico das conversas ao e-mail do cadastro (nível 2, já conferido acima).
  IF p_acao = 'conversas_enviar' THEN
    RETURN rx_central_conversas_enviar(d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/056 (DEC-125): Marketing › Demonstrações (as leituras e as edições; o nível já foi conferido acima).
  IF p_acao IN ('dem_lista', 'dem_link', 'dem_visita', 'dem_criar', 'dem_editar', 'dem_desativar', 'dem_reativar', 'dem_ver', 'dem_apagar') THEN
    RETURN rx_central_demonstracoes(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- Prospecção (sql/031, DEC-069 a DEC-079): telas e edições de Marketing › Prospecção. A chave de cada parte e as regras
  -- ficam na rx_central_prosp; o nível já foi conferido acima.
  IF p_acao IN ('prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
                'prosp_relatorio', 'prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar',
                'prosp_duplicar', 'prosp_regra_salvar', 'prosp_regra_ligar', 'prosp_anotar', 'prosp_custos_salvar',
                'prosp_relatorio_salvar', 'prosp_numero_situacao', 'prosp_lead_marcar', 'prosp_lead_assumir',
                'prosp_ligar', 'prosp_apagar_rascunho', 'prosp_numero_criar', 'prosp_numero_qr', 'prosp_numero_desconectar',
                'prosp_numero_webhook', 'prosp_numero_teto', 'prosp_campanha_nova', 'prosp_ligar_tudo',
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
      "link_painel_novo": 3, "chave_api_revogar": 3, "cobranca_teste_definir": 3,
      "cliente_excluir": 3, "cliente_excluir_lote": 3, "cliente_marcar_teste": 3,
      "cliente_congelar": 3, "cliente_congelar_renovar": 2, "cliente_descongelar": 3, "cliente_editar_cadastro": 2,
      "prosp_campanha_salvar": 1, "prosp_conjunto_salvar": 1, "prosp_anuncio_salvar": 1, "prosp_duplicar": 1, "prosp_regra_salvar": 1,
      "prosp_regra_ligar": 1, "prosp_anotar": 1, "prosp_custos_salvar": 1, "prosp_relatorio_salvar": 1, "prosp_numero_situacao": 1,
      "prosp_lead_marcar": 1, "prosp_lead_assumir": 1, "prosp_ligar": 2, "prosp_apagar_rascunho": 2,
      "prosp_numero_criar": 2, "prosp_numero_qr": 2, "prosp_numero_desconectar": 2, "prosp_numero_webhook": 2, "prosp_numero_teto": 2,
      "prosp_lead_nao_contatar": 2, "prosp_lead_devolver": 2, "prosp_exportar": 2,
      "prosp_encerrar": 3, "prosp_numero_apagar": 3,
      "prosp_publico_salvar": 1, "prosp_publico_renomear": 1, "prosp_publico_duplicar": 1, "prosp_publico_contato_marcar": 1,
      "prosp_publico_buscar": 2, "prosp_publico_contatos_lote": 2, "prosp_publico_arquivar": 2, "prosp_creditos_teto_salvar": 2,
      "prosp_simular": 1,
      "prosp_campanha_nova": 1, "prosp_ligar_tudo": 3,
      "dem_criar": 1, "dem_desativar": 1, "dem_reativar": 1, "dem_ver": 1, "dem_editar": 2, "dem_apagar": 3,
      "conversas_enviar": 2
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave",
      "prosp_ligar": "desligar/pausar = um toque (nível 1); ligar campanha = nível 3 (nome da campanha); ligar conjunto, anúncio ou número = nível 2",
      "prosp_salvar": "salvar uma camada ativa sobe para o nível 2; trocar o número de um conjunto = nível 3 (nome do conjunto)",
      "prosp_regra_ligar": "desligar uma regra sua = nível 2",
      "prosp_encerrar": "nível 3: o nome da campanha, do conjunto ou do anúncio",
      "prosp_ligar_tudo": "nível 3: o nome da campanha; liga a campanha, os conjuntos, as mensagens, os números e as chaves de busca, IA e disparo que faltarem (o disparo só com a Política v10 e o balanceamento; DEC-211)",
      "prosp_numero_apagar": "nível 3: o nome da instância (prospec-…)",
      "prosp_publico_salvar": "nível 2 quando um conjunto ativo usa o público",
      "prosp_publico_contato_marcar": "tirar = um toque; pôr de volta = nível 2 quando um conjunto ativo usa o público",
      "prosp_conjunto_publicos": "pôr um público num conjunto ativo = nível 3 (nome do conjunto)",
      "ligar_chave": "prosp_busca e prosp_ia: ligar = nível 2; prosp_disparo: ligar = nível 3 (\"Disparo de prospecção\") e só com a Política v10 e o balanceamento; desligar = um toque",
      "nivel_3_senha": "nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas (DEC-095)",
      "dem_apagar": "nível 3: o nome da clínica do link (apaga o link e todo o uso dele)",
      "conversas_enviar": "nível 2: as conversas, a agenda e os pacientes vão só para o e-mail do cadastro da clínica, também com ela congelada (DEC-131, DEC-206)",
      "ligar_chave_demo": "demo_links: ligar = nível 2 e só com a Política v17 publicada (chave demo_politica_v17, só por SQL, DEC-125); desligar = um toque",
      "cliente_excluir": "nível 3: o nome da clínica. Clínica de teste: apaga na hora. Clínica de verdade: a pedido dela (a_pedido, com o motivo e como ela pediu), apaga na hora e guarda só o mínimo; sem o pedido, encerra hoje (o WhatsApp desconecta na hora) e os dados saem em 15 dias (DEC-190, DEC-205)",
      "cliente_congelar": "nível 3: o nome da clínica; só contratada e no ar, sem cobrança vencida; motivo e combinado obrigatórios; 90 dias (DEC-206)",
      "cliente_congelar_renovar": "nível 2: mais 90 dias (DEC-206)",
      "cliente_descongelar": "nível 3: o nome da clínica; o próximo vencimento (depois de hoje, até 90 dias) e a assinatura nova pela fila (DEC-206)",
      "cliente_editar_cadastro": "nível 2; nível 3 (o nome da clínica) quando o e-mail de entrada do dono muda, com o aviso ao e-mail antigo e ao novo; a modalidade só na clínica de teste (DEC-206, no lugar do cliente_editar_login e do cliente_editar_modalidade da DEC-190)",
      "cliente_excluir_lote": "nível 3: digitar EXCLUIR e o número de clínicas; só clínicas de teste, até 50 (DEC-190)",
      "cliente_marcar_teste": "nível 3: o nome da clínica; só quem nunca pagou (DEC-190)"
    }'::jsonb);
$$;

CREATE OR REPLACE FUNCTION rx_central_ia_acoes() RETURNS text[] LANGUAGE sql STABLE AS $$
  SELECT ARRAY(SELECT k FROM jsonb_object_keys(rx_central_niveis()->'acoes') k
                WHERE k <> ALL (ARRAY['cliente_editar_empresa', 'chave_api_criar', 'chave_api_revogar', 'chave_api_limites',
                  'aviso_destino_definir', 'aviso_destino_desligar', 'cobranca_teste_definir', 'link_painel_reenviar', 'link_painel_novo',
                  'link_conectar_reenviar', 'prosp_exportar', 'prosp_simular', 'dem_ver',
                  -- sql/098 (DEC-211): a campanha em passos e o "Ligar a campanha" só pela tela
                  'prosp_campanha_nova', 'prosp_ligar_tudo',
                  -- sql/090 (DEC-193): as ações da DEC-190 rodam pela rx_central_clinicas, só pela tela
                  'cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste', 'cliente_editar_login', 'cliente_editar_modalidade',
                  -- sql/093 (DEC-205, DEC-206): as ações novas da rx_central_clinicas também só pela tela
                  'cliente_congelar', 'cliente_congelar_renovar', 'cliente_descongelar', 'cliente_editar_cadastro'])
                  AND k NOT LIKE 'prosp\_numero\_%'
                ORDER BY k) || ARRAY['ligar_chave'];
$$;

CREATE OR REPLACE FUNCTION rx_prosp_nome_nivel3(p_acao text, d jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN p_acao = 'ligar_chave_prosp_disparo' THEN 'Disparo de prospecção'
    WHEN p_acao IN ('prosp_numero_apagar') THEN (SELECT instancia FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END)
    WHEN p_acao = 'prosp_ligar_tudo' THEN rx_prosp_obj('campanha', d->>'campanha_id')->>'nome'   -- sql/098 (DEC-211)
    WHEN p_acao = 'prosp_conjunto_salvar' THEN rx_prosp_obj('conjunto', d->>'id')->>'nome'
    WHEN p_acao IN ('prosp_ligar', 'prosp_encerrar') AND d->>'tipo' = 'numero' THEN (SELECT instancia FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END)
    WHEN p_acao IN ('prosp_ligar', 'prosp_encerrar') THEN rx_prosp_obj(d->>'tipo', d->>'id')->>'nome'
  END;
$$;

CREATE OR REPLACE FUNCTION rx_central_prosp(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  TELAS CONSTANT text[] := ARRAY['prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead', 'prosp_relatorio',
                                 'prosp_publicos', 'prosp_publico'];   -- sql/036
  v_chave text; r jsonb; o jsonb; n prosp_numeros; v_id text; v_tipo text := COALESCE(d->>'tipo', ''); v_valor text := upper(COALESCE(d->>'valor', ''));
  v_ped bigint; v_txt text; v_num int; v_cont int; x jsonb; v_reg prosp_regras; t jsonb := rx_prosp_travas();
  v_pb text; v_cmp text; v_cj text; v_an text; v_fuso text; v_cfg jsonb; v_nums int[]; v_ligou text[] := '{}'; k central_config;   -- sql/098
BEGIN
  v_chave := CASE WHEN p_acao = ANY (TELAS) THEN 'tela_prospeccao'
                  WHEN p_acao LIKE 'prosp\_numero\_%' OR (p_acao = 'prosp_ligar' AND v_tipo = 'numero') THEN 'editar_numeros_prospeccao'
                  ELSE 'editar_prospeccao' END;
  IF rx_central_cfg('tela_prospeccao') <> 'SIM' THEN v_chave := 'tela_prospeccao'; END IF;
  IF rx_central_cfg(v_chave) <> 'SIM' THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('desligada', true, 'chave', v_chave, 'mensagem', 'Esta parte está desligada.'));
  END IF;
  IF p_acao = ANY (rx_prosp_acoes_motor()) THEN
    RETURN rx_central_prosp_motor(p_acao, d, p_sessao, p_ip, p_nav);
  END IF;
  -- sql/036: os públicos (DEC-088).
  IF p_acao LIKE 'prosp\_publico%' OR p_acao = 'prosp_creditos_teto_salvar' THEN
    RETURN rx_central_prosp_publicos(p_acao, d, p_sessao, p_ip, p_nav);
  END IF;
  IF v_tipo = 'publico' AND p_acao NOT IN ('prosp_objeto', 'prosp_historico') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.')); END IF;
  IF p_acao IN ('prosp_ligar', 'prosp_encerrar', 'prosp_apagar_rascunho', 'prosp_duplicar', 'prosp_objeto', 'prosp_historico')
     AND v_tipo NOT IN ('campanha', 'conjunto', 'anuncio', 'numero', 'publico') THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.'));
  END IF;
  IF v_tipo = 'numero' AND p_acao NOT IN ('prosp_ligar') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.')); END IF;

  -- ---------------------------------------------------------------- telas
  IF p_acao = 'prosp_inicio' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object(
      'campanhas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'situacao', c.situacao, 'versao', c.versao, 'atualizada_em', c.atualizada_em,
          'conjuntos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', j.id, 'nome', j.nome, 'situacao', j.situacao, 'versao', j.versao, 'pausa_motivo', j.pausa_motivo,
              'publicos', COALESCE(rx_prosp_config('conjunto', j.id)->'publicos', '[]'),   -- sql/036
              'numero', (SELECT jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'situacao', nn.situacao) FROM prosp_numeros nn WHERE nn.id = j.numero_id),
              'anuncios', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', a.id, 'nome', a.nome, 'situacao', a.situacao, 'versao', a.versao, 'pausa_motivo', a.pausa_motivo) ORDER BY a.id), '[]') FROM prosp_anuncios a WHERE a.conjunto_id = j.id))
            ORDER BY j.id), '[]') FROM prosp_conjuntos j WHERE j.campanha_id = c.id)) ORDER BY c.atualizada_em DESC), '[]') FROM prosp_campanhas c),
      'numeros', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'nome', nn.nome, 'situacao', nn.situacao, 'ligado', nn.ligado, 'teto_hoje', rx_prosp_teto_numero(nn)) ORDER BY nn.id), '[]') FROM prosp_numeros nn WHERE nn.situacao <> 'apagado'),
      'chaves', jsonb_build_object('prosp_busca', rx_central_cfg('prosp_busca'), 'prosp_ia', rx_central_cfg('prosp_ia'), 'prosp_disparo', rx_central_cfg('prosp_disparo'),
        'prosp_politica_v10', rx_central_cfg('prosp_politica_v10'), 'prosp_balanceamento', rx_central_cfg('prosp_balanceamento')),
      'nao_contatar', (SELECT count(*) FROM prosp_nao_contatar),
      'resultados', rx_prosp_resumo_inicio(), 'travas', t)));

  ELSIF p_acao = 'prosp_objeto' THEN
    IF COALESCE(d->>'id', '') = '' THEN
      RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('objeto', NULL, 'config', rx_prosp_padrao(v_tipo), 'versoes', '[]'::jsonb, 'travas', t)));
    END IF;
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('objeto', o, 'config', rx_prosp_config(v_tipo, d->>'id'), 'travas', t,
      'versoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('versao', versao, 'criada_em', criada_em, 'criada_por', criada_por, 'motivo', motivo) ORDER BY versao DESC), '[]')
                    FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id'))));

  ELSIF p_acao = 'prosp_historico' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    v_num := CASE WHEN COALESCE(d->>'versao', '') ~ '^\d{1,6}$' THEN (d->>'versao')::int ELSE (o->>'versao')::int END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('versao', v_num, 'mudancas', rx_prosp_diferenca(
      (SELECT config FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id' AND versao = v_num - 1),
      (SELECT config FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id' AND versao = v_num)))));

  ELSIF p_acao = 'prosp_numeros' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('travas', t,
      'numeros', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'nome', nn.nome, 'situacao', nn.situacao, 'desde', nn.situacao_desde,
          'ligado', nn.ligado, 'verificado_em', nn.verificado_em, 'aquecimento_inicio', nn.aquecimento_inicio, 'teto_dia', nn.teto_dia, 'teto_hoje', rx_prosp_teto_numero(nn),
          'token_aceito', nn.token_aceito, 'token_testado_em', nn.token_testado_em,
          'conjuntos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', j.id, 'nome', j.nome, 'situacao', j.situacao) ORDER BY j.id), '[]') FROM prosp_conjuntos j WHERE j.numero_id = nn.id AND j.situacao <> 'encerrado'),
          'ultimo_pedido', (SELECT jsonb_build_object('acao', p.acao, 'criado_em', p.criado_em, 'ok', p.ok, 'resumo', p.resumo) FROM prosp_numeros_pedidos p WHERE p.numero_id = nn.id ORDER BY p.id DESC LIMIT 1))
        ORDER BY nn.situacao = 'apagado', nn.id), '[]') FROM prosp_numeros nn))));

  ELSIF p_acao = 'prosp_regras' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('regras', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', g.id, 'fixa', g.fixa, 'ligada', g.ligada,
      'nivel', g.nivel, 'alvo_id', g.alvo_id, 'metrica', g.metrica, 'operador', g.operador, 'valor', g.valor, 'depois_de', g.depois_de, 'janela_dias', g.janela_dias, 'acao', g.acao,
      'disparos_30d', (SELECT count(*) FROM prosp_regras_disparos x WHERE x.regra_id = g.id AND x.criado_em > now() - interval '30 days')) ORDER BY g.fixa DESC, g.id), '[]') FROM prosp_regras g))));

  -- ---------------------------------------------------------------- campanhas, conjuntos e anúncios
  ELSIF p_acao IN ('prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar') THEN
    v_tipo := split_part(p_acao, '_', 2);
    r := rx_prosp_salvar(v_tipo, d, p_nav);
    IF NOT (r->>'ok')::boolean THEN RETURN rx_prosp_resp(false, r - 'ok'); END IF;
    PERFORM rx_central_registrar('prosp_salvar', jsonb_build_object('tipo', v_tipo, 'id', r->>'id', 'versao', (r->>'versao')::int,
      'campos', (SELECT COALESCE(jsonb_agg(m->>0), '[]') FROM jsonb_array_elements(r->'mudancas') m)), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', r->>'id', 'versao', (r->>'versao')::int, 'mudancas', r->'mudancas', 'mensagem', 'Salvo (versão ' || (r->>'versao') || ').'),
      '✏️ Prospecção: ' || (r->>'id') || ' salvo (versão ' || (r->>'versao') || ').');

  -- sql/098 (DEC-211): a campanha em 5 passos. Público, campanha, conjunto e mensagem nascem juntos, em rascunho, numa
  -- transação só: se uma parte não passa na conferência de sempre (rx_prosp_validar), nada fica gravado. O fuso é
  -- perguntado uma vez (o do público vale para a entrega do conjunto).
  ELSIF p_acao = 'prosp_campanha_nova' THEN
    v_txt := btrim(COALESCE(d->>'nome', ''));
    IF length(v_txt) NOT BETWEEN 3 AND 80 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nome da campanha: de 3 a 80 letras.')); END IF;
    BEGIN
      x := rx_prosp_salvar('publico', jsonb_build_object('nome', v_txt, 'config', COALESCE(d#>'{publico,config}', '{}')), p_nav);
      IF NOT (x->>'ok')::boolean THEN RAISE EXCEPTION 'Quem recebe: %', x->>'mensagem'; END IF;
      v_pb := x->>'id';
      v_fuso := COALESCE(rx_prosp_config('publico', v_pb)->>'fuso', 'America/Sao_Paulo');
      x := rx_prosp_salvar('campanha', jsonb_build_object('nome', v_txt, 'config', COALESCE(d#>'{campanha,config}', '{}')), p_nav);
      IF NOT (x->>'ok')::boolean THEN RAISE EXCEPTION 'Campanha: %', x->>'mensagem'; END IF;
      v_cmp := x->>'id';
      v_cfg := COALESCE(d#>'{conjunto,config}', '{}');
      v_cfg := v_cfg || jsonb_build_object('publicos', jsonb_build_array(v_pb), 'entrega', COALESCE(v_cfg->'entrega', '{}') || jsonb_build_object('fuso', v_fuso));
      x := rx_prosp_salvar('conjunto', jsonb_build_object('nome', v_txt, 'campanha_id', v_cmp, 'numero_id', COALESCE(d#>>'{conjunto,numero_id}', ''), 'config', v_cfg), p_nav);
      IF NOT (x->>'ok')::boolean THEN RAISE EXCEPTION 'Número e horário: %', x->>'mensagem'; END IF;
      v_cj := x->>'id';
      x := rx_prosp_salvar('anuncio', jsonb_build_object('nome', 'Mensagem 1', 'conjunto_id', v_cj, 'config', COALESCE(d#>'{anuncio,config}', '{}')), p_nav);
      IF NOT (x->>'ok')::boolean THEN RAISE EXCEPTION 'Mensagem: %', x->>'mensagem'; END IF;
      v_an := x->>'id';
    EXCEPTION WHEN raise_exception THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', SQLERRM));
    END;
    PERFORM rx_central_registrar('prosp_campanha_nova', jsonb_build_object('campanha', v_cmp, 'conjunto', v_cj, 'anuncio', v_an, 'publico', v_pb), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_cmp, 'campanha_id', v_cmp, 'conjunto_id', v_cj, 'anuncio_id', v_an, 'publico_id', v_pb,
      'mensagem', 'Campanha criada em rascunho. Confira e toque em "Ligar a campanha".'), '✏️ Prospecção: campanha ' || v_cmp || ' criada em rascunho.');

  -- sql/098 (DEC-211): "Ligar a campanha", numa confirmação só (nível 3, o nome da campanha e a senha recente, conferidos
  -- na rx_central). Liga a campanha, os conjuntos e as mensagens que não estão encerrados (a mensagem cortada por regra
  -- continua cortada), os números dos conjuntos e as chaves de busca, IA e disparo que faltarem. As travas são as mesmas
  -- do ligar_chave: o disparo só com a Política v10 e o balanceamento (só por SQL); cada número precisa estar conectado;
  -- cada conjunto precisa de público e número. O resto (janelas, tetos, aquecimento, "não contatar", SAIR, 60 dias e o
  -- sinal de vida do 52 e do 53) continua conferido em cada envio pela rx_prosp_lote, que não muda.
  ELSIF p_acao = 'prosp_ligar_tudo' THEN
    v_cmp := COALESCE(d->>'campanha_id', '');
    o := rx_prosp_obj('campanha', v_cmp);
    IF o IS NULL OR o->>'situacao' = 'encerrada' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Campanha não encontrada ou encerrada.')); END IF;
    IF NOT EXISTS (SELECT 1 FROM prosp_conjuntos j WHERE j.campanha_id = v_cmp AND j.situacao <> 'encerrado') THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A campanha não tem conjunto: crie a campanha pelos 5 passos.'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM prosp_anuncios a JOIN prosp_conjuntos j ON j.id = a.conjunto_id WHERE j.campanha_id = v_cmp AND j.situacao <> 'encerrado' AND a.situacao <> 'encerrado') THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A campanha não tem mensagem: escreva a primeira mensagem antes de ligar.'));
    END IF;
    FOR x IN SELECT to_jsonb(j) FROM prosp_conjuntos j WHERE j.campanha_id = v_cmp AND j.situacao <> 'encerrado' LOOP
      IF jsonb_array_length(COALESCE(rx_prosp_config('conjunto', x->>'id')->'publicos', '[]')) = 0 THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'O conjunto ' || (x->>'nome') || ' não tem público.'));
      END IF;
      SELECT * INTO n FROM prosp_numeros WHERE id = (x->>'numero_id')::int;
      IF n.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Escolha o número de WhatsApp que envia (conjunto ' || (x->>'nome') || ').')); END IF;
      IF n.situacao <> 'conectado' THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'O número ' || n.instancia || ' não está conectado: em Prospecção › Números, toque em "Mostrar o código" e leia com o celular do chip.'));
      END IF;
      v_nums := array_append(v_nums, n.id);
    END LOOP;
    IF rx_central_cfg('editar_numeros_prospeccao') <> 'SIM' THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('desligada', true, 'chave', 'editar_numeros_prospeccao', 'mensagem', 'Ligar o número está desligado (Ajustes da Central).'));
    END IF;
    IF rx_central_cfg('prosp_disparo') <> 'SIM' AND (rx_central_cfg('prosp_politica_v10') <> 'SIM' OR rx_central_cfg('prosp_balanceamento') <> 'SIM') THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'O disparo só liga depois da Política de Privacidade v10 publicada e do teste de balanceamento (DEC-072).'));
    END IF;
    IF o->>'situacao' <> 'ativa' THEN UPDATE prosp_campanhas SET situacao = 'ativa', atualizada_em = now() WHERE id = v_cmp; v_ligou := array_append(v_ligou, 'campanha'); END IF;
    WITH u AS (UPDATE prosp_conjuntos SET situacao = 'ativo', pausa_motivo = '', atualizado_em = now()
                WHERE campanha_id = v_cmp AND situacao IN ('rascunho', 'pausado') RETURNING 1) SELECT count(*) INTO v_cont FROM u;
    IF v_cont > 0 THEN v_ligou := array_append(v_ligou, v_cont || CASE WHEN v_cont = 1 THEN ' conjunto' ELSE ' conjuntos' END); END IF;
    WITH u AS (UPDATE prosp_anuncios SET situacao = 'ativo', pausa_motivo = '', atualizado_em = now()
                WHERE conjunto_id IN (SELECT id FROM prosp_conjuntos WHERE campanha_id = v_cmp AND situacao <> 'encerrado') AND situacao IN ('rascunho', 'pausado') RETURNING 1)
      SELECT count(*) INTO v_cont FROM u;
    IF v_cont > 0 THEN v_ligou := array_append(v_ligou, v_cont || CASE WHEN v_cont = 1 THEN ' mensagem' ELSE ' mensagens' END); END IF;
    WITH u AS (UPDATE prosp_numeros SET ligado = true WHERE id = ANY (v_nums) AND NOT ligado RETURNING instancia) SELECT string_agg(instancia, ', ') INTO v_txt FROM u;
    IF v_txt IS NOT NULL THEN v_ligou := array_append(v_ligou, 'número ' || v_txt); END IF;
    FOR k IN SELECT * FROM central_config WHERE chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND valor <> 'SIM' ORDER BY chave FOR UPDATE LOOP
      UPDATE central_config SET valor = 'SIM', atualizado_em = now() WHERE chave = k.chave;
      PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', 'SIM', 'por', 'prosp_ligar_tudo'), p_ip, p_nav, p_sessao);
      v_ligou := array_append(v_ligou, 'chave ' || k.chave);
    END LOOP;
    PERFORM rx_central_registrar('prosp_ligar_tudo', jsonb_build_object('campanha', v_cmp, 'ligou', to_jsonb(v_ligou)), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('ligou', to_jsonb(v_ligou), 'mensagem', CASE WHEN cardinality(v_ligou) = 0 THEN 'Já estava tudo ligado.'
      ELSE 'Ligado: ' || array_to_string(v_ligou, ', ') || '. As mensagens saem dentro das janelas e dos tetos.' END),
      '▶️ Prospecção: campanha ' || v_cmp || ' ligada (' || COALESCE(NULLIF(array_to_string(v_ligou, ', '), ''), 'nada mudou') || ').');

  ELSIF p_acao = 'prosp_duplicar' THEN
    v_id := rx_prosp_duplicar(v_tipo, d->>'id', NULL, p_nav);
    IF v_id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    PERFORM rx_central_registrar('prosp_duplicar', jsonb_build_object('tipo', v_tipo, 'de', d->>'id', 'para', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_id, 'mensagem', 'Cópia criada em rascunho: ' || v_id || '.'));

  ELSIF p_acao = 'prosp_ligar' THEN
    IF v_valor NOT IN ('SIM', 'NAO') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    IF v_tipo = 'numero' THEN
      SELECT * INTO n FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END FOR UPDATE;
      IF n.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Número não encontrado.')); END IF;
      IF v_valor = 'SIM' AND n.situacao <> 'conectado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Só dá para ligar um número conectado.')); END IF;
      UPDATE prosp_numeros SET ligado = (v_valor = 'SIM') WHERE id = n.id;
      PERFORM rx_central_registrar('prosp_ligar', jsonb_build_object('tipo', 'numero', 'id', n.instancia, 'antes', n.ligado, 'depois', v_valor = 'SIM'), p_ip, p_nav, p_sessao);
      RETURN rx_prosp_resp(true, jsonb_build_object('antes', CASE WHEN n.ligado THEN 'SIM' ELSE 'NAO' END, 'depois', v_valor),
        CASE WHEN v_valor = 'SIM' THEN '▶️' ELSE '⏸️' END || ' Prospecção: número ' || n.instancia || CASE WHEN v_valor = 'SIM' THEN ' ligado.' ELSE ' pausado.' END);
    END IF;
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    IF o->>'situacao' IN ('encerrada', 'encerrado') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Encerrado não volta: duplique para usar de novo.')); END IF;
    v_txt := CASE WHEN v_valor = 'NAO' THEN CASE WHEN o->>'situacao' IN ('ativa', 'ativo') THEN CASE v_tipo WHEN 'campanha' THEN 'pausada' ELSE 'pausado' END ELSE o->>'situacao' END
                  ELSE CASE v_tipo WHEN 'campanha' THEN 'ativa' ELSE 'ativo' END END;
    IF v_txt = o->>'situacao' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Já está ' || v_txt || '.')); END IF;
    IF v_tipo = 'conjunto' AND v_valor = 'SIM' AND rx_prosp_obj('campanha', o->>'pai')->>'situacao' = 'encerrada' THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A campanha está encerrada.'));
    END IF;
    -- sql/036: o conjunto só liga com pelo menos um público.
    IF v_tipo = 'conjunto' AND v_valor = 'SIM' AND jsonb_array_length(COALESCE(rx_prosp_config('conjunto', o->>'id')->'publicos', '[]')) = 0 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Escolha pelo menos um público para o conjunto antes de ligar.'));
    END IF;
    IF v_tipo = 'campanha' THEN UPDATE prosp_campanhas SET situacao = v_txt, atualizada_em = now() WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN UPDATE prosp_conjuntos SET situacao = v_txt, pausa_motivo = '', atualizado_em = now() WHERE id = o->>'id';
    ELSE UPDATE prosp_anuncios SET situacao = v_txt, pausa_motivo = '', atualizado_em = now() WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_ligar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id', 'antes', o->>'situacao', 'depois', v_txt), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', o->>'situacao', 'depois', v_txt),
      CASE WHEN v_valor = 'SIM' THEN '▶️' ELSE '⏸️' END || ' Prospecção: ' || (o->>'id') || ' ' || v_txt || '.');

  ELSIF p_acao = 'prosp_encerrar' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL OR o->>'situacao' IN ('encerrada', 'encerrado') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei (ou já está encerrado).')); END IF;
    IF v_tipo = 'campanha' THEN
      UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE conjunto_id IN (SELECT id FROM prosp_conjuntos WHERE campanha_id = o->>'id');
      UPDATE prosp_conjuntos SET situacao = 'encerrado', atualizado_em = now() WHERE campanha_id = o->>'id';
      UPDATE prosp_campanhas SET situacao = 'encerrada', atualizada_em = now() WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN
      UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE conjunto_id = o->>'id';
      UPDATE prosp_conjuntos SET situacao = 'encerrado', atualizado_em = now() WHERE id = o->>'id';
    ELSE UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_encerrar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id', 'antes', o->>'situacao'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', (o->>'id') || ' encerrado.'), '⏹️ Prospecção: ' || (o->>'id') || ' encerrado.');

  ELSIF p_acao = 'prosp_apagar_rascunho' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL OR o->>'situacao' <> 'rascunho' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Só dá para apagar rascunho.')); END IF;
    IF EXISTS (SELECT 1 FROM prosp_leads WHERE (v_tipo = 'campanha' AND campanha_id = o->>'id') OR (v_tipo = 'conjunto' AND conjunto_id = o->>'id') OR (v_tipo = 'anuncio' AND anuncio_id = o->>'id'))
       OR (v_tipo = 'campanha' AND EXISTS (SELECT 1 FROM prosp_conjuntos WHERE campanha_id = o->>'id' AND situacao <> 'rascunho'))
       OR (v_tipo = 'conjunto' AND EXISTS (SELECT 1 FROM prosp_anuncios WHERE conjunto_id = o->>'id' AND situacao <> 'rascunho')) THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tem algo ligado ou com leads dentro: encerre em vez de apagar.'));
    END IF;
    DELETE FROM prosp_versoes WHERE (tipo = v_tipo AND objeto_id = o->>'id')
       OR (v_tipo = 'campanha' AND tipo = 'conjunto' AND objeto_id IN (SELECT id FROM prosp_conjuntos WHERE campanha_id = o->>'id'))
       OR (v_tipo IN ('campanha', 'conjunto') AND tipo = 'anuncio' AND objeto_id IN (SELECT a.id FROM prosp_anuncios a JOIN prosp_conjuntos j ON j.id = a.conjunto_id
                                                                                      WHERE j.id = o->>'id' OR j.campanha_id = o->>'id'));
    IF v_tipo = 'campanha' THEN DELETE FROM prosp_campanhas WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN DELETE FROM prosp_conjuntos WHERE id = o->>'id';
    ELSE DELETE FROM prosp_anuncios WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_apagar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Rascunho apagado.'));

  -- ---------------------------------------------------------------- números de WhatsApp (pedidos ao 54)
  ELSIF p_acao = 'prosp_numero_criar' THEN
    v_txt := btrim(COALESCE(d->>'nome', ''));
    IF length(v_txt) NOT BETWEEN 3 AND 40 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nome: de 3 a 40 letras.')); END IF;
    IF (SELECT count(*) FROM prosp_numeros WHERE situacao <> 'apagado') >= 5 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'No máximo 5 números de prospecção ao mesmo tempo.'));
    END IF;
    LOOP
      v_id := 'prospec-' || lpad(nextval('prosp_seq_numero')::text, 2, '0');
      EXIT WHEN NOT EXISTS (SELECT 1 FROM prosp_numeros WHERE instancia = v_id)
            AND NOT EXISTS (SELECT 1 FROM cadastro WHERE lower(btrim(instancia_evolution)) = v_id);
    END LOOP;
    INSERT INTO prosp_numeros (instancia, nome) VALUES (v_id, v_txt) RETURNING id INTO v_num;
    v_ped := rx_prosp_pedir(v_num, 'criar', p_sessao);
    PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', 'criar', 'instancia', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('numero', jsonb_build_object('id', v_num, 'instancia', v_id), 'mensagem', 'Número ' || v_id || ' criado. Leia o código no celular.'),
      '📱 Central RXSync: número de prospecção ' || v_id || ' criado.') || jsonb_build_object('pedido_numero', v_ped);

  ELSIF p_acao IN ('prosp_numero_qr', 'prosp_numero_situacao', 'prosp_numero_desconectar', 'prosp_numero_apagar', 'prosp_numero_webhook', 'prosp_numero_teto') THEN
    SELECT * INTO n FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END;
    IF n.id IS NULL OR n.situacao = 'apagado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Número não encontrado (ou já apagado).')); END IF;
    IF p_acao = 'prosp_numero_teto' THEN
      IF COALESCE(d->>'teto', '') <> '' AND (d->>'teto' !~ '^\d{1,3}$' OR (d->>'teto')::int NOT BETWEEN 1 AND (t->>'teto_numero_dia')::int) THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Teto: de 1 a ' || (t->>'teto_numero_dia') || ' (vazio = só o aquecimento).'));
      END IF;
      UPDATE prosp_numeros SET teto_dia = NULLIF(d->>'teto', '')::int WHERE id = n.id;
      PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', 'teto', 'instancia', n.instancia, 'antes', n.teto_dia, 'depois', NULLIF(d->>'teto', '')), p_ip, p_nav, p_sessao);
      RETURN rx_prosp_resp(true, jsonb_build_object('antes', n.teto_dia, 'depois', NULLIF(d->>'teto', '')), '🎚️ Prospecção: teto do número ' || n.instancia || ' mudado.');
    END IF;
    v_txt := CASE p_acao WHEN 'prosp_numero_qr' THEN CASE WHEN n.situacao = 'novo' THEN 'criar' ELSE 'qr' END WHEN 'prosp_numero_situacao' THEN 'situacao'
             WHEN 'prosp_numero_desconectar' THEN 'desconectar' WHEN 'prosp_numero_apagar' THEN 'apagar' ELSE 'webhook' END;
    IF v_txt IN ('qr', 'desconectar', 'webhook') AND n.situacao = 'novo' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Este número ainda não foi criado na Evolution: toque em "Mostrar o código".')); END IF;
    BEGIN
      v_ped := rx_prosp_pedir(n.id, v_txt, p_sessao);
    EXCEPTION WHEN raise_exception THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', SQLERRM));
    END;
    IF v_txt = 'desconectar' THEN UPDATE prosp_numeros SET ligado = false WHERE id = n.id; END IF;
    IF v_txt <> 'situacao' THEN
      PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', v_txt, 'instancia', n.instancia), p_ip, p_nav, p_sessao);
    END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('numero', jsonb_build_object('id', n.id, 'instancia', n.instancia)),
      CASE v_txt WHEN 'desconectar' THEN '🔌 Central RXSync: número ' || n.instancia || ' desconectado.' WHEN 'apagar' THEN '🗑️ Central RXSync: número ' || n.instancia || ' apagado.'
                 WHEN 'webhook' THEN '🔗 Central RXSync: webhook do número ' || n.instancia || ' configurado de novo.' ELSE '' END) || jsonb_build_object('pedido_numero', v_ped);

  -- ---------------------------------------------------------------- regras, anotações, custos e relatórios
  ELSIF p_acao = 'prosp_regra_salvar' THEN
    IF COALESCE(d->>'id', '') <> '' THEN
      SELECT * INTO v_reg FROM prosp_regras WHERE id = CASE WHEN d->>'id' ~ '^\d{1,9}$' THEN (d->>'id')::int END;
      IF v_reg.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra não encontrada.')); END IF;
      IF v_reg.fixa THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra fixa de segurança: não muda.')); END IF;
    END IF;
    IF COALESCE(d->>'nivel', '') NOT IN ('anuncio', 'conjunto', 'campanha', 'numero')
       OR COALESCE(d->>'metrica', '') NOT IN ('pare', 'recusa', 'sem_entrega', 'falhas_seguidas', 'resposta', 'positiva', 'custo_resposta', 'custo_cadastro')
       OR COALESCE(d->>'operador', '') NOT IN ('>', '<') OR COALESCE(d->>'acao', '') NOT IN ('pausar', 'reduzir', 'avisar')
       OR rx_prosp_num(d->'valor') IS NULL OR rx_prosp_num(d->'valor') < 0
       OR COALESCE(d->>'depois_de', '0') !~ '^\d{1,6}$' OR COALESCE(d->>'janela_dias', '0') !~ '^\d{1,3}$' THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra incompleta: nível, métrica, passou de/abaixo de, valor, depois de N envios e ação (pausar, reduzir ou avisar).'));
    END IF;
    IF d->>'metrica' = 'pare' AND d->>'operador' = '>' AND rx_prosp_num(d->'valor') > (t->>'pare_regra_max')::numeric THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'O "pare" não pode ser configurado acima de ' || (t->>'pare_regra_max') || '% (trava).'));
    END IF;
    IF v_reg.id IS NULL THEN
      INSERT INTO prosp_regras (nivel, alvo_id, metrica, operador, valor, depois_de, janela_dias, acao)
      VALUES (d->>'nivel', left(COALESCE(d->>'alvo_id', ''), 20), d->>'metrica', d->>'operador', rx_prosp_num(d->'valor'), COALESCE(d->>'depois_de', '0')::int, COALESCE(d->>'janela_dias', '0')::int, d->>'acao')
      RETURNING * INTO v_reg;
    ELSE
      UPDATE prosp_regras SET nivel = d->>'nivel', alvo_id = left(COALESCE(d->>'alvo_id', ''), 20), metrica = d->>'metrica', operador = d->>'operador', valor = rx_prosp_num(d->'valor'),
        depois_de = COALESCE(d->>'depois_de', '0')::int, janela_dias = COALESCE(d->>'janela_dias', '0')::int, acao = d->>'acao', atualizada_em = now()
      WHERE id = v_reg.id RETURNING * INTO v_reg;
    END IF;
    PERFORM rx_central_registrar('prosp_regra', jsonb_build_object('id', v_reg.id, 'metrica', v_reg.metrica, 'valor', v_reg.valor, 'acao', v_reg.acao), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_reg.id, 'mensagem', 'Regra salva.'));

  ELSIF p_acao = 'prosp_regra_ligar' THEN
    SELECT * INTO v_reg FROM prosp_regras WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END;
    IF v_reg.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra não encontrada.')); END IF;
    IF v_reg.fixa THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra fixa de segurança: não desliga.')); END IF;
    IF v_valor NOT IN ('SIM', 'NAO') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    UPDATE prosp_regras SET ligada = (v_valor = 'SIM'), atualizada_em = now() WHERE id = v_reg.id;
    PERFORM rx_central_registrar('prosp_regra', jsonb_build_object('id', v_reg.id, 'antes', v_reg.ligada, 'depois', v_valor = 'SIM'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', CASE WHEN v_reg.ligada THEN 'SIM' ELSE 'NAO' END, 'depois', v_valor));

  ELSIF p_acao = 'prosp_anotar' THEN
    IF COALESCE(d->>'dia', '') !~ '^\d{4}-\d{2}-\d{2}$' OR length(btrim(COALESCE(d->>'texto', ''))) NOT BETWEEN 3 AND 500 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Anotação: dia (aaaa-mm-dd) e texto de 3 a 500 letras.'));
    END IF;
    INSERT INTO prosp_anotacoes (dia, texto, campanha_id) VALUES ((d->>'dia')::date, btrim(d->>'texto'), left(COALESCE(d->>'campanha_id', ''), 20));
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Anotado.'));

  ELSIF p_acao = 'prosp_custos_salvar' THEN
    IF jsonb_typeof(d->'itens') <> 'array' OR jsonb_array_length(d->'itens') = 0 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nada para salvar.')); END IF;
    FOR x IN SELECT value FROM jsonb_array_elements(d->'itens') LOOP
      IF COALESCE(x->>'tipo', '') NOT IN ('preco_credito_serpapi', 'preco_mil_tokens_entrada', 'preco_mil_tokens_saida', 'fixo_mensal')
         OR rx_prosp_num(x->'valor') IS NULL OR rx_prosp_num(x->'valor') < 0 OR rx_prosp_num(x->'valor') > 100000 THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Custo inválido (tipo ou valor).'));
      END IF;
      INSERT INTO prosp_custos (tipo, valor, descricao) VALUES (x->>'tipo', rx_prosp_num(x->'valor'), left(btrim(COALESCE(x->>'descricao', '')), 120))
      ON CONFLICT (tipo) DO UPDATE SET valor = EXCLUDED.valor, descricao = EXCLUDED.descricao, atualizado_em = now();
    END LOOP;
    PERFORM rx_central_registrar('prosp_custos', jsonb_build_object('itens', d->'itens'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Custos salvos.'));

  ELSIF p_acao = 'prosp_relatorio_salvar' THEN
    IF length(btrim(COALESCE(d->>'nome', ''))) NOT BETWEEN 3 AND 40 OR jsonb_typeof(d->'config') <> 'object' OR length((d->'config')::text) > 4000 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Relatório: nome de 3 a 40 letras e colunas válidas.'));
    END IF;
    INSERT INTO prosp_relatorios (nome, config) VALUES (btrim(d->>'nome'), d->'config')
    ON CONFLICT (nome) DO UPDATE SET config = EXCLUDED.config, atualizado_em = now();
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Colunas salvas.'));
  END IF;

  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;

