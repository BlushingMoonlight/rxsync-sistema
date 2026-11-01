-- sql/084: pagamento por Pix fora do Asaas e o primeiro vencimento combinado (a clínica da Dra. Regina Biasoli; DEC-188).
-- O que é:
--   1) três colunas novas no cadastro, que valem para qualquer clínica:
--      - cobranca_inicio (AAAA-MM-DD): o primeiro vencimento combinado. O workflow 30 cria a assinatura com essa data, mesmo
--        que a clínica já esteja "Em implantação" (antes, só criava nas etapas iniciais, com vencimento em 2 dias);
--      - implantacao_paga_em (AAAA-MM-DD): a Implantação completa já foi paga fora do Asaas; o 30 nunca cria a taxa;
--      - asaas_sem_avisos (SIM): o Asaas não manda e-mail nem SMS de cobrança para a clínica (notificationDisabled) e o 30
--        não manda o e-mail com o link de pagamento. Usado enquanto o Asaas está no sandbox (DEC-185, adiada);
--   2) a receita mensal (MRR) passa a contar também a clínica contratada que já pagou e ainda está em implantação
--      (rx_central_pagante; muda em parte a DEC-146). Cópias com essa regra: rx_central_tela_inicio,
--      rx_central_tela_dinheiro (as duas do sql/061) e rx_central_metricas (sql/061);
--   3) a clínica da Dra. Regina Biasoli: os dois Pix de 14/10/2026 (R$ 299,00, a 1ª mensalidade do Essencial mensal, e
--      R$ 999,00, a Implantação completa) registrados como combinados e como último pagamento; Implantação completa com
--      suporte até 14/10/2027; primeiro vencimento em 18/11/2026; sem avisos do Asaas. No sandbox, pela fila da Central
--      (o 31 executa em até 15 minutos): avisos do cliente desligados, as cobranças em aberto (outubro e a taxa) apagadas
--      e a assinatura antiga apagada; só depois disso o 30 cria a nova, com o primeiro vencimento em 18/11/2026.
--      A situação dela não muda.
-- Quem usa: workflows 30 (cobranca_inicio, implantacao_paga_em, asaas_sem_avisos) e 31 (a fila); a Central (ficha:
--   "Último pagamento" e "Combinados com a clínica"; Financeiro e Hoje: a receita mensal).
-- Pode rodar de novo: ADD COLUMN IF NOT EXISTS, CREATE OR REPLACE; a parte da clínica só roda uma vez (confere se os
--   combinados de 14/10 já existem). Se a clínica não for achada (ou houver mais de uma), nada muda nela e a Central ganha
--   um aviso em Financeiro; o arquivo não para (a publicação segue).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) as colunas novas
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS cobranca_inicio text NOT NULL DEFAULT '';      -- AAAA-MM-DD: primeiro vencimento combinado (o 30 cria a assinatura com ele)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS implantacao_paga_em text NOT NULL DEFAULT '';  -- AAAA-MM-DD: a Implantação completa paga fora do Asaas (o 30 nunca cria a taxa)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_sem_avisos text NOT NULL DEFAULT '';     -- SIM = sem e-mail e SMS do Asaas (notificationDisabled) e sem o e-mail do link do 30
COMMENT ON COLUMN cadastro.cobranca_inicio IS 'Primeiro vencimento combinado (AAAA-MM-DD). O workflow 30 cria a assinatura com ele, mesmo em implantação (DEC-188, sql/084).';
COMMENT ON COLUMN cadastro.implantacao_paga_em IS 'Data em que a Implantação completa foi paga fora do Asaas; o workflow 30 nunca cria a taxa (DEC-188, sql/084).';
COMMENT ON COLUMN cadastro.asaas_sem_avisos IS 'SIM = o Asaas não avisa a clínica (notificationDisabled) e o workflow 30 não manda o e-mail do link; usado no sandbox (DEC-188, sql/084).';

