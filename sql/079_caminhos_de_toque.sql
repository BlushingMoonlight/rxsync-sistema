-- sql/079: caminhos escritos que não existiam como toque (#219, grupo 2).
-- O que é: as mesmas funções de antes (copiadas da versão em vigor no banco, sql/031 a sql/062, sem os comentários), só com o caminho do
-- painel ou da Central trocado pelo que existe hoje: Conta › WhatsApp da clínica (antes "Conta › WhatsApp"),
-- Agenda › Horários › Receber dos pacientes (antes "Agenda › Horários › Pagamento"), Central › Demonstrações e
-- Central › Prospecção (antes "Central › Marketing"), Central › Ajustes da Central (antes "Central › Ajustes", também na rx_chatwoot_antigos_estado) e
-- Central › Prospecção › Números (antes "Central › Números de WhatsApp"). Nada mais muda no que elas fazem.
-- Quem usa: workflows 04, 05, 10, 13, 23, 24, 43 e 50 a 54 (as mesmas de antes).
-- Pode rodar de novo: só CREATE OR REPLACE FUNCTION. O verificar.mjs confere os caminhos com a lista dos caminhos de toque.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- rx_chatwoot_antigos_estado: "Central › Ajustes" → "Central › Ajustes da Central"
CREATE OR REPLACE FUNCTION rx_chatwoot_antigos_estado()
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE e jsonb; v_ligada boolean := COALESCE(rx_central_cfg('chatwoot_contatos_antigos'), '') = 'SIM';
BEGIN
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('03_contatos_antigos', 'chatwoot', '{"pagina": 1}')
  ON CONFLICT (workflow, chave) DO NOTHING;
  SELECT valor INTO e FROM estado_workflows WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot' FOR UPDATE;
  IF NOT v_ligada THEN
    -- Desligada: se for ligada de novo, a espera de um dia recomeça.
    IF e ? 'ligada_vista_em' THEN
      UPDATE estado_workflows SET valor = e - 'ligada_vista_em', atualizado_em = now() WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot';
    END IF;
    RETURN jsonb_build_object('modo', CASE WHEN e ? 'fim_em' THEN 'parado' ELSE 'contar' END, 'pagina', COALESCE((e ->> 'pagina')::int, 1));
  END IF;
  IF COALESCE((e ->> 'concluido')::boolean, false) THEN RETURN jsonb_build_object('modo', 'parado'); END IF;
  IF NOT (e ? 'ligada_vista_em') THEN
    UPDATE estado_workflows SET valor = e || jsonb_build_object('ligada_vista_em', now()), atualizado_em = now()
     WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot';
    RETURN jsonb_build_object('modo', 'parado', 'aviso', 'Chatwoot: a chave chatwoot_contatos_antigos foi ligada. Os contatos sem conversa que sobraram das clínicas que já saíram começam a ser apagados na limpeza de amanhã (3h13), sem nunca apagar o telefone de um paciente de outra clínica, de dono, de equipe ou de número de clínica. Para não apagar, desligue a chave em Central › Ajustes da Central até lá.');
  END IF;
  IF (e ->> 'ligada_vista_em')::timestamptz > now() - interval '20 hours' THEN RETURN jsonb_build_object('modo', 'parado'); END IF;
  RETURN jsonb_build_object('modo', 'apagar', 'pagina', COALESCE((e ->> 'pagina_apagar')::int, 1));
END $$;

-- rx_central_cliente: "(Conta › WhatsApp › Reconectar)" → "(Conta › WhatsApp da clínica, botão "Reconectar ou trocar o número")"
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
    -- sql/042 (DEC-097): o e-mail não leva mais o token. "Reenviar" explica como entrar; "link novo" encerra os acessos
    -- (token novo: o link antigo para; sessões e aparelhos lembrados do painel saem). A senha continua a mesma.
    IF p_acao = 'link_painel_novo' THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'token_autoedicao', rx_token_28(), 'atualizado_em', agora_txt));
      UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
      UPDATE painel_aparelhos a SET desativado_em = now(), motivo_fim = 'central'
        FROM painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = c.cliente_id AND a.desativado_em IS NULL;
    END IF;
    v_email := rx_central_email(c, CASE WHEN p_acao = 'link_painel_novo' THEN 'Acessos ao Painel RXSync encerrados' ELSE 'Como entrar no Painel RXSync' END,
      CASE WHEN p_acao = 'link_painel_novo'
        THEN '<p>A pedido, encerramos todos os acessos abertos ao Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>: o link antigo e os aparelhos lembrados não entram mais.</p>'
        ELSE '<p>Para entrar no Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>:</p>' END
      || '<p><a href="https://rxsync.com.br/autoedicao.html">Entrar no painel</a></p>'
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
    'telegram', '🔗 Central RXSync: ' || CASE p_acao WHEN 'link_painel_novo' THEN 'acessos do painel encerrados (token novo)' WHEN 'link_painel_reenviar' THEN 'instruções do painel reenviadas'
      ELSE 'link de conexão reenviado' END || ' — ' || v_nome || ' (' || c.cliente_id || ').');
END $$;

