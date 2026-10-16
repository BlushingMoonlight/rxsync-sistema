-- RXSync: importação da agenda por planilha (DEC-093; pacote "pagamento, agenda e exclusão", PR 3). Vale para todos os
--   planos, no molde da importação de pacientes (DEC-040): o arquivo é lido no aparelho, a clínica escolhe as colunas, só
--   as colunas necessárias saem do aparelho (nada clínico: anotações e observações do outro sistema não entram), prévia
--   antes de gravar, lotes de até 500 linhas, sem duplicar e desfazer em até 7 dias.
-- O que é:
--   1) o registro de cada importação da agenda (importacoes_agenda), só com contagens;
--   2) duas colunas novas na consulta: de qual importação ela veio e se o lembrete está desligado para ela (a clínica
--      escolhe, na tela da importação, se as consultas futuras importadas recebem lembrete; começa desligado);
--   3) rx_agenda_importar (prévia e gravação), rx_agenda_importacao_desfazer e rx_agenda_importacoes (lista);
--   4) o gatilho dos avisos do Enterprise (rx_aviso_agenda, sql/021) passa a ignorar a consulta que entra por importação;
--   5) rx_clinica_apagar passa a apagar o registro das importações da agenda.
--   Regras: o paciente é ligado por rx_paciente_achar_criar (os criados ficam numa importação de pacientes de origem
--   'agenda', para o desfazer reaproveitar a regra da DEC-040); horário em conflito com outra consulta fica fora e volta
--   na lista de erros (o aparelho gera o relatório em CSV); consulta futura cancelada fica fora; consulta passada
--   cancelada entra como histórico, já tratada para a fila de espera (vaga_tratada); "já existe" = mesmo início e mesmo
--   telefone (DDD + 8), ou o mesmo código no sistema de origem. A importação não muda a DEC-027 (mensagens de
--   relacionamento só para quem já conversou) e o relac_limite_dia continua valendo.
-- Quem usa: workflow 24 (painel: agenda_importar, agenda_importacoes, agenda_importacao_desfazer; Resultados deixa de
--   fora as consultas importadas), workflow 11 (não lembra consulta com lembrete_desligado), workflow 12 (não cria a
--   consulta do Reservio quando já existe uma com o mesmo início e o mesmo telefone), workflows 25 e 31 (rx_clinica_apagar).
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE ... IF NOT EXISTS / CREATE OR REPLACE FUNCTION; não apaga nada
--   nem muda dado que já existe.
SET client_min_messages = warning;

-- 1) Importações da agenda (só contagens: sem nome de arquivo e sem dado de paciente).
CREATE TABLE IF NOT EXISTS importacoes_agenda (
  id                       bigserial   PRIMARY KEY,           -- código da importação
  cliente_id               text        NOT NULL,              -- a clínica
  sistema                  text        NOT NULL DEFAULT 'outro', -- de onde veio o arquivo: reservio ou outro (só muda como o código de origem é guardado)
  lembretes                boolean     NOT NULL DEFAULT false, -- a clínica escolheu mandar lembrete das consultas futuras importadas
  linhas                   int         NOT NULL DEFAULT 0,    -- linhas recebidas (somando os lotes)
  novas                    int         NOT NULL DEFAULT 0,    -- consultas criadas
  existentes               int         NOT NULL DEFAULT 0,    -- linhas que já eram consultas (mesmo início e telefone, ou mesmo código de origem)
  repetidas                int         NOT NULL DEFAULT 0,    -- linhas repetidas dentro do mesmo lote
  conflitos                int         NOT NULL DEFAULT 0,    -- linhas fora por conflito de horário com outra consulta
  erros                    int         NOT NULL DEFAULT 0,    -- linhas recusadas (data, nome, telefone, futura cancelada, médico ou tipo)
  canceladas               int         NOT NULL DEFAULT 0,    -- consultas passadas canceladas que entraram como histórico
  importacao_pacientes_id  bigint,                            -- importacoes_pacientes (origem 'agenda') com os pacientes criados por esta importação
  criado_em                timestamptz NOT NULL DEFAULT now(), -- quando começou
  concluida_em             timestamptz,                       -- quando o último lote foi gravado
  desfeita_em              timestamptz                        -- quando a clínica desfez; vazio = valendo
);
CREATE INDEX IF NOT EXISTS importacoes_agenda_cliente ON importacoes_agenda (cliente_id, criado_em);

