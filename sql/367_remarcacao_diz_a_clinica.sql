-- 367 - O aviso de que a consulta mudou de horário cumprimenta e diz de que clínica é (DEC-615).
-- O que é: o texto fixo da remarcação feita pela equipe (sql/200, DEC-366), com as palavras aprovadas pelo Jean em 02/01/2027:
--   "Oi, Ana! Aqui é da Clínica Exemplo. A sua consulta de terça, 15/12, às 9h, mudou para quinta, 17/12, às 13h30, com a Dra. Ana
--   Lima. Se não puder, é só responder por aqui que eu vejo outro horário."
--   1) rx_remarcacao_aviso_texto: ganha a consulta entre os argumentos, para achar o primeiro nome do paciente. Sem o nome, "Oi!"; sem o
--      nome da clínica, "da nossa clínica"; sem médico, sem o "com ...". A hora é a do aviso de cancelamento ("9h", "13h30");
--   2) rx_remarcacao_aviso_agendar e rx_remarcacao_aviso_previa (cópias do sql/200) e rx_remarcacao_aviso_pegar (cópia do sql/362): só
--      passam a consulta ao texto. Nenhuma regra de quando o aviso sai muda;
--   3) sai a rx_remarcacao_aviso_texto antiga, que só as três chamavam.
-- Quem usa: o 24 (agenda_editar com avisar_paciente, e agenda_aviso_previa).
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não aqui; só quando a equipe marca a caixa.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_texto(p_cliente text, p_agendamento bigint, p_de timestamptz, p_para timestamptz, p_medico bigint)
RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE v_fuso text; v_clinica text; v_primeiro text; v_medico text; v_de text; v_para text;
BEGIN
  SELECT x.fuso_horario, x.nome_exibicao INTO v_fuso, v_clinica FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  SELECT split_part(regexp_replace(btrim(COALESCE(g.nome_paciente, '')), '\s+', ' ', 'g'), ' ', 1) INTO v_primeiro
    FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  SELECT btrim(m.nome) INTO v_medico FROM medicos m WHERE m.cliente_id = p_cliente AND m.id = p_medico;
  -- "às 09:00" vira "às 9h" e "às 13:30", "às 13h30", como no aviso de cancelamento (sql/362).
  v_de := regexp_replace(regexp_replace(regexp_replace(rx_remarcacao_quando(p_de, v_fuso), '(\d\d):00$', '\1h'), '(\d\d):(\d\d)$', '\1h\2'), ' 0(\dh\d*)$', ' \1');
  v_para := regexp_replace(regexp_replace(regexp_replace(rx_remarcacao_quando(p_para, v_fuso), '(\d\d):00$', '\1h'), '(\d\d):(\d\d)$', '\1h\2'), ' 0(\dh\d*)$', ' \1');
  RETURN CASE WHEN COALESCE(v_primeiro, '') = '' THEN 'Oi!' ELSE 'Oi, ' || upper(left(v_primeiro, 1)) || lower(substr(v_primeiro, 2)) || '!' END
    || ' Aqui é ' || regexp_replace(rx_de_clinica(v_clinica), '^de ', 'da ') || '. A sua consulta de ' || v_de || ', mudou para ' || v_para
    -- "com a Dra. Ana Lima", "com o Dr. Bruno"; o nome sem "Dr." ou "Dra." vai sem artigo.
    || CASE WHEN COALESCE(v_medico, '') = '' THEN ''
            WHEN v_medico ~* '^dra\.?\s' THEN ', com a ' || left(v_medico, 120)
            WHEN v_medico ~* '^dr\.?\s' THEN ', com o ' || left(v_medico, 120)
            ELSE ', com ' || left(v_medico, 120) END
    || '. Se não puder, é só responder por aqui que eu vejo outro horário.';
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_texto(text, bigint, timestamptz, timestamptz, bigint) IS 'O texto fixo do aviso de remarcação ao paciente, só com dados do banco (sql/367, DEC-615; aprovado pelo Jean). Quem usa: a prévia e o aviso.';