-- rx_chatwoot_antigos_registrar: "em Central › Ajustes." → "em Central › Ajustes da Central."
CREATE OR REPLACE FUNCTION rx_chatwoot_antigos_registrar(p_modo text, p_candidatos jsonb, p_proxima integer, p_fim boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE e jsonb; f jsonb := rx_chatwoot_contatos_filtrar('', p_candidatos); v_aviso text; n int; v_passada int;
BEGIN
  SELECT valor INTO e FROM estado_workflows WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot' FOR UPDATE;
  IF e IS NULL THEN RETURN jsonb_build_object('apagar', '[]'::jsonb, 'aviso', NULL); END IF;
  n := jsonb_array_length(f -> 'apagar');
  IF p_modo = 'contar' AND NOT (e ? 'fim_em') THEN
    e := e || jsonb_build_object('pagina', GREATEST(COALESCE(p_proxima, 1), 1),
      'contados', COALESCE((e ->> 'contados')::int, 0) + n,
      'protegidos', COALESCE((e ->> 'protegidos')::int, 0) + (f ->> 'protegidos')::int,
      'paciente', COALESCE((e ->> 'paciente')::int, 0) + (f ->> 'paciente_de_outra_clinica')::int,
      'clinica', COALESCE((e ->> 'clinica')::int, 0) + (f ->> 'dono_equipe_ou_clinica')::int);
    IF p_fim THEN
      e := e || jsonb_build_object('fim_em', now());
      v_aviso := 'Chatwoot (contatos que sobraram das clínicas que já saíram): ' || (e ->> 'contados')
        || ' contato(s) sem nenhuma conversa podem ser apagados. ' || (e ->> 'protegidos')
        || ' ficariam de fora por serem o telefone de um paciente de outra clínica (' || (e ->> 'paciente')
        || ') ou de dono, equipe ou número de clínica (' || (e ->> 'clinica')
        || '). Nada foi apagado. Para apagar, ligue a chave chatwoot_contatos_antigos em Central › Ajustes da Central.';
    END IF;
    UPDATE estado_workflows SET valor = e, atualizado_em = now() WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot';
    RETURN jsonb_build_object('apagar', '[]'::jsonb, 'aviso', v_aviso);
  END IF;
  IF p_modo = 'apagar' AND COALESCE(rx_central_cfg('chatwoot_contatos_antigos'), '') = 'SIM' AND NOT COALESCE((e ->> 'concluido')::boolean, false) THEN
    v_passada := COALESCE((e ->> 'passada_apagou')::int, 0) + n;
    IF p_fim THEN
      IF v_passada = 0 THEN
        e := e || jsonb_build_object('concluido', true, 'pagina_apagar', 1, 'passada_apagou', 0);
        v_aviso := 'Chatwoot: terminou de apagar os contatos sem conversa que sobraram das clínicas que já saíram ('
          || COALESCE(e ->> 'apagados', '0') || ' no total). Pode desligar a chave chatwoot_contatos_antigos.';
      ELSE
        e := e || jsonb_build_object('pagina_apagar', 1, 'passada_apagou', 0);   -- apagar desloca as páginas: recomeça
      END IF;
    ELSE
      e := e || jsonb_build_object('pagina_apagar', GREATEST(COALESCE(p_proxima, 1), 1), 'passada_apagou', v_passada);
    END IF;
    UPDATE estado_workflows SET valor = e, atualizado_em = now() WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot';
    RETURN jsonb_build_object('apagar', f -> 'apagar', 'aviso', v_aviso);
  END IF;
  RETURN jsonb_build_object('apagar', '[]'::jsonb, 'aviso', NULL);
END $$;

-- rx_conexao_pedir: "(Conta › WhatsApp)" → "(Conta › WhatsApp da clínica)"; "o botão "Reconectar"" → "o botão "Reconectar ou trocar o número""
CREATE OR REPLACE FUNCTION rx_conexao_pedir(p_cliente_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE c cadastro; v_tok text := rx_token_28(); v_ate timestamptz;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cadastro.cliente_id = p_cliente_id ORDER BY row_number LIMIT 1;
  IF NOT FOUND OR btrim(c.token_conexao) = '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Ainda não há conexão de WhatsApp para esta conta. Fale com a RXSync.');
  END IF;
  -- sql/042: depois do go-live, a conexão é refeita dentro do painel (o link conectar.html não vale mais).
  IF btrim(c.data_golive) <> '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Para reconectar o WhatsApp, use o botão "Reconectar ou trocar o número" aqui no painel (Conta › WhatsApp da clínica): o código aparece na própria tela.');
  END IF;
  UPDATE cadastro SET token_conexao = v_tok WHERE cadastro.cliente_id = c.cliente_id RETURNING conexao_link_ate INTO v_ate;
  RETURN jsonb_build_object('ok', true, 'link', 'https://rxsync.com.br/conectar.html?t=' || v_tok, 'ate', v_ate,
    'ate_texto', to_char(v_ate AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI'));
END $$;

-- rx_demonstracao_site: "Central › Marketing › Demonstrações" → "Central › Demonstrações"
CREATE OR REPLACE FUNCTION rx_demonstracao_site(p jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  dm demonstracoes; vi demonstracao_visitas; v_tipo text := COALESCE(p->>'tipo', ''); v_cod text := upper(COALESCE(p->>'codigo', ''));
  v_ap text := lower(COALESCE(p->>'aparelho', '')); v_ses text := lower(COALESCE(p->>'sessao', '')); v_iph text;
  v_hora text := to_char(now(), 'YYYYMMDDHH24'); v_n int; v_ver boolean := false; v_disp text[]; v_novo boolean := false;
  e jsonb; v_q timestamptz; v_t numeric; v_k int := 0; v_ac text; v_det jsonb; it record; v_cont jsonb; v_aviso text := '';
  inativo CONSTANT jsonb := jsonb_build_object('ok', false, 'inativo', true);
BEGIN
  v_iph := CASE WHEN btrim(COALESCE(p_ip, '')) = '' THEN '' ELSE md5(btrim(p_ip) || ':rxsync-demo') END;
  IF v_tipo NOT IN ('abrir', 'eventos', 'escopo', 'conversar') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'pedido'), 'avisar', '');
  END IF;
  IF v_ap !~ '^[0-9a-f-]{16,40}$' OR v_ses !~ '^[0-9a-f-]{16,40}$' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'pedido'), 'avisar', '');
  END IF;
  -- Código errado demais do mesmo IP: para de procurar (contra quem tenta adivinhar).
  IF v_iph <> '' AND COALESCE((SELECT (valor->>'n')::int FROM estado_workflows WHERE workflow = '43_codigo' AND chave = v_iph || ':' || v_hora), 0) >= 30 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'limite', true), 'avisar', '');
  END IF;
  SELECT * INTO dm FROM demonstracoes WHERE codigo = v_cod AND v_cod ~ '^[ACDEFGHJKMNPQRTUVWXY3479]{16}$' FOR UPDATE;
  IF dm.id IS NULL THEN
    IF v_iph <> '' THEN
      INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('43_codigo', v_iph || ':' || v_hora, '{"n": 1}')
      ON CONFLICT (workflow, chave) DO UPDATE SET valor = jsonb_build_object('n', COALESCE((estado_workflows.valor->>'n')::int, 0) + 1), atualizado_em = now();
    END IF;
    RETURN jsonb_build_object('resposta', inativo, 'avisar', '');
  END IF;
  IF rx_central_cfg('demo_links') <> 'SIM' OR NOT dm.ativa OR dm.valida_ate < rx_central_hoje() THEN
    UPDATE demonstracoes SET tentou_inativo_em = now() WHERE id = dm.id;
    RETURN jsonb_build_object('resposta', inativo, 'avisar', '');
  END IF;
  -- "Ver como o médico vê" (Central): mostra a demonstração sem registrar nada e sem avisar.
  IF COALESCE(p->>'ver', '') <> '' AND dm.ver_hash IS NOT NULL AND dm.ver_ate > now() AND rx_central_sha(p->>'ver') = dm.ver_hash THEN
    v_ver := true;
  END IF;

  IF v_tipo = 'abrir' THEN
    IF v_ver THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ver', true, 'dados', rx_demonstracao_publico(dm)), 'avisar', '');
    END IF;
    SELECT * INTO vi FROM demonstracao_visitas WHERE demonstracao_id = dm.id AND sessao = v_ses;
    IF vi.id IS NULL THEN
      IF v_iph <> '' AND (SELECT count(*) FROM demonstracao_visitas WHERE ip_hash = v_iph AND inicio > now() - interval '24 hours') >= 50 THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'limite', true), 'avisar', '');
      END IF;
      v_disp := rx_demonstracao_aparelho(p_nav, CASE WHEN COALESCE(p->>'largura', '') ~ '^\d{1,5}$' THEN (p->>'largura')::int END);
      INSERT INTO demonstracao_visitas (demonstracao_id, aparelho, sessao, tipo_aparelho, navegador, ip_hash)
      VALUES (dm.id, v_ap, v_ses, v_disp[1], v_disp[2], v_iph) RETURNING * INTO vi;
      v_novo := true;
    END IF;
    UPDATE demonstracoes SET primeiro_acesso = COALESCE(primeiro_acesso, now()), ultimo_acesso = now(),
      visitas = visitas + CASE WHEN v_novo THEN 1 ELSE 0 END,
      avisou_abriu_em = COALESCE(avisou_abriu_em, now())
     WHERE id = dm.id;
    IF dm.avisou_abriu_em IS NULL THEN
      v_aviso := '🔗 Demonstração aberta: ' || dm.clinica || ' (DEM-' || dm.id || ').' || E'\nVeja na Central › Demonstrações.';
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', rx_demonstracao_publico(dm)), 'avisar', v_aviso);
  END IF;

  IF v_ver THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ver', true), 'avisar', ''); END IF;
  SELECT * INTO vi FROM demonstracao_visitas WHERE demonstracao_id = dm.id AND sessao = v_ses;
  IF vi.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'abrir_antes'), 'avisar', ''); END IF;
  UPDATE demonstracao_visitas SET fim = now() WHERE id = vi.id;   -- a visita dura até o último pedido dela

  IF v_tipo = 'eventos' THEN
    IF COALESCE(jsonb_typeof(p->'eventos'), '') <> 'array' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'pedido'), 'avisar', ''); END IF;
    SELECT count(*) INTO v_n FROM demonstracao_eventos ev JOIN demonstracao_visitas x ON x.id = ev.visita_id
     WHERE x.demonstracao_id = dm.id AND ev.quando > now() - interval '24 hours';
    FOR e IN SELECT value FROM jsonb_array_elements(p->'eventos') LIMIT 50 LOOP
      EXIT WHEN vi.eventos + v_k >= 600 OR v_n + v_k >= 5000;
      CONTINUE WHEN COALESCE(jsonb_typeof(e), '') <> 'object';
      v_ac := COALESCE(e->>'acao', '');
      CONTINUE WHEN v_ac !~ '^[a-z][a-z0-9-]{1,30}$' OR COALESCE(e->>'pagina', '') NOT IN ('entrada', 'app', 'central', 'escopo');
      v_q := now();
      IF COALESCE(e->>'t', '') ~ '^\d{12,14}$' THEN
        v_t := (e->>'t')::numeric / 1000;
        IF to_timestamp(v_t) BETWEEN now() - interval '1 day' AND now() + interval '5 minutes' THEN v_q := to_timestamp(v_t); END IF;
      END IF;
      v_det := CASE WHEN jsonb_typeof(e->'detalhe') = 'object' AND length((e->'detalhe')::text) <= 500 THEN e->'detalhe' ELSE '{}'::jsonb END;
      INSERT INTO demonstracao_eventos (visita_id, quando, pagina, tela, acao, detalhe)
      VALUES (vi.id, v_q, e->>'pagina', left(regexp_replace(COALESCE(e->>'tela', ''), '[^a-z0-9-]', '', 'g'), 40), v_ac, v_det);
      v_k := v_k + 1;
    END LOOP;
    UPDATE demonstracao_visitas SET eventos = eventos + v_k WHERE id = vi.id;
    UPDATE demonstracoes SET ultimo_acesso = now() WHERE id = dm.id;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'gravados', v_k), 'avisar', '');
  END IF;

  IF v_tipo = 'escopo' THEN
    IF COALESCE(jsonb_typeof(p->'escolhas'), '') <> 'object' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'motivo', 'pedido'), 'avisar', ''); END IF;
    FOR it IN SELECT key, value FROM jsonb_each(p->'escolhas') LIMIT 100 LOOP
      CONTINUE WHEN it.key !~ '^\d{1,2}$' OR it.key::int < 1 OR jsonb_typeof(it.value) <> 'object';
      CONTINUE WHEN COALESCE(it.value->>'e', '') NOT IN ('quero', 'nao_preciso', 'duvida', '');
      INSERT INTO demonstracao_escopo (demonstracao_id, item, escolha, nota, aparelho, atualizado_em)
      VALUES (dm.id, it.key::int, COALESCE(it.value->>'e', ''), rx_demonstracao_texto(it.value->>'n', 500), v_ap, now())
      ON CONFLICT (demonstracao_id, item) DO UPDATE SET escolha = EXCLUDED.escolha, nota = EXCLUDED.nota,
        aparelho = EXCLUDED.aparelho, atualizado_em = now();
    END LOOP;
    UPDATE demonstracoes SET ultimo_acesso = now() WHERE id = dm.id;
    IF COALESCE(p->>'enviar', '') = 'true' THEN
      SELECT jsonb_build_object('quero', count(*) FILTER (WHERE escolha = 'quero'), 'duvida', count(*) FILTER (WHERE escolha = 'duvida'),
               'nao_preciso', count(*) FILTER (WHERE escolha = 'nao_preciso'),
               'escolhas', COALESCE(jsonb_object_agg(item::text, jsonb_build_object('e', escolha, 'n', nota)), '{}'::jsonb))
        INTO v_cont FROM demonstracao_escopo WHERE demonstracao_id = dm.id;
      INSERT INTO demonstracao_envios (demonstracao_id, tipo, aparelho, conteudo) VALUES (dm.id, 'escopo', v_ap, v_cont);
      -- Um aviso a cada 10 minutos, no máximo (quem reenvia em seguida não repete o Telegram).
      IF dm.escopo_enviado_em IS NULL OR dm.escopo_enviado_em < now() - interval '10 minutes' THEN
        v_aviso := '📋 Demonstração: escopo enviado · ' || dm.clinica || ' (DEM-' || dm.id || '): ' || (v_cont->>'quero') || ' quero, '
          || (v_cont->>'duvida') || ' com dúvida, ' || (v_cont->>'nao_preciso') || ' não preciso.' || E'\nVeja na Central › Demonstrações.';
      END IF;
      UPDATE demonstracoes SET escopo_enviado_em = now() WHERE id = dm.id;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'enviado', true), 'avisar', v_aviso);
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true), 'avisar', '');
  END IF;

  -- conversar
  INSERT INTO demonstracao_envios (demonstracao_id, tipo, aparelho, conteudo)
  VALUES (dm.id, 'conversar', v_ap, jsonb_build_object('texto', rx_demonstracao_texto(p->>'texto', 500)));
  UPDATE demonstracoes SET ultimo_acesso = now() WHERE id = dm.id;
  IF dm.avisou_conversar_em IS NULL OR dm.avisou_conversar_em < now() - interval '6 hours' THEN
    v_aviso := '💬 Demonstração: quer conversar · ' || dm.clinica || ' (DEM-' || dm.id || ').' || E'\nVeja na Central › Demonstrações.';
    UPDATE demonstracoes SET avisou_conversar_em = now() WHERE id = dm.id;
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true), 'avisar', v_aviso);
END $$;