-- 2) Na consulta.
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS importacao_agenda_id bigint;                       -- de qual importação da agenda veio; vazio = não importada
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS lembrete_desligado   boolean NOT NULL DEFAULT false; -- true = o workflow 11 não manda lembrete desta consulta (importada sem lembrete)
CREATE INDEX IF NOT EXISTS agendamentos_importacao ON agendamentos (importacao_agenda_id) WHERE importacao_agenda_id IS NOT NULL;

-- 3) Importa até 500 linhas. p_gravar = false só conta (prévia). Linha: {linha, inicio ('AAAA-MM-DD HH:MM', no fuso da
--   clínica), fim (idem, opcional), duracao_min (opcional), nome, telefone, servico, medico_id, tipo_id (só valem no modo
--   médicos), codigo (código no sistema de origem, opcional), cancelada (true/false), paga (true/false)}.
--   Fim vazio = duração do tipo, senão a duração informada, senão a duração padrão da clínica (vazio = 30 minutos).
--   Devolve {ok, importacao_id, linhas, novas, existentes, repetidas, conflitos, erros, canceladas, futuras,
--   pacientes_lembrete (pacientes diferentes com consulta futura nova: quantos receberiam lembrete), lembretes_clinica
--   (a clínica tem lembretes ligados?), lista_erros: [{linha, motivo}]} ou {ok: false, erro: dados | importacao | limite}.
CREATE OR REPLACE FUNCTION rx_agenda_importar(p_cliente_id text, p_linhas jsonb, p_gravar boolean, p_importacao_id bigint DEFAULT NULL,
                                              p_lembretes boolean DEFAULT false, p_sistema text DEFAULT 'outro') RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  c record; r record; v_imp bigint := p_importacao_id; v_imp_pac bigint; v_tz text; v_modo boolean; v_dur int;
  v_ini timestamptz; v_fim timestamptz; v_nome text; v_tel text; v_chave text; v_med bigint; v_tipo_id bigint; v_tipo_nome text; v_tipo_dur int; v_serv text;
  v_cod text; v_plat text; v_canc boolean; v_paga boolean; v_motivo text; v_vistos text[] := '{}'; v_k text; v_pac text;
  n_lin int := 0; n_nov int := 0; n_exi int := 0; n_rep int := 0; n_con int := 0; n_err int := 0; n_can int := 0; n_fut int := 0;
  v_pac_fut text[] := '{}'; v_erros jsonb := '[]'; v_lembr boolean;
