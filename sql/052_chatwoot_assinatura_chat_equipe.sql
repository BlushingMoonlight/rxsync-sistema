-- RXSync: webhook do Chatwoot assinado (#91, A-01) e o chat do painel com a sessão de quem conversa (N-02, #160).
-- O que é:
--   1) assinatura do webhook do Chatwoot (DEC-119): o webhook da conta manda X-Chatwoot-Timestamp e X-Chatwoot-Signature
--      (sha256= + HMAC-SHA256 de "timestamp.corpo cru", com o segredo do webhook). rx_chatwoot_assinatura confere no banco:
--      o segredo fica em config_segredos ('chatwoot_webhook_segredo', colado pelo Jean no Adminer) e nunca sai daqui nem
--      passa pelo n8n. Modo ('chatwoot_webhook_modo'): 'observar' (padrão: confere e conta, não recusa) ou 'recusar'
--      (assinatura errada, sem assinatura ou fora de 5 minutos param o workflow 10). Sem o segredo, o 10 segue como antes.
--      A contagem do dia fica em estado_workflows ('10_assinatura', 30 dias) e o aviso ao Telegram sai 1 vez por dia por
--      motivo (avisos_internos_dia);
--   2) recado aos pacientes pelo assistente do painel (workflow 13): ação 'assistente_recado', nível "todos" (a equipe
--      pode, decisão do Jean de 20/10/2026), conferida por rx_painel_pode e registrada no painel_registro com a pessoa.
-- Quem usa: workflow 10 (rx_chatwoot_assinatura), 13 (rx_painel_pode e rx_painel_acao com 'assistente_recado').
-- Pode rodar de novo sem problema: INSERT ... ON CONFLICT DO NOTHING e CREATE OR REPLACE FUNCTION; não apaga nem muda dado
--   que já existe (o modo já escolhido pelo Jean fica).
-- Funções copiadas (só os trechos marcados "sql/052" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_painel_acao_nivel (sql/051).
SET client_min_messages = warning;

-- ============================================================ 1) assinatura do webhook do Chatwoot

-- Modo da conferência. O SQL só cria a linha (observar); o Jean muda para 'recusar' no Adminer depois de 24 horas sem
-- falha (roteiro do PR). O segredo NÃO é criado aqui: o Jean cola o do Chatwoot (Settings › Integrations › Webhooks).
INSERT INTO config_segredos (nome, valor) VALUES ('chatwoot_webhook_modo', 'observar') ON CONFLICT (nome) DO NOTHING;

-- Confere a assinatura de um pedido do webhook do Chatwoot (workflow 10, "Assinatura vale?").
--   p_hora: X-Chatwoot-Timestamp (segundos); p_corpo_b64: o corpo exatamente como chegou, em base64 (a conta é sobre os
--   bytes, nunca sobre o JSON montado de novo); p_assinatura: X-Chatwoot-Signature ("sha256=…").
-- Devolve {seguir, motivo, modo, avisar, texto}. motivo: ok, sem_segredo, sem_assinatura, hora_invalida, fora_do_prazo,
--   sem_corpo, corpo_ilegivel ou assinatura_errada. seguir: ok, sem segredo (ainda não configurado) ou modo observar. avisar: true
--   só no primeiro pedido do dia com aquele motivo (o 10 manda o texto ao Telegram). Nunca devolve o segredo.
CREATE OR REPLACE FUNCTION rx_chatwoot_assinatura(p_hora text, p_corpo_b64 text, p_assinatura text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE
  v_seg text; v_modo text; v_motivo text; v_corpo bytea; v_calc text; v_rec text; v_avisar boolean := false;
  v_dia text := to_char(rx_central_hoje(), 'YYYY-MM-DD'); v_chave text; v_seguir boolean;
BEGIN
  SELECT valor INTO v_seg FROM config_segredos WHERE nome = 'chatwoot_webhook_segredo';
  SELECT valor INTO v_modo FROM config_segredos WHERE nome = 'chatwoot_webhook_modo';
  v_modo := CASE WHEN lower(btrim(COALESCE(v_modo, ''))) = 'recusar' THEN 'recusar' ELSE 'observar' END;
  IF btrim(COALESCE(v_seg, '')) = '' THEN v_motivo := 'sem_segredo';
  ELSIF btrim(COALESCE(p_assinatura, '')) = '' OR btrim(COALESCE(p_hora, '')) = '' THEN v_motivo := 'sem_assinatura';
  ELSIF btrim(p_hora) !~ '^[0-9]{9,11}$' THEN v_motivo := 'hora_invalida';
  ELSIF abs(extract(epoch FROM now())::bigint - btrim(p_hora)::bigint) > 300 THEN v_motivo := 'fora_do_prazo';
  ELSIF COALESCE(p_corpo_b64, '') = '' THEN v_motivo := 'sem_corpo';   -- o Webhook do 10 sem a opção "Raw Body"
  ELSE
    BEGIN
      v_corpo := decode(COALESCE(p_corpo_b64, ''), 'base64');
    EXCEPTION WHEN others THEN v_motivo := 'corpo_ilegivel';
    END;
    IF v_motivo IS NULL THEN
      v_calc := encode(hmac(convert_to(btrim(p_hora) || '.', 'UTF8') || v_corpo, convert_to(v_seg, 'UTF8'), 'sha256'), 'hex');
      v_rec := lower(regexp_replace(btrim(p_assinatura), '^sha256=', '', 'i'));
      IF v_rec IS DISTINCT FROM v_calc THEN v_motivo := 'assinatura_errada'; END IF;
    END IF;
  END IF;
  v_seguir := v_motivo IS NULL OR v_motivo = 'sem_segredo' OR v_modo = 'observar';
  -- Contagem do dia (Adminer: SELECT chave, valor FROM estado_workflows WHERE workflow = '10_assinatura').
  v_chave := COALESCE(v_motivo, 'ok');
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('10_assinatura', v_dia, jsonb_build_object(v_chave, 1))
  ON CONFLICT (workflow, chave) DO UPDATE
    SET valor = estado_workflows.valor || jsonb_build_object(v_chave, COALESCE((estado_workflows.valor->>v_chave)::int, 0) + 1),
        atualizado_em = now();
  DELETE FROM estado_workflows WHERE workflow = '10_assinatura' AND atualizado_em < now() - interval '30 days';
  IF v_motivo IS NOT NULL THEN
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('chatwoot_' || v_motivo, rx_central_hoje())
    ON CONFLICT DO NOTHING RETURNING true INTO v_avisar;
  END IF;
  RETURN jsonb_build_object('seguir', v_seguir, 'motivo', COALESCE(v_motivo, 'ok'), 'modo', v_modo, 'avisar', COALESCE(v_avisar, false),
    'texto', CASE
      WHEN v_motivo IS NULL THEN ''
      WHEN v_motivo = 'sem_segredo' THEN '🔐 Webhook do Chatwoot (workflow 10): o segredo ainda não foi cadastrado (config_segredos, '
        || 'chatwoot_webhook_segredo). As mensagens seguem sem conferir a assinatura. Roteiro no README ("Segredo do webhook do Chatwoot").'
      ELSE '🔐 Webhook do Chatwoot (workflow 10): pedido com ' || CASE v_motivo
          WHEN 'sem_assinatura' THEN 'a assinatura faltando'
          WHEN 'hora_invalida' THEN 'a hora da assinatura ilegível'
          WHEN 'fora_do_prazo' THEN 'a assinatura de mais de 5 minutos'
          WHEN 'sem_corpo' THEN 'o corpo cru faltando (a opção "Raw Body" do Webhook do 10)'
          WHEN 'corpo_ilegivel' THEN 'o corpo ilegível'
          ELSE 'a assinatura errada' END
        || CASE WHEN v_modo = 'recusar' THEN '. Foi recusado (nada foi respondido).'
                ELSE '. Modo observar: seguiu como antes. Se isso aparecer com as mensagens de verdade, NÃO mude para recusar.' END
        || ' Aviso 1 vez por dia; a contagem do dia está em estado_workflows (10_assinatura).'
    END);
END $$;

-- ============================================================ 2) recado aos pacientes pelo assistente do painel

