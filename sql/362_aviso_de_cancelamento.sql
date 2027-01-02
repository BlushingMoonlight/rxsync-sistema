-- 362 - O aviso ao paciente quando a equipe cancela a consulta (DEC-600).
-- O que é: ao cancelar pelo painel com a caixa "Avisar o paciente no WhatsApp" marcada, o aviso entra na mesma fila do aviso de
--   remarcação (remarcacao_avisos, sql/200): espera 1 minuto, é conferido de novo e sai pela conversa do WhatsApp da clínica.
--   "Desfazer o cancelamento" dentro do minuto segura o aviso. O texto é fixo, aprovado pelo Jean em 01/01/2027:
--   "Oi, Ana! Aqui é da Clínica Exemplo. A clínica precisou cancelar a sua consulta de terça, 12/01, às 14h. Se quiser marcar
--   outro dia, é só responder por aqui que eu vejo os horários."
--   1) remarcacao_avisos.tipo: remarcacao (o de sempre) ou cancelamento (de_inicio e para_inicio iguais, o horário cancelado);
--   2) rx_de_clinica: "da Clínica X", "do Consultório X", "de X", a mesma regra do scripts/de_clinica.mjs (DEC-500), e "da X" em "Aqui é da X";
--   3) rx_cancelamento_aviso_motivo, _texto, _previa e _agendar: as irmãs das rx_remarcacao_aviso_* (sql/200);
--   4) rx_remarcacao_aviso_pegar (cópia do sql/200): na hora de sair, o de cancelamento é conferido e montado pelas de cima.
--   Só sai para a consulta futura, que não é bloqueio, com telefone válido ou conversa, sem o "Não contatar", que não foi o
--   próprio paciente quem cancelou, e uma vez só por consulta. Quem nunca conversou no WhatsApp da clínica não recebe (o 24).
-- Quem usa: o 24 (agenda_cancelar com avisar_paciente, e agenda_aviso_previa com cancelar).
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não aqui; só quando a equipe marca a caixa.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE remarcacao_avisos ADD COLUMN IF NOT EXISTS tipo text NOT NULL DEFAULT 'remarcacao'; -- remarcacao ou cancelamento
COMMENT ON COLUMN remarcacao_avisos.tipo IS 'sql/362 (DEC-600): remarcacao (a consulta mudou de horário) ou cancelamento (a equipe cancelou; de_inicio e para_inicio são o horário cancelado).';

