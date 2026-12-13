SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/148 — O programa de indicação, parte 2 (DEC-298): os 15% na primeira mensalidade e o mês grátis, no 30 e no 31.
-- Quem usa: o workflow 30 (o "Ler cadastros" lê o desconto previsto; o "Gravar cobrança" chama a rx_indicacao_desconto
--   com a primeira cobrança; o "Ler cadastros (pagamento)" lê o valor esperado; o "Marcar Pago" chama a
--   rx_indicacao_pagou) e o workflow 31, sem mudar nenhum nó: a rx_asaas_pedidos_pegar roda a rodada do dia das
--   indicações (uma vez por dia, depois das 8h10) e a rx_asaas_pedido_resultado trata os 4 tipos novos da fila
--   (desconto_primeira, indicacao_conferir, indicacao_mes_conferir e indicacao_mes).
-- Desligado: nada disso age sem a chave indicacao_ligada (sql/147), menos no Asaas de testes (asaas_ambiente diferente de
--   producao), onde a clínica de teste da cobrança testa o caminho inteiro com uma indicação gravada à mão.
-- O Asaas (docs/front/indicacao.md, seção 6): os 15% mudam o valor da primeira cobrança (POST /payments/{id}, com o
--   valor, o vencimento e a forma); o mês grátis remove a próxima mensalidade pendente da assinatura de quem indicou
--   (GET na hora e, ainda pendente, DELETE /payments/{id}). O valor com desconto nunca vai para o cadastro.asaas_valor.
-- Pode rodar de novo: sim (CREATE OR REPLACE; o nome antigo da rx_asaas_pedido_resultado só muda na primeira vez).
-- =====================================================================================================================

-- Age? A chave ligada ou o Asaas de testes (para o plano de testes do sandbox, com a clínica de teste da cobrança).
CREATE OR REPLACE FUNCTION rx_indicacao_age() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_indicacao_ligada() OR COALESCE(rx_central_cfg('asaas_ambiente'), '') <> 'producao';
$$;
COMMENT ON FUNCTION rx_indicacao_age() IS 'As indicações agem (desconto, rodada, mês grátis)? Com a chave indicacao_ligada ou no Asaas de testes (sql/148).';

-- "299,00", "2.990,00", "299.9" -> número; vazio -> nulo.
CREATE OR REPLACE FUNCTION rx_indicacao_num(p text) RETURNS numeric LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN x ~ '^\d+(\.\d+)?$' THEN round(x::numeric, 2) END
    FROM (SELECT CASE WHEN s LIKE '%,%' THEN replace(replace(s, '.', ''), ',', '.') ELSE s END AS x
            FROM (SELECT regexp_replace(COALESCE(p, ''), '[^\d.,]', '', 'g') AS s) a) b;
$$;
COMMENT ON FUNCTION rx_indicacao_num(text) IS 'Um valor em reais escrito no cadastro (299,00 ou 2.990,00) como número (sql/148).';

-- Hoje em Brasília.
CREATE OR REPLACE FUNCTION rx_indicacao_hoje() RETURNS date LANGUAGE sql STABLE AS $$
  SELECT (now() AT TIME ZONE 'America/Sao_Paulo')::date;
$$;
COMMENT ON FUNCTION rx_indicacao_hoje() IS 'A data de hoje no horário de Brasília (sql/148).';

