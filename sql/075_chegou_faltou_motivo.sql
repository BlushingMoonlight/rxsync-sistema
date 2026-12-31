-- RXSync: "Chegou" e "Faltou" nas consultas que já passaram, e o motivo do cancelamento (S4 da #203).
-- O que é:
--   1) agendamentos.comparecimento ('', 'chegou' ou 'faltou') e comparecimento_em: a equipe marca no painel, numa consulta
--      confirmada que já começou. É só um registro da clínica: nada sai para o paciente nem para o sistema da clínica
--      (o gatilho dos avisos, rx_aviso_agenda, só olha status, horário, médico e tipo);
--   2) agendamentos.motivo_cancelamento ('', 'paciente', 'clinica', 'engano' ou 'outro') e motivo_cancelamento_outro (até
--      100 letras, só no "outro"): opcionais, escolhidos pela equipe ao cancelar no painel. A assistente, o assistente de
--      gestão e a API cancelam sem motivo, como antes;
--   3) rx_painel_acao_nivel com a ação nova do workflow 24 (agenda_comparecimento), para todos (equipe e dono), como
--      "vista" e "cancelar".
--   Com o "faltou", Resultados passa a mostrar a taxa de faltas (workflow 24, "Indicadores Postgres").
-- Quem usa: workflow 24 (Montar consulta agenda, Indicadores Postgres) e o banco (rx_painel_pode, pela rx_painel_acao_nivel).
-- Pode rodar de novo sem problema: ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE FUNCTION.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_painel_acao_nivel (sql/067); só a ação marcada
--   "sql/075" entra.
-- Revert: rodar de novo a rx_painel_acao_nivel do sql/067 (as colunas podem ficar; o 24 antigo não as usa).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) e 2) as colunas

ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS comparecimento text NOT NULL DEFAULT ''
  CONSTRAINT agendamentos_comparecimento_check CHECK (comparecimento IN ('', 'chegou', 'faltou'));       -- chegou, faltou ou vazio
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS comparecimento_em timestamptz;                          -- quando a equipe marcou
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS motivo_cancelamento text NOT NULL DEFAULT ''
  CONSTRAINT agendamentos_motivo_cancelamento_check CHECK (motivo_cancelamento IN ('', 'paciente', 'clinica', 'engano', 'outro')); -- o motivo escolhido
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS motivo_cancelamento_outro text NOT NULL DEFAULT ''
  CONSTRAINT agendamentos_motivo_cancelamento_outro_check CHECK (length(motivo_cancelamento_outro) <= 100); -- o texto do "outro"
COMMENT ON COLUMN agendamentos.comparecimento IS 'S4 (sql/075): "chegou" ou "faltou", marcado pela equipe no painel numa consulta confirmada que já começou; vazio = não marcado.';
COMMENT ON COLUMN agendamentos.comparecimento_em IS 'S4 (sql/075): quando a equipe marcou o "chegou" ou o "faltou" (vazio = não marcado).';
COMMENT ON COLUMN agendamentos.motivo_cancelamento IS 'S4 (sql/075): o motivo escolhido ao cancelar pelo painel (paciente = o paciente pediu; clinica = a clínica precisou desmarcar; engano = marcada por engano; outro); vazio = sem motivo (opcional; a assistente e a API não dão motivo).';
COMMENT ON COLUMN agendamentos.motivo_cancelamento_outro IS 'S4 (sql/075): o texto do motivo "outro", até 100 letras (vazio nos outros motivos).';

-- ============================================================ 3) a ação nova no nível do painel

-- (cópia do sql/067; sql/075: agenda_comparecimento, para todos)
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

