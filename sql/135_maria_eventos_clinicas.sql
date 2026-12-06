SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/135 · Os eventos das clínicas clientes para a Maria (DEC-279; o PR 17 do docs/planos/maria-funcionaria.md do
-- marialuisa-sistema, seção 8.4; ADR 0014 do saas-standards; os Termos v11, cláusula 5.2.1, e a Política v29, DEC-276).
-- O que é: os 8 tipos de aviso sobre uma clínica cliente, gravados na fila maria_saida (que o workflow 44 manda à Maria)
-- na mesma transação em que o próprio dado muda:
--   onboarding.parado     a implantação parada (o 25 grava cadastro.parado_aviso)       etapa, dias_parado
--   teste.acabando        o teste grátis acabando (o 25 grava cadastro.trial_aviso)     termina_em, plano
--   whatsapp.caiu         a conexão caiu (a vigia do 23, estado_workflows 23_conexao)   caiu_em
--   whatsapp.voltou       a conexão voltou (idem)                                       voltou_em
--   cliente.golive        o começo da operação (o 23 grava cadastro.data_golive)        golive_em, plano
--   cliente.cancelamento  o cancelamento confirmado pelo painel (conta_exclusoes)       motivo_escolhido (vazio: o
--                         painel ainda não pergunta o motivo)
--   cliente.parou         dias sem mensagens (uso_mensagens), uma vez por dia pelo 44   dias_sem_uso
--   cobranca.atrasada     a mensalidade em atraso (o 31, no aviso de atraso)            dias, link_pagamento
-- A pessoa é sempre o responsável pela conta (o WhatsApp do dono, senão o telefone do cadastro), nunca o número da
-- assistente nem um paciente; a clínica interna (de teste) nunca gera aviso; quem saiu da Maria (sql/134) também não.
-- Um aviso por ocorrência: a coluna nova maria_saida.ocorrencia (a data ou o começo da queda) entra no índice único.
-- NASCE DESLIGADO: nenhum dos 8 tipos entra na chave maria_eventos aqui; cada um liga por SQL num PR, quando o touch
-- point dele estiver pronto do lado da Maria. Pode rodar de novo: sim.
-- =====================================================================================================================

-- ============================================================ 1) uma linha por ocorrência
ALTER TABLE maria_saida ADD COLUMN IF NOT EXISTS ocorrencia text NOT NULL DEFAULT '';
COMMENT ON COLUMN maria_saida.ocorrencia IS 'O que distingue duas vezes do mesmo tipo para a mesma clínica (a data do aviso, o começo da queda do WhatsApp, o número do pedido de cancelamento); vazio nos tipos de lead, que são um por código (sql/135, DEC-279).';
CREATE UNIQUE INDEX IF NOT EXISTS maria_saida_tipo_ref_oc_ux ON maria_saida (tipo, ref_externa, ocorrencia);
DROP INDEX IF EXISTS maria_saida_tipo_ref_ux;

UPDATE central_config
   SET descricao = 'Os tipos de aviso à Maria que entram na fila, separados por vírgula: os do site (ficha.iniciada, ficha.concluida, mini_teste.concluido, formulario.enviado, chat.iniciado) e os das clínicas (onboarding.parado, teste.acabando, whatsapp.caiu, whatsapp.voltou, cliente.golive, cliente.cancelamento, cliente.parou, cobranca.atrasada). Vazio = nada entra na fila. Muda por SQL num PR, na ordem do plano da Maria (sql/122, DEC-260; sql/135, DEC-279)'
 WHERE chave = 'maria_eventos';

