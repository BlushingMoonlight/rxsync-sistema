SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/158 · Reservio: a agenda conferida reserva por reserva, e nenhum lembrete sai sem a conferência (DEC-311,
-- incidente de 07/12/2026 na CLI-904, docs/incidentes/2026-12-07-reservio-agenda-parada.md).
-- O que é:
--   1) agendamentos.externo_conferido_em (nova): a última vez que a reserva da consulta foi vista no Reservio (pela
--      leitura da rodada ou pela conferência de uma reserva). O 12 confere primeiro o que está mais perto e o que está há
--      mais tempo sem conferir;
--   2) integracoes_agenda.reserva_individual_ok (nova): a leitura de uma reserva pelo código já deu certo pelo menos uma
--      vez nesta conexão (volta a false quando o negócio ou o token mudam no conectar). Antes disso, um "não encontrada"
--      não cancela nada (vale como "o Reservio não respondeu"): a leitura de uma reserva pelo código não está na
--      documentação do Reservio, só o link dela (links.self). E, mesmo provada, "não existe mais" só cancela na segunda
--      vez, numa rodada de pelo menos 10 minutos depois (agendamentos.externo_sumiu_confirmar_em; 60 minutos quando 5 ou
--      mais somem de uma vez); a conferência antes do lembrete nunca cancela (vira a tarefa "conferir");
--   3) integracoes_agenda.reconferencia_desde (nova): a conferência geral pedida por este SQL; quando a releitura de
--      todas as reservas e a conferência de todas as consultas dos próximos 60 dias terminam, o 12 manda um aviso só com
--      os números (Central › Avisos) e limpa a coluna;
--   4) integracao_correcoes (nova): cada consulta que a RXSync corrigiu pelo Reservio (sumiu, cancelada, mudou de horário
--      ou nova), só com os códigos, nunca o nome nem o telefone. Sai em 90 dias (a própria função apaga);
--   5) integracao_pendencias.tipo ganha 'conferir': o lembrete não saiu porque o Reservio não respondeu à conferência.
--      Aparece em Hoje, "Precisa de você" ("para fazer no Reservio"), e no WhatsApp de alertas, como as outras; sai sozinha
--      quando a conferência der certo;
--   6) rx_reservio_a_conferir(cliente, limite): as consultas que a rodada confere agora;
--   6b) integracoes_agenda.conferir_falhou_em, conferir_falhas, conferencia_aviso_em e marco_parado_rodadas (novas): o
--      Reservio que não respondeu à conferência antes do lembrete (as outras da mesma rodada do 11 não chamam o Reservio;
--      a tarefa só sai na segunda falha seguida da clínica ou com o lembrete para se perder), o
--      aviso "muitas não encontradas" (no máximo uma vez por dia) e as rodadas com uma reserva sem horário (em 30, o
--      marco da leitura anda e a consulta vira a tarefa "conferir");
--   6c) rx_reservio_lembrete_sem_conferencia(ids): a tarefa "conferir" das consultas que o 11 pediu para conferir e não
--      foram conferidas (o Reservio sem resposta, a consulta ainda sem reserva ou o 12 com erro);
--   6d) rx_rodada_reservar(workflow, minutos): duas rodadas do 11 nunca rodam juntas;
--   7) rx_reservio_conferencia_aplicar(cliente, resultados, origem): grava o que a conferência achou (ok, sumiu,
--      cancelada, mudou) e devolve os números;
--   8) rx_reservio_conferir_pendencia(cliente, consulta): a tarefa "conferir" do lembrete que não saiu;
--   9) rx_reservio_reconferencia_relatorio(cliente): o texto do aviso do fim da conferência geral (ou nada); se não
--      terminar em 6 horas, o aviso sai assim mesmo, com quantas faltaram;
--  10) a correção de agora: todas as integrações do Reservio voltam a ler as reservas do começo, pela data de criação
--      (a ordem que a documentação mostra), e todas as consultas futuras serão conferidas uma por uma.
-- Quem usa: o workflow 12 (a rodada de 2 em 2 minutos e o pedido do 11 antes do lembrete) e o painel (pela
-- rx_integracao_pendencias, que já mostra qualquer tipo).
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS, CREATE ... IF NOT EXISTS, CREATE OR REPLACE; a correção do item 10
-- só recomeça a leitura e a conferência, sem apagar nada).
-- =====================================================================================================================

