-- RXSync: pacote 3 da auditoria "pente fino": a IA dos pacientes (#155, DEC-122; #156, DEC-123).
-- O que é:
--   1) A-04 (DEC-122): rx_agenda_regras aplica no criar_agendamento e no remarcar_agendamento (workflow 10) as mesmas regras
--      do horarios_livres: não no passado, antecedência mínima, limite de dias, conflito e intervalo entre consultas. A
--      duração sai do tipo de consulta, ou da duração padrão (na remarcação sem tipo, a da própria consulta), nunca da IA;
--   2) A-02 (DEC-122): rx_agenda_remarcar (cópia do sql/047) usa a rx_agenda_regras. O 10 passa a mandar o telefone deste
--      WhatsApp (do Webhook), não o que a IA escreveu: a consulta é achada só pela conversa ou pelo número de quem escreve;
--   3) A-13: rx_ts_ou_nulo lê um horário escrito pela IA sem dar erro (o confirmar_presenca recebe o início da consulta);
--   4) A-03 (DEC-123): rx_retomada_reservar deixa só uma retomada (follow-up) por mensagem da IA (estado_workflows,
--      '10_retomada', 3 dias);
--   5) A-12 (DEC-123): agendamentos.lembrete_tentativas e rx_lembrete_falhou: o lembrete que não sai tem até 3 tentativas
--      (uma a cada rodada de 10 minutos do workflow 11); depois desiste e avisa 1 vez por dia por clínica.
-- Quem usa: workflow 10 (rx_agenda_regras, rx_agenda_remarcar, rx_ts_ou_nulo, rx_retomada_reservar), 11 (rx_lembrete_falhou e
--   lembrete_tentativas).
-- Pode rodar de novo sem problema: ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE FUNCTION; não muda dado que já existe.
-- Funções copiadas (só os trechos marcados "sql/054" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_agenda_remarcar (sql/047).
-- Travas (DEC-122): este arquivo roda dentro da transação do rx_aplicar_sql. Se outra transação segurar uma tabela daqui
--   (agendamentos), o lock_timeout faz o arquivo falhar em 5 segundos em vez de deixar a agenda esperando; a publicação
--   fica vermelha e é só rodar de novo. O statement_timeout vale quando o arquivo roda direto (psql); dentro do
--   rx_aplicar_sql ele não corta o comando que já está rodando (limite do Postgres).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) regras da agenda no banco

-- Lê um horário (ISO 8601) escrito pela IA. Texto vazio ou ilegível vira NULL, sem erro.
CREATE OR REPLACE FUNCTION rx_ts_ou_nulo(p text) RETURNS timestamptz LANGUAGE plpgsql STABLE AS $$
BEGIN
  RETURN NULLIF(btrim(COALESCE(p, '')), '')::timestamptz;
EXCEPTION WHEN others THEN RETURN NULL;
END $$;

-- As regras do horarios_livres para um horário escolhido (criar_agendamento e remarcar_agendamento do workflow 10).
--   p_medico: o médico (só no modo médicos; fora dele, NULL). p_tipo: o tipo de consulta (NULL = sem tipo).
--   p_dur_min: a duração quando não há tipo (a remarcação manda a da própria consulta; NULL = a duração padrão).
--   p_ignorar: a própria consulta, na remarcação.
-- Os números vêm do cadastro, lidos como o 10 lê (o número do começo do texto; vazio ou zero = o padrão de sempre):
--   antecedencia_minima_h (0), janela_agendamento_dias (60), buffer_min (0) e duracao_padrao_min (30).
-- Devolve {motivo, fim, duracao_min}. motivo: ok, horario_invalido, horario_passado, antecedencia, alem_do_limite,
--   conflito (outra consulta no horário) ou intervalo (outra consulta dentro do intervalo entre consultas).
-- A grade e o feriado continuam com quem chama (rx_na_grade e feriado_nome), como antes.
CREATE OR REPLACE FUNCTION rx_agenda_regras(p_cliente text, p_medico bigint, p_tipo bigint, p_ini timestamptz,
  p_dur_min int, p_ignorar bigint) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c record; v_ant int; v_jan int; v_buf int; v_dur int; v_fim timestamptz; v_modo boolean; v_motivo text;
