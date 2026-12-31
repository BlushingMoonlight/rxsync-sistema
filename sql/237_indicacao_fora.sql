SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/237 · Tirar uma clínica do programa de indicação (DEC-428, a decisão do Jean de 11/12/2026, 14h45): para o caso de
-- abuso. Entra junto com o sql/236 (o programa ligado), no mesmo PR.
-- O que é:
--   1) a tabela indicacao_fora: uma linha por clínica fora do programa (desde quando, o motivo e quem tirou). A clínica
--      volta ao programa quando a linha sai;
--   2) rx_indicacao_fora(cliente): a clínica está fora? É a pergunta que o link, o registro da indicação e o mês grátis
--      fazem;
--   3) o link deixa de valer: a rx_indicacao_quem (a do sql/149) não devolve a dona de um código que está fora, então o 20
--      não guarda o código no lead (rx_conta_pedir) nem cria a indicação ao confirmar a conta (rx_conta_confirmar); o
--      painel não mostra mais Conta › Indicar uma clínica a ela (rx_indicacao_painel devolve nulo, como com o programa
--      desligado);
--   4) nenhum mês novo: a rx_indicacao_pedido (a do sql/148) não pede ao Asaas a conferência do pagamento de uma
--      indicação de quem está fora; a indicação passa a "não valeu" (motivo fora_do_programa). Um gatilho da indicacoes é
--      a rede: nenhum caminho (o resultado do Asaas, o "Vale" do Jean) faz nascer um mês ganho para quem está fora. O que
--      ela já ganhou fica (mes_ganho, usando e mes_usado seguem pela rodada do 31, como antes);
--   5) a Central: a ação indicacao_marcar ganha os valores "fora" e "volta" (com o cliente_id, o motivo e o nível 2), na
--      ficha da clínica › Cobrança › bloco Indicação. A mesma ação, para não mudar o Porteiro nem o "Executar ação" do 04;
--      o bloco mostra o estado em palavra (rx_indicacao_da_clinica, a do sql/147, com o "fora").
-- O que NÃO muda: a clínica indicada por ela que já está em teste segue com os 15% na primeira mensalidade (Anexo V, item
--   2: o desconto é da clínica indicada); só o mês de quem indicou não nasce. O código da clínica não muda: ao voltar, o
--   mesmo link vale de novo. As indicações que deixaram de valer enquanto ela estava fora continuam "não valeu".
-- Quem usa: o workflow 04 (rx_central_indicacoes), o 20 (rx_conta_pedir e rx_conta_confirmar), o 24 (rx_indicacao_painel) e
--   o 31 (a rodada do dia, pela rx_indicacao_pedido), sem mudar nó.
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE e a troca de nome feita uma vez só).
-- =====================================================================================================================

-- ============================================================ 1) quem está fora
CREATE TABLE IF NOT EXISTS indicacao_fora (
  cliente_id text PRIMARY KEY,
  fora_em timestamptz NOT NULL DEFAULT now(),
  motivo text NOT NULL DEFAULT '',
  por text NOT NULL DEFAULT ''
);
COMMENT ON TABLE indicacao_fora IS 'As clínicas fora do programa de indicação (sql/237, DEC-428): o caso de abuso. Com a linha, o link dela não vale e ela não ganha meses novos; o que já ganhou fica. Sai a linha, ela volta ao programa. O histórico fica no central_registro (indicacao_fora).';
COMMENT ON COLUMN indicacao_fora.cliente_id IS 'O cliente_id da clínica fora do programa (uma linha por clínica).';
COMMENT ON COLUMN indicacao_fora.fora_em IS 'Quando o Jean tirou a clínica do programa.';
COMMENT ON COLUMN indicacao_fora.motivo IS 'O motivo que o Jean escreveu na Central (obrigatório, até 300 letras; nunca vai ao painel).';
COMMENT ON COLUMN indicacao_fora.por IS 'Quem tirou (jean).';

-- ============================================================ 2) a pergunta
CREATE OR REPLACE FUNCTION rx_indicacao_fora(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM indicacao_fora WHERE cliente_id = COALESCE(p_cliente, ''));
$$;
COMMENT ON FUNCTION rx_indicacao_fora(text) IS 'A clínica está fora do programa de indicação? (sql/237, DEC-428): o link, o registro da indicação e o mês grátis perguntam aqui.';

