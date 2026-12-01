-- sql/111: marcar e desmarcar pela Central a clínica que paga por Pix combinado fora do Asaas (DEC-226; a marca é a da DEC-223).
-- O que é:
--   1) uma função nova, rx_central_pix_combinado: com a chave editar_cobranca ligada, grava cadastro.pagamento_fora_asaas
--      (SIM ou vazio), com motivo, como foi combinado (só para marcar), uma linha em combinados_comerciais, o registro da
--      Central e o aviso interno. Marcar só em clínica contratada (a de teste não paga mensalidade) e que não saiu; nunca na interna nem
--      na de dados apagados. Antes, a marca só mudava por SQL (sql/108, a CLI-904);
--   2) a rx_central manda a ação nova (cobranca_pix_combinado) a ela, depois de conferir o nível 3 (o nome da clínica e a
--      senha recente), como as outras edições de cobrança;
--   3) a rx_central_niveis ganha a ação (nível 3, para marcar e para desmarcar) e a regra dela; a rx_central_ia_acoes a
--      deixa fora do assistente (só pela tela);
--   4) a rx_central_tela_cliente devolve pagamento_fora_asaas, para a ficha › Cobrança mostrar a marca.
--   O que a marca faz não muda (DEC-223): o workflow 31 nunca manda atraso, aviso de suspensão nem suspensão, e o painel
--   mostra "Pagamento por Pix combinado com a RXSync".
-- Quem usa: o workflow 04 (Central) e a ficha da clínica no site (central/, rxsync).
-- Pode rodar de novo: CREATE OR REPLACE; as 4 funções de antes são cópias da versão em vigor (sql/110), só com o acréscimo.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a função nova
CREATE OR REPLACE FUNCTION rx_central_pix_combinado(p_dados jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); c cadastro; v_marcar boolean; v_motivo text := btrim(COALESCE(d->>'motivo', ''));
        v_combinado text := btrim(COALESCE(d->>'combinado', '')); v_id bigint; v_nome text;
BEGIN
  -- A rx_central já conferiu a sessão e o nível 3 (o nome da clínica e a senha recente).
  IF rx_central_cfg('editar_cobranca') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'editar_cobranca', 'mensagem', 'Edição desligada.'));
  END IF;
  IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
  END IF;
  v_marcar := d->>'valor' = 'SIM';
  SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  v_nome := rx_central_nome(c);
  IF btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os dados desta clínica já foram apagados.'));
  END IF;
  IF btrim(COALESCE(c.interna, '')) = 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica interna não tem cobrança (DEC-020).'));
  END IF;
  IF v_marcar AND btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Excluir agora') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica saiu (' || btrim(c.status) || '): não há mensalidade para marcar.'));
  END IF;
  IF v_marcar AND lower(btrim(COALESCE(c.modalidade, ''))) <> 'contratado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só a clínica contratada paga mensalidade: marque depois que ela contratar.'));
  END IF;
  IF (upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM') = v_marcar THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
      'mensagem', CASE WHEN v_marcar THEN 'A clínica já está como Pix combinado fora do Asaas.' ELSE 'A clínica já paga pelo Asaas.' END));
  END IF;
  IF length(v_motivo) < 5 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo (5 letras ou mais).')); END IF;
  IF v_marcar AND length(v_combinado) < 5 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva como foi combinado com a clínica.'));
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id,
    'pagamento_fora_asaas', CASE WHEN v_marcar THEN 'SIM' ELSE '' END,
    'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')));
  INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
  VALUES (c.cliente_id, CASE WHEN v_marcar THEN 'pix_fora_asaas' ELSE 'pix_fora_asaas_desfeito' END,
          jsonb_build_object('antes', COALESCE(c.pagamento_fora_asaas, ''), 'depois', CASE WHEN v_marcar THEN 'SIM' ELSE '' END),
          left(v_motivo, 300), left(v_combinado, 500), p_sessao);
  v_id := rx_central_registrar('cobranca_pix_combinado', jsonb_build_object('cliente_id', c.cliente_id, 'valor', d->>'valor', 'motivo', v_motivo), p_ip, p_nav, p_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
      'mensagem', CASE WHEN v_marcar THEN 'Marcada: Pix combinado fora do Asaas. Ela não recebe atraso nem suspensão.'
                       ELSE 'Desmarcada: a clínica volta a pagar pelo Asaas, com o atraso e a suspensão de sempre.' END),
    'aviso_equipe', '💳 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') '
      || CASE WHEN v_marcar THEN 'marcada como Pix combinado fora do Asaas.' ELSE 'volta a pagar pelo Asaas (Pix combinado desmarcado).' END);
END $$;
COMMENT ON FUNCTION rx_central_pix_combinado(jsonb, bigint, text, text) IS 'Central › ficha da clínica › Cobrança: marca ou desmarca o Pix combinado fora do Asaas (cadastro.pagamento_fora_asaas, DEC-223), nível 3, com motivo, combinado e registro (sql/111, DEC-226).';