-- ============================================================ 1) a última conferência de cada consulta
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_conferido_em timestamptz;
COMMENT ON COLUMN agendamentos.externo_conferido_em IS 'Reservio (sql/158, DEC-311): a última vez que a reserva desta consulta foi vista no Reservio, pela leitura da rodada ou pela conferência de uma reserva. Vazio = nunca conferida.';
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_sumiu_confirmar_em timestamptz;
COMMENT ON COLUMN agendamentos.externo_sumiu_confirmar_em IS 'Reservio (sql/158, DEC-311): a reserva não foi encontrada numa conferência da rodada; se de novo não for encontrada a partir desta hora (10 minutos depois; 60 quando 5 ou mais somem de uma vez), a consulta é cancelada. Volta a vazio quando a reserva aparece.';
CREATE INDEX IF NOT EXISTS agendamentos_conferir ON agendamentos (cliente_id, inicio)
  WHERE externo_id IS NOT NULL AND status = 'confirmado';

-- ============================================================ 2) e 3) a integração
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS reserva_individual_ok boolean NOT NULL DEFAULT false;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS reconferencia_desde timestamptz;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS conferir_falhou_em timestamptz;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS conferencia_aviso_em timestamptz;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS marco_parado_rodadas int NOT NULL DEFAULT 0;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS conferir_falhas int NOT NULL DEFAULT 0;
COMMENT ON COLUMN integracoes_agenda.conferir_falhas IS 'sql/158 (DEC-311): falhas seguidas da conferência antes do lembrete (o Reservio sem resposta ou o token recusado); volta a 0 quando uma dá certo. A tarefa "conferir" sai a partir da segunda, ou antes, com o lembrete para se perder.';
COMMENT ON COLUMN integracoes_agenda.conferir_falhou_em IS 'sql/158 (DEC-311): a última vez que o Reservio não respondeu (ou demorou mais de 5 segundos) à conferência antes do lembrete. Por 3 minutos, as outras conferências do 11 desta clínica viram tarefa sem chamar o Reservio.';
COMMENT ON COLUMN integracoes_agenda.conferencia_aviso_em IS 'sql/158 (DEC-311): o último aviso "muitas reservas não encontradas de uma vez" (no máximo um por dia).';
COMMENT ON COLUMN integracoes_agenda.marco_parado_rodadas IS 'sql/158 (DEC-311): rodadas seguidas com uma reserva lida sem o horário (o marco da leitura parado). Em 30, o marco anda e a consulta dessa reserva vira a tarefa "conferir".';
COMMENT ON COLUMN integracoes_agenda.reserva_individual_ok IS 'sql/158 (DEC-311): a leitura de uma reserva pelo código já deu certo nesta conexão. Até lá, reserva não encontrada não cancela nada.';
COMMENT ON COLUMN integracoes_agenda.reconferencia_desde IS 'sql/158 (DEC-311): a conferência geral pedida; quando a releitura e a conferência terminam, o 12 avisa a RXSync com os números e limpa.';

