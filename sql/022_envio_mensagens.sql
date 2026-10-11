-- RXSync: envio de mensagens pela API (Projeto 1, Lote 5, item 32; plano Enterprise).
-- O que é: o sistema da clínica pede, pela API (workflow 26), uma mensagem de texto para um paciente que já tem conversa
--   no WhatsApp da clínica. O pedido entra numa fila (api_envios) e o workflow 28 envia, das 8h às 20h no fuso da
--   clínica, com 1,5 a 3 minutos entre as mensagens que a clínica inicia (somando os avisos do workflow 14), no máximo
--   30 por hora. Limite: 200 pedidos por dia (50 nas 2 primeiras semanas). Quem pediu para não receber (SAIR) é recusado
--   no pedido e conferido de novo no envio. O que não sai em 24 horas expira. Erro no envio não tenta de novo (pode ter
--   chegado ao paciente). O resultado vai para o sistema da clínica pelos avisos de eventos (item 31).
-- Quem usa: workflow 26 (rx_api_mensagem: pedir e consultar); workflow 28 (envia e grava o resultado); workflows 14 e 28
--   (rx_reservar_envio e rx_marcar_envio: intervalo entre as mensagens que a clínica inicia); workflow 03 (apaga os
--   pedidos depois de 90 dias). O texto da mensagem é apagado do banco assim que o pedido termina (enviada, erro,
--   expirada ou recusada).
-- Pode rodar de novo sem problema: só CREATE ... IF NOT EXISTS / CREATE OR REPLACE FUNCTION; não apaga nada.
SET client_min_messages = warning;

-- Pedidos de envio (uma linha por mensagem pedida pela API).
CREATE TABLE IF NOT EXISTS api_envios (
  id            bigserial   PRIMARY KEY,                    -- número interno
  envio_id      text        NOT NULL UNIQUE DEFAULT ('msg_' || replace(gen_random_uuid()::text, '-', '')), -- código devolvido ao sistema da clínica
  cliente_id    text        NOT NULL,                       -- a clínica (vem da chave da API)
  chave         text,                                       -- código opcional do sistema da clínica contra pedido repetido (24 horas)
  paciente_id   text,                                       -- paciente, quando o pedido veio pelo código (ou o achado pelo telefone)
  telefone      text        NOT NULL,                       -- telefone do paciente, só dígitos
  texto         text        NOT NULL DEFAULT '',            -- a mensagem (até 1.000 caracteres); apagada quando o pedido termina
  status        text        NOT NULL DEFAULT 'na_fila',     -- na_fila, enviando, enviada, erro, expirada ou recusada
  motivo        text        NOT NULL DEFAULT '',            -- por que não foi enviada
  conversa_id   bigint,                                     -- conversa do Chatwoot usada no envio
  criado_em     timestamptz NOT NULL DEFAULT now(),         -- quando o pedido chegou
  reservado_em  timestamptz,                                -- quando o workflow 28 pegou para enviar
  enviado_em    timestamptz                                 -- quando foi enviada
);
CREATE INDEX IF NOT EXISTS api_envios_fila ON api_envios (cliente_id, id) WHERE status IN ('na_fila', 'enviando');
CREATE INDEX IF NOT EXISTS api_envios_cliente ON api_envios (cliente_id, criado_em);
CREATE INDEX IF NOT EXISTS api_envios_chave ON api_envios (cliente_id, chave) WHERE chave IS NOT NULL;

-- Última mensagem que a clínica iniciou (aviso do workflow 14 ou envio da API), para nunca mandar duas com menos de 1 minuto.
CREATE TABLE IF NOT EXISTS clinica_ultimo_envio (
  cliente_id    text        PRIMARY KEY,                    -- a clínica
  enviado_em    timestamptz NOT NULL                        -- última reserva ou envio de mensagem iniciada pela clínica
);

-- Reserva a vez da clínica: só devolve true se a última reserva/envio foi há p_min_seg segundos ou mais (atômico).
CREATE OR REPLACE FUNCTION rx_reservar_envio(p_cliente_id text, p_min_seg int) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO clinica_ultimo_envio AS u (cliente_id, enviado_em) VALUES (p_cliente_id, clock_timestamp())
  ON CONFLICT (cliente_id) DO UPDATE SET enviado_em = clock_timestamp()
  WHERE u.enviado_em <= clock_timestamp() - make_interval(secs => GREATEST(COALESCE(p_min_seg, 60), 60));
  RETURN FOUND;
