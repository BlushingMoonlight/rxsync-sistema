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
--        franquia, como o link de pagamento (sql/044).
--   O texto é o da prancheta, feito só com o que está no banco, nunca da IA: "Sua consulta de terça, 15/12, às 09:00 mudou
--   para quinta, 17/12, às 13:30, com a Dra. Ana Lima. Se não puder, é só responder aqui." (sem médico, sem o "com ...";
--   o artigo vem do "Dra." ou do "Dr." do nome). Com o Reservio conectado (rx_agenda_reservio_exige), não há "Desfazer".
--   Só sai para a consulta futura e confirmada, que não é bloqueio, com telefone válido e sem o "Não contatar", e só se,
--   na hora de sair, ela ainda estiver no horário novo (o "Desfazer" ou outra remarcação no meio do minuto seguram o aviso).
-- Quem usa: o workflow 24 (as quatro funções). O agendamentos.inicio_anterior é gravado por qualquer mudança de horário.
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE e o gatilho recriado). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- 1) O horário de antes ------------------------------------------------------------------------------------------------
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS inicio_anterior timestamptz; -- o início antes da última mudança de horário (gatilho do sql/200); vazio = nunca mudou
COMMENT ON COLUMN agendamentos.inicio_anterior IS 'O início da consulta antes da última mudança de horário, gravado pelo gatilho agendamentos_inicio_anterior (sql/200, DEC-366). É o "de" do aviso de remarcação ao paciente.';

CREATE OR REPLACE FUNCTION rx_agenda_inicio_anterior() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.inicio_anterior := OLD.inicio;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_agenda_inicio_anterior() IS 'Gatilho (sql/200, DEC-366): guarda em inicio_anterior o início de antes quando o horário da consulta muda.';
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
CREATE INDEX IF NOT EXISTS remarcacao_avisos_esperando ON remarcacao_avisos (cliente_id, agendamento_id) WHERE status IN ('esperando', 'enviando');
CREATE INDEX IF NOT EXISTS remarcacao_avisos_criado ON remarcacao_avisos (criado_em);

