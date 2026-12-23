SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/272 · Cliente é quem já paga, a receita numa conta só e a mensalidade estornada (DEC-483 e DEC-484; o desenho: DEC-458
-- e DEC-460).
-- O que é:
--   1) cadastro.cliente_desde: o dia da primeira mensalidade confirmada, gravado por gatilho; a mensalidades_pagas, com cada
--      pagamento que o 30 confirma; rx_mensalidade_paga e rx_mensalidade_estornada (o 30);
--   2) rx_clinica_ja_pagou (do sql/260) passa a olhar a cliente_desde: a rx_relacao, a etapa em código e o estado da Maria
--      seguem a mesma regra sem mudar;
--   3) rx_central_pagante: quem entra na receita, pela rx_relacao. A pausada a pedido conta (ela paga); a contratada sem nenhum
--      pagamento, a suspensa e a congelada, não. É a mesma para o Hoje, o Financeiro, Métricas, a foto do dia e o 31;
--   4) rx_receita_hoje (cliente por cliente), a receita_movimentos (o que entrou e saiu) e a foto do dia que a atualiza;
--   5) rx_central_tela_clientes e rx_central_tela_cliente com a "relacao" de cada clínica.
-- Quem usa: o 30 (pagamento e estorno), o 31 (o resumo do dia), o 05 (a foto) e o 04 (a Central).
-- Pode rodar de novo: sim. Apaga dado: não. Preenche a cliente_desde de quem já pagou.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) desde quando é cliente
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS cliente_desde date;
COMMENT ON COLUMN cadastro.cliente_desde IS 'O dia da primeira mensalidade confirmada deste contrato, no Asaas ou por Pix combinado fora dele; vazio = nunca pagou, ou a única paga foi estornada (sql/272, DEC-483). Só o gatilho e as funções da mensalidade gravam.';

CREATE TABLE IF NOT EXISTS mensalidades_pagas (
  pagamento_id text PRIMARY KEY,                       -- o código do pagamento no Asaas
  cliente_id   text NOT NULL,                          -- a clínica
  pago_em      date NOT NULL,                          -- o dia da confirmação (Brasília)
  valor        numeric(12,2),                          -- o valor pago, em reais
  estornada_em timestamptz                             -- quando o Asaas avisou o estorno inteiro; vazio = vale
);
CREATE INDEX IF NOT EXISTS mensalidades_pagas_cliente ON mensalidades_pagas (cliente_id);
COMMENT ON TABLE mensalidades_pagas IS 'Cada mensalidade que o 30 confirmou e as estornadas (sql/272, DEC-484): serve para saber se sobrou alguma paga depois de um estorno. Começa vazia: as de antes ficam na foto do Asaas. Sem nome nem contato.';

CREATE OR REPLACE FUNCTION rx_cliente_desde_gatilho() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_pago boolean := btrim(COALESCE(NEW.asaas_ultimo_pagamento, '')) <> ''; v_pix boolean := upper(btrim(COALESCE(NEW.pagamento_fora_asaas, ''))) = 'SIM';
BEGIN
  -- Sem nenhum pagamento (o contrato novo zera o último): deixa de valer.
  IF NOT v_pago AND NOT v_pix THEN NEW.cliente_desde := NULL; RETURN NEW; END IF;
  IF NEW.cliente_desde IS NOT NULL THEN RETURN NEW; END IF;
  -- Só pagamento novo grava: o que ficou de uma mensalidade estornada não vale de novo quando a linha é regravada.
  IF TG_OP = 'INSERT' OR (v_pago AND NEW.asaas_ultimo_pagamento IS DISTINCT FROM OLD.asaas_ultimo_pagamento)
     OR (v_pix AND upper(btrim(COALESCE(OLD.pagamento_fora_asaas, ''))) <> 'SIM') THEN
    NEW.cliente_desde := COALESCE(CASE WHEN v_pago THEN rx_central_dia(NEW.asaas_ultimo_pagamento) END, rx_central_hoje());
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_cliente_desde_gatilho() IS 'Grava a cadastro.cliente_desde no primeiro pagamento e a limpa quando o contrato novo zera o último pagamento (sql/272, DEC-483).';
DROP TRIGGER IF EXISTS cadastro_cliente_desde ON cadastro;
CREATE TRIGGER cadastro_cliente_desde BEFORE INSERT OR UPDATE OF asaas_ultimo_pagamento, pagamento_fora_asaas ON cadastro
  FOR EACH ROW EXECUTE FUNCTION rx_cliente_desde_gatilho();

