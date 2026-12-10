SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/174 · A importação da agenda aceita o arquivo .ics (Google Agenda, Outlook e Calendário do iPhone), no molde da
-- DEC-093 (DEC-328, a decisão do Jean de 10/12/2026).
-- O que é: o painel lê o arquivo .ics no aparelho (o arquivo nunca sai do navegador) e manda ao workflow 24 só as
--   colunas da lista fechada da DEC-093 (início, fim, nome, telefone, código e cancelada), com o sistema de origem 'ics'.
--   Nada clínico: a descrição e o local do evento ficam no aparelho (só servem para achar um telefone). Nenhuma chamada
--   ao Google, à Microsoft nem à Apple.
--   1) importacoes_agenda ganha a contagem das consultas que entraram sem telefone (sem_telefone), e o sistema pode ser
--      'ics' (a origem do arquivo, para a lista das importações e o desfazer);
--   2) rx_agenda_importar: cópia da do sql/039, com os trechos marcados "sql/174":
--      - aceita p_sistema = 'ics';
--      - do .ics, a linha sem telefone entra: sem paciente ligado (o paciente é achado pelo telefone e pelo nome; nenhum
--        paciente sem telefone é criado) e com o lembrete desligado sempre, mesmo que a clínica escolha mandar lembrete
--        das futuras. O telefone que veio e não serve continua recusado ("telefone sem DDD"); da planilha, o telefone
--        continua obrigatório;
--      - sem telefone, "já existe" é o mesmo código de origem (o UID do evento) ou o mesmo início com o mesmo nome numa
--        consulta também sem telefone; a repetida no mesmo lote, o mesmo início e o mesmo nome;
--      - devolve também sem_telefone (quantas das novas entram sem telefone), que a prévia mostra;
--   3) rx_agenda_importacoes: cópia da do sql/039, com o sem_telefone.
-- Quem usa: workflow 24 (agenda_importar, agenda_importacoes), o painel (Agenda › Ajustes da agenda › Integração e
--   planilhas › Importar a agenda de outro sistema).
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS, CREATE OR REPLACE FUNCTION, COMMENT); não apaga nada nem muda dado
--   que já existe.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_agenda_importar e rx_agenda_importacoes
--   (sql/039); só os trechos marcados "sql/174" mudam.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) a importação
ALTER TABLE importacoes_agenda ADD COLUMN IF NOT EXISTS sem_telefone int NOT NULL DEFAULT 0; -- consultas novas que entraram sem telefone (só do .ics): sem paciente ligado e sem lembrete (sql/174)
COMMENT ON COLUMN importacoes_agenda.sem_telefone IS 'Consultas novas que entraram sem telefone (só do arquivo .ics, sql/174, DEC-328): sem paciente ligado e sem lembrete.';
COMMENT ON COLUMN importacoes_agenda.sistema IS 'De onde veio o arquivo: reservio, outro (planilha de outro sistema) ou ics (o arquivo .ics do Google Agenda, do Outlook ou do Calendário do iPhone, sql/174). Só muda como o código de origem é guardado e o que a lista mostra.';

