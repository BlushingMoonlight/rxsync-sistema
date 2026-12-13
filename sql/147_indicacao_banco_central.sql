SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/147 · O programa de indicação, parte 1: o banco e a Central, tudo desligado (DEC-297; o desenho aprovado pelo Jean
-- em 07/12/2026 é o docs/front/indicacao.md, com as respostas às Q-IND-1 a Q-IND-19; a DEC-287 propôs).
-- O que é:
--   1) a tabela indicacoes (quem indicou quem, o estado, o desconto de 15% e o mês grátis), guardada 5 anos depois do fim
--      do contrato de quem indicou (Q-IND-12);
--   2) no cadastro, o código de quem indica (indicacao_codigo: 6 letras e números sem 0, O, 1 e I, sorteado no banco e
--      único, Q-IND-17) e o código com que o lead chegou (indicacao_recebida, Q-IND-16: fica o primeiro). O código nasce
--      sozinho (gatilho) quando a clínica passa a poder indicar (Q-IND-6: já pagou a primeira mensalidade, não interna,
--      não cancelada nem suspensa; a do Pix combinado pode), e as que já podem ganham o código aqui;
--   3) a chave indicacao_ligada na central_config, desligada e só por SQL: sem ela, o painel não mostra o link, o 20 ignora o
--      código e o 30 e o 31 não dão desconto nem mês. Ligar é outro PR, depois do aviso de 30 dias dos Termos v13;
--   4) a conferência de autoindicação (rx_indicacao_bate: o mesmo CPF ou CNPJ, WhatsApp, e-mail ou cliente do Asaas, sem o
--      IP, Q-IND-18) e o índice único parcial da fila central_pedidos_asaas para os pedidos da indicação (R-5);
--   5) a Central (rx_central_indicacoes, pelo 04): a lista de Financeiro › "Ver as indicações" com os filtros Para conferir, Em
--      andamento, Meses ganhos e Não valeram; a indicação; o "Vale" e o "Não vale" (nível 1, com o motivo), que só o Jean
--      dá (Q-IND-1), com o desfazer até a primeira cobrança do indicado ser paga; o Hoje ("N indicações para conferir"), o
--      bloco Indicações do Financeiro e o bloco Indicação da ficha › Cobrança.
-- Quem usa: o workflow 04 (a Central); os sql/148 (o 30 e o 31) e sql/149 (o 20 e o 24) partem daqui.
-- Pode rodar de novo: sim (IF NOT EXISTS, ON CONFLICT DO NOTHING, CREATE OR REPLACE e a troca de nome feita uma vez só).
-- =====================================================================================================================