-- ============================================================ 4) o registro das correções
CREATE TABLE IF NOT EXISTS integracao_correcoes (
  id             bigserial   PRIMARY KEY,                 -- número da correção
  cliente_id     text        NOT NULL,                    -- a clínica
  agendamento_id bigint REFERENCES agendamentos (id) ON DELETE CASCADE, -- a consulta (sai junto com ela: rx_clinica_apagar)
  tipo           text        NOT NULL CHECK (tipo IN ('sumiu', 'cancelada', 'mudou', 'nova')),
  origem         text        NOT NULL DEFAULT 'conferencia' CHECK (origem IN ('leitura', 'conferencia', 'lembrete')),
  em             timestamptz NOT NULL DEFAULT now()       -- quando
);
COMMENT ON TABLE integracao_correcoes IS 'O que a RXSync corrigiu na agenda pelo Reservio (sql/158, DEC-311): só códigos, nunca dado do paciente. Lida pelo aviso do fim da conferência geral; sai em 90 dias.';
COMMENT ON COLUMN integracao_correcoes.id IS 'Número da correção.';
COMMENT ON COLUMN integracao_correcoes.cliente_id IS 'A clínica.';
COMMENT ON COLUMN integracao_correcoes.agendamento_id IS 'A consulta corrigida (agendamentos.id). Sai junto com a consulta (a exclusão de um paciente, a da clínica pela rx_clinica_apagar).';
COMMENT ON COLUMN integracao_correcoes.tipo IS 'sumiu (a reserva não existe mais no Reservio) | cancelada (está cancelada lá) | mudou (o horário mudou lá) | nova (estava no Reservio e faltava na RXSync).';
COMMENT ON COLUMN integracao_correcoes.origem IS 'leitura (a rodada que lê as reservas) | conferencia (a rodada que confere reserva por reserva) | lembrete (a conferência antes do lembrete).';
COMMENT ON COLUMN integracao_correcoes.em IS 'Quando a correção foi gravada.';
CREATE INDEX IF NOT EXISTS integracao_correcoes_cliente ON integracao_correcoes (cliente_id, em);
CREATE INDEX IF NOT EXISTS integracao_correcoes_em ON integracao_correcoes (em);

-- ============================================================ 5) a tarefa "conferir"
ALTER TABLE integracao_pendencias DROP CONSTRAINT IF EXISTS integracao_pendencias_tipo_check;
ALTER TABLE integracao_pendencias ADD CONSTRAINT integracao_pendencias_tipo_check
  CHECK (tipo IN ('cancelar', 'cancelar_antiga', 'lancar', 'bloquear', 'conferir'));
COMMENT ON COLUMN integracao_pendencias.tipo IS 'cancelar (a consulta foi cancelada na RXSync) | cancelar_antiga (a consulta foi remarcada: a reserva antiga ficou no Reservio) | lancar (a consulta não entrou no Reservio) | bloquear (horário bloqueado na RXSync) | conferir (o lembrete não saiu: o Reservio não respondeu à conferência; sql/158)';

