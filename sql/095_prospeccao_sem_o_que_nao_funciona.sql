-- sql/095: a prospecção sem o que não funciona (DEC-211, etapa E1 da prospecção mais simples).
-- O que é:
--   1) sai o "Aprovar": prosp_lead_aprovar e prosp_leads_aprovar_todos (desde o sql/036 nenhum lead nasce "para aprovar":
--      o lead nasce no envio, já "na fila"). Os leads que ainda estiverem "para aprovar" viram "descartado" (os contatos
--      deles já estão nos públicos desde a migração do sql/036), e a situação sai da regra de prosp_leads (o padrão da
--      coluna passa a "na_fila");
--   2) saem os créditos do mês da campanha e os créditos por busca (desde o sql/036 a busca é do público, e desde o
--      sql/085 "créditos por busca" não limita nada): rx_prosp_padrao e rx_prosp_validar, que também os tira das
--      configurações antigas ao salvar; a função rx_prosp_creditos_mes (ninguém chamava) sai;
--   3) sai o "Sugerir melhorias" (DEC-098): a ação prosp_sugerir, a chave prosp_politica_sugestoes (nunca ligada), a
--      tabela prosp_sugestoes_pedidos e as funções rx_prosp_sugestao_pegar e rx_prosp_sugestao_resultado (o caminho no
--      workflow 53 e os nós do 04 saem no mesmo PR). A classificação das conversas (53) continua;
--   4) sai a página Buscas: as ações prosp_buscas e prosp_buscar_agora (buscar fica no público, prosp_publico_buscar; as
--      buscas de cada público continuam no prosp_publico). O teto geral continua em Públicos;
--   5) sai a rx_prosp_migrar_publicos (a migração única do sql/036, que já rodou).
-- Quem usa: workflow 04 (Central, pela rx_central) e o assistente da Central (workflow 06, pelas listas das leituras e
--   das ações). Nada muda nos workflows 50, 51, 52 e 54 nem na segurança (SAIR, "não contatar", janelas, tetos, barreiras,
--   aquecimento, 60 dias entre campanhas).
-- Pode rodar de novo: sim (CREATE OR REPLACE, DROP ... IF EXISTS; o UPDATE e o DELETE não acham nada na segunda vez).
-- Funções copiadas (só as linhas tiradas e os trechos marcados "sql/095" mudam; um SQL futuro parte desta versão):
--   rx_central (do sql/063), rx_central_niveis e rx_central_ia_acoes (do sql/093), rx_central_leituras (do sql/060),
--   rx_central_ia_leituras (do sql/061), rx_prosp_acoes_motor (do sql/031), rx_central_prosp_motor (do sql/055),
--   rx_central_prosp (do sql/036), rx_central_prosp_conversas (do sql/043), rx_prosp_padrao e rx_prosp_validar (do sql/085).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) "Para aprovar" sai do banco

UPDATE prosp_leads SET situacao = 'descartado', motivo = 'para aprovar (fim do aprovar, DEC-211)' WHERE situacao = 'para_aprovar';
ALTER TABLE prosp_leads ALTER COLUMN situacao SET DEFAULT 'na_fila';
ALTER TABLE prosp_leads DROP CONSTRAINT IF EXISTS prosp_leads_situacao_check;
ALTER TABLE prosp_leads ADD CONSTRAINT prosp_leads_situacao_check
  CHECK (situacao IN ('na_fila', 'enviado', 'respondeu', 'positivo', 'com_voce', 'cadastrou', 'cliente', 'recusou', 'saiu', 'sem_whatsapp', 'falhou', 'descartado'));
COMMENT ON COLUMN prosp_leads.situacao IS 'na_fila, enviado, respondeu, positivo, com_voce, cadastrou, cliente, recusou, saiu, sem_whatsapp, falhou, descartado (sem "para_aprovar" desde o sql/095, DEC-211)';

-- ============================================================ 3) "Sugerir melhorias" sai

DELETE FROM central_config WHERE chave = 'prosp_politica_sugestoes';
DROP FUNCTION IF EXISTS rx_prosp_sugestao_pegar(bigint);
DROP FUNCTION IF EXISTS rx_prosp_sugestao_resultado(bigint, jsonb, text);
DROP TABLE IF EXISTS prosp_sugestoes_pedidos;

-- ============================================================ 2) e 5) funções sem uso

DROP FUNCTION IF EXISTS rx_prosp_creditos_mes(text);
DROP FUNCTION IF EXISTS rx_prosp_migrar_publicos();

-- ============================================================ funções copiadas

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
                'prosp_numero_webhook', 'prosp_numero_teto',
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
                  -- sql/090 (DEC-193): as ações da DEC-190 rodam pela rx_central_clinicas, só pela tela
                  'cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste', 'cliente_editar_login', 'cliente_editar_modalidade',
                  -- sql/093 (DEC-205, DEC-206): as ações novas da rx_central_clinicas também só pela tela
                  'cliente_congelar', 'cliente_congelar_renovar', 'cliente_descongelar', 'cliente_editar_cadastro'])
                  AND k NOT LIKE 'prosp\_numero\_%'
                ORDER BY k) || ARRAY['ligar_chave'];
$$;

