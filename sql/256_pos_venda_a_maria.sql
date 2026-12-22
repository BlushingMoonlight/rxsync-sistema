SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/256 · Os avisos do pós-venda à Maria: a mensalidade em atraso, o cancelamento e a clínica que parou de usar (DEC-455).
-- O que é:
--   1) o cobranca.atrasada leva também o vencimento da cobrança; é um por cobrança (antes, um por dia); sem o link do Asaas,
--      sem o vencimento ou com o pagamento por fora do Asaas, ele não existe; e o que foi pago na espera não vai (a taxa de
--      implantação vem do 31 sem o link);
--   2) o cliente.cancelamento diz se a clínica estava no teste grátis (em_teste): a Maria para o que mandaria a ela e não pergunta nada;
--   3) o cliente.parou sai aos 14 dias sem mensagens (antes, 7), sem contar o feriado e as férias marcadas na agenda, e só de
--      quem chega aos 14 dias depois deste SQL;
--   4) a consulta de estado da Maria: quem paga por fora do Asaas está sempre em dia;
--   5) os 3 tipos entram na maria_eventos.
-- Só vale para o que acontecer daqui em diante: nada é mandado por atraso, cancelamento ou parada de antes.
-- NENHUMA MENSAGEM SAI POR AQUI: na Maria, o rxsync.cobranca e o rxsync.retencao estão desligados; ela só guarda o id do aviso e o
--   tipo. O sql/302 dela (DEC-555) tem de estar no ar antes deste.
-- Quem usa: o 31 (o "Gravar aviso de atraso"), o gatilho da conta_exclusoes, o 44 (o lote) e o 49 (a consulta).
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: a chave maria_eventos e a linha 44_parados/desde da
--   estado_workflows.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) a mensalidade em atraso
CREATE OR REPLACE FUNCTION rx_maria_cobranca_atrasada(p_cliente text, p_dias integer, p_link text) RETURNS uuid LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(p_link, '') !~ '^https://([a-z0-9-]+\.)*asaas\.com/[A-Za-z0-9/_.-]+$' OR COALESCE(p_dias, 0) < 1
     OR EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = p_cliente AND upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM') THEN
    RETURN NULL;
  END IF;
  -- O vencimento: o 31 conta os dias de atraso a partir dele, no mesmo dia de Brasília. A ocorrência é a cobrança (o código
  -- dela, no fim do link): a mesma cobrança nunca gera dois avisos.
  RETURN rx_maria_evento_cliente('cobranca.atrasada', p_cliente, 'cobranca:' || right(regexp_replace(p_link, '^.*/', ''), 80),
    jsonb_build_object('dias', p_dias, 'vencimento', to_char(rx_central_hoje() - p_dias, 'YYYY-MM-DD'), 'link_pagamento', p_link));
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_maria_cobranca_atrasada: %', SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_cobranca_atrasada(text, integer, text) IS 'O cobranca.atrasada que o 31 grava no aviso de atraso, com os dias, o vencimento e o link do Asaas; um por cobrança; sem link do Asaas ou com o pagamento por fora dele, nada (sql/135, DEC-279; sql/256, DEC-455).';

-- ============================================================ 2) o cancelamento, com a marca do teste grátis
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cancelamento() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.confirmado_em IS NOT NULL AND OLD.confirmado_em IS NULL AND NEW.caso <> 'interna' THEN
    -- O painel ainda não pergunta o motivo (pedir é mudança de tela, que passa antes pelo fluxo): vai vazio.
    PERFORM rx_maria_evento_cliente('cliente.cancelamento', NEW.cliente_id, NEW.id::text,
      jsonb_build_object('motivo_escolhido', NULL, 'em_teste', NEW.caso = 'teste'));
  END IF;
  RETURN NULL;
END $$;

-- ============================================================ 3) a clínica que parou de usar
CREATE OR REPLACE FUNCTION rx_maria_dias_da_semana(p_cliente text) RETURNS integer[] LANGUAGE sql STABLE AS $$
  -- Os que têm ao menos um dia aberto nas 9 semanas antes ou depois; o dia fora da grade nem é procurado.
  SELECT COALESCE(array_agg(d.n), '{}') FROM generate_series(0, 6) d(n)
   WHERE (EXISTS (SELECT 1 FROM grade_horarios g WHERE g.cliente_id = p_cliente AND g.dia_semana = d.n)
       OR EXISTS (SELECT 1 FROM grade_medicos g WHERE g.cliente_id = p_cliente AND g.dia_semana = d.n))
     AND EXISTS (SELECT 1 FROM generate_series(-9, 9) s(k)
                  WHERE rx_agenda_dia_atende(p_cliente, rx_central_hoje() - EXTRACT(DOW FROM rx_central_hoje())::integer + d.n + s.k * 7))
