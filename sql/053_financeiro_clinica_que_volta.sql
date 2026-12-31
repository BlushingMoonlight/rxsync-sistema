-- RXSync: pacote 2 da auditoria "pente fino": Asaas da RXSync (#154, DEC-120) e a clínica que volta (#159, #73, DEC-121).
-- O que é:
--   1) F-02 (DEC-120): cadastro.asaas_cancelar_falta = o dia em que o cancelamento da assinatura falhou no Asaas. O 31 tenta
--      de novo todo dia e só apaga os dados depois que o Asaas cancelar;
--   2) F-08: asaas_eventos_vistos guarda cada aviso do Asaas já tratado pelo 30 (30 dias); o repetido é ignorado;
--   3) F-07: pagamentos_reservas segura a consulta enquanto o 32 cria o link no Asaas (10 minutos). Dois pedidos ao mesmo
--      tempo não criam dois links. Link pago de consulta já paga por outro link vira "duplicado"; o estorno só desmarca a
--      consulta se nenhum outro link dela estiver pago;
--   4) C-01, C-02, N-01 e N-04 (DEC-121): rx_cadastro_campos_contrato() é a lista única do que é do contrato (go-live,
--      prazos, avisos, cancelamento, suspensão e a cobrança no Asaas). O 25 e o 31 zeram essa lista ao apagar os dados, e o 20
--      ao reaproveitar uma linha "Dados apagados". As linhas que já estão assim são corrigidas aqui. O asaas_cliente_id e o
--      expurgo_em ficam (cliente do Asaas reaproveitável; histórico da regra "um teste por cliente", cláusula 4.13);
--   5) N-01: rx_conta_exclusao_caso decide "sem go-live" pelo status (Aceite registrado, Pago, Aguardando dados, Em
--      implantação), não só pelo data_golive;
--   6) #73 (DEC-121): rx_contrato_parado_encerrar encerra o contratado que não pagou em 30 dias do aceite (o 25 confere no
--      Asaas antes).
-- Quem usa: workflows 20, 25 e 31 (rx_cadastro_campos_contrato), 25 (rx_contrato_parado_encerrar), 30 (rx_asaas_evento_visto), 32 (as funções do Asaas da
--   clínica), 29 (rx_conta_exclusao_caso).
-- Pode rodar de novo sem problema: ADD COLUMN/CREATE TABLE IF NOT EXISTS e CREATE OR REPLACE FUNCTION; a correção das linhas
--   "Dados apagados" só zera campos que já deviam estar vazios.
-- Funções copiadas (só os trechos marcados "sql/053" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_pagamento_asaas_preparar, rx_pagamento_asaas_rotina, rx_pagamento_asaas_links, rx_pagamento_asaas_confirmar (sql/038),
--   rx_conta_exclusao_caso (sql/051).
SET client_min_messages = warning;

-- ============================================================ 1) F-02: cancelamento que falhou no Asaas

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_cancelar_falta text NOT NULL DEFAULT '';
COMMENT ON COLUMN cadastro.asaas_cancelar_falta IS 'Dia (AAAA-MM-DD) em que o cancelamento da assinatura falhou no Asaas (DEC-120). O 31 tenta de novo todo dia e só apaga os dados depois que o Asaas cancelar. Vazio = nada pendente.';

-- ============================================================ 2) F-08: aviso do Asaas já tratado

CREATE TABLE IF NOT EXISTS asaas_eventos_vistos (
  chave     text        PRIMARY KEY,                 -- o código do evento (evt_...) ou "pay_...|EVENTO" quando o aviso não traz o código
  visto_em  timestamptz NOT NULL DEFAULT now()       -- quando o 30 tratou (sai em 30 dias)
);
COMMENT ON TABLE asaas_eventos_vistos IS 'Avisos do Asaas da RXSync já tratados pelo workflow 30 (F-08, sql/053). O repetido é ignorado. 30 dias.';

