-- RXSync: lote de Issues #77, #85 e #86 (18/10/2026).
-- O que é:
--   1) #77, botão "Agenda por médico" (DEC-103): o modo médicos (rx_modo_medicos) passa a exigir func_medicos = 'SIM',
--      o botão de Funções da assistente no painel (Gestão, desligado por padrão). Antes, ele ligava sozinho quando a
--      clínica cadastrava o primeiro médico ativo. Para nada mudar para quem já usa, ANTES de trocar a função, este
--      arquivo liga o botão das clínicas com o recurso "medicos" (rx_recursos) e pelo menos um médico ativo;
--   2) #85, remarcação pela IA dos pacientes (DEC-104): rx_agenda_remarcar muda a MESMA consulta (sem cancelar e criar
--      outra). Confere a grade, o conflito e o feriado como o criar_agendamento do workflow 10, mantém o médico, o tipo,
--      o pagamento (pago_em) e o link já enviado (pagamento_link_enviado_em), e zera os lembretes enviados e a presença
--      confirmada (eram do horário antigo). O aviso "remarcou" sai pelo gatilho de sempre (rx_aviso_agenda, sql/039).
--      O comentário de avisos_saida.evento passa a listar os 9 eventos (como o docs/api.md);
--   3) #86, exclusões do titular ficam depois do fim do contrato (DEC-105): rx_clinica_apagar deixa de apagar
--      pacientes_exclusoes (só o código do paciente, a data e a origem; nada que identifique a pessoa);
--   4) #86, data do aceite num formato só (DEC-105): data_aceite do cadastro passa a "AAAA-MM-DD HH:MM:SS" (horário de
--      Brasília), como as outras datas do cadastro. As linhas antigas ("dd/mm/aaaa, hh:mm:ss") são convertidas aqui, e a
--      rx_cobrar_agora_pode aceita os dois formatos (um pedido em andamento durante a publicação não se perde).
-- Quem usa: workflows 10, 11, 13 e 24 (rx_modo_medicos); 10 (rx_agenda_remarcar, ferramenta remarcar_agendamento);
--   03 e 25 (rx_clinica_apagar, no fim do teste e do contrato); 30 (rx_cobrar_agora_pode); 20 (grava data_aceite).
-- Pode rodar de novo sem problema: a ligação do botão só pega quem ainda não está com 'SIM' e, depois da troca da
--   função, não muda mais nada; a conversão da data só pega o formato antigo; o resto é CREATE OR REPLACE e COMMENT.
-- Funções copiadas (só os trechos marcados "sql/047" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_modo_medicos (sql/029), rx_clinica_apagar (sql/039), rx_cobrar_agora_pode (sql/045).
SET client_min_messages = warning;

-- ============================================================ 1) botão "Agenda por médico" (#77, DEC-103)

-- Liga o botão de quem já está com a agenda por médico: recurso "medicos" do plano (ou liberado) e médico ativo. A
-- clínica com o Reservio ligado também é ligada: para ela o modo continua desligado pelo Reservio, como hoje, e volta
-- sozinho se ela desligar o Reservio, como hoje.
UPDATE cadastro c SET func_medicos = 'SIM'
WHERE upper(btrim(COALESCE(c.func_medicos, ''))) <> 'SIM'
  AND COALESCE((rx_recursos(c) ->> 'medicos')::boolean, false)
  AND EXISTS (SELECT 1 FROM medicos m WHERE m.cliente_id = c.cliente_id AND m.ativo);

-- Agenda por médico (sql/012, sql/029): recurso "medicos" + botão func_medicos ligado (sql/047) + médico ativo + Reservio
-- desligado. O resto igual.
CREATE OR REPLACE FUNCTION rx_modo_medicos(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT (rx_recursos(c) ->> 'medicos')::boolean AND upper(btrim(COALESCE(c.func_medicos, ''))) = 'SIM'
                   FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), false)
     AND EXISTS (SELECT 1 FROM medicos m WHERE m.cliente_id = p_cliente AND m.ativo)
     AND NOT EXISTS (SELECT 1 FROM integracoes_agenda i JOIN cadastro c ON c.cliente_id = i.cliente_id
                     WHERE i.cliente_id = p_cliente AND i.ativo AND i.token_cripto IS NOT NULL AND i.business_id IS NOT NULL
                       AND upper(btrim(c.func_reservio)) = 'SIM');
$$;

COMMENT ON COLUMN cadastro.func_medicos IS 'Agenda por médico (DEC-103): SIM liga o modo médicos (rx_modo_medicos), só no Gestão; vazio = desligado, mesmo com médico cadastrado.';