-- O que o 30 lê: a indicação da clínica cobrada vale para os 15%? (o e-mail com o link diz o desconto)
CREATE OR REPLACE FUNCTION rx_indicacao_desconto_previsto(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_indicacao_age() AND EXISTS (SELECT 1 FROM indicacoes i WHERE i.indicado = p_cliente AND i.estado = 'em_teste'
                                           AND i.pago_em IS NULL AND i.desconto_valor IS NULL);
$$;
COMMENT ON FUNCTION rx_indicacao_desconto_previsto(text) IS 'O 30 (Ler cadastros): a clínica tem uma indicação em teste, sem pagamento e sem desconto? O e-mail com o link diz os 15% (sql/148).';

-- O que o 30 lê no aviso de pagamento: o valor com desconto, além do cheio (Q-IND-19).
CREATE OR REPLACE FUNCTION rx_indicacao_valor_esperado(p_cliente text) RETURNS numeric LANGUAGE sql STABLE AS $$
  SELECT i.valor_primeira FROM indicacoes i
   WHERE i.indicado = p_cliente AND i.pago_em IS NULL AND i.estado <> 'nao_valeu' AND i.valor_primeira IS NOT NULL
   LIMIT 1;
$$;
COMMENT ON FUNCTION rx_indicacao_valor_esperado(text) IS 'O 30 (Entender evento): o valor da primeira mensalidade com os 15%, aceito além do cheio; nulo sem indicação (sql/148, Q-IND-19).';

-- Pede os 15% na primeira cobrança (a guardada em detalhe.cobranca): grava o valor_primeira e o pedido na fila do 31.
-- No anual à vista, 15% de 1/12 da anuidade (Q-IND-4). Um pedido por vez (o índice único do sql/147).
CREATE OR REPLACE FUNCTION rx_indicacao_pedir_desconto(p_id bigint) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE i indicacoes; c cadastro; v_cob jsonb; v_valor numeric; v_desc numeric; v_venc date;
BEGIN
  SELECT * INTO i FROM indicacoes WHERE id = p_id FOR UPDATE;
  IF NOT FOUND OR i.estado <> 'em_teste' OR i.pago_em IS NOT NULL OR i.desconto_valor IS NOT NULL OR NOT rx_indicacao_age() THEN RETURN false; END IF;
  v_cob := i.detalhe->'cobranca';
  v_valor := rx_indicacao_num(v_cob->>'valor');
  IF COALESCE(v_cob->>'id', '') !~ '^pay_[A-Za-z0-9_-]{1,60}$' OR COALESCE(v_valor, 0) <= 0 THEN RETURN false; END IF;
  IF EXISTS (SELECT 1 FROM central_pedidos_asaas p WHERE p.tipo = 'desconto_primeira' AND p.status IN ('pendente', 'enviando')
              AND p.caminho = '/payments/' || (v_cob->>'id')) THEN RETURN false; END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
  v_desc := round(0.15 * CASE WHEN lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' AND lower(btrim(COALESCE(c._forma_pagamento, ''))) = 'avista'
                              THEN v_valor / 12 ELSE v_valor END, 2);
  v_venc := GREATEST(COALESCE(CASE WHEN COALESCE(v_cob->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN (v_cob->>'vencimento')::date END, rx_indicacao_hoje()), rx_indicacao_hoje());
  UPDATE indicacoes SET valor_primeira = v_valor - v_desc, cobranca_id = v_cob->>'id' WHERE id = i.id;
  PERFORM rx_asaas_pedido_criar(i.indicado, 'desconto_primeira', 'POST', '/payments/' || (v_cob->>'id'),
    jsonb_build_object('value', v_valor - v_desc, 'dueDate', to_char(v_venc, 'YYYY-MM-DD'),
                       'billingType', COALESCE(NULLIF(v_cob->>'forma', ''), 'UNDEFINED')),
    jsonb_build_object('indicacao_id', i.id, 'valor_cheio', v_valor), 'indicação: 15% na primeira mensalidade (DEC-298)', NULL);
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_indicacao_pedir_desconto(bigint) IS 'Grava o valor_primeira (85% da primeira mensalidade; no anual à vista, 15% de 1/12) e o pedido desconto_primeira na fila do 31 (sql/148).';

-- O 30 (Gravar cobrança), depois de criar a assinatura: guarda a primeira cobrança e pede os 15%, ou manda para conferir
-- quando o cliente do Asaas (ou outro dado) é o mesmo de quem indicou (a terceira conferência, seção 2.2).
-- p_cobranca: {id, valor, vencimento, forma, cliente} (o cliente do Asaas da clínica cobrada). Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_indicacao_desconto(p_cliente text, p_cobranca jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE i indicacoes; a cadastro; b cadastro; v_bate jsonb; v_motivo text;
BEGIN
  IF COALESCE(p_cliente, '') = '' OR p_cobranca IS NULL OR jsonb_typeof(p_cobranca) <> 'object' OR COALESCE(p_cobranca->>'id', '') = '' THEN
    RETURN '{}';
  END IF;
  SELECT * INTO i FROM indicacoes WHERE indicado = p_cliente FOR UPDATE;
  IF NOT FOUND OR NOT rx_indicacao_age() OR i.estado NOT IN ('em_teste', 'conferir') OR i.pago_em IS NOT NULL OR i.desconto_valor IS NOT NULL THEN
    RETURN '{}';
  END IF;
  UPDATE indicacoes SET detalhe = detalhe || jsonb_build_object('cobranca', jsonb_build_object('id', p_cobranca->>'id',
           'valor', p_cobranca->>'valor', 'vencimento', p_cobranca->>'vencimento', 'forma', p_cobranca->>'forma')),
         cobranca_id = p_cobranca->>'id'
   WHERE id = i.id;
  IF i.estado = 'conferir' THEN RETURN jsonb_build_object('indicacao', 'conferir'); END IF;
  IF i.decisao <> 'vale' THEN
    SELECT * INTO a FROM cadastro WHERE cliente_id = i.quem_indicou ORDER BY row_number LIMIT 1;
    SELECT * INTO b FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
    v_bate := rx_indicacao_bate(a, b);
    IF btrim(COALESCE(a.asaas_cliente_id, '')) <> '' AND btrim(a.asaas_cliente_id) = btrim(COALESCE(p_cobranca->>'cliente', '')) THEN
      v_bate := v_bate || '{"asaas": true}';
    END IF;
    v_motivo := rx_indicacao_motivo_bate(v_bate);
    IF v_motivo IS NOT NULL THEN
      UPDATE indicacoes SET estado = 'conferir', motivo = v_motivo, conferir_desde = now(), detalhe = detalhe || jsonb_build_object('bate', v_bate)
       WHERE id = i.id;
      PERFORM rx_central_aviso_gravar('financeiro', 'indicacao_conferir', i.indicado,
        '🔎 Indicação para conferir: ' || rx_central_nome(b) || ' (' || i.indicado || ') tem ' || CASE v_motivo WHEN 'mesmo_documento' THEN 'o mesmo CNPJ ou CPF'
          WHEN 'mesmo_whatsapp' THEN 'o mesmo WhatsApp' WHEN 'mesmo_email' THEN 'o mesmo e-mail' ELSE 'o mesmo cliente no Asaas' END
          || ' de quem indicou. A cobrança saiu cheia; veja em Financeiro › "Ver as indicações".');
      RETURN jsonb_build_object('indicacao', 'conferir');
    END IF;
  END IF;
  RETURN jsonb_build_object('indicacao', CASE WHEN rx_indicacao_pedir_desconto(i.id) THEN 'desconto_pedido' ELSE 'sem_desconto' END);
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_indicacao_desconto: %', SQLSTATE;
  RETURN '{}';
END $$;
COMMENT ON FUNCTION rx_indicacao_desconto(text, jsonb) IS 'O 30 (Gravar cobrança): guarda a primeira cobrança do indicado e pede os 15% (ou manda para conferir, se o cliente do Asaas ou outro dado bate com quem indicou); nunca dá erro (sql/148, DEC-298).';

-- O "Vale" do Jean (sql/147) depois de cada motivo da parte 2:
--  - antes do pagamento: pede os 15% na cobrança em aberto, quando ela já existe (Q-IND-1);
--  - o pagamento que o Asaas não confirmou (ou não respondeu): o Jean confirmou; o mês vira ganho;
--  - o Pix combinado e o anual à vista: o Jean lançou o mês à mão; vira usado.
CREATE OR REPLACE FUNCTION rx_indicacao_vale_gatilho() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.estado = 'em_teste' AND NEW.detalhe ? 'cobranca' THEN
    PERFORM rx_indicacao_pedir_desconto(NEW.id);
  ELSIF NEW.estado = 'pagou' AND NEW.motivo IN ('pagamento_nao_confirmado', 'asaas_sem_resposta') THEN
    UPDATE indicacoes SET estado = 'mes_ganho', mes_ganho_em = now(), detalhe = detalhe - 'get_falhou_desde' WHERE id = NEW.id;
    PERFORM rx_maria_evento_cliente('mensagem.pedido', NEW.quem_indicou, 'indicacao-' || NEW.id,
      jsonb_build_object('modelo', 'indicacao-mes-ganho', 'indicacao_id', NEW.id));
  ELSIF NEW.estado = 'mes_ganho' AND NEW.motivo IN ('pix_combinado', 'anual_a_vista') THEN
    UPDATE indicacoes SET estado = 'mes_usado', mes_usado_em = now() WHERE id = NEW.id;
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_indicacao_vale_gatilho() IS 'Gatilho da indicacoes (sql/148): o "Vale" antes do pagamento pede os 15%; depois de um pagamento não confirmado, dá o mês; no Pix combinado e no anual à vista, o mês fica usado (lançado à mão).';
DROP TRIGGER IF EXISTS indicacoes_vale_trg ON indicacoes;
CREATE TRIGGER indicacoes_vale_trg AFTER UPDATE OF conferida_em ON indicacoes
  FOR EACH ROW WHEN (NEW.decisao = 'vale' AND NEW.conferida_em IS DISTINCT FROM OLD.conferida_em) EXECUTE FUNCTION rx_indicacao_vale_gatilho();

-- A troca de plano ou de ciclo antes do pagamento (R-1a): o 31 muda o valor da assinatura com o updatePendingPayments, e
-- a primeira cobrança volta ao valor cheio. Quando o asaas_valor muda, os 15% são pedidos de novo, sobre o valor novo.
CREATE OR REPLACE FUNCTION rx_indicacao_valor_gatilho() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_id bigint;
BEGIN
  SELECT id INTO v_id FROM indicacoes WHERE indicado = NEW.cliente_id AND estado = 'em_teste' AND pago_em IS NULL
     AND valor_primeira IS NOT NULL AND detalhe ? 'cobranca';
  IF v_id IS NOT NULL AND rx_indicacao_num(NEW.asaas_valor) > 0 THEN
    UPDATE indicacoes SET desconto_valor = NULL, valor_primeira = NULL,
           detalhe = jsonb_set(detalhe, '{cobranca,valor}', to_jsonb(rx_indicacao_num(NEW.asaas_valor)::text))
     WHERE id = v_id;
    PERFORM rx_indicacao_pedir_desconto(v_id);
  END IF;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_indicacao_valor_gatilho: %', SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_indicacao_valor_gatilho() IS 'Gatilho do cadastro (sql/148): o asaas_valor mudou antes do primeiro pagamento do indicado: os 15% de novo, sobre o valor novo (R-1a).';
DROP TRIGGER IF EXISTS cadastro_indicacao_valor_trg ON cadastro;
CREATE TRIGGER cadastro_indicacao_valor_trg AFTER UPDATE OF asaas_valor ON cadastro
  FOR EACH ROW WHEN (COALESCE(OLD.asaas_valor, '') <> '' AND OLD.asaas_valor IS DISTINCT FROM NEW.asaas_valor)
  EXECUTE FUNCTION rx_indicacao_valor_gatilho();

-- O 30 (Marcar Pago): a primeira mensalidade do indicado foi paga. Em teste vira Pagou, com o mês 7 dias depois (Q-IND-2);
-- para conferir continua para conferir (o "Vale" libera). Um desconto ainda na fila não sai mais. Nunca dá erro.
-- Pagou antes de os 15% entrarem no Asaas (o desconto não foi gravado): a indicação vai para conferir
-- (pago_sem_desconto), com o aviso, para o Jean devolver os 15% (Anexo V, item 2); o "Vale" volta a Pagou, com o mesmo prazo.
CREATE OR REPLACE FUNCTION rx_indicacao_pagou(p_cliente text, p_pagamento text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE i indicacoes; b cadastro; v_sem boolean;
BEGIN
  SELECT * INTO i FROM indicacoes WHERE indicado = p_cliente FOR UPDATE;
  IF NOT FOUND OR i.pago_em IS NOT NULL OR i.estado NOT IN ('em_teste', 'conferir') THEN RETURN '{}'; END IF;
  v_sem := i.estado = 'em_teste' AND i.desconto_valor IS NULL;
  UPDATE indicacoes SET pago_em = now(), pagamento_id = left(COALESCE(p_pagamento, ''), 80),
         estado = CASE WHEN v_sem THEN 'conferir' WHEN estado = 'em_teste' THEN 'pagou' ELSE estado END,
         motivo = CASE WHEN v_sem THEN 'pago_sem_desconto' ELSE motivo END,
         conferir_desde = CASE WHEN v_sem THEN now() ELSE conferir_desde END,
         libera_em = CASE WHEN estado = 'em_teste' THEN rx_indicacao_hoje() + 7 ELSE libera_em END
   WHERE id = i.id;
  UPDATE central_pedidos_asaas SET status = 'falhou', feito_em = now(), resposta = 'pago antes do desconto'
   WHERE tipo = 'desconto_primeira' AND status = 'pendente' AND efeito->>'indicacao_id' = i.id::text;
  IF v_sem THEN
    SELECT * INTO b FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
    PERFORM rx_central_aviso_gravar('financeiro', 'indicacao_conferir', i.indicado,
      '💸 Indicação: ' || COALESCE(rx_central_nome(b), i.indicado) || ' (' || i.indicado || ') pagou a primeira mensalidade antes de os 15% entrarem no Asaas. '
      || 'Devolva os 15% no Asaas (Anexo V, item 2) e diga "Vale" em Financeiro › "Ver as indicações".');
  END IF;
  RETURN jsonb_build_object('indicacao', CASE WHEN v_sem OR i.estado <> 'em_teste' THEN 'conferir' ELSE 'pagou' END);
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_indicacao_pagou: %', SQLSTATE;
  RETURN '{}';
END $$;
COMMENT ON FUNCTION rx_indicacao_pagou(text, text) IS 'O 30 (Marcar Pago): o primeiro pagamento do indicado. Em teste vira Pagou, com o mês grátis 7 dias depois (sql/148, Q-IND-2); pago antes de os 15% entrarem, para conferir (pago_sem_desconto), com o aviso para devolver os 15%.';

-- A cobrança de quem indicou que o mês grátis remove: da assinatura dela, sem taxa, pendente e vencendo daqui a 3 dias
-- ou mais (Q-IND-5), na foto do Asaas, sem as já puladas nem as que outra indicação está usando.
CREATE OR REPLACE FUNCTION rx_indicacao_cobranca_alvo(p_id bigint) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT x FROM indicacoes i
    JOIN cadastro c ON c.cliente_id = i.quem_indicou
    JOIN asaas_fotos f ON f.cliente_id = i.quem_indicou
    CROSS JOIN LATERAL jsonb_array_elements(f.cobrancas) x
   WHERE i.id = p_id AND btrim(COALESCE(c.asaas_assinatura_id, '')) <> ''
     AND x->>'assinatura' = btrim(c.asaas_assinatura_id) AND COALESCE((x->>'taxa')::boolean, false) = false
     AND x->>'status' = 'PENDING' AND COALESCE(x->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$'
     AND (x->>'vencimento')::date >= rx_indicacao_hoje() + 3
     AND NOT (x->>'id' = ANY (i.puladas))
     AND NOT EXISTS (SELECT 1 FROM indicacoes o WHERE o.id <> i.id AND o.estado = 'usando' AND o.cobranca_alvo = x->>'id')
     AND NOT EXISTS (SELECT 1 FROM indicacoes o WHERE o.cobranca_removida = x->>'id')
   ORDER BY (x->>'vencimento')::date
   LIMIT 1;
$$;
COMMENT ON FUNCTION rx_indicacao_cobranca_alvo(bigint) IS 'A próxima mensalidade pendente da assinatura de quem indicou (sem taxa, vencendo daqui a 3 dias ou mais), na foto do Asaas (sql/148, Q-IND-5, R-3, R-5b).';

-- Um pedido de indicação na fila (GET ou DELETE), um por caminho (o índice único do sql/147).
CREATE OR REPLACE FUNCTION rx_indicacao_pedido(p_id bigint, p_cliente text, p_tipo text, p_metodo text, p_cobranca text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(p_cobranca, '') !~ '^pay_[A-Za-z0-9_-]{1,60}$' THEN RETURN false; END IF;
  IF EXISTS (SELECT 1 FROM central_pedidos_asaas p WHERE p.status IN ('pendente', 'enviando') AND p.caminho = '/payments/' || p_cobranca
              AND p.tipo IN ('desconto_primeira', 'indicacao_conferir', 'indicacao_mes_conferir', 'indicacao_mes')) THEN RETURN false; END IF;
  PERFORM rx_asaas_pedido_criar(p_cliente, p_tipo, p_metodo, '/payments/' || p_cobranca, '{}', jsonb_build_object('indicacao_id', p_id),
    'indicação (DEC-298)', NULL);
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_indicacao_pedido(bigint, text, text, text, text) IS 'Grava um pedido de indicação na fila do 31 (GET ou DELETE de uma cobrança), um por cobrança (sql/148).';

-- A rodada do dia (o 31, pela rx_asaas_pedidos_pegar, uma vez por dia depois das 8h10).
CREATE OR REPLACE FUNCTION rx_indicacao_rodada() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE i indicacoes; c cadastro; q cadastro; v_alvo jsonb; n_nao int := 0; n_get int := 0; n_mes int := 0; n_conf int := 0; v_vol record; v_avisados jsonb;
BEGIN
  IF NOT rx_indicacao_age() THEN RETURN jsonb_build_object('age', false); END IF;
  -- 1. Em teste: o teste acabou sem pagamento, ou a clínica indicada cancelou: não valeu.
  FOR i IN SELECT * FROM indicacoes WHERE estado = 'em_teste' FOR UPDATE LOOP
    SELECT * INTO c FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
    IF c.cliente_id IS NULL OR btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Dados apagados', 'Excluir agora')
       OR (btrim(COALESCE(c.status, '')) = 'Teste encerrado' AND COALESCE(c.trial_fim, '') ~ '^\d{4}-\d{2}-\d{2}' AND left(c.trial_fim, 10)::date + 15 < rx_indicacao_hoje()) THEN
      UPDATE indicacoes SET estado = 'nao_valeu', motivo = 'teste_sem_pagamento' WHERE id = i.id; n_nao := n_nao + 1;
    ELSIF btrim(COALESCE(c.cancelar_em, '')) <> '' THEN
      UPDATE indicacoes SET estado = 'nao_valeu', motivo = 'desistiu' WHERE id = i.id; n_nao := n_nao + 1;
    END IF;
  END LOOP;
  -- 2. Pagou e passaram os 7 dias: desistiu (cancelou ou pediu para cancelar) não vale; senão, o GET do pagamento na hora.
  FOR i IN SELECT * FROM indicacoes WHERE estado = 'pagou' AND libera_em <= rx_indicacao_hoje() FOR UPDATE LOOP
    SELECT * INTO c FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
    IF c.cliente_id IS NULL OR btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Dados apagados', 'Excluir agora') OR btrim(COALESCE(c.cancelar_em, '')) <> '' THEN
      UPDATE indicacoes SET estado = 'nao_valeu', motivo = 'desistiu' WHERE id = i.id; n_nao := n_nao + 1;
    ELSIF COALESCE(i.pagamento_id, '') !~ '^pay_' THEN
      UPDATE indicacoes SET estado = 'conferir', motivo = 'pagamento_nao_confirmado', conferir_desde = now() WHERE id = i.id; n_conf := n_conf + 1;
    ELSIF i.detalhe ? 'get_falhou_desde' AND (i.detalhe->>'get_falhou_desde')::timestamptz < now() - interval '3 days' THEN
      UPDATE indicacoes SET estado = 'conferir', motivo = 'asaas_sem_resposta', conferir_desde = now() WHERE id = i.id; n_conf := n_conf + 1;
    ELSIF rx_indicacao_pedido(i.id, i.indicado, 'indicacao_conferir', 'GET', i.pagamento_id) THEN
      n_get := n_get + 1;
    END IF;
  END LOOP;
  -- 3. Mês ganho: a próxima mensalidade de quem indicou. Pix combinado e anual à vista vão para conferir (o Jean lança).
  FOR i IN SELECT * FROM indicacoes WHERE estado = 'mes_ganho' ORDER BY mes_ganho_em, id FOR UPDATE LOOP
    SELECT * INTO q FROM cadastro WHERE cliente_id = i.quem_indicou ORDER BY row_number LIMIT 1;
    -- Quem indicou cancelou: os meses a usar acabam com o contrato (Q-IND-9); ficam como estão, sem pedido.
    CONTINUE WHEN q.cliente_id IS NULL OR btrim(COALESCE(q.status, '')) IN ('Cancelado', 'Dados apagados', 'Excluir agora') OR btrim(COALESCE(q.cancelar_em, '')) <> '';
    IF upper(btrim(COALESCE(q.pagamento_fora_asaas, ''))) = 'SIM' THEN
      UPDATE indicacoes SET estado = 'conferir', motivo = 'pix_combinado', conferir_desde = now() WHERE id = i.id; n_conf := n_conf + 1;
    ELSIF lower(btrim(COALESCE(q._ciclo, ''))) = 'anual' AND lower(btrim(COALESCE(q._forma_pagamento, ''))) = 'avista' THEN
      UPDATE indicacoes SET estado = 'conferir', motivo = 'anual_a_vista', conferir_desde = now() WHERE id = i.id; n_conf := n_conf + 1;
    ELSE
      v_alvo := rx_indicacao_cobranca_alvo(i.id);
      IF v_alvo IS NOT NULL AND rx_indicacao_pedido(i.id, i.quem_indicou, 'indicacao_mes_conferir', 'GET', v_alvo->>'id') THEN
        UPDATE indicacoes SET estado = 'usando', cobranca_alvo = v_alvo->>'id', detalhe = detalhe || jsonb_build_object('alvo', v_alvo) WHERE id = i.id;
        n_mes := n_mes + 1;
      END IF;
    END IF;
  END LOOP;
  -- 4. O alerta de volume (Q-IND-10): mais de 3 indicações pagas em 30 dias da mesma clínica, sem bloquear; um a cada 30 dias.
  SELECT COALESCE(valor, '{}') INTO v_avisados FROM estado_workflows WHERE workflow = '31' AND chave = 'indicacao_volume';
  v_avisados := COALESCE(v_avisados, '{}');
  FOR v_vol IN SELECT quem_indicou, count(*) AS n FROM indicacoes WHERE pago_em >= now() - interval '30 days' AND estado <> 'nao_valeu'
                GROUP BY quem_indicou HAVING count(*) > 3 LOOP
    CONTINUE WHEN v_avisados ? v_vol.quem_indicou AND (v_avisados->>v_vol.quem_indicou)::date > rx_indicacao_hoje() - 30;
    SELECT * INTO q FROM cadastro WHERE cliente_id = v_vol.quem_indicou ORDER BY row_number LIMIT 1;
    PERFORM rx_central_aviso_gravar('financeiro', 'indicacao_volume', v_vol.quem_indicou,
      '🔎 Indicações: ' || COALESCE(rx_central_nome(q), v_vol.quem_indicou) || ' (' || v_vol.quem_indicou || ') teve ' || v_vol.n
      || ' indicações pagas em 30 dias. Nada foi bloqueado; confira em Financeiro › "Ver as indicações".');
    v_avisados := v_avisados || jsonb_build_object(v_vol.quem_indicou, rx_indicacao_hoje());
  END LOOP;
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('31', 'indicacao_volume', v_avisados)
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
  IF n_conf > 0 THEN
    PERFORM rx_central_aviso_gravar('financeiro', 'indicacao_conferir', '',
      '🔎 Indicações: ' || n_conf || CASE WHEN n_conf = 1 THEN ' foi' ELSE ' foram' END || ' para conferir na rodada de hoje. Veja em Financeiro › "Ver as indicações".');
  END IF;
  RETURN jsonb_build_object('age', true, 'nao_valeram', n_nao, 'conferir_pagamento', n_get, 'meses_na_fila', n_mes, 'para_conferir', n_conf);
END $$;
COMMENT ON FUNCTION rx_indicacao_rodada() IS 'A rodada do dia das indicações (sql/148, DEC-298): não valeu (teste sem pagamento, desistência), o GET do pagamento depois dos 7 dias, a mensalidade do mês grátis e o alerta de volume.';

-- A rodada uma vez por dia, depois das 8h10 de Brasília (a hora da foto do Asaas), guardada no estado_workflows.
CREATE OR REPLACE FUNCTION rx_indicacao_rodada_do_dia() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_dia text := to_char(rx_indicacao_hoje(), 'YYYY-MM-DD'); r jsonb;
BEGIN
  IF (now() AT TIME ZONE 'America/Sao_Paulo')::time < time '08:10' THEN RETURN NULL; END IF;
  IF EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '31' AND chave = 'indicacao_rodada' AND valor->>'dia' = v_dia) THEN RETURN NULL; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('31', 'indicacao_rodada', jsonb_build_object('dia', v_dia))
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
  BEGIN
    r := rx_indicacao_rodada();
  EXCEPTION WHEN OTHERS THEN
    PERFORM rx_central_aviso_gravar('falhas', 'outro', '', '⚠️ Indicações: a rodada do dia falhou (código ' || SQLSTATE || '). Tenta de novo amanhã.');
    r := jsonb_build_object('erro', SQLSTATE);
  END;
  RETURN r;
END $$;
COMMENT ON FUNCTION rx_indicacao_rodada_do_dia() IS 'Roda a rx_indicacao_rodada uma vez por dia, depois das 8h10 de Brasília; uma falha vira aviso e não para a fila do 31 (sql/148).';

-- A fila do 31: antes dos pedidos, a rodada do dia (o resto é o mesmo do sql/029).
CREATE OR REPLACE FUNCTION rx_asaas_pedidos_pegar()
 RETURNS TABLE(id bigint, cliente_id text, tipo text, metodo text, caminho text, corpo jsonb)
 LANGUAGE plpgsql
AS $$
BEGIN
  PERFORM rx_indicacao_rodada_do_dia();
  UPDATE central_pedidos_asaas p SET status = 'falhou', feito_em = now(), resposta = 'sem resposta do 31 em 30 minutos'
   WHERE p.status = 'enviando' AND p.tentado_em < now() - interval '30 minutes';
  RETURN QUERY
  UPDATE central_pedidos_asaas p SET status = 'enviando', tentado_em = now()
   WHERE p.id IN (SELECT q.id FROM central_pedidos_asaas q WHERE q.status = 'pendente' ORDER BY q.id LIMIT 10 FOR UPDATE SKIP LOCKED)
  RETURNING p.id, p.cliente_id, p.tipo, p.metodo, p.caminho, p.corpo;
END $$;
COMMENT ON FUNCTION rx_asaas_pedidos_pegar() IS 'A fila do 31 (sql/029): até 10 pedidos pendentes, marcados enviando; antes, a rodada do dia das indicações (sql/148).';

-- O resultado de um pedido de indicação (o 31 manda "ok STATUS id [apagada]" ou "erro: ..."). Devolve o aviso à equipe.
CREATE OR REPLACE FUNCTION rx_indicacao_pedido_resultado(p central_pedidos_asaas, p_ok boolean, p_resumo text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE i indicacoes; v_status text := upper(split_part(COALESCE(p_resumo, ''), ' ', 2)); v_apagada boolean := COALESCE(p_resumo, '') ~ ' apagada$';
        a cadastro; b cadastro; v_aviso text := ''; v_alvo jsonb;
BEGIN
  SELECT * INTO i FROM indicacoes WHERE id = CASE WHEN COALESCE(p.efeito->>'indicacao_id', '') ~ '^\d{1,18}$' THEN (p.efeito->>'indicacao_id')::bigint END FOR UPDATE;
  IF NOT FOUND THEN RETURN ''; END IF;
  SELECT * INTO a FROM cadastro WHERE cliente_id = i.quem_indicou ORDER BY row_number LIMIT 1;
  SELECT * INTO b FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
  IF p.tipo = 'desconto_primeira' THEN
    IF p_ok THEN
      UPDATE indicacoes SET desconto_valor = round(COALESCE(rx_indicacao_num(p.efeito->>'valor_cheio'), 0) - COALESCE(rx_indicacao_num(p.corpo->>'value'), 0), 2),
             valor_primeira = rx_indicacao_num(p.corpo->>'value')
       WHERE id = i.id AND pago_em IS NULL;
    ELSIF i.estado = 'em_teste' AND i.pago_em IS NULL THEN
      -- R-2: o Asaas recusou; a cobrança segue cheia e a indicação vai para conferir (nunca "Não valeu" sozinha).
      UPDATE indicacoes SET estado = 'conferir', motivo = 'desconto_recusado', conferir_desde = now(), valor_primeira = NULL,
             detalhe = detalhe || jsonb_build_object('resposta', left(COALESCE(p_resumo, ''), 300))
       WHERE id = i.id;
      v_aviso := '⚠️ Indicação: o Asaas recusou os 15% na primeira mensalidade de ' || COALESCE(rx_central_nome(b), i.indicado) || ' (' || i.indicado
        || '). A cobrança segue cheia; veja em Financeiro › "Ver as indicações".';
    END IF;
  ELSIF p.tipo = 'indicacao_conferir' THEN
    IF i.estado <> 'pagou' THEN RETURN ''; END IF;
    IF NOT p_ok THEN
      UPDATE indicacoes SET detalhe = detalhe || jsonb_build_object('get_falhou_desde', COALESCE(detalhe->>'get_falhou_desde', now()::text)) WHERE id = i.id;
    ELSIF v_apagada OR v_status LIKE 'REFUND%' OR v_status LIKE 'CHARGEBACK%' OR v_status IN ('REFUNDED', 'AWAITING_CHARGEBACK_REVERSAL') THEN
      UPDATE indicacoes SET estado = 'nao_valeu', motivo = 'estorno', detalhe = detalhe || jsonb_build_object('resposta', left(p_resumo, 300)) WHERE id = i.id;
    ELSIF v_status IN ('RECEIVED', 'CONFIRMED', 'RECEIVED_IN_CASH') THEN
      UPDATE indicacoes SET estado = 'mes_ganho', mes_ganho_em = now(), detalhe = detalhe - 'get_falhou_desde' WHERE id = i.id;
      -- A Maria avisa a clínica que indicou (o modelo indicacao-mes-ganho); só sai quando o tipo estiver ligado na maria_eventos.
      PERFORM rx_maria_evento_cliente('mensagem.pedido', i.quem_indicou, 'indicacao-' || i.id,
        jsonb_build_object('modelo', 'indicacao-mes-ganho', 'indicacao_id', i.id));
      v_aviso := '🎁 Indicação: ' || COALESCE(rx_central_nome(a), i.quem_indicou) || ' (' || i.quem_indicou || ') ganhou 1 mês grátis: '
        || COALESCE(rx_central_nome(b), i.indicado) || ' pagou e passaram os 7 dias.';
    ELSE
      UPDATE indicacoes SET estado = 'conferir', motivo = 'pagamento_nao_confirmado', conferir_desde = now(),
             detalhe = detalhe || jsonb_build_object('resposta', left(p_resumo, 300)) WHERE id = i.id;
      v_aviso := '🔎 Indicação para conferir: o pagamento de ' || COALESCE(rx_central_nome(b), i.indicado) || ' (' || i.indicado || ') está '
        || COALESCE(NULLIF(v_status, ''), 'sem estado') || ' no Asaas. Veja em Financeiro › "Ver as indicações".';
    END IF;
  ELSIF p.tipo = 'indicacao_mes_conferir' THEN
    IF i.estado <> 'usando' THEN RETURN ''; END IF;
    IF p_ok AND NOT v_apagada AND v_status = 'PENDING' THEN
      -- Ainda pendente: o DELETE (R-3: GET logo antes).
      IF NOT rx_indicacao_pedido(i.id, i.quem_indicou, 'indicacao_mes', 'DELETE', i.cobranca_alvo) THEN
        UPDATE indicacoes SET estado = 'mes_ganho', cobranca_alvo = '' WHERE id = i.id;
      END IF;
    ELSIF p_ok THEN
      -- Já paga ou mudou: pula esta e pega a seguinte na próxima rodada.
      UPDATE indicacoes SET estado = 'mes_ganho', puladas = array_append(puladas, cobranca_alvo), cobranca_alvo = '' WHERE id = i.id;
    ELSE
      UPDATE indicacoes SET estado = 'mes_ganho', cobranca_alvo = '' WHERE id = i.id;
    END IF;
  ELSIF p.tipo = 'indicacao_mes' THEN
    IF i.estado <> 'usando' THEN RETURN ''; END IF;
    v_alvo := i.detalhe->'alvo';
    IF p_ok THEN
      UPDATE indicacoes SET estado = 'mes_usado', mes_usado_em = now(), cobranca_removida = cobranca_alvo, cobranca_alvo = '',
             vencimento_removido = CASE WHEN COALESCE(v_alvo->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN (v_alvo->>'vencimento')::date END
       WHERE id = i.id;
      v_aviso := '💳 Indicação: o mês grátis de ' || COALESCE(rx_central_nome(a), i.quem_indicou) || ' (' || i.quem_indicou || ') foi usado: a cobrança de '
        || COALESCE(to_char((v_alvo->>'vencimento')::date, 'DD/MM/YYYY'), '?') || ' saiu do Asaas.';
    ELSE
      -- A cobrança recusada fica entre as puladas: depois do "Vale", a rodada escolhe a seguinte, sem tentar a mesma todo dia.
      UPDATE indicacoes SET estado = 'conferir', motivo = 'remover_recusado', conferir_desde = now(),
             puladas = CASE WHEN cobranca_alvo <> '' AND NOT (cobranca_alvo = ANY (puladas)) THEN array_append(puladas, cobranca_alvo) ELSE puladas END,
             cobranca_alvo = '',
             detalhe = detalhe || jsonb_build_object('resposta', left(COALESCE(p_resumo, ''), 300)) WHERE id = i.id;
      v_aviso := '⚠️ Indicação: o Asaas recusou tirar a cobrança do mês grátis de ' || COALESCE(rx_central_nome(a), i.quem_indicou) || ' (' || i.quem_indicou
        || '). O mês continua ganho; veja em Financeiro › "Ver as indicações".';
    END IF;
  END IF;
  RETURN v_aviso;
END $$;
COMMENT ON FUNCTION rx_indicacao_pedido_resultado(central_pedidos_asaas, boolean, text) IS 'O que cada resposta do Asaas faz com a indicação (sql/148): os 15% gravados ou para conferir; o mês ganho, o estorno; a mensalidade removida ou pulada. Devolve o aviso à equipe.';

DO $$
BEGIN
  IF to_regprocedure('rx_asaas_pedido_resultado_ind(bigint, boolean, text, jsonb)') IS NULL THEN
    ALTER FUNCTION rx_asaas_pedido_resultado(bigint, boolean, text, jsonb) RENAME TO rx_asaas_pedido_resultado_ind;
  END IF;
END $$;
COMMENT ON FUNCTION rx_asaas_pedido_resultado_ind(bigint, boolean, text, jsonb) IS 'O resultado dos pedidos ao Asaas até o sql/147 (sem mudança, com outro nome desde o sql/148): a rx_asaas_pedido_resultado parte dele.';

CREATE OR REPLACE FUNCTION rx_asaas_pedido_resultado(p_id bigint, p_ok boolean, p_resumo text, p_cobrancas jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p central_pedidos_asaas; v_aviso text;
BEGIN
  SELECT * INTO p FROM central_pedidos_asaas WHERE id = p_id FOR UPDATE;
  IF NOT FOUND OR p.tipo NOT IN ('desconto_primeira', 'indicacao_conferir', 'indicacao_mes_conferir', 'indicacao_mes') THEN
    RETURN rx_asaas_pedido_resultado_ind(p_id, p_ok, p_resumo, p_cobrancas);
  END IF;
  IF p.status <> 'enviando' THEN RETURN jsonb_build_object('aviso_equipe', ''); END IF;
  UPDATE central_pedidos_asaas SET status = CASE WHEN p_ok THEN 'feito' ELSE 'falhou' END, feito_em = now(),
         resposta = left(COALESCE(p_resumo, ''), 300) WHERE id = p_id;
  v_aviso := rx_indicacao_pedido_resultado(p, p_ok, p_resumo);
  PERFORM rx_central_registrar('pedido_asaas_' || CASE WHEN p_ok THEN 'feito' ELSE 'falhou' END,
    jsonb_build_object('cliente_id', p.cliente_id, 'pedido_id', p.id, 'tipo', p.tipo), '', '31', NULL);
  -- O aviso vai também para a Central (Avisos › Financeiro) e para o 31 mandar ao /notificar, como os outros pedidos.
  RETURN jsonb_build_object('aviso_equipe', COALESCE(v_aviso, ''));
END $$;
COMMENT ON FUNCTION rx_asaas_pedido_resultado(bigint, boolean, text, jsonb) IS 'O resultado de um pedido ao Asaas: os 4 tipos da indicação pela rx_indicacao_pedido_resultado (sql/148); os outros, como antes (rx_asaas_pedido_resultado_ind).';

COMMENT ON COLUMN indicacoes.motivo IS 'Por que foi para conferir ou não valeu: mesmo_documento, mesmo_whatsapp, mesmo_email, mesmo_asaas, desconto_recusado, pago_sem_desconto, asaas_sem_resposta, pagamento_nao_confirmado, remover_recusado, pix_combinado, anual_a_vista (sql/148), teste_sem_pagamento, desistiu, estorno ou jean.';