-- ============================================================ 2) quem conta na receita mensal
-- Contratada e no ar (como antes, DEC-146) ou contratada, em implantação e com um pagamento registrado (DEC-188).
CREATE OR REPLACE FUNCTION rx_central_pagante(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT lower(btrim(COALESCE(c.modalidade, ''))) = 'contratado'
     AND COALESCE(btrim(c.status), '') NOT IN ('Dados apagados', 'Cancelado')
     AND (upper(btrim(COALESCE(c.ativo, ''))) = 'SIM'
          OR (btrim(COALESCE(c.status, '')) IN ('Pago', 'Aguardando dados', 'Em implantação') AND rx_central_dia(c.asaas_ultimo_pagamento) IS NOT NULL));
$$;
COMMENT ON FUNCTION rx_central_pagante(cadastro) IS 'Conta na receita mensal: contratada no ar, ou contratada em implantação que já pagou (DEC-188, sql/084). Quem usa: rx_central_tela_inicio, rx_central_tela_dinheiro, rx_central_metricas.';

-- ============================================================ cópias com a regra nova da receita mensal
-- rx_central_tela_inicio, rx_central_tela_dinheiro e rx_central_metricas copiadas do sql/061. Mudança (sql/084, DEC-188):
-- a receita mensal (e a lista de pagantes do Financeiro) usa a rx_central_pagante; "pagantes no ar" continua só quem está
-- no ar. O Financeiro ganha "no_ar" em cada pagante.
CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.*, rx_central_nome(c) AS nome, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado,
           btrim(c.status) AS st, rx_central_pagante(c) AS pagante   -- sql/084 (DEC-188)
      FROM cadastro c WHERE COALESCE(btrim(c.status), '') <> 'Dados apagados' AND COALESCE(btrim(c.interna), '') <> 'SIM'
  ), mes AS (
    SELECT cliente_id, sum(recebidas + enviadas)::int AS n FROM uso_mensagens
     WHERE dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date GROUP BY 1
  ), franquia AS (
    SELECT c.cliente_id, c.nome, COALESCE(m.n, 0) AS usadas,
           COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000) AS franquia
      FROM c LEFT JOIN mes m USING (cliente_id) WHERE c.ligado
  )
  SELECT jsonb_build_object(
    'pendencias', jsonb_build_object(
      'whatsapp_fora', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', w.cliente_id, 'nome', c.nome, 'estado', w.estado, 'desde', w.desde) ORDER BY w.desde), '[]')
                          FROM central_whatsapp w JOIN c USING (cliente_id) WHERE w.estado <> 'open' AND c.ligado),
      'suspensos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(suspenso_em))), '[]')
                      FROM c WHERE btrim(suspenso_em) <> '' AND st NOT IN ('Cancelado')),
      'aviso_atraso', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(inadimplencia_aviso))), '[]')
                         FROM c WHERE btrim(inadimplencia_aviso) <> '' AND btrim(suspenso_em) = ''),
      'onboarding_vencido', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'venceu', rx_central_dia(onboarding_expira))), '[]')
                               FROM c WHERE st = 'Aguardando dados' AND rx_central_dia(onboarding_expira) < rx_central_hoje()),
      'franquia_80', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'usadas', usadas, 'franquia', franquia) ORDER BY usadas::numeric / franquia DESC), '[]')
                        FROM franquia WHERE usadas >= franquia * 0.8),
      'falhas_24h', (SELECT count(*) FROM central_falhas WHERE quando > now() - interval '24 hours'),
      'integracoes_com_erro', (SELECT count(*) FROM integracoes_agenda i JOIN c USING (cliente_id) WHERE i.ativo AND COALESCE(i.ultimo_erro, '') <> ''),
      'avisos_eventos_desistidos_7d', (SELECT count(*) FROM avisos_saida WHERE status = 'desistiu' AND criado_em > now() - interval '7 days'),
      'pedidos_demonstracao_7d', (SELECT count(*) FROM pedidos_demonstracao WHERE criado_em > now() - interval '7 days'),
      'cancelamentos_agendados', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'em', rx_central_dia(cancelar_em))), '[]')
                                    FROM c WHERE rx_central_dia(cancelar_em) IS NOT NULL AND st <> 'Cancelado')
    ),
    'numeros', jsonb_build_object(
      'pagantes_no_ar', (SELECT count(*) FROM c WHERE modal = 'contratado' AND ligado),
      'receita_mensal', (SELECT COALESCE(sum(rx_central_valor_mes(valor_mensal, _forma_pagamento)), 0)::numeric(12,2)   -- sql/061: MRR numa regra só
                           FROM c WHERE pagante),   -- sql/084 (DEC-188): também quem já pagou e está em implantação
      'em_teste', (SELECT count(*) FROM c WHERE modal = 'teste' AND ligado),
      'em_implantacao', (SELECT count(*) FROM c WHERE modal = 'contratado' AND btrim(data_golive) = '' AND st IN ('Pago', 'Aguardando dados', 'Em implantação')),
      'mensagens_hoje', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens WHERE dia = rx_central_hoje()),
      'falhas_hoje', (SELECT count(*) FROM central_falhas WHERE (quando AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()),
      'avisos_hoje', (SELECT count(*) FROM central_avisos WHERE (recebido_em AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()),
      'asaas_ambiente', rx_central_cfg('asaas_ambiente')
    ),
    'funil_30d', rx_central_funil_dias(30),
    'ultimos_avisos', (SELECT COALESCE(jsonb_agg(x ORDER BY x->>'recebido_em' DESC), '[]') FROM (
                         SELECT jsonb_build_object('recebido_em', a.recebido_em, 'categoria', a.categoria, 'tipo', a.tipo, 'cliente_id', a.cliente_id,
                                                   'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = a.cliente_id LIMIT 1)) AS x
                           FROM central_avisos a ORDER BY a.recebido_em DESC LIMIT 10) t)
  );
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_dinheiro() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.*, rx_central_nome(c) AS nome, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado,
           btrim(c.status) AS st, rx_central_valor(c.valor_mensal) AS v,
           rx_central_valor_mes(c.valor_mensal, c._forma_pagamento) AS v_mes,   -- sql/061: MRR numa regra só
           rx_central_pagante(c) AS pagante   -- sql/084 (DEC-188): no ar, ou em implantação e já pagou
      FROM cadastro c WHERE COALESCE(btrim(c.status), '') NOT IN ('Dados apagados', 'Cancelado') AND COALESCE(btrim(c.interna), '') <> 'SIM')
  SELECT jsonb_build_object(
    'asaas_ambiente', rx_central_cfg('asaas_ambiente'),
    'pagantes_no_ar', (SELECT count(*) FROM c WHERE modal = 'contratado' AND ligado),
    'receita_mensal', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM c WHERE pagante),
    'em_teste', (SELECT count(*) FROM c WHERE modal = 'teste' AND ligado),
    'em_implantacao', (SELECT count(*) FROM c WHERE modal = 'contratado' AND btrim(data_golive) = '' AND st IN ('Pago', 'Aguardando dados', 'Em implantação')),
    'pagantes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'plano', btrim(plano), 'valor_mensal', v,
                   'valor_no_mes', round(v_mes, 2), 'ciclo', _ciclo, 'forma', _forma_pagamento, 'ultimo_pagamento', rx_central_dia(asaas_ultimo_pagamento), 'no_ar', ligado)
                   ORDER BY v_mes DESC), '[]') FROM c WHERE pagante),
    'testes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'plano', btrim(plano), 'fim_teste', rx_central_dia(trial_fim))
                 ORDER BY rx_central_dia(trial_fim)), '[]') FROM c WHERE modal = 'teste' AND ligado),
    'aviso_atraso', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(inadimplencia_aviso))), '[]')
                       FROM c WHERE btrim(inadimplencia_aviso) <> '' AND btrim(suspenso_em) = ''),
    'suspensos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(suspenso_em))), '[]')
                    FROM c WHERE btrim(suspenso_em) <> ''),
    'cancelamentos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'em', rx_central_dia(cancelar_em))
                        ORDER BY rx_central_dia(cancelar_em)), '[]') FROM c WHERE rx_central_dia(cancelar_em) IS NOT NULL),
    'receita_12_meses', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'receita_mensal', dados->'receita_mensal', 'pagantes', dados->'pagantes_no_ar') ORDER BY dia), '[]')
                           FROM indicadores_dia WHERE dia > rx_central_hoje() - 365 AND extract(day FROM dia + 1) = 1));