CREATE OR REPLACE FUNCTION rx_central_leituras() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo',
    'registro', 'chaves_api', 'agregados', 'cliente_sensivel',
    'prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
    'prosp_relatorio', 'prosp_publicos', 'prosp_publico',   -- sql/036
    'prosp_prompt_ver', 'prosp_prompt_texto',   -- sql/041
    'prosp_conversas',   -- sql/043
    'dem_lista', 'dem_link', 'dem_visita',   -- sql/056
    'cliente_painel_historico'];   -- sql/060
$$;

CREATE OR REPLACE FUNCTION rx_central_ia_leituras() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'funil_completo', 'metricas',
    'prosp_inicio', 'prosp_objeto', 'prosp_leads', 'prosp_relatorio', 'prosp_regras', 'prosp_publicos', 'prosp_publico',
    'dem_lista'];
$$;

CREATE OR REPLACE FUNCTION rx_prosp_acoes_motor() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['prosp_leads', 'prosp_lead', 'prosp_relatorio',
               'prosp_lead_marcar', 'prosp_lead_nao_contatar', 'prosp_lead_assumir', 'prosp_lead_devolver', 'prosp_exportar'];
$$;

CREATE OR REPLACE FUNCTION rx_central_prosp_motor(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  l prosp_leads; o jsonb; v_pag int; v_txt text; v_k int := 0; v_pulei int := 0; cfg jsonb; t text; lg text; v_csv text; v_filtro text;
  v_cmp text := COALESCE(d->>'campanha_id', ''); v_cj text := COALESCE(d->>'conjunto_id', ''); v_an text := COALESCE(d->>'anuncio_id', '');
  v_sit text := COALESCE(d->>'situacao', ''); v_busca text := rx_texto_busca(COALESCE(d->>'busca', '')); v_pb text := COALESCE(d->>'publico_id', ''); r jsonb; v_pbs jsonb;
BEGIN
  IF p_acao = 'prosp_leads' THEN
    v_pag := CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN GREATEST(1, (d->>'pagina')::int) ELSE 1 END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('pagina', v_pag,
      'total', (SELECT count(*) FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb)
                  AND (v_sit = '' OR x.situacao = v_sit) AND (v_busca = '' OR position(v_busca IN rx_texto_busca(x.nome || ' ' || x.cidade || ' ' || x.bairro || ' ' || x.id)) > 0)),
      'por_situacao', (SELECT COALESCE(jsonb_object_agg(situacao, q), '{}') FROM (SELECT x.situacao, count(*) AS q FROM prosp_leads x
                        WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb) GROUP BY 1) s),
      'leads', (SELECT COALESCE(jsonb_agg(rx_prosp_lead_tela(x) ORDER BY x.ultimo_contato_em DESC NULLS LAST, x.pontos DESC, x.id), '[]') FROM (
                  SELECT * FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb)
                     AND (v_sit = '' OR x.situacao = v_sit) AND (v_busca = '' OR position(v_busca IN rx_texto_busca(x.nome || ' ' || x.cidade || ' ' || x.bairro || ' ' || x.id)) > 0)
                   ORDER BY x.ultimo_contato_em DESC NULLS LAST, x.pontos DESC, x.id LIMIT 50 OFFSET (v_pag - 1) * 50) x))));

  ELSIF p_acao = 'prosp_lead' THEN
    SELECT * INTO l FROM prosp_leads WHERE id = COALESCE(d->>'id', '');
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (pode ter saído no prazo de guarda).')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('lead', rx_prosp_lead_tela(l),
      'mensagens', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'direcao', m.direcao, 'autor', m.autor, 'texto', m.texto, 'tipo', m.tipo, 'situacao', m.situacao,
                      'erro', m.erro, 'criada_em', m.criada_em, 'entregue_em', m.entregue_em, 'lida_em', m.lida_em, 'prompt_id', m.prompt_id) ORDER BY m.id), '[]')
                    FROM prosp_mensagens m WHERE m.lead_id = l.id AND m.situacao <> 'interna'))));

  ELSIF p_acao = 'prosp_lead_marcar' THEN
    IF v_sit NOT IN ('positivo', 'recusou', 'cadastrou', 'com_voce') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Situação: positivo, recusou, cadastrou ou com você.')); END IF;
    UPDATE prosp_leads SET situacao = v_sit, ia_pendente_desde = NULL,
      positiva_em = CASE WHEN v_sit IN ('positivo', 'cadastrou') THEN COALESCE(positiva_em, rx_prosp_agora()) ELSE positiva_em END,
      recusou_em = CASE WHEN v_sit = 'recusou' THEN COALESCE(recusou_em, rx_prosp_agora()) ELSE recusou_em END,
      cadastrou_em = CASE WHEN v_sit = 'cadastrou' THEN COALESCE(cadastrou_em, rx_prosp_agora()) ELSE cadastrou_em END,
      proximo_envio_em = CASE WHEN v_sit IN ('recusou', 'cadastrou', 'com_voce') THEN NULL ELSE proximo_envio_em END
    WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu', 'cliente') RETURNING * INTO l;
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (ou já saiu ou é cliente).')); END IF;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'marcar', 'id', l.id, 'depois', v_sit), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('situacao', l.situacao));

  ELSIF p_acao = 'prosp_lead_nao_contatar' THEN
    SELECT * INTO l FROM prosp_leads WHERE id = COALESCE(d->>'id', '');
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado.')); END IF;
    l := rx_prosp_sair(l.id, 'marcado_na_central');
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'nao_contatar', 'id', l.id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Não contatar, para sempre e em todas as campanhas.'), '🚫 Prospecção: lead ' || l.id || ' marcado para não contatar.');

  ELSIF p_acao IN ('prosp_lead_assumir', 'prosp_lead_devolver') THEN
    IF p_acao = 'prosp_lead_assumir' THEN
      UPDATE prosp_leads SET assumido_em = rx_prosp_agora(), ia_pendente_desde = NULL, proximo_envio_em = NULL,
        situacao = CASE WHEN situacao IN ('enviado', 'respondeu', 'positivo') THEN 'com_voce' ELSE situacao END
      WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu') RETURNING * INTO l;
    ELSE
      UPDATE prosp_leads SET assumido_em = NULL,
        situacao = CASE WHEN situacao = 'com_voce' THEN CASE WHEN positiva_em IS NOT NULL THEN 'positivo' WHEN respondeu_em IS NOT NULL THEN 'respondeu' ELSE 'enviado' END ELSE situacao END
      WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu') RETURNING * INTO l;
    END IF;
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (ou já saiu).')); END IF;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', CASE WHEN p_acao = 'prosp_lead_assumir' THEN 'assumir' ELSE 'devolver' END, 'id', l.id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('situacao', l.situacao, 'mensagem', CASE WHEN p_acao = 'prosp_lead_assumir'
      THEN 'A conversa é sua: a IA e os follow-ups pararam. Responda pelo celular do número.' ELSE 'A IA volta a responder na próxima mensagem do contato.' END));

  ELSIF p_acao = 'prosp_exportar' THEN
    v_filtro := CASE WHEN v_cj <> '' THEN v_cj WHEN v_cmp <> '' THEN v_cmp ELSE 'todos' END;
    SELECT 'codigo;nome;cidade;bairro;nicho;nota;avaliacoes;categoria;pontos;situacao;campanha;conjunto;anuncio;enviada;respondeu;positiva;cadastrou;pagou' || E'\n'
           || COALESCE(string_agg(array_to_string(ARRAY[ rx_prosp_csv(x.id), rx_prosp_csv(x.nome), rx_prosp_csv(x.cidade), rx_prosp_csv(x.bairro), rx_prosp_csv(x.nicho),
                rx_prosp_csv(replace(x.nota::text, '.', ',')), COALESCE(x.avaliacoes::text, ''), rx_prosp_csv(x.categoria), x.pontos::text, x.situacao, x.campanha_id, x.conjunto_id, COALESCE(x.anuncio_id, ''),
                COALESCE(to_char(x.enviada_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''), COALESCE(to_char(x.respondeu_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''),
                COALESCE(to_char(x.positiva_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''), COALESCE(to_char(x.cadastrou_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''),
                COALESCE(to_char(x.pagou_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), '')]::text[], ';', ''), E'\n' ORDER BY x.id), '')
      INTO v_csv FROM (SELECT * FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_sit = '' OR x.situacao = v_sit)
                        ORDER BY x.id LIMIT 5000) x;
    PERFORM rx_central_registrar('prosp_exportar', jsonb_build_object('filtro', v_filtro, 'situacao', v_sit), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('arquivo', 'leads-' || v_filtro || '.csv', 'csv', v_csv));

  ELSIF p_acao = 'prosp_relatorio' THEN
    o := rx_prosp_relatorio(d);
    IF o ? 'erro' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', o->>'erro')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', o));
  END IF;
  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;

CREATE OR REPLACE FUNCTION rx_central_prosp(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  TELAS CONSTANT text[] := ARRAY['prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead', 'prosp_relatorio',
                                 'prosp_publicos', 'prosp_publico'];   -- sql/036
  v_chave text; r jsonb; o jsonb; n prosp_numeros; v_id text; v_tipo text := COALESCE(d->>'tipo', ''); v_valor text := upper(COALESCE(d->>'valor', ''));
  v_ped bigint; v_txt text; v_num int; v_cont int; x jsonb; v_reg prosp_regras; t jsonb := rx_prosp_travas();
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

CREATE OR REPLACE FUNCTION rx_central_prosp_conversas(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_pag int := CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN (d->>'pagina')::int ELSE 0 END; v_lista jsonb; v_total int;
BEGIN
  IF rx_central_cfg('tela_prospeccao') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_prospeccao', 'mensagem', 'A prospecção está desligada na Central.'));
  END IF;

  IF p_acao = 'prosp_conversas' THEN
    SELECT count(*) INTO v_total FROM rx_prosp_conversas_filtro(d);
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'lead_id', x.id, 'nome', x.nome, 'nicho', x.nicho, 'cidade', x.cidade, 'campanha_id', x.campanha_id, 'conjunto_id', x.conjunto_id,
        'anuncio_id', COALESCE(x.anuncio_id, ''), 'situacao', x.situacao, 'resultado', rx_prosp_resultado(x), 'ultimo_contato_em', x.ultimo_contato_em,
        'ia_mensagens', x.ia_mensagens, 'passou_para_voce', x.assumido_em IS NOT NULL,
        'mensagens', (SELECT COALESCE(jsonb_agg(jsonb_build_object('direcao', m.direcao, 'autor', m.autor, 'texto', m.texto, 'quando', m.criada_em,
                                                                    'prompt_id', m.prompt_id) ORDER BY m.id), '[]')
                        FROM prosp_mensagens m WHERE m.lead_id = x.id AND m.texto IS NOT NULL AND m.situacao <> 'interna'))
        ORDER BY x.ultimo_contato_em DESC), '[]') INTO v_lista
      FROM (SELECT * FROM rx_prosp_conversas_filtro(d) OFFSET v_pag * 20 LIMIT 20) x;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'total', v_total, 'pagina', v_pag, 'conversas', v_lista,
      'versoes_prompt', (SELECT COALESCE(jsonb_agg(jsonb_build_object('prompt_id', p.prompt_id, 'desde', p.desde, 'respostas', p.n) ORDER BY p.desde DESC), '[]')
                           FROM (SELECT m.prompt_id, min(m.criada_em) AS desde, count(*) AS n FROM prosp_mensagens m
                                  WHERE m.prompt_id IS NOT NULL AND (COALESCE(d->>'campanha_id', '') = '' OR m.campanha_id = d->>'campanha_id')
                                  GROUP BY m.prompt_id) p)));
  END IF;

  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação desconhecida.'));