-- ============================================================ 1) a tabela
CREATE TABLE IF NOT EXISTS indicacoes (
  id bigserial PRIMARY KEY,
  quem_indicou text NOT NULL,
  indicado text NOT NULL,
  codigo text NOT NULL DEFAULT '',
  estado text NOT NULL DEFAULT 'em_teste'
    CHECK (estado IN ('em_teste', 'conferir', 'pagou', 'mes_ganho', 'usando', 'mes_usado', 'nao_valeu')),
  motivo text NOT NULL DEFAULT '',
  detalhe jsonb NOT NULL DEFAULT '{}'::jsonb,
  criada_em timestamptz NOT NULL DEFAULT now(),
  conferir_desde timestamptz,
  valor_primeira numeric(12,2),
  desconto_valor numeric(12,2),
  cobranca_id text NOT NULL DEFAULT '',
  pago_em timestamptz,
  pagamento_id text NOT NULL DEFAULT '',
  libera_em date,
  mes_ganho_em timestamptz,
  cobranca_alvo text NOT NULL DEFAULT '',
  puladas text[] NOT NULL DEFAULT '{}',
  mes_usado_em timestamptz,
  cobranca_removida text NOT NULL DEFAULT '',
  vencimento_removido date,
  conferida_por text NOT NULL DEFAULT '',
  conferida_em timestamptz,
  decisao text NOT NULL DEFAULT '' CHECK (decisao IN ('', 'vale', 'nao_vale')),
  decisao_motivo text NOT NULL DEFAULT '',
  CONSTRAINT indicacoes_indicado_uk UNIQUE (indicado),
  CONSTRAINT indicacoes_nao_a_si_mesma CHECK (quem_indicou <> indicado)
);
COMMENT ON TABLE indicacoes IS 'O programa de indicação (sql/147, DEC-297): uma linha por clínica indicada (uma indicação por indicado). Fica 5 anos depois do fim do contrato de quem indicou (Q-IND-12). O desconto e o mês grátis só saem daqui, por workflow do RXSync.';
COMMENT ON COLUMN indicacoes.id IS 'O número da indicação (a Central abre por ele).';
COMMENT ON COLUMN indicacoes.quem_indicou IS 'O cliente_id da clínica que indicou (a dona do código).';
COMMENT ON COLUMN indicacoes.indicado IS 'O cliente_id da clínica que criou a conta pelo link (única: uma indicação por clínica).';
COMMENT ON COLUMN indicacoes.codigo IS 'O código usado no link (cópia do cadastro.indicacao_codigo de quem indicou naquele dia).';
COMMENT ON COLUMN indicacoes.estado IS 'em_teste, conferir (só o Jean tira daqui), pagou (esperando os 7 dias), mes_ganho, usando (o pedido de remover a cobrança está na fila), mes_usado ou nao_valeu.';
COMMENT ON COLUMN indicacoes.motivo IS 'Por que foi para conferir ou não valeu: mesmo_documento, mesmo_whatsapp, mesmo_email, mesmo_asaas, desconto_recusado, asaas_sem_resposta, pagamento_nao_confirmado, remover_recusado, pix_combinado, teste_sem_pagamento, desistiu, estorno ou jean.';
COMMENT ON COLUMN indicacoes.detalhe IS 'O que bate com quem indicou (bate) e a última resposta do Asaas (resumo, sem dado pessoal).';
COMMENT ON COLUMN indicacoes.criada_em IS 'Quando a conta do indicado foi confirmada pelo código do e-mail.';
COMMENT ON COLUMN indicacoes.conferir_desde IS 'Desde quando está para conferir (a lista mostra o mais antigo primeiro).';
COMMENT ON COLUMN indicacoes.valor_primeira IS 'O valor da primeira mensalidade do indicado com os 15% (85%; no anual à vista, a anuidade menos 15% de 1/12). Nunca vai para o cadastro.asaas_valor.';
COMMENT ON COLUMN indicacoes.desconto_valor IS 'Quanto o desconto tirou da primeira mensalidade, gravado quando o Asaas aceitou a mudança (uma vez só, R-5a).';
COMMENT ON COLUMN indicacoes.cobranca_id IS 'O id no Asaas da primeira cobrança da assinatura do indicado (a que leva os 15%).';
COMMENT ON COLUMN indicacoes.pago_em IS 'Quando o indicado pagou a primeira mensalidade (o 30, ao marcar Pago).';
COMMENT ON COLUMN indicacoes.pagamento_id IS 'O id no Asaas desse pagamento (o 31 confere estorno e chargeback por ele antes de dar o mês).';
COMMENT ON COLUMN indicacoes.libera_em IS 'O dia em que o mês grátis pode nascer: o pagamento mais 7 dias para desistir (Q-IND-2).';
COMMENT ON COLUMN indicacoes.mes_ganho_em IS 'Quando o mês grátis de quem indicou nasceu.';
COMMENT ON COLUMN indicacoes.cobranca_alvo IS 'A cobrança de quem indicou que o 31 está conferindo ou removendo (estado usando).';
COMMENT ON COLUMN indicacoes.puladas IS 'As cobranças que não serviam mais na hora (já pagas ou mudadas), para o 31 pegar a seguinte.';
COMMENT ON COLUMN indicacoes.mes_usado_em IS 'Quando a cobrança de quem indicou foi removida (ou, no anual à vista, adiada um mês).';
COMMENT ON COLUMN indicacoes.cobranca_removida IS 'O id no Asaas da cobrança removida (ou adiada), para a ficha e para restaurar só por pedido do Jean (Q-IND-14).';
COMMENT ON COLUMN indicacoes.vencimento_removido IS 'O vencimento da cobrança removida (a que não saiu).';
COMMENT ON COLUMN indicacoes.conferida_por IS 'Quem decidiu na Central (jean); vazio enquanto ninguém decidiu.';
COMMENT ON COLUMN indicacoes.conferida_em IS 'Quando o Jean decidiu.';
COMMENT ON COLUMN indicacoes.decisao IS 'A decisão do Jean: vale ou nao_vale (vazio sem decisão).';
COMMENT ON COLUMN indicacoes.decisao_motivo IS 'O motivo que o Jean escreveu (nível 1, obrigatório).';
CREATE INDEX IF NOT EXISTS indicacoes_quem_ix ON indicacoes (quem_indicou, estado);
CREATE INDEX IF NOT EXISTS indicacoes_estado_ix ON indicacoes (estado, libera_em);

