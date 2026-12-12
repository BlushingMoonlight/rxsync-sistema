SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/195 · A equipe também reconecta o WhatsApp da clínica, só o mesmo número, e o teste não gera o aviso "calada" (DEC-352).
-- O que é: o bloco "WhatsApp da clínica" de Hoje mostra o "Reconectar" ao dono e à equipe (é a equipe que costuma estar
--   com o celular da clínica). Depois do go-live, o código para conectar (conexao_qr) e o aviso de que ele não veio
--   (conexao_qr_nao_veio) passam a valer também para a equipe: é a reconexão da mesma instância, do número que já
--   atende. Antes do go-live (o primeiro "Conectar o WhatsApp", em que se escolhe o número) e o "Trocar o número"
--   continuam só do dono (rx_conexao_numero, sql/157 e sql/161, segue só do dono). Depois que o código é lido, o
--   workflow 23 confere o número: a equipe que conectou outro número é desconectada na hora (DEC-352); a vigia só não
--   religa (abaixo).
--   rx_painel_pode (a do sql/100): igual, com a exceção acima marcada "sql/195".
--   rx_mensagem_reservar (a de 4 argumentos, do sql/163): igual, e a mensagem na caixa do teste de uma clínica nunca
--     chama a rx_calada_avisar (o aviso falso "calada" da DEC-316 com a assistente parada e alguém testando).
--   rx_assistente_conexao_lote (a do sql/177): a vigia do 23 confere o número conectado (o ownerJid) contra o do cadastro;
--     com outro número ou sem ler o número (numero_duvida), a assistente parada pela desconexão não volta. Nunca para nem
--     derruba ninguém por isso (o desconectar é só do status do painel, quando foi a equipe que leu o código).
--   rx_central_clinicas (a do sql/110): igual, só o e-mail "Sua conta RXSync foi reativada" passa a citar o "Reconectar"
--     da tela Hoje (o trecho marcado "sql/195"; o caminho antigo, Conta › WhatsApp da clínica, saiu do painel).
-- Quem usa: o workflow 23 ("Ler cadastros (link)", _recusa), o rx_painel_cadastro_gravar, o workflow 10 ("Reservar mensagem")
--   e o workflow 04 (a Central).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION rx_painel_pode(p_sessao text, p_acao text, p_dados jsonb) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE u painel_usuarios := rx_painel_pessoa(p_sessao); c jsonb; k text; v_mudou text[] := '{}'; d jsonb := COALESCE(p_dados, '{}');
BEGIN
  IF u.id IS NULL OR u.papel <> 'equipe' THEN RETURN NULL; END IF;
  -- sql/195 (DEC-352): depois do go-live, a equipe reconecta o mesmo número (o código e o "não veio").
  IF COALESCE(p_acao, '') IN ('conexao_qr', 'conexao_qr_nao_veio') AND EXISTS (
       SELECT 1 FROM cadastro x WHERE x.cliente_id = u.cliente_id AND btrim(COALESCE(x.data_golive, '')) <> '') THEN
    RETURN NULL;
  END IF;
  IF rx_painel_acao_nivel(COALESCE(p_acao, '')) <> 'todos' THEN
    RETURN 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.';
  END IF;
  IF p_acao = 'salvar' AND jsonb_typeof(d) = 'object' THEN
    SELECT to_jsonb(x) INTO c FROM cadastro x WHERE x.cliente_id = u.cliente_id ORDER BY x.row_number LIMIT 1;
    FOR k IN SELECT jsonb_object_keys(rx_painel_campos_so_dono()) LOOP
      IF d ? k AND rx_painel_campo_norm(k, d->>k) IS DISTINCT FROM rx_painel_campo_norm(k, c->>k) THEN
        v_mudou := v_mudou || (rx_painel_campos_so_dono()->>k);
      END IF;
    END LOOP;
    IF cardinality(v_mudou) > 0 THEN
      RETURN 'Só o dono da conta pode mudar: ' || array_to_string(v_mudou, ', ') || '. Nada foi salvo.';
    END IF;
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_painel_pode(text, text, jsonb) IS 'O que a equipe não pode fazer pelo painel (DEC-115; sql/051, sql/100): devolve a recusa ou NULL. Desde o sql/195 (DEC-352), depois do go-live, a equipe reconecta o mesmo número (conexao_qr e conexao_qr_nao_veio); antes do go-live e o trocar o número, só o dono.';

-- (cópia da versão valendo, a do sql/110; sql/195: o texto do e-mail da reativação)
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
      || 'a tela Hoje, botão "Reconectar" (no bloco "WhatsApp da clínica"), e leia o código com o celular da clínica.</p>');   -- sql/195 (DEC-352)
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