-- rx_pagamento_equipe: "Agenda › Horários › Pagamento" → "Agenda › Horários › Receber dos pacientes"
CREATE OR REPLACE FUNCTION rx_pagamento_equipe(p_cliente text, p_agendamento bigint, p_reservar boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE c record; a record; d jsonb; v_tel text;
BEGIN
  SELECT x.func_pagamento_link, x.fuso_horario, x.pagamento_texto,
         COALESCE(NULLIF(btrim(x.inbox_id_whatsapp), ''), NULLIF(btrim(x.inbox_id), '')) AS inbox_id INTO c
  FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  IF upper(btrim(COALESCE(c.func_pagamento_link, ''))) <> 'SIM' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'O link de pagamento está desligado. Ligue em Agenda › Horários › Receber dos pacientes.');
  END IF;
  SELECT g.id, g.status, g.servico, g.pago_em, g.inicio, g.pagamento_link_enviado_em, g.conversa_id, g.conta_id,
         g.telefone_paciente INTO a
  FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Consulta não encontrada.'); END IF;
  IF COALESCE(a.servico, '') = 'BLOQUEIO' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Horário bloqueado não tem link de pagamento.'); END IF;
  IF a.status <> 'confirmado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'A consulta está cancelada: o link não foi enviado.'); END IF;
  IF a.pago_em IS NOT NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta consulta já está paga.'); END IF;
  IF a.pagamento_link_enviado_em IS NOT NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O link desta consulta já foi enviado.'); END IF;
  IF a.inicio <= now() THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'A consulta já começou: o link não foi enviado.'); END IF;
  v_tel := regexp_replace(COALESCE(a.telefone_paciente, ''), '\D', '', 'g');
  IF a.conversa_id IS NULL AND rx_tel_chave(v_tel) IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'A consulta não tem um telefone válido do paciente: o link não foi enviado.');
  END IF;
  d := rx_pagamento_dados(p_cliente, p_agendamento, false);
  IF d IS NULL OR (d ->> 'modo' = 'fixo' AND d ->> 'link' IS NULL) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta consulta não tem link de pagamento: o médico está como "paga no consultório" ou não há link cadastrado.');
  END IF;
  IF p_reservar THEN
    UPDATE agendamentos SET pagamento_link_reservado_em = now()
    WHERE cliente_id = p_cliente AND id = p_agendamento AND pagamento_link_enviado_em IS NULL
      AND (pagamento_link_reservado_em IS NULL OR pagamento_link_reservado_em < now() - interval '2 minutes');
    IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O link desta consulta já está sendo enviado.'); END IF;
  END IF;
  RETURN jsonb_build_object('ok', true, 'id', a.id, 'inicio', a.inicio, 'modo', d ->> 'modo', 'link', d ->> 'link',
    'valor', (d ->> 'valor')::numeric,
    'texto', rx_pagamento_mensagem(a.inicio, c.fuso_horario, d ->> 'link', CASE WHEN d ->> 'modo' = 'asaas' THEN (d ->> 'valor')::numeric END, c.pagamento_texto),
    'conversa_id', a.conversa_id, 'conta_id', COALESCE(a.conta_id, 1), 'inbox_id', c.inbox_id,
    'telefone_full', v_tel, 'telefone_busca', right(v_tel, 8));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_pagamento_equipe: %', SQLERRM;
  RETURN jsonb_build_object('ok', false, 'mensagem', 'Não deu para preparar o link agora. Tente de novo em instantes.');
