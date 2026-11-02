-- sql/086: excluir uma clínica pela Central, marcar uma clínica como teste, o e-mail de entrada do dono, a modalidade da
-- clínica de teste e a origem da campanha na contratação (pedidos do Jean de 01/11/2026, PJ-24 a PJ-28 e PJ-38; DEC-190).
-- O que é:
--   1) cadastro.origem_campanha: de onde veio quem contratou pelo anúncio (utm_source / utm_medium / utm_campaign, ou
--      "google / cpc" com o gclid), gravada pelo workflow 20. Só a origem: nunca o gclid nem o endereço inteiro;
--   2) rx_central_clinicas: as ações novas da Central sobre uma clínica, pela mesma sessão (o workflow 04 manda estas ações
--      para cá, como faz com a rx_central_extra):
--      - cliente_excluir (nível 3, o nome da clínica):
--        · clínica de teste (interna = SIM): apaga na hora o que é do banco (rx_clinica_apagar, a FAQ do onboarding, a
--          conta do painel, as sessões, os aparelhos, a foto e os pedidos ao Asaas que ainda não saíram) e marca o cadastro
--          como "Excluir agora". O workflow 31, na rodada das 8h10, apaga o que fica fora do banco pelo mesmo caminho do
--          "apagar_dados" (a instância da Evolution, os contatos e as caixas do Chatwoot) e depois tira a linha do cadastro
--          (rx_clinica_teste_remover). Se a clínica de teste tem cliente no Asaas (sandbox), ele é apagado pela fila da
--          Central (o 31, a cada 15 minutos);
--        · clínica de verdade: não apaga na hora (LGPD e Termos): encerra o contrato hoje (cancelar_em = hoje; o 31
--          encerra na rodada das 8h10) e os dados de atendimento saem 15 dias depois, como no cancelamento agendado. O
--          cadastro e o aceite ficam 5 anos (DEC-168). A clínica recebe o e-mail do encerramento;
--      - cliente_excluir_lote (nível 3, digitar "EXCLUIR" e o número de clínicas): só clínicas de teste, até 50;
--      - cliente_marcar_teste (nível 3, o nome da clínica): só para quem nunca pagou (sem "Último pagamento", sem
--        pagamento registrado fora do Asaas, sem cobrança paga na foto do Asaas e sem "recebido em dinheiro"). Ela sai dos
--        números (a mesma marca "interna" de sempre) e passa a poder ser excluída na hora;
--      - cliente_editar_login (nível 3, o nome da clínica): troca o e-mail de entrada do dono no painel; as sessões e os
--        aparelhos lembrados dele saem; o aviso vai ao e-mail antigo e, em cópia, ao novo (o 04 manda o cc do banco);
--      - cliente_editar_modalidade (nível 1): só na clínica de teste (teste ou contratado), para simular as duas telas;
--   3) rx_clinica_teste_remover: o 31 chama depois do "apagar_dados" de uma clínica de teste; tira a linha do cadastro;
--   4) rx_central_niveis copiada do sql/059, com os níveis das ações novas (a Central mostra a confirmação certa).
-- Quem usa: workflows 04 (Executar ação), 20 (origem_campanha) e 31 (Ler cadastros, Decidir e "Tirar clínica de teste").
-- Pode rodar de novo: ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a origem da campanha
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS origem_campanha text NOT NULL DEFAULT '';   -- utm_source / utm_medium / utm_campaign (PJ-38)
COMMENT ON COLUMN cadastro.origem_campanha IS 'De onde veio quem contratou pelo anúncio: "utm_source / utm_medium / utm_campaign" (ou "google / cpc" quando chegou com o gclid), gravada pelo workflow 20 (sql/086, PJ-38, DEC-190). Nunca o gclid nem o endereço. Vazio: sem campanha.';