$$;
COMMENT ON FUNCTION rx_maria_dias_da_semana(text) IS 'Os dias da semana em que a clínica atende (0 = domingo), pela agenda das 9 semanas antes e depois de hoje (sql/256, DEC-455). Quem usa: a rx_maria_parados, uma vez por clínica.';

CREATE OR REPLACE FUNCTION rx_maria_dias_sem_uso(p_cliente text, p_ultimo date, p_ate date, p_semana integer[]) RETURNS integer LANGUAGE sql STABLE AS $$
  -- O dia fechado fora do comum (o feriado, as férias marcadas na agenda) não conta. O dia da semana em que a clínica nunca abre
  -- conta, e quem não tem agenda também. A agenda do dia (lenta) só é conferida quando há feriado ou bloqueio perto dele: sem
  -- os dois, o dia da semana aberto está aberto.
  SELECT count(*)::integer
    FROM (SELECT p_ultimo + g.i AS dia FROM generate_series(1, p_ate - p_ultimo) g(i)) x
   WHERE CASE WHEN NOT (EXTRACT(DOW FROM x.dia)::integer = ANY (p_semana)) THEN true
              WHEN feriado_nome(p_cliente, x.dia) IS NULL
                   AND NOT EXISTS (SELECT 1 FROM agendamentos a WHERE a.cliente_id = p_cliente AND a.status = 'confirmado' AND COALESCE(a.servico, '') = 'BLOQUEIO'
                                      AND a.inicio < x.dia + 2 AND a.fim > x.dia - 1) THEN true
              ELSE rx_agenda_dia_atende(p_cliente, x.dia) END
$$;
COMMENT ON FUNCTION rx_maria_dias_sem_uso(text, date, date, integer[]) IS 'Quantos dias a clínica passou sem mensagens entre as duas datas, sem contar o feriado e as férias marcadas na agenda; recebe os dias da semana em que ela atende (rx_maria_dias_da_semana) (sql/256, DEC-455). Quem usa: a rx_maria_parados.';

-- De quando vale: quem já estava parada há 14 dias neste dia não gera aviso.
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('44_parados', 'desde', jsonb_build_object('dia', to_char(rx_central_hoje(), 'YYYY-MM-DD')))
ON CONFLICT (workflow, chave) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_maria_parados() RETURNS integer LANGUAGE plpgsql AS $$
DECLARE r record; n integer := 0; v_hoje text := to_char(rx_central_hoje(), 'YYYY-MM-DD'); v_desde date; v_dias integer; v_semana integer[]; v_inicio timestamptz := clock_timestamp();
BEGIN
  IF NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'maria_eventos' AND 'cliente.parou' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ','))) THEN
    RETURN 0;
  END IF;
  IF EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '44_parados' AND chave = 'dia' AND valor->>'dia' = v_hoje) THEN RETURN 0; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('44_parados', 'dia', jsonb_build_object('dia', v_hoje))
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
  -- Sem saber de quando vale, nada sai.
  SELECT rx_maria_data(valor->>'dia') INTO v_desde FROM estado_workflows WHERE workflow = '44_parados' AND chave = 'desde';
  IF v_desde IS NULL THEN RETURN 0; END IF;
  -- Só quem chegou aos 14 dias nos últimos 3 (a folga de uma rodada que falhou) e depois do "desde": quem já teve o aviso não o
  -- recebe de novo quando a linha da fila sai, 30 dias depois.
  v_desde := GREATEST(v_desde, rx_central_hoje() - 3);
  -- Num bloco à parte: o limite de tempo do banco que cair aqui desfaz só os avisos de hoje. A marca do dia fica (ela não roda de
  -- novo a cada minuto), o lote segue mandando a fila, e a rodada de amanhã ainda pega quem ficou.
  BEGIN
  FOR r IN
    SELECT x.* FROM (SELECT c.cliente_id, u.ultimo, COALESCE(u.ultimo, rx_maria_data(c.data_golive)) AS base
              FROM cadastro c
              LEFT JOIN LATERAL (SELECT max(m.dia) AS ultimo FROM uso_mensagens m WHERE m.cliente_id = c.cliente_id AND m.recebidas + m.enviadas > 0) u ON true
             -- Só quem contratou e não pediu para sair: o teste grátis tem os avisos dele.
             WHERE c.ativo = 'SIM' AND c.status = 'Ativo' AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
               AND lower(btrim(COALESCE(c.modalidade, ''))) <> 'teste' AND btrim(COALESCE(c.cancelar_em, '')) = '') x
     WHERE x.base BETWEEN rx_central_hoje() - 60 AND rx_central_hoje() - 14
     ORDER BY random()
  LOOP
    -- No máximo uns 5 segundos por dia; a ordem é sorteada para a sobra não ser sempre a mesma.
    IF clock_timestamp() > v_inicio + interval '5 seconds' THEN RAISE WARNING 'rx_maria_parados: parou nos 5 segundos'; EXIT; END IF;
    v_semana := rx_maria_dias_da_semana(r.cliente_id);
    v_dias := rx_maria_dias_sem_uso(r.cliente_id, r.base, rx_central_hoje(), v_semana);
    CONTINUE WHEN v_dias < 14 OR v_dias - rx_maria_dias_sem_uso(r.cliente_id, GREATEST(v_desde, r.base), rx_central_hoje(), v_semana) >= 14;
    IF rx_maria_evento_cliente('cliente.parou', r.cliente_id, COALESCE(r.ultimo::text, 'sem-uso'), jsonb_build_object('dias_sem_uso', v_dias)) IS NOT NULL THEN
      n := n + 1;
    END IF;
  END LOOP;
  EXCEPTION WHEN query_canceled OR OTHERS THEN
    RAISE WARNING 'rx_maria_parados: %', SQLSTATE;
    RETURN 0;
  END;
  RETURN n;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_maria_parados: %', SQLSTATE;
  RETURN 0;