-- ============================================================ 6) o que conferir agora
-- As consultas ligadas a uma reserva, confirmadas, de 2 horas atrás até 60 dias à frente. As das próximas 48 horas são
-- conferidas de 10 em 10 minutos; as outras, de 6 em 6 horas. Primeiro as mais perto, depois as nunca conferidas.
CREATE OR REPLACE FUNCTION rx_reservio_a_conferir(p_cliente text, p_limite int) RETURNS json LANGUAGE sql STABLE AS $$
  WITH fila AS (
    SELECT a.id, a.externo_id, COALESCE(a.externo_inicio, a.inicio) AS ini, COALESCE(a.externo_fim, a.fim) AS fim, a.externo_sumiu_confirmar_em,
           row_number() OVER (ORDER BY (a.inicio < now() + interval '48 hours') DESC, a.externo_conferido_em NULLS FIRST, a.inicio) AS n
      FROM agendamentos a
      JOIN integracoes_agenda i ON i.cliente_id = a.cliente_id AND a.externo_plataforma = i.plataforma
     WHERE a.cliente_id = p_cliente AND a.externo_id IS NOT NULL AND a.status = 'confirmado'
       AND COALESCE(a.servico, '') <> 'BLOQUEIO'
       AND a.inicio > now() - interval '2 hours' AND a.inicio < now() + interval '60 days'
       AND (a.externo_conferido_em IS NULL OR a.externo_conferido_em < now()
              - CASE WHEN a.inicio < now() + interval '48 hours' THEN interval '10 minutes' ELSE interval '6 hours' END)
       -- a não encontrada uma vez espera a hora marcada para a segunda conferência (sem gastar chamadas antes)
       AND (a.externo_sumiu_confirmar_em IS NULL OR a.externo_sumiu_confirmar_em <= now())
     ORDER BY n
     LIMIT GREATEST(COALESCE(p_limite, 25), 0)
  ), testemunhas AS (
    -- A segunda conferência de uma não encontrada só cancela se, na mesma rodada, alguma reserva for achada e menos da
    -- metade sumir (o 12, decidirConferencia). Se a lista só tem as marcadas, vão junto até 2 reservas sem marca da
    -- mesma clínica (as conferidas há mais tempo), só para provar que a leitura pelo código está respondendo.
    SELECT a.id, a.externo_id, COALESCE(a.externo_inicio, a.inicio) AS ini, COALESCE(a.externo_fim, a.fim) AS fim, a.externo_sumiu_confirmar_em,
           1000000 + row_number() OVER (ORDER BY a.externo_conferido_em NULLS FIRST, a.inicio) AS n
      FROM agendamentos a
      JOIN integracoes_agenda i ON i.cliente_id = a.cliente_id AND a.externo_plataforma = i.plataforma
     WHERE a.cliente_id = p_cliente AND a.externo_id IS NOT NULL AND a.status = 'confirmado'
       AND COALESCE(a.servico, '') <> 'BLOQUEIO' AND a.externo_sumiu_confirmar_em IS NULL
       AND a.inicio > now() - interval '2 hours' AND a.inicio < now() + interval '60 days'
       AND EXISTS (SELECT 1 FROM fila f WHERE f.externo_sumiu_confirmar_em IS NOT NULL)
       AND NOT EXISTS (SELECT 1 FROM fila f WHERE f.externo_sumiu_confirmar_em IS NULL)
     ORDER BY a.externo_conferido_em NULLS FIRST, a.inicio
     LIMIT 2
  )
  SELECT COALESCE(json_agg(json_build_object('id', x.id, 'eid', x.externo_id, 'inicio', x.ini, 'fim', x.fim, 'confirmar_em', x.externo_sumiu_confirmar_em) ORDER BY x.n), '[]'::json)
    FROM (SELECT * FROM fila UNION ALL SELECT * FROM testemunhas) x;
$$;