-- O dia e a hora do jeito da prancheta: "terça, 15/12, às 09:00".
CREATE OR REPLACE FUNCTION rx_remarcacao_quando(p_inicio timestamptz, p_fuso text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT (ARRAY['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'])[EXTRACT(DOW FROM l)::int + 1]
         || ', ' || to_char(l, 'DD/MM') || ', às ' || to_char(l, 'HH24:MI')
  FROM (SELECT p_inicio AT TIME ZONE (CASE WHEN btrim(COALESCE(p_fuso, '')) IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha')
                                           THEN btrim(p_fuso) ELSE 'America/Sao_Paulo' END) AS l) x;
$$;
COMMENT ON FUNCTION rx_remarcacao_quando(timestamptz, text) IS 'Arrastar para remarcar (sql/200): o dia da semana, a data e a hora no fuso da clínica, como no texto do aviso ao paciente ("terça, 15/12, às 09:00").';

-- 3) Pôr o aviso para sair em 1 minuto ---------------------------------------------------------------------------------
-- Chamada pelo 24 depois de o agenda_editar gravar (ok), com a caixa marcada. Devolve {agendado: true, id, texto, sai_em,
-- desfazer} ou {agendado: false, motivo}. Nunca dá erro: a remarcação já está gravada e não volta por causa do aviso.
-- O "de" é o horário que o paciente conhecia: se outro aviso desta consulta ainda espera (remarcou duas vezes dentro do
-- minuto), o "de" é o dele, e ele sai da fila (substituído); se a consulta voltou a esse horário, nenhum aviso sai.
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_agendar(p_cliente text, p_agendamento bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c record; a record; v_tel text; v_de timestamptz; v_medico text; v_texto text; v_id bigint; v_sai timestamptz;
BEGIN
  -- Aviso que ficou parado (a execução do n8n caiu no meio do minuto): não sai mais e o texto é apagado.
  UPDATE remarcacao_avisos SET status = 'nao_enviada', motivo = 'O envio parou no meio.', texto = '', terminado_em = now()
   WHERE cliente_id = p_cliente AND status IN ('esperando', 'enviando') AND sair_em < now() - interval '10 minutes';

  SELECT x.fuso_horario, rx_agenda_reservio_exige(p_cliente) AS reservio INTO c
    FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('agendado', false, 'motivo', 'Clínica não encontrada.'); END IF;
  SELECT g.id, g.status, g.servico, g.inicio, g.inicio_anterior, g.telefone_paciente, g.paciente_id, g.medico_id, g.conversa_id INTO a
    FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND THEN RETURN jsonb_build_object('agendado', false, 'motivo', 'Consulta não encontrada.'); END IF;
  IF COALESCE(a.servico, '') = 'BLOQUEIO' OR a.status <> 'confirmado' OR a.inicio <= now() THEN
    RETURN jsonb_build_object('agendado', false, 'motivo', 'Só a consulta futura e confirmada tem aviso ao paciente.');
  END IF;
  v_tel := regexp_replace(COALESCE(a.telefone_paciente, ''), '\D', '', 'g');
  IF a.conversa_id IS NULL AND rx_tel_chave(v_tel) IS NULL THEN
    RETURN jsonb_build_object('agendado', false, 'motivo', 'A consulta não tem um telefone válido do paciente: o aviso não foi enviado.');
  END IF;
  IF (v_tel <> '' AND rx_nao_contatar(p_cliente, v_tel))
     OR EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente AND p.paciente_id = a.paciente_id AND p.nao_contatar_em IS NOT NULL) THEN
    RETURN jsonb_build_object('agendado', false, 'motivo', 'O paciente pediu para não receber mensagens: o aviso não foi enviado.');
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

  SELECT btrim(m.nome) INTO v_medico FROM medicos m WHERE m.cliente_id = p_cliente AND m.id = a.medico_id;
  v_texto := 'Sua consulta de ' || rx_remarcacao_quando(v_de, c.fuso_horario) || ' mudou para '
          || rx_remarcacao_quando(a.inicio, c.fuso_horario)
          -- "com a Dra. Ana Lima", "com o Dr. Bruno"; o nome sem "Dr." ou "Dra." vai sem artigo.
          || CASE WHEN COALESCE(v_medico, '') = '' THEN ''
                  WHEN v_medico ~* '^dra\.?\s' THEN ', com a ' || left(v_medico, 120)
                  WHEN v_medico ~* '^dr\.?\s' THEN ', com o ' || left(v_medico, 120)
                  ELSE ', com ' || left(v_medico, 120) END
          || '. Se não puder, é só responder aqui.';
  INSERT INTO remarcacao_avisos (cliente_id, agendamento_id, de_inicio, para_inicio, texto)
  VALUES (p_cliente, p_agendamento, v_de, a.inicio, v_texto) RETURNING id, sair_em INTO v_id, v_sai;
  -- Com o Reservio não há "Desfazer" (DEC-363, resposta 3): voltar seria outra reserva lá.
  RETURN jsonb_build_object('agendado', true, 'id', v_id, 'texto', v_texto, 'sai_em', v_sai, 'desfazer', NOT c.reservio);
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
-- horário novo, e o paciente não pediu para não receber. Devolve {sai: true, id, cliente_id, texto, conversa_id,
-- conta_id, inbox_id, telefone_full, telefone_busca} ou {sai: false, motivo}.
CREATE OR REPLACE FUNCTION rx_remarcacao_aviso_pegar(p_cliente text, p_aviso bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r remarcacao_avisos%ROWTYPE; a record; v_inbox text; v_tel text; v_motivo text;
BEGIN
  UPDATE remarcacao_avisos SET status = 'enviando'
   WHERE cliente_id = p_cliente AND id = p_aviso AND status = 'esperando' AND sair_em <= now() + interval '5 seconds'
  RETURNING * INTO r;
  IF NOT FOUND THEN RETURN jsonb_build_object('sai', false, 'motivo', 'O aviso não está mais esperando (desfeito, substituído ou já enviado).'); END IF;
  SELECT g.status, g.servico, g.inicio, g.telefone_paciente, g.paciente_id, g.conversa_id, g.conta_id INTO a
    FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = r.agendamento_id;
  v_tel := regexp_replace(COALESCE(a.telefone_paciente, ''), '\D', '', 'g');
  IF a.status IS DISTINCT FROM 'confirmado' THEN v_motivo := 'A consulta não está mais confirmada.';
  ELSIF a.inicio IS DISTINCT FROM r.para_inicio THEN v_motivo := 'A consulta mudou de novo antes de o aviso sair.';
  ELSIF a.inicio <= now() THEN v_motivo := 'A consulta já começou.';
  ELSIF (v_tel <> '' AND rx_nao_contatar(p_cliente, v_tel))
     OR EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente AND p.paciente_id = a.paciente_id AND p.nao_contatar_em IS NOT NULL) THEN
    v_motivo := 'O paciente pediu para não receber mensagens.';
  ELSIF a.conversa_id IS NULL AND rx_tel_chave(v_tel) IS NULL THEN v_motivo := 'A consulta não tem um telefone válido do paciente.';
  END IF;
  IF v_motivo IS NOT NULL THEN
    UPDATE remarcacao_avisos SET status = 'nao_enviada', motivo = v_motivo, texto = '', terminado_em = now() WHERE id = r.id;
    RETURN jsonb_build_object('sai', false, 'motivo', v_motivo);
  END IF;
  SELECT COALESCE(NULLIF(btrim(x.inbox_id_whatsapp), ''), NULLIF(btrim(x.inbox_id), '')) INTO v_inbox
    FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  RETURN jsonb_build_object('sai', true, 'id', r.id, 'cliente_id', p_cliente, 'texto', r.texto, 'conversa_id', a.conversa_id,
    'conta_id', COALESCE(a.conta_id, 1), 'inbox_id', v_inbox, 'telefone_full', v_tel, 'telefone_busca', right(v_tel, 8));
END $$;
COMMENT ON FUNCTION rx_remarcacao_aviso_pegar(text, bigint) IS 'Arrastar para remarcar (sql/200, DEC-366): na hora de sair, reserva o aviso e confere a consulta e o "Não contatar" de novo. Quem usa: workflow 24.';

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

-- A leitura do orquestrador (sql/194) passa a ler a tabela e a coluna novas.
SELECT rx_leitura_liberar();
