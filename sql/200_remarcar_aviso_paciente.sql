SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/200 · Arrastar para remarcar: o aviso ao paciente, 1 minuto depois, cancelável pelo "Desfazer" (DEC-363, DEC-366).
-- O que é: o passo 3 da fila do docs/front/arrastar-remarcar.md (seção 5). Quando a equipe remarca pelo painel com a caixa
--   "Avisar o paciente no WhatsApp" marcada, o workflow 24 grava a remarcação como sempre (o mesmo agenda_editar, com as
--   mesmas conferências) e põe o aviso aqui, esperando 1 minuto. Passado o minuto, o 24 pega o aviso, confere de novo e
--   manda pela conversa do WhatsApp da clínica. O "Desfazer" (o 24 volta a consulta ao horário antigo) cancela o aviso.
--     1) agendamentos.inicio_anterior: o horário de antes da última mudança de horário, gravado por um gatilho (o
--        agenda_editar é uma consulta só, e o aviso precisa do "de");
--     2) a tabela remarcacao_avisos: uma linha por aviso, com o texto fixo (apagado quando o aviso termina);
--     3) rx_remarcacao_aviso_agendar(clínica, consulta): monta o texto e põe o aviso para sair em 1 minuto;
--     4) rx_remarcacao_aviso_desfazer(clínica, consulta, aviso): o "Desfazer" cancela o aviso que ainda espera;
--     5) rx_remarcacao_aviso_pegar(clínica, aviso): na hora de sair, confere tudo de novo e reserva o envio;
--     6) rx_remarcacao_aviso_marcar(clínica, aviso, aceito, conversa, conta): grava o resultado e conta 1 mensagem na
--        franquia, como o link de pagamento (sql/044);
--     7) rx_remarcacao_aviso_previa(clínica, consulta, horário novo): o texto que a janela mostra antes de "Remarcar",
--        com a mesma montagem (rx_remarcacao_aviso_texto) e sem gravar nada;
--     8) rx_remarcacao_livres(clínica, consulta, de, até): os horários livres para onde a consulta pode ir (o passo 2 da
--        fila), de 15 em 15 minutos, com a grade, o conflito e os feriados; com o Reservio, os livres vêm do 12;
--     9) rx_painel_acao_nivel (cópia do sql/149) com as duas leituras novas para o dono e a equipe.
--   O texto é o da prancheta, feito só com o que está no banco, nunca da IA: "Sua consulta de terça, 15/12, às 09:00 mudou
--   para quinta, 17/12, às 13:30, com a Dra. Ana Lima. Se não puder, é só responder aqui." (sem médico, sem o "com ...";
--   o artigo vem do "Dra." ou do "Dr." do nome). Com o Reservio conectado (rx_agenda_reservio_exige), não há "Desfazer".
--   Só sai para a consulta futura e confirmada, que não é bloqueio, com telefone válido e sem o "Não contatar", e só se,
--   na hora de sair, ela ainda estiver no horário novo (o "Desfazer" ou outra remarcação no meio do minuto seguram o aviso).
-- Quem usa: o workflow 24 (agenda_editar, agenda_aviso_previa e agenda_livres). O agendamentos.inicio_anterior é gravado por qualquer mudança de horário.
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE e o gatilho recriado). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- 1) O horário de antes ------------------------------------------------------------------------------------------------
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS inicio_anterior timestamptz; -- o início antes da última mudança de horário (gatilho do sql/200); vazio = nunca mudou
COMMENT ON COLUMN agendamentos.inicio_anterior IS 'O início da consulta antes da última mudança de horário, gravado pelo gatilho agendamentos_inicio_anterior (sql/200, DEC-366). É o "de" do aviso de remarcação ao paciente.';
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS inicio_mudou_em timestamptz; -- quando o horário mudou pela última vez (gatilho do sql/200); vazio = nunca mudou
COMMENT ON COLUMN agendamentos.inicio_mudou_em IS 'Quando o início da consulta mudou pela última vez (clock_timestamp), gravado pelo gatilho agendamentos_inicio_anterior (sql/200, DEC-366). O aviso de remarcação ao paciente só é agendado logo depois de uma mudança de horário (30 segundos): a edição que não muda o horário não avisa de uma mudança antiga.';

