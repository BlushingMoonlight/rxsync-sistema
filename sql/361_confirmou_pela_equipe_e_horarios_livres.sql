-- 361 - "Confirmou" marcado pela equipe (DEC-597) e os horários livres de uma consulta nova (DEC-599).
-- O que é:
--   1) agendamentos.presenca_equipe_em: a equipe ligou para quem não confirmou e marcou "Confirmou" no painel. A confirmação vale
--      como a do paciente (presenca_confirmada e presenca_em: o 11 para de lembrar); esta coluna guarda a mesma hora da
--      presenca_em só quando foi a equipe, para os números de "responderam ao lembrete" não contarem o que ela marcou. Se a
--      consulta muda de horário ou o paciente confirma depois, a presenca_em muda e a marca da equipe deixa de valer sozinha.
--   2) rx_painel_acao_nivel e rx_painel_acao_rotulo com a ação nova agenda_presenca (todos), cópias do sql/200 e do sql/231.
--   3) rx_teste_numeros (cópia do sql/068): as confirmações do teste são só as do paciente.
--   4) rx_consulta_nova_livres: os horários livres para marcar uma consulta, com as conferências do agenda_criar.
-- Quem usa: o 24 (agenda_presenca, agenda_livres sem consulta, Resultados) e o 25 (os números do teste).
-- Pode rodar de novo: sim. Apaga dado: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS presenca_equipe_em timestamptz; -- a presenca_em, quando quem marcou "Confirmou" foi a equipe
COMMENT ON COLUMN agendamentos.presenca_equipe_em IS 'sql/361 (DEC-597): igual à presenca_em quando a equipe marcou "Confirmou" no painel; diferente ou vazia = quem confirmou foi o paciente, pelo WhatsApp.';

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
      -- 24: "Confirmou", marcado pela equipe numa consulta futura (sql/361)
      'agenda_presenca',
      -- 24: as perguntas frequentes da assistente (sql/076, S2)
      'faq_listar', 'faq_salvar',
      -- 24: a conversa da consulta, só leitura (sql/077, S5)
      'agenda_conversa',
      -- 24: os horários livres de uma consulta e a prévia do aviso ao paciente, só leitura (sql/200, DEC-366)
      'agenda_livres', 'agenda_aviso_previa',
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
      -- 24: o pagar do cadastro progressivo, Conta › Plano e pagamento › Escolher o plano (sql/137, DEC-283)
      'assinatura_escolher_plano',
      -- 24: Conta › Indicar uma clínica (sql/149, DEC-299)
      'assinatura_indicacao',
      -- 23: o código para conectar o WhatsApp e o aviso de que ele não veio (sql/116, DEC-243)
      'conexao_qr', 'conexao_qr_nao_veio',
      -- 29: Conta › Acessos recentes (sql/060, #184, DEC-136)
      'acessos_recentes',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar',
      -- 29: o mínimo do cadastro progressivo (sql/136, DEC-280)
      'conta_minimo'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;
COMMENT ON FUNCTION rx_painel_acao_nivel(text) IS 'Quem pode cada ação do painel: todos (dono e equipe) ou só o dono (DEC-115). Desde o sql/137, também a assinatura_escolher_plano (DEC-283); desde o sql/149, a assinatura_indicacao (DEC-299); desde o sql/200, a agenda_livres e a agenda_aviso_previa (DEC-366); desde o sql/361, a agenda_presenca (DEC-597).';

CREATE OR REPLACE FUNCTION rx_painel_acao_rotulo(p_acao text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_acao
    WHEN 'faq_salvar' THEN 'salvou as perguntas'
    WHEN 'agenda_criar' THEN 'marcou uma consulta ou bloqueou um horário' WHEN 'agenda_editar' THEN 'mudou uma consulta'
    WHEN 'agenda_cancelar' THEN 'cancelou uma consulta' WHEN 'agenda_cancelar_desfazer' THEN 'desfez um cancelamento'
    WHEN 'agenda_excluir' THEN 'excluiu uma consulta' WHEN 'agenda_excluir_cancelados' THEN 'excluiu as consultas canceladas'
    WHEN 'agenda_documento_excluir' THEN 'excluiu um documento' WHEN 'agenda_visto' THEN 'marcou uma consulta como vista'
    WHEN 'agenda_visto_desfazer' THEN 'desfez o "Vista"' WHEN 'agenda_comparecimento' THEN 'marcou se o paciente veio'
    WHEN 'agenda_presenca' THEN 'marcou se o paciente confirmou'
    WHEN 'agenda_chamado_resolver' THEN 'resolveu um pedido em Precisa de você' WHEN 'agenda_conversa' THEN 'abriu a conversa de uma consulta'
    WHEN 'agenda_pago' THEN 'marcou o pagamento de uma consulta' WHEN 'agenda_pagamento_enviar' THEN 'mandou o link de pagamento'
    WHEN 'agenda_importar' THEN 'importou a agenda' WHEN 'agenda_importacao_desfazer' THEN 'desfez uma importação da agenda'
    WHEN 'agenda_grade_salvar' THEN 'salvou os horários de atendimento' WHEN 'agenda_feriados_salvar' THEN 'salvou os feriados'
    WHEN 'agenda_medico_salvar' THEN 'salvou um médico' WHEN 'agenda_medico_ativo' THEN 'ligou ou desligou um médico'
    WHEN 'agenda_medico_funcao' THEN 'mudou a agenda por médico' WHEN 'agenda_tipo_salvar' THEN 'salvou um tipo de consulta'
    WHEN 'agenda_tipo_ativo' THEN 'ligou ou desligou um tipo de consulta' WHEN 'agenda_grade_medico_salvar' THEN 'salvou os horários de um médico'
    WHEN 'agenda_pergunta_salvar' THEN 'salvou uma pergunta' WHEN 'agenda_pergunta_ativo' THEN 'ligou ou desligou uma pergunta'
    WHEN 'paciente_ver' THEN 'abriu um paciente' WHEN 'paciente_salvar' THEN 'salvou um paciente' WHEN 'paciente_excluir' THEN 'excluiu um paciente'
    WHEN 'paciente_juntar' THEN 'juntou pacientes duplicados' WHEN 'paciente_nao_contatar' THEN 'mudou o "Não contatar" de um paciente'
    WHEN 'paciente_importar' THEN 'importou pacientes' WHEN 'paciente_importacao_desfazer' THEN 'desfez uma importação de pacientes'
    WHEN 'assinatura_trocar_plano' THEN 'pediu para trocar o plano' WHEN 'assinatura_escolher_plano' THEN 'escolheu o plano'
    WHEN 'assinatura_cancelar' THEN 'pediu o cancelamento' WHEN 'assinatura_desistir' THEN 'desistiu do cancelamento'
    WHEN 'assinatura_pedido' THEN 'fez um pedido sobre a assinatura' WHEN 'assinatura_pagar_teste' THEN 'pediu para pagar no teste'
    WHEN 'assinatura_indicacao' THEN 'abriu o link de indicação' WHEN 'conexao_pedir' THEN 'pediu o link de conexão'
    WHEN 'conexao_qr' THEN 'pediu o código para conectar' WHEN 'conexao_qr_nao_veio' THEN 'avisou que o código não veio'
    WHEN 'conexao_testar' THEN 'abriu o teste da assistente' WHEN 'conexao_whatsapp' THEN 'mexeu no WhatsApp da clínica'
    WHEN 'integracao_conectar' THEN 'conectou o Reservio' WHEN 'integracao_desconectar' THEN 'desconectou o Reservio'
    WHEN 'integracao_configurar' THEN 'mudou os ajustes do Reservio' WHEN 'integracao_sincronizar' THEN 'sincronizou com o Reservio'
    WHEN 'asaas_conectar' THEN 'conectou o Asaas da clínica' WHEN 'asaas_desconectar' THEN 'desconectou o Asaas da clínica'
    ELSE 'outra ação' END;
$$;
COMMENT ON FUNCTION rx_painel_acao_rotulo(text) IS 'O que cada ação do painel fez, em palavras de gente, para Acessos recentes (sql/231, DEC-419; sql/361); "outra ação" quando a ação não está na lista. Quem usa: rx_painel_acessos.';

CREATE OR REPLACE FUNCTION rx_teste_numeros(p_cliente text, p_de date, p_ate date) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'mensagens', COALESCE((SELECT sum(u.recebidas) FROM uso_mensagens u WHERE u.cliente_id = p_cliente AND u.dia BETWEEN p_de AND p_ate), 0),
    'consultas_ia', (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = p_cliente AND a.criado_por = 'ia'
                       AND COALESCE(a.servico, '') <> 'BLOQUEIO' AND (a.criado_em AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN p_de AND p_ate),
    'confirmacoes', (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = p_cliente AND a.presenca_confirmada AND COALESCE(a.presenca_equipe_em <> a.presenca_em, true)
                       AND (a.presenca_em AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN p_de AND p_ate));
$$;

-- Os horários livres para uma consulta nova, de 15 em 15 minutos, entre dois dias (até 14), com as conferências do
-- agenda_criar: cabe inteira na grade (a do médico, no modo médicos), não bate em outra consulta, ainda não passou e não é
-- feriado da clínica. É o rx_remarcacao_livres sem uma consulta de partida. Com o Reservio conectado, só diz reservio = true
-- (os livres são os de lá, pelo 12). Devolve {ok, reservio, livres: [{inicio, fim}]} ou {ok: false, mensagem}.
CREATE OR REPLACE FUNCTION rx_consulta_nova_livres(p_cliente text, p_medico bigint, p_minutos int, p_de date, p_ate date)
RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v_tz text; v_modo boolean; v_feriados boolean; v_dur interval; v jsonb;
BEGIN
  SELECT CASE WHEN btrim(COALESCE(x.fuso_horario, '')) IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha')
              THEN btrim(x.fuso_horario) ELSE 'America/Sao_Paulo' END,
         upper(btrim(COALESCE(x.func_feriados, 'SIM'))) = 'SIM' INTO v_tz, v_feriados
    FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  IF p_de IS NULL OR p_ate IS NULL OR p_ate < p_de OR p_ate - p_de > 13 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Escolha até 14 dias.');
  END IF;
  IF p_minutos IS NULL OR p_minutos NOT BETWEEN 5 AND 600 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Confira a duração.');
  END IF;
  IF rx_agenda_reservio_exige(p_cliente) THEN
    RETURN jsonb_build_object('ok', true, 'reservio', true, 'livres', '[]'::jsonb);
  END IF;
  v_modo := rx_modo_medicos(p_cliente);
  IF v_modo AND p_medico IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Escolha o médico.');
  END IF;
  IF p_medico IS NOT NULL AND NOT EXISTS (SELECT 1 FROM medicos m WHERE m.cliente_id = p_cliente AND m.id = p_medico AND m.ativo) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Médico não encontrado.');
  END IF;
  v_dur := make_interval(mins => p_minutos);
  SELECT COALESCE(jsonb_agg(jsonb_build_object('inicio', to_char(s.ini AT TIME ZONE v_tz, 'YYYY-MM-DD"T"HH24:MI:SS') || rx_remarcacao_deslocamento(s.ini, v_tz),
                                               'fim', to_char((s.ini + v_dur) AT TIME ZONE v_tz, 'YYYY-MM-DD"T"HH24:MI:SS') || rx_remarcacao_deslocamento(s.ini + v_dur, v_tz))
                            ORDER BY s.ini), '[]'::jsonb) INTO v
    FROM (SELECT ((d::date + make_interval(mins => m)) AT TIME ZONE v_tz) AS ini, d::date AS dia
            FROM generate_series(GREATEST(p_de, (now() AT TIME ZONE v_tz)::date), p_ate, interval '1 day') d,
                 generate_series(0, 1425, 15) m) s
   WHERE s.ini > now()
     AND NOT (v_feriados AND feriado_nome(p_cliente, s.dia) IS NOT NULL)
     AND rx_na_grade(p_cliente, CASE WHEN v_modo THEN p_medico END, s.ini, s.ini + v_dur, v_tz)
     AND NOT rx_ocupado(p_cliente, p_medico, s.ini, s.ini + v_dur, NULL, v_modo);
  RETURN jsonb_build_object('ok', true, 'reservio', false, 'livres', v);
END $$;
COMMENT ON FUNCTION rx_consulta_nova_livres(text, bigint, int, date, date) IS 'Os horários livres para marcar uma consulta pelo painel (sql/361, DEC-599), de 15 em 15 minutos, com a grade, o conflito e os feriados. Quem usa: workflow 24 (agenda_livres sem a consulta).';

SELECT rx_leitura_liberar();