-- Quem já pagou antes deste arquivo: o dia do marco "pago" (sql/155) ou, sem ele, o do último pagamento.
UPDATE cadastro c SET cliente_desde = COALESCE((SELECT (min(m.em) AT TIME ZONE 'America/Sao_Paulo')::date FROM cadastro_marcos m WHERE m.cliente_id = c.cliente_id AND m.marco = 'pago'),
                                               rx_central_dia(c.asaas_ultimo_pagamento), rx_central_hoje())
 WHERE c.cliente_desde IS NULL AND (btrim(COALESCE(c.asaas_ultimo_pagamento, '')) <> '' OR upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM')
   AND NOT EXISTS (SELECT 1 FROM mensalidades_pagas p WHERE p.cliente_id = c.cliente_id AND p.estornada_em IS NOT NULL);

CREATE OR REPLACE FUNCTION rx_mensalidade_paga(p_cliente text, p_pagamento text, p_valor numeric) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  IF btrim(COALESCE(p_cliente, '')) = '' OR btrim(COALESCE(p_pagamento, '')) = '' THEN RETURN false; END IF;
  INSERT INTO mensalidades_pagas (pagamento_id, cliente_id, pago_em, valor) VALUES (left(btrim(p_pagamento), 100), btrim(p_cliente), rx_central_hoje(), p_valor)
  ON CONFLICT (pagamento_id) DO NOTHING;
  -- O pagamento novo no mesmo dia de um estorno: o último pagamento não muda de data, e o gatilho não o veria.
  UPDATE cadastro SET cliente_desde = rx_central_hoje() WHERE cliente_id = btrim(p_cliente) AND cliente_desde IS NULL
     AND EXISTS (SELECT 1 FROM mensalidades_pagas p WHERE p.cliente_id = btrim(p_cliente) AND p.estornada_em IS NULL);
  RETURN true;
EXCEPTION WHEN OTHERS THEN
  -- Nunca derruba o registro do pagamento, que roda no mesmo comando.
  RAISE WARNING 'rx_mensalidade_paga: %', SQLSTATE;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_mensalidade_paga(text, text, numeric) IS 'O 30 confirmou uma mensalidade: guarda o código do pagamento (sql/272, DEC-484). Nunca dá erro.';

-- O estorno inteiro. Se sobrou outra mensalidade paga, segue cliente; se era a única, volta a ser lead, na etapa "fechando",
-- e o Jean decide. Não suspende, não apaga e não muda a situação da clínica.
CREATE OR REPLACE FUNCTION rx_mensalidade_estornada(p_cliente text, p_pagamento text, p_valor numeric, p_pago_em text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_pag text := left(btrim(COALESCE(p_pagamento, '')), 100); v_outra boolean;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF NOT FOUND OR v_pag = '' THEN RETURN 'desconhecido'; END IF;
  IF EXISTS (SELECT 1 FROM mensalidades_pagas WHERE pagamento_id = v_pag AND estornada_em IS NOT NULL) THEN RETURN 'repetido'; END IF;
  INSERT INTO mensalidades_pagas (pagamento_id, cliente_id, pago_em, valor, estornada_em)
  VALUES (v_pag, c.cliente_id, COALESCE(rx_central_dia(p_pago_em), rx_central_hoje()), p_valor, now())
  ON CONFLICT (pagamento_id) DO UPDATE SET estornada_em = now();
  -- Outra paga: a que o 30 registrou, a que está na foto do Asaas, ou a de antes deste pagamento (é cliente desde antes dele).
  v_outra := EXISTS (SELECT 1 FROM mensalidades_pagas p WHERE p.cliente_id = c.cliente_id AND p.estornada_em IS NULL)
    OR EXISTS (SELECT 1 FROM asaas_fotos f, jsonb_array_elements(CASE WHEN jsonb_typeof(f.cobrancas) = 'array' THEN f.cobrancas ELSE '[]' END) x
                WHERE f.cliente_id = c.cliente_id AND COALESCE(x->>'id', '') <> v_pag AND COALESCE(x->>'taxa', 'false') <> 'true'
                  AND upper(COALESCE(x->>'status', '')) IN ('RECEIVED', 'CONFIRMED', 'RECEIVED_IN_CASH')
                  AND NOT EXISTS (SELECT 1 FROM mensalidades_pagas p WHERE p.pagamento_id = x->>'id' AND p.estornada_em IS NOT NULL))
    OR (rx_central_dia(p_pago_em) IS NOT NULL AND c.cliente_desde < rx_central_dia(p_pago_em)
        AND NOT EXISTS (SELECT 1 FROM mensalidades_pagas p WHERE p.cliente_id = c.cliente_id AND p.estornada_em IS NOT NULL AND p.pagamento_id <> v_pag))
    -- Ou a de depois: o último pagamento é bem mais novo que o estornado (a mensalidade antiga, paga antes de a tabela existir).
    OR (rx_central_dia(c.asaas_ultimo_pagamento) > rx_central_dia(p_pago_em) + 20
        AND NOT EXISTS (SELECT 1 FROM mensalidades_pagas p WHERE p.cliente_id = c.cliente_id AND p.estornada_em IS NOT NULL AND p.pagamento_id <> v_pag));
  IF v_outra OR upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM' THEN RETURN 'segue_cliente'; END IF;
  UPDATE cadastro SET cliente_desde = NULL WHERE cliente_id = c.cliente_id;
  RETURN 'deixou_de_ser';
END $$;
COMMENT ON FUNCTION rx_mensalidade_estornada(text, text, numeric, text) IS 'O Asaas avisou o estorno inteiro de uma mensalidade (o 30): repetido, desconhecido, segue_cliente (há outra paga, ou Pix combinado) ou deixou_de_ser (era a única: volta a ser lead, sem mudar a situação da clínica). sql/272, DEC-484.';

-- ============================================================ 2) já pagou? (do sql/260)
CREATE OR REPLACE FUNCTION rx_clinica_ja_pagou(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT c.cliente_desde IS NOT NULL OR upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) = 'SIM';
$$;
COMMENT ON FUNCTION rx_clinica_ja_pagou(cadastro) IS 'A clínica tem ao menos uma mensalidade confirmada e não estornada (cadastro.cliente_desde), ou o Pix combinado fora do Asaas (sql/260 e sql/272, DEC-463 e DEC-483); a taxa de implantação sozinha não conta. Quem usa: rx_relacao e rx_clinica_etapa_codigo.';

-- ============================================================ 3) quem entra na receita
CREATE OR REPLACE FUNCTION rx_central_pagante(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE(rx_relacao(c) = 'cliente', false) AND btrim(COALESCE(c.status, '')) NOT IN ('Suspenso', 'Congelado');
$$;
COMMENT ON FUNCTION rx_central_pagante(cadastro) IS 'A clínica entra na receita mensal: é cliente (rx_relacao) e não está suspensa nem congelada. Em atraso, pausada a pedido, em implantação e com a saída marcada entram; a contratada sem nenhum pagamento, não (sql/272, DEC-484; antes, sql/084). A única conta de quem paga: o Hoje, o Financeiro, Métricas, a foto do dia, a receita_movimentos e o 31.';

CREATE OR REPLACE FUNCTION rx_receita_da_clinica(c cadastro) RETURNS numeric LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_central_pagante(c) THEN round(rx_central_valor_mes(c.valor_mensal, c._forma_pagamento), 2) ELSE 0 END;
$$;
COMMENT ON FUNCTION rx_receita_da_clinica(cadastro) IS 'Quanto a clínica soma na receita de um mês (o anual à vista vale 1/12); zero para quem não entra (rx_central_pagante). sql/272, DEC-484. Quem usa: rx_receita_hoje, rx_receita_movimentar e o 31.';

-- ============================================================ 4) a receita de hoje e o que mudou
CREATE OR REPLACE FUNCTION rx_receita_hoje() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.cliente_id, rx_central_nome(c) AS nome, rx_plano_nome(c.plano) AS plano_nome, NULLIF(btrim(COALESCE(c._ciclo, '')), '') AS ciclo,
           round(rx_central_valor_mes(c.valor_mensal, c._forma_pagamento), 2) AS valor, rx_central_pagante(c) AS entra,
           CASE WHEN btrim(COALESCE(c.status, '')) = 'Suspenso' THEN 'Suspensa' WHEN btrim(COALESCE(c.status, '')) = 'Congelado' THEN 'Congelada'
                ELSE CASE rx_clinica_etapa_codigo(c) WHEN 'atrasada' THEN 'Em atraso' WHEN 'pausada' THEN 'Pausada'
                       WHEN 'saindo' THEN 'Sai' || COALESCE(' em ' || to_char(rx_central_dia(c.cancelar_em), 'DD/MM'), '')
                       ELSE CASE WHEN btrim(COALESCE(c.data_golive, '')) = '' THEN 'Em implantação' ELSE 'No ar' END END END AS situacao
      FROM cadastro c WHERE rx_relacao(c) = 'cliente')
  SELECT jsonb_build_object(
    'hoje', jsonb_build_object('valor', (SELECT COALESCE(sum(valor), 0) FROM c WHERE entra), 'pagando', (SELECT count(*) FROM c WHERE entra),
      'clientes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'plano_nome', plano_nome, 'ciclo', ciclo, 'situacao_nome', situacao,
                     'valor', valor, 'entra', entra) ORDER BY entra DESC, valor DESC, nome), '[]') FROM c)),
    'fora', (SELECT COALESCE(jsonb_agg(jsonb_build_object('situacao', situacao, 'n', n, 'valor', v) ORDER BY situacao), '[]')
               FROM (SELECT situacao, count(*) AS n, sum(valor) AS v FROM c WHERE NOT entra GROUP BY situacao) x));
