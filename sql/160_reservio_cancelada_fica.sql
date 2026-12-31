SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/160 · Reservio: a cancelada na RXSync nunca volta, a leitura pela data roda sempre e a contagem casa pelo código
-- (DEC-313, a revisão independente de 08/12/2026 dos consertos do incidente da CLI-904, que pediu "não religar ainda";
-- docs/incidentes/2026-12-07-reservio-agenda-parada.md).
-- Quem usa: o workflow 12 ("Integrações ativas", "Sincronizar" e a conferência antes do lembrete, no "Levar ao
-- Reservio"). Pode rodar de novo (ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE; nada aqui muda dado).
-- O que é:
--   1) agendamentos.externo_evento_id: o código do horário (o evento) da reserva no Reservio, gravado pela leitura e pela
--      conferência. A leitura pela data casa cada horário do Reservio com a consulta pelo código, não só pelo início e
--      pelo profissional (antes, outro paciente no mesmo horário "casava" com a consulta errada);
--   2) integracoes_agenda.janela_falhas: as falhas passageiras seguidas da leitura pela data (o Reservio pediu para
--      esperar, 429, ou não respondeu). Ela tenta de novo na rodada seguinte, de onde parou, e só avisa a Central na
--      terceira seguida (antes, uma falha só desligava a leitura por 1 hora);
--   3) integracoes_agenda.rodada_em: a rodada do 12 que está lendo esta clínica agora. Outra rodada que começar antes de
--      ela terminar (ou de 10 minutos, se ela parou no meio) não lê a mesma clínica;
--   4) integracao_pendencias.resolvido_por ganha 'sistema': a tarefa "conferir" (o lembrete que não saiu) de uma consulta
--      que foi cancelada na RXSync sai sozinha (não há mais lembrete para conferir);
--   5) rx_reservio_conferencia_aplicar (copiada do sql/158): grava também o código do horário (externo_evento_id) da
--      reserva conferida, e a reserva com um estado fora da documentação do Reservio (ou sem o horário), "desconhecido",
--      vira a tarefa "conferir" daquela consulta (o lembrete não sai), sem marcar a consulta como conferida. Mudanças
--      marcadas "sql/160";
--   6) integracao_reservas_excluidas e os gatilhos rx_agenda_excluida_guardar e rx_integracao_excluidas_limpar (N1, a
--      revisão do orquestrador): a consulta cancelada na RXSync que a equipe exclui ("Excluir", "Excluir todas as
--      canceladas", a API) antes de a reserva ser cancelada no Reservio. A reserva (o código ou, sem ele, o início e a
--      chave do telefone) fica guardada, e o 12 não a traz de volta como consulta nova; a tarefa "Cancele no Reservio"
--      fica aberta, sem a consulta (antes, saía junto, ON DELETE CASCADE do sql/078).
-- Nada aqui guarda dado de paciente: só códigos, horários e a chave do telefone (DDD + 8 finais, rx_tel_chave), que a
-- própria agenda já usa para casar consultas.
-- =====================================================================================================================

-- ============================================================ 1) o horário da reserva
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_evento_id text;
COMMENT ON COLUMN agendamentos.externo_evento_id IS 'Reservio (sql/160, DEC-313): o código do horário (o evento) da reserva desta consulta, gravado pela leitura e pela conferência. A leitura pela data casa cada horário do Reservio com a consulta por ele. Vazio = ainda não lido (a leitura pela data busca a reserva do horário para casar).';

-- ============================================================ 2) as falhas passageiras da leitura pela data
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS janela_falhas int NOT NULL DEFAULT 0;
COMMENT ON COLUMN integracoes_agenda.janela_falhas IS 'Reservio (sql/160, DEC-313): falhas passageiras seguidas da leitura pela data (429 ou sem resposta). A leitura continua de onde parou na rodada seguinte; na terceira seguida, a contagem vira erro e a Central é avisada uma vez. Volta a 0 quando uma página vem.';