-- A rx_maria_evento do sql/125, só com o ON CONFLICT no índice novo.
CREATE OR REPLACE FUNCTION rx_maria_evento(p_tipo text, p_ref text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_ligados text[]; v_corpo jsonb; v_id uuid := gen_random_uuid(); c record; m record; d record; h record; v_agora text;
  v_texto_versao constant text := '2026-12-v1';
BEGIN
  SELECT string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',') INTO v_ligados FROM central_config WHERE chave = 'maria_eventos';
  -- DEC-261: o lead novo (o cadastro começado, o pedido de demonstração e o teste ao vivo) vai à Maria sempre que a URL e
  -- a chave dela estiverem na config_segredos, sem depender da maria_eventos; os outros tipos seguem a lista.
  IF p_tipo IN ('ficha.iniciada', 'formulario.enviado', 'mini_teste.concluido') THEN
    -- A mesma regra da rx_maria_saida_lote (sql/122): a URL em https e a chave com pelo menos 32 letras.
    IF NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_url' AND btrim(COALESCE(valor, '')) ~ '^https://')
       OR NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_eventos_chave' AND length(COALESCE(valor, '')) >= 32) THEN
      IF v_ligados IS NULL OR NOT (p_tipo = ANY (v_ligados)) THEN RETURN NULL; END IF;
    END IF;
  ELSIF v_ligados IS NULL OR NOT (p_tipo = ANY (v_ligados)) THEN
    RETURN NULL;
  END IF;
  v_agora := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00';
  IF p_tipo IN ('ficha.iniciada', 'ficha.concluida') THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = p_ref;
    IF NOT FOUND OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(c.representante_nome, '')), ''), 'telefone', NULLIF(rx_maria_telefone(c.telefone), ''),
                                   'email', NULLIF(lower(btrim(COALESCE(c.email, ''))), '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(NULLIF(c._nome_fantasia, ''), NULLIF(c.razao_social, ''), '')), '')),
      'origem', jsonb_build_object('canal', 'ficha', 'pagina', '/contratar.html', 'referrer', NULLIF(regexp_replace(btrim(COALESCE(c._origem, '')), '[?#].*$', ''), ''),
                                   'utm_source', NULLIF(c.utm_source, ''), 'utm_medium', NULLIF(c.utm_medium, ''), 'utm_campaign', NULLIF(c.utm_campaign, '')),
      'consentimento', jsonb_build_object('whatsapp', COALESCE(c.aceite_whatsapp, '') = 'SIM', 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN COALESCE(c.aceite_whatsapp, '') = 'SIM' AND COALESCE(c.aceite_whatsapp_em, '') <> ''
                                                             THEN replace(c.aceite_whatsapp_em, ' ', 'T') || '-03:00' END),
      'dados', CASE WHEN p_tipo = 'ficha.iniciada' THEN jsonb_build_object('plano', c.plano, 'ciclo', NULLIF(c._ciclo, ''))
                    ELSE jsonb_build_object('plano', c.plano, 'status', c.status) END);
  ELSIF p_tipo = 'mini_teste.concluido' THEN
    SELECT * INTO m FROM mini_teste WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULL, 'telefone', NULLIF(rx_maria_telefone(m.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(m.clinica), '')),
      'origem', jsonb_build_object('canal', 'mini_teste', 'pagina', NULLIF(left(COALESCE(m.origem, ''), 300), ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', m.aceite_whatsapp, 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN m.aceite_whatsapp THEN to_char(m.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      'dados', jsonb_build_object('especialidade', m.especialidade, 'profissionais', m.profissionais));
  ELSIF p_tipo = 'formulario.enviado' THEN
    SELECT * INTO d FROM pedidos_demonstracao WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(d.nome), ''), 'telefone', NULLIF(rx_maria_telefone(d.telefone), ''), 'email', NULLIF(d.email, '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(d.clinica), '')),
      'origem', jsonb_build_object('canal', 'demonstracao', 'pagina', NULLIF(d.origem, ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', d.aceite_whatsapp, 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN d.aceite_whatsapp THEN to_char(d.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      'dados', jsonb_build_object('formulario', 'demonstracao', 'assunto', NULLIF(d.plano_interesse, ''), 'cidade', NULL, 'uf', NULL,
                                  'mensagem', CASE WHEN COALESCE(d.sistema_atual, '') <> '' THEN 'Sistema de agenda ou de gestão: ' || d.sistema_atual END));
  ELSIF p_tipo = 'chat.iniciado' THEN
    -- sql/125 (DEC-266): o pedido do chat da Maria; segue a lista maria_eventos (nasce desligado).
    SELECT * INTO h FROM chat_pedidos WHERE codigo = p_ref;
    IF NOT FOUND OR NOT h.aceite_whatsapp THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(h.nome, '')), ''), 'telefone', NULLIF(rx_maria_telefone(h.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULL),
      'origem', jsonb_build_object('canal', 'chat', 'pagina', h.pagina, 'referrer', 'direto',
                                   'utm_source', h.utm_source, 'utm_medium', h.utm_medium, 'utm_campaign', h.utm_campaign),
      'consentimento', jsonb_build_object('whatsapp', true, 'texto_versao', v_texto_versao,
                                          'marcado_em', to_char(h.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00'),
      'dados', jsonb_build_object('duvida', h.duvida));
  ELSE
    RETURN NULL;
  END IF;
  v_corpo := jsonb_build_object('versao', 1, 'evento_id', v_id, 'tipo', p_tipo, 'ocorrido_em', v_agora, 'ref_externa', p_ref) || v_corpo;
  INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (v_id, p_tipo, p_ref, v_corpo)
  ON CONFLICT (tipo, ref_externa, ocorrencia) DO NOTHING;  -- sql/135: o índice único inclui a ocorrência ('' nos tipos de lead)
  RETURN CASE WHEN FOUND THEN v_id END;
EXCEPTION WHEN OTHERS THEN
  -- O aviso à Maria nunca derruba o cadastro, o teste nem o pedido: falhou, fica só o aviso no registro do Postgres.
  RAISE WARNING 'rx_maria_evento(%): %', p_tipo, SQLSTATE;
  RETURN NULL;
END $$;

-- ============================================================ 2) o envelope do aviso de uma clínica
-- O telefone do responsável: o WhatsApp do dono (o do assistente do dono, workflow 13), senão o telefone do cadastro;
-- nunca o número conectado à assistente.
CREATE OR REPLACE FUNCTION rx_maria_telefone_dono(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT t FROM cadastro c,
         LATERAL (VALUES (1, rx_maria_telefone(c.dono_whatsapp)), (2, rx_maria_telefone(c.telefone))) x(ordem, t)
   WHERE c.cliente_id = p_cliente AND length(t) >= 12 AND t <> rx_maria_telefone(c.numero_whatsapp)
   ORDER BY ordem LIMIT 1
$$;
COMMENT ON FUNCTION rx_maria_telefone_dono(text) IS 'O WhatsApp do responsável pela conta para os avisos à Maria (o dono_whatsapp, senão o telefone), com o 55; nulo se for o número da assistente (sql/135, DEC-279).';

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
  IF v_tel IS NULL THEN RETURN NULL; END IF;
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
  INSERT INTO maria_saida (evento_id, tipo, ref_externa, ocorrencia, corpo) VALUES (v_id, p_tipo, p_cliente, COALESCE(p_ocorrencia, ''), v_corpo)
  ON CONFLICT (tipo, ref_externa, ocorrencia) DO NOTHING;
  RETURN CASE WHEN FOUND THEN v_id END;
EXCEPTION WHEN OTHERS THEN
  -- O aviso à Maria nunca derruba o que o workflow grava: falhou, fica só o aviso no registro do Postgres.
  RAISE WARNING 'rx_maria_evento_cliente(%): %', p_tipo, SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_evento_cliente(text, text, text, jsonb) IS 'Grava na maria_saida o aviso de uma clínica cliente (o responsável pela conta, nunca a assistente nem paciente), se o tipo estiver na maria_eventos; um por tipo, clínica e ocorrência; nunca dá erro (sql/135, DEC-279).';

-- A data do cadastro (texto AAAA-MM-DD, AAAA-MM-DD HH:MI ou o antigo DD/MM/AAAA) como date; nula se vazia ou inválida.
CREATE OR REPLACE FUNCTION rx_maria_data(p text) RETURNS date LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  IF btrim(COALESCE(p, '')) ~ '^\d{2}/\d{2}/\d{4}' THEN RETURN to_date(left(btrim(p), 10), 'DD/MM/YYYY'); END IF;
  IF btrim(COALESCE(p, '')) !~ '^\d{4}-\d{2}-\d{2}' THEN RETURN NULL; END IF;
  RETURN left(btrim(p), 10)::date;
EXCEPTION WHEN OTHERS THEN RETURN NULL;
END $$;

-- ============================================================ 3) o cadastro: parada, fim do teste e começo da operação
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cliente() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  -- O 25 grava o parado_aviso no teste parado (3 dias) e no contrato parado (15, 30 e a cada 30 dias); o "Adiar
  -- encerramento" também o regrava no "Aceite registrado", que não é implantação parada.
  IF btrim(NEW.parado_aviso) <> '' AND NEW.parado_aviso IS DISTINCT FROM OLD.parado_aviso
     AND NEW.status IN ('Em teste', 'Aguardando dados', 'Em implantação', 'Pago') AND btrim(NEW.data_golive) = '' THEN
    PERFORM rx_maria_evento_cliente('onboarding.parado', NEW.cliente_id, NEW.parado_aviso,
      jsonb_build_object('etapa', NEW.status, 'dias_parado', (rx_maria_data(NEW.parado_aviso) - rx_maria_data(NEW.data_aceite))));
  END IF;
  -- Só o aviso do 25 (a data AAAA-MM-DD); o 24 grava 'painel <data>' quando a clínica pede para pagar o teste pelo
  -- painel, que não é o teste acabando.
  IF btrim(NEW.trial_aviso) ~ '^\d{4}-\d{2}-\d{2}$' AND btrim(COALESCE(OLD.trial_aviso, '')) = '' THEN
    PERFORM rx_maria_evento_cliente('teste.acabando', NEW.cliente_id, NEW.trial_fim,
      jsonb_build_object('termina_em', NULLIF(NEW.trial_fim, ''), 'plano', NULLIF(NEW.plano, '')));
  END IF;
  IF btrim(NEW.data_golive) <> '' AND btrim(COALESCE(OLD.data_golive, '')) = '' THEN
    PERFORM rx_maria_evento_cliente('cliente.golive', NEW.cliente_id, NEW.data_golive,
      jsonb_build_object('golive_em', NEW.data_golive, 'plano', NULLIF(NEW.plano, '')));
  END IF;
  RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS rx_maria_cliente ON cadastro;
CREATE TRIGGER rx_maria_cliente AFTER UPDATE OF parado_aviso, trial_aviso, data_golive ON cadastro
  FOR EACH ROW EXECUTE FUNCTION rx_maria_gatilho_cliente();

-- ============================================================ 4) a conexão do WhatsApp (a vigia do 23)
-- O 23 grava em estado_workflows ('23_conexao', cliente_id) o estado de cada clínica vigiada: "avisado" vira true quando
-- a queda é avisada (10 minutos fora, ou o aparelho desfeito na hora) e volta a false quando reconecta.
CREATE OR REPLACE FUNCTION rx_maria_gatilho_conexao() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_antes boolean := false; v_agora boolean; v_clinica_antes boolean := false; v_clinica boolean;
BEGIN
  IF NEW.workflow <> '23_conexao' THEN RETURN NULL; END IF;
  IF TG_OP = 'UPDATE' THEN
    v_antes := COALESCE((OLD.valor->>'avisado')::boolean, false);
    v_clinica_antes := COALESCE((OLD.valor->>'clinica')::boolean, false);
  END IF;
  v_agora := COALESCE((NEW.valor->>'avisado')::boolean, false);
  v_clinica := COALESCE((NEW.valor->>'clinica')::boolean, false);
  IF v_agora AND v_clinica AND NOT (v_antes AND v_clinica_antes) THEN
    -- Só a queda real do WhatsApp da clínica (close ou connecting), nunca a do nosso lado (DEC-223). A marca "clinica"
    -- pode chegar numa checagem depois do "avisado" (a queda confirmada antes como geral): vale a primeira vez que os
    -- dois estão ligados.
    PERFORM rx_maria_evento_cliente('whatsapp.caiu', NEW.chave, COALESCE(NEW.valor->>'inicio', ''),
      jsonb_build_object('caiu_em', NEW.valor->>'inicio'));
  ELSIF v_antes AND NOT v_agora AND EXISTS (SELECT 1 FROM maria_saida s WHERE s.tipo = 'whatsapp.caiu' AND s.ref_externa = NEW.chave AND s.ocorrencia = COALESCE(OLD.valor->>'inicio', '')) THEN
    -- A volta só vai a quem recebeu a queda.
    PERFORM rx_maria_evento_cliente('whatsapp.voltou', NEW.chave, COALESCE(OLD.valor->>'inicio', ''),
      jsonb_build_object('voltou_em', COALESCE(NEW.valor->>'aberto_em', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))));
  END IF;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_maria_gatilho_conexao: %', SQLSTATE;
  RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS rx_maria_conexao ON estado_workflows;