$$;
COMMENT ON FUNCTION rx_receita_hoje() IS 'O que entra por mês hoje, cliente por cliente, e o que fica à parte (suspensa e congelada); a soma da lista é o total (sql/272, DEC-484).';

CREATE TABLE IF NOT EXISTS receita_movimentos (
  id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  dia        date NOT NULL,                                        -- o dia (Brasília)
  cliente_id text NOT NULL,                                        -- a clínica (só o código)
  tipo       text NOT NULL CHECK (tipo IN ('inicio', 'novo', 'voltou', 'aumentou', 'diminuiu', 'saiu')),  -- inicio = já pagava quando a tabela nasceu
  antes      numeric(12,2) NOT NULL,                               -- quanto somava por mês
  depois     numeric(12,2) NOT NULL                                -- quanto passou a somar
);
CREATE INDEX IF NOT EXISTS receita_movimentos_cliente ON receita_movimentos (cliente_id, id DESC);
CREATE INDEX IF NOT EXISTS receita_movimentos_dia ON receita_movimentos (dia);
COMMENT ON TABLE receita_movimentos IS 'O que entrou e saiu da receita mensal, por clínica (sql/272, DEC-484): a última linha de cada uma é quanto ela soma agora. Grava: rx_receita_movimentar.';

CREATE OR REPLACE FUNCTION rx_receita_movimentar(p_inicio boolean DEFAULT false) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE n integer;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_receita_movimentar'));
  WITH u AS (SELECT DISTINCT ON (m.cliente_id) m.cliente_id, m.depois FROM receita_movimentos m ORDER BY m.cliente_id, m.id DESC),
  a AS (SELECT c.cliente_id, max(rx_receita_da_clinica(c)) AS valor FROM cadastro c WHERE btrim(COALESCE(c.cliente_id, '')) <> '' GROUP BY 1),
  d AS (SELECT COALESCE(a.cliente_id, u.cliente_id) AS cliente_id, u.cliente_id IS NOT NULL AS conhecida, COALESCE(u.depois, 0) AS antes, COALESCE(a.valor, 0) AS depois
          FROM a FULL JOIN u ON u.cliente_id = a.cliente_id)
  INSERT INTO receita_movimentos (dia, cliente_id, tipo, antes, depois)
  SELECT rx_central_hoje(), d.cliente_id,
         CASE WHEN p_inicio THEN 'inicio' WHEN d.depois = 0 THEN 'saiu' WHEN d.antes = 0 AND d.conhecida THEN 'voltou' WHEN d.antes = 0 THEN 'novo'
              WHEN d.depois > d.antes THEN 'aumentou' ELSE 'diminuiu' END, d.antes, d.depois
    FROM d WHERE d.antes <> d.depois ORDER BY d.cliente_id;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_receita_movimentar(boolean) IS 'Compara quanto cada clínica soma agora com a última linha dela na receita_movimentos e grava a diferença; sem diferença, nada (sql/272, DEC-484). Quem usa: a foto do dia e a tela do Financeiro.';