END $$;
COMMENT ON FUNCTION rx_maria_parados() IS 'O cliente.parou, uma vez por dia (estado_workflows 44_parados): a clínica contratada que chega a 14 dias sem mensagens, sem contar o feriado e as férias da agenda, depois da data guardada em "desde" (sql/135, DEC-279; sql/256, DEC-455).';

-- ============================================================ 4) a fila que manda (cópia do sql/254; o trecho marcado)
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
  -- sql/256 (DEC-455): a cobrança paga (também por fora do Asaas) ou de quem não está mais ativa não vai, em nenhuma tentativa.
  UPDATE maria_saida s SET estado = 'venceu', corpo = NULL, fim_em = now()
   WHERE s.estado = 'pendente' AND s.tipo = 'cobranca.atrasada'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = s.ref_externa AND c.status = 'Ativo'
                        AND btrim(COALESCE(c.inadimplencia_aviso, '')) <> '' AND upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) <> 'SIM');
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

-- ============================================================ 5) a consulta de estado (cópia do sql/225; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_maria_estado(p_tipo text, p_ref text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_ref text := btrim(COALESCE(p_ref, '')); c cadastro; l record; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
  v_etapa text; v_aviso date; v_susp date; v_cob text := 'em_dia'; v_dias int; v_canc date; v_ult date; w record; m record;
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
      RETURN jsonb_build_object('tipo', 'clinica', 'ref', v_ref, 'etapa', v_etapa, 'consultado_em', v_agora);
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
      'consultado_em', v_agora);
  END IF;

  -- O lead: a etapa do funil da Central (rx_leads_funil, DEC-407), o que a Maria registrou por último, se tem conta e se
  -- parou. As refs do funil levam o prefixo da fonte (p-, t-, c- ou h-).
  SELECT f.etapa, f.motivo, f.cliente_id INTO l FROM rx_leads_funil() f
   WHERE EXISTS (SELECT 1 FROM unnest(f.refs) r WHERE substr(r, 3) = v_ref) LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  SELECT e.situacao, e.ocorrido_em INTO m FROM maria_lead_eventos e WHERE e.ref_externa = v_ref ORDER BY e.ocorrido_em DESC LIMIT 1;
  RETURN jsonb_build_object(
    'tipo', 'lead', 'ref', v_ref, 'etapa', l.etapa,
    'maria_ultimo', m.situacao,
    'maria_ultimo_em', to_char(m.ocorrido_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || CASE WHEN m.ocorrido_em IS NOT NULL THEN '-03:00' END,
    'tem_conta', l.cliente_id IS NOT NULL,
    'parou', COALESCE(l.motivo = 'parou', false),
    'consultado_em', v_agora);
END $$;

REVOKE EXECUTE ON FUNCTION rx_maria_estado(text, text) FROM PUBLIC;

-- ============================================================ 6) os 3 tipos na lista, no fim, sem tirar nenhum e sem repetir
UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'cliente.cancelamento' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',cliente.cancelamento' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('cliente.cancelamento' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'cliente.parou' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',cliente.parou' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('cliente.parou' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'cobranca.atrasada' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',cobranca.atrasada' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('cobranca.atrasada' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

UPDATE central_config
   SET descricao = descricao || ' Ligados no sql/256 (DEC-455), por ordem do Jean: cliente.cancelamento, cliente.parou e cobranca.atrasada (o que faz a Maria escrever é o touch point dela).'
 WHERE chave = 'maria_eventos' AND descricao NOT LIKE '%sql/256%';