-- ============================================================ 2) "nunca pagou"
-- Sem "Último pagamento" (Asaas), sem pagamento fora do Asaas (combinados, sql/084), sem cobrança paga na foto do Asaas e
-- sem pedido de "recebido em dinheiro". Usada no "É uma clínica de teste" (PJ-26).
CREATE OR REPLACE FUNCTION rx_clinica_nunca_pagou(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_central_dia(c.asaas_ultimo_pagamento) IS NULL
     AND NOT EXISTS (SELECT 1 FROM combinados_comerciais k WHERE k.cliente_id = c.cliente_id AND k.tipo = 'pagamento_fora_asaas')
     AND NOT EXISTS (SELECT 1 FROM asaas_fotos f, jsonb_array_elements(CASE WHEN jsonb_typeof(f.cobrancas) = 'array' THEN f.cobrancas ELSE '[]' END) x
                      WHERE f.cliente_id = c.cliente_id
                        AND (COALESCE(x->>'pago_em', '') <> '' OR upper(COALESCE(x->>'status', '')) IN ('RECEIVED', 'CONFIRMED', 'RECEIVED_IN_CASH')))
     AND NOT EXISTS (SELECT 1 FROM central_pedidos_asaas p WHERE p.cliente_id = c.cliente_id AND p.tipo = 'receber_dinheiro');
$$;
COMMENT ON FUNCTION rx_clinica_nunca_pagou(cadastro) IS 'A clínica nunca pagou nada (Asaas, Pix fora do Asaas ou dinheiro). Só quem nunca pagou pode ser marcada como teste pela Central (sql/086, PJ-26, DEC-190).';

-- ============================================================ 3) apagar já o que é do banco (clínica de teste)
-- Apaga os dados da clínica de teste que estão no banco e marca o cadastro como "Excluir agora". O que fica fora do banco
-- (Evolution e Chatwoot) sai pelo 31; a linha do cadastro sai depois disso (rx_clinica_teste_remover).
CREATE OR REPLACE FUNCTION rx_clinica_teste_apagar_ja(c cadastro, p_sessao bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb; n int; v_ped bigint;
BEGIN
  IF btrim(COALESCE(c.interna, '')) <> 'SIM' THEN RAISE EXCEPTION 'Só a clínica de teste é apagada na hora.'; END IF;
  r := rx_clinica_apagar(c.cliente_id)::jsonb;
  DELETE FROM faq WHERE left(categoria, length('onb-' || c.cliente_id || '-')) = 'onb-' || c.cliente_id || '-';
  GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('faq', n);
  -- o painel: sessões, aparelhos lembrados, desafios e a conta (dono e equipe)
  UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
  DELETE FROM painel_aparelhos a USING painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = c.cliente_id;
  DELETE FROM painel_desafios z USING painel_usuarios u WHERE u.id = z.usuario_id AND u.cliente_id = c.cliente_id;
  DELETE FROM painel_usuarios WHERE cliente_id = c.cliente_id;
  GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('usuarios_painel', n);
  -- o Asaas: a foto, os pedidos que ainda não saíram e, se houver, o cliente do sandbox (apaga também as assinaturas dele)
  DELETE FROM asaas_fotos WHERE cliente_id = c.cliente_id;
  DELETE FROM central_pedidos_asaas WHERE cliente_id = c.cliente_id AND status = 'pendente';
  IF rx_asaas_id_ok(btrim(COALESCE(c.asaas_cliente_id, ''))) THEN
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'apagar_cliente', 'DELETE', '/customers/' || btrim(c.asaas_cliente_id), '{}', '{}',
               'Clínica de teste excluída pela Central', p_sessao);
    r := r || jsonb_build_object('pedido_asaas', v_ped);
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Excluir agora', 'ativo', 'NAO',
    'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')));
  RETURN r;
END $$;
COMMENT ON FUNCTION rx_clinica_teste_apagar_ja(cadastro, bigint) IS 'Apaga na hora os dados de uma clínica de teste que estão no banco e marca "Excluir agora" para o 31 terminar fora do banco (sql/086, PJ-24, DEC-190). Só para interna = SIM.';