$$;

CREATE OR REPLACE FUNCTION rx_central_metricas() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.*, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado, btrim(c.status) AS st,
           rx_central_valor_mes(c.valor_mensal, c._forma_pagamento) AS v_mes,
           CASE WHEN lower(btrim(c._forma_pagamento)) = 'avista' THEN 'anual_a_vista' WHEN lower(btrim(c._ciclo)) = 'anual' THEN 'anual_parcelado' ELSE 'mensal' END AS tipo,
           rx_central_pagante(c) AS pagante   -- sql/084 (DEC-188)
      FROM cadastro c WHERE COALESCE(btrim(c.interna), '') <> 'SIM'),
  pag AS (SELECT * FROM c WHERE pagante),
  mes AS (SELECT date_trunc('month', rx_central_hoje())::date AS ini),
  tok AS (
    SELECT COALESCE((SELECT sum(tokens_entrada) FROM prosp_mensagens, mes WHERE criada_em >= mes.ini), 0) AS p_in,
           COALESCE((SELECT sum(tokens_saida) FROM prosp_mensagens, mes WHERE criada_em >= mes.ini), 0) AS p_out,
           COALESCE((SELECT sum((detalhe->>'tokens_entrada')::int) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini), 0) AS c_in,
           COALESCE((SELECT sum((detalhe->>'tokens_saida')::int) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini), 0) AS c_out,
           COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_entrada'), 0) AS pr_in,
           COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_saida'), 0) AS pr_out)
  SELECT jsonb_build_object(
    'mrr', jsonb_build_object('total', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag),
      'mensal', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'mensal'),
      'anual_parcelado', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'anual_parcelado'),
      'anual_a_vista_mes', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'anual_a_vista'),
      'regra', 'Clínicas contratadas no ar e as em implantação que já pagaram; o anual à vista entra dividido por 12.'),
    'pagantes_no_ar', (SELECT count(*) FROM pag WHERE ligado),
    'ticket_medio', (SELECT CASE WHEN count(*) > 0 THEN round(sum(v_mes) / count(*), 2) END FROM pag),
    'cancelamentos_mes', (SELECT jsonb_build_object('clinicas', count(*), 'receita_perdida', COALESCE(sum(v_mes), 0)::numeric(12,2),
                            'regra', 'Clínicas contratadas com o cancelamento neste mês (o valor é o que ainda está no cadastro).')
                            FROM c, mes WHERE modal = 'contratado' AND rx_central_dia(cancelar_em) >= mes.ini AND rx_central_dia(cancelar_em) <= rx_central_hoje()),
    'conversao_teste_90d', (SELECT jsonb_build_object('testes', count(*), 'viraram_contrato', count(*) FILTER (WHERE modal = 'contratado'),
                              'percentual', CASE WHEN count(*) > 0 THEN round(100.0 * count(*) FILTER (WHERE modal = 'contratado') / count(*), 1) END,
                              'regra', 'Testes grátis começados nos últimos 90 dias e quantos viraram contrato.')
                              FROM c WHERE btrim(trial_fim) <> '' AND rx_central_dia(data_aceite) > rx_central_hoje() - 90),
    'dias_ate_go_live_90d', (SELECT round(avg(rx_central_dia(data_golive) - rx_central_dia(data_aceite)), 1) FROM c
                               WHERE rx_central_dia(data_golive) > rx_central_hoje() - 90 AND rx_central_dia(data_aceite) IS NOT NULL),
    'custo_ia_mes', (SELECT jsonb_build_object('nome', 'Custo de IA (Central e prospecção)',
                       'central', jsonb_build_object('tokens_entrada', c_in, 'tokens_saida', c_out, 'reais', round((c_in / 1000.0) * pr_in + (c_out / 1000.0) * pr_out, 2)),
                       'prospeccao', jsonb_build_object('tokens_entrada', p_in, 'tokens_saida', p_out, 'reais', round((p_in / 1000.0) * pr_in + (p_out / 1000.0) * pr_out, 2)),
                       'total_reais', round(((c_in + p_in) / 1000.0) * pr_in + ((c_out + p_out) / 1000.0) * pr_out, 2),
                       'preco_preenchido', pr_in > 0 AND pr_out > 0,
                       'aviso', 'O atendimento das clínicas não entra: o banco só conta as mensagens, não os tokens.',
                       'mensagens_atendimento_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens, mes WHERE dia >= mes.ini))
                       FROM tok),
    'uso_ia_central_mes', (SELECT jsonb_build_object(
                             'perguntas', (SELECT count(*) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini),
                             'propostas', (SELECT count(*) FROM central_ia_propostas, mes WHERE criada_em >= mes.ini),
                             'confirmadas', (SELECT count(*) FROM central_ia_propostas, mes WHERE criada_em >= mes.ini AND situacao = 'confirmada'))));