END $$;

-- rx_prosp_avisar_lead: "Central › Marketing › Leads" → "Central › Prospecção › Leads"
CREATE OR REPLACE FUNCTION rx_prosp_avisar_lead(l prosp_leads, p_tipo text, p_texto text)
 RETURNS void
 LANGUAGE plpgsql
AS $$
BEGIN
  IF p_tipo = '' OR COALESCE((rx_prosp_config('campanha', l.campanha_id) #>> ARRAY['ia', 'avisar', p_tipo])::boolean, true) THEN
    PERFORM rx_prosp_aviso(p_texto || ' Lead ' || l.id || ' (' || l.campanha_id || ' › ' || l.conjunto_id || COALESCE(' › ' || l.anuncio_id, '') || '). Veja na Central › Prospecção › Leads.');
  END IF;
END $$;

-- rx_prosp_envio_resultado: "Central › Marketing › Leads" → "Central › Prospecção › Leads"
CREATE OR REPLACE FUNCTION rx_prosp_envio_resultado(p_msg bigint, p_ok boolean, p_evolution_id text, p_jid text, p_erro text, p_status integer)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE m prosp_mensagens; l prosp_leads; n prosp_numeros; cfg jsonb; v_m int; v_falhas int; g prosp_regras; agora timestamptz := rx_prosp_agora();
BEGIN
  SELECT * INTO m FROM prosp_mensagens WHERE id = p_msg AND situacao = 'pendente' FOR UPDATE;
  IF m.id IS NULL THEN RETURN jsonb_build_object('ok', false); END IF;
  SELECT * INTO l FROM prosp_leads WHERE id = m.lead_id FOR UPDATE;
  SELECT * INTO n FROM prosp_numeros WHERE id = m.numero_id;
  cfg := rx_prosp_config('conjunto', m.conjunto_id);
  IF COALESCE(p_ok, false) THEN
    UPDATE prosp_mensagens SET situacao = 'enviada', evolution_id = left(COALESCE(p_evolution_id, ''), 120) WHERE id = m.id;
    IF n.token_aceito IS NULL THEN
      UPDATE prosp_numeros SET token_aceito = true, token_testado_em = now() WHERE id = n.id;
      PERFORM rx_prosp_aviso('✅ Prospecção: a Evolution aceitou o token da instância ' || n.instancia || ' no primeiro envio.');
    END IF;
    IF l.id IS NOT NULL AND m.autor IN ('disparo', 'followup') THEN
      v_m := l.mensagens_enviadas + 1;
      UPDATE prosp_leads SET mensagens_enviadas = v_m, situacao = CASE WHEN situacao = 'na_fila' THEN 'enviado' ELSE situacao END,
        enviada_em = COALESCE(enviada_em, agora), ultimo_contato_em = agora, tentativas = 0,
        jid = CASE WHEN jid = '' AND COALESCE(p_jid, '') ~ '^\d{10,15}@s\.whatsapp\.net$' THEN p_jid ELSE jid END,
        apagar_em = GREATEST(COALESCE(apagar_em, rx_prosp_hoje()), rx_prosp_hoje() + 90)
      WHERE id = l.id RETURNING * INTO l;
      UPDATE prosp_leads SET proximo_envio_em = rx_prosp_proximo_followup(l, v_m) WHERE id = l.id;
      INSERT INTO prosp_abordados (resumo, ultima, campanha_id) VALUES (rx_prosp_tel_resumo(l.telefone), rx_prosp_hoje(), l.campanha_id)
      ON CONFLICT (resumo) DO UPDATE SET ultima = EXCLUDED.ultima, campanha_id = EXCLUDED.campanha_id;
    ELSIF l.id IS NOT NULL THEN
      UPDATE prosp_leads SET ultimo_contato_em = agora WHERE id = l.id;
    END IF;
    RETURN jsonb_build_object('ok', true);
  END IF;
  -- sql/058 (M-08): sem resposta da Evolution (tempo esgotado, sem código HTTP) a mensagem pode ter saído. Fica "incerto":
  -- o lead não recebe mais nada sozinho (nem nova tentativa nem follow-up) até o Jean conferir, e o Telegram avisa.
  IF COALESCE(p_status, 0) = 0 AND COALESCE(p_erro, '') <> 'sem_whatsapp' AND m.autor IN ('disparo', 'followup') THEN
    UPDATE prosp_mensagens SET situacao = 'falhou', erro = 'incerto: sem resposta da Evolution' WHERE id = m.id;
    IF l.id IS NOT NULL THEN
      UPDATE prosp_leads SET proximo_envio_em = NULL WHERE id = l.id;
      -- Pode ter chegado: conta como "já recebeu" (60 dias entre campanhas e o SAIR depois do prazo valem).
      INSERT INTO prosp_abordados (resumo, ultima, campanha_id) VALUES (rx_prosp_tel_resumo(l.telefone), rx_prosp_hoje(), l.campanha_id)
      ON CONFLICT (resumo) DO UPDATE SET ultima = EXCLUDED.ultima, campanha_id = EXCLUDED.campanha_id;
    END IF;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: a Evolution não respondeu a um envio (pode ter saído). O lead ' || COALESCE(l.id, '?')
                           || ' não recebe mais nada sozinho; confira no celular do número e veja na Central › Prospecção › Leads.');
    RETURN jsonb_build_object('ok', false, 'incerto', true);
  END IF;
  UPDATE prosp_mensagens SET situacao = 'falhou', erro = left(COALESCE(NULLIF(p_erro, ''), 'falhou'), 80) WHERE id = m.id;
  IF p_status IN (401, 403) THEN
    -- Token da instância recusado: o número para de enviar e o Jean decide (a alternativa da DEC-071: o 54 envia).
    UPDATE prosp_numeros SET token_aceito = false, token_testado_em = now(), ligado = false WHERE id = n.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: a Evolution RECUSOU o token da instância ' || n.instancia || ' (HTTP ' || p_status || '). O número foi pausado; nada sai por ele até decidir a alternativa (DEC-071).');
    RETURN jsonb_build_object('ok', false);
  END IF;
  IF l.id IS NOT NULL AND p_erro = 'sem_whatsapp' AND m.autor = 'disparo' THEN
    UPDATE prosp_leads SET situacao = 'sem_whatsapp', motivo = 'número sem WhatsApp', proximo_envio_em = NULL WHERE id = l.id;
  ELSIF l.id IS NOT NULL AND m.autor IN ('disparo', 'followup') THEN
    UPDATE prosp_leads SET tentativas = tentativas + 1,
      situacao = CASE WHEN m.autor = 'disparo' AND tentativas + 1 > (cfg #>> '{entrega,tentativas}')::int THEN 'falhou' ELSE situacao END,
      proximo_envio_em = CASE WHEN tentativas + 1 > (cfg #>> '{entrega,tentativas}')::int THEN NULL
                              ELSE (rx_prosp_somar_dias_uteis(rx_prosp_hoje(), GREATEST(1, COALESCE((cfg #>> '{entrega,intervalo_tentativa_dias}')::int, 1))) + time '09:00')
                                   AT TIME ZONE COALESCE(cfg #>> '{entrega,fuso}', 'America/Sao_Paulo') END
    WHERE id = l.id;
  END IF;
  -- Falhas seguidas no conjunto (regra fixa "fixa_falhas" e as do Jean com a mesma métrica): pausa o conjunto.
  SELECT count(*) INTO v_falhas FROM (
    SELECT situacao, sum(CASE WHEN situacao = 'enviada' THEN 1 ELSE 0 END) OVER (ORDER BY id DESC) AS boas
      FROM prosp_mensagens WHERE conjunto_id = m.conjunto_id AND direcao = 'saiu' AND situacao IN ('enviada', 'falhou') AND erro <> 'sem_whatsapp') x
   WHERE boas = 0;
  FOR g IN SELECT * FROM prosp_regras WHERE ligada AND metrica = 'falhas_seguidas' AND nivel = 'conjunto' AND alvo_id IN ('', m.conjunto_id) ORDER BY fixa DESC, id LOOP
    IF v_falhas > g.valor THEN PERFORM rx_prosp_pausar_conjunto(m.conjunto_id, g.id, v_falhas, v_falhas || ' falhas seguidas no envio'); EXIT; END IF;
  END LOOP;
  RETURN jsonb_build_object('ok', false);
END $$;

-- rx_prosp_lote: "Central › Marketing › Leads" → "Central › Prospecção › Leads"
CREATE OR REPLACE FUNCTION rx_prosp_lote()
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  t jsonb := rx_prosp_travas(); agora timestamptz := rx_prosp_agora(); v_hoje date := rx_prosp_hoje(); n prosp_numeros; j prosp_conjuntos;
  l prosp_leads; cfg jsonb; camp jsonb; en jsonb; an jsonb; v_token text; v_teto int; v_texto text; v_autor text; v_msg bigint;
  v_anuncio text; v_versao int; out jsonb := '[]'; v_ini timestamptz := (v_hoje::timestamp AT TIME ZONE 'America/Sao_Paulo'); v_excl text; v_pausa int; ct record;
BEGIN
  -- Reserva que o 51 não devolveu em 15 minutos (caiu no meio): sql/058 (M-08), envio incerto. Não se repete sozinho: o
  -- lead para de receber até o Jean conferir no celular do número (Central › Leads), e o Telegram avisa.
  WITH incertas AS (
    UPDATE prosp_mensagens SET situacao = 'falhou', erro = 'incerto: sem resposta do 51'
     WHERE situacao = 'pendente' AND criada_em < agora - interval '15 minutes' RETURNING lead_id)
  UPDATE prosp_leads SET proximo_envio_em = NULL WHERE id IN (SELECT lead_id FROM incertas WHERE lead_id IS NOT NULL);
  IF FOUND THEN
    PERFORM rx_prosp_aviso('⚠️ Prospecção: um envio ficou sem resposta do workflow 51 (pode ter saído). O lead não recebe mais nada sozinho; confira no celular do número e veja na Central › Prospecção › Leads.');
  END IF;
  IF NOT rx_prosp_disparo_liberado() THEN RETURN out; END IF;
  FOR n IN SELECT * FROM prosp_numeros WHERE situacao = 'conectado' AND ligado AND token_aceito IS DISTINCT FROM false
             AND instancia ~ '^prospec-[a-z0-9-]{2,30}$' AND (proximo_envio_em IS NULL OR proximo_envio_em <= agora) ORDER BY id FOR UPDATE SKIP LOCKED LOOP
    SELECT token INTO v_token FROM prosp_numeros_segredos WHERE numero_id = n.id;
    CONTINUE WHEN COALESCE(v_token, '') = '';
    -- Tetos do número: o do aquecimento (10, 20, 30, 40) e o próprio, nunca acima de 40 por dia e 10 por hora.
    v_teto := rx_prosp_teto_numero(n);
    CONTINUE WHEN rx_prosp_contam(n.id, NULL, NULL, v_ini) >= v_teto OR rx_prosp_contam(n.id, NULL, NULL, agora - interval '1 hour') >= (t->>'teto_numero_hora')::int;
    <<conjuntos>>
    FOR j IN SELECT cj.* FROM prosp_conjuntos cj JOIN prosp_campanhas ca ON ca.id = cj.campanha_id
              WHERE cj.numero_id = n.id AND cj.situacao = 'ativo' AND ca.situacao = 'ativa'
              ORDER BY rx_prosp_contam(NULL, cj.id, NULL, v_ini), cj.id LOOP
      cfg := rx_prosp_config('conjunto', j.id); camp := rx_prosp_config('campanha', j.campanha_id); en := cfg->'entrega';
      CONTINUE WHEN cfg IS NULL OR camp IS NULL;
      CONTINUE WHEN COALESCE(camp->>'inicio', '') <> '' AND v_hoje < (camp->>'inicio')::date;
      CONTINUE WHEN COALESCE(camp->>'fim', '') <> '' AND v_hoje > (camp->>'fim')::date;
      CONTINUE WHEN NOT rx_prosp_na_janela(en, agora);
      CONTINUE WHEN rx_prosp_contam(NULL, j.id, NULL, v_ini) >= LEAST(COALESCE(j.teto_reduzido, (en->>'teto_dia')::int), (en->>'teto_dia')::int);
      CONTINUE WHEN rx_prosp_contam(NULL, NULL, j.campanha_id, v_ini) >= (camp->>'orcamento_msgs_dia')::int;
      CONTINUE WHEN (camp->>'limite_total')::int > 0 AND rx_prosp_contam(NULL, NULL, j.campanha_id, NULL) >= (camp->>'limite_total')::int;
      v_texto := NULL;
      -- 1) Follow-up vencido (mesmo número, mesmo anúncio e versão; o anúncio continua ativo).
      FOR l IN SELECT x.* FROM prosp_leads x JOIN prosp_anuncios a ON a.id = x.anuncio_id AND a.situacao = 'ativo'
                WHERE x.conjunto_id = j.id AND x.numero_id = n.id AND x.situacao = 'enviado' AND x.mensagens_enviadas >= 1
                  AND x.proximo_envio_em <= agora
                  -- sql/058 (M-08): nunca com mensagem pendente ou de envio incerto
                  AND NOT EXISTS (SELECT 1 FROM prosp_mensagens pm WHERE pm.lead_id = x.id AND pm.direcao = 'saiu'
                                   AND (pm.situacao = 'pendente' OR pm.erro LIKE 'incerto%'))
                  ORDER BY x.proximo_envio_em LIMIT 3 FOR UPDATE OF x SKIP LOCKED LOOP
        v_excl := rx_prosp_tel_excluido(l.telefone);
        IF v_excl IS NOT NULL THEN UPDATE prosp_leads SET proximo_envio_em = NULL, motivo = v_excl WHERE id = l.id; CONTINUE; END IF;
        an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
        IF an->'followups'->(l.mensagens_enviadas - 1) IS NULL OR l.mensagens_enviadas >= LEAST((cfg #>> '{frequencia,max_mensagens}')::int, (t->>'frequencia_max')::int) THEN
          UPDATE prosp_leads SET proximo_envio_em = NULL WHERE id = l.id; CONTINUE;
        END IF;
        v_texto := rx_prosp_preencher(an->'followups'->(l.mensagens_enviadas - 1)->>'texto', l, camp->>'marca');
        v_autor := 'followup'; v_anuncio := l.anuncio_id; v_versao := l.anuncio_versao;
        EXIT;
      END LOOP;
      -- 2) Lead novo da fila (pontuação ou sorteio), conferido de novo contra o "não contatar", clientes e outra campanha.
      IF v_texto IS NULL THEN
        FOR l IN SELECT x.* FROM prosp_leads x WHERE x.conjunto_id = j.id AND x.situacao = 'na_fila' AND (x.proximo_envio_em IS NULL OR x.proximo_envio_em <= agora)
                    AND NOT EXISTS (SELECT 1 FROM prosp_mensagens pm WHERE pm.lead_id = x.id AND pm.direcao = 'saiu'
                                     AND (pm.situacao = 'pendente' OR pm.erro LIKE 'incerto%'))   -- sql/058 (M-08)
                  ORDER BY CASE WHEN en->>'ordem' = 'sorteio' THEN random() * 100 ELSE 100 - x.pontos END, x.criado_em LIMIT 5 FOR UPDATE SKIP LOCKED LOOP
          v_excl := rx_prosp_tel_excluido(l.telefone);
          IF v_excl IS NULL AND rx_prosp_fora_da_saude(l.nome, l.categoria) THEN v_excl := 'fora_da_saude'; END IF;   -- sql/058 (#149)
          IF v_excl IS NULL AND EXISTS (SELECT 1 FROM prosp_abordados WHERE resumo = rx_prosp_tel_resumo(l.telefone) AND campanha_id <> l.campanha_id
                                         AND ultima > v_hoje - (cfg #>> '{exclusoes,outra_campanha_dias}')::int) THEN v_excl := 'abordado'; END IF;
          IF v_excl IS NOT NULL THEN UPDATE prosp_leads SET situacao = 'descartado', motivo = v_excl WHERE id = l.id; CONTINUE; END IF;
          v_anuncio := rx_prosp_sortear_anuncio(j.id);
          IF v_anuncio IS NULL THEN EXIT; END IF;   -- conjunto sem anúncio ativo: passa para o próximo conjunto
          SELECT versao INTO v_versao FROM prosp_anuncios WHERE id = v_anuncio;
          an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = v_anuncio AND versao = v_versao);
          UPDATE prosp_leads SET anuncio_id = v_anuncio, anuncio_versao = v_versao, numero_id = n.id WHERE id = l.id RETURNING * INTO l;
          v_texto := rx_prosp_preencher(an->>'abordagem', l, camp->>'marca'); v_autor := 'disparo';
          EXIT;
        END LOOP;
      END IF;
      -- 3) sql/036 (DEC-088): um contato disponível dos públicos do conjunto (pontuação ou sorteio). Tudo é conferido de
      --    novo aqui: público ativo e do fuso da entrega, prazo do contato, "não contatar", clientes, demonstração e mini
      --    teste, órgãos públicos e os dias do conjunto desde a última abordagem. O lead nasce agora; o telefone é único,
      --    então se outro conjunto pegou o mesmo contato, este pula (o mesmo contato nunca fica em dois conjuntos).
      IF v_texto IS NULL THEN
        v_anuncio := rx_prosp_sortear_anuncio(j.id);
        IF v_anuncio IS NOT NULL THEN
          FOR ct IN SELECT c.*, pc.publico_id, pc.busca_id FROM prosp_publico_contatos pc
                      JOIN prosp_contatos c ON c.id = pc.contato_id
                      JOIN prosp_publicos p ON p.id = pc.publico_id AND p.situacao = 'ativo'
                     WHERE pc.selecionado AND pc.publico_id IN (SELECT jsonb_array_elements_text(COALESCE(cfg->'publicos', '[]')))
                       AND rx_prosp_fuso_grupo(rx_prosp_config('publico', p.id)->>'fuso') = rx_prosp_fuso_grupo(en->>'fuso')
                       AND c.apagar_em > v_hoje
                       AND NOT EXISTS (SELECT 1 FROM prosp_leads x WHERE x.telefone = c.telefone OR (c.place_id IS NOT NULL AND x.place_id = c.place_id))
                       AND NOT EXISTS (SELECT 1 FROM prosp_abordados a WHERE a.resumo = rx_prosp_tel_resumo(c.telefone)
                                        AND a.ultima > v_hoje - GREATEST((cfg #>> '{exclusoes,outra_campanha_dias}')::int, (t->>'outra_campanha_dias_min')::int))
                     ORDER BY CASE WHEN en->>'ordem' = 'sorteio' THEN random() * 100 ELSE 100 - c.pontos END, c.encontrado_em
                     LIMIT 5 FOR UPDATE OF pc SKIP LOCKED LOOP
            v_excl := rx_prosp_tel_excluido(ct.telefone);
            IF v_excl IS NULL AND rx_prosp_orgao_publico(ct.nome, ct.categoria) THEN v_excl := 'orgao_publico'; END IF;
            IF v_excl IS NULL AND rx_prosp_fora_da_saude(ct.nome, ct.categoria) THEN v_excl := 'fora_da_saude'; END IF;   -- sql/058 (#149)
            IF v_excl IS NOT NULL THEN   -- bloqueado para sempre: sai da seleção deste público (aparece como bloqueado)
              UPDATE prosp_publico_contatos SET selecionado = false, mudou_em = agora WHERE publico_id = ct.publico_id AND contato_id = ct.id;
              CONTINUE;
            END IF;
            SELECT versao INTO v_versao FROM prosp_anuncios WHERE id = v_anuncio;
            INSERT INTO prosp_leads (id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, busca_id, publico_id, place_id, nome, telefone,
                                     cidade, bairro, nicho, nota, avaliacoes, categoria, pontos, situacao, numero_revisar, origem_telefone, criado_em, apagar_em)
            VALUES (rx_prosp_codigo_lead(), j.campanha_id, j.id, v_anuncio, v_versao, n.id, ct.busca_id, ct.publico_id, ct.place_id, ct.nome, ct.telefone,
                    ct.cidade, ct.bairro, ct.nicho, ct.nota, ct.avaliacoes, ct.categoria, ct.pontos, 'na_fila', ct.numero_revisar, ct.origem_telefone, agora, ct.apagar_em)
            ON CONFLICT DO NOTHING RETURNING * INTO l;
            CONTINUE WHEN l.id IS NULL;
            an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = v_anuncio AND versao = v_versao);
            v_texto := rx_prosp_preencher(an->>'abordagem', l, camp->>'marca'); v_autor := 'disparo';
            EXIT;
          END LOOP;
        END IF;
      END IF;
      CONTINUE WHEN v_texto IS NULL OR v_texto = '';
      v_texto := left(v_texto || E'\n\n' || btrim(an->>'texto_saida'), (t->>'mensagem_max')::int + 200);
      INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, direcao, autor, dia, hora, nicho, cidade,
                                   texto, situacao, criada_em)
      VALUES (l.id, l.campanha_id, l.conjunto_id, v_anuncio, v_versao, n.id, 'saiu', v_autor, v_hoje, extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'),
              l.nicho, l.cidade, v_texto, 'pendente', agora)
      RETURNING id INTO v_msg;
      -- Pausa: dentro do lote, 20 a 40 segundos; no fim do lote, a pausa sorteada do conjunto (nunca menos que a trava).
      IF j.rodada_enviadas + 1 < (en->>'lote')::int THEN
        UPDATE prosp_conjuntos SET rodada_enviadas = rodada_enviadas + 1 WHERE id = j.id; v_pausa := 20 + floor(random() * 21)::int;
      ELSE
        UPDATE prosp_conjuntos SET rodada_enviadas = 0 WHERE id = j.id;
        v_pausa := GREATEST((t->>'pausa_min_s')::int, (en->>'pausa_min_s')::int + floor(random() * GREATEST(0, (en->>'pausa_max_s')::int - (en->>'pausa_min_s')::int + 1))::int);
      END IF;
      UPDATE prosp_numeros SET proximo_envio_em = agora + make_interval(secs => v_pausa) WHERE id = n.id;
      out := out || jsonb_build_object('msg_id', v_msg, 'instancia', n.instancia, 'token', v_token, 'texto', v_texto,
        'numero', CASE WHEN l.jid <> '' THEN split_part(l.jid, '@', 1) ELSE l.telefone END, 'conferir', l.jid = '');
      EXIT conjuntos;
    END LOOP;
  END LOOP;
  RETURN out;
END $$;

-- rx_prosp_numero_mudar: "Central › Números de WhatsApp" → "Central › Prospecção › Números"
CREATE OR REPLACE FUNCTION rx_prosp_numero_mudar(p_numero integer, p_situacao text, p_estado text)
 RETURNS text
 LANGUAGE plpgsql
AS $$
DECLARE n prosp_numeros; v_pausados int := 0;
BEGIN
  SELECT * INTO n FROM prosp_numeros WHERE id = p_numero FOR UPDATE;
  IF n.id IS NULL THEN RETURN ''; END IF;
  UPDATE prosp_numeros SET estado_evolution = left(COALESCE(p_estado, estado_evolution), 30), verificado_em = now() WHERE id = n.id;
  IF p_situacao IS NULL OR p_situacao = '' OR p_situacao = n.situacao THEN RETURN n.situacao; END IF;
  UPDATE prosp_numeros SET situacao = p_situacao, situacao_desde = now(),
    -- aquecimento: começa na primeira conexão; recomeça se ficou fora mais que o prazo da trava
    aquecimento_inicio = CASE WHEN p_situacao = 'conectado' AND (aquecimento_inicio IS NULL
                                OR (n.situacao IN ('desconectado', 'banido') AND n.situacao_desde < now() - make_interval(days => (rx_prosp_travas()->>'aquecimento_recomeca_dias')::int)))
                              THEN rx_central_hoje() ELSE aquecimento_inicio END,
    ligado = CASE WHEN p_situacao <> 'conectado' THEN false ELSE ligado END,
    apagado_em = CASE WHEN p_situacao = 'apagado' THEN now() ELSE apagado_em END
  WHERE id = n.id;
  IF n.situacao = 'conectado' AND p_situacao <> 'conectado' THEN
    WITH x AS (UPDATE prosp_conjuntos SET situacao = 'pausado', pausa_motivo = 'número ' || n.instancia || ' ' || p_situacao, atualizado_em = now()
                WHERE numero_id = n.id AND situacao = 'ativo' RETURNING id)
    SELECT count(*) INTO v_pausados FROM x;
    INSERT INTO prosp_regras_disparos (regra_id, alvo_id, acao)
    SELECT id, n.instancia, 'pausou ' || v_pausados || ' conjunto(s)' FROM prosp_regras WHERE codigo = 'fixa_numero_caiu';
    PERFORM rx_prosp_aviso('📵 Prospecção: o número ' || n.instancia || ' ficou ' || replace(p_situacao, '_', ' ') || '. '
      || v_pausados || ' conjunto(s) pausado(s) sozinho(s). Veja na Central › Prospecção › Números.');
  ELSIF p_situacao = 'conectado' THEN
    PERFORM rx_prosp_aviso('📱 Prospecção: o número ' || n.instancia || ' está conectado. Ele começa pausado; ligue na Central quando quiser.');
  END IF;
  RETURN p_situacao;
END $$;

-- rx_prosp_pausar_conjunto: "Central › Marketing." → "Central › Prospecção."
CREATE OR REPLACE FUNCTION rx_prosp_pausar_conjunto(p_conjunto text, p_regra integer, p_medido numeric, p_motivo text)
 RETURNS void
 LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE prosp_conjuntos SET situacao = 'pausado', pausa_motivo = left(p_motivo, 120), atualizado_em = now() WHERE id = p_conjunto AND situacao = 'ativo';
  IF FOUND THEN
    INSERT INTO prosp_regras_disparos (regra_id, alvo_id, medido, acao) VALUES (p_regra, p_conjunto, p_medido, 'pausou o conjunto');
    PERFORM rx_prosp_aviso('⏸️ Prospecção: conjunto ' || p_conjunto || ' pausado sozinho (' || p_motivo || '). Veja na Central › Prospecção.');
  END IF;
END $$;