-- ============================================================ 3) o link deixa de valer
-- (cópia da do sql/149, com a clínica fora)
CREATE OR REPLACE FUNCTION rx_indicacao_quem(p_codigo text) RETURNS cadastro LANGUAGE sql STABLE AS $$
  SELECT q.* FROM cadastro q
   WHERE upper(regexp_replace(COALESCE(p_codigo, ''), '[^A-Za-z0-9]', '', 'g')) ~ '^[A-HJ-NP-Z2-9]{6}$'
     AND q.indicacao_codigo = upper(regexp_replace(p_codigo, '[^A-Za-z0-9]', '', 'g'))
     AND rx_indicacao_pode_indicar(q) AND rx_indicacao_vale_para(q.cliente_id) AND NOT rx_indicacao_fora(q.cliente_id)
   ORDER BY q.row_number LIMIT 1;
$$;
COMMENT ON FUNCTION rx_indicacao_quem(text) IS 'A clínica dona do código de indicação, se ela pode indicar, a indicação vale para ela e ela não está fora do programa (sql/149; o fora desde o sql/237, DEC-428); senão, uma linha vazia.';

-- (cópia da do sql/149, com a clínica fora: nulo, como com o programa desligado para ela)
CREATE OR REPLACE FUNCTION rx_indicacao_painel(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_hoje date := rx_indicacao_hoje(); v_ganhos int; v_usados int; v_gratis jsonb; v_lista jsonb;
BEGIN
  IF NOT rx_indicacao_vale_para(p_cliente) OR rx_indicacao_fora(p_cliente) THEN RETURN NULL; END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
  IF NOT rx_indicacao_pode_indicar(c) OR COALESCE(c.indicacao_codigo, '') = '' THEN
    RETURN jsonb_build_object('pode', false, 'trial_fim', NULLIF(btrim(COALESCE(c.trial_fim, '')), ''));
  END IF;
  SELECT count(*) FILTER (WHERE estado IN ('mes_ganho', 'usando', 'mes_usado')),
         count(*) FILTER (WHERE estado = 'mes_usado' AND (vencimento_removido IS NULL OR vencimento_removido < v_hoje))
    INTO v_ganhos, v_usados FROM indicacoes WHERE quem_indicou = p_cliente;
  SELECT COALESCE(jsonb_agg(to_char(vencimento_removido, 'DD/MM/YYYY') ORDER BY vencimento_removido), '[]') INTO v_gratis
    FROM indicacoes WHERE quem_indicou = p_cliente AND estado = 'mes_usado' AND vencimento_removido >= v_hoje;
  SELECT COALESCE(jsonb_agg(x.j ORDER BY x.criada_em DESC), '[]') INTO v_lista FROM (
    SELECT i.criada_em, jsonb_build_object(
      'nome', CASE WHEN i.pago_em IS NOT NULL AND i.estado <> 'nao_valeu' THEN rx_central_nome(b) END,
      'estado', CASE WHEN i.estado = 'nao_valeu' THEN 'nao_valeu' WHEN i.estado IN ('mes_ganho', 'usando', 'mes_usado') THEN 'mes_ganho'
                     WHEN i.pago_em IS NOT NULL THEN 'aguardando' ELSE 'em_teste' END,
      'pago_em', to_char(i.pago_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM'),
      'libera_em', to_char(i.libera_em, 'DD/MM'),
      'ganho_em', to_char(i.mes_ganho_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM')) AS j
      FROM indicacoes i LEFT JOIN LATERAL (SELECT * FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1) b ON true
     WHERE i.quem_indicou = p_cliente LIMIT 100) x;
  RETURN jsonb_build_object('pode', true, 'codigo', c.indicacao_codigo,
    'link', 'https://rxsync.com.br/contratar.html?indicacao=' || c.indicacao_codigo,
    'meses', jsonb_build_object('ganhos', v_ganhos, 'usados', v_usados, 'a_usar', v_ganhos - v_usados),
    'gratis', v_gratis, 'lista', v_lista);
END $$;
COMMENT ON FUNCTION rx_indicacao_painel(text) IS 'O que o painel mostra da indicação (sql/149, DEC-299; só o dono): pode indicar, o código e o link, os meses (ganhos, usados, a usar), as cobranças que não vão sair e as indicações (o nome e a data só depois do pagamento, Q-IND-7). Nulo com o programa desligado para a clínica ou com ela fora do programa (sql/237, DEC-428).';

-- ============================================================ 4) nenhum mês novo
-- (cópia da do sql/148, com a clínica fora: a conferência do pagamento não sai e a indicação não vale)
CREATE OR REPLACE FUNCTION rx_indicacao_pedido(p_id bigint, p_cliente text, p_tipo text, p_metodo text, p_cobranca text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  IF p_tipo = 'indicacao_conferir' AND EXISTS (SELECT 1 FROM indicacoes i WHERE i.id = p_id AND rx_indicacao_fora(i.quem_indicou)) THEN
    UPDATE indicacoes SET estado = 'nao_valeu', motivo = 'fora_do_programa' WHERE id = p_id AND estado = 'pagou';
    RETURN false;
  END IF;
  IF COALESCE(p_cobranca, '') !~ '^pay_[A-Za-z0-9_-]{1,60}$' THEN RETURN false; END IF;
  IF EXISTS (SELECT 1 FROM central_pedidos_asaas p WHERE p.status IN ('pendente', 'enviando') AND p.caminho = '/payments/' || p_cobranca
              AND p.tipo IN ('desconto_primeira', 'indicacao_conferir', 'indicacao_mes_conferir', 'indicacao_mes')) THEN RETURN false; END IF;
  PERFORM rx_asaas_pedido_criar(p_cliente, p_tipo, p_metodo, '/payments/' || p_cobranca, '{}', jsonb_build_object('indicacao_id', p_id),
    'indicação (DEC-298)', NULL);
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_indicacao_pedido(bigint, text, text, text, text) IS 'Grava um pedido de indicação na fila do 31 (GET ou DELETE de uma cobrança), um por cobrança (sql/148). Desde o sql/237 (DEC-428): a conferência do pagamento de uma indicação de quem está fora do programa não sai, e a indicação não vale (fora_do_programa).';

-- A rede: nenhum mês nasce para quem está fora (o resultado do Asaas já a caminho, o "Vale" do Jean). O mês que já existia
-- (mes_ganho_em preenchido, como na volta de usando para mes_ganho) não é tocado.
CREATE OR REPLACE FUNCTION rx_indicacao_fora_gatilho() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF rx_indicacao_fora(NEW.quem_indicou) THEN
    NEW.estado := 'nao_valeu'; NEW.motivo := 'fora_do_programa'; NEW.mes_ganho_em := NULL;
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_indicacao_fora_gatilho() IS 'Gatilho da indicacoes (sql/237, DEC-428): o mês novo de uma clínica fora do programa não nasce; a indicação fica "não valeu" (fora_do_programa).';
DROP TRIGGER IF EXISTS indicacoes_fora_trg ON indicacoes;
CREATE TRIGGER indicacoes_fora_trg BEFORE UPDATE OF estado ON indicacoes
  FOR EACH ROW WHEN (NEW.estado = 'mes_ganho' AND OLD.estado <> 'mes_ganho' AND OLD.mes_ganho_em IS NULL)
  EXECUTE FUNCTION rx_indicacao_fora_gatilho();

COMMENT ON COLUMN indicacoes.motivo IS 'Por que foi para conferir ou não valeu: mesmo_documento, mesmo_whatsapp, mesmo_email, mesmo_asaas, desconto_recusado, pago_sem_desconto, asaas_sem_resposta, pagamento_nao_confirmado, remover_recusado, pix_combinado, anual_a_vista (sql/148), teste_sem_pagamento, desistiu, estorno, jean ou fora_do_programa (sql/237).';

-- ============================================================ 5) a Central
-- O bloco Indicação da ficha, com o "fora" (cópia da do sql/147).
CREATE OR REPLACE FUNCTION rx_indicacao_da_clinica(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('ligada', rx_indicacao_ligada(),
    'codigo', NULLIF((SELECT c.indicacao_codigo FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), ''),
    'pode_indicar', COALESCE((SELECT rx_indicacao_pode_indicar(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), false),
    'fora', (SELECT jsonb_build_object('desde', f.fora_em, 'motivo', f.motivo) FROM indicacao_fora f WHERE f.cliente_id = p_cliente),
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
COMMENT ON FUNCTION rx_indicacao_da_clinica(text) IS 'O bloco Indicação da ficha › Cobrança da Central (sql/147): quem a indicou, o código dela, quem ela indicou, os meses grátis e, desde o sql/237 (DEC-428), se ela está fora do programa (desde quando e o motivo).';

-- A função da Central de antes fica com outro nome (uma vez só); a nova trata o "fora" e o "volta" e passa o resto.
DO $$ BEGIN
  IF to_regprocedure('rx_central_indicacoes_base(text, text, jsonb, text, text)') IS NULL THEN
    ALTER FUNCTION rx_central_indicacoes(text, text, jsonb, text, text) RENAME TO rx_central_indicacoes_base;
  END IF;
END $$;
COMMENT ON FUNCTION rx_central_indicacoes_base(text, text, jsonb, text, text) IS 'Financeiro › "Ver as indicações" da Central até o sql/147 (sem mudança, com outro nome desde o sql/237): a rx_central_indicacoes parte dela.';

CREATE OR REPLACE FUNCTION rx_central_indicacoes(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        v_valor text := COALESCE(d->>'valor', ''); v_cli text := btrim(COALESCE(d->>'cliente_id', '')); c cadastro; v_motivo text;
        v_reg bigint; v_n int;
BEGIN
  -- A lista, a indicação, o "Vale" e o "Não vale" e o desfazer: como antes (sql/147).
  IF p_acao = 'indicacoes' OR p_acao = 'indicacao' OR p_acao = 'desfazer' OR (p_acao = 'indicacao_marcar' AND v_valor NOT IN ('fora', 'volta')) THEN
    RETURN rx_central_indicacoes_base(p_acao, p_sessao, p_dados, p_ip, p_nav);
  END IF;
  IF p_acao <> 'indicacao_marcar' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;

  -- "Tirar do programa de indicação" (fora) e "Devolver ao programa" (volta): só o Jean, nível 2, o motivo ao tirar.
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF rx_central_cfg('tela_dinheiro') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_dinheiro', 'mensagem', 'Esta tela está desligada.'));
  END IF;
  IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 2, 'mensagem', 'Confirme na janela.'));
  END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = v_cli ORDER BY row_number LIMIT 1;
  IF v_cli = '' OR c.cliente_id IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta clínica não existe.'));
  END IF;

  IF v_valor = 'fora' THEN
    v_motivo := btrim(COALESCE(d->>'motivo', ''));
    IF length(v_motivo) < 5 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo (fica no registro).'));
    END IF;
    IF rx_indicacao_fora(v_cli) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta clínica já está fora do programa.'));
    END IF;
    INSERT INTO indicacao_fora (cliente_id, motivo, por) VALUES (v_cli, left(v_motivo, 300), 'jean');
    -- A conferência de pagamento que ainda não saiu fica sem efeito; a indicação que esperava o mês não vale.
    UPDATE central_pedidos_asaas p SET status = 'falhou', feito_em = now(), resposta = 'fora do programa de indicação'
      FROM indicacoes i
     WHERE p.status = 'pendente' AND p.tipo = 'indicacao_conferir' AND p.efeito->>'indicacao_id' = i.id::text AND i.quem_indicou = v_cli;
    UPDATE indicacoes SET estado = 'nao_valeu', motivo = 'fora_do_programa' WHERE quem_indicou = v_cli AND estado = 'pagou';
    GET DIAGNOSTICS v_n = ROW_COUNT;
    v_reg := rx_central_registrar('indicacao_fora', jsonb_build_object('cliente_id', v_cli, 'fora', true, 'motivo', left(v_motivo, 300), 'nao_valeram', v_n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_reg,
      'mensagem', 'A clínica saiu do programa de indicação.' || CASE WHEN v_n > 0 THEN ' ' || v_n || CASE WHEN v_n = 1 THEN ' indicação que esperava o mês não vale mais.' ELSE ' indicações que esperavam o mês não valem mais.' END ELSE '' END));
  END IF;

  -- volta
  DELETE FROM indicacao_fora WHERE cliente_id = v_cli;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta clínica já está no programa.'));
  END IF;
  v_reg := rx_central_registrar('indicacao_fora', jsonb_build_object('cliente_id', v_cli, 'fora', false, 'motivo', left(btrim(COALESCE(d->>'motivo', '')), 300)), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_reg, 'mensagem', 'A clínica voltou ao programa de indicação.'));
EXCEPTION WHEN others THEN
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'aviso_equipe', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
COMMENT ON FUNCTION rx_central_indicacoes(text, text, jsonb, text, text) IS 'Financeiro › "Ver as indicações" da Central (sql/147, DEC-297), pela rx_central_indicacoes_base; desde o sql/237 (DEC-428), a indicacao_marcar com o valor "fora" (tirar a clínica do programa, nível 2, com o motivo) ou "volta" (devolver), na ficha › Cobrança › bloco Indicação. O workflow 04 manda para cá.';

-- A leitura do orquestrador (sql/194) passa a ler a tabela nova.
SELECT rx_leitura_liberar();