-- ============================================================ 2) a importação (cópia do sql/039, com o .ics)
-- Importa até 500 linhas. p_gravar = false só conta (prévia). Linha: {linha, inicio ('AAAA-MM-DD HH:MM', no fuso da
--   clínica), fim (idem, opcional), duracao_min (opcional), nome, telefone (sql/174: vazio só do .ics), servico,
--   medico_id, tipo_id (só valem no modo médicos), codigo (código no sistema de origem, opcional; do .ics, tirado do UID
--   do evento), cancelada (true/false), paga (true/false)}.
--   Devolve {ok, importacao_id, linhas, novas, existentes, repetidas, conflitos, erros, canceladas, futuras,
--   sem_telefone (sql/174), pacientes_lembrete, lembretes_clinica, lista_erros: [{linha, motivo}]} ou
--   {ok: false, erro: dados | importacao | limite}.
CREATE OR REPLACE FUNCTION rx_agenda_importar(p_cliente_id text, p_linhas jsonb, p_gravar boolean, p_importacao_id bigint DEFAULT NULL,
                                              p_lembretes boolean DEFAULT false, p_sistema text DEFAULT 'outro') RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  c record; r record; v_imp bigint := p_importacao_id; v_imp_pac bigint; v_tz text; v_modo boolean; v_dur int;
  v_ini timestamptz; v_fim timestamptz; v_nome text; v_tel text; v_chave text; v_med bigint; v_tipo_id bigint; v_tipo_nome text; v_tipo_dur int; v_serv text;
  v_cod text; v_plat text; v_canc boolean; v_paga boolean; v_motivo text; v_vistos text[] := '{}'; v_k text; v_pac text;
  n_lin int := 0; n_sem int := 0; n_nov int := 0; n_exi int := 0; n_rep int := 0; n_con int := 0; n_err int := 0; n_can int := 0; n_fut int := 0;
  v_pac_fut text[] := '{}'; v_erros jsonb := '[]'; v_lembr boolean;
BEGIN
  IF COALESCE(p_cliente_id, '') = '' OR p_gravar IS NULL OR jsonb_typeof(p_linhas) IS DISTINCT FROM 'array'
     OR jsonb_array_length(p_linhas) > 500 OR COALESCE(p_sistema, '') NOT IN ('reservio', 'outro', 'ics') THEN   -- sql/174: 'ics'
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
    -- sql/174: do arquivo .ics, o telefone vazio vale (a consulta entra sem telefone, sem paciente ligado e sem lembrete);
    --   o telefone que veio e não serve continua recusado. Da planilha, o telefone continua obrigatório.
    IF v_motivo IS NULL AND v_chave IS NULL AND NOT (p_sistema = 'ics' AND v_tel = '') THEN v_motivo := 'telefone sem DDD'; END IF;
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
    -- sql/174: sem telefone, a chave é o início e o nome (minúsculas).
    v_k := extract(epoch FROM v_ini)::bigint::text || '|' || COALESCE(v_chave, 'nome:' || lower(v_nome));
    IF v_k = ANY (v_vistos) THEN n_rep := n_rep + 1; CONTINUE; END IF;
    v_vistos := v_vistos || v_k;
    -- Já existe: mesmo início e mesmo telefone, ou o mesmo código de origem. sql/174: sem telefone, mesmo início, sem
    --   telefone também e o mesmo nome (minúsculas).
    IF EXISTS (SELECT 1 FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.inicio = v_ini
                 AND COALESCE(a.servico, '') <> 'BLOQUEIO' AND rx_tel_chave(a.telefone_paciente) = v_chave)
       OR (v_chave IS NULL AND EXISTS (SELECT 1 FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.inicio = v_ini
                 AND COALESCE(a.servico, '') <> 'BLOQUEIO' AND regexp_replace(COALESCE(a.telefone_paciente, ''), '\D', '', 'g') = ''
                 AND lower(btrim(a.nome_paciente)) = lower(v_nome)))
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
    IF v_chave IS NULL THEN n_sem := n_sem + 1; END IF;   -- sql/174
    IF NOT v_canc AND v_ini > now() THEN n_fut := n_fut + 1; IF v_chave IS NOT NULL AND NOT v_chave = ANY (v_pac_fut) THEN v_pac_fut := v_pac_fut || v_chave; END IF; END IF;
    IF p_gravar THEN
      -- sql/174: sem telefone, nenhum paciente é achado nem criado (o paciente é achado pelo telefone e pelo nome); a
      --   consulta fica sem paciente até a equipe pôr o telefone nela (agenda_editar liga o paciente).
      v_pac := CASE WHEN v_chave IS NOT NULL THEN rx_paciente_achar_criar(p_cliente_id, v_nome, v_tel) END;
      -- Paciente criado agora por esta importação: fica na importação de pacientes de origem 'agenda' (desfazer, DEC-040).
      UPDATE pacientes SET origem = 'agenda', importado_em = now(), importacao_id = v_imp_pac
      WHERE paciente_id = v_pac AND cliente_id = p_cliente_id AND criado_em = now() AND origem IS NULL AND importacao_id IS NULL;
      -- sql/174: lembrete_desligado sempre na consulta sem telefone, mesmo com os lembretes escolhidos.
      INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, visto,
                                paciente_id, medico_id, tipo_consulta_id, externo_plataforma, externo_id, vaga_tratada,
                                importacao_agenda_id, lembrete_desligado, pago_em, pago_origem)
      VALUES (p_cliente_id, v_nome, v_tel, v_serv, v_ini, v_fim, CASE WHEN v_canc THEN 'cancelado' ELSE 'confirmado' END, 'manual', true,
              v_pac, v_med, v_tipo_id, CASE WHEN v_cod IS NOT NULL THEN v_plat END, v_cod, v_canc,
              v_imp, NOT COALESCE(p_lembretes, false) OR v_chave IS NULL, CASE WHEN v_paga THEN now() END, CASE WHEN v_paga THEN 'importacao' END);
    END IF;
  END LOOP;

  IF p_gravar THEN
    UPDATE importacoes_agenda SET linhas = linhas + n_lin, novas = novas + n_nov, existentes = existentes + n_exi,
      repetidas = repetidas + n_rep, conflitos = conflitos + n_con, erros = erros + n_err, canceladas = canceladas + n_can,
      sem_telefone = sem_telefone + n_sem, concluida_em = now()   -- sql/174: sem_telefone
    WHERE id = v_imp;
    UPDATE importacoes_pacientes SET linhas = linhas + n_nov, concluida_em = now(),
      novos = (SELECT count(*) FROM pacientes WHERE cliente_id = p_cliente_id AND importacao_id = v_imp_pac)
    WHERE id = v_imp_pac;
  END IF;
  RETURN jsonb_build_object('ok', true, 'importacao_id', v_imp, 'linhas', n_lin, 'novas', n_nov, 'existentes', n_exi,
    'repetidas', n_rep, 'conflitos', n_con, 'erros', n_err, 'canceladas', n_can, 'futuras', n_fut, 'sem_telefone', n_sem,
    'pacientes_lembrete', COALESCE(array_length(v_pac_fut, 1), 0), 'lembretes_clinica', v_lembr, 'lista_erros', v_erros);
