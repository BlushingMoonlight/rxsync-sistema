SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/260 · Quem é cliente e em que etapa está, em código fixo, na consulta de estado da Maria (DEC-463).
-- O que é:
--   1) rx_clinica_ja_pagou(cadastro): teve ao menos uma mensalidade confirmada, no Asaas ou por Pix combinado fora dele;
--   2) rx_relacao(cadastro): a regra única de "cliente" e "lead": já pagou e o contrato não terminou; nula para a que não conta nos totais. A
--      Central usa a mesma;
--   3) rx_clinica_etapa_codigo(cadastro): a etapa em código fixo, sem acento, que não muda com o nome da tela;
--   4) rx_maria_estado (cópia do sql/256; os trechos marcados "sql/260"): a resposta ganha "relacao" (lead ou cliente) e
--      "etapa_codigo". Todos os campos e textos de antes ficam iguais.
-- Quem usa: o workflow 49 (a consulta da Maria), sem mudar nó; a Central, quando passar a contar clientes.
-- Só vale somar: a Maria lê campo por campo e ignora o que não conhece; a resposta continua abaixo de 1 KB.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Muda ou apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) já pagou?
-- A regra do "primeiro pagamento" que já valia no marco "pago" (sql/155) e no cliente.pagou (sql/248). A
-- asaas_ultimo_pagamento só é gravada pelo 30 quando o Asaas confirma a mensalidade (também a recebida em dinheiro): a taxa
-- de implantação e o pagamento com valor diferente não a preenchem. O Pix combinado vale desde que a Central o marca.
CREATE OR REPLACE FUNCTION rx_clinica_ja_pagou(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT btrim(COALESCE(c.asaas_ultimo_pagamento, '')) <> '' OR upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM';
$$;
COMMENT ON FUNCTION rx_clinica_ja_pagou(cadastro) IS 'A clínica já teve ao menos uma mensalidade confirmada, no Asaas ou por Pix combinado fora dele (sql/260, DEC-463); a taxa de implantação sozinha não conta. Quem usa: rx_relacao e rx_clinica_etapa_codigo.';

-- ============================================================ 2) é cliente?
-- Em atraso, suspensa, pausada, congelada e com a saída marcada continuam clientes. Deixa de ser quando o contrato termina:
-- cancelada, excluída, com os dados apagados ou com o cancelar_em de hoje ou antes (o 31 encerra nesse dia). Quem paga no
-- teste é cliente na hora, antes de o 25 trocar a modalidade.
CREATE OR REPLACE FUNCTION rx_relacao(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN NOT rx_clinica_nos_totais(c) THEN NULL
    WHEN rx_clinica_ja_pagou(c)
     AND btrim(COALESCE(c.status, '')) NOT IN ('Cancelado', 'Excluir agora', 'Dados apagados')
     AND COALESCE(rx_maria_data(c.cancelar_em) > rx_central_hoje(), true) THEN 'cliente'
    ELSE 'lead' END;
$$;
COMMENT ON FUNCTION rx_relacao(cadastro) IS 'Cliente ou lead, a regra única (sql/260, DEC-463): cliente já teve uma mensalidade confirmada (rx_clinica_ja_pagou) e o contrato não terminou; nula para a que não conta nos totais (rx_clinica_nos_totais: a interna e a de teste). Todo o resto é lead, também o teste grátis e quem escolheu o plano e não pagou. Quem usa: rx_maria_estado; a Central usa esta, nunca outra conta.';

-- ============================================================ 3) a etapa em código
CREATE OR REPLACE FUNCTION rx_clinica_etapa_codigo(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN rx_relacao(c) = 'cliente' THEN CASE
      WHEN rx_maria_data(c.cancelar_em) IS NOT NULL
        OR EXISTS (SELECT 1 FROM conta_exclusoes x WHERE x.cliente_id = c.cliente_id AND x.confirmado_em IS NOT NULL AND x.anulado_em IS NULL) THEN 'saindo'
      WHEN btrim(COALESCE(c.status, '')) = 'Congelado' THEN 'congelada'
      WHEN btrim(COALESCE(c.status, '')) = 'Suspenso' THEN 'suspensa'
      WHEN upper(btrim(COALESCE(c.ativo, ''))) <> 'SIM' AND (btrim(COALESCE(c.pausa_painel_em, '')) <> '' OR btrim(COALESCE(c.pausa_pedido_em, '')) <> '') THEN 'pausada'
      -- a mesma regra do campo "cobranca": quem paga por fora do Asaas nunca está em atraso (DEC-223)
      WHEN rx_maria_data(c.inadimplencia_aviso) IS NOT NULL AND upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) <> 'SIM' THEN 'atrasada'
      ELSE 'em_dia' END
    -- Daqui para baixo, lead. A que saiu, ou que marcou a saída sem nunca ter pago, é "perdido".
    WHEN btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Excluir agora', 'Dados apagados') OR rx_maria_data(c.cancelar_em) IS NOT NULL
      OR EXISTS (SELECT 1 FROM conta_exclusoes x WHERE x.cliente_id = c.cliente_id AND x.confirmado_em IS NOT NULL AND x.anulado_em IS NULL) THEN 'perdido'
    -- O teste encerrado segue 15 dias em "teste" (o prazo do 25 antes de apagar os dados); sem a data do fim, vale como encerrado.
    WHEN btrim(COALESCE(c.status, '')) = 'Teste encerrado' AND COALESCE(rx_maria_data(c.trial_fim) < rx_central_hoje() - 15, true) THEN 'perdido'
    -- Ainda não aceitou os Termos: não tem conta.
    WHEN btrim(COALESCE(c.status, '')) = 'Lead sem aceite' THEN CASE
      WHEN EXISTS (SELECT 1 FROM maria_lead_eventos e WHERE e.ref_externa = c.cliente_id AND e.situacao IN ('respondeu', 'pediu_link', 'virou_teste')) THEN 'conversa'
      ELSE 'chegou' END
    -- Escolheu o plano ou já tem cobrança, e nenhuma mensalidade confirmada.
    WHEN lower(btrim(COALESCE(c.modalidade, ''))) <> 'teste' OR btrim(COALESCE(c.trial_aviso, '')) ~ '^painel '
      OR btrim(COALESCE(c.asaas_assinatura_id, '')) <> '' OR btrim(COALESCE(c.asaas_link, '')) <> '' THEN 'fechando'
    ELSE 'teste' END;
