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
--      vez nesta conexão. Antes disso, um "não encontrada" não cancela nada (vale como "o Reservio não respondeu"): a
--      leitura de uma reserva pelo código não está na documentação do Reservio, só o link dela (links.self);
--   3) integracoes_agenda.reconferencia_desde (nova): a conferência geral pedida por este SQL; quando a releitura de
--      todas as reservas e a conferência de todas as consultas dos próximos 60 dias terminam, o 12 manda um aviso só com
--      os números (Central › Avisos) e limpa a coluna;
--   4) integracao_correcoes (nova): cada consulta que a RXSync corrigiu pelo Reservio (sumiu, cancelada, mudou de horário
--      ou nova), só com os códigos, nunca o nome nem o telefone. Sai em 90 dias (a própria função apaga);
--   5) integracao_pendencias.tipo ganha 'conferir': o lembrete não saiu porque o Reservio não respondeu à conferência.
--      Aparece em Hoje, "Precisa de você" ("para fazer no Reservio"), e no WhatsApp de alertas, como as outras; sai sozinha
--      quando a conferência der certo;
--   6) rx_reservio_a_conferir(cliente, limite): as consultas que a rodada confere agora;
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
CREATE INDEX IF NOT EXISTS agendamentos_conferir ON agendamentos (cliente_id, inicio)
  WHERE externo_id IS NOT NULL AND status = 'confirmado';

-- ============================================================ 2) e 3) a integração
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS reserva_individual_ok boolean NOT NULL DEFAULT false;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS reconferencia_desde timestamptz;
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

-- ============================================================ 5) a tarefa "conferir"
ALTER TABLE integracao_pendencias DROP CONSTRAINT IF EXISTS integracao_pendencias_tipo_check;
ALTER TABLE integracao_pendencias ADD CONSTRAINT integracao_pendencias_tipo_check
  CHECK (tipo IN ('cancelar', 'cancelar_antiga', 'lancar', 'bloquear', 'conferir'));
COMMENT ON COLUMN integracao_pendencias.tipo IS 'cancelar (a consulta foi cancelada na RXSync) | cancelar_antiga (a consulta foi remarcada: a reserva antiga ficou no Reservio) | lancar (a consulta não entrou no Reservio) | bloquear (horário bloqueado na RXSync) | conferir (o lembrete não saiu: o Reservio não respondeu à conferência; sql/158)';

-- ============================================================ 6) o que conferir agora
-- As consultas ligadas a uma reserva, confirmadas, de 2 horas atrás até 60 dias à frente. As das próximas 48 horas são
-- conferidas de 10 em 10 minutos; as outras, de 6 em 6 horas. Primeiro as mais perto, depois as nunca conferidas.
CREATE OR REPLACE FUNCTION rx_reservio_a_conferir(p_cliente text, p_limite int) RETURNS json LANGUAGE sql STABLE AS $$
  SELECT COALESCE(json_agg(json_build_object('id', x.id, 'eid', x.externo_id, 'inicio', x.ini, 'fim', x.fim) ORDER BY x.n), '[]'::json)
  FROM (
    SELECT a.id, a.externo_id, COALESCE(a.externo_inicio, a.inicio) AS ini, COALESCE(a.externo_fim, a.fim) AS fim,
           row_number() OVER (ORDER BY (a.inicio < now() + interval '48 hours') DESC, a.externo_conferido_em NULLS FIRST, a.inicio) AS n
      FROM agendamentos a
      JOIN integracoes_agenda i ON i.cliente_id = a.cliente_id AND a.externo_plataforma = i.plataforma
     WHERE a.cliente_id = p_cliente AND a.externo_id IS NOT NULL AND a.status = 'confirmado'
       AND COALESCE(a.servico, '') <> 'BLOQUEIO'
       AND a.inicio > now() - interval '2 hours' AND a.inicio < now() + interval '60 days'
       AND (a.externo_conferido_em IS NULL OR a.externo_conferido_em < now()
              - CASE WHEN a.inicio < now() + interval '48 hours' THEN interval '10 minutes' ELSE interval '6 hours' END)
     ORDER BY n
     LIMIT GREATEST(COALESCE(p_limite, 25), 0)
  ) x;
$$;