CREATE OR REPLACE FUNCTION rx_agenda_inicio_anterior() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.inicio_anterior := OLD.inicio;
  NEW.inicio_mudou_em := clock_timestamp();
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_agenda_inicio_anterior() IS 'Gatilho (sql/200, DEC-366): guarda em inicio_anterior o início de antes e em inicio_mudou_em a hora da mudança, quando o horário da consulta muda.';
DROP TRIGGER IF EXISTS agendamentos_inicio_anterior ON agendamentos;
CREATE TRIGGER agendamentos_inicio_anterior BEFORE UPDATE OF inicio ON agendamentos
  FOR EACH ROW WHEN (OLD.inicio IS DISTINCT FROM NEW.inicio) EXECUTE FUNCTION rx_agenda_inicio_anterior();

-- 2) Os avisos ---------------------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS remarcacao_avisos (
  id              bigserial   PRIMARY KEY,                       -- número do aviso (a tela recebe para o "Desfazer")
  cliente_id      text        NOT NULL,                          -- a clínica
  agendamento_id  bigint      NOT NULL,                          -- a consulta remarcada
  de_inicio       timestamptz NOT NULL,                          -- o horário que o paciente conhecia
  para_inicio     timestamptz NOT NULL,                          -- o horário novo
  texto           text        NOT NULL DEFAULT '',               -- a mensagem fixa; apagada quando o aviso termina
  status          text        NOT NULL DEFAULT 'esperando',      -- esperando, enviando, enviada, desfeita, substituida ou nao_enviada
  motivo          text        NOT NULL DEFAULT '',               -- por que não saiu (em palavra)
  sair_em         timestamptz NOT NULL DEFAULT now() + interval '1 minute', -- quando pode sair (1 minuto depois de remarcar)
  conversa_id     bigint,                                        -- a conversa do Chatwoot usada no envio
  criado_em       timestamptz NOT NULL DEFAULT now(),            -- quando a equipe remarcou
  terminado_em    timestamptz                                    -- quando saiu, foi desfeito ou ficou sem sair
);
COMMENT ON TABLE remarcacao_avisos IS 'Arrastar para remarcar (sql/200, DEC-366): o aviso ao paciente que a equipe pediu ao remarcar, esperando 1 minuto para sair (cancelável pelo "Desfazer"). O texto é apagado quando o aviso termina. Quem grava: workflow 24.';
COMMENT ON COLUMN remarcacao_avisos.id IS 'O número do aviso; a tela recebe para o "Desfazer". (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.cliente_id IS 'A clínica da consulta remarcada. (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.agendamento_id IS 'A consulta remarcada (agendamentos.id). (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.de_inicio IS 'O horário que o paciente conhecia (o "de" do texto). (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.para_inicio IS 'O horário novo da consulta (o "para" do texto). (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.texto IS 'A mensagem fixa da prancheta; apagada quando o aviso termina. (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.status IS 'esperando, enviando, enviada, desfeita, substituida ou nao_enviada. (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.motivo IS 'Por que o aviso não saiu, em palavra; vazio quando saiu ou ainda espera. (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.sair_em IS 'Quando o aviso pode sair: 1 minuto depois de remarcar. (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.conversa_id IS 'A conversa do Chatwoot usada no envio; vazio se não saiu. (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.criado_em IS 'Quando a equipe remarcou e pediu o aviso. (sql/200, DEC-366)';
COMMENT ON COLUMN remarcacao_avisos.terminado_em IS 'Quando o aviso saiu, foi desfeito, substituído ou ficou sem sair; vazio enquanto espera. (sql/200, DEC-366)';
CREATE INDEX IF NOT EXISTS remarcacao_avisos_esperando ON remarcacao_avisos (cliente_id, agendamento_id) WHERE status IN ('esperando', 'enviando');
CREATE INDEX IF NOT EXISTS remarcacao_avisos_criado ON remarcacao_avisos (criado_em);
-- A segunda rede contra a mensagem em dobro (a primeira é a trava da consulta na rx_remarcacao_aviso_agendar): no máximo
-- um aviso esperando por consulta.
CREATE UNIQUE INDEX IF NOT EXISTS remarcacao_avisos_um_esperando ON remarcacao_avisos (cliente_id, agendamento_id) WHERE status = 'esperando';

-- O dia e a hora do jeito da prancheta: "terça, 15/12, às 09:00".
CREATE OR REPLACE FUNCTION rx_remarcacao_quando(p_inicio timestamptz, p_fuso text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT (ARRAY['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'])[EXTRACT(DOW FROM l)::int + 1]
         || ', ' || to_char(l, 'DD/MM') || ', às ' || to_char(l, 'HH24:MI')
  FROM (SELECT p_inicio AT TIME ZONE (CASE WHEN btrim(COALESCE(p_fuso, '')) IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha')
                                           THEN btrim(p_fuso) ELSE 'America/Sao_Paulo' END) AS l) x;
$$;
COMMENT ON FUNCTION rx_remarcacao_quando(timestamptz, text) IS 'Arrastar para remarcar (sql/200): o dia da semana, a data e a hora no fuso da clínica, como no texto do aviso ao paciente ("terça, 15/12, às 09:00").';

-- Por que esta consulta não tem aviso ao paciente (NULL = pode ter): bloqueio, cancelada, passada, sem telefone válido
-- nem conversa, o "Não contatar" (pelo telefone da consulta, pelo paciente dela ou por quem já usou a conversa dela) ou,
-- com o Reservio conectado, o horário ainda não confirmado lá (sem a reserva, ou a reserva em outro horário: o 12 não
-- respondeu). A mesma regra na prévia, ao pôr na fila e (de novo) na hora de sair.
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_motivo(p_cliente text, p_agendamento bigint) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE a record; v_tel text;
BEGIN
  SELECT g.status, g.servico, g.inicio, g.telefone_paciente, g.paciente_id, g.conversa_id, g.externo_id, g.externo_inicio INTO a
    FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND THEN RETURN 'Consulta não encontrada.'; END IF;
  IF COALESCE(a.servico, '') = 'BLOQUEIO' OR a.status <> 'confirmado' OR a.inicio <= now() THEN
    RETURN 'Só a consulta futura e confirmada tem aviso ao paciente.';
  END IF;
  v_tel := regexp_replace(COALESCE(a.telefone_paciente, ''), '\D', '', 'g');
  IF a.conversa_id IS NULL AND rx_tel_chave(v_tel) IS NULL THEN RETURN 'A consulta não tem um telefone válido do paciente.'; END IF;
  IF (v_tel <> '' AND rx_nao_contatar(p_cliente, v_tel))
     OR EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente AND p.paciente_id = a.paciente_id AND p.nao_contatar_em IS NOT NULL)
     -- O contato da conversa: a mensagem vai pela conversa gravada na consulta, que pode ser de outro telefone (quem
     -- marcou pelo paciente). Quem já usou essa conversa (outra consulta ou um chamado) e pediu para não receber, não recebe.
     OR (a.conversa_id IS NOT NULL AND (
           EXISTS (SELECT 1 FROM agendamentos o WHERE o.cliente_id = p_cliente AND o.conversa_id = a.conversa_id
                     AND regexp_replace(COALESCE(o.telefone_paciente, ''), '\D', '', 'g') <> ''
                     AND (rx_nao_contatar(p_cliente, o.telefone_paciente)
                          OR EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente AND p.paciente_id = o.paciente_id AND p.nao_contatar_em IS NOT NULL)))
        OR EXISTS (SELECT 1 FROM atendimento_chamados c WHERE c.cliente_id = p_cliente AND c.conversa_id = a.conversa_id
                     AND regexp_replace(COALESCE(c.telefone, ''), '\D', '', 'g') <> '' AND rx_nao_contatar(p_cliente, c.telefone)))) THEN
    RETURN 'O paciente pediu para não receber mensagens.';
  END IF;
  -- Com o Reservio conectado, só avisa o horário que o Reservio gravou (B2 da revisão do #476): o 12 sem resposta deixa
  -- a consulta sem a reserva ou com a reserva no horário de antes, e o paciente não recebe um horário que lá não existe.
  IF rx_agenda_reservio_exige(p_cliente) AND (a.externo_id IS NULL OR a.externo_inicio IS DISTINCT FROM a.inicio) THEN
    RETURN 'O Reservio ainda não confirmou o horário novo: nenhum aviso sai.';
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_motivo(text, bigint) IS 'Arrastar para remarcar (sql/200, DEC-366): por que a consulta não tem aviso ao paciente (NULL = pode ter). Quem usa: as rx_remarcacao_aviso_*.';

-- O texto fixo da prancheta: "Sua consulta de terça, 15/12, às 09:00 mudou para quinta, 17/12, às 13:30, com a Dra. Ana
-- Lima. Se não puder, é só responder aqui." Só com o que está no banco; o mesmo na prévia e no aviso.
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_texto(p_cliente text, p_de timestamptz, p_para timestamptz, p_medico bigint)
RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE v_fuso text; v_medico text;
BEGIN
  SELECT x.fuso_horario INTO v_fuso FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  SELECT btrim(m.nome) INTO v_medico FROM medicos m WHERE m.cliente_id = p_cliente AND m.id = p_medico;
  RETURN 'Sua consulta de ' || rx_remarcacao_quando(p_de, v_fuso) || ' mudou para ' || rx_remarcacao_quando(p_para, v_fuso)
    -- "com a Dra. Ana Lima", "com o Dr. Bruno"; o nome sem "Dr." ou "Dra." vai sem artigo.
    || CASE WHEN COALESCE(v_medico, '') = '' THEN ''
            WHEN v_medico ~* '^dra\.?\s' THEN ', com a ' || left(v_medico, 120)
            WHEN v_medico ~* '^dr\.?\s' THEN ', com o ' || left(v_medico, 120)
            ELSE ', com ' || left(v_medico, 120) END
    || '. Se não puder, é só responder aqui.';
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_texto(text, timestamptz, timestamptz, bigint) IS 'Arrastar para remarcar (sql/200, DEC-366): o texto fixo do aviso ao paciente (o da prancheta), só com dados do banco. Quem usa: a prévia e o aviso.';

-- 3) Pôr o aviso para sair em 1 minuto ---------------------------------------------------------------------------------
-- Chamada pelo 24 depois de o agenda_editar gravar (ok), com a caixa marcada. Devolve {agendado: true, id, texto, sai_em,
-- desfazer} ou {agendado: false, motivo}. Nunca dá erro: a remarcação já está gravada e não volta por causa do aviso.
-- O "de" é o horário que o paciente conhecia: se outro aviso desta consulta ainda espera (remarcou duas vezes dentro do
-- minuto), o "de" é o dele, e ele sai da fila (substituído); se a consulta voltou a esse horário, nenhum aviso sai.
-- Duas remarcações juntas da mesma consulta não deixam dois avisos (B1 da revisão do #476): a função começa trancando a
-- consulta, e a outra chamada espera esta terminar; o índice remarcacao_avisos_um_esperando é a segunda rede.
-- Só agenda logo depois de uma mudança de horário (B3): o agenda_editar que não muda o horário não avisa de uma
-- remarcação antiga (inicio_mudou_em, do gatilho, nos últimos 30 segundos).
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

  v_texto := rx_remarcacao_aviso_texto(p_cliente, v_de, a.inicio, a.medico_id);
  INSERT INTO remarcacao_avisos (cliente_id, agendamento_id, de_inicio, para_inicio, texto)
  VALUES (p_cliente, p_agendamento, v_de, a.inicio, v_texto) RETURNING id, sair_em INTO v_id, v_sai;
  -- Com o Reservio não há "Desfazer" (DEC-363, resposta 3): voltar seria outra reserva lá.
  RETURN jsonb_build_object('agendado', true, 'id', v_id, 'texto', v_texto, 'sai_em', v_sai, 'desfazer', NOT rx_agenda_reservio_exige(p_cliente));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_remarcacao_aviso_agendar: %', SQLERRM;
  RETURN jsonb_build_object('agendado', false, 'motivo', 'Não deu para preparar o aviso ao paciente agora.');
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_agendar(text, bigint) IS 'Arrastar para remarcar (sql/200, DEC-366): põe o aviso ao paciente para sair em 1 minuto, com o texto fixo da prancheta. Nunca dá erro. Quem usa: workflow 24.';

-- 4) O "Desfazer" ------------------------------------------------------------------------------------------------------
-- O 24 chama depois de o agenda_editar voltar a consulta ao horário antigo (ok). Só cancela o aviso desta consulta que
-- ainda espera. Devolve {desfeito, mensagem}.
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_desfazer(p_cliente text, p_agendamento bigint, p_aviso bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_status text;
BEGIN
  UPDATE remarcacao_avisos SET status = 'desfeita', texto = '', terminado_em = now()
   WHERE cliente_id = p_cliente AND agendamento_id = p_agendamento AND id = p_aviso AND status = 'esperando';
  IF FOUND THEN RETURN jsonb_build_object('desfeito', true, 'mensagem', 'A consulta voltou ao horário antigo. Nenhuma mensagem foi enviada ao paciente.'); END IF;
  SELECT r.status INTO v_status FROM remarcacao_avisos r WHERE r.cliente_id = p_cliente AND r.agendamento_id = p_agendamento AND r.id = p_aviso;
  IF v_status IN ('enviando', 'enviada') THEN
    RETURN jsonb_build_object('desfeito', false, 'mensagem', 'A consulta voltou ao horário antigo, mas o aviso já tinha saído para o paciente.');
  END IF;
  RETURN jsonb_build_object('desfeito', false, 'mensagem', 'A consulta voltou ao horário antigo.');
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_desfazer(text, bigint, bigint) IS 'Arrastar para remarcar (sql/200, DEC-366): o "Desfazer" cancela o aviso ao paciente que ainda espera. Quem usa: workflow 24.';

-- 5) Na hora de sair ---------------------------------------------------------------------------------------------------
-- Reserva o aviso (esperando → enviando, uma vez só) e confere de novo: a consulta continua confirmada, futura e no
-- horário novo, e o paciente não pediu para não receber. O texto é montado de novo na hora (rx_remarcacao_aviso_texto), com
-- o médico de agora: trocar o médico no meio do minuto não manda o nome antigo. Devolve {sai: true, id, cliente_id, texto, conversa_id,
-- conta_id, inbox_id, telefone_full, telefone_busca} ou {sai: false, motivo}.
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
  v_motivo := rx_remarcacao_aviso_motivo(p_cliente, r.agendamento_id);
  IF v_motivo IS NULL AND a.inicio IS DISTINCT FROM r.para_inicio THEN v_motivo := 'A consulta mudou de novo antes de o aviso sair.'; END IF;
  IF v_motivo IS NOT NULL THEN
    UPDATE remarcacao_avisos SET status = 'nao_enviada', motivo = v_motivo, texto = '', terminado_em = now() WHERE id = r.id;
    RETURN jsonb_build_object('sai', false, 'motivo', v_motivo);
  END IF;
  SELECT COALESCE(NULLIF(btrim(x.inbox_id_whatsapp), ''), NULLIF(btrim(x.inbox_id), '')) INTO v_inbox
    FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  RETURN jsonb_build_object('sai', true, 'id', r.id, 'cliente_id', p_cliente,
    'texto', rx_remarcacao_aviso_texto(p_cliente, r.de_inicio, r.para_inicio, a.medico_id), 'conversa_id', a.conversa_id,
    'conta_id', COALESCE(a.conta_id, 1), 'inbox_id', v_inbox, 'telefone_full', v_tel, 'telefone_busca', right(v_tel, 8));
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_pegar(text, bigint) IS 'Arrastar para remarcar (sql/200, DEC-366): na hora de sair, reserva o aviso, confere a consulta, o "Não contatar" e o Reservio de novo e monta o texto com o médico de agora. Quem usa: workflow 24.';

-- 6) Depois do envio ---------------------------------------------------------------------------------------------------
-- Aceito (o Chatwoot devolveu a mensagem com id): enviada, guarda a conversa na consulta e conta 1 mensagem enviada na
-- franquia (como o link de pagamento, sql/044). Não aceito ou sem conversa: não enviada, com o motivo. O texto sai.
-- Erro no envio não tenta de novo (pode ter chegado ao paciente).
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_marcar(p_cliente text, p_aviso bigint, p_aceito boolean, p_conversa bigint,
  p_conta bigint, p_motivo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ag bigint;
BEGIN
  IF NOT COALESCE(p_aceito, false) THEN
    UPDATE remarcacao_avisos SET status = 'nao_enviada', texto = '', terminado_em = now(),
           motivo = COALESCE(NULLIF(left(btrim(COALESCE(p_motivo, '')), 200), ''), 'O WhatsApp não aceitou a mensagem.')
     WHERE cliente_id = p_cliente AND id = p_aviso AND status = 'enviando';
    RETURN jsonb_build_object('enviado', false);
  END IF;
  UPDATE remarcacao_avisos SET status = 'enviada', texto = '', motivo = '', conversa_id = p_conversa, terminado_em = now()
   WHERE cliente_id = p_cliente AND id = p_aviso AND status = 'enviando'
  RETURNING agendamento_id INTO v_ag;
  IF FOUND THEN
    UPDATE agendamentos SET conversa_id = COALESCE(conversa_id, p_conversa), conta_id = COALESCE(conta_id, p_conta, 1)
     WHERE cliente_id = p_cliente AND id = v_ag;
    INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas)
    VALUES (p_cliente, (now() AT TIME ZONE 'America/Sao_Paulo')::date, 0, 1)
    ON CONFLICT (cliente_id, dia) DO UPDATE SET enviadas = uso_mensagens.enviadas + 1, atualizado_em = now();
  END IF;
  RETURN jsonb_build_object('enviado', true);
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_marcar(text, bigint, boolean, bigint, bigint, text) IS 'Arrastar para remarcar (sql/200, DEC-366): grava o resultado do aviso ao paciente e conta 1 mensagem enviada na franquia. Quem usa: workflow 24.';

-- 7) A prévia do texto, antes de gravar --------------------------------------------------------------------------------
-- A janela de remarcar mostra o texto que o paciente vai receber (DEC-363, resposta 2) antes de "Remarcar". A mesma
-- montagem do aviso (rx_remarcacao_aviso_texto), só com o que está no banco, e nada é gravado. O "de" é o horário que o
-- paciente conhece: o do aviso que ainda espera (remarcou dentro do minuto) ou o de agora. Devolve {pode_avisar: true,
-- texto, desfazer} ou {pode_avisar: false, motivo} (sem a caixa, a janela diz por quê).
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
  RETURN jsonb_build_object('pode_avisar', true, 'texto', rx_remarcacao_aviso_texto(p_cliente, v_de, p_para, a.medico_id),
    'desfazer', NOT rx_agenda_reservio_exige(p_cliente));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_remarcacao_aviso_previa: %', SQLERRM;
  RETURN jsonb_build_object('pode_avisar', false, 'motivo', 'Não deu para preparar o aviso ao paciente agora.');
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_previa(text, bigint, timestamptz) IS 'Arrastar para remarcar (sql/200, DEC-366): o texto que o paciente receberia se a consulta fosse para o horário dado, sem gravar nada. Quem usa: workflow 24 (agenda_aviso_previa).';

-- 8) Os horários livres de uma consulta --------------------------------------------------------------------------------
-- Os horários para onde a consulta pode ir, de 15 em 15 minutos (DEC-363, resposta 5), entre dois dias (até 14), com as
-- conferências do agenda_editar: cabe inteira na grade (a do médico dela no modo médicos, como o editar), não bate em
-- outra consulta (rx_ocupado, sem contar ela mesma) e ainda não passou; e, como pede o desenho, fora dos feriados da
-- clínica (com o func_feriados ligado; os dias em que ela marcou que atende contam). A mesma duração e o mesmo médico.
-- Com o Reservio conectado, os livres são os de lá: devolve {reservio: true} e o painel pede ao 12 (integracao_horarios),
-- como na Nova consulta. Devolve {ok, reservio, duracao_min, livres: [{inicio, fim}]} (até 400) ou {ok: false, mensagem}.
CREATE OR REPLACE FUNCTION rx_remarcacao_livres(p_cliente text, p_agendamento bigint, p_de date, p_ate date)
RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE a record; v_tz text; v_modo boolean; v_feriados boolean; v_dur interval; v jsonb;
BEGIN
  SELECT CASE WHEN btrim(COALESCE(x.fuso_horario, '')) IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha')
              THEN btrim(x.fuso_horario) ELSE 'America/Sao_Paulo' END,
         upper(btrim(COALESCE(x.func_feriados, 'SIM'))) = 'SIM' INTO v_tz, v_feriados
    FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  SELECT g.id, g.status, g.servico, g.inicio, g.fim, g.medico_id INTO a FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Consulta não encontrada.'); END IF;
  IF COALESCE(a.servico, '') = 'BLOQUEIO' OR a.status <> 'confirmado' OR a.inicio <= now() THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Só a consulta futura e confirmada muda de horário por aqui.');
  END IF;
  IF p_de IS NULL OR p_ate IS NULL OR p_ate < p_de OR p_ate - p_de > 13 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Escolha até 14 dias.');
  END IF;
  IF rx_agenda_reservio_exige(p_cliente) THEN
    RETURN jsonb_build_object('ok', true, 'reservio', true, 'livres', '[]'::jsonb);
  END IF;
  v_modo := rx_modo_medicos(p_cliente);
  v_dur := GREATEST(a.fim - a.inicio, interval '15 minutes');
  SELECT COALESCE(jsonb_agg(jsonb_build_object('inicio', to_char(s.ini AT TIME ZONE v_tz, 'YYYY-MM-DD"T"HH24:MI:SS') || rx_remarcacao_deslocamento(s.ini, v_tz),
                                               'fim', to_char((s.ini + v_dur) AT TIME ZONE v_tz, 'YYYY-MM-DD"T"HH24:MI:SS') || rx_remarcacao_deslocamento(s.ini + v_dur, v_tz))
                            ORDER BY s.ini), '[]'::jsonb) INTO v
    FROM (SELECT ((d::date + make_interval(mins => m)) AT TIME ZONE v_tz) AS ini, d::date AS dia
            FROM generate_series(GREATEST(p_de, (now() AT TIME ZONE v_tz)::date), p_ate, interval '1 day') d,
                 generate_series(0, 1425, 15) m) s
   WHERE s.ini > now() AND s.ini <> a.inicio
     AND NOT (v_feriados AND feriado_nome(p_cliente, s.dia) IS NOT NULL)
     AND CASE WHEN v_modo AND a.medico_id IS NOT NULL THEN rx_na_grade(p_cliente, a.medico_id, s.ini, s.ini + v_dur, v_tz)
              ELSE rx_na_grade(p_cliente, NULL, s.ini, s.ini + v_dur, v_tz) END
     AND NOT rx_ocupado(p_cliente, a.medico_id, s.ini, s.ini + v_dur, a.id, v_modo)
   LIMIT 400;
  RETURN jsonb_build_object('ok', true, 'reservio', false, 'duracao_min', (EXTRACT(EPOCH FROM v_dur) / 60)::int, 'livres', v);
END $$;
COMMENT ON FUNCTION rx_remarcacao_livres(text, bigint, date, date) IS 'Arrastar para remarcar (sql/200, DEC-366): os horários livres de uma consulta (de 15 em 15 minutos, a mesma duração e o mesmo médico), com a grade, o conflito e os feriados; com o Reservio conectado, só diz reservio = true (os livres vêm do 12). Quem usa: workflow 24 (agenda_livres).';

-- O deslocamento do fuso no horário dado ("-03:00"), para o painel receber a hora local com o fuso.
CREATE OR REPLACE FUNCTION rx_remarcacao_deslocamento(p_quando timestamptz, p_tz text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN o < interval '0' THEN '-' ELSE '+' END || to_char(abs(EXTRACT(EPOCH FROM o))::int / 3600, 'FM00') || ':'
         || to_char((abs(EXTRACT(EPOCH FROM o))::int % 3600) / 60, 'FM00')
  FROM (SELECT (p_quando AT TIME ZONE p_tz) - (p_quando AT TIME ZONE 'UTC') AS o) x;
$$;
COMMENT ON FUNCTION rx_remarcacao_deslocamento(timestamptz, text) IS 'Arrastar para remarcar (sql/200): o deslocamento do fuso ("-03:00") num horário.';

-- 9) As duas leituras novas do painel, para o dono e a equipe ----------------------------------------------------------
-- rx_painel_acao_nivel copiada do sql/149 (a versão em vigor), com a agenda_livres e a agenda_aviso_previa em "todos".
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
COMMENT ON FUNCTION rx_painel_acao_nivel(text) IS 'Quem pode cada ação do painel: todos (dono e equipe) ou só o dono (DEC-115). Desde o sql/137, também a assinatura_escolher_plano (DEC-283); desde o sql/149, a assinatura_indicacao (DEC-299); desde o sql/200, a agenda_livres e a agenda_aviso_previa (DEC-366).';

-- A leitura do orquestrador (sql/194) passa a ler a tabela e a coluna novas.
SELECT rx_leitura_liberar();