-- Primeira vez que o 30 vê este aviso? true = trata; false = repetido (ignora). Chave vazia = trata (não dá para saber).
CREATE OR REPLACE FUNCTION rx_asaas_evento_visto(p_chave text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_novo boolean;
BEGIN
  IF btrim(COALESCE(p_chave, '')) = '' THEN RETURN true; END IF;
  DELETE FROM asaas_eventos_vistos WHERE visto_em < now() - interval '30 days';
  INSERT INTO asaas_eventos_vistos (chave) VALUES (left(btrim(p_chave), 200)) ON CONFLICT DO NOTHING RETURNING true INTO v_novo;
  RETURN COALESCE(v_novo, false);
END $$;

-- ============================================================ 3) F-07: um link por consulta

CREATE TABLE IF NOT EXISTS pagamentos_reservas (
  cliente_id      text        NOT NULL,               -- a clínica
  agendamento_id  bigint      NOT NULL,               -- a consulta que está ganhando um link no Asaas
  reservado_em    timestamptz NOT NULL DEFAULT now(), -- quando o 32 começou (vale 10 minutos; depois, outro pedido pode tentar)
  PRIMARY KEY (cliente_id, agendamento_id)
);
COMMENT ON TABLE pagamentos_reservas IS 'Consulta reservada enquanto o 32 cria o link no Asaas da clínica (F-07, sql/053): dois pedidos ao mesmo tempo não criam dois links. Sai quando o link é gravado ou em 10 minutos.';
COMMENT ON COLUMN pagamentos_consulta.situacao IS 'aberto, pago, estornado, valor_diferente, desativado ou duplicado (pago depois de a consulta já estar paga por outro link; sql/053)';

-- Reserva a consulta para criar o link. true = é sua; false = outro pedido está criando (há menos de 10 minutos).
CREATE OR REPLACE FUNCTION rx_pagamento_reservar(p_cliente text, p_agendamento bigint) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_ok boolean;
BEGIN
  INSERT INTO pagamentos_reservas (cliente_id, agendamento_id) VALUES (p_cliente, p_agendamento)
  ON CONFLICT (cliente_id, agendamento_id) DO UPDATE SET reservado_em = now()
    WHERE pagamentos_reservas.reservado_em < now() - interval '10 minutes'
  RETURNING true INTO v_ok;
  DELETE FROM pagamentos_reservas WHERE reservado_em < now() - interval '1 day';
  RETURN COALESCE(v_ok, false);
END $$;