BEGIN
  IF COALESCE(p_cliente_id, '') = '' OR p_gravar IS NULL OR jsonb_typeof(p_linhas) IS DISTINCT FROM 'array'
     OR jsonb_array_length(p_linhas) > 500 OR COALESCE(p_sistema, '') NOT IN ('reservio', 'outro') THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'dados');
  END IF;
  SELECT x.fuso_horario, x.duracao_padrao_min, x.func_lembretes, x.lembrete_horarios INTO c
  FROM cadastro x WHERE x.cliente_id = p_cliente_id ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'dados'); END IF;
  v_tz := COALESCE((SELECT name FROM pg_timezone_names WHERE name = btrim(c.fuso_horario)), 'America/Sao_Paulo');
  v_dur := CASE WHEN btrim(COALESCE(c.duracao_padrao_min, '')) ~ '^\d{1,3}$' AND btrim(c.duracao_padrao_min)::int BETWEEN 5 AND 480
                THEN btrim(c.duracao_padrao_min)::int ELSE 30 END;
  v_lembr := upper(btrim(COALESCE(c.func_lembretes, 'SIM'))) = 'SIM' AND lower(btrim(COALESCE(c.lembrete_horarios, ''))) NOT IN ('nao', 'não', '0');
  v_modo := rx_modo_medicos(p_cliente_id);
  v_plat := CASE WHEN p_sistema = 'reservio' THEN 'reservio' ELSE 'importacao' END;
  -- A mesma trava do rx_paciente_achar_criar (pacientes) e uma da agenda desta clínica.
  PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));
  PERFORM pg_advisory_xact_lock(hashtext('rx_agenda_importar:' || p_cliente_id));
  IF p_gravar THEN
    IF (SELECT count(*) FROM agendamentos WHERE cliente_id = p_cliente_id) + jsonb_array_length(p_linhas) > 200000 THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'limite');
    END IF;
    IF v_imp IS NULL THEN
      INSERT INTO importacoes_pacientes (cliente_id, origem) VALUES (p_cliente_id, 'agenda') RETURNING id INTO v_imp_pac;
      INSERT INTO importacoes_agenda (cliente_id, sistema, lembretes, importacao_pacientes_id)
      VALUES (p_cliente_id, p_sistema, COALESCE(p_lembretes, false), v_imp_pac) RETURNING id INTO v_imp;
    ELSE
      SELECT importacao_pacientes_id INTO v_imp_pac FROM importacoes_agenda
      WHERE id = v_imp AND cliente_id = p_cliente_id AND desfeita_em IS NULL AND criado_em > now() - interval '1 day';
      IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'importacao'); END IF;
    END IF;
  END IF;

  FOR r IN SELECT e.v, e.n FROM jsonb_array_elements(p_linhas) WITH ORDINALITY AS e(v, n) LOOP
    n_lin := n_lin + 1; v_motivo := NULL; v_med := NULL; v_tipo_id := NULL; v_tipo_nome := NULL; v_tipo_dur := NULL;
    IF jsonb_typeof(r.v) <> 'object' THEN v_motivo := 'linha inválida'; END IF;
    -- Data e hora no fuso da clínica.
    IF v_motivo IS NULL THEN
      IF COALESCE(r.v ->> 'inicio', '') !~ '^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}$' THEN v_motivo := 'data ou hora de início inválida';
      ELSE
        BEGIN v_ini := (replace(r.v ->> 'inicio', 'T', ' ') || ':00')::timestamp AT TIME ZONE v_tz;
        EXCEPTION WHEN others THEN v_motivo := 'data ou hora de início inválida'; END;
      END IF;
    END IF;
    IF v_motivo IS NULL AND (v_ini < now() - interval '10 years' OR v_ini > now() + interval '3 years') THEN v_motivo := 'data fora do intervalo aceito'; END IF;
    v_nome := left(btrim(regexp_replace(COALESCE(r.v ->> 'nome', ''), '\s+', ' ', 'g')), 120);
    v_tel := regexp_replace(COALESCE(r.v ->> 'telefone', ''), '\D', '', 'g');
    v_chave := rx_tel_chave(v_tel);
    IF v_motivo IS NULL AND v_nome = '' THEN v_motivo := 'sem nome'; END IF;
    IF v_motivo IS NULL AND v_chave IS NULL THEN v_motivo := 'telefone sem DDD'; END IF;
    -- Médico e tipo: só no modo médicos, e só desta clínica (o tipo precisa ser do médico).
    IF v_motivo IS NULL AND v_modo AND COALESCE(r.v ->> 'medico_id', '') <> '' THEN
      SELECT m.id INTO v_med FROM medicos m WHERE m.cliente_id = p_cliente_id AND m.id::text = btrim(r.v ->> 'medico_id');
      IF v_med IS NULL THEN v_motivo := 'médico não encontrado'; END IF;
    END IF;
    IF v_motivo IS NULL AND v_modo AND v_med IS NOT NULL AND COALESCE(r.v ->> 'tipo_id', '') <> '' THEN
      SELECT t.id, t.nome, t.duracao_min INTO v_tipo_id, v_tipo_nome, v_tipo_dur FROM tipos_consulta t
      WHERE t.cliente_id = p_cliente_id AND t.medico_id = v_med AND t.id::text = btrim(r.v ->> 'tipo_id');
      IF v_tipo_id IS NULL THEN v_motivo := 'tipo de consulta não é desse médico'; END IF;
    END IF;
    -- Fim: o informado, senão a duração do tipo, senão a informada, senão a padrão. Até 12 horas.
    IF v_motivo IS NULL THEN
      IF COALESCE(r.v ->> 'fim', '') ~ '^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}$' THEN
        BEGIN v_fim := (replace(r.v ->> 'fim', 'T', ' ') || ':00')::timestamp AT TIME ZONE v_tz;
        EXCEPTION WHEN others THEN v_fim := NULL; END;
      ELSE
        v_fim := v_ini + make_interval(mins => COALESCE(v_tipo_dur,
                   CASE WHEN COALESCE(r.v ->> 'duracao_min', '') ~ '^\d{1,3}$' AND (r.v ->> 'duracao_min')::int BETWEEN 5 AND 480
                        THEN (r.v ->> 'duracao_min')::int END, v_dur));
      END IF;
      IF v_fim IS NULL OR v_fim <= v_ini OR v_fim > v_ini + interval '12 hours' THEN v_motivo := 'fim inválido'; END IF;
    END IF;
    v_canc := COALESCE((r.v ->> 'cancelada')::boolean, false);
    v_paga := COALESCE((r.v ->> 'paga')::boolean, false);
    IF v_motivo IS NULL AND v_canc AND v_ini > now() THEN v_motivo := 'cancelada futura (fica fora)'; END IF;
    IF v_motivo IS NOT NULL THEN
      n_err := n_err + 1; v_erros := v_erros || jsonb_build_object('linha', COALESCE(r.v ->> 'linha', r.n::text), 'motivo', v_motivo);
      CONTINUE;
    END IF;
    v_cod := NULLIF(left(btrim(COALESCE(r.v ->> 'codigo', '')), 80), '');
    v_serv := left(COALESCE(v_tipo_nome, NULLIF(btrim(COALESCE(r.v ->> 'servico', '')), ''), 'Consulta'), 80);
    -- Repetida no mesmo lote.
    v_k := extract(epoch FROM v_ini)::bigint::text || '|' || v_chave;
    IF v_k = ANY (v_vistos) THEN n_rep := n_rep + 1; CONTINUE; END IF;
    v_vistos := v_vistos || v_k;
    -- Já existe: mesmo início e mesmo telefone, ou o mesmo código de origem.
    IF EXISTS (SELECT 1 FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.inicio = v_ini
                 AND COALESCE(a.servico, '') <> 'BLOQUEIO' AND rx_tel_chave(a.telefone_paciente) = v_chave)
       OR (v_cod IS NOT NULL AND EXISTS (SELECT 1 FROM agendamentos a WHERE a.cliente_id = p_cliente_id
                 AND a.externo_plataforma = v_plat AND a.externo_id = v_cod)) THEN
      n_exi := n_exi + 1; CONTINUE;
    END IF;
    -- Conflito de horário (só para consulta confirmada): fica fora e volta na lista.
    IF NOT v_canc AND rx_ocupado(p_cliente_id, v_med, v_ini, v_fim, NULL, v_modo) THEN
      n_con := n_con + 1; v_erros := v_erros || jsonb_build_object('linha', COALESCE(r.v ->> 'linha', r.n::text), 'motivo', 'conflito de horário com outra consulta');
      CONTINUE;
    END IF;
    n_nov := n_nov + 1;
    IF v_canc THEN n_can := n_can + 1; END IF;
    IF NOT v_canc AND v_ini > now() THEN n_fut := n_fut + 1; IF NOT v_chave = ANY (v_pac_fut) THEN v_pac_fut := v_pac_fut || v_chave; END IF; END IF;
    IF p_gravar THEN
      v_pac := rx_paciente_achar_criar(p_cliente_id, v_nome, v_tel);
      -- Paciente criado agora por esta importação: fica na importação de pacientes de origem 'agenda' (desfazer, DEC-040).
      UPDATE pacientes SET origem = 'agenda', importado_em = now(), importacao_id = v_imp_pac
      WHERE paciente_id = v_pac AND cliente_id = p_cliente_id AND criado_em = now() AND origem IS NULL AND importacao_id IS NULL;
      INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, visto,
                                paciente_id, medico_id, tipo_consulta_id, externo_plataforma, externo_id, vaga_tratada,
                                importacao_agenda_id, lembrete_desligado, pago_em, pago_origem)
      VALUES (p_cliente_id, v_nome, v_tel, v_serv, v_ini, v_fim, CASE WHEN v_canc THEN 'cancelado' ELSE 'confirmado' END, 'manual', true,
              v_pac, v_med, v_tipo_id, CASE WHEN v_cod IS NOT NULL THEN v_plat END, v_cod, v_canc,
              v_imp, NOT COALESCE(p_lembretes, false), CASE WHEN v_paga THEN now() END, CASE WHEN v_paga THEN 'importacao' END);
    END IF;
  END LOOP;

  IF p_gravar THEN
    UPDATE importacoes_agenda SET linhas = linhas + n_lin, novas = novas + n_nov, existentes = existentes + n_exi,
      repetidas = repetidas + n_rep, conflitos = conflitos + n_con, erros = erros + n_err, canceladas = canceladas + n_can,
      concluida_em = now()
    WHERE id = v_imp;
    UPDATE importacoes_pacientes SET linhas = linhas + n_nov, concluida_em = now(),
      novos = (SELECT count(*) FROM pacientes WHERE cliente_id = p_cliente_id AND importacao_id = v_imp_pac)
    WHERE id = v_imp_pac;
  END IF;
  RETURN jsonb_build_object('ok', true, 'importacao_id', v_imp, 'linhas', n_lin, 'novas', n_nov, 'existentes', n_exi,
    'repetidas', n_rep, 'conflitos', n_con, 'erros', n_err, 'canceladas', n_can, 'futuras', n_fut,
    'pacientes_lembrete', COALESCE(array_length(v_pac_fut, 1), 0), 'lembretes_clinica', v_lembr, 'lista_erros', v_erros);