$$;
COMMENT ON FUNCTION rx_clinica_etapa_codigo(cadastro) IS 'A etapa da clínica em código fixo (sql/260, DEC-463). Cliente: em_dia, atrasada, suspensa, pausada, congelada ou saindo. Lead: chegou, conversa, teste, fechando ou perdido. O código cruza a API e nunca muda com o nome da tela; valor novo entra antes no contrato (docs/api/rxsync-maria.v1.json). Quem usa: rx_maria_estado; a Central usa esta.';

-- ============================================================ 4) a consulta de estado (cópia do sql/256; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_maria_estado(p_tipo text, p_ref text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_ref text := btrim(COALESCE(p_ref, '')); c cadastro; l record; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
  v_etapa text; v_aviso date; v_susp date; v_cob text := 'em_dia'; v_dias int; v_canc date; v_ult date; w record; m record;
  c2 cadastro; v_achou boolean := false; v_conversa boolean;   -- sql/260
  v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00';
BEGIN
  IF v_ref = '' OR length(v_ref) > 100 OR p_tipo NOT IN ('clinica', 'lead') THEN RETURN NULL; END IF;
  -- Só quem a Maria já conhece (Q-API-4): o código passou pela maria_saida e a pessoa não pediu para parar.
  IF NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.ref_externa = v_ref)
     OR rx_maria_bloqueado(v_ref, rx_maria_ref_telefone(v_ref))
     OR EXISTS (SELECT 1 FROM maria_saida s WHERE s.ref_externa = v_ref AND rx_maria_bloqueado(NULL, s.corpo #>> '{pessoa,telefone}')) THEN
    RETURN NULL;
  END IF;

  IF p_tipo = 'clinica' THEN
    SELECT * INTO c FROM cadastro x WHERE x.cliente_id = v_ref ORDER BY x.row_number LIMIT 1;
    IF NOT FOUND OR NOT rx_clinica_nos_totais(c) THEN RETURN NULL; END IF;
    v_etapa := CASE
      WHEN btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN 'Dados apagados'
      WHEN btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Excluir agora') THEN 'Cancelada'
      WHEN btrim(COALESCE(c.status, '')) = 'Teste encerrado' THEN 'Teste encerrado'
      WHEN btrim(COALESCE(c.status, '')) = 'Suspenso' THEN 'Suspensa'
      WHEN btrim(COALESCE(c.status, '')) = 'Congelado' THEN 'Congelada'
      WHEN btrim(COALESCE(c.status, '')) IN ('Lead sem aceite', 'Aguardando dados', 'Aceite registrado') THEN 'Aguardando dados'
      WHEN rx_teste_em_curso(c) THEN 'Em teste'
      WHEN btrim(COALESCE(c.data_golive, '')) <> '' THEN 'No ar'
      ELSE 'Em implantação' END;
    IF v_etapa = 'Dados apagados' THEN
      RETURN jsonb_build_object('tipo', 'clinica', 'ref', v_ref, 'etapa', v_etapa,
        'relacao', 'lead', 'etapa_codigo', 'perdido',   -- sql/260
        'consultado_em', v_agora);
    END IF;
    -- A cobrança (Q-API-3): só o estado e os dias, nunca o valor nem o link. O atraso conta do aviso de atraso que o 31
    -- grava no 5º dia (Cláusula 11.7) e some quando a clínica paga; a suspensão por atraso, do 10º dia.
    v_aviso := rx_maria_data(c.inadimplencia_aviso);
    v_susp := CASE WHEN btrim(COALESCE(c.status, '')) = 'Suspenso' AND lower(btrim(COALESCE(c.suspensao_motivo, ''))) IN ('', 'inadimplencia')
                   THEN rx_maria_data(c.suspenso_em) END;
    -- sql/256 (DEC-455): quem paga por fora do Asaas nunca está em atraso para a Maria (o 31 já não avisa nem suspende, DEC-223).
    IF upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM' THEN v_aviso := NULL; v_susp := NULL; END IF;
    IF lower(btrim(COALESCE(c.modalidade, ''))) <> 'contratado' AND v_aviso IS NULL AND v_susp IS NULL THEN
      v_cob := 'sem_cobranca';
    ELSIF v_aviso IS NOT NULL THEN
      v_cob := 'atrasada'; v_dias := GREATEST(5, v_hoje - v_aviso + 5);
    ELSIF v_susp IS NOT NULL THEN
      v_cob := 'atrasada'; v_dias := GREATEST(10, v_hoje - v_susp + 10);
    END IF;
    -- O cancelamento: o agendado (cancelar_em) ou o confirmado pelo painel e não anulado.
    v_canc := COALESCE(rx_maria_data(c.cancelar_em),
                       (SELECT (max(x.confirmado_em) AT TIME ZONE 'America/Sao_Paulo')::date FROM conta_exclusoes x
                         WHERE x.cliente_id = v_ref AND x.confirmado_em IS NOT NULL AND x.anulado_em IS NULL));
    SELECT u.dia INTO v_ult FROM uso_mensagens u WHERE u.cliente_id = v_ref AND COALESCE(u.recebidas, 0) > 0 ORDER BY u.dia DESC LIMIT 1;
    SELECT x.estado, x.desde INTO w FROM central_whatsapp x WHERE x.cliente_id = v_ref;
    RETURN jsonb_build_object(
      'tipo', 'clinica', 'ref', v_ref, 'etapa', v_etapa,
      'plano', rx_central_plano(c),
      'teste_fim', CASE WHEN lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' THEN to_char(rx_maria_data(c.trial_fim), 'YYYY-MM-DD') END,
      'whatsapp_conectado', COALESCE(w.estado = 'open', false),
      'whatsapp_desde', CASE WHEN w.estado IS NOT NULL THEN to_char(w.desde AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD') END,
      'no_ar_desde', to_char(rx_maria_data(c.data_golive), 'YYYY-MM-DD'),
      'cobranca', v_cob,
      'cobranca_dias_atraso', v_dias,
      'cancelamento_pedido', v_canc IS NOT NULL,
      'cancelamento_em', to_char(v_canc, 'YYYY-MM-DD'),
      'ultima_mensagem_ha_dias', v_hoje - v_ult,
      -- sql/260 (DEC-463): os códigos fixos, ao lado da etapa por extenso, que não muda.
      'relacao', COALESCE(rx_relacao(c), 'lead'),
      'etapa_codigo', rx_clinica_etapa_codigo(c),
      'consultado_em', v_agora);
  END IF;

  -- O lead: a etapa do funil da Central (rx_leads_funil, DEC-407), o que a Maria registrou por último, se tem conta e se
  -- parou. As refs do funil levam o prefixo da fonte (p-, t-, c- ou h-).
  SELECT f.etapa, f.motivo, f.cliente_id, f.marca_id, f.refs INTO l FROM rx_leads_funil() f
   WHERE EXISTS (SELECT 1 FROM unnest(f.refs) r WHERE substr(r, 3) = v_ref) LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  SELECT e.situacao, e.ocorrido_em INTO m FROM maria_lead_eventos e WHERE e.ref_externa = v_ref ORDER BY e.ocorrido_em DESC LIMIT 1;
  -- sql/260 (DEC-463): com a conta, os códigos são os da clínica. Sem ela, "conversa" só quando a pessoa respondeu à Maria
  -- ou o Jean marcou a conversa: a etapa por extenso vira "conversa" também quando só a Maria escreveu (sql/182).
  IF l.cliente_id IS NOT NULL THEN
    SELECT * INTO c2 FROM cadastro x WHERE x.cliente_id = l.cliente_id ORDER BY x.row_number LIMIT 1;
    v_achou := FOUND;
  END IF;
  v_conversa := EXISTS (SELECT 1 FROM maria_lead_eventos e JOIN unnest(l.refs) r ON substr(r, 3) = e.ref_externa
                         WHERE e.situacao IN ('respondeu', 'pediu_link', 'virou_teste'))
             OR (l.etapa = 'conversa' AND EXISTS (SELECT 1 FROM leads_marcas k WHERE k.id = l.marca_id AND k.por IS DISTINCT FROM 'maria'));
  RETURN jsonb_build_object(
    'tipo', 'lead', 'ref', v_ref, 'etapa', l.etapa,
    'maria_ultimo', m.situacao,
    'maria_ultimo_em', to_char(m.ocorrido_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || CASE WHEN m.ocorrido_em IS NOT NULL THEN '-03:00' END,
    'tem_conta', l.cliente_id IS NOT NULL,
    'parou', COALESCE(l.motivo = 'parou', false),
    'relacao', CASE WHEN v_achou THEN COALESCE(rx_relacao(c2), 'lead') ELSE 'lead' END,
    'etapa_codigo', CASE WHEN v_achou THEN rx_clinica_etapa_codigo(c2)
                         WHEN l.etapa = 'encerrado' THEN 'perdido'
                         WHEN v_conversa THEN 'conversa'
                         ELSE 'chegou' END,
    'consultado_em', v_agora);
END $$;
COMMENT ON FUNCTION rx_maria_estado(text, text) IS 'O estado de uma clínica ou de um lead para a Maria (sql/225, DEC-410), só leitura e com a lista fixa de campos, com a relação e a etapa em código desde o sql/260 (DEC-463); nula para quem ela não conhece (fora da maria_saida, bloqueado ou clínica que não conta nos totais). Sem paciente, contato, documento, conversa, chave nem valor. Quem usa: rx_maria_estado_pedido (o 49).';
REVOKE EXECUTE ON FUNCTION rx_maria_estado(text, text) FROM PUBLIC;