BEGIN
  IF p_ini IS NULL THEN RETURN jsonb_build_object('motivo', 'horario_invalido'); END IF;
  SELECT antecedencia_minima_h, janela_agendamento_dias, buffer_min, duracao_padrao_min INTO c
  FROM cadastro WHERE cliente_id = p_cliente;
  v_ant := COALESCE(substring(btrim(COALESCE(c.antecedencia_minima_h, '')) FROM '^[0-9]{1,4}')::int, 0);
  v_jan := COALESCE(NULLIF(substring(btrim(COALESCE(c.janela_agendamento_dias, '')) FROM '^[0-9]{1,4}')::int, 0), 60);
  v_buf := COALESCE(substring(btrim(COALESCE(c.buffer_min, '')) FROM '^[0-9]{1,4}')::int, 0);
  IF p_tipo IS NOT NULL THEN
    SELECT t.duracao_min INTO v_dur FROM tipos_consulta t WHERE t.cliente_id = p_cliente AND t.id = p_tipo;
  END IF;
  IF COALESCE(v_dur, 0) <= 0 THEN v_dur := NULLIF(p_dur_min, 0); END IF;
  IF COALESCE(v_dur, 0) <= 0 THEN
    v_dur := COALESCE(NULLIF(substring(btrim(COALESCE(c.duracao_padrao_min, '')) FROM '^[0-9]{1,4}')::int, 0), 30);
  END IF;
  v_dur := least(greatest(v_dur, 5), 720);
  v_fim := p_ini + make_interval(mins => v_dur);
  v_modo := rx_modo_medicos(p_cliente);
  v_motivo := CASE
    WHEN p_ini <= now() THEN 'horario_passado'
    WHEN p_ini < now() + make_interval(hours => v_ant) THEN 'antecedencia'
    WHEN p_ini > now() + make_interval(days => v_jan) THEN 'alem_do_limite'
    WHEN rx_ocupado(p_cliente, p_medico, p_ini, v_fim, p_ignorar, v_modo) THEN 'conflito'
    WHEN v_buf > 0 AND rx_ocupado(p_cliente, p_medico, p_ini - make_interval(mins => v_buf), v_fim + make_interval(mins => v_buf),
                                  p_ignorar, v_modo) THEN 'intervalo'
    ELSE 'ok' END;
  RETURN jsonb_build_object('motivo', v_motivo, 'fim', v_fim, 'duracao_min', v_dur);
END $$;

-- ============================================================ 2) remarcação pela IA

-- rx_agenda_remarcar copiada do sql/047. Mudanças (sql/054): p_telefone passa a ser o número deste WhatsApp (o 10 manda o
-- do Webhook, nunca o da IA); a consulta tem de ser futura para ser achada; o novo fim e as regras (passado, antecedência,
-- limite de dias, conflito e intervalo) saem da rx_agenda_regras, com a duração do tipo ou a da própria consulta (o fim
-- que a IA manda é ignorado). Respostas novas: antecedencia, alem_do_limite e intervalo.
CREATE OR REPLACE FUNCTION rx_agenda_remarcar(p_cliente text, p_telefone text, p_conversa bigint, p_inicio_atual text,
  p_inicio text, p_fim text, p_fuso text, p_feriados text, p_agendamento text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_tz text; v_modo boolean; v_tel text; v_atual timestamptz; v_ini timestamptz; v_fim timestamptz; v_tipo bigint;
        v_med bigint; n int; a record; r jsonb;
BEGIN
  IF upper(btrim(COALESCE(p_agendamento, ''))) <> 'SIM' THEN RETURN 'desligado'; END IF;
  v_atual := rx_ts_ou_nulo(p_inicio_atual);
  IF v_atual IS NULL THEN RETURN 'nao_encontrado'; END IF;
  v_ini := rx_ts_ou_nulo(p_inicio);
  IF v_ini IS NULL THEN RETURN 'horario_invalido'; END IF;
  v_tel := rx_tel_chave(p_telefone);
  -- A consulta: a desta conversa ou a deste WhatsApp (DDD + 8 últimos dígitos, rx_tel_chave, com ou sem o 55 e o 9).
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
  -- Consulta ligada ao Reservio: a mudança de horário não vai para lá; a IA cancela e cria, como antes.
  IF a.externo_id IS NOT NULL OR a.externo_plataforma IS NOT NULL THEN RETURN 'integracao'; END IF;
  v_tz := COALESCE((SELECT name FROM pg_timezone_names WHERE name = btrim(COALESCE(p_fuso, ''))), 'America/Sao_Paulo');
  v_modo := rx_modo_medicos(p_cliente);
  v_med := CASE WHEN v_modo THEN a.medico_id END;
  IF v_med IS NOT NULL AND NOT rx_medico_agenda(p_cliente, v_med) THEN RETURN 'medico_invalido'; END IF;
  IF v_modo AND a.tipo_consulta_id IS NOT NULL THEN
    SELECT t.id INTO v_tipo FROM tipos_consulta t
    WHERE t.cliente_id = p_cliente AND t.id = a.tipo_consulta_id AND t.medico_id IS NOT DISTINCT FROM a.medico_id;
  END IF;
  -- sql/054: duração do tipo ou a da própria consulta; regras da agenda na rx_agenda_regras.
  r := rx_agenda_regras(p_cliente, v_med, v_tipo, v_ini, (extract(epoch FROM (a.fim - a.inicio)) / 60)::int, a.id);
  v_fim := (r->>'fim')::timestamptz;
  IF v_ini = a.inicio AND v_fim = a.fim THEN RETURN 'mesmo_horario'; END IF;
  IF r->>'motivo' IN ('horario_passado', 'antecedencia', 'alem_do_limite') THEN RETURN r->>'motivo'; END IF;
  IF upper(btrim(COALESCE(p_feriados, ''))) = 'SIM' AND feriado_nome(p_cliente, (v_ini AT TIME ZONE v_tz)::date) IS NOT NULL THEN
    RETURN 'feriado';
  END IF;
  IF NOT rx_na_grade(p_cliente, v_med, v_ini, v_fim, v_tz) THEN RETURN 'fora_da_grade'; END IF;
  IF r->>'motivo' <> 'ok' THEN RETURN r->>'motivo'; END IF;
  UPDATE agendamentos SET inicio = v_ini, fim = v_fim, lembretes_enviados = '', lembrete_tentativas = 0,
         presenca_confirmada = false, presenca_em = NULL, visto = false, alterado_por = 'ia', alterado_em = clock_timestamp()
  WHERE id = a.id;
  RETURN a.id::text;
END $$;

-- ============================================================ 3) uma retomada só por mensagem da IA