END $$;

CREATE OR REPLACE FUNCTION rx_prosp_padrao(p_tipo text) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_tipo
  WHEN 'campanha' THEN jsonb_build_object(
    'marca', '', 'produto', '', 'objetivo', 'positiva', 'link_agenda', '', 'orcamento_msgs_dia', 40,
    'inicio', '', 'fim', '', 'limite_total', 2000, 'atribuicao_dias', 30,
    'ia', jsonb_build_object('ligada', true, 'tom', 'próximo, curto, sem pressão', 'objetivo_texto', 'levar ao teste grátis pelo link',
      'objecoes', '[]'::jsonb, 'nunca_dizer', '[]'::jsonb, 'passar_para_voce', 'quando pedir uma pessoa, orçamento personalizado ou contrato',
      'tamanho_max', 350, 'regras_escrita', jsonb_build_array('sem travessão', 'sem lista', 'no máximo um emoji', 'no máximo três linhas'),
      'max_mensagens', 8, 'hora_inicio', 8, 'hora_fim', 20, 'palavras_saida', '[]'::jsonb,
      'avisar', jsonb_build_object('fechou', true, 'interessado', true, 'pediu_voce', true, 'recusou', false, 'saiu', true)))
  WHEN 'conjunto' THEN jsonb_build_object(
    'publicos', '[]'::jsonb,   -- sql/036: os públicos que o conjunto usa (PB-…), do mesmo fuso da entrega
    'exclusoes', jsonb_build_object('outra_campanha_dias', 90),
    'entrega', jsonb_build_object('dias', jsonb_build_array('seg', 'ter', 'qua', 'qui', 'sex'), 'janelas', jsonb_build_array(jsonb_build_array('09:00', '11:30'), jsonb_build_array('14:00', '17:30')),
      'fuso', 'America/Sao_Paulo', 'lote', 1, 'pausa_min_s', 180, 'pausa_max_s', 540, 'teto_dia', 20, 'ordem', 'pontuacao',
      'tentativas', 2, 'intervalo_tentativa_dias', 1),
    'frequencia', jsonb_build_object('max_mensagens', 3, 'intervalo_dias_uteis', 2),
    'aprendizado_min', 100)
  WHEN 'publico' THEN jsonb_build_object(   -- sql/036
    'busca', jsonb_build_object('termos', '[]'::jsonb, 'lugares', '[]'::jsonb, 'coordenadas', '', 'zoom', 14, 'idioma', 'pt-br', 'pais', 'br',
      'paginas', 3, 'nota_min', 4.0, 'nota_max', 5.0, 'sem_nota', 'descartar', 'avaliacoes_min', 10, 'categorias_aceitas', '[]'::jsonb,
      'categorias_excluidas', '[]'::jsonb, 'palavras_excluem', jsonb_build_array('hospital', 'rede', 'franquia', 'UBS', 'SUS', 'prefeitura', 'laboratório'),
      'tem_site', 'tanto_faz', 'so_celular', true, 'aceitar_wame', true, 'so_aberto', true,
      'repetir', jsonb_build_object('tipo', 'uma_vez', 'dia_semana', 'seg', 'hora', 8), 'nao_repetir_dias', 7,
      'telefone_fixo', 'descartar'),   -- sql/085 (DEC-189): descartar ou conferir no WhatsApp (o 51, antes de mandar)
    'qualificacao', jsonb_build_object('pesos', jsonb_build_object('nota', 40, 'avaliacoes', 25, 'categoria', 20, 'site', 10, 'origem', 5),
      'pontos_min', 50, 'revisar_numero', 'whatsapp'),
    'exclusoes', jsonb_build_object('redes_palavras', '[]'::jsonb, 'rede_min_enderecos', 3, 'concorrentes', '[]'::jsonb),
    'fuso', 'America/Sao_Paulo', 'creditos_mes', 120, 'novos_entram', 'selecionados')
  WHEN 'anuncio' THEN jsonb_build_object(
    'abordagem', '', 'tamanho_max', 400, 'followups', '[]'::jsonb,
    'texto_saida', 'Se não quiser receber mensagens, responda SAIR.',
    'texto_confirmacao', 'Pronto, não vou mais escrever para este número. Obrigada pela atenção!',
    'palavras_proibidas', '[]'::jsonb, 'prompt_proprio', '')
  END;