CREATE OR REPLACE FUNCTION rx_de_clinica(p_nome text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN n !~ '[[:alnum:]]' THEN 'da nossa clínica'
              WHEN p IN ('clinica', 'policlinica', 'dra', 'doutora') OR n ~ '^[^[:alnum:]]*[Dd][Rr]\.?(ª|a([^[:alpha:]]|$))' OR s = 'nossa clinica' THEN 'da ' || n
              WHEN p IN ('consultorio', 'instituto', 'centro', 'espaco', 'hospital', 'laboratorio', 'ambulatorio', 'nucleo', 'grupo', 'estudio', 'studio', 'dr', 'doutor') THEN 'do ' || n
              ELSE 'de ' || n END
  FROM (SELECT n, s, substring(s FROM '^[a-z]*') AS p
          FROM (SELECT n, regexp_replace(lower(translate(n, 'áàâãäéêèëíìîïóòôõöúùûüçÁÀÂÃÄÉÊÈËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ', 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC')), '^[^a-z0-9]+', '') AS s
                  FROM (SELECT btrim(COALESCE(p_nome, '')) AS n) a) b) c;
$$;
COMMENT ON FUNCTION rx_de_clinica(text) IS 'O nome da clínica com "da", "do" ou "de" (sql/362), a mesma regra da deClinica() do scripts/de_clinica.mjs (DEC-500). Quem usa: rx_cancelamento_aviso_texto.';

-- Por que a consulta não tem o aviso de cancelamento (NULL = pode ter). p_cancelada: false antes de cancelar (a prévia).
CREATE OR REPLACE FUNCTION rx_cancelamento_aviso_motivo(p_cliente text, p_agendamento bigint, p_cancelada boolean) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE a record; v_tel text;
BEGIN
  SELECT g.status, g.servico, g.inicio, g.telefone_paciente, g.paciente_id, g.conversa_id, g.motivo_cancelamento INTO a
    FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND THEN RETURN 'Consulta não encontrada.'; END IF;
  IF COALESCE(a.servico, '') = 'BLOQUEIO' OR a.inicio <= now() THEN RETURN 'Só a consulta que ainda vai acontecer tem aviso ao paciente.'; END IF;
  IF a.status <> (CASE WHEN p_cancelada THEN 'cancelado' ELSE 'confirmado' END) THEN RETURN 'A consulta mudou antes de o aviso sair.'; END IF;
  IF p_cancelada AND COALESCE(a.motivo_cancelamento, '') = 'paciente' THEN RETURN 'Foi o paciente quem pediu o cancelamento.'; END IF;
  v_tel := regexp_replace(COALESCE(a.telefone_paciente, ''), '\D', '', 'g');
  IF a.conversa_id IS NULL AND rx_tel_chave(v_tel) IS NULL THEN RETURN 'A consulta não tem um telefone válido do paciente.'; END IF;
  -- O "Não contatar", como no aviso de remarcação (sql/200): pelo telefone, pelo paciente ou por quem já usou a conversa.
  IF (v_tel <> '' AND rx_nao_contatar(p_cliente, v_tel))
     OR EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente AND p.paciente_id = a.paciente_id AND p.nao_contatar_em IS NOT NULL)
     OR (a.conversa_id IS NOT NULL AND (
           EXISTS (SELECT 1 FROM agendamentos o WHERE o.cliente_id = p_cliente AND o.conversa_id = a.conversa_id
                     AND regexp_replace(COALESCE(o.telefone_paciente, ''), '\D', '', 'g') <> ''
                     AND (rx_nao_contatar(p_cliente, o.telefone_paciente)
                          OR EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente AND p.paciente_id = o.paciente_id AND p.nao_contatar_em IS NOT NULL)))
        OR EXISTS (SELECT 1 FROM atendimento_chamados c WHERE c.cliente_id = p_cliente AND c.conversa_id = a.conversa_id
                     AND regexp_replace(COALESCE(c.telefone, ''), '\D', '', 'g') <> '' AND rx_nao_contatar(p_cliente, c.telefone)))) THEN
    RETURN 'O paciente pediu para não receber mensagens.';
  END IF;
  IF EXISTS (SELECT 1 FROM remarcacao_avisos r WHERE r.cliente_id = p_cliente AND r.agendamento_id = p_agendamento AND r.tipo = 'cancelamento' AND r.status = 'enviada'
               AND r.de_inicio = a.inicio) THEN
    RETURN 'O paciente já foi avisado deste cancelamento.';
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_cancelamento_aviso_motivo(text, bigint, boolean) IS 'Por que a consulta não tem o aviso de cancelamento ao paciente (NULL = pode ter). sql/362, DEC-600. Quem usa: as rx_cancelamento_aviso_* e a rx_remarcacao_aviso_pegar.';

CREATE OR REPLACE FUNCTION rx_cancelamento_aviso_texto(p_cliente text, p_agendamento bigint) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN a.primeiro = '' THEN 'Oi!' ELSE 'Oi, ' || upper(left(a.primeiro, 1)) || lower(substr(a.primeiro, 2)) || '!' END
         || ' Aqui é ' || regexp_replace(rx_de_clinica(x.nome_exibicao), '^de ', 'da ') || '. A clínica precisou cancelar a sua consulta de '
         || regexp_replace(regexp_replace(regexp_replace(rx_remarcacao_quando(a.inicio, x.fuso_horario), '(\d\d):00$', '\1h'), '(\d\d):(\d\d)$', '\1h\2'), ' 0(\dh\d*)$', ' \1')
         || '. Se quiser marcar outro dia, é só responder por aqui que eu vejo os horários.'
    FROM (SELECT g.inicio, split_part(regexp_replace(btrim(COALESCE(g.nome_paciente, '')), '\s+', ' ', 'g'), ' ', 1) AS primeiro
            FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento) a,
         (SELECT c.nome_exibicao, c.fuso_horario FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1) x;
$$;
COMMENT ON FUNCTION rx_cancelamento_aviso_texto(text, bigint) IS 'O texto fixo do aviso de cancelamento ao paciente, só com dados do banco (sql/362, DEC-600; aprovado pelo Jean). Quem usa: a prévia e o aviso.';

-- O texto que a janela de cancelar mostra, sem gravar nada: {pode_avisar: true, texto} ou {pode_avisar: false, motivo}.
CREATE OR REPLACE FUNCTION rx_cancelamento_aviso_previa(p_cliente text, p_agendamento bigint) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v_motivo text := rx_cancelamento_aviso_motivo(p_cliente, p_agendamento, false);
BEGIN
  IF v_motivo IS NOT NULL THEN RETURN jsonb_build_object('pode_avisar', false, 'motivo', v_motivo); END IF;
  RETURN jsonb_build_object('pode_avisar', true, 'texto', rx_cancelamento_aviso_texto(p_cliente, p_agendamento));
END $$;
COMMENT ON FUNCTION rx_cancelamento_aviso_previa(text, bigint) IS 'O texto do aviso de cancelamento antes de cancelar, sem gravar nada (sql/362, DEC-600). Quem usa: o 24 (agenda_aviso_previa com cancelar).';

-- Depois de a consulta ser cancelada (o agenda_cancelar já gravou): põe o aviso para sair em 1 minuto. Nunca dá erro: o
-- cancelamento já está gravado. Um aviso de remarcação que ainda espera desta consulta sai da fila (não faz mais sentido).
CREATE OR REPLACE FUNCTION rx_cancelamento_aviso_agendar(p_cliente text, p_agendamento bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_motivo text; v_texto text; v_id bigint; v_sai timestamptz; v_ini timestamptz;
BEGIN
  SELECT g.inicio INTO v_ini FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento FOR UPDATE;
  v_motivo := rx_cancelamento_aviso_motivo(p_cliente, p_agendamento, true);
  IF v_motivo IS NOT NULL THEN RETURN jsonb_build_object('agendado', false, 'motivo', v_motivo); END IF;
  UPDATE remarcacao_avisos SET status = 'substituida', texto = '', terminado_em = now()
   WHERE cliente_id = p_cliente AND agendamento_id = p_agendamento AND status = 'esperando';
  v_texto := rx_cancelamento_aviso_texto(p_cliente, p_agendamento);
  INSERT INTO remarcacao_avisos (cliente_id, agendamento_id, de_inicio, para_inicio, texto, tipo)
  VALUES (p_cliente, p_agendamento, v_ini, v_ini, v_texto, 'cancelamento') RETURNING id, sair_em INTO v_id, v_sai;
  RETURN jsonb_build_object('agendado', true, 'id', v_id, 'texto', v_texto, 'sai_em', v_sai, 'desfazer', false);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_cancelamento_aviso_agendar: %', SQLERRM;
  RETURN jsonb_build_object('agendado', false, 'motivo', 'Não deu para preparar o aviso ao paciente agora.');
END $$;
COMMENT ON FUNCTION rx_cancelamento_aviso_agendar(text, bigint) IS 'Põe o aviso de cancelamento ao paciente para sair em 1 minuto (sql/362, DEC-600). Nunca dá erro. Quem usa: o 24 (agenda_cancelar com avisar_paciente).';

-- rx_remarcacao_aviso_pegar copiada do sql/200 (a versão em vigor). Muda só o que depende do tipo: o motivo e o texto.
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
    'texto', CASE WHEN r.tipo = 'cancelamento' THEN rx_cancelamento_aviso_texto(p_cliente, r.agendamento_id) ELSE rx_remarcacao_aviso_texto(p_cliente, r.de_inicio, r.para_inicio, a.medico_id) END, 'conversa_id', a.conversa_id,
    'conta_id', COALESCE(a.conta_id, 1), 'inbox_id', v_inbox, 'telefone_full', v_tel, 'telefone_busca', right(v_tel, 8));
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_pegar(text, bigint) IS 'O aviso de remarcação (sql/200, DEC-366) ou de cancelamento (sql/362, DEC-600): na hora de sair, reserva o aviso, confere tudo de novo e monta o texto. Quem usa: workflow 24.';

SELECT rx_leitura_liberar();
