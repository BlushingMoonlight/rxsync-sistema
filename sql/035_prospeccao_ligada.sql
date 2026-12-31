-- 035_prospeccao_ligada.sql
-- O que é: a prospecção ligada (workflows 50 a 54 publicados e o relógio do 54 ligado; as chaves continuam NAO) e três
--   ajustes da Central (DEC-084 a DEC-086):
--   1. Relógio do 54: a vigia e o teste do token só devolvem números com uma das chaves da prospecção ligada
--      (prosp_busca, prosp_ia ou prosp_disparo). Com as três desligadas, o relógio não chama a Evolution (DEC-084).
--   2. Ação de edição sem nível em rx_central_niveis() é RECUSADA (antes seguia como nível 1). Só as leituras da lista
--      fixa rx_central_leituras() passam sem nível (DEC-085).
--   3. Análise › Crescimento: as origens "prospeccao PX-…" viram uma linha só, "Prospecção". O cadastro continua com o
--      código no _origem (DEC-086).
--   4. Sinal de vida na Central: prosp_inicio (tela inicial) e config (Ajustes) devolvem quando o 52 e o 53 rodaram pela
--      última vez e se o disparo está ligado mas segurado por falta de sinal (rx_prosp_motor; DEC-083 e DEC-086).
-- Quem usa: workflow 54 (relógio), 04 (Central: rx_central, tela inicial da prospecção, Ajustes e Crescimento).
-- Pode rodar de novo: sim (só CREATE OR REPLACE FUNCTION). Sem tabela ou coluna nova.
-- A rx_central é copiada do sql/031, a rx_prosp_resumo_inicio do sql/034 e a rx_central_tela_funil_completo do sql/027,
-- só com o trecho marcado "sql/035". Um SQL futuro que mexer nelas precisa partir desta versão.

-- ============================================================ 1. relógio do 54 (DEC-084)

-- Alguma chave da prospecção está ligada? Sem nenhuma, nada da prospecção fala com serviço de fora sozinho.
CREATE OR REPLACE FUNCTION rx_prosp_chaves_ligadas() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM central_config WHERE chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND valor = 'SIM');
$$;

-- Vigia do 54 (cópia do sql/031): só com uma chave da prospecção ligada (sql/035).
CREATE OR REPLACE FUNCTION rx_prosp_numeros_vigiar() RETURNS TABLE (numero_id int, instancia text) LANGUAGE sql STABLE AS $$
  SELECT id, instancia FROM prosp_numeros WHERE situacao NOT IN ('novo', 'apagado') AND instancia ~ '^prospec-[a-z0-9-]{2,30}$'
     AND rx_prosp_chaves_ligadas()   -- sql/035
   ORDER BY id;
$$;

-- Teste do token do 54 (cópia do sql/031): só com uma chave da prospecção ligada (sql/035).
CREATE OR REPLACE FUNCTION rx_prosp_tokens_testar() RETURNS TABLE (numero_id int, instancia text, token text) LANGUAGE sql STABLE AS $$
  SELECT n.id, n.instancia, s.token FROM prosp_numeros n JOIN prosp_numeros_segredos s ON s.numero_id = n.id
   WHERE n.situacao = 'conectado' AND n.token_aceito IS NULL AND s.token <> '' AND n.instancia ~ '^prospec-[a-z0-9-]{2,30}$'
     AND rx_prosp_chaves_ligadas()   -- sql/035
   ORDER BY n.id;
$$;

-- ============================================================ 4. sinal de vida na Central

-- Situação do motor para a Central: quando o 52 e o 53 rodaram pela última vez, se o disparo está ligado (as três chaves)
-- e se está segurado por falta de sinal, com quem parou e desde quando (null = nunca rodou). Mesmos prazos da
-- rx_prosp_motor_vivo (sql/034): 52 em 30 minutos, 53 em 48 horas.
CREATE OR REPLACE FUNCTION rx_prosp_motor() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH s AS (SELECT (SELECT em FROM prosp_sinais WHERE workflow = '52') AS s52, (SELECT em FROM prosp_sinais WHERE workflow = '53') AS s53),
       p AS (SELECT s.*, (s52 IS NULL OR s52 <= rx_prosp_agora() - interval '30 minutes') AS parou52,
                         (s53 IS NULL OR s53 <= rx_prosp_agora() - interval '48 hours') AS parou53,
                         (rx_central_cfg('prosp_disparo') = 'SIM' AND rx_central_cfg('prosp_politica_v10') = 'SIM'
                          AND rx_central_cfg('prosp_balanceamento') = 'SIM') AS ligado FROM s)
  SELECT jsonb_build_object('vivo', NOT parou52 AND NOT parou53, 'sinal_52', s52, 'sinal_53', s53,
    'disparo_ligado', ligado, 'segurado', ligado AND (parou52 OR parou53),
    'parados', (SELECT COALESCE(jsonb_agg(x ORDER BY x->>'workflow'), '[]') FROM (
       SELECT jsonb_build_object('workflow', '52', 'nome', 'Respostas e IA', 'desde', s52, 'limite_minutos', 30) AS x WHERE parou52
       UNION ALL SELECT jsonb_build_object('workflow', '53', 'nome', 'Rotinas e medição', 'desde', s53, 'limite_minutos', 2880) WHERE parou53) t),
    'agora', rx_prosp_agora())
  FROM p;