-- rx_pagamento_asaas_preparar copiada do sql/038. Mudança (sql/053): a reserva da consulta.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_preparar(p_cliente text, p_ids jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c record; v_itens jsonb := '[]'::jsonb; r record; d jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM integracoes_pagamento i WHERE i.cliente_id = p_cliente AND i.ativo) OR jsonb_typeof(p_ids) <> 'array' THEN
    RETURN jsonb_build_object('ok', false);
  END IF;
  SELECT x.nome_exibicao, x.fuso_horario INTO c FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  FOR r IN SELECT g.id, g.inicio FROM agendamentos g WHERE g.cliente_id = p_cliente
             AND g.id IN (SELECT (e #>> '{}')::bigint FROM jsonb_array_elements(p_ids) e WHERE (e #>> '{}') ~ '^\d{1,15}$')
           ORDER BY g.inicio LIMIT 20 LOOP
    d := rx_pagamento_dados(p_cliente, r.id, false);
    -- sql/053 (F-07): só entra quem conseguir a reserva da consulta (outro pedido ao mesmo tempo fica de fora).
    IF d ->> 'modo' = 'asaas' AND d ->> 'link' IS NULL AND rx_pagamento_reservar(p_cliente, r.id) THEN
      v_itens := v_itens || jsonb_build_object('id', r.id, 'inicio', r.inicio, 'valor', (d ->> 'valor')::numeric);
    END IF;
  END LOOP;
  RETURN jsonb_build_object('ok', true, 'itens', v_itens, 'nome_exibicao', COALESCE(c.nome_exibicao, ''),
    'fuso', COALESCE(NULLIF(btrim(c.fuso_horario), ''), 'America/Sao_Paulo'),
    'chave', pgp_sym_decrypt((SELECT i.chave_cripto FROM integracoes_pagamento i WHERE i.cliente_id = p_cliente),
                             (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')));
END $$;

-- rx_pagamento_asaas_rotina copiada do sql/038. Mudança (sql/053): a reserva da consulta.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_rotina() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE i record; v_saida jsonb := '[]'::jsonb; v_des jsonb; v_ger jsonb; r record; d jsonb; c record;
BEGIN
  FOR i IN SELECT * FROM integracoes_pagamento WHERE ativo LOOP
    SELECT COALESCE(jsonb_agg(jsonb_build_object('pc_id', x.id, 'link_id', x.link_id)), '[]'::jsonb) INTO v_des FROM (
      SELECT p.id, p.link_id FROM pagamentos_consulta p LEFT JOIN agendamentos g ON g.cliente_id = p.cliente_id AND g.id = p.agendamento_id
      WHERE p.cliente_id = i.cliente_id AND p.situacao = 'aberto'
        AND (g.id IS NULL OR g.status <> 'confirmado' OR g.pago_em IS NOT NULL OR g.inicio <= now())
      ORDER BY p.id LIMIT 30) x;
    v_ger := '[]'::jsonb;
    FOR r IN SELECT g.id, g.inicio FROM agendamentos g
             WHERE g.cliente_id = i.cliente_id AND g.status = 'confirmado' AND g.pago_em IS NULL AND COALESCE(g.servico, '') <> 'BLOQUEIO'
               AND g.inicio > now() AND g.inicio < now() + interval '75 hours'
               AND NOT EXISTS (SELECT 1 FROM pagamentos_consulta p WHERE p.cliente_id = g.cliente_id AND p.agendamento_id = g.id AND p.situacao = 'aberto')
             ORDER BY g.inicio LIMIT 20 LOOP
      d := rx_pagamento_dados(i.cliente_id, r.id, true);
      -- sql/053 (F-07): só entra quem conseguir a reserva da consulta.
      IF d ->> 'modo' = 'asaas' AND d ->> 'link' IS NULL AND rx_pagamento_reservar(i.cliente_id, r.id) THEN
        v_ger := v_ger || jsonb_build_object('id', r.id, 'inicio', r.inicio, 'valor', (d ->> 'valor')::numeric);
      END IF;
    END LOOP;
    IF jsonb_array_length(v_des) > 0 OR jsonb_array_length(v_ger) > 0 THEN
      SELECT x.nome_exibicao, x.fuso_horario INTO c FROM cadastro x WHERE x.cliente_id = i.cliente_id ORDER BY x.row_number LIMIT 1;
      v_saida := v_saida || jsonb_build_object('cliente_id', i.cliente_id, 'desativar', v_des, 'gerar', v_ger,
        'nome_exibicao', COALESCE(c.nome_exibicao, ''), 'fuso', COALESCE(NULLIF(btrim(c.fuso_horario), ''), 'America/Sao_Paulo'),
        'chave', pgp_sym_decrypt(i.chave_cripto, (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')));
    END IF;
  END LOOP;
  RETURN v_saida;
END $$;

-- rx_pagamento_asaas_links copiada do sql/038. Mudança (sql/053): solta a reserva.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_links(p_cliente text, p_links jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  IF jsonb_typeof(p_links) <> 'array' THEN RETURN 0; END IF;
  INSERT INTO pagamentos_consulta (cliente_id, agendamento_id, link_id, url, valor)
  SELECT p_cliente, g.id, x.link_id, x.url, x.valor
  FROM jsonb_to_recordset(p_links) AS x(id bigint, link_id text, url text, valor numeric)
  JOIN agendamentos g ON g.cliente_id = p_cliente AND g.id = x.id
  WHERE COALESCE(x.link_id, '') ~ '^[A-Za-z0-9_-]{1,64}$' AND rx_link_https(x.url) IS NOT NULL AND x.valor > 0
  ON CONFLICT (cliente_id, link_id) DO NOTHING;
  GET DIAGNOSTICS n = ROW_COUNT;
  -- sql/053 (F-07): o link foi gravado, a reserva da consulta sai.
  DELETE FROM pagamentos_reservas WHERE cliente_id = p_cliente
    AND agendamento_id IN (SELECT x.id FROM jsonb_to_recordset(p_links) AS x(id bigint));
  UPDATE integracoes_pagamento SET status = 'ok', ultimo_erro = NULL, atualizado_em = now() WHERE cliente_id = p_cliente AND n > 0;
  RETURN n;
END $$;

-- rx_pagamento_asaas_confirmar copiada do sql/038. Mudanças (sql/053): "duplicado" e o estorno com outro link pago.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_confirmar(p_cliente text, p_pc_id bigint, p_pagamento jsonb)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE pc record; v_status text := COALESCE(p_pagamento ->> 'status', ''); v_valor numeric; v_pago boolean;
BEGIN
  SELECT * INTO pc FROM pagamentos_consulta WHERE id = p_pc_id AND cliente_id = p_cliente FOR UPDATE;
  IF NOT FOUND OR COALESCE(p_pagamento ->> 'paymentLink', '') <> pc.link_id OR COALESCE(p_pagamento ->> 'id', '') !~ '^pay_[A-Za-z0-9]{1,64}$' THEN
    RETURN jsonb_build_object('ok', false, 'acao', 'nao_confere');
  END IF;
  v_valor := CASE WHEN COALESCE(p_pagamento ->> 'value', '') ~ '^\d{1,7}(\.\d{1,2})?$' THEN (p_pagamento ->> 'value')::numeric END;
  IF v_status IN ('RECEIVED', 'CONFIRMED', 'RECEIVED_IN_CASH') THEN
    IF v_valor IS NULL OR v_valor < pc.valor THEN
      UPDATE pagamentos_consulta SET situacao = 'valor_diferente', cobranca_id = p_pagamento ->> 'id', valor_pago = v_valor WHERE id = pc.id;
      RETURN jsonb_build_object('ok', true, 'acao', 'valor_diferente');
    END IF;
    -- sql/053 (F-07): a consulta já foi paga por outro link: este pagamento é "duplicado" (o 32 avisa) e não muda a consulta.
    IF EXISTS (SELECT 1 FROM pagamentos_consulta o WHERE o.cliente_id = p_cliente AND o.agendamento_id = pc.agendamento_id
               AND o.id <> pc.id AND o.situacao = 'pago') THEN
      UPDATE pagamentos_consulta SET situacao = 'duplicado', cobranca_id = p_pagamento ->> 'id', valor_pago = v_valor,
                                     pago_em = COALESCE(pago_em, now()) WHERE id = pc.id;
      RETURN jsonb_build_object('ok', true, 'acao', 'duplicado');
    END IF;
    UPDATE pagamentos_consulta SET situacao = 'pago', cobranca_id = p_pagamento ->> 'id', valor_pago = v_valor,
                                   pago_em = COALESCE(pago_em, now()) WHERE id = pc.id;
    PERFORM rx_agenda_pago(p_cliente, pc.agendamento_id, true, 'asaas');
    RETURN jsonb_build_object('ok', true, 'acao', 'pago');
  ELSIF v_status = 'REFUNDED' THEN
    UPDATE pagamentos_consulta SET situacao = 'estornado' WHERE id = pc.id;
    SELECT (pago_origem = 'asaas') INTO v_pago FROM agendamentos WHERE cliente_id = p_cliente AND id = pc.agendamento_id;
    -- sql/053 (F-07): só desmarca se nenhum outro link da consulta continua pago.
    IF v_pago AND NOT EXISTS (SELECT 1 FROM pagamentos_consulta o WHERE o.cliente_id = p_cliente AND o.agendamento_id = pc.agendamento_id
                                  AND o.id <> pc.id AND o.situacao = 'pago') THEN PERFORM rx_agenda_pago(p_cliente, pc.agendamento_id, false, 'asaas'); END IF;
    RETURN jsonb_build_object('ok', true, 'acao', 'estornado');
  END IF;
  RETURN jsonb_build_object('ok', true, 'acao', 'ignorado');
END $$;

-- ============================================================ 4) a clínica que volta: o que é do contrato

-- A lista única do que é do contrato (DEC-121), como {campo: ''}: o 25 e o 31 juntam ao "Limpar cadastro"; o 20 usa ao
-- reaproveitar uma linha "Dados apagados". Ficam: asaas_cliente_id e expurgo_em.
CREATE OR REPLACE FUNCTION rx_cadastro_campos_contrato() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_object_agg(c, '') FROM unnest(ARRAY['data_golive', 'trial_fim', 'trial_aviso', 'parado_aviso', 'expurgo_aviso', 'cancelar_em', 'suspenso_em', 'suspensao_motivo', 'inadimplencia_aviso', 'asaas_assinatura_id', 'asaas_taxa_id', 'asaas_link', 'asaas_valor', 'asaas_cobranca_em', 'asaas_taxa_em', 'asaas_ultimo_pagamento', 'asaas_cancelar_falta']) c;
$$;

-- As linhas que já foram apagadas com esses campos preenchidos (antes deste SQL).
DO $$
DECLARE v_set text;
BEGIN
  SELECT string_agg(format('%I = %L', k, ''), ', ') INTO v_set FROM jsonb_object_keys(rx_cadastro_campos_contrato()) k;
  EXECUTE 'UPDATE cadastro SET ' || v_set || ' WHERE btrim(COALESCE(status, '''')) = ''Dados apagados''';
END $$;

-- ============================================================ 5) exclusão: "sem go-live" pelo status (N-01)

-- rx_conta_exclusao_caso copiada do sql/051. Mudança (sql/053): o caso "sem go-live" vale pelo status; o cancelar_em
-- antigo de uma linha reaproveitada não recusa o pedido.
CREATE OR REPLACE FUNCTION rx_conta_exclusao_caso(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_status text; v_aceite date; v_fim date;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('recusa', 'Conta não encontrada.'); END IF;
  v_status := btrim(COALESCE(c.status, ''));
  IF v_status IN ('Cancelado', 'Dados apagados') THEN RETURN jsonb_build_object('recusa', 'Esta conta já está encerrada.'); END IF;
  IF upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN
    RETURN jsonb_build_object('caso', 'interna', 'texto', 'Clínica interna da RXSync: a confirmação só é registrada, nada é cancelado (simulado).');
  END IF;
  IF lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' THEN
    IF v_status = 'Teste encerrado' THEN RETURN jsonb_build_object('recusa', 'O teste grátis já foi encerrado. Os dados são apagados 15 dias depois do fim do teste.'); END IF;
    IF v_status = 'Pago' THEN RETURN jsonb_build_object('recusa', 'Seu pagamento acabou de ser confirmado. Atualize a página em alguns minutos e tente de novo.'); END IF;
    RETURN jsonb_build_object('caso', 'teste', 'fim', v_hoje, 'apagar', v_hoje + 16,
      'texto', 'O teste grátis é encerrado hoje e a assistente é desligada. Nada é cobrado. Os dados ficam guardados 15 dias (cláusula 4.12) e depois são apagados.');
  END IF;
  -- sql/053 (N-01, N-04): quem ainda não foi ao ar decide pelo STATUS (uma linha reaproveitada podia trazer o data_golive
  -- e o cancelar_em do contrato antigo).
  IF btrim(COALESCE(c.cancelar_em, '')) <> '' AND v_status NOT IN ('Aceite registrado', 'Pago', 'Aguardando dados', 'Em implantação') THEN
    RETURN jsonb_build_object('recusa', 'O cancelamento já está agendado para ' || to_char(rx_central_dia(c.cancelar_em), 'DD/MM/YYYY') || '.');
  END IF;
  IF lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' THEN
    RETURN jsonb_build_object('caso', 'anual',
      'texto', 'Como o plano é anual, o pedido vai para a nossa equipe, que fala com você sobre as condições do encerramento antecipado (cláusula 18.4). Nada muda até combinarmos.');
  END IF;
  IF btrim(COALESCE(c.data_golive, '')) = '' OR v_status IN ('Aceite registrado', 'Pago', 'Aguardando dados', 'Em implantação') THEN
    v_aceite := rx_central_dia(c.data_aceite);
    RETURN jsonb_build_object('caso', 'sem_golive', 'fim', v_hoje, 'apagar', v_hoje + 15,
      'arrependimento', v_aceite IS NOT NULL AND v_hoje - v_aceite <= 7,
      'texto', 'A assistente ainda não foi ao ar: o contrato é encerrado hoje e não há novas cobranças. '
        || CASE WHEN v_aceite IS NOT NULL AND v_hoje - v_aceite <= 7
                THEN 'Como faz até 7 dias do aceite, o que você pagou é devolvido integralmente em até 10 dias (cláusula 4.8). '
                ELSE 'Sobre o que já foi pago, a nossa equipe fala com você. A taxa de implantação não é devida antes do go-live (cláusula 11.1). ' END
        || 'Os dados são apagados 15 dias depois.');
  END IF;
  v_fim := v_hoje + 30;
  RETURN jsonb_build_object('caso', 'mensal', 'fim', v_fim, 'apagar', v_fim + 15,
    'texto', 'Aviso de 30 dias (cláusula 18.1): a assistente continua funcionando até ' || to_char(v_fim, 'DD/MM/YYYY')
      || '. Nesse dia, o contrato é encerrado, sem novas cobranças (as que vencerem até lá continuam devidas). Os dados são apagados 15 dias depois. '
      || 'Até ' || to_char(v_fim, 'DD/MM/YYYY') || ', dá para desistir em Conta › Plano e pagamento.');
END $$;

-- ============================================================ 6) #73: contratado que não pagou em 30 dias (DEC-121)

-- Encerra o contrato de quem aceitou e não pagou em 30 dias (workflow 25, depois de conferir no Asaas que não há pagamento
-- confirmado nem em compensação). Igual ao "sem go-live" da exclusão (DEC-114): cancelar_em = hoje (o 31 encerra na rodada
-- das 8h10 e apaga os dados 15 dias depois) e a assinatura cancelada no Asaas pela fila do 31. Só para contratado em
-- "Aceite registrado", sem go-live e sem cancelamento marcado; senão, não faz nada.
CREATE OR REPLACE FUNCTION rx_contrato_parado_encerrar(p_cliente text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_hoje text := to_char(rx_central_hoje(), 'YYYY-MM-DD');
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF c.cliente_id IS NULL OR lower(btrim(COALESCE(c.modalidade, ''))) <> 'contratado' OR btrim(COALESCE(c.status, '')) <> 'Aceite registrado'
     OR btrim(COALESCE(c.data_golive, '')) <> '' OR btrim(COALESCE(c.cancelar_em, '')) <> '' THEN
    RETURN jsonb_build_object('ok', false);
  END IF;
  UPDATE cadastro SET cancelar_em = v_hoje, parado_aviso = v_hoje, ativo = 'NAO' WHERE cliente_id = p_cliente;
  IF btrim(COALESCE(c.asaas_assinatura_id, '')) <> '' THEN
    PERFORM rx_asaas_pedido_criar(p_cliente, 'assinatura_cancelar', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}', '{}',
      'contratado sem pagamento em 30 dias do aceite (#73, DEC-121)', NULL);
  END IF;
  RETURN jsonb_build_object('ok', true, 'fila', btrim(COALESCE(c.asaas_assinatura_id, '')) <> '');
END $$;
