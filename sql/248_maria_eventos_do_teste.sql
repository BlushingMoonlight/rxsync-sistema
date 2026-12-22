SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/248 · Os avisos à Maria que faltavam para acompanhar o teste (DEC-441). Nasce desligado.
-- O que é:
--   1) o tipo novo cliente.pagou: o primeiro pagamento da clínica (pago_em, plano), uma vez;
--   2) o cliente.golive leva o conectado_em, com a hora (o golive_em é só o dia);
--   3) a clínica que só tem o WhatsApp da assistente (a conta nova: o da clínica é o único) não gerava aviso nenhum. Agora
--      o teste.acabando, o whatsapp.caiu, o whatsapp.voltou, o cliente.golive, o cliente.pagou e o cliente.cancelamento vão
--      sem telefone, nome, e-mail nem clínica, só com o código: a Maria sabe o que aconteceu e nunca recebe o número da assistente. O
--      onboarding.parado, que está ligado, o cliente.parou e a cobranca.atrasada não mudam.
-- NADA LIGA AQUI: a maria_eventos não ganha tipo nenhum; o cliente.pagou só pode entrar nela depois de a Maria conhecer o
-- tipo (antes, ela responde 400 e o aviso se perde).
-- Quem usa: os gatilhos do cadastro, da estado_workflows e da conta_exclusoes; o workflow 44 manda.
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: só a descrição da maria_eventos.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) o aviso da clínica (cópia do sql/135; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_maria_evento_cliente(p_tipo text, p_cliente text, p_ocorrencia text, p_dados jsonb)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_ligados text[]; v_id uuid := gen_random_uuid(); c record; v_tel text; v_termos text; v_termos_em timestamptz; v_corpo jsonb;
BEGIN
  SELECT string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',') INTO v_ligados FROM central_config WHERE chave = 'maria_eventos';
  IF v_ligados IS NULL OR NOT (p_tipo = ANY (v_ligados)) THEN RETURN NULL; END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente;
  IF NOT FOUND OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
  v_tel := rx_maria_telefone_dono(p_cliente);
  -- sql/248 (DEC-441): sem outro WhatsApp além do da assistente (a conta nova, em que o da clínica é o único), o aviso vai
  -- sem telefone, nome, e-mail nem clínica, só com o código, para a Maria saber e parar o que não cabe mais. Os outros tipos
  -- seguem sem ir.
  IF v_tel IS NULL AND (p_tipo NOT IN ('teste.acabando', 'whatsapp.caiu', 'whatsapp.voltou', 'cliente.golive', 'cliente.pagou', 'cliente.cancelamento')
                        OR rx_maria_bloqueado(p_cliente, c.telefone)) THEN RETURN NULL; END IF;
  -- A base: os Termos v11 ou mais novos (cláusula 5.2.1, mensagens da assistente ao responsável durante o contrato), aceitos
  -- na contratação, no painel ou pelo uso depois dos 30 dias; senão, a caixa do WhatsApp do cadastro (DEC-259).
  SELECT a.versao, a.aceito_em INTO v_termos, v_termos_em FROM aceites_documentos a
   WHERE a.cliente_id = p_cliente AND a.documento = 'termos' ORDER BY a.versao DESC, a.aceito_em DESC LIMIT 1;
  IF COALESCE(v_termos, '') < COALESCE(NULLIF(c.versao_termos, ''), '') THEN v_termos := c.versao_termos; v_termos_em := NULL; END IF;
  v_corpo := jsonb_build_object(
    'versao', 1, 'evento_id', v_id, 'tipo', p_tipo,
    'ocorrido_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00',
    'ref_externa', p_cliente,
    'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(c.representante_nome, '')), ''), 'telefone', v_tel,
                                 'email', NULLIF(lower(btrim(COALESCE(c.email, ''))), '')),
    'empresa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(NULLIF(c._nome_fantasia, ''), NULLIF(c.razao_social, ''), '')), '')),
    'origem', jsonb_build_object('canal', 'cliente', 'pagina', NULL, 'referrer', NULL, 'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
    'consentimento', CASE
      WHEN COALESCE(v_termos, '') >= '2026-12-v11' THEN jsonb_build_object('whatsapp', true, 'texto_versao', 'termos-' || v_termos,
             'marcado_em', to_char(COALESCE(v_termos_em, now()) AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00')
      ELSE jsonb_build_object('whatsapp', COALESCE(c.aceite_whatsapp, '') = 'SIM', 'texto_versao', '2026-12-v1',
             'marcado_em', CASE WHEN COALESCE(c.aceite_whatsapp, '') = 'SIM' AND COALESCE(c.aceite_whatsapp_em, '') <> ''
                                THEN replace(c.aceite_whatsapp_em, ' ', 'T') || '-03:00' END) END,
    'dados', COALESCE(p_dados, '{}'::jsonb));
  IF v_tel IS NULL THEN
    v_corpo := v_corpo || '{"pessoa": {"nome": null, "telefone": null, "email": null}, "empresa": {"nome": null}}'::jsonb;
  END IF;
  INSERT INTO maria_saida (evento_id, tipo, ref_externa, ocorrencia, corpo) VALUES (v_id, p_tipo, p_cliente, COALESCE(p_ocorrencia, ''), v_corpo)
  ON CONFLICT (tipo, ref_externa, ocorrencia) DO NOTHING;
  RETURN CASE WHEN FOUND THEN v_id END;
EXCEPTION WHEN OTHERS THEN
  -- O aviso à Maria nunca derruba o que o workflow grava: falhou, fica só o aviso no registro do Postgres.
  RAISE WARNING 'rx_maria_evento_cliente(%): %', p_tipo, SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_evento_cliente(text, text, text, jsonb) IS 'Grava na maria_saida o aviso de uma clínica cliente (o responsável pela conta, nunca a assistente nem paciente), se o tipo estiver na maria_eventos; um por tipo, clínica e ocorrência; sem outro WhatsApp além do da assistente, os tipos do teste vão só com o código, sem telefone, nome, e-mail nem clínica (sql/248); nunca dá erro (sql/135, DEC-279).';

-- ============================================================ 2) o cadastro (cópia do sql/191; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cliente() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_dias integer;
BEGIN
  -- O 25 grava o parado_aviso no teste parado (3 dias) e no contrato parado (15, 30 e a cada 30 dias); o "Adiar
  -- encerramento" também o regrava no "Aceite registrado", que não é implantação parada.
  IF btrim(NEW.parado_aviso) <> '' AND NEW.parado_aviso IS DISTINCT FROM OLD.parado_aviso
     AND NEW.status IN ('Em teste', 'Aguardando dados', 'Em implantação', 'Pago') AND btrim(NEW.data_golive) = '' THEN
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
DROP TRIGGER IF EXISTS rx_maria_cliente ON cadastro;
CREATE TRIGGER rx_maria_cliente AFTER UPDATE OF parado_aviso, trial_aviso, data_golive, asaas_ultimo_pagamento, pagamento_fora_asaas ON cadastro
  FOR EACH ROW EXECUTE FUNCTION rx_maria_gatilho_cliente();

-- ============================================================ 3) a descrição da lista (o valor não muda)
UPDATE central_config
   SET descricao = replace(descricao, 'cliente.golive, cliente.cancelamento', 'cliente.golive, cliente.pagou (sql/248, DEC-441: só depois de a Maria conhecer o tipo), cliente.cancelamento')
 WHERE chave = 'maria_eventos' AND descricao NOT LIKE '%cliente.pagou%';
