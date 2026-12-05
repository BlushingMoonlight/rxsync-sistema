-- sql/118: as telas do Reservio no padrão do painel (DEC-248, #223).
-- O que é:
--   1) rx_integracao_pendencia_reabrir: o "Desfazer" do "Já fiz" (a mensagem rápida "Feito" no filtro "Para fazer no
--      Reservio" da Agenda e em Hoje). Reabre a tarefa que a equipe acabou de resolver: só a resolvida pela equipe, há até
--      10 minutos, e só se não houver outra tarefa aberta igual (os índices únicos integracao_pendencias_reserva_uk e
--      integracao_pendencias_consulta_uk, do sql/078, valem só para as abertas). A rx_integracao_pendencia_resolver só
--      fecha, e o 12 cria cada tarefa uma vez só: sem esta função, um toque sem querer em "Já fiz" não tinha volta;
--   2) rx_agenda_reservio_exige: com o Reservio conectado e o token aceito, a consulta marcada pelo painel precisa do
--      serviço do Reservio e de um horário livre dele (DEC-248). O 24 pergunta a ela quando o pedido do painel vem sem o
--      serviço do Reservio; a assistente (13) e a API (26) não passam por ela;
--   3) rx_painel_acao_nivel (copiada do sql/116) com a ação 'integracao_pendencia_reabrir' na lista da equipe, como o
--      'integracao_pendencia_resolver'.
-- Quem usa: workflow 12 (ação pendencia_reabrir do painel), workflow 24 ("Montar consulta agenda") e o registro do painel.
-- Pode rodar de novo: CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- 1) "Desfazer" do "Já fiz no Reservio": volta a tarefa para a lista.
CREATE OR REPLACE FUNCTION rx_integracao_pendencia_reabrir(p_cliente text, p_id bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  UPDATE integracao_pendencias p SET resolvido_em = NULL, resolvido_por = NULL
   WHERE p.cliente_id = p_cliente AND p.id = p_id AND p.resolvido_por = 'equipe' AND p.resolvido_em > now() - interval '10 minutes'
     AND NOT EXISTS (SELECT 1 FROM integracao_pendencias o WHERE o.cliente_id = p.cliente_id AND o.resolvido_em IS NULL AND o.id <> p.id
                       AND o.tipo = p.tipo
                       AND ((p.externo_id IS NOT NULL AND o.externo_id = p.externo_id)
                         OR (p.externo_id IS NULL AND o.externo_id IS NULL AND o.agendamento_id = p.agendamento_id)));
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN jsonb_build_object('ok', n > 0, 'pendencias', rx_integracao_pendencias(p_cliente));
END $$;
COMMENT ON FUNCTION rx_integracao_pendencia_reabrir(text, bigint) IS 'O "Desfazer" do "Já fiz" (DEC-248): reabre a tarefa do Reservio resolvida pela equipe há até 10 minutos, se não houver outra igual aberta.';

-- 2) A consulta do painel com o Reservio conectado precisa do serviço do Reservio (DEC-248).
CREATE OR REPLACE FUNCTION rx_agenda_reservio_exige(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM integracoes_agenda i JOIN cadastro c ON c.cliente_id = i.cliente_id
                  WHERE i.cliente_id = p_cliente AND i.ativo AND i.token_cripto IS NOT NULL AND COALESCE(i.business_id, '') <> ''
                    AND COALESCE(i.status, '') <> 'token_recusado'
                    AND jsonb_array_length(COALESCE(i.opcoes::jsonb -> 'servicos', '[]'::jsonb)) > 0 AND upper(btrim(COALESCE(c.func_reservio, ''))) = 'SIM');
$$;
COMMENT ON FUNCTION rx_agenda_reservio_exige(text) IS 'Com o Reservio conectado (token aceito e a chave ligada), a consulta marcada pelo painel precisa do serviço do Reservio e de um horário livre dele (DEC-248); o 24 recusa com o erro reservio_servico.';

-- 3) (cópia do sql/116; sql/118: 'integracao_pendencia_reabrir', o "Desfazer" do "Já fiz", na lista da equipe)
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
      -- 24: "Precisam de você" em Hoje (sql/067, S3)
      'agenda_chamados', 'agenda_chamado_resolver',
      -- 24: "Chegou" e "Faltou" numa consulta que já passou (sql/075, S4)
      'agenda_comparecimento',
      -- 24: as perguntas frequentes da assistente (sql/076, S2)
      'faq_listar', 'faq_salvar',
      -- 24: a conversa da consulta, só leitura (sql/077, S5)
      'agenda_conversa',
      'paciente_listar', 'paciente_ver', 'paciente_salvar', 'paciente_duplicados', 'paciente_juntar', 'paciente_excluir',
      'paciente_nao_contatar', 'paciente_importar', 'paciente_importacao_desfazer', 'paciente_importacoes',
      -- 12: integração da agenda (Reservio)
      'integracao_status', 'integracao_conectar', 'integracao_configurar', 'integracao_atualizar_opcoes',
      'integracao_sincronizar', 'integracao_desconectar',
      -- 12: os horários livres do Reservio e "Já fiz no Reservio" (sql/078, DEC-173)
      'integracao_horarios', 'integracao_pendencia_resolver',
      -- 12: o "Desfazer" do "Já fiz" (sql/118, DEC-248)
      'integracao_pendencia_reabrir',
      -- 23: situação do WhatsApp e o teste
      'conexao_status', 'conexao_testar', 'conexao_whatsapp',
      -- 32: situação do Asaas da clínica
      'asaas_situacao',
      -- 29: os Termos (a equipe só vê)
      'termos_estado',
      -- 13: recado aos pacientes pelo assistente do painel (sql/052, decisão do Jean de 20/10/2026)
      'assistente_recado',
      -- 29: pausar e retomar a assistente (sql/060, #183, DEC-136)
      'assistente_estado', 'assistente_pausar', 'assistente_retomar',
      -- 29: o tour do painel, por pessoa (sql/081, DEC-178)
      'tour_ler', 'tour_marcar',
      -- 29: as notificações de "Precisam de você" neste aparelho (sql/082, DEC-181)
      'push_chave', 'push_inscrever', 'push_sair', 'push_resumo'
    ]) THEN 'todos'
    WHEN p_acao = ANY (ARRAY[
      -- 24: Conta › Plano e pagamento e o link de conexão do WhatsApp
      'assinatura_ver', 'assinatura_trocar_plano', 'assinatura_cancelar', 'assinatura_desistir', 'assinatura_pedido',
      'assinatura_pagar_teste', 'conexao_pedir',
      -- 23: o código para conectar o WhatsApp e o aviso de que ele não veio (sql/116, DEC-243)
      'conexao_qr', 'conexao_qr_nao_veio',
      -- 29: Conta › Acessos recentes (sql/060, #184, DEC-136)
      'acessos_recentes',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;
