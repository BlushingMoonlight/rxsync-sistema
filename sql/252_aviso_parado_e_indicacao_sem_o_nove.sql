SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/252 · O aviso de clínica parada não se perde, e a indicação reconhece o mesmo celular sem o 9 (DEC-450).
-- O que é:
--   1) rx_maria_parado_vale: a regra de quando o onboarding.parado vale, num lugar só. O gatilho do cadastro cria por ela, e
--      a fila confere por ela antes de mandar. Antes, a fila só aceitava "Em implantação": se a primeira entrega falhava, o
--      aviso da clínica em teste, aguardando dados ou paga era descartado;
--   2) a fila confere em toda tentativa, também na primeira: quem já foi ao ar não recebe;
--   3) rx_indicacao_bate: o WhatsApp de quem indicou e o do indicado comparados pelo DDD e pelos 8 últimos dígitos (a
--      rx_tel_chave, como no sql/250). DDD diferente continua sendo outro número.
-- NADA LIGA AQUI: a maria_eventos não muda.
-- Quem usa: o gatilho do cadastro, o workflow 44 (o lote) e a conferência das indicações (o 20, o 24 e o 30).
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: não (o aviso já vencido não volta, e a indicação que já
--   passou da conferência não é refeita).
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) quando o aviso de clínica parada vale
CREATE OR REPLACE FUNCTION rx_maria_parado_vale(p_status text, p_golive text, p_ocorrencia text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  -- O do "conectar" (rx_retomada_maria_conectar, sql/153) nasce só em "Em implantação"; o do parado_aviso, nas quatro.
  SELECT btrim(COALESCE(p_golive, '')) = ''
     AND CASE WHEN p_ocorrencia = 'conectar' THEN btrim(COALESCE(p_status, '')) = 'Em implantação'
              ELSE btrim(COALESCE(p_status, '')) IN ('Em teste', 'Aguardando dados', 'Em implantação', 'Pago') END
$$;
COMMENT ON FUNCTION rx_maria_parado_vale(text, text, text) IS 'Se o onboarding.parado vale para a situação, a data do go-live e a ocorrência do aviso: sem go-live e ainda numa etapa de implantação (o "conectar", só em "Em implantação"). Quem usa: rx_maria_gatilho_cliente (cria) e rx_maria_saida_lote (confere antes de mandar) (sql/252, DEC-450).';

-- ============================================================ 2) o gatilho que cria (cópia do sql/248; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cliente() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_dias integer;
BEGIN
  -- O 25 grava o parado_aviso no teste parado (3 dias) e no contrato parado (15, 30 e a cada 30 dias); o "Adiar
  -- encerramento" também o regrava no "Aceite registrado", que não é implantação parada.
  IF btrim(NEW.parado_aviso) <> '' AND NEW.parado_aviso IS DISTINCT FROM OLD.parado_aviso
     -- sql/252 (DEC-450): a regra mora na rx_maria_parado_vale, a mesma que a fila confere antes de mandar.
     AND rx_maria_parado_vale(NEW.status, NEW.data_golive, NEW.parado_aviso) THEN
    v_dias := rx_maria_data(NEW.parado_aviso) - rx_maria_data(NEW.data_aceite);
    -- DEC-348: o pago parado (15 dias ou mais) vai à Maria no máximo 3 vezes por clínica; depois, só o Jean.
    IF COALESCE(v_dias, 0) < 15
       OR (SELECT count(*) FROM maria_saida s
            WHERE s.tipo = 'onboarding.parado' AND s.ref_externa = NEW.cliente_id AND s.ocorrencia <> 'conectar'
              AND COALESCE((s.corpo #>> '{dados,dias_parado}')::integer, 0) >= 15) < 3 THEN
      PERFORM rx_maria_evento_cliente('onboarding.parado', NEW.cliente_id, NEW.parado_aviso,
        jsonb_build_object('etapa', NEW.status, 'dias_parado', v_dias));
    END IF;
  END IF;
  -- Só o aviso do 25 (a data AAAA-MM-DD); o 24 grava 'painel <data>' quando a clínica pede para pagar o teste pelo
  -- painel, que não é o teste acabando.
  IF btrim(NEW.trial_aviso) ~ '^\d{4}-\d{2}-\d{2}$' AND btrim(COALESCE(OLD.trial_aviso, '')) = '' THEN
    PERFORM rx_maria_evento_cliente('teste.acabando', NEW.cliente_id, NEW.trial_fim,
      jsonb_build_object('termina_em', NULLIF(NEW.trial_fim, ''), 'plano', NULLIF(NEW.plano, '')));
  END IF;
  IF btrim(NEW.data_golive) <> '' AND btrim(COALESCE(OLD.data_golive, '')) = '' THEN
    PERFORM rx_maria_evento_cliente('cliente.golive', NEW.cliente_id, NEW.data_golive,
      -- sql/248 (DEC-441): a data_golive é só o dia; o conectado_em leva a hora em que a assistente entrou no ar.
      jsonb_build_object('golive_em', NEW.data_golive, 'plano', NULLIF(NEW.plano, ''),
                         'conectado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00'));
  END IF;
  -- sql/248 (DEC-441): o primeiro pagamento (a mesma regra do marco "pago" do sql/155): o do Asaas ou o combinado fora dele.
  IF btrim(COALESCE(OLD.asaas_ultimo_pagamento, '')) = '' AND upper(btrim(COALESCE(OLD.pagamento_fora_asaas, ''))) <> 'SIM'
     AND (btrim(COALESCE(NEW.asaas_ultimo_pagamento, '')) <> '' OR upper(btrim(COALESCE(NEW.pagamento_fora_asaas, ''))) = 'SIM') THEN
    PERFORM rx_maria_evento_cliente('cliente.pagou', NEW.cliente_id, 'primeiro',
      jsonb_build_object('pago_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00', 'plano', NULLIF(NEW.plano, '')));
  END IF;
  RETURN NULL;
END $$;

-- ============================================================ 3) a fila que manda (cópia do sql/247; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_maria_saida_lote(p_limite integer DEFAULT 20)
RETURNS TABLE (evento_id uuid, tipo text, url text, chave text, corpo jsonb) LANGUAGE plpgsql AS $$
DECLARE v_url text; v_chave text; r record;
BEGIN
  -- sql/247 (DEC-440): 30 minutos depois da última mensagem (antes, 6 horas depois de começar), e só quem não tem conta.
  FOR r IN SELECT t.id FROM mini_teste t
            WHERE t.n_msgs BETWEEN 1 AND 4 AND t.atualizado_em < now() - interval '30 minutes' AND t.criado_em > now() - interval '12 hours'
              AND NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.tipo = 'mini_teste.concluido' AND s.ref_externa = t.id::text)
              AND NOT rx_maria_tem_conta(t.telefone)
  LOOP
    PERFORM rx_maria_evento('mini_teste.concluido', r.id::text);
  END LOOP;
  -- sql/135 (DEC-279): a clínica que parou de usar, uma vez por dia (só faz algo com o cliente.parou na maria_eventos).
  PERFORM rx_maria_parados();
  -- sql/246 (DEC-438): o que já tentou e perdeu a razão de ser não vai mais: o cadastro parado de quem concluiu e a queda
  -- do WhatsApp que já voltou.
  UPDATE maria_saida s SET estado = 'venceu', corpo = NULL, fim_em = now()
   WHERE s.estado = 'pendente' AND s.tentativas > 0
     AND ((s.tipo = 'ficha.iniciada' AND EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = s.ref_externa AND btrim(COALESCE(c.data_aceite, '')) <> ''))
       OR (s.tipo = 'whatsapp.caiu' AND EXISTS (SELECT 1 FROM maria_saida v WHERE v.tipo = 'whatsapp.voltou' AND v.ref_externa = s.ref_externa AND v.criado_em > s.criado_em)));
  -- sql/252 (DEC-450): a clínica parada, pela mesma regra que cria o aviso, em toda tentativa (também na primeira): quem já
  -- foi ao ar, saiu ou virou interna não recebe; a que segue parada em teste, aguardando dados ou paga não perde o aviso.
  UPDATE maria_saida s SET estado = 'venceu', corpo = NULL, fim_em = now()
   WHERE s.estado = 'pendente' AND s.tipo = 'onboarding.parado'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = s.ref_externa AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
                        AND rx_maria_parado_vale(c.status, c.data_golive, s.ocorrencia));
  -- sql/247 (DEC-440): quem criou a conta enquanto o aviso do mini teste esperava não recebe a pergunta do teste.
  UPDATE maria_saida s SET estado = 'venceu', corpo = NULL, fim_em = now()
   WHERE s.estado = 'pendente' AND s.tipo = 'mini_teste.concluido' AND rx_maria_tem_conta(s.corpo #>> '{pessoa,telefone}');
  DELETE FROM maria_saida s WHERE s.estado <> 'pendente' AND s.fim_em < now() - interval '30 days';
  SELECT valor INTO v_url FROM config_segredos WHERE nome = 'maria_url';
  SELECT valor INTO v_chave FROM config_segredos WHERE nome = 'maria_eventos_chave';
  IF COALESCE(btrim(v_url), '') !~ '^https://' OR length(COALESCE(v_chave, '')) < 32 THEN
    -- Desligado: o que passou de 7 dias desiste aqui, sem aviso (nada foi tentado). Com a chave, o vencido vai a uma
    -- última tentativa, e o rx_maria_saida_resultado decide a desistência, que o 44 avisa.
    UPDATE maria_saida s SET estado = 'desistiu', corpo = NULL, fim_em = now()
     WHERE s.estado = 'pendente' AND s.criado_em < now() - interval '7 days';
    RETURN;
  END IF;
  RETURN QUERY
  WITH escolhidos AS (
    SELECT s.evento_id FROM maria_saida s
     WHERE s.estado = 'pendente' AND s.proxima_em <= now()
     ORDER BY s.criado_em LIMIT GREATEST(1, LEAST(COALESCE(p_limite, 20), 100))
     FOR UPDATE SKIP LOCKED)
  UPDATE maria_saida s SET proxima_em = now() + interval '5 minutes'
    FROM escolhidos e WHERE s.evento_id = e.evento_id
  RETURNING s.evento_id, s.tipo, rtrim(btrim(v_url), '/') || '/webhook/api/v1/eventos', v_chave, s.corpo;
END $$;

-- ============================================================ 4) a indicação (cópia do sql/147; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_indicacao_bate(a cadastro, b cadastro) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH d AS (
    SELECT ARRAY(SELECT x FROM unnest(ARRAY[regexp_replace(COALESCE(a.cnpj, ''), '\D', '', 'g'), regexp_replace(COALESCE(a.representante_cpf, ''), '\D', '', 'g')]) x WHERE length(x) >= 11) AS doc_a,
           ARRAY(SELECT x FROM unnest(ARRAY[regexp_replace(COALESCE(b.cnpj, ''), '\D', '', 'g'), regexp_replace(COALESCE(b.representante_cpf, ''), '\D', '', 'g')]) x WHERE length(x) >= 11) AS doc_b,
           -- sql/252 (DEC-450): o DDD e os 8 últimos dígitos, com ou sem o 9 (antes, o número inteiro).
           ARRAY(SELECT x FROM unnest(ARRAY[rx_tel_chave(a.telefone), rx_tel_chave(a.numero_whatsapp), rx_tel_chave(a.dono_whatsapp)]) x WHERE x IS NOT NULL) AS tel_a,
           ARRAY(SELECT x FROM unnest(ARRAY[rx_tel_chave(b.telefone), rx_tel_chave(b.numero_whatsapp), rx_tel_chave(b.dono_whatsapp)]) x WHERE x IS NOT NULL) AS tel_b
  )
  SELECT jsonb_build_object(
    'documento', d.doc_a && d.doc_b,
    'whatsapp', d.tel_a && d.tel_b,
    'email', lower(btrim(COALESCE(a.email, ''))) <> '' AND lower(btrim(COALESCE(a.email, ''))) = lower(btrim(COALESCE(b.email, ''))),
    'asaas', btrim(COALESCE(a.asaas_cliente_id, '')) <> '' AND btrim(a.asaas_cliente_id) = btrim(COALESCE(b.asaas_cliente_id, '')))
  FROM d
$$;
COMMENT ON FUNCTION rx_indicacao_bate(cadastro, cadastro) IS 'Autoindicação (sql/147, Q-IND-1 e Q-IND-18): o que bate entre duas clínicas (documento, whatsapp, email, asaas), só verdadeiro ou falso; sem o IP. O WhatsApp, pelo DDD e pelos 8 últimos dígitos, com ou sem o 9 (sql/252, DEC-450).';