END $$;

COMMENT ON FUNCTION rx_agenda_importar(text, jsonb, boolean, bigint, boolean, text) IS 'Importação da agenda (DEC-093, sql/039; sql/174, DEC-328: o arquivo .ics, sistema ics, com a consulta sem telefone sem paciente e sem lembrete): prévia e gravação de até 500 linhas da lista fechada. Quem usa: workflow 24 (agenda_importar).';

-- ============================================================ 3) a lista das importações (cópia do sql/039, com o sem_telefone)
CREATE OR REPLACE FUNCTION rx_agenda_importacoes(p_cliente_id text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', i.id, 'sistema', i.sistema, 'lembretes', i.lembretes, 'linhas', i.linhas,
           'novas', i.novas, 'existentes', i.existentes, 'repetidas', i.repetidas, 'conflitos', i.conflitos, 'erros', i.erros,
           'canceladas', i.canceladas, 'sem_telefone', i.sem_telefone, 'criado_em', i.criado_em, 'desfeita_em', i.desfeita_em,
           'pode_desfazer', i.desfeita_em IS NULL AND i.criado_em > now() - interval '7 days') ORDER BY i.criado_em DESC), '[]'::jsonb)
  FROM (SELECT * FROM importacoes_agenda WHERE cliente_id = p_cliente_id ORDER BY criado_em DESC LIMIT 20) i
$$;