-- O 31 chama depois do "apagar_dados" (Limpar cadastro): tira a linha da clínica de teste. Clínica de verdade nunca sai
-- daqui (o cadastro dela fica 5 anos, DEC-168).
CREATE OR REPLACE FUNCTION rx_clinica_teste_remover(p_cliente_id text) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  DELETE FROM cadastro WHERE cliente_id = COALESCE(p_cliente_id, '') AND btrim(COALESCE(interna, '')) = 'SIM' AND btrim(status) = 'Dados apagados';
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_clinica_teste_remover(text) IS 'Tira do cadastro a clínica de teste já apagada pelo 31 (sql/086, PJ-24, DEC-190). Clínica de verdade nunca sai.';

-- ============================================================ 4) as ações novas da Central
CREATE OR REPLACE FUNCTION rx_central_clinicas(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        c cadastro; r jsonb; v_nome text; v_id bigint; v_res jsonb; v_email jsonb; v_novo text; v_antigo text; u painel_usuarios;
        v_ids text[]; v_nivel int; n int := 0; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
        v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF p_acao NOT IN ('cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste', 'cliente_editar_login', 'cliente_editar_modalidade') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  -- A chave de sempre da situação da clínica (Ajustes da Central); a modalidade e o login são do Cadastro.
  IF rx_central_cfg(CASE WHEN p_acao IN ('cliente_editar_login', 'cliente_editar_modalidade') THEN 'editar_empresa' ELSE 'editar_situacao' END) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true,
      'chave', CASE WHEN p_acao IN ('cliente_editar_login', 'cliente_editar_modalidade') THEN 'editar_empresa' ELSE 'editar_situacao' END, 'mensagem', 'Edição desligada.'));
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
      PERFORM rx_clinica_teste_apagar_ja(c, v_sessao);
      n := n + 1;
    END LOOP;
    v_id := rx_central_registrar('clinicas_teste_excluidas', jsonb_build_object('clientes', to_jsonb(v_ids), 'quantas', n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluidas', n,
        'mensagem', CASE WHEN n = 1 THEN '1 clínica de teste excluída.' ELSE n || ' clínicas de teste excluídas.' END
          || ' O WhatsApp e o Chatwoot delas saem na rodada das 8h10.'),
      'telegram', '🗑️ Central RXSync: ' || n || ' clínica(s) de teste excluída(s) (' || array_to_string(v_ids, ', ') || ').');
  END IF;

  -- ---- uma clínica
  SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  v_nome := rx_central_nome(c);
  v_nivel := (rx_central_niveis() #>> ARRAY['acoes', p_acao])::int;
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
      v_res := rx_clinica_teste_apagar_ja(c, v_sessao);
      v_id := rx_central_registrar('clinica_teste_excluida', jsonb_build_object('cliente_id', c.cliente_id), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluida', true,
          'mensagem', 'Clínica de teste excluída. O WhatsApp e o Chatwoot dela saem na rodada das 8h10.'),
        'telegram', '🗑️ Central RXSync: clínica de teste ' || v_nome || ' (' || c.cliente_id || ') excluída.');
    END IF;
    -- clínica de verdade: encerra o contrato hoje; os dados saem em 15 dias (cláusula 19.3)
    IF btrim(COALESCE(c.status, '')) = 'Cancelado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O contrato desta clínica já foi encerrado. Os dados saem 15 dias depois do encerramento.'));
    END IF;
    IF length(btrim(COALESCE(d->>'motivo', ''))) < 5 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo (5 letras ou mais).'));
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', v_hoje::text, 'atualizado_em', v_agora));
    v_email := rx_central_email(c, 'Encerramento da assinatura RXSync',
      '<p>A assinatura de <strong>' || rx_html(v_nome) || '</strong> foi encerrada hoje, <strong>' || to_char(v_hoje, 'DD/MM/YYYY') || '</strong>.</p>'
      || '<p>A assistente para de atender ainda hoje. Os dados de atendimento (agenda, pacientes e conversas) são apagados em 15 dias, '
      || 'em <strong>' || to_char(v_hoje + 15, 'DD/MM/YYYY') || '</strong>. O cadastro e o aceite dos Termos ficam guardados por 5 anos, como a lei pede.</p>');
    v_id := rx_central_registrar('cancelamento_hoje', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('cancelar_em', c.cancelar_em),
              'depois', jsonb_build_object('cancelar_em', v_hoje::text), 'motivo', left(btrim(d->>'motivo'), 300)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'encerrada', true,
        'mensagem', 'Contrato encerrado hoje. A assistente para na rodada das 8h10 e os dados saem em ' || to_char(v_hoje + 15, 'DD/MM/YYYY') || '.'),
      'email_clinica', v_email,
      'telegram', '🛑 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') encerrada hoje pela Central (o 31 executa; dados saem em '
        || to_char(v_hoje + 15, 'DD/MM/YYYY') || ').');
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
      'telegram', '🧪 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') marcada como clínica de teste.');
  END IF;

  IF p_acao = 'cliente_editar_login' THEN
    v_novo := lower(btrim(COALESCE(d->>'email', '')));
    IF v_novo !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' OR length(v_novo) > 200 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'E-mail inválido.'));
    END IF;
    SELECT * INTO u FROM painel_usuarios WHERE cliente_id = c.cliente_id AND papel = 'dono' ORDER BY id LIMIT 1;
    IF u.id IS NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica ainda não tem conta no painel (ela nasce no go-live).'));
    END IF;
    IF u.email = v_novo THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este já é o e-mail de entrada.')); END IF;
    IF EXISTS (SELECT 1 FROM painel_usuarios WHERE email = v_novo) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail já entra em outro painel.'));
    END IF;
    v_antigo := u.email;
    UPDATE painel_usuarios SET email = v_novo WHERE id = u.id;
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE usuario_id = u.id AND encerrada_em IS NULL;
    DELETE FROM painel_aparelhos WHERE usuario_id = u.id;
    UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = u.id AND usado_em IS NULL;
    v_email := rx_central_email(c, 'O e-mail de entrada no Painel RXSync mudou',
      '<p>O e-mail de entrada do painel de <strong>' || rx_html(v_nome) || '</strong> mudou de <strong>' || rx_html(v_antigo)
      || '</strong> para <strong>' || rx_html(v_novo) || '</strong>, a pedido da clínica.</p>'
      || '<p>A senha continua a mesma. Os aparelhos lembrados saíram: entre de novo com o e-mail novo. Se você não pediu esta troca, responda este e-mail.</p>');
    -- o aviso vai ao e-mail antigo (para) e ao novo (cópia); o 04 manda os dois como vieram do banco
    IF v_email IS NOT NULL THEN v_email := v_email || jsonb_build_object('para', v_antigo, 'cc', v_novo); END IF;
    v_id := rx_central_registrar('login_dono_trocado', jsonb_build_object('cliente_id', c.cliente_id), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'E-mail de entrada trocado. O aviso vai ao e-mail antigo e ao novo.'),
      'email_clinica', v_email,
      'telegram', '🔑 Central RXSync: e-mail de entrada do painel de ' || v_nome || ' (' || c.cliente_id || ') trocado.');
  END IF;

  -- cliente_editar_modalidade: só a clínica de teste (simular o teste grátis e a contratada)
  IF btrim(COALESCE(c.interna, '')) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A modalidade só muda na clínica de teste.'));
  END IF;
  IF COALESCE(d->>'modalidade', '') NOT IN ('teste', 'contratado') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Modalidade: teste ou contratado.'));
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'modalidade', d->>'modalidade', 'atualizado_em', v_agora));
  v_id := rx_central_registrar('modalidade_trocada', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('modalidade', c.modalidade),
            'depois', jsonb_build_object('modalidade', d->>'modalidade')), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'mensagem', 'Modalidade trocada.'));