-- ============================================================ 2) os códigos no cadastro
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS indicacao_codigo text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS indicacao_recebida text NOT NULL DEFAULT '';
COMMENT ON COLUMN cadastro.indicacao_codigo IS 'O código de indicação da clínica (6 letras e números sem 0, O, 1 e I, sorteado no banco, único; sql/147). Nasce quando ela pode indicar (já pagou, não interna, não cancelada nem suspensa).';
COMMENT ON COLUMN cadastro.indicacao_recebida IS 'O código com que o lead chegou pelo link (o 20, conta_pedir; fica o primeiro, Q-IND-16). Só vira indicação no conta_confirmar (sql/149).';
CREATE UNIQUE INDEX IF NOT EXISTS cadastro_indicacao_codigo_uk ON cadastro (indicacao_codigo) WHERE indicacao_codigo <> '';

-- Quem pode indicar (Q-IND-6): já pagou a primeira mensalidade (ou paga pelo Pix combinado e está em contrato), não
-- interna, não cancelada (nem com o cancelamento agendado), não suspensa.
CREATE OR REPLACE FUNCTION rx_indicacao_pode_indicar(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
     AND btrim(COALESCE(c.status, '')) NOT IN ('', 'Lead sem aceite', 'Teste encerrado', 'Suspenso', 'Cancelado', 'Dados apagados', 'Excluir agora')
     AND btrim(COALESCE(c.cancelar_em, '')) = ''
     AND (btrim(COALESCE(c.asaas_ultimo_pagamento, '')) <> ''
          OR (upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM'
              AND btrim(COALESCE(c.status, '')) IN ('Ativo', 'Pago', 'Aguardando dados', 'Em implantação', 'Atrasado', 'Congelado')))
$$;
COMMENT ON FUNCTION rx_indicacao_pode_indicar(cadastro) IS 'A clínica pode indicar? (Q-IND-6, sql/147): já pagou a primeira mensalidade (ou Pix combinado em contrato), não interna, não cancelada nem suspensa.';

-- O sorteio: 6 de 32 sinais (sem 0, O, 1 e I), conferido contra os que já existem.
CREATE OR REPLACE FUNCTION rx_indicacao_codigo_sortear() RETURNS text LANGUAGE plpgsql AS $$
DECLARE a constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; b bytea; v text; i int;
BEGIN
  LOOP
    b := gen_random_bytes(6); v := '';
    FOR i IN 0..5 LOOP v := v || substr(a, (get_byte(b, i) % 32) + 1, 1); END LOOP;
    EXIT WHEN NOT EXISTS (SELECT 1 FROM cadastro WHERE indicacao_codigo = v);
  END LOOP;
  RETURN v;
END $$;
COMMENT ON FUNCTION rx_indicacao_codigo_sortear() IS 'Sorteia um código de indicação de 6 sinais (sem 0, O, 1 e I) que nenhuma clínica tem (sql/147, Q-IND-17).';

-- O código nasce sozinho quando a clínica passa a poder indicar (o 30 marca o pagamento; a Central recebe em dinheiro).
CREATE OR REPLACE FUNCTION rx_indicacao_codigo_gatilho() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(NEW.indicacao_codigo, '') = '' AND rx_indicacao_pode_indicar(NEW) THEN
    NEW.indicacao_codigo := rx_indicacao_codigo_sortear();
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_indicacao_codigo_gatilho() IS 'Gatilho do cadastro (sql/147): dá o código de indicação à clínica que passa a poder indicar; o código nunca muda depois.';
DROP TRIGGER IF EXISTS cadastro_indicacao_codigo_trg ON cadastro;
CREATE TRIGGER cadastro_indicacao_codigo_trg BEFORE INSERT OR UPDATE ON cadastro
  FOR EACH ROW WHEN (COALESCE(NEW.indicacao_codigo, '') = '') EXECUTE FUNCTION rx_indicacao_codigo_gatilho();
-- As que já podem indicar ganham o código agora (o gatilho sorteia ao tocar a linha).
UPDATE cadastro c SET indicacao_codigo = '' WHERE c.indicacao_codigo = '' AND rx_indicacao_pode_indicar(c);

-- ============================================================ 3) a chave (desligada; só por SQL)
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('indicacao_ligada', 'NAO', 'Programa de indicação (DEC-297): o link no painel, o código no contratar, os 15% e o mês grátis. Nasce desligado; liga por um PR próprio, depois do aviso de 30 dias dos Termos v13 (sql/147)', 4, true)
ON CONFLICT (chave) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_indicacao_ligada() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE(rx_central_cfg('indicacao_ligada'), 'NAO') = 'SIM'
$$;
COMMENT ON FUNCTION rx_indicacao_ligada() IS 'O programa de indicação está ligado? (a chave indicacao_ligada, só por SQL; sql/147).';