$$;

CREATE OR REPLACE FUNCTION rx_prosp_validar(p_tipo text, p_cfg jsonb, p_campanha jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  t jsonb := rx_prosp_travas(); c jsonb; e text[] := '{}'; v numeric; v2 numeric; j jsonb; i int; s text; ia jsonb;
  b jsonb; q jsonb; en jsonb; fq jsonb; ex jsonb; f jsonb; marca text; pb prosp_publicos; v_pbs jsonb;
BEGIN
  IF p_tipo NOT IN ('campanha', 'conjunto', 'anuncio', 'publico') THEN RETURN jsonb_build_object('erros', jsonb_build_array('tipo inválido'), 'config', '{}'::jsonb); END IF;
  c := rx_prosp_juntar(rx_prosp_padrao(p_tipo), CASE WHEN jsonb_typeof(p_cfg) = 'object' THEN p_cfg ELSE '{}'::jsonb END);

  IF p_tipo = 'campanha' THEN
    marca := btrim(COALESCE(c->>'marca', ''));
    IF length(marca) NOT BETWEEN 1 AND 40 THEN e := array_append(e, 'Marca: de 1 a 40 letras.'); END IF;
    IF length(btrim(COALESCE(c->>'produto', ''))) NOT BETWEEN 20 AND 1500 THEN e := array_append(e, 'Produto: de 20 a 1.500 letras (é o que a IA conta).'); END IF;
    IF COALESCE(c->>'objetivo', '') NOT IN ('resposta', 'positiva', 'cadastro', 'pagamento') THEN e := array_append(e, 'Objetivo: resposta, positiva, cadastro ou pagamento.'); END IF;
    IF COALESCE(c->>'link_agenda', '') <> '' AND c->>'link_agenda' !~ '^https://[^[:space:]]{4,300}$' THEN e := array_append(e, 'Link da agenda: começa com https://.'); END IF;
    v := rx_prosp_num(c->'orcamento_msgs_dia'); IF v IS NULL OR v NOT BETWEEN 1 AND 400 THEN e := array_append(e, 'Mensagens por dia: de 1 a 400 (o teto de cada número vale por cima).'); END IF;
    v := rx_prosp_num(c->'limite_total'); IF v IS NULL OR v NOT BETWEEN 0 AND 100000 THEN e := array_append(e, 'Limite total de mensagens: de 0 a 100.000.'); END IF;
    v := rx_prosp_num(c->'atribuicao_dias'); IF v IS NULL OR v NOT BETWEEN 1 AND 90 THEN e := array_append(e, 'Janela de atribuição: de 1 a 90 dias.'); END IF;
    IF COALESCE(c->>'inicio', '') <> '' AND c->>'inicio' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Início: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'fim', '') <> '' AND c->>'fim' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Fim: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'inicio', '') ~ '^\d{4}-\d{2}-\d{2}$' AND COALESCE(c->>'fim', '') ~ '^\d{4}-\d{2}-\d{2}$' AND (c->>'fim')::date < (c->>'inicio')::date THEN e := array_append(e, 'O fim vem antes do início.'); END IF;
    ia := c->'ia';
    v := rx_prosp_num(ia->'tamanho_max'); IF v IS NULL OR v < 50 OR v > (t->>'resposta_max')::int THEN e := array_append(e, ('IA: tamanho máximo de 50 a ' || (t->>'resposta_max') || ' letras.')); END IF;
    v := rx_prosp_num(ia->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'ia_mensagens_max')::int THEN e := array_append(e, ('IA: de 1 a ' || (t->>'ia_mensagens_max') || ' mensagens antes de passar para você.')); END IF;
    v := rx_prosp_num(ia->'hora_inicio'); v2 := rx_prosp_num(ia->'hora_fim');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'ia_hora_inicio_min')::int OR v2 > (t->>'ia_hora_fim_max')::int OR v >= v2 THEN
      e := array_append(e, ('IA: horário entre ' || (t->>'ia_hora_inicio_min') || 'h e ' || (t->>'ia_hora_fim_max') || 'h (nunca de madrugada).'));
    END IF;
    -- sql/041 (DEC-096): o texto inteiro do prompt da campanha (vazio = o texto montado pelos campos).
    s := rx_prosp_prompt_conferir('Texto do prompt da campanha', ia->>'prompt_texto');
    IF s <> '' THEN e := array_append(e, s); END IF;
    ia := ia || jsonb_build_object('prompt_texto', COALESCE(ia->>'prompt_texto', ''),
      'palavras_saida', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'palavras_saida_fixas') || rx_prosp_lista(ia->'palavras_saida', 40, 40)) w),
      'nunca_dizer', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'nunca_dizer_fixo') || rx_prosp_lista(ia->'nunca_dizer', 30, 200)) w),
      'objecoes', rx_prosp_lista(ia->'objecoes', 15, 400), 'regras_escrita', rx_prosp_lista(ia->'regras_escrita', 20, 200),
      'ligada', COALESCE((ia->>'ligada')::boolean, true));
    c := c || jsonb_build_object('ia', ia, 'marca', marca, 'produto', left(btrim(COALESCE(c->>'produto', '')), 1500));

  ELSIF p_tipo = 'publico' THEN   -- sql/036: a busca, os filtros e a qualificação que ficavam no conjunto
    b := c->'busca';
    b := b || jsonb_build_object('termos', rx_prosp_lista(b->'termos', 10, 60), 'lugares', rx_prosp_lista(b->'lugares', 20, 80),
      'categorias_aceitas', rx_prosp_lista(b->'categorias_aceitas', 30, 80), 'categorias_excluidas', rx_prosp_lista(b->'categorias_excluidas', 30, 80),
      'palavras_excluem', rx_prosp_lista(b->'palavras_excluem', 50, 60));
    IF jsonb_array_length(b->'termos') = 0 THEN e := array_append(e, 'Busca: pelo menos um termo.'); END IF;
    IF jsonb_array_length(b->'lugares') = 0 AND COALESCE(b->>'coordenadas', '') = '' THEN e := array_append(e, 'Busca: pelo menos uma cidade ou bairro (ou coordenadas).'); END IF;
    IF COALESCE(b->>'coordenadas', '') <> '' AND b->>'coordenadas' !~ '^-?\d{1,2}\.\d+,-?\d{1,3}\.\d+$' THEN e := array_append(e, 'Busca: coordenadas no formato -25.43,-49.27.'); END IF;
    v := rx_prosp_num(b->'zoom'); IF v IS NULL OR v NOT BETWEEN 10 AND 18 THEN e := array_append(e, 'Busca: zoom de 10 (cidade) a 18 (quarteirão).'); END IF;
    v := rx_prosp_num(b->'paginas'); IF v IS NULL OR v < 1 OR v > (t->>'paginas_max')::int THEN e := array_append(e, ('Busca: de 1 a ' || (t->>'paginas_max') || ' páginas.')); END IF;
    v := rx_prosp_num(b->'nota_min'); v2 := rx_prosp_num(b->'nota_max');
    IF v IS NULL OR v2 IS NULL OR v < 0 OR v2 > 5 OR v > v2 THEN e := array_append(e, 'Busca: nota mínima e máxima entre 0 e 5.'); END IF;
    IF COALESCE(b->>'sem_nota', '') NOT IN ('aceitar', 'descartar') THEN e := array_append(e, 'Busca: sem nota = aceitar ou descartar.'); END IF;
    v := rx_prosp_num(b->'avaliacoes_min'); IF v IS NULL OR v < 0 OR v > 10000 THEN e := array_append(e, 'Busca: avaliações mínimas de 0 a 10.000.'); END IF;
    IF COALESCE(b->>'tem_site', '') NOT IN ('sim', 'nao', 'tanto_faz') THEN e := array_append(e, 'Busca: tem site = sim, não ou tanto faz.'); END IF;
    -- sql/085 (DEC-189): o telefone fixo descartado (como sempre) ou conferido no WhatsApp pelo 51, devagar e com limite.
    IF COALESCE(b->>'telefone_fixo', '') NOT IN ('descartar', 'conferir') THEN e := array_append(e, 'Busca: telefone fixo = descartar ou conferir no WhatsApp.'); END IF;
    IF COALESCE(b #>> '{repetir,tipo}', '') NOT IN ('uma_vez', 'semanal') THEN e := array_append(e, 'Busca: repetir = uma vez ou toda semana.'); END IF;
    v := rx_prosp_num(b->'nao_repetir_dias'); IF v IS NULL OR v < 7 THEN e := array_append(e, 'Busca: não repetir o mesmo termo e lugar antes de 7 dias.'); END IF;
    q := c->'qualificacao';
    SELECT sum(rx_prosp_num(value)) INTO v FROM jsonb_each(q->'pesos');
    IF v IS DISTINCT FROM 100 THEN e := array_append(e, 'Qualificação: os pesos da pontuação somam 100.'); END IF;
    v := rx_prosp_num(q->'pontos_min'); IF v IS NULL OR v NOT BETWEEN 0 AND 100 THEN e := array_append(e, 'Qualificação: pontuação mínima de 0 a 100.'); END IF;
    IF COALESCE(q->>'revisar_numero', '') NOT IN ('whatsapp', 'manual', 'descartar') THEN e := array_append(e, 'Qualificação: número "revisar" = conferir no WhatsApp, deixar tirado ou descartar.'); END IF;
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'rede_min_enderecos'); IF v IS NULL OR v NOT BETWEEN 2 AND 50 THEN e := array_append(e, 'Exclusões: rede = o mesmo nome em 2 a 50 endereços.'); END IF;
    ex := ex || jsonb_build_object('redes_palavras', rx_prosp_lista(ex->'redes_palavras', 50, 60), 'concorrentes', rx_prosp_lista(ex->'concorrentes', 100, 120));
    IF NOT (COALESCE(c->>'fuso', '') = ANY (rx_prosp_fusos())) THEN e := array_append(e, 'Fuso do Brasil (o público só junta cidades de um fuso).'); END IF;
    v := rx_prosp_num(c->'creditos_mes'); IF v IS NULL OR v NOT BETWEEN 0 AND 5000 THEN e := array_append(e, 'Créditos do SerpAPI no mês (este público): de 0 a 5.000.'); END IF;
    IF COALESCE(c->>'novos_entram', '') NOT IN ('selecionados', 'tirados') THEN e := array_append(e, 'Contatos novos entram selecionados ou tirados.'); END IF;
    c := c || jsonb_build_object('busca', b, 'exclusoes', ex);

  ELSIF p_tipo = 'conjunto' THEN
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'outra_campanha_dias'); IF v IS NULL OR v < (t->>'outra_campanha_dias_min')::int THEN e := array_append(e, ('Exclusões: abordado por outra campanha há pelo menos ' || (t->>'outra_campanha_dias_min') || ' dias.')); END IF;
    en := c->'entrega';
    IF jsonb_typeof(en->'dias') <> 'array' OR jsonb_array_length(en->'dias') = 0
       OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(en->'dias') d WHERE NOT (t->'dias') ? d) THEN
      e := array_append(e, 'Entrega: só dias úteis (seg a sex).');
    END IF;
    IF jsonb_typeof(en->'janelas') <> 'array' OR jsonb_array_length(en->'janelas') = 0 THEN e := array_append(e, 'Entrega: pelo menos uma janela de horário.');
    ELSE
      FOR j IN SELECT value FROM jsonb_array_elements(en->'janelas') LOOP
        IF jsonb_typeof(j) <> 'array' OR (j->>0) !~ '^\d{2}:\d{2}$' OR (j->>1) !~ '^\d{2}:\d{2}$' OR (j->>0) >= (j->>1)
           OR (j->>0) < lpad((t->>'janela_inicio'), 2, '0') || ':00' OR (j->>1) > lpad((t->>'janela_fim'), 2, '0') || ':00' THEN
          e := array_append(e, ('Entrega: janelas dentro de ' || (t->>'janela_inicio') || 'h–' || (t->>'janela_fim') || 'h, no formato 09:00–11:30.')); EXIT;
        END IF;
      END LOOP;
    END IF;
    IF NOT (COALESCE(en->>'fuso', '') = ANY (rx_prosp_fusos())) THEN e := array_append(e, 'Entrega: fuso do Brasil.'); END IF;
    v := rx_prosp_num(en->'lote'); IF v IS NULL OR v < 1 OR v > (t->>'lote_max')::int THEN e := array_append(e, ('Entrega: lote de 1 a ' || (t->>'lote_max') || '.')); END IF;
    v := rx_prosp_num(en->'pausa_min_s'); v2 := rx_prosp_num(en->'pausa_max_s');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'pausa_min_s')::int OR v2 < v OR v2 > 3600 THEN e := array_append(e, ('Entrega: pausa sorteada de ' || (t->>'pausa_min_s') || ' s a 1 hora.')); END IF;
    v := rx_prosp_num(en->'teto_dia'); IF v IS NULL OR v < 1 OR v > (t->>'teto_numero_dia')::int THEN e := array_append(e, ('Entrega: teto do conjunto de 1 a ' || (t->>'teto_numero_dia') || ' (o do número vale por cima).')); END IF;
    IF COALESCE(en->>'ordem', '') NOT IN ('pontuacao', 'sorteio') THEN e := array_append(e, 'Entrega: ordem = pontuação ou sorteio.'); END IF;
    v := rx_prosp_num(en->'tentativas'); IF v IS NULL OR v < 0 OR v > (t->>'tentativas_max')::int THEN e := array_append(e, ('Entrega: de 0 a ' || (t->>'tentativas_max') || ' tentativas.')); END IF;
    fq := c->'frequencia';
    v := rx_prosp_num(fq->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'frequencia_max')::int THEN e := array_append(e, ('Frequência: de 1 a ' || (t->>'frequencia_max') || ' mensagens por lead.')); END IF;
    v := rx_prosp_num(fq->'intervalo_dias_uteis'); IF v IS NULL OR v < (t->>'intervalo_lead_dias_uteis')::int THEN e := array_append(e, ('Frequência: pelo menos ' || (t->>'intervalo_lead_dias_uteis') || ' dias úteis entre mensagens ao mesmo lead.')); END IF;
    v := rx_prosp_num(c->'aprendizado_min'); IF v IS NULL OR v NOT BETWEEN 30 AND 2000 THEN e := array_append(e, 'Fase de aprendizado: de 30 a 2.000 envios por anúncio.'); END IF;
    -- sql/036: os públicos (até 10), cada um existente, ativo e do fuso da entrega (DEC-088, opção A do fuso).
    v_pbs := (SELECT COALESCE(jsonb_agg(DISTINCT x), '[]') FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(c->'publicos') = 'array' THEN c->'publicos' ELSE '[]' END) x WHERE btrim(x) <> '');
    IF jsonb_array_length(v_pbs) > 10 THEN e := array_append(e, 'Públicos: no máximo 10 por conjunto.'); END IF;
    FOR s IN SELECT jsonb_array_elements_text(v_pbs) LOOP
      SELECT * INTO pb FROM prosp_publicos WHERE id = s;
      IF pb.id IS NULL THEN e := array_append(e, ('Público ' || s || ' não existe.')); CONTINUE; END IF;
      IF pb.situacao <> 'ativo' THEN e := array_append(e, ('O público ' || s || ' está arquivado.')); END IF;
      IF rx_prosp_fuso_grupo(rx_prosp_config('publico', s)->>'fuso') <> rx_prosp_fuso_grupo(en->>'fuso') THEN
        e := array_append(e, ('O público ' || s || ' é de outro fuso: o conjunto só usa públicos do fuso da entrega.'));
      END IF;
    END LOOP;
    c := c || jsonb_build_object('publicos', v_pbs, 'exclusoes', jsonb_build_object('outra_campanha_dias', ex->'outra_campanha_dias'));

  ELSE -- anúncio (revisão automática)
    v := rx_prosp_num(c->'tamanho_max'); IF v IS NULL OR v < 100 OR v > (t->>'mensagem_max')::int THEN e := array_append(e, ('Tamanho máximo de 100 a ' || (t->>'mensagem_max') || ' letras.')); v := (t->>'mensagem_max')::int; END IF;
    IF btrim(COALESCE(c->>'texto_saida', '')) !~ '\mSAIR\M' THEN e := array_append(e, 'O texto de saída precisa ter a palavra SAIR (não dá para tirar).'); END IF;
    IF length(btrim(COALESCE(c->>'texto_confirmacao', ''))) NOT BETWEEN 10 AND 300 THEN e := array_append(e, 'Confirmação do descadastro: de 10 a 300 letras.'); END IF;
    s := rx_prosp_revisar_texto(c->>'abordagem', c->>'texto_saida', v::int, c->'palavras_proibidas');
    IF s <> '' THEN e := array_append(e, ('Abordagem recusada: ' || s || '.')); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ 'assistente virtual' THEN e := array_append(e, 'Abordagem recusada: precisa dizer que é a assistente virtual.'); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ '(google|maps)' THEN e := array_append(e, 'Abordagem recusada: precisa dizer de onde veio o contato (ex.: "vi no Google Maps").'); END IF;
    marca := btrim(COALESCE(p_campanha->>'marca', ''));
    IF COALESCE(c->>'abordagem', '') !~ '\{marca\}' AND (marca = '' OR position(lower(marca) IN lower(COALESCE(c->>'abordagem', ''))) = 0) THEN
      e := array_append(e, 'Abordagem recusada: precisa ter a marca ({marca} ou o nome dela).');
    END IF;
    IF jsonb_typeof(c->'followups') <> 'array' OR jsonb_array_length(c->'followups') > (t->>'followups_max')::int THEN
      e := array_append(e, ('No máximo ' || (t->>'followups_max') || ' follow-ups.'));
    ELSE
      i := 0;
      FOR f IN SELECT value FROM jsonb_array_elements(c->'followups') LOOP
        i := i + 1;
        v2 := rx_prosp_num(f->'dias_uteis');
        IF v2 IS NULL OR v2 < (t->>'intervalo_lead_dias_uteis')::int OR v2 > 30 THEN e := array_append(e, ('Follow-up ' || i || ': de ' || (t->>'intervalo_lead_dias_uteis') || ' a 30 dias úteis.')); END IF;
        s := rx_prosp_revisar_texto(f->>'texto', c->>'texto_saida', v::int, c->'palavras_proibidas');
        IF s <> '' THEN e := array_append(e, ('Follow-up ' || i || ' recusado: ' || s || '.')); END IF;
      END LOOP;
    END IF;
    IF COALESCE(c->>'prompt_proprio', '') <> '' AND length(c->>'prompt_proprio') NOT BETWEEN 50 AND 8000 THEN e := array_append(e, 'Prompt próprio: de 50 a 8.000 letras (ou vazio para usar o da campanha).'); END IF;
    -- sql/041 (DEC-096): sem valor em reais e sem link de fora, como o texto da campanha.
    s := rx_prosp_prompt_conferir('Prompt próprio', c->>'prompt_proprio');
    IF s <> '' AND length(COALESCE(c->>'prompt_proprio', '')) BETWEEN 50 AND 8000 THEN e := array_append(e, s); END IF;
    c := c || jsonb_build_object('palavras_proibidas', rx_prosp_lista(c->'palavras_proibidas', 50, 60));
  END IF;
  -- sql/095 (DEC-211): os créditos da campanha e os créditos por busca não existem mais (saem também das configurações antigas).
  IF p_tipo = 'campanha' THEN c := c - 'creditos_mes';
  ELSIF p_tipo = 'publico' THEN c := jsonb_set(c, '{busca}', COALESCE(c->'busca', '{}'::jsonb) - 'creditos_busca');
  END IF;
  RETURN jsonb_build_object('erros', to_jsonb(e), 'config', c);
END $$;