-- ============================================================ 7) gravar a conferência
-- p_res: [{id, eid, estado: ok | sumiu | cancelada | mudou | nao_achou, ini, fim, espera}]. nao_achou = a primeira vez que
-- a reserva não foi encontrada: só marca a hora a partir da qual um novo "não encontrada" cancela (espera, em minutos: 10,
-- ou 60 quando muitas somem de uma vez). sumiu só cancela depois dessa hora (a segunda vez, numa rodada seguinte). Só mexe na consulta desta clínica que ainda está
-- confirmada e ligada à mesma reserva (se a equipe mudou na RXSync no meio, nada muda). A cancelada pelo Reservio fica
-- como as que a rodada já cancelava (externo_aviso = cancel_plataforma: não vira pendência). A que mudou de horário zera
-- os lembretes e a presença confirmada, como a remarcação da assistente (rx_agenda_remarcar). Cada conferência que deu
-- certo tira a tarefa "conferir" daquela consulta, e a que cancelou tira as tarefas de cancelar daquela reserva.
CREATE OR REPLACE FUNCTION rx_reservio_conferencia_aplicar(p_cliente text, p_res jsonb, p_origem text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_id bigint; v_eid text; v_estado text; v_ini timestamptz; v_fim timestamptz; n int;
        r jsonb := jsonb_build_object('ok', 0, 'sumiu', 0, 'cancelada', 0, 'mudou', 0, 'nao_achou', 0);
        v_origem text := CASE WHEN p_origem IN ('leitura', 'conferencia', 'lembrete') THEN p_origem ELSE 'conferencia' END;
BEGIN
  FOR v IN SELECT * FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_res) = 'array' THEN p_res ELSE '[]'::jsonb END) LOOP
    v_id := NULLIF(regexp_replace(COALESCE(v->>'id', ''), '\D', '', 'g'), '')::bigint;
    v_eid := NULLIF(btrim(COALESCE(v->>'eid', '')), '');
    v_estado := v->>'estado';
    CONTINUE WHEN v_id IS NULL OR v_eid IS NULL OR v_estado NOT IN ('ok', 'sumiu', 'cancelada', 'mudou', 'nao_achou');
    v_ini := NULLIF(v->>'ini', '')::timestamptz; v_fim := NULLIF(v->>'fim', '')::timestamptz;
    IF v_estado = 'nao_achou' THEN
      UPDATE agendamentos SET externo_sumiu_confirmar_em = now() + make_interval(mins => LEAST(GREATEST(COALESCE((v->>'espera')::int, 10), 10), 1440))
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado' AND externo_sumiu_confirmar_em IS NULL;
      GET DIAGNOSTICS n = ROW_COUNT;
    ELSIF v_estado IN ('sumiu', 'cancelada') THEN
      UPDATE agendamentos SET status = 'cancelado', externo_aviso = 'cancel_plataforma', alterado_por = 'reservio',
             alterado_em = clock_timestamp(), externo_conferido_em = now(), externo_sumiu_confirmar_em = NULL
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado'
         -- a reserva que não existe mais só cancela na segunda vez, depois da hora marcada na primeira
         AND (v_estado = 'cancelada' OR (externo_sumiu_confirmar_em IS NOT NULL AND externo_sumiu_confirmar_em <= now()));
      GET DIAGNOSTICS n = ROW_COUNT;
      IF n > 0 THEN
        UPDATE integracao_pendencias SET resolvido_em = now(), resolvido_por = 'reservio'
         WHERE cliente_id = p_cliente AND resolvido_em IS NULL
           AND ((externo_id = v_eid AND tipo IN ('cancelar', 'cancelar_antiga', 'conferir')) OR (agendamento_id = v_id AND tipo = 'conferir'));
      END IF;
    ELSIF v_estado = 'mudou' AND v_ini IS NOT NULL AND v_fim IS NOT NULL AND v_fim > v_ini THEN
      UPDATE agendamentos SET inicio = v_ini, fim = v_fim, externo_inicio = v_ini, externo_fim = v_fim,
             lembretes_enviados = '', lembrete_tentativas = 0, presenca_confirmada = false, presenca_em = NULL,
             alterado_por = 'reservio', alterado_em = clock_timestamp(), externo_conferido_em = now(), externo_sumiu_confirmar_em = NULL
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado';
      GET DIAGNOSTICS n = ROW_COUNT;
    ELSIF v_estado = 'ok' THEN
      UPDATE agendamentos SET externo_conferido_em = now(), externo_sumiu_confirmar_em = NULL,
             fim = CASE WHEN v_fim IS NOT NULL AND v_fim > inicio THEN v_fim ELSE fim END,
             externo_fim = CASE WHEN v_fim IS NOT NULL AND v_fim > inicio THEN v_fim ELSE externo_fim END
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado';
      GET DIAGNOSTICS n = ROW_COUNT;
    ELSE
      n := 0;
    END IF;
    IF n > 0 THEN
      r := jsonb_set(r, ARRAY[v_estado], to_jsonb((r->>v_estado)::int + 1));
      IF v_estado NOT IN ('ok', 'nao_achou') THEN
        INSERT INTO integracao_correcoes (cliente_id, agendamento_id, tipo, origem) VALUES (p_cliente, v_id, v_estado, v_origem);
      END IF;
      IF v_estado IN ('ok', 'mudou') THEN
        UPDATE integracao_pendencias SET resolvido_em = now(), resolvido_por = 'reservio'
         WHERE cliente_id = p_cliente AND agendamento_id = v_id AND tipo = 'conferir' AND resolvido_em IS NULL;
      END IF;
    END IF;
  END LOOP;
  -- O prazo de 90 dias vale para todas as clínicas (também as que desconectaram), não só para esta.
  DELETE FROM integracao_correcoes WHERE em < now() - interval '90 days';
  RETURN r;