END $$;

-- Desfaz uma importação da agenda em até 7 dias: apaga só as consultas dela que ninguém mexeu depois (sem alteração pelo
-- painel, pela IA ou pela API, sem conversa, sem lembrete enviado, sem respostas da pré-consulta e sem pagamento marcado
-- depois); depois desfaz os pacientes criados por ela, pela regra da DEC-040 (rx_importacao_desfazer: só quem não tem
-- consulta, não conversou e não foi editado). Devolve {ok, removidas, mantidas, pacientes_removidos} ou {ok: false, erro: prazo}.
CREATE OR REPLACE FUNCTION rx_agenda_importacao_desfazer(p_cliente_id text, p_importacao_id bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_imp record; v_rem int; v_tot int; v_pac jsonb;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_agenda_importar:' || p_cliente_id));
  SELECT * INTO v_imp FROM importacoes_agenda
  WHERE id = p_importacao_id AND cliente_id = p_cliente_id AND desfeita_em IS NULL AND criado_em > now() - interval '7 days';
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'prazo'); END IF;
  SELECT count(*) INTO v_tot FROM agendamentos WHERE cliente_id = p_cliente_id AND importacao_agenda_id = p_importacao_id;
  DELETE FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.importacao_agenda_id = p_importacao_id
    AND a.alterado_em IS NULL AND a.conversa_id IS NULL AND COALESCE(a.lembretes_enviados, '') = ''
    AND (a.pago_em IS NULL OR a.pago_origem = 'importacao')
    AND NOT EXISTS (SELECT 1 FROM respostas_preconsulta rp WHERE rp.cliente_id = a.cliente_id AND rp.agendamento_id = a.id);
  GET DIAGNOSTICS v_rem = ROW_COUNT;
  UPDATE importacoes_agenda SET desfeita_em = now() WHERE id = p_importacao_id;
  v_pac := CASE WHEN v_imp.importacao_pacientes_id IS NOT NULL THEN rx_importacao_desfazer(p_cliente_id, v_imp.importacao_pacientes_id) END;
  RETURN jsonb_build_object('ok', true, 'removidas', v_rem, 'mantidas', v_tot - v_rem, 'pacientes_removidos', COALESCE((v_pac ->> 'removidos')::int, 0));