-- ============================================================ 3) uma rodada por clínica
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS rodada_em timestamptz;
COMMENT ON COLUMN integracoes_agenda.rodada_em IS 'Reservio (sql/160, DEC-313): a hora em que a rodada do 12 começou a ler esta clínica; volta a vazio quando ela grava. Outra rodada não lê a clínica enquanto este valor tiver menos de 10 minutos.';

-- ============================================================ 4) a tarefa que sai sozinha
ALTER TABLE integracao_pendencias DROP CONSTRAINT IF EXISTS integracao_pendencias_resolvido_por_check;
ALTER TABLE integracao_pendencias ADD CONSTRAINT integracao_pendencias_resolvido_por_check
  CHECK (resolvido_por IS NULL OR resolvido_por IN ('equipe', 'reservio', 'desconectado', 'sistema'));
COMMENT ON COLUMN integracao_pendencias.resolvido_por IS 'equipe ("Já fiz no Reservio" no painel) | reservio (a reserva voltou cancelada na sincronização) | desconectado (a integração foi desligada) | sistema (sql/160: a tarefa "conferir" de uma consulta cancelada na RXSync)';

-- ============================================================ 5) a conferência grava o horário da reserva
-- Copiada do sql/158. Mudanças (marcadas "sql/160"): o código do horário (evento) da reserva conferida (ok e mudou) e o
-- estado "desconhecido" (a tarefa "conferir").
CREATE OR REPLACE FUNCTION rx_reservio_conferencia_aplicar(p_cliente text, p_res jsonb, p_origem text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_id bigint; v_eid text; v_estado text; v_ini timestamptz; v_fim timestamptz; n int;
        v_evento text;   -- sql/160
        r jsonb := jsonb_build_object('ok', 0, 'sumiu', 0, 'cancelada', 0, 'mudou', 0, 'nao_achou', 0, 'desconhecido', 0);   -- sql/160: desconhecido
        v_origem text := CASE WHEN p_origem IN ('leitura', 'conferencia', 'lembrete') THEN p_origem ELSE 'conferencia' END;
BEGIN
  FOR v IN SELECT * FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_res) = 'array' THEN p_res ELSE '[]'::jsonb END) LOOP
    v_id := NULLIF(regexp_replace(COALESCE(v->>'id', ''), '\D', '', 'g'), '')::bigint;
    v_eid := NULLIF(btrim(COALESCE(v->>'eid', '')), '');
    v_estado := v->>'estado';
    CONTINUE WHEN v_id IS NULL OR v_eid IS NULL OR v_estado NOT IN ('ok', 'sumiu', 'cancelada', 'mudou', 'nao_achou', 'desconhecido');   -- sql/160: desconhecido
    v_evento := NULLIF(btrim(COALESCE(v->>'evento', '')), '');   -- sql/160
    v_ini := NULLIF(v->>'ini', '')::timestamptz; v_fim := NULLIF(v->>'fim', '')::timestamptz;
    IF v_estado = 'desconhecido' THEN
      -- sql/160: a tarefa "conferir" desta consulta (uma aberta por consulta); a consulta não fica conferida
      n := CASE WHEN EXISTS (SELECT 1 FROM agendamentos WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado')
                 AND rx_reservio_conferir_pendencia(p_cliente, v_id) THEN 1 ELSE 0 END;
    ELSIF v_estado = 'nao_achou' THEN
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
             externo_evento_id = COALESCE(v_evento, externo_evento_id),   -- sql/160
             lembretes_enviados = '', lembrete_tentativas = 0, presenca_confirmada = false, presenca_em = NULL,
             alterado_por = 'reservio', alterado_em = clock_timestamp(), externo_conferido_em = now(), externo_sumiu_confirmar_em = NULL
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado';
      GET DIAGNOSTICS n = ROW_COUNT;
    ELSIF v_estado = 'ok' THEN
      UPDATE agendamentos SET externo_conferido_em = now(), externo_sumiu_confirmar_em = NULL,
             externo_evento_id = COALESCE(v_evento, externo_evento_id),   -- sql/160
             fim = CASE WHEN v_fim IS NOT NULL AND v_fim > inicio THEN v_fim ELSE fim END,
             externo_fim = CASE WHEN v_fim IS NOT NULL AND v_fim > inicio THEN v_fim ELSE externo_fim END
       WHERE cliente_id = p_cliente AND id = v_id AND externo_id = v_eid AND status = 'confirmado';
      GET DIAGNOSTICS n = ROW_COUNT;
    ELSE
      n := 0;
    END IF;
    IF n > 0 THEN
      r := jsonb_set(r, ARRAY[v_estado], to_jsonb((r->>v_estado)::int + 1));
      IF v_estado NOT IN ('ok', 'nao_achou', 'desconhecido') THEN   -- sql/160: desconhecido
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

-- ============================================================ 6) a reserva da consulta cancelada que a equipe excluiu
-- (N1, a revisão do orquestrador de 08/12/2026) O paciente cancela, a equipe exclui a consulta cancelada e a reserva
-- segue ativa no Reservio: sem isto, a leitura a trazia de volta como consulta nova confirmada, com lembrete.
CREATE TABLE IF NOT EXISTS integracao_reservas_excluidas (
  id           bigserial   PRIMARY KEY,                  -- número
  cliente_id   text        NOT NULL,                     -- a clínica
  plataforma   text        NOT NULL DEFAULT 'reservio',  -- a plataforma da integração
  externo_id   text,                                     -- a reserva lá; vazio = a consulta excluída não tinha a reserva ligada (casa pelo início e telefone)
  inicio       timestamptz NOT NULL,                     -- o início da consulta excluída (o da reserva lá, se havia)
  fim          timestamptz,                              -- o fim; a linha sai 2 dias depois dele
  tel_chave    text,                                     -- rx_tel_chave do telefone (DDD + 8 finais), só para a sem código
  cancelado_em timestamptz,                              -- quando a consulta foi cancelada (alterado_em): a reserva criada depois é consulta nova e entra
  quem         text,                                     -- quem cancelou (o mesmo de integracao_pendencias.quem), para a tarefa que o 12 abre
  excluida_em  timestamptz NOT NULL DEFAULT now()        -- quando a equipe excluiu
);
COMMENT ON TABLE integracao_reservas_excluidas IS 'Reservio (sql/160, DEC-313, N1): a reserva de uma consulta cancelada na RXSync que foi excluída antes de a reserva sair do Reservio. O 12 não a traz de volta como consulta nova; sai quando a reserva volta cancelada de lá, 2 dias depois do horário, ou quando a integração é apagada. Só códigos, horários e a chave do telefone.';
CREATE UNIQUE INDEX IF NOT EXISTS integracao_reservas_excluidas_uk ON integracao_reservas_excluidas (cliente_id, plataforma, externo_id) WHERE externo_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS integracao_reservas_excluidas_cliente ON integracao_reservas_excluidas (cliente_id, inicio);