-- rx_painel_acao_nivel copiada do sql/051. Mudança (sql/052): 'assistente_recado' (workflow 13) na lista "todos".
CREATE OR REPLACE FUNCTION rx_painel_acao_nivel(p_acao text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_acao = ANY (ARRAY[
      -- 24: a conta (abrir e salvar; o salvar tem a trava dos campos), a agenda, os pacientes e os resultados
      'abrir', 'salvar', 'reenviar', 'indicadores',
      'agenda_listar', 'agenda_criar', 'agenda_editar', 'agenda_cancelar', 'agenda_excluir', 'agenda_excluir_cancelados',
      'agenda_documentos', 'agenda_documento_excluir', 'agenda_fila', 'agenda_avaliacoes', 'agenda_visto', 'agenda_pago',
      'agenda_pagamento_enviar', 'agenda_importar', 'agenda_importacoes', 'agenda_importacao_desfazer', 'agenda_grade_listar',
      'agenda_grade_salvar', 'agenda_feriados_ver', 'agenda_feriados_salvar', 'agenda_medicos_listar', 'agenda_medico_salvar',
      'agenda_medico_ativo', 'agenda_tipo_salvar', 'agenda_tipo_ativo', 'agenda_grade_medico_salvar', 'agenda_medico_funcao',
      'agenda_preconsulta_listar', 'agenda_pergunta_salvar', 'agenda_pergunta_ativo',
      'paciente_listar', 'paciente_ver', 'paciente_salvar', 'paciente_duplicados', 'paciente_juntar', 'paciente_excluir',
      'paciente_nao_contatar', 'paciente_importar', 'paciente_importacao_desfazer', 'paciente_importacoes',
      -- 12: integração da agenda (Reservio)
      'integracao_status', 'integracao_conectar', 'integracao_configurar', 'integracao_atualizar_opcoes',
      'integracao_sincronizar', 'integracao_desconectar',
      -- 23: situação do WhatsApp e o teste
      'conexao_status', 'conexao_testar', 'conexao_whatsapp',
      -- 32: situação do Asaas da clínica
      'asaas_situacao',
      -- 29: os Termos (a equipe só vê)
      'termos_estado',
      -- 13: recado aos pacientes pelo assistente do painel (sql/052, decisão do Jean de 20/10/2026)
      'assistente_recado'
    ]) THEN 'todos'
    WHEN p_acao = ANY (ARRAY[
      -- 24: Conta › Plano e pagamento e o link de conexão do WhatsApp
      'assinatura_ver', 'assinatura_trocar_plano', 'assinatura_cancelar', 'assinatura_desistir', 'assinatura_pedido',
      'assinatura_pagar_teste', 'conexao_pedir',
      -- 23: o código para conectar o WhatsApp
      'conexao_qr',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;