-- ============================================================ 7) gravar a conferência
-- p_res: [{id, eid, estado: ok | sumiu | cancelada | mudou, ini, fim}]. Só mexe na consulta desta clínica que ainda está
-- confirmada e ligada à mesma reserva (se a equipe mudou na RXSync no meio, nada muda). A cancelada pelo Reservio fica
-- como as que a rodada já cancelava (externo_aviso = cancel_plataforma: não vira pendência). A que mudou de horário zera
-- os lembretes e a presença confirmada, como a remarcação da assistente (rx_agenda_remarcar). Cada conferência que deu
-- certo tira a tarefa "conferir" daquela consulta, e a que cancelou tira as tarefas de cancelar daquela reserva.
CREATE OR REPLACE FUNCTION rx_reservio_conferencia_aplicar(p_cliente text, p_res jsonb, p_origem text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_id bigint; v_eid text; v_estado text; v_ini timestamptz; v_fim timestamptz; n int;
        r jsonb := jsonb_build_object('ok', 0, 'sumiu', 0, 'cancelada', 0, 'mudou', 0);
        v_origem text := CASE WHEN p_origem IN ('leitura', 'conferencia', 'lembrete') THEN p_origem ELSE 'conferencia' END;
BEGIN
  FOR v IN SELECT * FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_res) = 'array' THEN p_res ELSE '[]'::jsonb END) LOOP
    v_id := NULLIF(regexp_replace(COALESCE(v->>'id', ''), '\D', '', 'g'), '')::bigint;
    v_eid := NULLIF(btrim(COALESCE(v->>'eid', '')), '');
    v_estado := v->>'estado';
    CONTINUE WHEN v_id IS NULL OR v_eid IS NULL OR v_estado NOT IN ('ok', 'sumiu', 'cancelada', 'mudou');
    v_ini := NULLIF(v->>'ini', '')::timestamptz; v_fim := NULLIF(v->>'fim', '')::timestamptz;
    IF v_estado IN ('sumiu', 'cancelada') THEN
      UPDATE agendamentos SET status = 'cancelado', externo_aviso = 'cancel_plataforma', alterado_por = 'reservio',
             alterado_em = clock_timestamp(), externo_conferido_em = now()
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado';
      GET DIAGNOSTICS n = ROW_COUNT;
      IF n > 0 THEN
        UPDATE integracao_pendencias SET resolvido_em = now(), resolvido_por = 'reservio'
         WHERE cliente_id = p_cliente AND resolvido_em IS NULL
           AND ((externo_id = v_eid AND tipo IN ('cancelar', 'cancelar_antiga', 'conferir')) OR (agendamento_id = v_id AND tipo = 'conferir'));
      END IF;
    ELSIF v_estado = 'mudou' AND v_ini IS NOT NULL AND v_fim IS NOT NULL AND v_fim > v_ini THEN
      UPDATE agendamentos SET inicio = v_ini, fim = v_fim, externo_inicio = v_ini, externo_fim = v_fim,
             lembretes_enviados = '', lembrete_tentativas = 0, presenca_confirmada = false, presenca_em = NULL,
             alterado_por = 'reservio', alterado_em = clock_timestamp(), externo_conferido_em = now()
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado';
      GET DIAGNOSTICS n = ROW_COUNT;
    ELSIF v_estado = 'ok' THEN
      UPDATE agendamentos SET externo_conferido_em = now(),
             fim = CASE WHEN v_fim IS NOT NULL AND v_fim > inicio THEN v_fim ELSE fim END,
             externo_fim = CASE WHEN v_fim IS NOT NULL AND v_fim > inicio THEN v_fim ELSE externo_fim END
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado';
      GET DIAGNOSTICS n = ROW_COUNT;
    ELSE
      n := 0;
    END IF;
    IF n > 0 THEN
      r := jsonb_set(r, ARRAY[v_estado], to_jsonb((r->>v_estado)::int + 1));
      IF v_estado <> 'ok' THEN
        INSERT INTO integracao_correcoes (cliente_id, agendamento_id, tipo, origem) VALUES (p_cliente, v_id, v_estado, v_origem);
      END IF;
      IF v_estado IN ('ok', 'mudou') THEN
        UPDATE integracao_pendencias SET resolvido_em = now(), resolvido_por = 'reservio'
         WHERE cliente_id = p_cliente AND agendamento_id = v_id AND tipo = 'conferir' AND resolvido_em IS NULL;
      END IF;
    END IF;
  END LOOP;
  DELETE FROM integracao_correcoes WHERE cliente_id = p_cliente AND em < now() - interval '90 days';
  RETURN r;
END $$;

-- ============================================================ 8) o lembrete que não saiu
-- O Reservio não respondeu à conferência antes do lembrete: a tarefa "conferir" (uma aberta por reserva; o índice
-- integracao_pendencias_reserva_uk do sql/078 não deixa repetir). O 12 avisa a clínica na rodada seguinte, como as outras.
CREATE OR REPLACE FUNCTION rx_reservio_conferir_pendencia(p_cliente text, p_id bigint) RETURNS boolean LANGUAGE sql AS $$
  WITH p AS (
    INSERT INTO integracao_pendencias (cliente_id, plataforma, tipo, agendamento_id, externo_id, inicio, fim, quem)
    SELECT a.cliente_id, COALESCE(a.externo_plataforma, 'reservio'), 'conferir', a.id, a.externo_id, a.inicio, a.fim, 'sistema'
      FROM agendamentos a
     WHERE a.cliente_id = p_cliente AND a.id = p_id AND a.status = 'confirmado' AND a.externo_id IS NOT NULL
    ON CONFLICT DO NOTHING RETURNING 1
  ) SELECT EXISTS (SELECT 1 FROM p);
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