CREATE TRIGGER rx_maria_conexao AFTER INSERT OR UPDATE OF valor ON estado_workflows
  FOR EACH ROW WHEN (NEW.workflow = '23_conexao') EXECUTE FUNCTION rx_maria_gatilho_conexao();

-- ============================================================ 5) o cancelamento confirmado pelo painel
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cancelamento() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.confirmado_em IS NOT NULL AND OLD.confirmado_em IS NULL AND NEW.caso <> 'interna' THEN
    -- O painel ainda não pergunta o motivo (pedir é mudança de tela, que passa antes pelo fluxo): vai vazio.
    PERFORM rx_maria_evento_cliente('cliente.cancelamento', NEW.cliente_id, NEW.id::text,
      jsonb_build_object('motivo_escolhido', NULL));
  END IF;
  RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS rx_maria_cancelamento ON conta_exclusoes;
CREATE TRIGGER rx_maria_cancelamento AFTER UPDATE OF confirmado_em ON conta_exclusoes
  FOR EACH ROW EXECUTE FUNCTION rx_maria_gatilho_cancelamento();

-- ============================================================ 6) a mensalidade em atraso (o 31)
-- O 31 chama no "Gravar aviso de atraso", com os dias de atraso e o link de pagamento oficial da cobrança mais antiga
-- (o invoiceUrl do Asaas); um por clínica e dia do aviso.
CREATE OR REPLACE FUNCTION rx_maria_cobranca_atrasada(p_cliente text, p_dias integer, p_link text) RETURNS uuid LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(p_link, '') !~ '^https://([a-z0-9-]+\.)*asaas\.com/' THEN p_link := NULL; END IF;
  RETURN rx_maria_evento_cliente('cobranca.atrasada', p_cliente, to_char(rx_central_hoje(), 'YYYY-MM-DD'),
    jsonb_build_object('dias', p_dias, 'link_pagamento', p_link));
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_maria_cobranca_atrasada: %', SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_cobranca_atrasada(text, integer, text) IS 'O cobranca.atrasada que o 31 grava no aviso de atraso, com os dias e o link oficial do Asaas (outro endereço vai nulo) (sql/135, DEC-279).';

