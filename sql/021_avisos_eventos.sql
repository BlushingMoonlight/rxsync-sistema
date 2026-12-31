-- RXSync: avisos de eventos para os sistemas ligados à clínica (Projeto 1, Lote 5, item 31; plano Enterprise).
-- O que é: quando o paciente agenda, remarca ou cancela, quando a IA encaminha a conversa para a equipe ou quando chega
--   mensagem de um número da equipe, a RXSync avisa o endereço (URL) cadastrado pela equipe da RXSync para a clínica.
--   O aviso entra numa fila (avisos_saida) e o workflow 27 envia, assinado (HMAC-SHA256 com o segredo da clínica),
--   com até 6 novas tentativas em cerca de 21 horas; cada aviso tem um código único (aviso_id) para quem recebe
--   ignorar repetição.
-- À prova de falha: o gatilho da agenda nunca impede gravar uma consulta. Qualquer erro dentro dele vira só um aviso
--   no log do banco (RAISE WARNING) e a consulta é gravada como sempre. Sem destino ligado, ele não faz nada.
-- Quem usa: o gatilho em agendamentos (agendou, remarcou, cancelou); workflow 10 (encaminhado, mensagem da equipe, por
--   rx_aviso_registrar); workflow 27 (envia e guarda o resultado; recebe os avisos de teste da clínica interna);
--   workflow 03 (apaga a fila depois de 30 dias e os avisos de teste depois de 7); workflows 10, 12 e 24 dizem quem fez
--   a alteração (alterado_por). A equipe da RXSync liga o destino no Adminer: SELECT rx_aviso_destino_definir(...).
-- Função nova DESLIGADA: nenhuma clínica tem destino; sem destino, nada é registrado nem enviado.
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE ... IF NOT EXISTS / CREATE OR REPLACE FUNCTION; o gatilho só
--   é criado se ainda não existir; não apaga nada.
SET client_min_messages = warning;

-- Quem fez a última alteração da consulta (para o campo "origem" do aviso). Quem grava preenche os dois juntos.
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS alterado_por text; -- ia, painel, api, assistente ou reservio; vazio = não informado
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS alterado_em timestamptz; -- quando quem gravou informou alterado_por (muda a cada gravação informada)

-- Endereço que recebe os avisos de cada clínica (só a equipe da RXSync mexe, pelas funções abaixo).
CREATE TABLE IF NOT EXISTS avisos_destinos (
  cliente_id    text        PRIMARY KEY,                    -- a clínica
  url           text        NOT NULL,                       -- endereço https que recebe os avisos
  segredo       text        NOT NULL,                       -- segredo da assinatura (mostrado uma vez, na criação)
  ativo         boolean     NOT NULL DEFAULT true,          -- desligado = não registra nem envia
  criado_em     timestamptz NOT NULL DEFAULT now(),         -- quando foi criado
  atualizado_em timestamptz NOT NULL DEFAULT now()          -- última mudança
);

-- Fila de avisos (uma linha por aviso).
CREATE TABLE IF NOT EXISTS avisos_saida (
  id            bigserial   PRIMARY KEY,                    -- número interno
  aviso_id      text        NOT NULL UNIQUE DEFAULT ('av_' || replace(gen_random_uuid()::text, '-', '')), -- código único enviado no aviso
  cliente_id    text        NOT NULL,                       -- a clínica
  evento        text        NOT NULL,                       -- agendou, remarcou, cancelou, encaminhado ou mensagem_equipe
  origem        text        NOT NULL DEFAULT '',            -- quem causou: ia, painel, api, assistente, reservio ou sistema
  dados         jsonb       NOT NULL DEFAULT '{}'::jsonb,   -- conteúdo do aviso (mínimo: códigos, horários, médico, tipo)
  criado_em     timestamptz NOT NULL DEFAULT now(),         -- quando aconteceu
  status        text        NOT NULL DEFAULT 'pendente',    -- pendente, enviado, desistiu (6 novas tentativas sem sucesso) ou descartado (destino desligado)
  tentativas    int         NOT NULL DEFAULT 0,             -- quantas vezes tentou enviar
  proxima_em    timestamptz NOT NULL DEFAULT now(),         -- quando pode tentar de novo
  enviado_em    timestamptz,                                -- quando o destino respondeu 2xx
  ultimo_status int,                                        -- código HTTP da última tentativa (vazio = sem resposta)
  ultimo_erro   text        NOT NULL DEFAULT '',            -- motivo da última falha
  ultimo_corpo  text                                        -- corpo exato da última tentativa (o que foi assinado)
);
CREATE INDEX IF NOT EXISTS avisos_saida_pendentes ON avisos_saida (proxima_em) WHERE status = 'pendente';
CREATE INDEX IF NOT EXISTS avisos_saida_cliente ON avisos_saida (cliente_id, criado_em);