-- (cópia da versão valendo, a do sql/163; sql/195: a caixa do teste não gera o aviso "calada")
CREATE OR REPLACE FUNCTION rx_mensagem_reservar(p_caixa text, p_mensagem text, p_conversa text, p_canal text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_caixa text := left(btrim(COALESCE(p_caixa, '')), 40);
  v_msg   text := left(btrim(COALESCE(p_mensagem, '')), 200);
  v_n int; v_inst text; v_rajada int;
BEGIN
  IF v_caixa = '' OR v_msg = '' THEN
    RETURN json_build_object('nova', true, 'instancia', '', 'rajada', 0);
  END IF;
  DELETE FROM estado_workflows WHERE workflow = '10_mensagem' AND atualizado_em < now() - interval '7 days';
  INSERT INTO estado_workflows (workflow, chave, valor)
  VALUES ('10_mensagem', v_caixa || '|' || v_msg, jsonb_build_object('conversa', left(btrim(COALESCE(p_conversa, '')), 30)))
  ON CONFLICT (workflow, chave) DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  SELECT btrim(COALESCE(c.instancia_evolution, '')) INTO v_inst
    FROM cadastro c WHERE c.inbox_id = v_caixa AND c.ativo = 'SIM' ORDER BY c.row_number LIMIT 1;
  -- DEC-316: a mensagem nova sem clínica no ar para a caixa para no "Ler cadastro"; antes, o aviso (um por dia por motivo).
  -- sql/195 (DEC-352): a caixa do teste de uma clínica nunca gera o aviso "calada" (o teste roda em paralelo; com a
  -- assistente parada, o 10 decide no "Ler cadastro" se o teste responde).
  IF v_n > 0 AND v_inst IS NULL
     AND NOT EXISTS (SELECT 1 FROM cadastro t WHERE btrim(COALESCE(t.inbox_id_teste, '')) <> '' AND btrim(t.inbox_id_teste) = v_caixa) THEN
    PERFORM rx_calada_avisar(v_caixa, '', p_canal);
  END IF;
  SELECT count(DISTINCT e.valor->>'conversa') INTO v_rajada
    FROM estado_workflows e
   WHERE e.workflow = '10_mensagem' AND e.chave LIKE v_caixa || '|%' AND e.atualizado_em > now() - interval '3 minutes';
  RETURN json_build_object('nova', v_n > 0, 'instancia', COALESCE(v_inst, ''), 'rajada', COALESCE(v_rajada, 0));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_mensagem_reservar: %', SQLERRM;
  RETURN json_build_object('nova', true, 'instancia', '', 'rajada', 0);
END $$;
COMMENT ON FUNCTION rx_mensagem_reservar(text, text, text, text) IS 'Reserva a mensagem do paciente uma vez só (caixa + WAID ou id do Chatwoot) e devolve nova, a instância da Evolution e a rajada (sql/128, DEC-272); na mensagem nova sem clínica no ar para a caixa, o aviso em Alertas (sql/163, DEC-316), nunca pela caixa do teste de uma clínica (sql/195, DEC-352). Nunca dá erro. Quem usa: workflow 10 (Reservar mensagem).';

-- (cópia da versão valendo, a do sql/177; sql/195: o número conectado antes de religar)
CREATE OR REPLACE FUNCTION rx_assistente_conexao_lote(p_estados jsonb, p_geral boolean DEFAULT false) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r record; v_res text; v_parou int := 0; v_voltou int := 0;
BEGIN
  FOR r IN SELECT key AS cli, value AS s FROM jsonb_each(COALESCE(p_estados, '{}'::jsonb)) LOOP
    -- sql/195 (DEC-352): outro número no WhatsApp da clínica (o ownerJid diferente do número do cadastro) ou o número que não
    -- deu para ler (numero_duvida): a parada pela desconexão não volta. A vigia nunca para nem derruba ninguém por isso.
    IF COALESCE((r.s ->> 'falhas')::int, 0) = 0 AND COALESCE((r.s ->> 'numero_duvida')::boolean, false) THEN
      v_res := 'igual';
    ELSIF COALESCE((r.s ->> 'falhas')::int, 0) = 0 THEN
      v_res := rx_assistente_conexao(r.cli, true);
    ELSIF NOT COALESCE(p_geral, false)
          AND COALESCE(r.s ->> 'estado', '') IN ('close', 'connecting')
          AND COALESCE((r.s ->> 'avisado')::boolean, false) THEN   -- a queda confirmada do 23 (DEC-257)
      v_res := rx_assistente_conexao(r.cli, false);
    ELSE
      v_res := 'igual';
    END IF;
    IF v_res = 'parou' THEN v_parou := v_parou + 1; ELSIF v_res = 'voltou' THEN v_voltou := v_voltou + 1; END IF;
  END LOOP;
  RETURN jsonb_build_object('parou', v_parou, 'voltou', v_voltou);
END $$;
COMMENT ON FUNCTION rx_assistente_conexao_lote(jsonb, boolean) IS 'A vigia do 23 (Gravar estado da conexão) aplica a regra a cada clínica vigiada (sql/177, DEC-331): aberta agora, volta; a queda confirmada com o estado real do WhatsApp (close ou connecting), sem o problema geral do nosso lado, para; outro número conectado ou sem ler o número, a parada não volta, e ninguém para por isso (sql/195, DEC-352). Devolve as contagens.';