-- Quem já paga hoje entra como "inicio": não é cliente novo deste mês.
SELECT rx_receita_movimentar(true) WHERE NOT EXISTS (SELECT 1 FROM receita_movimentos);

CREATE OR REPLACE FUNCTION rx_receita_mes() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('tipo', t.tipo, 'n', t.n, 'valor', t.valor) ORDER BY array_position(ARRAY['novo', 'voltou', 'aumentou', 'diminuiu', 'saiu'], t.tipo)), '[]')
    FROM (SELECT m.tipo, count(DISTINCT m.cliente_id) AS n, sum(abs(m.depois - m.antes)) AS valor FROM receita_movimentos m
           WHERE m.dia >= date_trunc('month', rx_central_hoje())::date AND m.tipo <> 'inicio' GROUP BY m.tipo) t;
$$;
COMMENT ON FUNCTION rx_receita_mes() IS 'O que mudou na receita neste mês, por tipo: quantas clínicas e quanto por mês (sempre positivo). sql/272, DEC-484.';

-- (cópia da que valia até aqui; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_central_foto_dia() RETURNS date LANGUAGE plpgsql AS $$
DECLARE i jsonb := rx_central_tela_inicio(); f jsonb := rx_central_funil_dias(1);
BEGIN
  PERFORM rx_receita_movimentar();   -- sql/272: o que mudou na receita no dia
  INSERT INTO indicadores_dia (dia, dados) VALUES (rx_central_hoje(), (i->'numeros') - 'asaas_ambiente' || jsonb_build_object(
    'clientes_por_status', (SELECT jsonb_object_agg(s, n) FROM (SELECT COALESCE(NULLIF(btrim(status), ''), '(vazio)') AS s, count(*) AS n
                              FROM cadastro WHERE rx_clinica_nos_totais(cadastro) GROUP BY 1) t),
    'funil_do_dia', f->'totais',
    'avisos_por_categoria', (SELECT COALESCE(jsonb_object_agg(categoria, n), '{}') FROM (SELECT categoria, count(*) AS n FROM central_avisos
                               WHERE (recebido_em AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje() GROUP BY 1) t),
    'whatsapp_fora', (SELECT count(*) FROM central_whatsapp WHERE estado <> 'open')))
  ON CONFLICT (dia) DO UPDATE SET dados = EXCLUDED.dados, criado_em = now();
  RETURN rx_central_hoje();
END $$;

-- ============================================================ 5) a relação em Clientes
-- (cópia do sql/218; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_central_tela_clientes()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  WITH mes AS (
    SELECT cliente_id, sum(recebidas + enviadas)::int AS n FROM uso_mensagens
     WHERE dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date GROUP BY 1)
  SELECT jsonb_build_object('clientes', COALESCE(jsonb_agg(jsonb_build_object(
      'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'plano', btrim(c.plano), 'status', btrim(c.status), 'plano_nome', rx_central_plano(c), 'situacao_nome', rx_central_situacao(c),
      'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
      'aceite', rx_central_dia(c.data_aceite), 'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim),
      'onboarding', btrim(c.onboarding_status), 'mensagens_mes', COALESCE(m.n, 0),
      'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
      'whatsapp', (SELECT w.estado FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id),
      'relacao', rx_relacao(c),   -- sql/272 (DEC-483): cliente, lead ou nula (a interna e a de teste)
      'cancelar_em', rx_central_dia(c.cancelar_em), 'congelado_ate', rx_central_dia(c.congelado_ate),
      'saiu', btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Dados apagados', 'Excluir agora')
              OR COALESCE(rx_central_dia(c.cancelar_em) <= rx_central_hoje(), false))
      ORDER BY btrim(c.status) = 'Dados apagados', rx_central_nome(c)), '[]'))
  FROM cadastro c LEFT JOIN mes m USING (cliente_id);
$$;
COMMENT ON FUNCTION rx_central_tela_clientes() IS 'A lista de clínicas da Central, com a relação de cada uma (cliente, lead ou nula) desde o sql/272 (DEC-483).';
-- (cópia do sql/232; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  SELECT CASE WHEN jsonb_typeof(b->'cliente') = 'object'
           THEN jsonb_set(b, '{cliente}', (b->'cliente') || jsonb_build_object('indicacao', rx_indicacao_da_clinica(p_cliente),
                    'relacao', (SELECT rx_relacao(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1))   -- sql/272 (DEC-483)
                  -- sql/232 (DEC-422): o lead repetido, para o diálogo do "Excluir a clínica".
                  || CASE WHEN rx_central_lead_repetido(p_cliente) IS NULL THEN '{}'::jsonb
                          ELSE jsonb_build_object('lead_repetido', rx_central_lead_repetido(p_cliente)) END)
           ELSE b END
    FROM (SELECT rx_central_tela_cliente_ind(p_cliente) AS b) t
$$;
COMMENT ON FUNCTION rx_central_tela_cliente(text) IS 'A ficha da clínica na Central: a de antes (rx_central_tela_cliente_ind) mais o bloco Indicação da Cobrança (sql/147, DEC-297), a relação (sql/272, DEC-483) e, no lead sem aceite que repete uma conta, o lead_repetido (sql/232, DEC-422).';

SELECT rx_leitura_liberar();
