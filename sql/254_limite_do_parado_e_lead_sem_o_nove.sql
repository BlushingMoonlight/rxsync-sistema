SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/254 · O limite de 3 avisos da clínica parada vale depois da entrega, e o mesmo celular sem o 9 é um lead só (DEC-452).
-- O que é:
--   1) maria_saida.dias_parado: há quantos dias a clínica estava parada no aviso. O limite da DEC-348 (3 avisos a partir de 15
--      dias parada) contava pelo corpo do aviso, que é apagado na entrega: o entregue não contava, e o limite nunca chegava;
--   2) a linha entregue que conta no limite não sai mais com 30 dias (sem dado pessoal); sai com os dados da clínica;
--   3) rx_lead_chave: o celular sem o 9 tem a mesma chave do com o 9 (como a rx_maria_telefone_formas do sql/250). Só leitura:
--      o lead é calculado na hora, e as marcas do Jean são achadas pelas fontes, não pela chave.
-- NADA LIGA AQUI: a maria_eventos não muda.
-- Quem usa: o gatilho do cadastro, o workflow 44 (o lote) e os Leads da Central (o 04).
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: preenche a coluna nova nos avisos que já existem.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) os dias parada, também nos avisos já entregues
ALTER TABLE maria_saida ADD COLUMN IF NOT EXISTS dias_parado integer;
COMMENT ON COLUMN maria_saida.dias_parado IS 'No onboarding.parado do parado_aviso, há quantos dias a clínica estava parada no aviso; nulo no resto. Fica depois da entrega, para o limite de 3 avisos a partir de 15 dias (sql/254, DEC-452).';
-- O corpo, se ainda existe; senão, a data do aviso (a ocorrencia) menos a do aceite. O do "conectar" não tem data: fica nulo.
UPDATE maria_saida s
   SET dias_parado = COALESCE((s.corpo #>> '{dados,dias_parado}')::integer, rx_maria_data(s.ocorrencia) - rx_maria_data(c.data_aceite))
  FROM cadastro c
 WHERE c.cliente_id = s.ref_externa AND s.tipo = 'onboarding.parado' AND s.ocorrencia <> 'conectar' AND s.dias_parado IS NULL;

-- ============================================================ 2) o gatilho que cria (cópia do sql/252; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cliente() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_dias integer; v_evento uuid;
BEGIN
  -- O 25 grava o parado_aviso no teste parado (3 dias) e no contrato parado (15, 30 e a cada 30 dias); o "Adiar
  -- encerramento" também o regrava no "Aceite registrado", que não é implantação parada.
  IF btrim(NEW.parado_aviso) <> '' AND NEW.parado_aviso IS DISTINCT FROM OLD.parado_aviso
     -- sql/252 (DEC-450): a regra mora na rx_maria_parado_vale, a mesma que a fila confere antes de mandar.
     AND rx_maria_parado_vale(NEW.status, NEW.data_golive, NEW.parado_aviso) THEN
    v_dias := rx_maria_data(NEW.parado_aviso) - rx_maria_data(NEW.data_aceite);
    -- DEC-348: o pago parado (15 dias ou mais) vai à Maria no máximo 3 vezes por clínica; depois, só o Jean.
    -- sql/254 (DEC-452): conta pela coluna dias_parado, que fica depois da entrega (o corpo sai): o que ela recebeu e o que
    -- ainda espera. O recusado, o vencido e o que desistiu não chegaram à clínica e não contam.
    IF COALESCE(v_dias, 0) < 15
       OR (SELECT count(*) FROM maria_saida s
            WHERE s.tipo = 'onboarding.parado' AND s.ref_externa = NEW.cliente_id
              AND s.estado IN ('pendente', 'entregue') AND s.dias_parado >= 15) < 3 THEN
      v_evento := rx_maria_evento_cliente('onboarding.parado', NEW.cliente_id, NEW.parado_aviso,
        jsonb_build_object('etapa', NEW.status, 'dias_parado', v_dias));
      UPDATE maria_saida SET dias_parado = v_dias WHERE evento_id = v_evento;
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

-- ============================================================ 3) a fila que manda (cópia do sql/252; o trecho marcado)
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
  -- sql/254 (DEC-452): a linha entregue que conta no limite de 3 da clínica parada fica (sem o corpo: só o código da clínica,
  -- a data e os dias) enquanto a clínica existir; sem ela, o limite recomeçava depois de 30 dias.
  DELETE FROM maria_saida s WHERE s.estado <> 'pendente' AND s.fim_em < now() - interval '30 days'
     AND NOT (s.tipo = 'onboarding.parado' AND s.estado = 'entregue' AND COALESCE(s.dias_parado, 0) >= 15
              AND EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = s.ref_externa AND btrim(COALESCE(c.status, '')) <> 'Dados apagados'));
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

-- ============================================================ 4) a chave da pessoa nos leads (cópia do sql/124, com o 9)
CREATE OR REPLACE FUNCTION rx_lead_chave(p_tel text, p_email text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  -- Sem FROM, para o Postgres poder embutir a função na consulta (é chamada uma vez por fonte e por cliente).
  -- sql/254 (DEC-452): o celular sem o 9 (o número começa por 6 a 9) ganha o 9; o fixo fica como está.
  SELECT CASE WHEN rx_maria_telefone(p_tel) ~ '^55\d{2}[6-9]\d{7}$' THEN 't' || left(rx_maria_telefone(p_tel), 4) || '9' || right(rx_maria_telefone(p_tel), 8)
              WHEN length(rx_maria_telefone(p_tel)) BETWEEN 12 AND 13 THEN 't' || rx_maria_telefone(p_tel)
              WHEN lower(btrim(COALESCE(p_email, ''))) ~ '^[^@\s]+@[^@\s]+$' THEN 'e' || lower(btrim(COALESCE(p_email, ''))) END
$$;
COMMENT ON FUNCTION rx_lead_chave(text, text) IS 'A chave da pessoa nos leads (sql/124): t + o telefone com o 55 (o celular, sempre com o 9, sql/254, DEC-452), ou e + o e-mail; nulo sem os dois.';

-- O link pelo WhatsApp (w-) pela mesma chave (cópia do sql/125).
CREATE OR REPLACE FUNCTION rx_lead_resolver(p text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN p ~ '^[0-9a-f]{32}$' THEN p
    WHEN p ~ '^w-\d{10,13}$' THEN (SELECT f.lead FROM rx_leads_fontes() f WHERE rx_lead_chave(f.telefone, NULL) = rx_lead_chave(substr(p, 3), NULL)
                                    ORDER BY f.criado_em DESC LIMIT 1)
    WHEN p ~ '^[ptch]-.{1,64}$' THEN (SELECT f.lead FROM rx_leads_fontes() f
                                      WHERE f.fonte = CASE left(p, 1) WHEN 'p' THEN 'pedido' WHEN 't' THEN 'teste' WHEN 'h' THEN 'chat' ELSE 'cadastro' END
                                        AND f.ref = substr(p, 3) LIMIT 1)
  END
$$;
COMMENT ON FUNCTION rx_lead_resolver(text) IS 'O lead a partir do que a página manda: o md5, o WhatsApp (w-, com ou sem o 9 desde o sql/254) ou a fonte (p-, t-, c- ou h- e o código) (sql/124 e sql/125).';

-- A coluna nova na leitura do orquestrador (DEC-355).
SELECT rx_leitura_liberar();