-- ============================================================ 4) a autoindicação e a fila
-- O que bate entre quem indicou e o indicado (Q-IND-1 e Q-IND-18): o CPF ou CNPJ, o WhatsApp, o e-mail e o cliente do
-- Asaas. O IP não é usado. Devolve só verdadeiro ou falso de cada um (nenhum dado pessoal).
CREATE OR REPLACE FUNCTION rx_indicacao_bate(a cadastro, b cadastro) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH d AS (
    SELECT ARRAY(SELECT x FROM unnest(ARRAY[regexp_replace(COALESCE(a.cnpj, ''), '\D', '', 'g'), regexp_replace(COALESCE(a.representante_cpf, ''), '\D', '', 'g')]) x WHERE length(x) >= 11) AS doc_a,
           ARRAY(SELECT x FROM unnest(ARRAY[regexp_replace(COALESCE(b.cnpj, ''), '\D', '', 'g'), regexp_replace(COALESCE(b.representante_cpf, ''), '\D', '', 'g')]) x WHERE length(x) >= 11) AS doc_b,
           ARRAY(SELECT x FROM unnest(ARRAY[rx_maria_telefone(a.telefone), rx_maria_telefone(a.numero_whatsapp), rx_maria_telefone(a.dono_whatsapp)]) x WHERE length(x) >= 12) AS tel_a,
           ARRAY(SELECT x FROM unnest(ARRAY[rx_maria_telefone(b.telefone), rx_maria_telefone(b.numero_whatsapp), rx_maria_telefone(b.dono_whatsapp)]) x WHERE length(x) >= 12) AS tel_b
  )
  SELECT jsonb_build_object(
    'documento', d.doc_a && d.doc_b,
    'whatsapp', d.tel_a && d.tel_b,
    'email', lower(btrim(COALESCE(a.email, ''))) <> '' AND lower(btrim(COALESCE(a.email, ''))) = lower(btrim(COALESCE(b.email, ''))),
    'asaas', btrim(COALESCE(a.asaas_cliente_id, '')) <> '' AND btrim(a.asaas_cliente_id) = btrim(COALESCE(b.asaas_cliente_id, '')))
  FROM d
$$;
COMMENT ON FUNCTION rx_indicacao_bate(cadastro, cadastro) IS 'Autoindicação (sql/147, Q-IND-1 e Q-IND-18): o que bate entre duas clínicas (documento, whatsapp, email, asaas), só verdadeiro ou falso; sem o IP.';

-- O primeiro motivo de conferir pelo que bate (a ordem da prancheta: o documento, o WhatsApp, o e-mail e o Asaas).
CREATE OR REPLACE FUNCTION rx_indicacao_motivo_bate(p jsonb) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN (p->>'documento')::boolean THEN 'mesmo_documento' WHEN (p->>'whatsapp')::boolean THEN 'mesmo_whatsapp'
              WHEN (p->>'email')::boolean THEN 'mesmo_email' WHEN (p->>'asaas')::boolean THEN 'mesmo_asaas' END
$$;
COMMENT ON FUNCTION rx_indicacao_motivo_bate(jsonb) IS 'O motivo de conferir a partir do que bate (sql/147); nulo quando nada bate.';

-- Um pedido da indicação por cobrança (R-5): duas indicações no mesmo dia nunca pedem a mesma cobrança. Só os tipos da
-- indicação, para não esbarrar nos pedidos que já estão na fila.
CREATE UNIQUE INDEX IF NOT EXISTS central_pedidos_asaas_indicacao_uk ON central_pedidos_asaas (caminho)
  WHERE status IN ('pendente', 'enviando') AND tipo IN ('desconto_primeira', 'indicacao_conferir', 'indicacao_mes_conferir', 'indicacao_mes');

-- ============================================================ 5) a Central
-- Uma indicação no formato da Central. O nome de cada clínica é o da Central (o Jean vê tudo; o painel, não).
CREATE OR REPLACE FUNCTION rx_indicacao_item(i indicacoes) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', i.id, 'estado', i.estado, 'motivo', i.motivo, 'codigo', i.codigo, 'criada_em', i.criada_em,
    'conferir_desde', i.conferir_desde, 'pago_em', i.pago_em, 'libera_em', i.libera_em, 'valor_primeira', i.valor_primeira,
    'desconto_valor', i.desconto_valor, 'mes_ganho_em', i.mes_ganho_em, 'mes_usado_em', i.mes_usado_em,
    'cobranca_removida', NULLIF(i.cobranca_removida, ''), 'vencimento_removido', i.vencimento_removido, 'decisao', NULLIF(i.decisao, ''),
    'decisao_motivo', NULLIF(i.decisao_motivo, ''), 'conferida_em', i.conferida_em, 'bate', COALESCE(i.detalhe->'bate', '{}'),
    'resposta_asaas', i.detalhe->>'resposta',
    'quem', (SELECT jsonb_build_object('cliente_id', q.cliente_id, 'nome', rx_central_nome(q), 'status', btrim(q.status),
                                       'go_live', rx_central_dia(q.data_golive))
               FROM cadastro q WHERE q.cliente_id = i.quem_indicou ORDER BY q.row_number LIMIT 1),
    'indicado', (SELECT jsonb_build_object('cliente_id', x.cliente_id, 'nome', rx_central_nome(x), 'status', btrim(x.status),
                                           'fim_teste', rx_central_dia(x.trial_fim))
                   FROM cadastro x WHERE x.cliente_id = i.indicado ORDER BY x.row_number LIMIT 1))