-- ============================================================ 2) a rx_central (cópia do sql/110 + a ação nova)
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

  -- sql/111 (DEC-226): marcar ou desmarcar a clínica como "Pix combinado fora do Asaas" (nível 3, já conferido acima).
  IF p_acao = 'cobranca_pix_combinado' THEN
    RETURN rx_central_pix_combinado(d, v_sessao, v_ip, v_nav);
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

-- ============================================================ 3) níveis e o assistente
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
      "conversas_enviar": 2, "cobranca_pix_combinado": 3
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
      "cliente_marcar_teste": "nível 3: o nome da clínica; só quem nunca pagou (DEC-190)",
      "cobranca_pix_combinado": "nível 3: o nome da clínica, para marcar e para desmarcar; marcar só em clínica contratada (DEC-223, DEC-226)"
    }'::jsonb);
$$;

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
                  'cliente_congelar', 'cliente_congelar_renovar', 'cliente_descongelar', 'cliente_editar_cadastro',
                  -- sql/111 (DEC-226): o Pix combinado fora do Asaas só pela tela
                  'cobranca_pix_combinado'])
                ORDER BY k) || ARRAY['ligar_chave'];
$$;

-- ============================================================ 4) a ficha da clínica
CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
AS $$
DECLARE c cadastro; v jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  v := jsonb_build_object(
    'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'razao_social', c.razao_social, 'representante', c.representante_nome,
    'email', c.email, 'telefone', c.telefone, 'plano', btrim(c.plano), 'status', btrim(c.status),
    'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
    -- sql/111 (DEC-226): paga por Pix combinado fora do Asaas (DEC-223), para a ficha › Cobrança.
    'pagamento_fora_asaas', upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM',
    'valor_mensal', rx_central_valor(c.valor_mensal), 'valor_setup', rx_central_valor(c.valor_setup), 'ciclo', c._ciclo,
    'forma_pagamento', c._forma_pagamento, 'aceite', rx_central_dia(c.data_aceite), 'versao_termos', c.versao_termos,
    'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim), 'onboarding', btrim(c.onboarding_status),
    'onboarding_expira', rx_central_dia(c.onboarding_expira), 'cancelar_em', rx_central_dia(c.cancelar_em),
    -- sql/093 (DEC-206): o congelamento (90 dias, renovável) e os dias congelados somados (o fim do ano contratado anda
    -- junto), e o e-mail de entrada do dono no painel, para a folha "Editar o cadastro".
    'congelado', CASE WHEN btrim(COALESCE(c.status, '')) = 'Congelado' THEN jsonb_build_object('desde', rx_central_dia(c.congelado_em),
      'ate', rx_central_dia(c.congelado_ate), 'proximo_vencimento', rx_central_dia(c.congelado_proximo_venc),
      'sugerido', (SELECT CASE WHEN s.dia > rx_central_hoje() THEN s.dia ELSE rx_central_hoje() + 1 END
                     FROM (SELECT COALESCE(rx_central_dia(c.congelado_proximo_venc) + (rx_central_hoje() - rx_central_dia(c.congelado_em)), rx_central_hoje() + 1) AS dia) s)) END,
    'dias_congelada', COALESCE(NULLIF(regexp_replace(c.congelado_dias_total, '\D', '', 'g'), '')::int, 0),
    'email_entrada', (SELECT u.email FROM painel_usuarios u WHERE u.cliente_id = c.cliente_id AND u.papel = 'dono' ORDER BY u.id LIMIT 1),
    'suspenso_em', rx_central_dia(c.suspenso_em), 'aviso_atraso_em', rx_central_dia(c.inadimplencia_aviso),
    'ultimo_pagamento', rx_central_dia(c.asaas_ultimo_pagamento), 'origem', c._origem, 'sistema_gestao', c.sistema_gestao,
    'cidade', btrim(c._cidade) || CASE WHEN btrim(c._uf) <> '' THEN '/' || btrim(c._uf) ELSE '' END,
    'limites', jsonb_build_object('franquia_mensagens', c.franquia_mensagens, 'limitar_franquia', c.limitar_franquia,
                                  'dono_limite_dia', c.dono_limite_dia, 'relac_limite_dia', c.relac_limite_dia),
    'funcoes', jsonb_build_object('documentos', c.func_documentos, 'agendamento', c.func_agendamento, 'briefing', c.func_briefing,
      'lembretes', c.func_lembretes, 'fila', c.func_fila, 'feriados', c.func_feriados, 'reservio', c.func_reservio,
      'regras_linguagem', c.func_regras_linguagem, 'reconhecer', c.func_reconhecer, 'tipo_visita', c.func_tipo_visita,
      'empilhamento', c.func_empilhamento, 'medicos', c.func_medicos, 'preconsulta', c.func_preconsulta,
      'retorno', c.func_retorno, 'reativacao', c.func_reativacao, 'pesquisa', c.pesquisa_ativa,
      'assistente_dono', c.assistente_dono_ativa, 'link_agendamento', c.link_agendamento_ativo),
    'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
    'mensagens_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens WHERE cliente_id = c.cliente_id
                        AND dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date),
    'uso_30d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'recebidas', recebidas, 'enviadas', enviadas) ORDER BY dia), '[]')
                  FROM uso_mensagens WHERE cliente_id = c.cliente_id AND dia > rx_central_hoje() - 30),
    'medicos_ativos', (SELECT count(*) FROM medicos WHERE cliente_id = c.cliente_id AND ativo),
    'whatsapp', (SELECT to_jsonb(w) - 'cliente_id' FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id),
    'integracao', (SELECT jsonb_build_object('plataforma', plataforma, 'ativo', ativo, 'status', status, 'ultima_sync', ultima_sync,
                                             'ultimo_erro', ultimo_erro) FROM integracoes_agenda WHERE cliente_id = c.cliente_id LIMIT 1),
    'chaves_api_ativas', (SELECT count(*) FROM api_chaves WHERE cliente_id = c.cliente_id AND revogada_em IS NULL),
    'avisos_eventos', (SELECT jsonb_build_object('ativo', ativo, 'servidor', substring(url FROM '^https://([^/]+)'), 'atualizado_em', atualizado_em)
                         FROM avisos_destinos WHERE cliente_id = c.cliente_id),
    'ultimos_avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('recebido_em', recebido_em, 'categoria', categoria, 'tipo', tipo) ORDER BY recebido_em DESC), '[]')
                         FROM (SELECT * FROM central_avisos WHERE cliente_id = c.cliente_id ORDER BY recebido_em DESC LIMIT 20) t),
    -- sql/071 (S9 da #203): o último pedido de ajuda para configurar a agenda (o botão do fim de Agenda › Horários, no
    -- painel), dos últimos 30 dias. Vem do aviso que o 24 já manda (tipo ajuda_agenda em central_avisos); nenhum dado novo.
    'pedido_ajuda_agenda', (SELECT max(a.recebido_em) FROM central_avisos a WHERE a.cliente_id = c.cliente_id AND a.tipo = 'ajuda_agenda'
                              AND a.recebido_em > now() - interval '30 days'),
    'pode_reenviar_onboarding', btrim(c.status) = 'Aguardando dados' AND btrim(c.interna) <> 'SIM',
    -- sql/061 (N-23, DEC-147): a pausa feita pelo painel (quando e o papel de quem pausou; nunca o nome nem o e-mail) e os
    -- 5 pedidos mais recentes de envio das conversas ao e-mail do cadastro (situação e quantidade; nunca o arquivo).
    'pausa_painel', CASE WHEN btrim(c.pausa_painel_em) <> '' THEN jsonb_build_object('em', btrim(c.pausa_painel_em),
                      'por', COALESCE((SELECT u.papel FROM painel_usuarios u WHERE u.id::text = btrim(c.pausa_painel_por)), '?')) END,
    'conversas_envios', (SELECT COALESCE(jsonb_agg(jsonb_build_object('pedido_em', e.pedido_em, 'situacao', e.situacao, 'enviado_em', e.enviado_em,
                           'mensagens', e.mensagens, 'erro', e.erro) ORDER BY e.id DESC), '[]')
                           FROM (SELECT * FROM conversas_envios x WHERE x.cliente_id = c.cliente_id ORDER BY x.id DESC LIMIT 5) e));
  -- Aba Clientes (sql/029): a parte completa só com a chave tela_cliente_completa (começa desligada).
  v := v || jsonb_build_object('suspensao_motivo', c.suspensao_motivo);
  IF rx_central_cfg('tela_cliente_completa') = 'SIM' THEN
    v := v || jsonb_build_object('completa', rx_central_ficha_completa(c));
  END IF;
  IF rx_central_cfg('tela_agregados_pacientes') = 'SIM' THEN
    v := v || jsonb_build_object('pacientes', (SELECT count(*) FROM pacientes WHERE cliente_id = c.cliente_id));
  END IF;
  RETURN jsonb_build_object('ok', true, 'cliente', v);
END $$;

-- ============================================================ 5) conferência (desfaz tudo se falhar)
DO $$
BEGIN
  IF (rx_central_niveis() #>> '{acoes,cobranca_pix_combinado}') IS DISTINCT FROM '3' THEN
    RAISE EXCEPTION 'sql/111: a ação cobranca_pix_combinado está sem o nível 3. Nada foi aplicado.';
  END IF;
  IF 'cobranca_pix_combinado' = ANY (rx_central_ia_acoes()) THEN
    RAISE EXCEPTION 'sql/111: o assistente não pode propor o Pix combinado. Nada foi aplicado.';
  END IF;
  IF to_regprocedure('public.rx_central_pix_combinado(jsonb, bigint, text, text)') IS NULL THEN
    RAISE EXCEPTION 'sql/111: falta a rx_central_pix_combinado. Nada foi aplicado.';
  END IF;
END $$;