END $$;

-- Marca que a clínica acabou de enviar (o intervalo conta do envio de verdade, não só da reserva).
CREATE OR REPLACE FUNCTION rx_marcar_envio(p_cliente_id text) RETURNS boolean LANGUAGE sql AS $$
  INSERT INTO clinica_ultimo_envio AS u (cliente_id, enviado_em) VALUES (p_cliente_id, clock_timestamp())
  ON CONFLICT (cliente_id) DO UPDATE SET enviado_em = GREATEST(u.enviado_em, clock_timestamp())
  RETURNING true;
$$;

-- Algum paciente desse telefone (DDD + 8 finais) pediu para não receber? (SAIR)
CREATE OR REPLACE FUNCTION rx_nao_contatar(p_cliente_id text, p_telefone text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente_id AND p.nao_contatar_em IS NOT NULL
                   AND rx_tel_chave(p.telefone) = rx_tel_chave(p_telefone));
$$;

-- Ações da API (workflow 26): mensagem_enviar e mensagem_consultar. Devolve {status (HTTP), resposta}.
-- O cliente vem da chave da API, nunca do pedido.
CREATE OR REPLACE FUNCTION rx_api_mensagem(p_cliente_id text, p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'::jsonb);
  v_texto text; v_chave text; v_pid text; v_tel text;
  v_tz text; v_hoje int; v_primeiro timestamptz; v_limite int;
  e api_envios%ROWTYPE;
BEGIN
  IF p_acao = 'mensagem_consultar' THEN
    SELECT * INTO e FROM api_envios
    WHERE cliente_id = p_cliente_id
      AND ((COALESCE(d->>'envio_id', '') <> '' AND envio_id = d->>'envio_id')
        OR (COALESCE(d->>'envio_id', '') = '' AND COALESCE(d->>'chave', '') <> '' AND chave = d->>'chave'))
    ORDER BY id DESC LIMIT 1;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('status', 404, 'resposta', jsonb_build_object('ok', false, 'erro', 'envio', 'mensagem', 'Envio não encontrado (informe envio_id ou chave).'));
    END IF;
    RETURN jsonb_build_object('status', 200, 'resposta', jsonb_build_object('ok', true, 'envio', jsonb_build_object(
      'envio_id', e.envio_id, 'chave', e.chave, 'paciente_id', e.paciente_id, 'status', e.status, 'motivo', e.motivo,
      'criado_em', rx_aviso_iso(e.criado_em, e.cliente_id), 'enviado_em', rx_aviso_iso(e.enviado_em, e.cliente_id))));
  END IF;

  IF p_acao <> 'mensagem_enviar' THEN
    RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'acao', 'mensagem', 'Ação inválida.'));
  END IF;

  -- Texto: obrigatório, até 1.000 caracteres, enviado exatamente como veio (sem espaços nas pontas).
  v_texto := btrim(COALESCE(d->>'texto', ''), E' \t\r\n');
  IF v_texto = '' OR char_length(v_texto) > 1000 THEN
    RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'dados', 'mensagem', 'texto obrigatório, com até 1.000 caracteres.'));
  END IF;
  v_chave := NULLIF(btrim(COALESCE(d->>'chave', '')), '');
  IF v_chave IS NOT NULL AND v_chave !~ '^[A-Za-z0-9_.:-]{1,80}$' THEN
    RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'dados', 'mensagem', 'chave inválida (até 80 letras, números, _ . : -).'));
  END IF;

  -- Pedido repetido (mesma chave em 24 horas): devolve o mesmo envio, sem enviar de novo.
  IF v_chave IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtext(p_cliente_id || '|' || v_chave));
    SELECT * INTO e FROM api_envios WHERE cliente_id = p_cliente_id AND chave = v_chave AND criado_em > now() - interval '24 hours'
    ORDER BY id DESC LIMIT 1;
    IF FOUND THEN
      RETURN jsonb_build_object('status', 200, 'resposta', jsonb_build_object('ok', true, 'envio_id', e.envio_id, 'status', e.status, 'repetido', true));
    END IF;
  END IF;

  -- Paciente: pelo código (da própria clínica) ou pelo telefone (DDD + 8 finais).
  v_pid := NULLIF(upper(btrim(COALESCE(d->>'paciente_id', ''))), '');
  IF v_pid IS NOT NULL THEN
    SELECT p.telefone INTO v_tel FROM pacientes p WHERE p.cliente_id = p_cliente_id AND p.paciente_id = v_pid;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('status', 404, 'resposta', jsonb_build_object('ok', false, 'erro', 'paciente', 'mensagem', 'Paciente não encontrado nesta clínica.'));
    END IF;
  ELSE
    v_tel := regexp_replace(COALESCE(d->>'telefone', ''), '\D', '', 'g');
    IF length(v_tel) < 10 OR length(v_tel) > 13 THEN
      RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'dados', 'mensagem', 'Informe paciente_id ou telefone com DDD (10 a 13 dígitos).'));
    END IF;
    SELECT p.paciente_id INTO v_pid FROM pacientes p WHERE p.cliente_id = p_cliente_id AND rx_tel_chave(p.telefone) = rx_tel_chave(v_tel)
    ORDER BY p.criado_em LIMIT 1;
  END IF;
  v_tel := regexp_replace(COALESCE(v_tel, ''), '\D', '', 'g');
  IF rx_tel_chave(v_tel) IS NULL THEN
    RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'dados', 'mensagem', 'O paciente não tem telefone válido.'));
  END IF;

  -- Pediu para não receber (SAIR): recusa já no pedido.
  IF rx_nao_contatar(p_cliente_id, v_tel) THEN
    RETURN jsonb_build_object('status', 409, 'resposta', jsonb_build_object('ok', false, 'erro', 'nao_contatar', 'mensagem', 'Esse paciente pediu para não receber mensagens da clínica (SAIR).'));
  END IF;

  -- Limite por dia (no fuso da clínica), contado no pedido: 200; 50 nas 2 primeiras semanas de envio.
  v_tz := COALESCE((SELECT z.name FROM cadastro c JOIN pg_timezone_names z ON z.name = btrim(c.fuso_horario)
                    WHERE c.cliente_id = p_cliente_id ORDER BY c.row_number LIMIT 1), 'America/Sao_Paulo');
  PERFORM pg_advisory_xact_lock(hashtext('api_envios|' || p_cliente_id));
  SELECT count(*) FILTER (WHERE (criado_em AT TIME ZONE v_tz)::date = (now() AT TIME ZONE v_tz)::date), min(criado_em)
    INTO v_hoje, v_primeiro FROM api_envios WHERE cliente_id = p_cliente_id;
  v_limite := CASE WHEN v_primeiro IS NULL OR v_primeiro > now() - interval '14 days' THEN 50 ELSE 200 END;
  IF v_hoje >= v_limite THEN
    RETURN jsonb_build_object('status', 429, 'resposta', jsonb_build_object('ok', false, 'erro', 'limite',
      'mensagem', 'Limite de ' || v_limite || ' mensagens por dia atingido' || CASE WHEN v_limite = 50 THEN ' (nas 2 primeiras semanas)' ELSE '' END || '. Tente amanhã.'));
  END IF;

  INSERT INTO api_envios (cliente_id, chave, paciente_id, telefone, texto,
                          conversa_id)
  VALUES (p_cliente_id, v_chave, v_pid, v_tel, v_texto,
          (SELECT a.conversa_id FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.conversa_id IS NOT NULL
             AND rx_tel_chave(a.telefone_paciente) = rx_tel_chave(v_tel) ORDER BY a.criado_em DESC LIMIT 1))
  RETURNING * INTO e;
  RETURN jsonb_build_object('status', 200, 'resposta', jsonb_build_object('ok', true, 'envio_id', e.envio_id, 'status', e.status));
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_api_mensagem: %', SQLERRM;
  RETURN jsonb_build_object('status', 500, 'resposta', jsonb_build_object('ok', false, 'erro', 'interno', 'mensagem', 'Não consegui registrar o pedido agora. Tente de novo.'));
END $$;