$$;
COMMENT ON FUNCTION rx_indicacao_item(indicacoes) IS 'Uma indicação no formato da Central (sql/147).';

-- O estado a que a indicação volta depois do "Vale": o mais adiantado que ela já alcançou.
CREATE OR REPLACE FUNCTION rx_indicacao_estado_vale(i indicacoes) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN i.mes_usado_em IS NOT NULL THEN 'mes_usado' WHEN i.mes_ganho_em IS NOT NULL THEN 'mes_ganho'
              WHEN i.pago_em IS NOT NULL THEN 'pagou' ELSE 'em_teste' END
$$;
COMMENT ON FUNCTION rx_indicacao_estado_vale(indicacoes) IS 'Depois do "Vale" do Jean, a indicação volta ao ponto que já alcançou (sql/147).';

CREATE OR REPLACE FUNCTION rx_central_indicacoes(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        v_visao text; v_cli text; r jsonb; i indicacoes; v_id bigint; v_reg bigint; rg record; v_motivo text; v_valor text; v_novo text;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF rx_central_cfg('tela_dinheiro') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_dinheiro', 'mensagem', 'Esta tela está desligada.'));
  END IF;

  IF p_acao = 'indicacoes' THEN
    v_visao := CASE WHEN d->>'visao' IN ('andamento', 'ganhos', 'nao_valeram') OR (d->>'visao' = 'todas' AND NULLIF(btrim(COALESCE(d->>'cliente_id', '')), '') IS NOT NULL) THEN d->>'visao' ELSE 'conferir' END;
    v_cli := NULLIF(btrim(COALESCE(d->>'cliente_id', '')), '');
    WITH x AS MATERIALIZED (
      SELECT * FROM indicacoes WHERE v_cli IS NULL OR quem_indicou = v_cli OR indicado = v_cli
    ), y AS (
      SELECT x.*, CASE WHEN x.estado = 'conferir' THEN 'conferir' WHEN x.estado IN ('em_teste', 'pagou') THEN 'andamento'
                       WHEN x.estado IN ('mes_ganho', 'usando', 'mes_usado') THEN 'ganhos' ELSE 'nao_valeram' END AS visao
        FROM x
    )
    SELECT jsonb_build_object('visao', v_visao, 'cliente_id', v_cli, 'ligada', rx_indicacao_ligada(),
      'cliente_nome', (SELECT rx_central_nome(c) FROM cadastro c WHERE c.cliente_id = v_cli ORDER BY c.row_number LIMIT 1),
      'contagem', jsonb_build_object('conferir', (SELECT count(*) FROM y WHERE y.visao = 'conferir'), 'andamento', (SELECT count(*) FROM y WHERE y.visao = 'andamento'),
                                     'ganhos', (SELECT count(*) FROM y WHERE y.visao = 'ganhos'), 'nao_valeram', (SELECT count(*) FROM y WHERE y.visao = 'nao_valeram')),
      'indicacoes', COALESCE((SELECT jsonb_agg(rx_indicacao_item(t) ORDER BY o.ordem) FROM (
          SELECT y.id, row_number() OVER (ORDER BY CASE WHEN v_visao = 'conferir' THEN COALESCE(y.conferir_desde, y.criada_em) END ASC,
                                                   COALESCE(y.mes_ganho_em, y.pago_em, y.criada_em) DESC) AS ordem
            FROM y WHERE y.visao = v_visao OR v_visao = 'todas' ORDER BY ordem LIMIT 100) o JOIN indicacoes t ON t.id = o.id), '[]'))
      INTO r;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  IF p_acao = 'indicacao' THEN
    SELECT * INTO i FROM indicacoes WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
    IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta indicação não existe.')); END IF;
    r := rx_indicacao_item(i) || jsonb_build_object(
      'pode_desfazer', i.decisao <> '' AND i.pago_em IS NULL AND i.desconto_valor IS NULL,
      'registro_id', CASE WHEN i.decisao <> '' THEN (SELECT max(g.id) FROM central_registro g
                                                      WHERE g.evento = 'indicacao_marcada' AND g.detalhe->>'indicacao_id' = i.id::text) END,
      -- A linha do tempo: o que aconteceu, as decisões do Jean (as desfeitas não aparecem) e os pedidos ao Asaas.
      'linha', (SELECT COALESCE(jsonb_agg(t.x ORDER BY t.quando DESC), '[]') FROM (
          SELECT i.criada_em AS quando, jsonb_build_object('quando', i.criada_em, 'tipo', 'conta') AS x
          UNION ALL SELECT i.pago_em, jsonb_build_object('quando', i.pago_em, 'tipo', 'pagou', 'valor', i.valor_primeira) WHERE i.pago_em IS NOT NULL
          UNION ALL SELECT i.mes_ganho_em, jsonb_build_object('quando', i.mes_ganho_em, 'tipo', 'mes_ganho') WHERE i.mes_ganho_em IS NOT NULL
          UNION ALL SELECT i.mes_usado_em, jsonb_build_object('quando', i.mes_usado_em, 'tipo', 'mes_usado', 'vencimento', i.vencimento_removido) WHERE i.mes_usado_em IS NOT NULL
          UNION ALL SELECT g.quando, jsonb_build_object('quando', g.quando, 'tipo', 'decisao_' || (g.detalhe->>'decisao'), 'motivo', g.detalhe->>'motivo')
            FROM central_registro g WHERE g.evento = 'indicacao_marcada' AND g.desfeito_em IS NULL AND g.detalhe->>'indicacao_id' = i.id::text
          UNION ALL SELECT p.criado_em, jsonb_build_object('quando', p.criado_em, 'tipo', 'asaas_' || p.tipo, 'status', p.status)
            FROM central_pedidos_asaas p WHERE p.tipo IN ('desconto_primeira', 'indicacao_mes') AND p.efeito->>'indicacao_id' = i.id::text) t));
    PERFORM rx_central_registrar('viu_indicacao', jsonb_build_object('indicacao_id', i.id), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  -- "Vale" ou "Não vale" (Q-IND-1): só o Jean, nível 1, com o motivo. "Para conferir" nunca vira "Não valeu" sozinha.
  IF p_acao = 'indicacao_marcar' THEN
    SELECT * INTO i FROM indicacoes WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END FOR UPDATE;
    IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta indicação não existe.')); END IF;
    v_valor := d->>'valor';
    IF v_valor IS NULL OR v_valor NOT IN ('vale', 'nao_vale') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha "Vale" ou "Não vale".'));
    END IF;
    v_motivo := btrim(COALESCE(d->>'motivo', ''));
    IF length(v_motivo) < 5 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo (fica no registro).'));
    END IF;
    IF i.estado <> 'conferir' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta indicação não está para conferir.'));
    END IF;
    v_novo := CASE WHEN v_valor = 'vale' THEN rx_indicacao_estado_vale(i) ELSE 'nao_valeu' END;
    IF v_valor = 'nao_vale' AND i.mes_usado_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O mês grátis já foi usado: a cobrança removida só volta por um pedido seu ao Asaas (Q-IND-14).'));
    END IF;
    UPDATE indicacoes SET estado = v_novo, decisao = v_valor, decisao_motivo = left(v_motivo, 300), conferida_por = 'jean', conferida_em = now(),
           motivo = CASE WHEN v_valor = 'nao_vale' THEN 'jean' ELSE motivo END,
           detalhe = detalhe || jsonb_build_object('antes', jsonb_build_object('estado', i.estado, 'motivo', i.motivo, 'conferir_desde', i.conferir_desde)),
           conferir_desde = NULL,
           -- O "Vale" com o pagamento já feito libera o mês 7 dias depois do pagamento, como na regra.
           libera_em = CASE WHEN v_valor = 'vale' AND i.pago_em IS NOT NULL AND i.libera_em IS NULL
                            THEN ((i.pago_em AT TIME ZONE 'America/Sao_Paulo')::date + 7) ELSE i.libera_em END
     WHERE id = i.id;
    v_reg := rx_central_registrar('indicacao_marcada', jsonb_build_object('indicacao_id', i.id, 'decisao', v_valor, 'motivo', left(v_motivo, 300)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_reg,
      'pode_desfazer', i.pago_em IS NULL AND i.desconto_valor IS NULL,
      'mensagem', CASE WHEN v_valor = 'vale' THEN 'A indicação vale.' ELSE 'A indicação não vale.' END));
  END IF;

  -- O desfazer da decisão: até a primeira cobrança do indicado ser paga (e antes de um desconto já aplicado no Asaas).
  IF p_acao = 'desfazer' THEN
    SELECT * INTO rg FROM central_registro WHERE id = NULLIF(d->>'registro_id', '')::bigint AND evento = 'indicacao_marcada';
    IF NOT FOUND OR rg.desfeito_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não há o que desfazer.'));
    END IF;
    SELECT * INTO i FROM indicacoes WHERE id = (rg.detalhe->>'indicacao_id')::bigint FOR UPDATE;
    IF NOT FOUND OR i.decisao = '' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não há o que desfazer.'));
    END IF;
    IF i.pago_em IS NOT NULL OR i.desconto_valor IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não dá mais para desfazer: a primeira cobrança já mudou ou foi paga.'));
    END IF;
    -- O pedido de desconto que o "Vale" pôs na fila e ainda não saiu fica sem efeito.
    UPDATE central_pedidos_asaas SET status = 'falhou', feito_em = now(), resposta = 'desfeito na Central'
     WHERE status = 'pendente' AND tipo = 'desconto_primeira' AND efeito->>'indicacao_id' = i.id::text;
    UPDATE indicacoes SET estado = 'conferir', decisao = '', decisao_motivo = '', conferida_por = '', conferida_em = NULL,
           motivo = COALESCE(detalhe->'antes'->>'motivo', motivo),
           conferir_desde = COALESCE((detalhe->'antes'->>'conferir_desde')::timestamptz, now())
     WHERE id = i.id;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    PERFORM rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Desfeito. A indicação voltou para conferir.'));
  END IF;

  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'aviso_equipe', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
COMMENT ON FUNCTION rx_central_indicacoes(text, text, jsonb, text, text) IS 'Financeiro › "Ver as indicações" da Central (sql/147, DEC-297): indicacoes (a lista de um filtro, com as contagens; cliente_id filtra por uma clínica), indicacao (uma, com a linha do tempo), indicacao_marcar ("Vale" ou "Não vale", nível 1, com o motivo) e o desfazer dela até a primeira cobrança do indicado ser paga. O workflow 04 manda para cá.';

-- O resumo do Financeiro e da ficha.
CREATE OR REPLACE FUNCTION rx_indicacao_resumo() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('ligada', rx_indicacao_ligada(),
    'conferir', (SELECT count(*) FROM indicacoes WHERE estado = 'conferir'),
    'esperando', (SELECT count(*) FROM indicacoes WHERE estado = 'pagou'),
    'em_teste', (SELECT count(*) FROM indicacoes WHERE estado = 'em_teste'),
    'meses_a_usar', (SELECT count(*) FROM indicacoes WHERE estado IN ('mes_ganho', 'usando')),
    'clinicas_a_usar', (SELECT count(DISTINCT quem_indicou) FROM indicacoes WHERE estado IN ('mes_ganho', 'usando')),
    'descontos_mes', (SELECT COALESCE(sum(desconto_valor), 0)::numeric(12,2) FROM indicacoes
                        WHERE desconto_valor IS NOT NULL AND pago_em >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo') AT TIME ZONE 'America/Sao_Paulo'),
    'descontos_mes_n', (SELECT count(*) FROM indicacoes
                          WHERE desconto_valor IS NOT NULL AND pago_em >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo') AT TIME ZONE 'America/Sao_Paulo'),
    'total', (SELECT count(*) FROM indicacoes))
$$;
COMMENT ON FUNCTION rx_indicacao_resumo() IS 'O bloco Indicações do Financeiro da Central (sql/147): para conferir, esperando os 7 dias, meses a usar e os descontos do mês.';

CREATE OR REPLACE FUNCTION rx_indicacao_da_clinica(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('ligada', rx_indicacao_ligada(),
    'codigo', NULLIF((SELECT c.indicacao_codigo FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), ''),
    'pode_indicar', COALESCE((SELECT rx_indicacao_pode_indicar(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), false),
    'indicada_por', (SELECT jsonb_build_object('id', i.id, 'cliente_id', i.quem_indicou, 'nome', (SELECT rx_central_nome(q) FROM cadastro q WHERE q.cliente_id = i.quem_indicou ORDER BY q.row_number LIMIT 1),
                                              'estado', i.estado, 'desconto_valor', i.desconto_valor)
                       FROM indicacoes i WHERE i.indicado = p_cliente),
    'indicou', (SELECT jsonb_build_object('total', count(*), 'pagaram', count(*) FILTER (WHERE pago_em IS NOT NULL AND estado <> 'nao_valeu'),
                                          'em_teste', count(*) FILTER (WHERE estado = 'em_teste'), 'conferir', count(*) FILTER (WHERE estado = 'conferir'),
                                          'nao_valeram', count(*) FILTER (WHERE estado = 'nao_valeu'))
                  FROM indicacoes WHERE quem_indicou = p_cliente),
    'meses', (SELECT jsonb_build_object('ganhos', count(*) FILTER (WHERE mes_ganho_em IS NOT NULL),
                                        'usados', COALESCE(jsonb_agg(jsonb_build_object('vencimento', vencimento_removido, 'cobranca', cobranca_removida) ORDER BY vencimento_removido)
                                                             FILTER (WHERE estado = 'mes_usado'), '[]'),
                                        'a_usar', count(*) FILTER (WHERE estado IN ('mes_ganho', 'usando')),
                                        'na_fila', COALESCE(jsonb_agg(cobranca_alvo) FILTER (WHERE estado = 'usando' AND cobranca_alvo <> ''), '[]'))
                FROM indicacoes WHERE quem_indicou = p_cliente))
$$;
COMMENT ON FUNCTION rx_indicacao_da_clinica(text) IS 'O bloco Indicação da ficha › Cobrança da Central (sql/147): quem a indicou, o código dela, quem ela indicou e os meses grátis.';

-- O Hoje: "N indicações para conferir" (atenção), com a mais antiga para o toque.
CREATE OR REPLACE FUNCTION rx_central_tela_inicio_indicacoes() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_central_cfg('tela_dinheiro') <> 'SIM' THEN '{}'::jsonb ELSE jsonb_build_object(
    'indicacoes_conferir', (SELECT count(*) FROM indicacoes WHERE estado = 'conferir'),
    'indicacao_mais_antiga', (SELECT rx_indicacao_item(i) FROM indicacoes i WHERE i.estado = 'conferir'
                                ORDER BY COALESCE(i.conferir_desde, i.criada_em) LIMIT 1)) END
$$;
COMMENT ON FUNCTION rx_central_tela_inicio_indicacoes() IS 'O que o Hoje da Central mostra das indicações (sql/147): quantas estão para conferir e a mais antiga.';

-- A função do Hoje, do Financeiro e da ficha de antes ficam com outro nome (uma vez só) e as novas juntam a indicação.
DO $$ BEGIN
  IF to_regprocedure('rx_central_tela_inicio_ind()') IS NULL THEN
    ALTER FUNCTION rx_central_tela_inicio() RENAME TO rx_central_tela_inicio_ind;
  END IF;
  IF to_regprocedure('rx_central_tela_dinheiro_ind()') IS NULL THEN
    ALTER FUNCTION rx_central_tela_dinheiro() RENAME TO rx_central_tela_dinheiro_ind;
  END IF;
  IF to_regprocedure('rx_central_tela_cliente_ind(text)') IS NULL THEN
    ALTER FUNCTION rx_central_tela_cliente(text) RENAME TO rx_central_tela_cliente_ind;
  END IF;
END $$;
COMMENT ON FUNCTION rx_central_tela_inicio_ind() IS 'O Hoje até o sql/145 (sem mudança, com outro nome desde o sql/147): a rx_central_tela_inicio parte dele.';
COMMENT ON FUNCTION rx_central_tela_dinheiro_ind() IS 'O Financeiro até o sql/145 (sem mudança, com outro nome desde o sql/147): a rx_central_tela_dinheiro parte dele.';
COMMENT ON FUNCTION rx_central_tela_cliente_ind(text) IS 'A ficha até o sql/145 (sem mudança, com outro nome desde o sql/147): a rx_central_tela_cliente parte dela.';

CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_set(b, '{pendencias}', COALESCE(b->'pendencias', '{}') || rx_central_tela_inicio_indicacoes())
    FROM (SELECT rx_central_tela_inicio_ind() AS b) t
$$;
COMMENT ON FUNCTION rx_central_tela_inicio() IS 'O Hoje da Central: o de antes (rx_central_tela_inicio_ind) mais as indicações para conferir (sql/147, DEC-297).';

CREATE OR REPLACE FUNCTION rx_central_tela_dinheiro() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT rx_central_tela_dinheiro_ind() || jsonb_build_object('indicacoes', rx_indicacao_resumo())
$$;
COMMENT ON FUNCTION rx_central_tela_dinheiro() IS 'O Financeiro da Central: o de antes (rx_central_tela_dinheiro_ind) mais o bloco Indicações (sql/147, DEC-297).';

CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN jsonb_typeof(b->'cliente') = 'object' THEN jsonb_set(b, '{cliente,indicacao}', rx_indicacao_da_clinica(p_cliente)) ELSE b END
    FROM (SELECT rx_central_tela_cliente_ind(p_cliente) AS b) t
$$;
COMMENT ON FUNCTION rx_central_tela_cliente(text) IS 'A ficha da clínica na Central: a de antes (rx_central_tela_cliente_ind) mais o bloco Indicação da Cobrança (sql/147, DEC-297).';