END $$;

-- As últimas 20 importações da agenda da clínica (só contagens), com o prazo para desfazer.
CREATE OR REPLACE FUNCTION rx_agenda_importacoes(p_cliente_id text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', i.id, 'sistema', i.sistema, 'lembretes', i.lembretes, 'linhas', i.linhas,
           'novas', i.novas, 'existentes', i.existentes, 'repetidas', i.repetidas, 'conflitos', i.conflitos, 'erros', i.erros,
           'canceladas', i.canceladas, 'criado_em', i.criado_em, 'desfeita_em', i.desfeita_em,
           'pode_desfazer', i.desfeita_em IS NULL AND i.criado_em > now() - interval '7 days') ORDER BY i.criado_em DESC), '[]'::jsonb)
  FROM (SELECT * FROM importacoes_agenda WHERE cliente_id = p_cliente_id ORDER BY criado_em DESC LIMIT 20) i
$$;

-- 4) Avisos do Enterprise (sql/021): a mesma função, ignorando a consulta que entra por importação.
CREATE OR REPLACE FUNCTION rx_aviso_agenda() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  v_evento text; v_origem text; v_dados jsonb;
BEGIN
  IF NOT rx_aviso_ligado(NEW.cliente_id) THEN RETURN NULL; END IF;
  IF COALESCE(NEW.servico, '') = 'BLOQUEIO' THEN RETURN NULL; END IF;
  -- Importação da agenda (sql/039, DEC-093): consulta que entra por importação não gera aviso 'agendou' (seriam milhares
  -- de avisos de consultas que já existiam no outro sistema). O que mudar depois, pelo painel ou pela IA, avisa normalmente.
  IF TG_OP = 'INSERT' AND NEW.importacao_agenda_id IS NOT NULL THEN RETURN NULL; END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.status = 'confirmado' THEN v_evento := 'agendou'; END IF;
    v_origem := COALESCE(NULLIF(btrim(NEW.alterado_por), ''),
                  CASE WHEN NEW.criado_por = 'ia' THEN 'ia'
                       WHEN NEW.origem_externa IS NOT NULL OR NEW.externo_plataforma IS NOT NULL THEN 'reservio'
                       ELSE 'sistema' END);
  ELSE
    IF COALESCE(OLD.servico, '') = 'BLOQUEIO' THEN RETURN NULL; END IF;
    IF OLD.status = 'confirmado' AND NEW.status = 'cancelado' THEN v_evento := 'cancelou';
    ELSIF OLD.status = 'cancelado' AND NEW.status = 'confirmado' THEN v_evento := 'agendou';
    ELSIF OLD.status = 'confirmado' AND NEW.status = 'confirmado'
      AND (NEW.inicio IS DISTINCT FROM OLD.inicio OR NEW.fim IS DISTINCT FROM OLD.fim
           OR NEW.medico_id IS DISTINCT FROM OLD.medico_id OR NEW.tipo_consulta_id IS DISTINCT FROM OLD.tipo_consulta_id) THEN
      v_evento := 'remarcou';
    END IF;
    v_origem := CASE WHEN NEW.alterado_em IS DISTINCT FROM OLD.alterado_em AND NULLIF(btrim(NEW.alterado_por), '') IS NOT NULL
                     THEN btrim(NEW.alterado_por) ELSE 'sistema' END;
  END IF;
  IF v_evento IS NULL THEN RETURN NULL; END IF;
  v_dados := jsonb_build_object('consulta', rx_aviso_consulta(NEW));
  IF v_evento = 'remarcou' THEN
    v_dados := v_dados || jsonb_build_object('anterior', jsonb_build_object('inicio', rx_aviso_iso(OLD.inicio, OLD.cliente_id), 'fim', rx_aviso_iso(OLD.fim, OLD.cliente_id),
                 'medico_id', OLD.medico_id, 'tipo_consulta_id', OLD.tipo_consulta_id));
  END IF;
  INSERT INTO avisos_saida (cliente_id, evento, origem, dados) VALUES (NEW.cliente_id, v_evento, v_origem, v_dados);
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  -- À prova de falha: a consulta é gravada mesmo se o aviso der erro.
  RAISE WARNING 'rx_aviso_agenda (consulta %): %', NEW.id, SQLERRM;
  RETURN NULL;
END $$;


-- 5) Fim do teste e do contrato: a mesma do sql/038, com o registro das importações da agenda.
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
  DELETE FROM pacientes_exclusoes   WHERE cliente_id = p_cliente_id;
  DELETE FROM importacoes_pacientes WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes             WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pacientes', n);
  RETURN r::json;
END $$;