END $$;

-- ============================================================ 8) o lembrete que não saiu
-- A conferência antes do lembrete não deu certo (o Reservio não respondeu, a reserva não foi encontrada ou ainda não
-- existe): a tarefa "conferir" (uma aberta por consulta; o índice
-- integracao_pendencias_reserva_uk do sql/078 não deixa repetir). O 12 avisa a clínica na rodada seguinte, como as outras.
CREATE OR REPLACE FUNCTION rx_reservio_conferir_pendencia(p_cliente text, p_id bigint) RETURNS boolean LANGUAGE sql AS $$
  WITH p AS (
    INSERT INTO integracao_pendencias (cliente_id, plataforma, tipo, agendamento_id, externo_id, inicio, fim, quem)
    SELECT a.cliente_id, COALESCE(a.externo_plataforma, 'reservio'), 'conferir', a.id, a.externo_id, a.inicio, a.fim, 'sistema'
      FROM agendamentos a
     WHERE a.cliente_id = p_cliente AND a.id = p_id AND a.status = 'confirmado'
    ON CONFLICT DO NOTHING RETURNING 1
  ) SELECT EXISTS (SELECT 1 FROM p);
$$;

-- ============================================================ 6c) as consultas que o 11 pediu e não foram conferidas
-- O 11 chama depois de pedir as conferências ao 12 (uma vez por rodada, com os números pedidos). A consulta ainda
-- confirmada, de clínica com o Reservio ligado, que não foi conferida nos últimos 2 minutos (o Reservio sem resposta, a
-- consulta ainda sem reserva ou o 12 com erro) vira a tarefa "conferir": o lembrete não sai e a clínica não fica sem
-- saber. Devolve quantas tarefas novas.
CREATE OR REPLACE FUNCTION rx_reservio_lembrete_sem_conferencia(p_ids bigint[]) RETURNS int LANGUAGE sql AS $$
  SELECT count(*)::int FROM (
    SELECT rx_reservio_conferir_pendencia(a.cliente_id, a.id) AS nova
      FROM agendamentos a
     WHERE a.id = ANY(COALESCE(p_ids, '{}')) AND a.status = 'confirmado' AND a.inicio > now()
       AND rx_reservio_estado(a.cliente_id) <> 'desligado'
       AND (a.externo_conferido_em IS NULL OR a.externo_conferido_em < now() - interval '2 minutes')
  ) x WHERE x.nova;
$$;

-- ============================================================ 6d) uma rodada do 11 por vez
-- Reserva a rodada por p_minutos (o 11 roda de 10 em 10 minutos e pede 8): a segunda rodada que começar enquanto a
-- primeira ainda vale (o n8n reiniciado, uma execução manual) não faz nada, e nenhum lembrete sai duas vezes. Não precisa
-- soltar: a reserva vence sozinha. No estado_workflows (sql/046), workflow '11_rodada'.
CREATE OR REPLACE FUNCTION rx_rodada_reservar(p_workflow text, p_minutos int) RETURNS boolean LANGUAGE sql AS $$
  WITH r AS (
    INSERT INTO estado_workflows (workflow, chave, valor, atualizado_em) VALUES (p_workflow, 'rodada', '{}'::jsonb, now())
    ON CONFLICT (workflow, chave) DO UPDATE SET atualizado_em = now()
      WHERE estado_workflows.atualizado_em < now() - make_interval(mins => GREATEST(COALESCE(p_minutos, 8), 1))
    RETURNING 1
  ) SELECT EXISTS (SELECT 1 FROM r);
$$;