$$;

-- ============================================================ 3) a clínica da Dra. Regina Biasoli (Pix de 14/10/2026)
DO $$
DECLARE
  c cadastro; v_n int; v_motivo text := 'Pix fora do Asaas em 14/10/2026 (sql/084, DEC-188)';
  v_cob jsonb; v_apagadas text[] := '{}'; v_peds int := 0;
BEGIN
  SELECT count(*) INTO v_n FROM cadastro k
   WHERE COALESCE(btrim(k.status), '') <> 'Dados apagados' AND COALESCE(btrim(k.interna), '') <> 'SIM'
     AND (k.nome_exibicao ILIKE '%Regina Biasoli%' OR k.razao_social ILIKE '%Regina Biasoli%' OR k.representante_nome ILIKE '%Regina Biasoli%');
  IF v_n <> 1 THEN
    -- Banco de teste (sem a clínica) ou nome diferente: nada muda e a Central avisa (só quando há alguma clínica, nunca
    -- no banco vazio do teste).
    IF EXISTS (SELECT 1 FROM cadastro WHERE COALESCE(btrim(interna), '') <> 'SIM' AND lower(btrim(modalidade)) = 'contratado') THEN
      PERFORM rx_central_aviso_gravar('financeiro', 'pix_regina_nao_achada', '',
        'O sql/084 não mudou a cobrança da clínica da Dra. Regina Biasoli: ' || CASE WHEN v_n = 0 THEN 'não achei a clínica pelo nome' ELSE 'achei ' || v_n || ' clínicas com esse nome' END
        || '. Os Pix de 14/10/2026 não foram registrados. Peça a correção num PR.');
    END IF;
    RETURN;
  END IF;
  SELECT * INTO c FROM cadastro k
   WHERE COALESCE(btrim(k.status), '') <> 'Dados apagados' AND COALESCE(btrim(k.interna), '') <> 'SIM'
     AND (k.nome_exibicao ILIKE '%Regina Biasoli%' OR k.razao_social ILIKE '%Regina Biasoli%' OR k.representante_nome ILIKE '%Regina Biasoli%');
  -- Já feito (o arquivo rodou de novo): nada.
  IF EXISTS (SELECT 1 FROM combinados_comerciais WHERE cliente_id = c.cliente_id AND tipo = 'pagamento_fora_asaas' AND detalhe ->> 'pago_em' = '2026-10-14') THEN
    RETURN;
  END IF;
  -- O que foi combinado: Essencial mensal de R$ 299,00. Se o cadastro diz outra coisa, nada muda e a Central avisa.
  IF lower(btrim(c.modalidade)) <> 'contratado' OR rx_central_valor(c.valor_mensal) <> 299 OR lower(btrim(c._ciclo)) = 'anual' THEN
    PERFORM rx_central_aviso_gravar('financeiro', 'pix_regina_cadastro_diferente', c.cliente_id,
      'O sql/084 não mudou a cobrança da clínica da Dra. Regina Biasoli: o cadastro não está como contratado, Essencial mensal de R$ 299,00 (modalidade '
      || COALESCE(NULLIF(btrim(c.modalidade), ''), 'vazia') || ', valor ' || COALESCE(NULLIF(btrim(c.valor_mensal), ''), 'vazio') || ', ciclo '
      || COALESCE(NULLIF(btrim(c._ciclo), ''), 'mensal') || '). Peça a correção num PR.');
    RETURN;
  END IF;

  -- a) o cadastro: os pagamentos, a Implantação completa e o primeiro vencimento combinado. A situação não muda.
  UPDATE cadastro SET implantacao_completa = 'SIM', implantacao_suporte_ate = '2027-10-14', implantacao_paga_em = '2026-10-14',
         asaas_ultimo_pagamento = '2026-10-14', cobranca_inicio = '2026-11-18', asaas_sem_avisos = 'SIM'
   WHERE cliente_id = c.cliente_id;
  -- Sem assinatura no sandbox: tira a marca de cobrança começada (o 30 cria a assinatura nova com 18/11/2026).
  IF NOT rx_asaas_id_ok(c.asaas_assinatura_id) THEN
    UPDATE cadastro SET asaas_cobranca_em = '', asaas_link = '' WHERE cliente_id = c.cliente_id;
  END IF;

  -- b) os dois Pix, na ficha ("Combinados com a clínica") e no registro da Central.
  INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado) VALUES
    (c.cliente_id, 'pagamento_fora_asaas', jsonb_build_object('o_que', 'mensalidade', 'competencia', '2026-10', 'valor', 299.00, 'pago_em', '2026-10-14', 'forma', 'pix'),
     'Pix de R$ 299,00 em 14/10/2026: a 1ª mensalidade do Essencial mensal (outubro). Fora do Asaas.',
     'Próximas mensalidades todo dia 18, a primeira em 18/11/2026.'),
    (c.cliente_id, 'pagamento_fora_asaas', jsonb_build_object('o_que', 'implantacao_completa', 'valor', 999.00, 'pago_em', '2026-10-14', 'forma', 'pix', 'suporte_ate', '2027-10-14'),
     'Pix de R$ 999,00 em 14/10/2026: a Implantação completa. Fora do Asaas.',
     'Suporte da Implantação completa de 14/10/2026 a 14/10/2027. Nunca cobrar de novo.');
  PERFORM rx_central_registrar('pagamento_fora_asaas', jsonb_build_object('cliente_id', c.cliente_id, 'pagamentos', 2, 'total', 1298.00, 'pago_em', '2026-10-14'), '', 'sql/084', NULL);

  -- c) o Asaas sandbox, pela fila (o 31 executa em ordem, em até 15 minutos). Primeiro os avisos desligados; depois as
  --    cobranças em aberto (a de outubro e a taxa); por último a assinatura antiga. Só quando ela for apagada (efeito do
  --    pedido) o 30 cria a nova, com o primeiro vencimento em 18/11/2026: nunca duas assinaturas ao mesmo tempo.
  IF rx_asaas_id_ok(c.asaas_cliente_id) THEN
    PERFORM rx_asaas_pedido_criar(c.cliente_id, 'avisos_desligar', 'POST', '/customers/' || btrim(c.asaas_cliente_id),
      jsonb_build_object('notificationDisabled', true), '{}', v_motivo, NULL);
    v_peds := v_peds + 1;
  END IF;
  FOR v_cob IN SELECT x FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x
                WHERE f.cliente_id = c.cliente_id AND x ->> 'status' IN ('PENDING', 'OVERDUE') AND rx_asaas_id_ok(x ->> 'id') LOOP
    PERFORM rx_asaas_pedido_criar(c.cliente_id, 'cancelar_cobranca', 'DELETE', '/payments/' || (v_cob ->> 'id'), '{}',
      CASE WHEN v_cob ->> 'id' = btrim(c.asaas_taxa_id) THEN jsonb_build_object('asaas_taxa_id', '') ELSE '{}' END, v_motivo, NULL);
    v_apagadas := v_apagadas || (v_cob ->> 'id'); v_peds := v_peds + 1;
  END LOOP;
  IF rx_asaas_id_ok(c.asaas_taxa_id) AND NOT (btrim(c.asaas_taxa_id) = ANY (v_apagadas)) THEN
    PERFORM rx_asaas_pedido_criar(c.cliente_id, 'cancelar_cobranca', 'DELETE', '/payments/' || btrim(c.asaas_taxa_id), '{}',
      jsonb_build_object('asaas_taxa_id', ''), v_motivo, NULL);
    v_peds := v_peds + 1;
  END IF;
  IF rx_asaas_id_ok(c.asaas_assinatura_id) THEN
    PERFORM rx_asaas_pedido_criar(c.cliente_id, 'apagar_assinatura', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}',
      jsonb_build_object('asaas_assinatura_id', '', 'asaas_cobranca_em', '', 'asaas_link', '', 'asaas_valor', ''), v_motivo, NULL);
    v_peds := v_peds + 1;
  END IF;
  IF rx_asaas_id_ok(c.asaas_cliente_id) THEN
    PERFORM rx_asaas_pedido_criar(c.cliente_id, 'foto', 'GET', '/payments?customer=' || btrim(c.asaas_cliente_id) || '&limit=20', '{}', '{}', 'atualizar a foto', NULL);
  END IF;

  PERFORM rx_central_aviso_gravar('financeiro', 'pix_fora_asaas', c.cliente_id,
    '💳 Pix fora do Asaas registrados: ' || rx_central_nome(c) || ' pagou em 14/10/2026 R$ 299,00 (1ª mensalidade, Essencial mensal) e R$ 999,00 (Implantação completa, suporte até 14/10/2027). '
    || 'Próximas mensalidades todo dia 18, a primeira em 18/11/2026; sem avisos do Asaas enquanto for sandbox. '
    || CASE WHEN v_peds > 0 THEN v_peds || ' pedido(s) ao Asaas sandbox na fila (Pedidos ao Asaas, na ficha).' ELSE 'Nada a ajustar no Asaas sandbox: o 30 cria a assinatura com 18/11/2026.' END);
END $$;