-- Retomada (follow-up) do workflow 10: cada resposta da IA agenda uma; à noite, várias da mesma conversa acordavam juntas às
-- 9:05 e todas enviavam. Antes de redigir, a retomada reserva a conversa e a última mensagem da IA: só a primeira passa.
-- Devolve true para a que pode seguir. Linhas de mais de 3 dias saem aqui mesmo.
-- (Adminer: SELECT chave, atualizado_em FROM estado_workflows WHERE workflow = '10_retomada'.)
CREATE OR REPLACE FUNCTION rx_retomada_reservar(p_conversa bigint, p_mensagem bigint) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_ok boolean;
BEGIN
  DELETE FROM estado_workflows WHERE workflow = '10_retomada' AND atualizado_em < now() - interval '3 days';
  IF p_conversa IS NULL OR p_mensagem IS NULL THEN RETURN false; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor)
  VALUES ('10_retomada', p_conversa::text || ':' || p_mensagem::text, '{}'::jsonb)
  ON CONFLICT (workflow, chave) DO NOTHING RETURNING true INTO v_ok;
  RETURN COALESCE(v_ok, false);
END $$;

-- ============================================================ 4) tentativas do lembrete

ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS lembrete_tentativas smallint NOT NULL DEFAULT 0;
COMMENT ON COLUMN agendamentos.lembrete_tentativas IS
  'Envios do lembrete que falharam seguidos (workflow 11, sql/054). Na 3ª falha o lembrete é dado como tratado e volta a 0; um envio que dá certo e a remarcação também zeram.';

-- O lembrete não saiu (o Chatwoot recusou). Conta a tentativa; na 3ª, marca o lembrete como tratado (p_marcar, a mesma
-- lista que o 11 grava quando envia) e zera a contagem. avisar = true só na primeira desistência do dia da clínica
-- (avisos_internos_dia). Devolve {desistiu, avisar, tentativas}.
CREATE OR REPLACE FUNCTION rx_lembrete_falhou(p_id bigint, p_marcar text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_n int; v_cli text; v_avisar boolean := false;
BEGIN
  UPDATE agendamentos SET lembrete_tentativas = lembrete_tentativas + 1 WHERE id = p_id
  RETURNING lembrete_tentativas, cliente_id INTO v_n, v_cli;
  IF v_n IS NULL THEN RETURN jsonb_build_object('desistiu', false, 'avisar', false, 'tentativas', 0); END IF;
  IF v_n < 3 THEN RETURN jsonb_build_object('desistiu', false, 'avisar', false, 'tentativas', v_n); END IF;
  UPDATE agendamentos SET lembretes_enviados = COALESCE(p_marcar, lembretes_enviados), lembrete_tentativas = 0 WHERE id = p_id;
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('lembrete_falhou_' || v_cli, rx_central_hoje())
  ON CONFLICT DO NOTHING RETURNING true INTO v_avisar;
  RETURN jsonb_build_object('desistiu', true, 'avisar', COALESCE(v_avisar, false), 'tentativas', v_n);
END $$;