-- Cópia do sql/200: só o texto recebe a consulta.
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_agendar(p_cliente text, p_agendamento bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE a record; v_de timestamptz; v_texto text; v_id bigint; v_sai timestamptz; v_motivo text;
BEGIN
  PERFORM 1 FROM agendamentos WHERE cliente_id = p_cliente AND id = p_agendamento FOR UPDATE;
  -- Aviso que ficou parado (a execução do n8n caiu no meio do minuto): não sai mais e o texto é apagado.
  UPDATE remarcacao_avisos SET status = 'nao_enviada', motivo = 'O envio parou no meio.', texto = '', terminado_em = now()
   WHERE cliente_id = p_cliente AND status IN ('esperando', 'enviando') AND sair_em < now() - interval '10 minutes';

  v_motivo := rx_remarcacao_aviso_motivo(p_cliente, p_agendamento);
  IF v_motivo IS NOT NULL THEN RETURN jsonb_build_object('agendado', false, 'motivo', v_motivo); END IF;
  SELECT g.inicio, g.inicio_anterior, g.inicio_mudou_em, g.medico_id INTO a FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF a.inicio_mudou_em IS NULL OR a.inicio_mudou_em <= now() - interval '30 seconds' THEN
    RETURN jsonb_build_object('agendado', false, 'motivo', 'O horário da consulta não mudou agora: nenhum aviso sai.');
  END IF;

  -- O horário que o paciente conhecia: o do aviso que ainda espera (que sai da fila) ou o de antes desta mudança.
  SELECT r.de_inicio INTO v_de FROM remarcacao_avisos r
   WHERE r.cliente_id = p_cliente AND r.agendamento_id = p_agendamento AND r.status = 'esperando'
   ORDER BY r.id DESC LIMIT 1;
  UPDATE remarcacao_avisos SET status = 'substituida', texto = '', terminado_em = now()
   WHERE cliente_id = p_cliente AND agendamento_id = p_agendamento AND status = 'esperando';
  v_de := COALESCE(v_de, a.inicio_anterior);
  IF v_de IS NULL THEN RETURN jsonb_build_object('agendado', false, 'motivo', 'O horário da consulta não mudou: nenhum aviso sai.'); END IF;
  IF v_de = a.inicio THEN
    RETURN jsonb_build_object('agendado', false, 'motivo', 'A consulta voltou ao horário que o paciente já conhecia: nenhum aviso sai.');
  END IF;

  v_texto := rx_remarcacao_aviso_texto(p_cliente, p_agendamento, v_de, a.inicio, a.medico_id);
  INSERT INTO remarcacao_avisos (cliente_id, agendamento_id, de_inicio, para_inicio, texto)
  VALUES (p_cliente, p_agendamento, v_de, a.inicio, v_texto) RETURNING id, sair_em INTO v_id, v_sai;
  -- Com o Reservio não há "Desfazer" (DEC-363, resposta 3): voltar seria outra reserva lá.
  RETURN jsonb_build_object('agendado', true, 'id', v_id, 'texto', v_texto, 'sai_em', v_sai, 'desfazer', NOT rx_agenda_reservio_exige(p_cliente));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_remarcacao_aviso_agendar: %', SQLERRM;
  RETURN jsonb_build_object('agendado', false, 'motivo', 'Não deu para preparar o aviso ao paciente agora.');
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_agendar(text, bigint) IS 'Arrastar para remarcar (sql/200, DEC-366): põe o aviso ao paciente para sair em 1 minuto, com o texto fixo do sql/367. Nunca dá erro. Quem usa: workflow 24.';

-- Cópia do sql/200: só o texto recebe a consulta.
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_previa(p_cliente text, p_agendamento bigint, p_para timestamptz)
RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE a record; v_de timestamptz; v_motivo text;
BEGIN
  v_motivo := rx_remarcacao_aviso_motivo(p_cliente, p_agendamento);
  IF v_motivo IS NOT NULL THEN RETURN jsonb_build_object('pode_avisar', false, 'motivo', v_motivo); END IF;
  IF p_para IS NULL OR p_para <= now() THEN RETURN jsonb_build_object('pode_avisar', false, 'motivo', 'Escolha um horário que ainda não passou.'); END IF;
  SELECT g.inicio, g.medico_id INTO a FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  SELECT r.de_inicio INTO v_de FROM remarcacao_avisos r
   WHERE r.cliente_id = p_cliente AND r.agendamento_id = p_agendamento AND r.status = 'esperando' ORDER BY r.id DESC LIMIT 1;
  v_de := COALESCE(v_de, a.inicio);
  IF v_de = p_para THEN
    RETURN jsonb_build_object('pode_avisar', false, 'motivo', 'É o horário que o paciente já conhece: nenhum aviso sai.');
  END IF;
  RETURN jsonb_build_object('pode_avisar', true, 'texto', rx_remarcacao_aviso_texto(p_cliente, p_agendamento, v_de, p_para, a.medico_id),
    'desfazer', NOT rx_agenda_reservio_exige(p_cliente));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_remarcacao_aviso_previa: %', SQLERRM;
  RETURN jsonb_build_object('pode_avisar', false, 'motivo', 'Não deu para preparar o aviso ao paciente agora.');
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_previa(text, bigint, timestamptz) IS 'Arrastar para remarcar (sql/200, DEC-366): o texto que o paciente receberia se a consulta fosse para o horário dado, sem gravar nada. Quem usa: workflow 24 (agenda_aviso_previa).';

-- Cópia do sql/362: só o texto da remarcação recebe a consulta.
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_pegar(p_cliente text, p_aviso bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r remarcacao_avisos%ROWTYPE; a record; v_inbox text; v_tel text; v_motivo text;
BEGIN
  UPDATE remarcacao_avisos SET status = 'enviando'
   WHERE cliente_id = p_cliente AND id = p_aviso AND status = 'esperando' AND sair_em <= now() + interval '5 seconds'
  RETURNING * INTO r;
  IF NOT FOUND THEN RETURN jsonb_build_object('sai', false, 'motivo', 'O aviso não está mais esperando (desfeito, substituído ou já enviado).'); END IF;
  SELECT g.inicio, g.telefone_paciente, g.conversa_id, g.conta_id, g.medico_id INTO a
    FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = r.agendamento_id;
  v_tel := regexp_replace(COALESCE(a.telefone_paciente, ''), '\D', '', 'g');
  v_motivo := CASE WHEN r.tipo = 'cancelamento' THEN rx_cancelamento_aviso_motivo(p_cliente, r.agendamento_id, true) ELSE rx_remarcacao_aviso_motivo(p_cliente, r.agendamento_id) END;
  IF v_motivo IS NULL AND a.inicio IS DISTINCT FROM r.para_inicio THEN v_motivo := 'A consulta mudou de novo antes de o aviso sair.'; END IF;
  IF v_motivo IS NOT NULL THEN
    UPDATE remarcacao_avisos SET status = 'nao_enviada', motivo = v_motivo, texto = '', terminado_em = now() WHERE id = r.id;
    RETURN jsonb_build_object('sai', false, 'motivo', v_motivo);
  END IF;
  SELECT COALESCE(NULLIF(btrim(x.inbox_id_whatsapp), ''), NULLIF(btrim(x.inbox_id), '')) INTO v_inbox
    FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  RETURN jsonb_build_object('sai', true, 'id', r.id, 'cliente_id', p_cliente,
    'texto', CASE WHEN r.tipo = 'cancelamento' THEN rx_cancelamento_aviso_texto(p_cliente, r.agendamento_id) ELSE rx_remarcacao_aviso_texto(p_cliente, r.agendamento_id, r.de_inicio, r.para_inicio, a.medico_id) END, 'conversa_id', a.conversa_id,
    'conta_id', COALESCE(a.conta_id, 1), 'inbox_id', v_inbox, 'telefone_full', v_tel, 'telefone_busca', right(v_tel, 8));
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_pegar(text, bigint) IS 'O aviso de remarcação (sql/200, DEC-366) ou de cancelamento (sql/362, DEC-600): na hora de sair, reserva o aviso, confere tudo de novo e monta o texto. Quem usa: workflow 24.';

DROP FUNCTION IF EXISTS rx_remarcacao_aviso_texto(text, timestamptz, timestamptz, bigint);

SELECT rx_leitura_liberar();