-- Antes de apagar uma consulta: se ela foi cancelada na RXSync (não pelo Reservio) e a clínica tem a integração ativa,
-- guarda a reserva e deixa a tarefa "Cancele no Reservio" aberta sem a consulta (abre uma, se não havia). A consulta do
-- passado (mais de 1 dia) não precisa.
CREATE OR REPLACE FUNCTION rx_agenda_excluida_guardar() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_plat text;
        v_quem text := CASE OLD.alterado_por WHEN 'painel' THEN 'equipe' WHEN 'assistente' THEN 'assistente_gestao' WHEN 'api' THEN 'api'
                                             WHEN 'ia' THEN 'paciente' WHEN 'paciente' THEN 'paciente' ELSE 'sistema' END;
BEGIN
  -- o "Desconectar" do painel (o 12) marca a clínica antes de apagar as consultas que vieram de lá
  IF current_setting('rx.integracao_saindo', true) = OLD.cliente_id THEN RETURN OLD; END IF;
  IF OLD.status <> 'cancelado' OR OLD.externo_aviso IS NOT DISTINCT FROM 'cancel_plataforma' OR COALESCE(OLD.servico, '') = 'BLOQUEIO'
     OR COALESCE(OLD.externo_fim, OLD.fim, OLD.inicio) < now() - interval '1 day' THEN
    RETURN OLD;
  END IF;
  SELECT i.plataforma INTO v_plat FROM integracoes_agenda i
   WHERE i.cliente_id = OLD.cliente_id AND i.ativo AND (OLD.externo_plataforma IS NULL OR i.plataforma = OLD.externo_plataforma);
  IF v_plat IS NULL THEN RETURN OLD; END IF;
  IF OLD.externo_id IS NOT NULL THEN
    INSERT INTO integracao_reservas_excluidas (cliente_id, plataforma, externo_id, inicio, fim, cancelado_em, quem)
    VALUES (OLD.cliente_id, v_plat, OLD.externo_id, COALESCE(OLD.externo_inicio, OLD.inicio), COALESCE(OLD.externo_fim, OLD.fim), OLD.alterado_em, v_quem)
    ON CONFLICT DO NOTHING;
    -- a tarefa aberta fica, sem a consulta (o ON DELETE CASCADE do sql/078 não a leva)
    UPDATE integracao_pendencias SET agendamento_id = NULL
     WHERE agendamento_id = OLD.id AND tipo IN ('cancelar', 'cancelar_antiga') AND resolvido_em IS NULL;
    INSERT INTO integracao_pendencias (cliente_id, plataforma, tipo, externo_id, inicio, fim, quem)
    SELECT OLD.cliente_id, v_plat, 'cancelar', OLD.externo_id, COALESCE(OLD.externo_inicio, OLD.inicio), COALESCE(OLD.externo_fim, OLD.fim), v_quem
     -- nem a aberta nem a já resolvida (a equipe tocou "Já fiz no Reservio", ou o Reservio cancelou): a resolvida cai no
     -- CASCADE junto com a consulta, e uma nova mandaria "Cancele no Reservio" de novo ao WhatsApp da clínica
     WHERE NOT EXISTS (SELECT 1 FROM integracao_pendencias q WHERE q.cliente_id = OLD.cliente_id AND q.externo_id = OLD.externo_id
                         AND q.tipo IN ('cancelar', 'cancelar_antiga'))
    ON CONFLICT DO NOTHING;
  ELSIF rx_tel_chave(OLD.telefone_paciente) IS NOT NULL THEN
    -- sem a reserva ligada: o início e a chave do telefone; a leitura liga e abre a tarefa se achar a reserva lá
    INSERT INTO integracao_reservas_excluidas (cliente_id, plataforma, inicio, fim, tel_chave, cancelado_em, quem)
    VALUES (OLD.cliente_id, v_plat, OLD.inicio, OLD.fim, rx_tel_chave(OLD.telefone_paciente), OLD.alterado_em, v_quem);
  END IF;
  RETURN OLD;
END $$;
DROP TRIGGER IF EXISTS agendamentos_excluida_guardar ON agendamentos;
CREATE TRIGGER agendamentos_excluida_guardar BEFORE DELETE ON agendamentos FOR EACH ROW EXECUTE FUNCTION rx_agenda_excluida_guardar();

-- A integração apagada (o fim do contrato, rx_clinica_apagar, apaga as consultas antes dela): sai o que o gatilho acima
-- guardou e as tarefas que ele deixou sem a consulta.
CREATE OR REPLACE FUNCTION rx_integracao_excluidas_limpar() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  DELETE FROM integracao_reservas_excluidas WHERE cliente_id = OLD.cliente_id;
  DELETE FROM integracao_pendencias WHERE cliente_id = OLD.cliente_id;
  RETURN OLD;
END $$;
DROP TRIGGER IF EXISTS integracoes_agenda_excluidas_limpar ON integracoes_agenda;
CREATE TRIGGER integracoes_agenda_excluidas_limpar AFTER DELETE ON integracoes_agenda FOR EACH ROW EXECUTE FUNCTION rx_integracao_excluidas_limpar();