$$;

-- Tela inicial (cópia do sql/034): "motor" passa a ser o rx_prosp_motor (sql/035).
CREATE OR REPLACE FUNCTION rx_prosp_resumo_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'ultimos_7_dias', rx_prosp_relatorio(jsonb_build_object('de', (rx_prosp_hoje() - 6)::text, 'nivel', 'campanha'))->'linhas',
    'para_aprovar', (SELECT count(*) FROM prosp_leads WHERE situacao = 'para_aprovar'),
    'com_voce', (SELECT count(*) FROM prosp_leads WHERE situacao = 'com_voce'),
    'na_fila', (SELECT count(*) FROM prosp_leads WHERE situacao = 'na_fila'),
    'avisos_na_fila', (SELECT count(*) FROM prosp_avisos WHERE enviado_em IS NULL AND tentativas < 5),
    'disparo_liberado', rx_prosp_disparo_liberado(),
    'custos', (SELECT COALESCE(jsonb_object_agg(tipo, jsonb_build_object('valor', valor, 'descricao', descricao, 'atualizado_em', atualizado_em)), '{}') FROM prosp_custos),
    'motor', rx_prosp_motor());   -- sql/035
$$;

-- ============================================================ 3. Crescimento: "Prospecção" numa linha só (DEC-086)

-- Origem para a contagem: tudo que começa com "prospeccao" (com ou sem o código PX-…) vira "Prospecção".
CREATE OR REPLACE FUNCTION rx_central_origem_grupo(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN rx_texto_busca(COALESCE(p, '')) ~ '^prospeccao(\s|$)' THEN 'Prospecção'
              ELSE COALESCE(NULLIF(left(btrim(COALESCE(p, '')), 60), ''), '(sem origem)') END;
$$;

-- Funil completo (cópia do sql/027): as origens da prospecção numa linha só (sql/035).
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
       SELECT rx_central_origem_grupo(_origem) AS o, count(*) AS n FROM c GROUP BY 1) t),   -- sql/035: "Prospecção" numa linha só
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

-- ============================================================ 2. ação sem nível é recusada (DEC-085)

-- Ações que só leem e por isso não têm nível: as telas e as leituras que passam pelas funções de edição. Lista fixa: uma
-- ação nova de edição precisa de nível em rx_central_niveis(); sem ele, a rx_central recusa.
CREATE OR REPLACE FUNCTION rx_central_leituras() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo',
    'registro', 'chaves_api', 'agregados', 'cliente_sensivel',
    'prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
    'prosp_relatorio', 'prosp_buscas'];
$$;

-- rx_central (cópia do sql/031) com duas mudanças (sql/035): edição sem nível recusada e o sinal de vida nos Ajustes.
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
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
  END IF;

  -- Prospecção (sql/031, DEC-069 a DEC-079): telas e edições de Marketing › Prospecção. A chave de cada parte e as regras
  -- ficam na rx_central_prosp; o nível já foi conferido acima.
  IF p_acao IN ('prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
                'prosp_relatorio', 'prosp_buscas', 'prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar',
                'prosp_duplicar', 'prosp_regra_salvar', 'prosp_regra_ligar', 'prosp_anotar', 'prosp_custos_salvar',
                'prosp_relatorio_salvar', 'prosp_numero_situacao', 'prosp_lead_aprovar', 'prosp_lead_marcar', 'prosp_lead_assumir',
                'prosp_ligar', 'prosp_apagar_rascunho', 'prosp_numero_criar', 'prosp_numero_qr', 'prosp_numero_desconectar',
                'prosp_numero_webhook', 'prosp_numero_teto', 'prosp_buscar_agora', 'prosp_leads_aprovar_todos',
                'prosp_lead_nao_contatar', 'prosp_lead_devolver', 'prosp_exportar', 'prosp_encerrar', 'prosp_numero_apagar') THEN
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