-- ============================================================ 2) remarcação pela IA (#85, DEC-104)

-- Remarca a consulta confirmada do paciente desta conversa (ou deste telefone) que começa em p_inicio_atual. Mesmas
-- regras do criar_agendamento do workflow 10, com o médico e o tipo que a consulta já tem: botão Agendamento, feriado,
-- grade (a do médico no modo médicos) e conflito (sem contar a própria consulta). Com tipo de consulta, o fim sai da
-- duração do tipo; sem tipo, vale o fim informado ou, se ele não servir, a duração que a consulta já tinha.
-- Devolve o código da consulta (remarcada) ou o motivo: desligado, nao_encontrado, mais_de_uma, ja_passou,
-- horario_invalido, horario_passado, mesmo_horario, integracao (consulta ligada ao Reservio: vale cancelar e criar),
-- medico_invalido, feriado, fora_da_grade ou conflito. Nunca muda pago_em nem o link já enviado.
CREATE OR REPLACE FUNCTION rx_agenda_remarcar(p_cliente text, p_telefone text, p_conversa bigint, p_inicio_atual text,
  p_inicio text, p_fim text, p_fuso text, p_feriados text, p_agendamento text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_tz text; v_modo boolean; v_tel text; v_atual timestamptz; v_ini timestamptz; v_fim timestamptz; v_dur int;
        v_med bigint; n int; a record;
BEGIN
  IF upper(btrim(COALESCE(p_agendamento, ''))) <> 'SIM' THEN RETURN 'desligado'; END IF;
  BEGIN
    v_atual := NULLIF(btrim(COALESCE(p_inicio_atual, '')), '')::timestamptz;
  EXCEPTION WHEN others THEN RETURN 'nao_encontrado';
  END;
  BEGIN
    v_ini := NULLIF(btrim(COALESCE(p_inicio, '')), '')::timestamptz;
  EXCEPTION WHEN others THEN RETURN 'horario_invalido';
  END;
  IF v_atual IS NULL THEN RETURN 'nao_encontrado'; END IF;
  IF v_ini IS NULL THEN RETURN 'horario_invalido'; END IF;
  v_tel := rx_tel_chave(p_telefone);
  -- A consulta: a desta conversa ou a deste telefone (DDD + 8 últimos dígitos, rx_tel_chave, com ou sem o 55 e o 9).
  SELECT count(*) INTO n FROM agendamentos g
  WHERE g.cliente_id = p_cliente AND g.status = 'confirmado' AND g.inicio = v_atual AND COALESCE(g.servico, '') <> 'BLOQUEIO'
    AND (g.conversa_id = p_conversa OR (v_tel IS NOT NULL AND rx_tel_chave(g.telefone_paciente) = v_tel));
  IF n = 0 THEN RETURN 'nao_encontrado'; END IF;
  IF n > 1 THEN RETURN 'mais_de_uma'; END IF;
  SELECT g.id, g.inicio, g.fim, g.medico_id, g.tipo_consulta_id, g.externo_id, g.externo_plataforma INTO a FROM agendamentos g
  WHERE g.cliente_id = p_cliente AND g.status = 'confirmado' AND g.inicio = v_atual AND COALESCE(g.servico, '') <> 'BLOQUEIO'
    AND (g.conversa_id = p_conversa OR (v_tel IS NOT NULL AND rx_tel_chave(g.telefone_paciente) = v_tel))
  FOR UPDATE;
  IF NOT FOUND THEN RETURN 'nao_encontrado'; END IF;
  IF a.inicio <= now() THEN RETURN 'ja_passou'; END IF;
  IF v_ini <= now() THEN RETURN 'horario_passado'; END IF;
  -- Consulta ligada ao Reservio: a mudança de horário não vai para lá; a IA cancela e cria, como antes.
  IF a.externo_id IS NOT NULL OR a.externo_plataforma IS NOT NULL THEN RETURN 'integracao'; END IF;
  v_tz := COALESCE((SELECT name FROM pg_timezone_names WHERE name = btrim(COALESCE(p_fuso, ''))), 'America/Sao_Paulo');
  v_modo := rx_modo_medicos(p_cliente);
  v_med := CASE WHEN v_modo THEN a.medico_id END;
  IF v_med IS NOT NULL AND NOT rx_medico_agenda(p_cliente, v_med) THEN RETURN 'medico_invalido'; END IF;
  IF v_modo AND a.tipo_consulta_id IS NOT NULL THEN
    SELECT t.duracao_min INTO v_dur FROM tipos_consulta t
    WHERE t.cliente_id = p_cliente AND t.id = a.tipo_consulta_id AND t.medico_id IS NOT DISTINCT FROM a.medico_id;
  END IF;
  IF v_dur IS NOT NULL AND v_dur > 0 THEN
    v_fim := v_ini + make_interval(mins => v_dur);
  ELSE
    BEGIN
      v_fim := NULLIF(btrim(COALESCE(p_fim, '')), '')::timestamptz;
    EXCEPTION WHEN others THEN v_fim := NULL;
    END;
    IF v_fim IS NULL OR v_fim <= v_ini THEN v_fim := v_ini + (a.fim - a.inicio); END IF;
  END IF;
  IF v_ini = a.inicio AND v_fim = a.fim THEN RETURN 'mesmo_horario'; END IF;
  IF upper(btrim(COALESCE(p_feriados, ''))) = 'SIM' AND feriado_nome(p_cliente, (v_ini AT TIME ZONE v_tz)::date) IS NOT NULL THEN
    RETURN 'feriado';
  END IF;
  IF NOT rx_na_grade(p_cliente, v_med, v_ini, v_fim, v_tz) THEN RETURN 'fora_da_grade'; END IF;
  IF rx_ocupado(p_cliente, v_med, v_ini, v_fim, a.id, v_modo) THEN RETURN 'conflito'; END IF;
  UPDATE agendamentos SET inicio = v_ini, fim = v_fim, lembretes_enviados = '', presenca_confirmada = false, presenca_em = NULL,
         visto = false, alterado_por = 'ia', alterado_em = clock_timestamp()
  WHERE id = a.id;
  RETURN a.id::text;
END $$;

COMMENT ON COLUMN avisos_saida.evento IS 'agendou, remarcou (também pela IA, DEC-104), cancelou, encaminhado, mensagem_equipe, mensagem_enviada, mensagem_nao_enviada, paciente_juntado ou paciente_excluido (lista do docs/api.md).';

-- ============================================================ 3) exclusões do titular ficam (#86, DEC-105)

COMMENT ON TABLE pacientes_exclusoes IS 'Pedidos de exclusão do titular atendidos (LGPD): só o código do paciente, a data e a origem. Fica depois do fim do contrato (DEC-105): rx_clinica_apagar não apaga.';

-- Fim do teste e do contrato: a mesma do sql/039, menos o DELETE de pacientes_exclusoes (sql/047).
CREATE OR REPLACE FUNCTION rx_clinica_apagar(p_cliente_id text) RETURNS json LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'::jsonb; n int;
BEGIN
  IF COALESCE(btrim(p_cliente_id), '') = '' THEN RAISE EXCEPTION 'rx_clinica_apagar: cliente vazio'; END IF;
  -- Asaas da clínica (sql/038): a chave cifrada e os links das consultas. O registro do aceite (aceites_documentos)
  -- fica, como o aceites_registro: é prova do contrato.
  DELETE FROM importacoes_agenda     WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('importacoes_agenda', n);
  DELETE FROM pagamentos_consulta    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pagamentos', n);
  DELETE FROM integracoes_pagamento  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao_pagamento', n);
  DELETE FROM respostas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('respostas', n);
  DELETE FROM perguntas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('perguntas', n);
  DELETE FROM agendamentos          WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('agendamentos', n);
  DELETE FROM grade_horarios        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('grade', n);
  DELETE FROM fila_espera           WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('fila', n);
  DELETE FROM documentos_recebidos  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('documentos', n);
  DELETE FROM uso_mensagens         WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('uso', n);
  DELETE FROM integracoes_agenda    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao', n);
  DELETE FROM feriados_config       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('feriados', n);
  DELETE FROM grade_medicos         WHERE cliente_id = p_cliente_id;
  DELETE FROM funcoes_medico        WHERE cliente_id = p_cliente_id;
  DELETE FROM tipos_consulta        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('tipos', n);
  DELETE FROM medicos               WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('medicos', n);
  DELETE FROM relacionamento_envios WHERE cliente_id = p_cliente_id;
  DELETE FROM api_envios            WHERE cliente_id = p_cliente_id;
  DELETE FROM api_uso               WHERE cliente_id = p_cliente_id;
  DELETE FROM api_chaves            WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('chaves', n);
  DELETE FROM avisos_saida          WHERE cliente_id = p_cliente_id;
  DELETE FROM avisos_destinos       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos_destino', n);
  DELETE FROM clinica_ultimo_envio  WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes_juntados    WHERE cliente_id = p_cliente_id;
  -- pacientes_exclusoes fica (sql/047, DEC-105): é a prova de que o pedido do titular foi atendido, sem dado pessoal.
  DELETE FROM importacoes_pacientes WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes             WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pacientes', n);
  RETURN r::json;
END $$;

-- ============================================================ 4) data do aceite num formato só (#86, DEC-105)

-- "dd/mm/aaaa, hh:mm[:ss]" (o toLocaleString do workflow 20 até o sql/047) vira "AAAA-MM-DD HH:MM:SS"; só a data
-- ("dd/mm/aaaa") vira "AAAA-MM-DD". O horário continua o de Brasília, como foi gravado. Data impossível fica como está.
DO $$
DECLARE r record; m text[]; v text;
BEGIN
  FOR r IN SELECT row_number, btrim(data_aceite) AS d FROM cadastro WHERE btrim(COALESCE(data_aceite, '')) ~ '^\d{1,2}/\d{1,2}/\d{4}' LOOP
    v := NULL;
    BEGIN
      m := regexp_match(r.d, '^(\d{1,2})/(\d{1,2})/(\d{4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?$');
      IF m IS NOT NULL THEN
        v := to_char(make_timestamp(m[3]::int, m[2]::int, m[1]::int, m[4]::int, m[5]::int, COALESCE(m[6], '0')::int), 'YYYY-MM-DD HH24:MI:SS');
      ELSE
        m := regexp_match(r.d, '^(\d{1,2})/(\d{1,2})/(\d{4})$');
        IF m IS NOT NULL THEN v := to_char(make_date(m[3]::int, m[2]::int, m[1]::int), 'YYYY-MM-DD'); END IF;
      END IF;
    EXCEPTION WHEN others THEN v := NULL;
    END;
    IF v IS NOT NULL THEN UPDATE cadastro SET data_aceite = v WHERE row_number = r.row_number; END IF;
  END LOOP;
END $$;

COMMENT ON COLUMN cadastro.data_aceite IS 'Quando a clínica aceitou os Termos no cadastro (workflow 20): "AAAA-MM-DD HH:MM:SS", horário de Brasília (DEC-105; antes do sql/047, "dd/mm/aaaa, hh:mm:ss").';

-- /cobrar-agora (sql/045): a mesma regra, agora com a data do aceite nos dois formatos (sql/047). Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_cobrar_agora_pode(p_cliente text) RETURNS boolean LANGUAGE plpgsql STABLE AS $$
DECLARE c record; v_aceite timestamptz; v_painel timestamptz;
BEGIN
  IF COALESCE(btrim(p_cliente), '') = '' THEN RETURN false; END IF;
  SELECT x.data_aceite, x._aceite_termos, x.trial_aviso INTO c FROM cadastro x WHERE x.cliente_id = btrim(p_cliente) ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN false; END IF;
  IF upper(btrim(COALESCE(c._aceite_termos, ''))) = 'SIM' THEN
    IF COALESCE(c.data_aceite, '') ~ '^\s*\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}' THEN
      -- Formato do sql/047: horário de Brasília, sem fuso.
      v_aceite := (to_timestamp(substring(btrim(c.data_aceite) FROM 1 FOR 16), 'YYYY-MM-DD HH24:MI')::timestamp) AT TIME ZONE 'America/Sao_Paulo';
    ELSIF COALESCE(c.data_aceite, '') ~ '^\d{1,2}/\d{1,2}/\d{4},?\s+\d{1,2}:\d{2}' THEN
      v_aceite := (to_timestamp(regexp_replace(c.data_aceite, '^(\d{1,2})/(\d{1,2})/(\d{4}),?\s+(\d{1,2}):(\d{2}).*$', '\3-\2-\1 \4:\5'),
                                'YYYY-MM-DD HH24:MI')::timestamp) AT TIME ZONE 'America/Sao_Paulo';
    END IF;
    IF v_aceite BETWEEN now() - interval '15 minutes' AND now() + interval '1 minute' THEN RETURN true; END IF;
  END IF;
  IF COALESCE(c.trial_aviso, '') ~ '^painel \d{4}-\d{2}-\d{2}T\d{2}:\d{2}' THEN
    v_painel := substring(c.trial_aviso FROM 8)::timestamptz;
    IF v_painel BETWEEN now() - interval '15 minutes' AND now() + interval '1 minute' THEN RETURN true; END IF;
  END IF;
  RETURN false;
EXCEPTION WHEN others THEN
  RETURN false;
END $$;