-- ============================================================ 7) a clínica que parou de usar
-- Uma vez por dia (pela rx_maria_saida_lote, que o 44 roda de minuto em minuto): a clínica no ar há mais de 7 dias, sem
-- nenhuma mensagem há 7 a 30 dias, recebe um aviso por "parada" (a ocorrência é o último dia com mensagem).
CREATE OR REPLACE FUNCTION rx_maria_parados() RETURNS integer LANGUAGE plpgsql AS $$
DECLARE r record; n integer := 0; v_hoje text := to_char(rx_central_hoje(), 'YYYY-MM-DD');
BEGIN
  IF NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'maria_eventos' AND 'cliente.parou' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ','))) THEN
    RETURN 0;
  END IF;
  IF EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '44_parados' AND chave = 'dia' AND valor->>'dia' = v_hoje) THEN RETURN 0; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('44_parados', 'dia', jsonb_build_object('dia', v_hoje))
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
  FOR r IN
    SELECT c.cliente_id, u.ultimo
      FROM cadastro c
      LEFT JOIN LATERAL (SELECT max(m.dia) AS ultimo FROM uso_mensagens m WHERE m.cliente_id = c.cliente_id AND m.recebidas + m.enviadas > 0) u ON true
     WHERE c.ativo = 'SIM' AND c.status = 'Ativo' AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
       AND rx_maria_data(c.data_golive) <= rx_central_hoje() - 7
       AND COALESCE(u.ultimo, rx_maria_data(c.data_golive)) BETWEEN rx_central_hoje() - 30 AND rx_central_hoje() - 7
  LOOP
    IF rx_maria_evento_cliente('cliente.parou', r.cliente_id, COALESCE(r.ultimo::text, 'sem-uso'),
         jsonb_build_object('dias_sem_uso', rx_central_hoje() - COALESCE(r.ultimo, rx_maria_data((SELECT data_golive FROM cadastro WHERE cliente_id = r.cliente_id))))) IS NOT NULL THEN
      n := n + 1;
    END IF;
  END LOOP;
  RETURN n;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_maria_parados: %', SQLSTATE;
  RETURN 0;
END $$;
COMMENT ON FUNCTION rx_maria_parados() IS 'O cliente.parou, uma vez por dia (estado_workflows 44_parados): a clínica no ar sem mensagens há 7 a 30 dias (sql/135, DEC-279).';

-- A rx_maria_saida_lote do sql/122, com a rx_maria_parados no começo.
CREATE OR REPLACE FUNCTION rx_maria_saida_lote(p_limite integer DEFAULT 20)
RETURNS TABLE (evento_id uuid, tipo text, url text, chave text, corpo jsonb) LANGUAGE plpgsql AS $$
DECLARE v_url text; v_chave text; r record;
BEGIN
  FOR r IN SELECT t.id FROM mini_teste t
            WHERE t.n_msgs BETWEEN 1 AND 4 AND t.criado_em < now() - interval '6 hours' AND t.criado_em > now() - interval '12 hours'
              AND NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.tipo = 'mini_teste.concluido' AND s.ref_externa = t.id::text)
  LOOP
    PERFORM rx_maria_evento('mini_teste.concluido', r.id::text);
  END LOOP;
  -- sql/135 (DEC-279): a clínica que parou de usar, uma vez por dia (só faz algo com o cliente.parou na maria_eventos).
  PERFORM rx_maria_parados();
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