-- ============================================================ 9) o fim da conferência geral
-- Pronta quando a releitura de todas as reservas terminou (leitura_completa) e toda consulta dos próximos 60 dias ligada
-- a uma reserva foi vista depois do pedido. Se em 6 horas não ficar pronta (o Reservio fora, ou a leitura de uma reserva
-- pelo código não funciona lá), o aviso sai assim mesmo, dizendo quantas faltaram: o Jean sabe em vez de esperar. O texto
-- vai à Central › Avisos só com os números (nunca nome nem telefone).
CREATE OR REPLACE FUNCTION rx_reservio_reconferencia_relatorio(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  WITH i AS (
    SELECT i.*, (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = i.cliente_id AND a.externo_plataforma = i.plataforma
                   AND a.externo_id IS NOT NULL AND a.status = 'confirmado' AND COALESCE(a.servico, '') <> 'BLOQUEIO'
                   AND a.inicio > now() AND a.inicio < now() + interval '60 days'
                   AND (a.externo_conferido_em IS NULL OR a.externo_conferido_em < i.reconferencia_desde)) AS faltam
      FROM integracoes_agenda i WHERE i.cliente_id = p_cliente AND i.reconferencia_desde IS NOT NULL
  ), n AS (
    SELECT tipo, count(*) AS q FROM integracao_correcoes c, i WHERE c.cliente_id = i.cliente_id AND c.em >= i.reconferencia_desde GROUP BY tipo
  )
  SELECT CASE WHEN i.leitura_completa AND i.faltam = 0
              THEN format(E'🔁 Integração (%s): a conferência geral da agenda com o Reservio terminou (sql/158, DEC-311).', i.cliente_id)
              ELSE format(E'🔁 Integração (%s): a conferência geral da agenda com o Reservio não terminou em 6 horas (sql/158, DEC-311). '
                           'Ficaram sem conferir: %s consulta(s) dos próximos 60 dias%s%s. Os números abaixo são o que deu para corrigir.',
                          i.cliente_id, i.faltam, CASE WHEN i.leitura_completa THEN '' ELSE '; a releitura das reservas não chegou ao fim' END,
                          CASE WHEN i.reserva_individual_ok THEN '' ELSE '; a leitura de uma reserva pelo código ainda não deu certo nenhuma vez' END) END
      || format(E'\n\nSobravam na RXSync (a reserva não existe mais no Reservio): %s\nCanceladas no Reservio e ainda marcadas na RXSync: %s\n'
                 'Horário diferente do Reservio: %s\nNo Reservio e faltando na RXSync (de hoje em diante): %s\nConferidas sem mudança: %s',
                COALESCE((SELECT q FROM n WHERE tipo = 'sumiu'), 0), COALESCE((SELECT q FROM n WHERE tipo = 'cancelada'), 0),
                COALESCE((SELECT q FROM n WHERE tipo = 'mudou'), 0), COALESCE((SELECT q FROM n WHERE tipo = 'nova'), 0),
                (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = i.cliente_id AND a.status = 'confirmado' AND a.externo_conferido_em >= i.reconferencia_desde
                    AND NOT EXISTS (SELECT 1 FROM integracao_correcoes c WHERE c.agendamento_id = a.id AND c.em >= i.reconferencia_desde)))
    FROM i
   WHERE (i.leitura_completa AND i.faltam = 0) OR i.reconferencia_desde < now() - interval '6 hours';
$$;

-- ============================================================ 10) a correção de agora (incidente da CLI-904)
-- Todas as integrações do Reservio ligadas leem as reservas de novo desde o começo, pela data de criação, e todas as
-- consultas futuras ligadas a uma reserva serão conferidas uma por uma. Nada é apagado aqui: o que estiver errado é
-- corrigido pelo 12, com o Reservio respondendo, e contado em integracao_correcoes. Só na primeira vez (a coluna
-- reconferencia_desde vazia e nenhuma correção ainda).
UPDATE integracoes_agenda SET ordem = '-createdAt', leitura_completa = false, leitura_link = NULL, cursor_em = NULL,
       reconferencia_desde = now(), atualizado_em = now()
 WHERE plataforma = 'reservio' AND ativo AND token_cripto IS NOT NULL AND reconferencia_desde IS NULL
   AND NOT EXISTS (SELECT 1 FROM integracao_correcoes c WHERE c.cliente_id = integracoes_agenda.cliente_id);