END $$;
COMMENT ON FUNCTION rx_central_clinicas(text, text, jsonb, text, text) IS 'Ações novas da Central sobre uma clínica (sql/086, PJ-24 a PJ-28, DEC-190): excluir (na hora, só a de teste; a de verdade encerra hoje), excluir várias de teste, marcar como teste (só quem nunca pagou), o e-mail de entrada do dono e a modalidade da clínica de teste. Quem usa: workflow 04.';

-- ============================================================ 5) os níveis
-- rx_central_niveis copiada do sql/059. Mudança (sql/086, DEC-190): cliente_excluir, cliente_excluir_lote, cliente_marcar_teste
-- e cliente_editar_login (nível 3) e cliente_editar_modalidade (nível 1), com as regras.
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
      "cliente_excluir": 3, "cliente_excluir_lote": 3, "cliente_marcar_teste": 3, "cliente_editar_login": 3, "cliente_editar_modalidade": 1,
      "prosp_campanha_salvar": 1, "prosp_conjunto_salvar": 1, "prosp_anuncio_salvar": 1, "prosp_duplicar": 1, "prosp_regra_salvar": 1,
      "prosp_regra_ligar": 1, "prosp_anotar": 1, "prosp_custos_salvar": 1, "prosp_relatorio_salvar": 1, "prosp_numero_situacao": 1,
      "prosp_lead_aprovar": 1, "prosp_lead_marcar": 1, "prosp_lead_assumir": 1, "prosp_ligar": 2, "prosp_apagar_rascunho": 2,
      "prosp_numero_criar": 2, "prosp_numero_qr": 2, "prosp_numero_desconectar": 2, "prosp_numero_webhook": 2, "prosp_numero_teto": 2,
      "prosp_buscar_agora": 2, "prosp_leads_aprovar_todos": 2, "prosp_lead_nao_contatar": 2, "prosp_lead_devolver": 2, "prosp_exportar": 2,
      "prosp_encerrar": 3, "prosp_numero_apagar": 3,
      "prosp_publico_salvar": 1, "prosp_publico_renomear": 1, "prosp_publico_duplicar": 1, "prosp_publico_contato_marcar": 1,
      "prosp_publico_buscar": 2, "prosp_publico_contatos_lote": 2, "prosp_publico_arquivar": 2, "prosp_creditos_teto_salvar": 2,
      "prosp_simular": 1,
      "prosp_sugerir": 2,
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
      "prosp_sugerir": "nível 2; só com a chave prosp_politica_sugestoes (só por SQL, DEC-098)",
      "dem_apagar": "nível 3: o nome da clínica do link (apaga o link e todo o uso dele)",
      "conversas_enviar": "nível 2: o arquivo das conversas vai só para o e-mail do cadastro da clínica (DEC-131)",
      "ligar_chave_demo": "demo_links: ligar = nível 2 e só com a Política v17 publicada (chave demo_politica_v17, só por SQL, DEC-125); desligar = um toque",
      "cliente_excluir": "nível 3: o nome da clínica. Clínica de teste: apaga na hora. Clínica de verdade: encerra o contrato hoje e os dados saem em 15 dias (DEC-190)",
      "cliente_excluir_lote": "nível 3: digitar EXCLUIR e o número de clínicas; só clínicas de teste, até 50 (DEC-190)",
      "cliente_marcar_teste": "nível 3: o nome da clínica; só quem nunca pagou (DEC-190)",
      "cliente_editar_login": "nível 3: o nome da clínica; o aviso vai ao e-mail antigo e ao novo (DEC-190)",
      "cliente_editar_modalidade": "só na clínica de teste (DEC-190)"
    }'::jsonb);
$$;
