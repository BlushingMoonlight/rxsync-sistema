SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/278 · O dia em que a clínica fechada volta a atender, na consulta de estado da Maria (DEC-489).
-- O que é:
--   1) rx_agenda_volta_em(cliente): o primeiro dia de atendimento, quando a clínica está fechada fora do comum (o recesso, as
--      férias, o feriado); nula quando atende hoje, quando é só o dia da semana em que ela nunca abre e quando não tem agenda;
--   2) rx_maria_estado (cópia do sql/260; os trechos marcados "sql/278"): a resposta ganha "agenda_volta_em", na clínica e no
--      lead que já tem conta. Todos os campos de antes ficam iguais.
-- Quem usa: o workflow 49 (a consulta da Maria), sem mudar nó.
-- Só soma: a Maria lê campo por campo e ignora o que não conhece; a resposta continua abaixo de 1 KB.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Muda ou apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) quando a agenda volta
CREATE OR REPLACE FUNCTION rx_agenda_volta_em(p_cliente text) RETURNS date LANGUAGE plpgsql STABLE AS $$
DECLARE v_hoje date := rx_central_hoje(); v_semana integer[]; v_fora boolean := false; v_dia date;
BEGIN
  IF rx_agenda_dia_atende(p_cliente, v_hoje) THEN RETURN NULL; END IF;
  v_semana := rx_maria_dias_da_semana(p_cliente);
  -- Do dia de hoje em diante, só os dias da semana em que ela costuma abrir. O primeiro que atende é a volta; se nenhum ficou
  -- fechado antes dele, hoje é só a folga de sempre.
  FOR i IN 0..60 LOOP
    v_dia := v_hoje + i;
    CONTINUE WHEN NOT (EXTRACT(DOW FROM v_dia)::integer = ANY (v_semana));
    IF rx_agenda_dia_atende(p_cliente, v_dia) THEN RETURN CASE WHEN v_fora THEN v_dia END; END IF;
    v_fora := true;
  END LOOP;
  -- Fechada por mais de 60 dias: o 60º, e quem perguntar nele recebe a data de novo.
  RETURN CASE WHEN v_fora THEN v_hoje + 60 END;
END $$;
COMMENT ON FUNCTION rx_agenda_volta_em(text) IS 'O primeiro dia de atendimento da clínica que hoje está fechada fora do comum (o bloqueio, as férias, o feriado), até 60 dias; nula quando atende hoje, na folga de toda semana e sem agenda (sql/278, DEC-489). Usa a rx_agenda_dia_atende e a rx_maria_dias_da_semana. Quem usa: a rx_maria_estado.';

-- ============================================================ 2) a consulta de estado (cópia do sql/260; os trechos marcados)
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
      'agenda_volta_em', to_char(rx_agenda_volta_em(v_ref), 'YYYY-MM-DD'),   -- sql/278 (DEC-489)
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
    'agenda_volta_em', CASE WHEN v_achou THEN to_char(rx_agenda_volta_em(l.cliente_id), 'YYYY-MM-DD') END,   -- sql/278 (DEC-489)
    'consultado_em', v_agora);
END $$;
COMMENT ON FUNCTION rx_maria_estado(text, text) IS 'O estado de uma clínica ou de um lead para a Maria (sql/225, DEC-410), só leitura e com a lista fixa de campos, com a relação e a etapa em código desde o sql/260 (DEC-463) e o dia em que a agenda volta desde o sql/278 (DEC-489); nula para quem ela não conhece (fora da maria_saida, bloqueado ou clínica que não conta nos totais). Sem paciente, contato, documento, conversa, chave nem valor. Quem usa: rx_maria_estado_pedido (o 49).';
REVOKE EXECUTE ON FUNCTION rx_maria_estado(text, text) FROM PUBLIC;