-- Avisos recebidos pelo receptor de teste (workflow 27), só da clínica interna. Apagados depois de 7 dias.
CREATE TABLE IF NOT EXISTS avisos_teste_recebidos (
  id            bigserial   PRIMARY KEY,                    -- número interno
  aviso_id      text        NOT NULL DEFAULT '',            -- código do aviso recebido
  evento        text        NOT NULL DEFAULT '',            -- evento do aviso
  assinatura_ok boolean     NOT NULL DEFAULT false,         -- a assinatura e o corpo conferiram
  corpo         jsonb,                                      -- o que chegou
  recebido_em   timestamptz NOT NULL DEFAULT now()          -- quando chegou
);

-- HMAC-SHA256 (hexadecimal) só com o sha256 do próprio Postgres, sem extensão. O segredo nunca sai do banco.
CREATE OR REPLACE FUNCTION rx_hmac_sha256(p_chave text, p_msg text) RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
  k bytea := convert_to(COALESCE(p_chave, ''), 'UTF8');
  ip bytea; op bytea; i int;
BEGIN
  IF length(k) > 64 THEN k := sha256(k); END IF;
  k := k || decode(repeat('00', 64 - length(k)), 'hex');
  ip := k; op := k;
  FOR i IN 0..63 LOOP
    ip := set_byte(ip, i, get_byte(k, i) # 54);
    op := set_byte(op, i, get_byte(k, i) # 92);
  END LOOP;
  RETURN encode(sha256(op || sha256(ip || convert_to(COALESCE(p_msg, ''), 'UTF8'))), 'hex');
END $$;

-- Liga (ou troca) o destino de uma clínica e devolve o segredo novo. Só clínica ativa do Enterprise ou a interna; só
-- https; o receptor de teste da RXSync só para a clínica interna. Uso no Adminer:
--   SELECT rx_aviso_destino_definir('CLIENTE-ID', 'https://...');   -- guarde o segredo que aparece
CREATE OR REPLACE FUNCTION rx_aviso_destino_definir(p_cliente_id text, p_url text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  c record;
  v_url text := btrim(COALESCE(p_url, ''));
  v_segredo text := 'whsec_' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente_id ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'Clínica % não encontrada.', p_cliente_id; END IF;
  IF upper(btrim(COALESCE(c.ativo, ''))) <> 'SIM' THEN RAISE EXCEPTION 'A clínica % não está ativa.', p_cliente_id; END IF;
  IF NOT (btrim(COALESCE(c.plano, '')) ~* '^enterprise' OR btrim(COALESCE(c.interna, '')) = 'SIM') THEN
    RAISE EXCEPTION 'Avisos de eventos são do plano Enterprise (a clínica % é %).', p_cliente_id, c.plano;
  END IF;
  IF v_url !~* '^https://[^\s/]+\.[^\s]+$' THEN RAISE EXCEPTION 'O endereço precisa começar com https://.'; END IF;
  IF v_url ~* '/webhook/avisos-teste' AND btrim(COALESCE(c.interna, '')) <> 'SIM' THEN
    RAISE EXCEPTION 'O receptor de teste da RXSync é só para a clínica interna.';
  END IF;
  INSERT INTO avisos_destinos (cliente_id, url, segredo, ativo)
  VALUES (p_cliente_id, v_url, v_segredo, true)
  ON CONFLICT (cliente_id) DO UPDATE SET url = EXCLUDED.url, segredo = EXCLUDED.segredo, ativo = true, atualizado_em = now();
  RETURN v_segredo;
END $$;

-- Desliga o destino (não registra nem envia mais; os pendentes são descartados pelo workflow 27). Devolve se desligou.
CREATE OR REPLACE FUNCTION rx_aviso_destino_desligar(p_cliente_id text) RETURNS boolean LANGUAGE sql AS $$
  WITH u AS (UPDATE avisos_destinos SET ativo = false, atualizado_em = now() WHERE cliente_id = p_cliente_id AND ativo RETURNING 1)
  SELECT EXISTS (SELECT 1 FROM u);
$$;

-- A clínica pode receber avisos agora? (destino ligado, cadastro ativo, Enterprise ou interna)
CREATE OR REPLACE FUNCTION rx_aviso_ligado(p_cliente_id text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM avisos_destinos d JOIN cadastro c ON c.cliente_id = d.cliente_id
    WHERE d.cliente_id = p_cliente_id AND d.ativo AND upper(btrim(COALESCE(c.ativo, ''))) = 'SIM'
      AND (btrim(COALESCE(c.plano, '')) ~* '^enterprise' OR btrim(COALESCE(c.interna, '')) = 'SIM'));
$$;

-- Registra um aviso na fila, se a clínica tiver destino ligado. Nunca dá erro: devolve true se registrou.
CREATE OR REPLACE FUNCTION rx_aviso_registrar(p_cliente_id text, p_evento text, p_origem text, p_dados jsonb) RETURNS boolean
LANGUAGE plpgsql AS $$
BEGIN
  IF NOT rx_aviso_ligado(p_cliente_id) THEN RETURN false; END IF;
  INSERT INTO avisos_saida (cliente_id, evento, origem, dados)
  VALUES (p_cliente_id, p_evento, COALESCE(NULLIF(btrim(p_origem), ''), 'sistema'), COALESCE(p_dados, '{}'::jsonb));
  RETURN true;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_aviso_registrar: %', SQLERRM;
  RETURN false;
END $$;

-- Data e hora em ISO 8601 no fuso da clínica (ex.: 2026-10-15T10:00:00-03:00), como na API.
CREATE OR REPLACE FUNCTION rx_aviso_iso(p_ts timestamptz, p_cliente_id text) RETURNS text LANGUAGE sql STABLE AS $$
  WITH f AS (SELECT COALESCE((SELECT z.name FROM cadastro c JOIN pg_timezone_names z ON z.name = btrim(c.fuso_horario)
                              WHERE c.cliente_id = p_cliente_id ORDER BY c.row_number LIMIT 1), 'America/Sao_Paulo') AS tz),
       o AS (SELECT f.tz, (extract(epoch FROM (p_ts AT TIME ZONE f.tz) - (p_ts AT TIME ZONE 'UTC')) / 60)::int AS m FROM f)
  SELECT CASE WHEN p_ts IS NULL THEN NULL ELSE
    to_char(p_ts AT TIME ZONE o.tz, 'YYYY-MM-DD"T"HH24:MI:SS') || CASE WHEN o.m < 0 THEN '-' ELSE '+' END
    || lpad((abs(o.m) / 60)::text, 2, '0') || ':' || lpad((abs(o.m) % 60)::text, 2, '0') END
  FROM o;
$$;

-- Dados mínimos de uma consulta para o aviso (D12): códigos, horários, situação, médico e tipo de consulta.
CREATE OR REPLACE FUNCTION rx_aviso_consulta(p_a agendamentos) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', p_a.id, 'paciente_id', p_a.paciente_id, 'inicio', rx_aviso_iso(p_a.inicio, p_a.cliente_id),
    'fim', rx_aviso_iso(p_a.fim, p_a.cliente_id), 'status', p_a.status,
    'medico_id', p_a.medico_id, 'medico', (SELECT m.nome FROM medicos m WHERE m.id = p_a.medico_id AND m.cliente_id = p_a.cliente_id),
    'tipo_consulta_id', p_a.tipo_consulta_id, 'tipo', (SELECT t.nome FROM tipos_consulta t WHERE t.id = p_a.tipo_consulta_id AND t.cliente_id = p_a.cliente_id));
$$;

-- Gatilho da agenda: agendou (nova consulta confirmada, ou cancelada que voltou a confirmada), remarcou (mudou horário,
-- médico ou tipo de uma confirmada) e cancelou (confirmada que virou cancelada). Bloqueios de horário não contam.
-- Origem: quem gravou informa alterado_por + alterado_em; sem isso, consulta nova da IA = ia, vinda do Reservio =
-- reservio, e o resto = sistema.
CREATE OR REPLACE FUNCTION rx_aviso_agenda() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  v_evento text; v_origem text; v_dados jsonb;
BEGIN
  IF NOT rx_aviso_ligado(NEW.cliente_id) THEN RETURN NULL; END IF;
  IF COALESCE(NEW.servico, '') = 'BLOQUEIO' THEN RETURN NULL; END IF;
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

-- Gatilhos (só acrescenta: cria se ainda não existir). O de alteração só roda quando muda situação, horário, médico ou tipo.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'rx_aviso_agenda_insert' AND tgrelid = 'agendamentos'::regclass) THEN
    CREATE TRIGGER rx_aviso_agenda_insert AFTER INSERT ON agendamentos FOR EACH ROW EXECUTE FUNCTION rx_aviso_agenda();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'rx_aviso_agenda_update' AND tgrelid = 'agendamentos'::regclass) THEN
    CREATE TRIGGER rx_aviso_agenda_update AFTER UPDATE OF status, inicio, fim, medico_id, tipo_consulta_id ON agendamentos
      FOR EACH ROW EXECUTE FUNCTION rx_aviso_agenda();
  END IF;
END $$;
