-- RXSync: desmarcar "vista" e desfazer o cancelamento de uma consulta pelo painel (S10 e S13 da #203).
-- O que é:
--   1) rx_agenda_cancelamento_desfazer(clínica, consulta, origem): a consulta cancelada volta a "confirmada" só se for da
--      clínica, não for bloqueio, não tiver vindo do Reservio nem estar ligada a ele, ainda for no futuro, o horário
--      continuar livre (a mesma conta de conflito da agenda, rx_ocupado, por médico no modo médicos) e a vaga não estiver
--      oferecida agora a alguém da lista de espera. Nada mais muda: os lembretes, a presença, o pagamento e o link ficam
--      como estavam antes do cancelamento; nenhuma mensagem vai ao paciente. O aviso "agendou" ao sistema da clínica
--      (Enterprise, avisos ligados) sai pelo gatilho de sempre (rx_aviso_agenda, sql/039), com a origem de quem desfez;
--   2) rx_painel_acao_nivel com as duas ações novas do workflow 24 (agenda_visto_desfazer e agenda_cancelar_desfazer),
--      que a equipe também pode fazer, como "vista" e "cancelar".
--   Desmarcar "vista" é um UPDATE simples no próprio workflow 24 (como o agenda_visto); o registro das duas ações vai para
--   o painel_registro pelo nó "Registrar ação (painel)" do 24, como as outras.
-- Quem usa: workflow 24 (Montar consulta agenda) e o banco (rx_painel_pode, pela rx_painel_acao_nivel).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE. Não cria tabela nem coluna.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_painel_acao_nivel (sql/060); só as duas ações
--   marcadas "sql/066" entram.
-- Revert: rodar de novo a rx_painel_acao_nivel do sql/060 (a função nova pode ficar; o 24 antigo não a chama).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) desfazer o cancelamento (S13)

-- Devolve {ok: true} ou {ok: false, motivo, mensagem}. Os motivos: nao_achei, nao_cancelada, bloqueio, reservio, passou,
-- ocupado, oferecida. A origem é a do 24 (painel, assistente ou api); outro texto vira painel.
CREATE OR REPLACE FUNCTION rx_agenda_cancelamento_desfazer(p_cliente text, p_id bigint, p_origem text) RETURNS json LANGUAGE plpgsql AS $$
DECLARE a agendamentos; v_modo boolean; v_origem text := CASE WHEN p_origem IN ('painel', 'assistente', 'api') THEN p_origem ELSE 'painel' END;
  ruim CONSTANT text := '{"ok": false, "motivo": "%s", "mensagem": "%s"}';
BEGIN
  SELECT * INTO a FROM agendamentos WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND id = p_id FOR UPDATE;
  IF a.id IS NULL THEN RETURN format(ruim, 'nao_achei', 'Não encontrei essa consulta.')::json; END IF;
  IF a.status <> 'cancelado' THEN RETURN format(ruim, 'nao_cancelada', 'Essa consulta não está cancelada.')::json; END IF;
  IF COALESCE(a.servico, '') = 'BLOQUEIO' THEN
    RETURN format(ruim, 'bloqueio', 'Para fechar o horário de novo, use Bloquear horário.')::json;
  END IF;
  IF a.origem_externa IS NOT NULL OR a.externo_plataforma IS NOT NULL THEN
    RETURN format(ruim, 'reservio', 'Essa consulta está ligada ao Reservio: marque de novo por lá.')::json;
  END IF;
  IF a.inicio <= now() THEN RETURN format(ruim, 'passou', 'O horário dessa consulta já passou.')::json; END IF;
  v_modo := rx_modo_medicos(a.cliente_id);
  IF rx_ocupado(a.cliente_id, a.medico_id, a.inicio, a.fim, a.id, v_modo) THEN
    RETURN format(ruim, 'ocupado', 'O horário não está mais livre: já tem outra consulta ou um bloqueio nele.')::json;
  END IF;
  IF EXISTS (SELECT 1 FROM fila_espera o WHERE o.cliente_id = a.cliente_id AND o.status = 'oferecida' AND o.vaga_inicio = a.inicio
               AND (NOT v_modo OR o.vaga_medico_id IS NOT DISTINCT FROM a.medico_id)) THEN
    RETURN format(ruim, 'oferecida', 'A vaga foi oferecida agora a alguém da lista de espera. Espere a resposta (até 1 hora) e tente de novo.')::json;
  END IF;
  UPDATE agendamentos SET status = 'confirmado', visto = true, alterado_por = v_origem, alterado_em = clock_timestamp()
   WHERE id = a.id;
  RETURN json_build_object('ok', true);
END $$;

-- ============================================================ 2) as ações novas no nível do painel

-- (cópia do sql/060; sql/066: agenda_visto_desfazer e agenda_cancelar_desfazer, para todos, como agenda_visto e agenda_cancelar)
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
      -- 24: desmarcar "vista" e desfazer o cancelamento (sql/066, S10 e S13)
      'agenda_visto_desfazer', 'agenda_cancelar_desfazer',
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
      'assistente_recado',
      -- 29: pausar e retomar a assistente (sql/060, #183, DEC-136)
      'assistente_estado', 'assistente_pausar', 'assistente_retomar'
    ]) THEN 'todos'
    WHEN p_acao = ANY (ARRAY[
      -- 24: Conta › Plano e pagamento e o link de conexão do WhatsApp
      'assinatura_ver', 'assinatura_trocar_plano', 'assinatura_cancelar', 'assinatura_desistir', 'assinatura_pedido',
      'assinatura_pagar_teste', 'conexao_pedir',
      -- 23: o código para conectar o WhatsApp
      'conexao_qr',
      -- 29: Conta › Acessos recentes (sql/060, #184, DEC-136)
      'acessos_recentes',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;
