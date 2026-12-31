-- RXSync: Central RXSync, aba Clientes (DEC-063 a DEC-065).
-- O que é:
--   1) recursos por clínica (DEC-063): rx_recursos(cadastro) diz o que vale para a clínica = o que o plano dá + as
--      liberações em vigor (tabela recursos_liberados, com data de fim opcional). Os workflows 10, 11, 13, 14, 24 e 28 e
--      as funções rx_modo_medicos, rx_api_* e rx_aviso_* passam a perguntar aqui em vez de olhar o nome do plano.
--      SEM liberação, o resultado é exatamente o de antes (provado em scripts/cenarios/recursos_antes_depois.mjs). Os
--      recursos do Enterprise (API, avisos de eventos, envio de mensagens) NUNCA são liberados: troca-se o plano;
--   2) cópia fixa do registro do aceite (aceites_registro, nunca editada nem apagada), feita aqui para todas as
--      clínicas com aceite e, para as novas, antes da primeira edição dos dados da empresa (Termos, cláusula 1.3);
--   3) cobrança pela Central (DEC-064): fila de pedidos ao Asaas (central_pedidos_asaas, executada pelo workflow 31 a
--      cada 15 minutos; fila vazia = nenhuma chamada), foto diária das cobranças (asaas_fotos, gravada pelo 31),
--      combinados comerciais com motivo (combinados_comerciais: preço especial, troca de plano, isenção, extensão de
--      teste), preço oficial no banco (rx_preco_oficial);
--   4) situação (DEC-065): suspensão à mão com motivo (cadastro.suspensao_motivo; VAZIO conta como inadimplência, para
--      as clínicas já suspensas continuarem sendo reativadas pelo 31 e pelo 30 quando pagarem), pausa a pedido
--      (ativo = NAO, cláusula 8.4), cancelamento agendado e desfeito, links e token novo do painel;
--   5) limites novos por clínica: tamanho das informações extras (limite_info_extra) e envios por dia da API
--      (envio_limite_dia, Enterprise). Franquia abaixo de 5.000 e "limitar franquia" antes das condições da cláusula
--      11.4 são recusadas;
--   6) as ações novas da Central (rx_central_cliente) e as chaves delas, todas DESLIGADAS (central_config, fase 4).
-- Quem usa: workflows 04 (Central), 10, 11, 13, 14, 24, 28 (recursos), 22 (token de conexão), 30 e 31 (cobrança) e 03
-- (limpeza, pela rx_central_limpar).
-- Pode rodar de novo sem problema: só CREATE ... IF NOT EXISTS, ADD COLUMN IF NOT EXISTS, CREATE OR REPLACE FUNCTION e
-- INSERT ... ON CONFLICT DO NOTHING. Para (sem mudar nada) se algum plano começar com espaço: com espaço na frente, a
-- regra antiga dos workflows (sem tirar o espaço) e a do banco (tirando) dariam resultados diferentes.
SET client_min_messages = warning;

-- ============================================================ conferência

DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM cadastro WHERE plano ~ '^\s';
  IF n > 0 THEN
    RAISE EXCEPTION 'sql/029: % cadastro(s) com o plano começando por espaço. Corrija o plano (tire o espaço) e rode de novo. Nada foi mudado.', n;
  END IF;
END $$;

-- ============================================================ colunas novas do cadastro

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS suspensao_motivo  text NOT NULL DEFAULT ''; -- inadimplencia ou equipe; vazio = inadimplência (o 31 e o 30 reativam ao pagar)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS limite_info_extra text NOT NULL DEFAULT ''; -- tamanho das informações extras (100 a 20000); vazio = pelo plano
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS envio_limite_dia  text NOT NULL DEFAULT ''; -- envios por dia pela API (1 a 1000, Enterprise); vazio = 50 nas 2 primeiras semanas, depois 200

-- ============================================================ tabelas novas

-- Recurso de outro plano liberado para uma clínica (DEC-063). Uma liberação ativa por recurso e clínica.
CREATE TABLE IF NOT EXISTS recursos_liberados (
  id              bigserial   PRIMARY KEY,                 -- número da liberação
  cliente_id      text        NOT NULL,                    -- a clínica
  recurso         text        NOT NULL,                    -- um de rx_recursos_liberaveis() (nunca os do Enterprise)
  motivo          text        NOT NULL,                    -- por que foi liberado (obrigatório)
  ate             date,                                    -- último dia em que vale; vazio = sem data de fim
  liberado_em     timestamptz NOT NULL DEFAULT now(),      -- quando foi liberado
  sessao_id       bigint,                                  -- sessão da Central que liberou (quem: o administrador)
  revogado_em     timestamptz,                             -- quando foi revogado; vazio = em vigor (até a data de fim)
  revogado_motivo text        NOT NULL DEFAULT ''          -- por que foi revogado
);
CREATE UNIQUE INDEX IF NOT EXISTS recursos_liberados_ativo ON recursos_liberados (cliente_id, recurso) WHERE revogado_em IS NULL;

-- Cópia fixa do registro do aceite (Termos, cláusula 1.3): feita uma vez, nunca editada nem apagada.
CREATE TABLE IF NOT EXISTS aceites_registro (
  cliente_id            text        PRIMARY KEY,           -- a clínica
  copiado_em            timestamptz NOT NULL DEFAULT now(),-- quando a cópia foi feita (sql/029 ou antes da 1ª edição da empresa)
  razao_social          text        NOT NULL DEFAULT '',   -- como estava no cadastro na hora da cópia
  cnpj                  text        NOT NULL DEFAULT '',   -- só dígitos
  tipo_pessoa           text        NOT NULL DEFAULT '',   -- PJ ou PF
  representante_nome    text        NOT NULL DEFAULT '',   -- quem aceitou
  representante_cpf     text        NOT NULL DEFAULT '',   -- só dígitos
  email                 text        NOT NULL DEFAULT '',   -- e-mail do cadastro (o painel já podia ter mudado antes da cópia)
  telefone              text        NOT NULL DEFAULT '',   -- telefone do cadastro (idem)
  endereco_faturamento  text        NOT NULL DEFAULT '',   -- endereço de faturamento
  data_aceite           text        NOT NULL DEFAULT '',   -- data e hora do aceite (texto, como no cadastro)
  versao_termos         text        NOT NULL DEFAULT '',   -- versão dos Termos aceita
  ip_aceite             text        NOT NULL DEFAULT '',   -- IP do aceite
  aceite_dpa            text        NOT NULL DEFAULT '',   -- aceite do acordo de tratamento de dados
  aceite_termos         text        NOT NULL DEFAULT '',   -- marca de aceite dos Termos (_aceite_termos)
  user_agent            text        NOT NULL DEFAULT '',   -- navegador do aceite (_user_agent)
  plano                 text        NOT NULL DEFAULT '',   -- plano na hora da cópia
  valor_mensal          text        NOT NULL DEFAULT '',   -- valor na hora da cópia
  valor_setup           text        NOT NULL DEFAULT '',   -- implantação na hora da cópia
  ciclo                 text        NOT NULL DEFAULT '',   -- mensal ou anual
  forma_pagamento       text        NOT NULL DEFAULT ''    -- forma de pagamento
);
CREATE OR REPLACE FUNCTION rx_aceite_imutavel() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'aceites_registro não é editado nem apagado (cópia fixa do registro do aceite, Termos 1.3).';
END $$;
DROP TRIGGER IF EXISTS aceites_registro_imutavel ON aceites_registro;
CREATE TRIGGER aceites_registro_imutavel BEFORE UPDATE OR DELETE ON aceites_registro
  FOR EACH ROW EXECUTE FUNCTION rx_aceite_imutavel();

-- Combinados comerciais com a clínica (DEC-064): o que mudou no preço ou nas condições, por quê e como foi combinado.
CREATE TABLE IF NOT EXISTS combinados_comerciais (
  id          bigserial   PRIMARY KEY,                     -- número
  cliente_id  text        NOT NULL,                        -- a clínica
  tipo        text        NOT NULL,                        -- troca_plano, preco_especial, isencao_implantacao, extensao_teste
  detalhe     jsonb       NOT NULL DEFAULT '{}',           -- antes e depois (valores, plano, dias)
  motivo      text        NOT NULL,                        -- por quê (obrigatório)
  combinado   text        NOT NULL DEFAULT '',             -- como foi combinado com a clínica (ex.: e-mail de 14/10)
  criado_em   timestamptz NOT NULL DEFAULT now(),          -- quando
  sessao_id   bigint                                       -- sessão da Central
);
CREATE INDEX IF NOT EXISTS combinados_comerciais_cliente ON combinados_comerciais (cliente_id, criado_em);

-- Fila de pedidos ao Asaas (DEC-064). A Central só grava aqui; quem chama o Asaas é o workflow 31, a cada 15 minutos.
CREATE TABLE IF NOT EXISTS central_pedidos_asaas (
  id          bigserial   PRIMARY KEY,                     -- número do pedido
  cliente_id  text        NOT NULL,                        -- a clínica
  tipo        text        NOT NULL,                        -- atualizar_valor, proxima_cobranca, mudar_vencimento, cancelar_cobranca, receber_dinheiro, atualizar_email, foto
  metodo      text        NOT NULL,                        -- GET, POST ou DELETE
  caminho     text        NOT NULL,                        -- caminho na API do Asaas (ex.: /subscriptions/sub_123)
  corpo       jsonb       NOT NULL DEFAULT '{}',           -- o que vai no pedido
  efeito      jsonb       NOT NULL DEFAULT '{}',           -- o que gravar no cadastro quando der certo (ex.: asaas_valor)
  motivo      text        NOT NULL DEFAULT '',             -- por quê
  status      text        NOT NULL DEFAULT 'pendente',     -- pendente, enviando, feito, falhou
  criado_em   timestamptz NOT NULL DEFAULT now(),          -- quando foi pedido
  tentado_em  timestamptz,                                 -- quando o 31 pegou
  feito_em    timestamptz,                                 -- quando terminou
  resposta    text        NOT NULL DEFAULT '',             -- resumo da resposta (código e status; nunca dados pessoais)
  sessao_id   bigint                                       -- sessão da Central
);
CREATE INDEX IF NOT EXISTS central_pedidos_asaas_status ON central_pedidos_asaas (status, id);

-- Foto das cobranças do Asaas de cada clínica (DEC-064): gravada pelo 31 todo dia e quando a Central pede.
CREATE TABLE IF NOT EXISTS asaas_fotos (
  cliente_id  text        PRIMARY KEY,                     -- a clínica
  tirada_em   timestamptz NOT NULL DEFAULT now(),          -- quando a foto deu certo pela última vez
  cobrancas   jsonb       NOT NULL DEFAULT '[]',           -- até 20 cobranças: id, status, valor, vencimento, pago_em, forma, assinatura, taxa
  erro_em     timestamptz                                  -- última vez que a foto falhou (a anterior continua)
);

-- ============================================================ recursos (DEC-063)

-- "É Essencial?" e "é Enterprise?": a mesma regra que os workflows usavam, num lugar só.
CREATE OR REPLACE FUNCTION rx_plano_essencial(p_plano text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT btrim(COALESCE(p_plano, '')) ~* '^essencial';
$$;
CREATE OR REPLACE FUNCTION rx_plano_enterprise(p_plano text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT btrim(COALESCE(p_plano, '')) ~* '^enterprise';
$$;

-- Recursos do Gestão Inteligente que podem ser liberados para uma clínica de outro plano. Os do Enterprise não entram.
CREATE OR REPLACE FUNCTION rx_recursos_liberaveis() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['documentos', 'fila', 'pesquisa', 'reconhecer', 'tipo_visita', 'empilhamento', 'preconsulta', 'medicos',
               'relacionamento', 'assistente_dono', 'pacientes'];
$$;

-- O que vale para a clínica: cada recurso do Gestão = o plano não é Essencial OU há liberação em vigor. Mais
-- enterprise, avisos_eventos (Enterprise ou clínica interna), info_extra (tamanho das informações extras) e a lista
-- das liberações em vigor. Os botões func_* continuam valendo por cima disto (recurso liberado + botão ligado).
CREATE OR REPLACE FUNCTION rx_recursos(c cadastro) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  g boolean := NOT rx_plano_essencial(c.plano); lib text[]; r jsonb := '{}'; k text; v_ent boolean := rx_plano_enterprise(c.plano);
BEGIN
  SELECT COALESCE(array_agg(l.recurso ORDER BY l.recurso), '{}') INTO lib FROM recursos_liberados l
   WHERE l.cliente_id = c.cliente_id AND l.revogado_em IS NULL AND (l.ate IS NULL OR l.ate >= rx_central_hoje());
  FOREACH k IN ARRAY rx_recursos_liberaveis() LOOP
    r := r || jsonb_build_object(k, g OR k = ANY (lib));
  END LOOP;
  RETURN r || jsonb_build_object(
    'enterprise', v_ent,
    'avisos_eventos', v_ent OR btrim(COALESCE(c.interna, '')) = 'SIM',
    -- Informações extras: o limite da clínica, ou o do plano pelo nome EXATO (como os workflows 10 e 24 faziam).
    'info_extra', COALESCE(CASE WHEN btrim(COALESCE(c.limite_info_extra, '')) ~ '^\d{3,5}$' THEN btrim(c.limite_info_extra)::int END,
                           CASE c.plano WHEN 'Essencial' THEN 500 WHEN 'Gestao' THEN 2000 WHEN 'Enterprise' THEN 10000 ELSE 500 END),
    'liberados', to_jsonb(lib));
END $$;

CREATE OR REPLACE FUNCTION rx_recursos_cliente(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT rx_recursos(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), '{}');
$$;

-- ============================================================ apoio

-- Sorteio de 28 letras e números (sem 0, O, 1, I, l), com gen_random_bytes: tokens do painel e da conexão.
CREATE OR REPLACE FUNCTION rx_token_28() RETURNS text LANGUAGE plpgsql VOLATILE AS $$
DECLARE a text := 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'; s text := ''; b bytea; i int;
BEGIN
  WHILE length(s) < 28 LOOP
    b := gen_random_bytes(32);
    FOR i IN 0..31 LOOP
      -- 57 letras: aceita só bytes abaixo de 228 (4 × 57), para todas terem a mesma chance.
      IF get_byte(b, i) < 228 AND length(s) < 28 THEN s := s || substr(a, (get_byte(b, i) % 57) + 1, 1); END IF;
    END LOOP;
  END LOOP;
  RETURN s;
END $$;

-- Texto seguro para pôr num e-mail em HTML.
CREATE OR REPLACE FUNCTION rx_html(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT replace(replace(replace(replace(COALESCE(p, ''), '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '"', '&quot;');
$$;

-- Valor em reais no formato do cadastro (599 → "599,00").
CREATE OR REPLACE FUNCTION rx_valor_txt(p numeric) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT replace(to_char(round(p, 2), 'FM999999990.00'), '.', ',');
$$;

-- Preço oficial (tabela dos Termos, cláusula 4): o mesmo dos workflows 20 e 24 e do site. Mudou um, muda todos (#79).
CREATE OR REPLACE FUNCTION rx_preco_oficial(p_plano text, p_ciclo text, p_forma text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN rx_plano_essencial(p_plano) THEN
      CASE WHEN lower(btrim(COALESCE(p_ciclo, ''))) <> 'anual' THEN '299'
           WHEN lower(btrim(COALESCE(p_forma, ''))) = 'avista' THEN '2.990,00' ELSE '269,10' END
    WHEN btrim(COALESCE(p_plano, '')) ~* '^gest' THEN
      CASE WHEN lower(btrim(COALESCE(p_ciclo, ''))) <> 'anual' THEN '599'
           WHEN lower(btrim(COALESCE(p_forma, ''))) = 'avista' THEN '5.990,00' ELSE '539,10' END
  END;
$$;

-- Id do Asaas aceito num caminho (letras, números, _ e -).
CREATE OR REPLACE FUNCTION rx_asaas_id_ok(p text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(p, '') ~ '^[A-Za-z0-9_-]{3,60}$';
$$;

-- ============================================================ fila do Asaas (workflow 31)

-- Grava um pedido (só a Central chama). Devolve o número.
CREATE OR REPLACE FUNCTION rx_asaas_pedido_criar(p_cliente text, p_tipo text, p_metodo text, p_caminho text, p_corpo jsonb,
                                                 p_efeito jsonb, p_motivo text, p_sessao bigint) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v bigint;
BEGIN
  IF p_metodo NOT IN ('GET', 'POST', 'DELETE') OR p_caminho !~ '^/[A-Za-z0-9_/?=&.-]+$' THEN
    RAISE EXCEPTION 'Pedido ao Asaas inválido.';
  END IF;
  INSERT INTO central_pedidos_asaas (cliente_id, tipo, metodo, caminho, corpo, efeito, motivo, sessao_id)
  VALUES (p_cliente, p_tipo, p_metodo, p_caminho, COALESCE(p_corpo, '{}'), COALESCE(p_efeito, '{}'), left(COALESCE(p_motivo, ''), 300), p_sessao)
  RETURNING id INTO v;
  RETURN v;
END $$;

-- O 31 pega até 10 pedidos pendentes (marca "enviando"). Fila vazia = nenhuma linha = nenhuma chamada ao Asaas.
-- Pedido parado em "enviando" há mais de 30 minutos vira "falhou" (não repete: pode ter chegado ao Asaas).
CREATE OR REPLACE FUNCTION rx_asaas_pedidos_pegar() RETURNS TABLE (id bigint, cliente_id text, tipo text, metodo text, caminho text, corpo jsonb)
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE central_pedidos_asaas p SET status = 'falhou', feito_em = now(), resposta = 'sem resposta do 31 em 30 minutos'
   WHERE p.status = 'enviando' AND p.tentado_em < now() - interval '30 minutes';
  RETURN QUERY
  UPDATE central_pedidos_asaas p SET status = 'enviando', tentado_em = now()
   WHERE p.id IN (SELECT q.id FROM central_pedidos_asaas q WHERE q.status = 'pendente' ORDER BY q.id LIMIT 10 FOR UPDATE SKIP LOCKED)
  RETURNING p.id, p.cliente_id, p.tipo, p.metodo, p.caminho, p.corpo;
END $$;

-- Grava a foto de uma clínica (lista de cobranças do Asaas, já resumida pelo 31).
CREATE OR REPLACE FUNCTION rx_asaas_foto_gravar(p_cliente text, p_ok boolean, p_cobrancas jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(p_cliente, '') = '' THEN RETURN false; END IF;
  IF p_ok AND jsonb_typeof(p_cobrancas) = 'array' THEN
    INSERT INTO asaas_fotos (cliente_id, tirada_em, cobrancas, erro_em) VALUES (p_cliente, now(), p_cobrancas, NULL)
    ON CONFLICT (cliente_id) DO UPDATE SET tirada_em = now(), cobrancas = EXCLUDED.cobrancas, erro_em = NULL;
  ELSE
    INSERT INTO asaas_fotos (cliente_id, tirada_em, cobrancas, erro_em) VALUES (p_cliente, now(), '[]', now())
    ON CONFLICT (cliente_id) DO UPDATE SET erro_em = now();
  END IF;
  RETURN true;
END $$;

-- Resultado de um pedido. Se deu certo, aplica o efeito no cadastro (ex.: asaas_valor) e, na foto, grava as cobranças.
-- Devolve {telegram} para o 31 avisar (sem dados pessoais).
CREATE OR REPLACE FUNCTION rx_asaas_pedido_resultado(p_id bigint, p_ok boolean, p_resumo text, p_cobrancas jsonb)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p central_pedidos_asaas; c cadastro; v_nome text;
BEGIN
  SELECT * INTO p FROM central_pedidos_asaas WHERE id = p_id FOR UPDATE;
  IF NOT FOUND OR p.status <> 'enviando' THEN RETURN jsonb_build_object('telegram', ''); END IF;
  UPDATE central_pedidos_asaas SET status = CASE WHEN p_ok THEN 'feito' ELSE 'falhou' END, feito_em = now(),
         resposta = left(COALESCE(p_resumo, ''), 300) WHERE id = p_id;
  SELECT * INTO c FROM cadastro WHERE cliente_id = p.cliente_id ORDER BY row_number LIMIT 1;
  v_nome := CASE WHEN c.cliente_id IS NULL THEN p.cliente_id ELSE rx_central_nome(c) END;
  IF p_ok AND p.tipo = 'foto' THEN
    PERFORM rx_asaas_foto_gravar(p.cliente_id, true, p_cobrancas);
    RETURN jsonb_build_object('telegram', '');
  END IF;
  IF p_ok AND p.efeito <> '{}' THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', p.efeito || jsonb_build_object('cliente_id', p.cliente_id));
  END IF;
  PERFORM rx_central_registrar('pedido_asaas_' || CASE WHEN p_ok THEN 'feito' ELSE 'falhou' END,
    jsonb_build_object('cliente_id', p.cliente_id, 'pedido_id', p.id, 'tipo', p.tipo), '', '31', NULL);
  RETURN jsonb_build_object('telegram',
    CASE WHEN p_ok THEN '💳 Central RXSync: pedido ao Asaas feito (' || p.tipo || ') para ' || v_nome || ' (' || p.cliente_id || ').'
         ELSE '⚠️ Central RXSync: pedido ao Asaas FALHOU (' || p.tipo || ') para ' || v_nome || ' (' || p.cliente_id || '). Veja a ficha da clínica.' END);
END $$;

-- ============================================================ funções antigas que conferiam o plano (troca mínima)

-- Agenda por médico (sql/012): o recurso "medicos" de rx_recursos no lugar do nome do plano. O resto igual.
CREATE OR REPLACE FUNCTION rx_modo_medicos(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT (rx_recursos(c) ->> 'medicos')::boolean FROM cadastro c
                   WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), false)
     AND EXISTS (SELECT 1 FROM medicos m WHERE m.cliente_id = p_cliente AND m.ativo)
     AND NOT EXISTS (SELECT 1 FROM integracoes_agenda i JOIN cadastro c ON c.cliente_id = i.cliente_id
                     WHERE i.cliente_id = p_cliente AND i.ativo AND i.token_cripto IS NOT NULL AND i.business_id IS NOT NULL
                       AND upper(btrim(c.func_reservio)) = 'SIM');
$$;

-- API (sql/019): "é Enterprise?" pela rx_plano_enterprise (a mesma regra). O resto igual.
CREATE OR REPLACE FUNCTION rx_api_chave_criar(p_cliente text, p_nome text DEFAULT '') RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
  v_chave text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = p_cliente AND rx_plano_enterprise(c.plano)) THEN
    RAISE EXCEPTION 'A clínica % não existe ou não está no plano Enterprise.', p_cliente;
  END IF;
  IF (SELECT count(*) FROM api_chaves k WHERE k.cliente_id = p_cliente AND k.revogada_em IS NULL) >= 2 THEN
    RAISE EXCEPTION 'A clínica % já tem 2 chaves ativas. Revogue uma antes (rx_api_chave_revogar).', p_cliente;
  END IF;
  v_chave := 'rx_' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  INSERT INTO api_chaves (cliente_id, prefixo, hash, nome)
  VALUES (p_cliente, left(v_chave, 10), encode(sha256(convert_to(v_chave, 'UTF8')), 'hex'), COALESCE(p_nome, ''));
  RETURN v_chave;
END;
$$;

CREATE OR REPLACE FUNCTION rx_api_autorizar(p_chave text, p_acao text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_acao   text := left(COALESCE(p_acao, ''), 60);
  v_k      api_chaves%ROWTYPE;
  v_erro   text := '';
  v_uso    bigint;
BEGIN
  SELECT * INTO v_k FROM api_chaves k
  WHERE k.hash = encode(sha256(convert_to(COALESCE(p_chave, ''), 'UTF8')), 'hex') AND k.revogada_em IS NULL;
  IF NOT FOUND THEN
    INSERT INTO api_uso (chave_id, cliente_id, acao, resultado) VALUES (NULL, NULL, v_acao, 'chave');
    RETURN json_build_object('ok', false, 'erro', 'chave');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = v_k.cliente_id
                   AND rx_plano_enterprise(c.plano) AND upper(btrim(COALESCE(c.ativo, ''))) = 'SIM') THEN
    v_erro := 'plano';
  ELSIF (SELECT count(*) FROM api_uso u WHERE u.chave_id = v_k.id AND u.resultado = 'ok' AND u.criado_em > now() - interval '1 minute') >= v_k.limite_minuto
     OR (SELECT count(*) FROM api_uso u WHERE u.chave_id = v_k.id AND u.resultado = 'ok' AND u.criado_em > now() - interval '1 day') >= v_k.limite_dia THEN
    v_erro := 'limite';
  END IF;

  INSERT INTO api_uso (chave_id, cliente_id, acao, resultado) VALUES (v_k.id, v_k.cliente_id, v_acao, CASE WHEN v_erro = '' THEN 'ok' ELSE v_erro END)
  RETURNING id INTO v_uso;
  IF v_erro <> '' THEN
    RETURN json_build_object('ok', false, 'erro', v_erro);
  END IF;
  UPDATE api_chaves SET ultimo_uso_em = now() WHERE id = v_k.id;
  RETURN json_build_object('ok', true, 'cliente_id', v_k.cliente_id, 'chave_id', v_k.id, 'uso_id', v_uso);
EXCEPTION WHEN others THEN
  RETURN json_build_object('ok', false, 'erro', 'interno');
END;
$$;

-- Avisos de eventos (sql/021): "é Enterprise?" pela rx_plano_enterprise (a mesma regra). O resto igual.
CREATE OR REPLACE FUNCTION rx_aviso_destino_definir(p_cliente_id text, p_url text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  c record;
  v_url text := btrim(COALESCE(p_url, ''));
  v_segredo text := 'whsec_' || replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente_id ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'Clínica % não encontrada.', p_cliente_id; END IF;
  IF upper(btrim(COALESCE(c.ativo, ''))) <> 'SIM' THEN RAISE EXCEPTION 'A clínica % não está ativa.', p_cliente_id; END IF;
  IF NOT (rx_plano_enterprise(c.plano) OR btrim(COALESCE(c.interna, '')) = 'SIM') THEN
    RAISE EXCEPTION 'Avisos de eventos são do plano Enterprise (a clínica % é %).', p_cliente_id, c.plano;
  END IF;
  IF v_url !~* '^https://[^\s/]+\.[^\s]+$' THEN RAISE EXCEPTION 'O endereço precisa começar com https://.'; END IF;
  IF v_url ~* '/webhook/avisos-teste' AND btrim(COALESCE(c.interna, '')) <> 'SIM' THEN
    RAISE EXCEPTION 'O receptor de teste da RXSync é só para a clínica interna.';
  END IF;
  INSERT INTO avisos_destinos (cliente_id, url, segredo, ativo)
  VALUES (p_cliente_id, v_url, v_segredo, true)
  ON CONFLICT (cliente_id) DO UPDATE SET url = EXCLUDED.url, segredo = EXCLUDED.segredo, ativo = true, atualizado_em = now();
  RETURN v_segredo;
END $$;

CREATE OR REPLACE FUNCTION rx_aviso_ligado(p_cliente_id text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM avisos_destinos d JOIN cadastro c ON c.cliente_id = d.cliente_id
    WHERE d.cliente_id = p_cliente_id AND d.ativo AND upper(btrim(COALESCE(c.ativo, ''))) = 'SIM'
      AND (rx_plano_enterprise(c.plano) OR btrim(COALESCE(c.interna, '')) = 'SIM'));
$$;

-- Envio de mensagens (sql/022): limite por dia da clínica, se a Central definir. O resto igual.
CREATE OR REPLACE FUNCTION rx_api_mensagem(p_cliente_id text, p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'::jsonb);
  v_texto text; v_chave text; v_pid text; v_tel text;
  v_tz text; v_hoje int; v_primeiro timestamptz; v_limite int;
  e api_envios%ROWTYPE;
BEGIN
  IF p_acao = 'mensagem_consultar' THEN
    SELECT * INTO e FROM api_envios
    WHERE cliente_id = p_cliente_id
      AND ((COALESCE(d->>'envio_id', '') <> '' AND envio_id = d->>'envio_id')
        OR (COALESCE(d->>'envio_id', '') = '' AND COALESCE(d->>'chave', '') <> '' AND chave = d->>'chave'))
    ORDER BY id DESC LIMIT 1;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('status', 404, 'resposta', jsonb_build_object('ok', false, 'erro', 'envio', 'mensagem', 'Envio não encontrado (informe envio_id ou chave).'));
    END IF;
    RETURN jsonb_build_object('status', 200, 'resposta', jsonb_build_object('ok', true, 'envio', jsonb_build_object(
      'envio_id', e.envio_id, 'chave', e.chave, 'paciente_id', e.paciente_id, 'status', e.status, 'motivo', e.motivo,
      'criado_em', rx_aviso_iso(e.criado_em, e.cliente_id), 'enviado_em', rx_aviso_iso(e.enviado_em, e.cliente_id))));
  END IF;

  IF p_acao <> 'mensagem_enviar' THEN
    RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'acao', 'mensagem', 'Ação inválida.'));
  END IF;

  -- Texto: obrigatório, até 1.000 caracteres, enviado exatamente como veio (sem espaços nas pontas).
  v_texto := btrim(COALESCE(d->>'texto', ''), E' \t\r\n');
  IF v_texto = '' OR char_length(v_texto) > 1000 THEN
    RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'dados', 'mensagem', 'texto obrigatório, com até 1.000 caracteres.'));
  END IF;
  v_chave := NULLIF(btrim(COALESCE(d->>'chave', '')), '');
  IF v_chave IS NOT NULL AND v_chave !~ '^[A-Za-z0-9_.:-]{1,80}$' THEN
    RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'dados', 'mensagem', 'chave inválida (até 80 letras, números, _ . : -).'));
  END IF;

  -- Pedido repetido (mesma chave em 24 horas): devolve o mesmo envio, sem enviar de novo.
  IF v_chave IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtext(p_cliente_id || '|' || v_chave));
    SELECT * INTO e FROM api_envios WHERE cliente_id = p_cliente_id AND chave = v_chave AND criado_em > now() - interval '24 hours'
    ORDER BY id DESC LIMIT 1;
    IF FOUND THEN
      RETURN jsonb_build_object('status', 200, 'resposta', jsonb_build_object('ok', true, 'envio_id', e.envio_id, 'status', e.status, 'repetido', true));
    END IF;
  END IF;

  -- Paciente: pelo código (da própria clínica) ou pelo telefone (DDD + 8 finais).
  v_pid := NULLIF(upper(btrim(COALESCE(d->>'paciente_id', ''))), '');
  IF v_pid IS NOT NULL THEN
    SELECT p.telefone INTO v_tel FROM pacientes p WHERE p.cliente_id = p_cliente_id AND p.paciente_id = v_pid;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('status', 404, 'resposta', jsonb_build_object('ok', false, 'erro', 'paciente', 'mensagem', 'Paciente não encontrado nesta clínica.'));
    END IF;
  ELSE
    v_tel := regexp_replace(COALESCE(d->>'telefone', ''), '\D', '', 'g');
    IF length(v_tel) < 10 OR length(v_tel) > 13 THEN
      RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'dados', 'mensagem', 'Informe paciente_id ou telefone com DDD (10 a 13 dígitos).'));
    END IF;
    SELECT p.paciente_id INTO v_pid FROM pacientes p WHERE p.cliente_id = p_cliente_id AND rx_tel_chave(p.telefone) = rx_tel_chave(v_tel)
    ORDER BY p.criado_em LIMIT 1;
  END IF;
  v_tel := regexp_replace(COALESCE(v_tel, ''), '\D', '', 'g');
  IF rx_tel_chave(v_tel) IS NULL THEN
    RETURN jsonb_build_object('status', 400, 'resposta', jsonb_build_object('ok', false, 'erro', 'dados', 'mensagem', 'O paciente não tem telefone válido.'));
  END IF;

  -- Pediu para não receber (SAIR): recusa já no pedido.
  IF rx_nao_contatar(p_cliente_id, v_tel) THEN
    RETURN jsonb_build_object('status', 409, 'resposta', jsonb_build_object('ok', false, 'erro', 'nao_contatar', 'mensagem', 'Esse paciente pediu para não receber mensagens da clínica (SAIR).'));
  END IF;

  -- Limite por dia (no fuso da clínica), contado no pedido: 200; 50 nas 2 primeiras semanas de envio.
  v_tz := COALESCE((SELECT z.name FROM cadastro c JOIN pg_timezone_names z ON z.name = btrim(c.fuso_horario)
                    WHERE c.cliente_id = p_cliente_id ORDER BY c.row_number LIMIT 1), 'America/Sao_Paulo');
  PERFORM pg_advisory_xact_lock(hashtext('api_envios|' || p_cliente_id));
  SELECT count(*) FILTER (WHERE (criado_em AT TIME ZONE v_tz)::date = (now() AT TIME ZONE v_tz)::date), min(criado_em)
    INTO v_hoje, v_primeiro FROM api_envios WHERE cliente_id = p_cliente_id;
  -- Limite próprio da clínica (cadastro.envio_limite_dia, pela Central); vazio = a regra de antes.
  v_limite := COALESCE((SELECT CASE WHEN btrim(c.envio_limite_dia) ~ '^\d{1,4}$' AND btrim(c.envio_limite_dia)::int BETWEEN 1 AND 1000
                                    THEN btrim(c.envio_limite_dia)::int END
                          FROM cadastro c WHERE c.cliente_id = p_cliente_id ORDER BY c.row_number LIMIT 1),
                       CASE WHEN v_primeiro IS NULL OR v_primeiro > now() - interval '14 days' THEN 50 ELSE 200 END);
  IF v_hoje >= v_limite THEN
    RETURN jsonb_build_object('status', 429, 'resposta', jsonb_build_object('ok', false, 'erro', 'limite',
      'mensagem', 'Limite de ' || v_limite || ' mensagens por dia atingido' || CASE WHEN v_limite = 50 THEN ' (nas 2 primeiras semanas)' ELSE '' END || '. Tente amanhã.'));
  END IF;

  INSERT INTO api_envios (cliente_id, chave, paciente_id, telefone, texto,
                          conversa_id)
  VALUES (p_cliente_id, v_chave, v_pid, v_tel, v_texto,
          (SELECT a.conversa_id FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.conversa_id IS NOT NULL
             AND rx_tel_chave(a.telefone_paciente) = rx_tel_chave(v_tel) ORDER BY a.criado_em DESC LIMIT 1))
  RETURNING * INTO e;
  RETURN jsonb_build_object('status', 200, 'resposta', jsonb_build_object('ok', true, 'envio_id', e.envio_id, 'status', e.status));
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_api_mensagem: %', SQLERRM;
  RETURN jsonb_build_object('status', 500, 'resposta', jsonb_build_object('ok', false, 'erro', 'interno', 'mensagem', 'Não consegui registrar o pedido agora. Tente de novo.'));
END $$;

-- ============================================================ cópia do aceite para quem já tem aceite

INSERT INTO aceites_registro (cliente_id, razao_social, cnpj, tipo_pessoa, representante_nome, representante_cpf, email, telefone,
                              endereco_faturamento, data_aceite, versao_termos, ip_aceite, aceite_dpa, aceite_termos, user_agent,
                              plano, valor_mensal, valor_setup, ciclo, forma_pagamento)
SELECT DISTINCT ON (c.cliente_id) c.cliente_id, c.razao_social, c.cnpj, c._tipo_pessoa, c.representante_nome, c.representante_cpf, c.email, c.telefone,
       c.endereco_faturamento, c.data_aceite, c.versao_termos, c.ip_aceite, c.aceite_dpa, c._aceite_termos, c._user_agent,
       c.plano, c.valor_mensal, c.valor_setup, c._ciclo, c._forma_pagamento
  FROM cadastro c WHERE btrim(c.data_aceite) <> '' ORDER BY c.cliente_id, c.row_number
ON CONFLICT (cliente_id) DO NOTHING;

-- ============================================================ chaves novas (todas desligadas, DEC-063 a DEC-065)

INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('tela_cliente_completa', 'NAO', 'Ficha completa: assistente, configurações, recursos e liberações, linha do tempo, combinados e pedidos ao Asaas', 4, false),
  ('tela_cliente_sensivel', 'NAO', 'Dados sensíveis da ficha: CPF, CNPJ, faturamento, IP e cópia do aceite', 4, false),
  ('tela_cliente_asaas',    'NAO', 'Cobranças do Asaas na ficha (foto diária) e "atualizar a foto agora"', 4, false),
  ('editar_empresa',        'NAO', 'Editar os dados da empresa (razão social, CNPJ, representante, faturamento, e-mail, telefone)', 4, false),
  ('editar_assistente',     'NAO', 'Editar os dados da assistente (o que o onboarding grava)', 4, false),
  ('editar_configuracoes',  'NAO', 'Editar as configurações finas (antecedência, janela, lembretes, retomada, pausa, briefing, pesquisa, links)', 4, false),
  ('editar_recursos',       'NAO', 'Ligar e desligar os botões de recursos (func_*, pesquisa, assistente de gestão, link de agendamento)', 4, false),
  ('liberar_recursos',      'NAO', 'Liberar recurso do Gestão para uma clínica de outro plano (com data de fim opcional)', 4, false),
  ('editar_plano',          'NAO', 'Trocar o plano (Essencial, Gestão, Enterprise) com o valor da tabela ou da proposta', 4, false),
  ('editar_preco',          'NAO', 'Preço especial (com motivo e registro do combinado)', 4, false),
  ('editar_cobranca',       'NAO', 'Data de cobrança, vencimento, isentar implantação e receber em dinheiro (pelo Asaas)', 4, false),
  ('editar_teste',          'NAO', 'Estender o teste grátis (até 30 dias a mais no total)', 4, false),
  ('editar_situacao',       'NAO', 'Suspender, reativar, pausar a assistente e agendar ou desfazer cancelamento', 4, false),
  ('editar_links',          'NAO', 'Reenviar o link do painel ou da conexão e gerar um token novo do painel', 4, false),
  ('cobranca_teste_cliente', '', 'Clínica de teste da cobrança no sandbox (as edições de plano e cobrança valem só para ela, mesmo com as chaves desligadas). Muda pela ficha', 4, true)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ campos editáveis e validação (as mesmas regras do painel, workflow 24)

-- Campos de cada grupo. Nunca entram: registro do aceite (data_aceite, versao_termos, ip_aceite, aceite_dpa,
-- _aceite_termos, _user_agent), plano, valores, tokens, ids do Asaas, número do WhatsApp, caixas e instância.
CREATE OR REPLACE FUNCTION rx_central_campos(p_grupo text) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_grupo
    WHEN 'empresa' THEN ARRAY['razao_social', 'cnpj', '_tipo_pessoa', '_nome_fantasia', 'representante_nome', 'representante_cpf',
      'endereco_faturamento', '_cep', '_logradouro', '_numero', '_complemento', '_bairro', '_cidade', '_uf', 'email', 'telefone']
    WHEN 'assistente' THEN ARRAY['nome_exibicao', 'descricao_curta', 'servicos', 'nao_oferecemos', 'profissionais', 'como_chegar',
      'endereco_atendimento', 'horario_funcionamento', 'horario_humano', 'formas_pagamento', 'convenios_parcerias', 'politica_agendamento',
      'politica_precos', 'tom_de_voz', 'saudacao', 'restricoes', 'nunca_dizer', 'gatilhos_escalonamento', 'gatilhos_urgencia',
      'resposta_urgencia', 'mensagem_fora_horario', 'telefone_urgencia', 'whatsapp_alerta', 'catalogo_de_vendas', 'resp_tecnico_nome',
      'resp_tecnico_conselho', 'sistema_gestao', 'usuarios_painel', 'numero_reserva']
    WHEN 'configuracoes' THEN ARRAY['pausa_humano_horas', 'fuso_horario', 'duracao_padrao_min', 'antecedencia_minima_h',
      'janela_agendamento_dias', 'buffer_min', 'numeros_sem_ia', 'lembrete_horarios', 'followup_horas', 'link_privacidade',
      'pesquisa_horas', 'pesquisa_nota_minima', 'link_avaliacao_google', 'dono_whatsapp', 'briefing_horario', 'briefing_dias',
      'link_agendamento', 'retorno_prazo_dias', 'reativacao_dias']
    WHEN 'recursos' THEN ARRAY['func_documentos', 'func_agendamento', 'func_briefing', 'func_lembretes', 'func_fila', 'func_feriados',
      'func_reservio', 'func_regras_linguagem', 'func_reconhecer', 'func_tipo_visita', 'func_empilhamento', 'func_medicos',
      'func_preconsulta', 'func_retorno', 'func_reativacao', 'pesquisa_ativa', 'assistente_dono_ativa', 'dono_pode_editar',
      'link_agendamento_ativo']
    WHEN 'limites' THEN ARRAY['franquia_mensagens', 'limitar_franquia', 'dono_limite_dia', 'relac_limite_dia', 'limite_info_extra',
      'envio_limite_dia']
  END;
$$;

-- Limite de letras de cada campo de texto (o mesmo do painel, workflow 24, mais os da empresa).
CREATE OR REPLACE FUNCTION rx_central_limite_campo(p_campo text) RETURNS int LANGUAGE sql IMMUTABLE AS $$
  SELECT (('{"nome_exibicao": 80, "descricao_curta": 600, "servicos": 3000, "nao_oferecemos": 1500, "profissionais": 1200, "endereco_atendimento": 300,
    "como_chegar": 500, "saudacao": 400, "tom_de_voz": 800, "horario_funcionamento": 600, "horario_humano": 200, "mensagem_fora_horario": 600,
    "link_privacidade": 300, "politica_precos": 1500, "formas_pagamento": 600, "convenios_parcerias": 1000, "politica_agendamento": 1500,
    "gatilhos_urgencia": 800, "resposta_urgencia": 800, "telefone_urgencia": 20, "gatilhos_escalonamento": 800, "whatsapp_alerta": 20,
    "restricoes": 1500, "nunca_dizer": 800, "numeros_sem_ia": 300, "link_avaliacao_google": 300, "link_agendamento": 400, "email": 160,
    "telefone": 20, "numero_reserva": 20, "resp_tecnico_nome": 120, "resp_tecnico_conselho": 60, "usuarios_painel": 600, "sistema_gestao": 200,
    "dono_whatsapp": 60, "razao_social": 200, "representante_nome": 120, "endereco_faturamento": 300, "_nome_fantasia": 120,
    "_logradouro": 200, "_numero": 20, "_complemento": 120, "_bairro": 120, "_cidade": 120}'::jsonb) ->> p_campo)::int;
$$;

-- Confere e normaliza um valor. Devolve {ok, valor} ou {ok: false, mensagem}. c = cadastro atual, rec = rx_recursos(c).
CREATE OR REPLACE FUNCTION rx_central_validar(p_campo text, p_valor text, c cadastro, rec jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v text := btrim(COALESCE(p_valor, '')); atual text := btrim(COALESCE(to_jsonb(c) ->> p_campo, '')); lim int := rx_central_limite_campo(p_campo);
  dig text := regexp_replace(COALESCE(p_valor, ''), '\D', '', 'g'); itens text[]; x text; n int;
  ruim jsonb := jsonb_build_object('ok', false, 'mensagem', 'Valor inválido em "' || p_campo || '". Escolha uma das opções.');
  fora_plano text := ' Este recurso não está liberado para a clínica (plano ' || btrim(c.plano) || '). Troque o plano ou libere o recurso.';
  ok_ boolean := true;
BEGIN
  -- Texto que já passava do limite e não foi mexido continua aceito (como no painel).
  IF lim IS NOT NULL AND length(v) > lim AND v <> atual THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '" tem ' || length(v) || ' letras; o limite é ' || lim || '.');
  END IF;
  CASE p_campo
  -- empresa (CPF, CNPJ e telefones só com dígitos)
  WHEN 'cnpj' THEN IF dig <> '' AND length(dig) <> 14 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CNPJ precisa de 14 dígitos.'); END IF; v := dig;
  WHEN 'representante_cpf' THEN IF dig <> '' AND length(dig) <> 11 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CPF precisa de 11 dígitos.'); END IF; v := dig;
  WHEN '_tipo_pessoa' THEN v := upper(v); IF v NOT IN ('', 'PJ', 'PF') THEN RETURN ruim; END IF;
  WHEN '_cep' THEN IF dig <> '' AND length(dig) <> 8 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CEP precisa de 8 dígitos.'); END IF; v := dig;
  WHEN '_uf' THEN v := upper(v); IF v <> '' AND v !~ '^[A-Z]{2}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'UF com 2 letras.'); END IF;
  WHEN 'email' THEN v := lower(v); IF v !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'E-mail inválido.'); END IF;
  WHEN 'telefone', 'numero_reserva', 'telefone_urgencia' THEN
    IF dig <> '' AND (length(dig) < 10 OR length(dig) > 13) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Telefone com DDD (10 a 13 dígitos).'); END IF; v := dig;
  WHEN 'whatsapp_alerta' THEN
    IF dig <> '' AND (length(dig) < 10 OR length(dig) > 13) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'WhatsApp com DDD (10 a 13 dígitos).'); END IF;
    IF dig <> '' AND right(dig, 8) = right(regexp_replace(COALESCE(c.numero_whatsapp, ''), '\D', '', 'g'), 8) THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Esse é o mesmo número que a assistente atende: os avisos de urgência não chegariam a ninguém.');
    END IF; v := dig;
  -- assistente
  WHEN 'catalogo_de_vendas' THEN
    IF length(v) > (rec ->> 'info_extra')::int AND v <> atual THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'As informações extras têm ' || length(v) || ' letras; o limite da clínica é ' || (rec ->> 'info_extra') || '.');
    END IF;
  -- configurações
  WHEN 'numeros_sem_ia' THEN
    SELECT COALESCE(string_agg(t, ','), '') INTO v FROM (SELECT regexp_replace(s, '\D', '', 'g') t FROM unnest(string_to_array(COALESCE(p_valor, ''), ',')) s) z WHERE t <> '';
  WHEN 'fuso_horario' THEN IF v NOT IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha') THEN RETURN ruim; END IF;
  WHEN 'duracao_padrao_min', 'antecedencia_minima_h', 'janela_agendamento_dias', 'buffer_min' THEN
    IF v <> '' AND v !~ '^\d{1,4}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '": use só números (ou vazio).'); END IF;
  WHEN 'lembrete_horarios' THEN
    v := lower(v);
    IF v IN ('nao', 'não', '0') THEN v := 'nao';
    ELSIF v <> '' THEN
      SELECT array_agg(DISTINCT upper(btrim(s))) INTO itens FROM unnest(string_to_array(v, ',')) s WHERE btrim(s) <> '';
      IF array_length(itens, 1) > 5 THEN RETURN ruim; END IF;
      FOREACH x IN ARRAY itens LOOP
        IF NOT (x = 'M' OR (x ~ '^\d{1,2}$' AND x::int BETWEEN 1 AND 72)) THEN ok_ := false; END IF;
      END LOOP;
      IF NOT ok_ THEN RETURN ruim; END IF;
      SELECT string_agg(i, ',' ORDER BY (i = 'M'), CASE WHEN i = 'M' THEN 0 ELSE -i::int END) INTO v FROM unnest(itens) i;
    END IF;
  WHEN 'link_privacidade' THEN IF v <> '' AND v !~* '^https?://[^\s]+\.[^\s]+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 300);
  WHEN 'pausa_humano_horas' THEN IF v NOT IN ('', '5m', '10m', '15m', '30m', '45m', '1', '2', '4', '8', '12', '24', '48', 'nao') THEN RETURN ruim; END IF;
  WHEN 'followup_horas' THEN v := lower(v); IF v NOT IN ('', 'nao', '1', '2', '3', '4', '6', '12', '24') THEN RETURN ruim; END IF;
  WHEN 'pesquisa_horas' THEN IF v NOT IN ('', '1', '2', '6', '12', '24') THEN RETURN ruim; END IF;
  WHEN 'pesquisa_nota_minima' THEN IF v NOT IN ('', '8', '10') THEN RETURN ruim; END IF;
  WHEN 'link_agendamento' THEN IF v <> '' AND v !~* '^https://\S+\.\S+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 400);
  WHEN 'link_avaliacao_google' THEN IF v <> '' AND v !~* '^https://\S+\.\S+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 300);
  WHEN 'dono_whatsapp' THEN
    SELECT array_agg(DISTINCT t) INTO itens FROM (SELECT regexp_replace(s, '\D', '', 'g') t FROM regexp_split_to_table(COALESCE(p_valor, ''), '[,;/]') s) z WHERE t <> '';
    IF itens IS NOT NULL THEN
      IF array_length(itens, 1) > 3 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'No máximo 3 números.'); END IF;
      FOREACH x IN ARRAY itens LOOP
        IF length(x) < 10 OR length(x) > 13 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Cada número com DDD, separados por vírgula.'); END IF;
        IF right(x, 8) = right(regexp_replace(COALESCE(c.numero_whatsapp, ''), '\D', '', 'g'), 8) THEN
          RETURN jsonb_build_object('ok', false, 'mensagem', 'Um dos números é o próprio número que a assistente atende.');
        END IF;
      END LOOP;
    END IF;
    v := COALESCE(array_to_string(itens, ', '), '');
  WHEN 'briefing_horario' THEN IF v NOT IN ('', '6', '7', '8', '9', '10', '12', '18', '19', '20', '21') THEN RETURN ruim; END IF;
  WHEN 'briefing_dias' THEN IF v NOT IN ('', 'uteis', 'todos', 'com_consulta') THEN RETURN ruim; END IF;
  WHEN 'retorno_prazo_dias' THEN IF v <> '' AND NOT (v ~ '^\d{1,4}$' AND v::int BETWEEN 1 AND 3650) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Prazo de retorno: 1 a 3650 dias, ou vazio.'); END IF; v := CASE WHEN v = '' THEN '' ELSE v::int::text END;
  WHEN 'reativacao_dias' THEN IF v NOT IN ('', '90', '180', '365') THEN RETURN ruim; END IF;
  -- botões (recursos): 'SIM' ou vazio; os do Gestão só ligam se o recurso valer para a clínica (como no painel)
  WHEN 'func_medicos', 'func_preconsulta', 'func_retorno', 'func_reativacao', 'pesquisa_ativa', 'assistente_dono_ativa', 'dono_pode_editar',
       'func_documentos', 'func_fila', 'func_reconhecer', 'func_tipo_visita', 'func_empilhamento' THEN
    v := upper(v); IF v NOT IN ('', 'SIM') THEN RETURN ruim; END IF;
    IF v = 'SIM' AND upper(atual) <> 'SIM' AND (rec ->> CASE p_campo
         WHEN 'func_medicos' THEN 'medicos' WHEN 'func_preconsulta' THEN 'preconsulta' WHEN 'func_retorno' THEN 'relacionamento'
         WHEN 'func_reativacao' THEN 'relacionamento' WHEN 'pesquisa_ativa' THEN 'pesquisa' WHEN 'assistente_dono_ativa' THEN 'assistente_dono'
         WHEN 'dono_pode_editar' THEN 'assistente_dono' WHEN 'func_documentos' THEN 'documentos' WHEN 'func_fila' THEN 'fila'
         WHEN 'func_reconhecer' THEN 'reconhecer' WHEN 'func_tipo_visita' THEN 'tipo_visita' ELSE 'empilhamento' END)::boolean IS NOT TRUE THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '" não pode ligar.' || fora_plano);
    END IF;
  WHEN 'func_agendamento', 'func_briefing', 'func_lembretes', 'func_feriados', 'func_reservio', 'func_regras_linguagem', 'link_agendamento_ativo' THEN
    v := upper(v); IF v NOT IN ('', 'SIM') THEN RETURN ruim; END IF;
  -- limites (a franquia nunca abaixo de 5.000: Anexo I; limitar só nas condições da cláusula 11.4, conferidas fora daqui)
  WHEN 'franquia_mensagens' THEN
    IF v <> '' AND NOT (dig = v AND v ~ '^\d{1,7}$') THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Franquia: só números (ou vazio = 5.000).'); END IF;
    IF v <> '' AND v::int < 5000 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'A franquia não pode ficar abaixo de 5.000 mensagens (Anexo I dos Termos).'); END IF;
  WHEN 'limitar_franquia' THEN v := upper(v); IF v NOT IN ('', 'SIM', 'NAO') THEN RETURN ruim; END IF;
  WHEN 'dono_limite_dia' THEN IF v <> '' AND v !~ '^\d{1,4}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Perguntas por dia: só números (ou vazio = 60).'); END IF;
  WHEN 'relac_limite_dia' THEN IF v <> '' AND NOT (v ~ '^\d{1,3}$' AND v::int BETWEEN 10 AND 100) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Avisos por dia: 10 a 100, ou vazio (30).'); END IF;
  WHEN 'limite_info_extra' THEN IF v <> '' AND NOT (v ~ '^\d{3,5}$' AND v::int BETWEEN 100 AND 20000) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Informações extras: 100 a 20.000 letras, ou vazio (pelo plano).'); END IF;
  WHEN 'envio_limite_dia' THEN
    IF v <> '' AND NOT (v ~ '^\d{1,4}$' AND v::int BETWEEN 1 AND 1000) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Envios por dia: 1 a 1000, ou vazio (regra padrão).'); END IF;
    IF v <> '' AND NOT (rec ->> 'enterprise')::boolean THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Envio de mensagens pela API é só do Enterprise.'); END IF;
  ELSE NULL;  -- texto livre: só tira os espaços das pontas
  END CASE;
  RETURN jsonb_build_object('ok', true, 'valor', v);
END $$;

-- "Limitar franquia" (cláusula 11.4): só depois de 2 meses seguidos acima da franquia e de 15 dias do aviso registrado.
CREATE OR REPLACE FUNCTION rx_central_pode_limitar(c cadastro) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE fr int := COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000); m1 int; m2 int; av timestamptz;
  ini date := date_trunc('month', rx_central_hoje())::date;
BEGIN
  SELECT COALESCE(sum(recebidas + enviadas), 0) INTO m1 FROM uso_mensagens WHERE cliente_id = c.cliente_id AND dia >= ini - interval '1 month' AND dia < ini;
  SELECT COALESCE(sum(recebidas + enviadas), 0) INTO m2 FROM uso_mensagens WHERE cliente_id = c.cliente_id AND dia >= ini - interval '2 months' AND dia < ini - interval '1 month';
  IF m1 <= fr OR m2 <= fr THEN RETURN 'Só dá para limitar depois de 2 meses seguidos acima da franquia (cláusula 11.4).'; END IF;
  SELECT max(quando) INTO av FROM central_registro WHERE evento = 'aviso_limitacao_franquia' AND detalhe ->> 'cliente_id' = c.cliente_id
     AND quando > now() - interval '90 days';
  IF av IS NULL OR av > now() - interval '15 days' THEN
    RETURN 'Registre o aviso de 15 dias à clínica e espere o prazo antes de limitar (cláusula 11.4).';
  END IF;
  RETURN NULL;
END $$;

-- Mascara CPF e CNPJ no registro (o valor inteiro só aparece na tela de dados sensíveis).
CREATE OR REPLACE FUNCTION rx_central_mascara(p_campo text, p_valor text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p_campo IN ('cnpj', 'representante_cpf') AND COALESCE(p_valor, '') <> '' THEN '***' || right(p_valor, 2) ELSE p_valor END;
$$;

-- E-mail para a clínica (o 04 manda pelo Resend). O destino é sempre o e-mail do cadastro, nunca o da página.
CREATE OR REPLACE FUNCTION rx_central_email(c cadastro, p_assunto text, p_corpo_html text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN btrim(COALESCE(c.email, '')) ~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' THEN jsonb_build_object(
    'para', lower(btrim(c.email)), 'assunto', p_assunto,
    'html', '<div style="font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif;max-width:560px;margin:0 auto;color:#334155;line-height:1.55">'
      || '<p>Olá, ' || rx_html(COALESCE(NULLIF(btrim(c.representante_nome), ''), rx_central_nome(c))) || '.</p>' || p_corpo_html
      || '<p style="color:#64748b;font-size:13px">RXSync · Se tiver dúvida, responda este e-mail.</p></div>') END;
$$;

-- ============================================================ ficha (leitura)

-- Linha do tempo da clínica: datas do cadastro, avisos (sem o texto), edições e combinados. As 80 mais novas.
CREATE OR REPLACE FUNCTION rx_central_linha_tempo(c cadastro) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(x ORDER BY x ->> 'quando' DESC), '[]') FROM (
    SELECT x FROM (
      SELECT jsonb_build_object('quando', d::text, 'o_que', o) AS x FROM (VALUES
        (rx_central_dia(c.data_aceite), 'Aceite dos Termos (versão ' || COALESCE(NULLIF(btrim(c.versao_termos), ''), '?') || ')'),
        (rx_central_dia(c.data_golive), 'No ar (go-live)'),
        (rx_central_dia(c.trial_fim), 'Fim do teste grátis'),
        (rx_central_dia(c.suspenso_em), 'Suspensa' || CASE WHEN btrim(c.suspensao_motivo) = 'equipe' THEN ' pela equipe' ELSE ' (inadimplência)' END),
        (rx_central_dia(c.cancelar_em), 'Cancelamento agendado'),
        (rx_central_dia(c.asaas_ultimo_pagamento), 'Último pagamento confirmado')) t(d, o) WHERE d IS NOT NULL
      UNION ALL
      SELECT jsonb_build_object('quando', to_char(a.recebido_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI'), 'o_que', 'Aviso: ' || a.tipo)
        FROM (SELECT * FROM central_avisos WHERE cliente_id = c.cliente_id ORDER BY recebido_em DESC LIMIT 40) a
      UNION ALL
      SELECT jsonb_build_object('quando', to_char(r.quando AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI'), 'o_que', 'Central: ' || r.evento)
        FROM (SELECT * FROM central_registro WHERE detalhe ->> 'cliente_id' = c.cliente_id ORDER BY quando DESC LIMIT 40) r
      UNION ALL
      SELECT jsonb_build_object('quando', to_char(k.criado_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI'), 'o_que', 'Combinado: ' || k.tipo)
        FROM (SELECT * FROM combinados_comerciais WHERE cliente_id = c.cliente_id ORDER BY criado_em DESC LIMIT 20) k
    ) u ORDER BY x ->> 'quando' DESC LIMIT 80) z;
$$;

-- Parte "completa" da ficha (chave tela_cliente_completa). Nunca devolve token, CPF, CNPJ, chave ou segredo.
CREATE OR REPLACE FUNCTION rx_central_ficha_completa(c cadastro) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v jsonb := '{}'; k text; j jsonb := to_jsonb(c);
BEGIN
  FOREACH k IN ARRAY rx_central_campos('assistente') || rx_central_campos('configuracoes') || rx_central_campos('recursos') || rx_central_campos('limites') LOOP
    v := v || jsonb_build_object(k, COALESCE(j ->> k, ''));
  END LOOP;
  RETURN jsonb_build_object(
    'campos', v,
    'recursos', rx_recursos(c),
    'liberacoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'recurso', recurso, 'motivo', motivo, 'ate', ate, 'liberado_em', liberado_em,
                     'revogado_em', revogado_em, 'em_vigor', revogado_em IS NULL AND (ate IS NULL OR ate >= rx_central_hoje())) ORDER BY liberado_em DESC), '[]')
                     FROM (SELECT * FROM recursos_liberados WHERE cliente_id = c.cliente_id ORDER BY liberado_em DESC LIMIT 30) l),
    'liberaveis', to_jsonb(rx_recursos_liberaveis()),
    'linha_do_tempo', rx_central_linha_tempo(c),
    'combinados', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'tipo', tipo, 'detalhe', detalhe, 'motivo', motivo, 'combinado', combinado,
                     'criado_em', criado_em) ORDER BY criado_em DESC), '[]') FROM (SELECT * FROM combinados_comerciais WHERE cliente_id = c.cliente_id ORDER BY criado_em DESC LIMIT 20) k),
    'pedidos_asaas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'tipo', tipo, 'status', status, 'motivo', motivo, 'criado_em', criado_em,
                     'feito_em', feito_em, 'resposta', resposta) ORDER BY id DESC), '[]') FROM (SELECT * FROM central_pedidos_asaas WHERE cliente_id = c.cliente_id ORDER BY id DESC LIMIT 20) p),
    'situacao', jsonb_build_object('suspensao_motivo', c.suspensao_motivo, 'pausada', upper(btrim(c.ativo)) <> 'SIM' AND btrim(c.status) NOT IN ('Suspenso', 'Teste encerrado', 'Cancelado', 'Dados apagados'),
                     'cancelar_em', rx_central_dia(c.cancelar_em), 'tem_link_painel', btrim(c.token_autoedicao) <> '', 'tem_link_conectar', btrim(c.token_conexao) <> '',
                     'tem_assinatura_asaas', btrim(c.asaas_assinatura_id) <> '', 'tem_taxa_asaas', btrim(c.asaas_taxa_id) <> '',
                     'teste_dias_estendidos', (SELECT COALESCE(sum((detalhe ->> 'dias')::int), 0) FROM combinados_comerciais WHERE cliente_id = c.cliente_id AND tipo = 'extensao_teste'),
                     'cobranca_teste', rx_central_cfg('cobranca_teste_cliente') = c.cliente_id),
    'asaas', CASE WHEN rx_central_cfg('tela_cliente_asaas') = 'SIM' OR rx_central_cfg('cobranca_teste_cliente') = c.cliente_id THEN
               (SELECT jsonb_build_object('tirada_em', tirada_em, 'erro_em', erro_em, 'cobrancas', cobrancas) FROM asaas_fotos WHERE cliente_id = c.cliente_id) END);
END $$;

-- Dados sensíveis (chave tela_cliente_sensivel).
CREATE OR REPLACE FUNCTION rx_central_ficha_sensivel(c cadastro) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('cliente_id', c.cliente_id, 'nome', rx_central_nome(c),
    'empresa', jsonb_build_object('razao_social', c.razao_social, 'cnpj', c.cnpj, '_tipo_pessoa', c._tipo_pessoa, '_nome_fantasia', c._nome_fantasia,
      'representante_nome', c.representante_nome, 'representante_cpf', c.representante_cpf, 'endereco_faturamento', c.endereco_faturamento,
      '_cep', c._cep, '_logradouro', c._logradouro, '_numero', c._numero, '_complemento', c._complemento, '_bairro', c._bairro, '_cidade', c._cidade,
      '_uf', c._uf, 'email', c.email, 'telefone', c.telefone),
    'aceite', jsonb_build_object('data_aceite', c.data_aceite, 'versao_termos', c.versao_termos, 'ip_aceite', c.ip_aceite, 'aceite_dpa', c.aceite_dpa),
    'copia_do_aceite', (SELECT to_jsonb(a) - 'cliente_id' FROM aceites_registro a WHERE a.cliente_id = c.cliente_id));
$$;

-- ============================================================ ações da aba Clientes (workflow 04, pela rx_central)

-- Eventos do registro que o "desfazer" desta função sabe desfazer (o resto continua na rx_central_editar).
CREATE OR REPLACE FUNCTION rx_central_desfaziveis() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['edicao_assistente', 'edicao_configuracoes', 'edicao_recursos', 'edicao_limites', 'recurso_liberado'];
$$;

-- Todas as ações novas. Devolve {resposta, telegram?, email_clinica?}. Erro de regra = RAISE EXCEPTION (a rx_central
-- devolve a mensagem). Cada ação: chave ligada, CONFIRMAR, antes e depois no registro e aviso no Telegram.
CREATE OR REPLACE FUNCTION rx_central_cliente(p_acao text, p_dados jsonb, p_sessao bigint, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); c cadastro; rec jsonb; v_grupo text; v_chave text; k text; r jsonb; linha jsonb := '{}';
  antes jsonb := '{}'; depois jsonb := '{}'; v_id bigint; v_txt text; v_num numeric; v_dia date; v_ped bigint; rg central_registro;
  v_nome text; v_teste boolean; cob jsonb; v_plano text; v_valor text; lib recursos_liberados; v_motivo text := btrim(COALESCE(d ->> 'motivo', ''));
  v_combinado text := btrim(COALESCE(d ->> 'combinado', '')); hoje date := rx_central_hoje(); v_email jsonb; v_tg text;
  agora_txt text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
  COBRANCA text[] := ARRAY['plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                           'pagamento_receber_dinheiro', 'teste_estender', 'asaas_foto_atualizar'];
BEGIN
  -- ---------- tela de dados sensíveis (só leitura)
  IF p_acao = 'cliente_sensivel' THEN
    IF rx_central_cfg('tela_cliente_sensivel') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_cliente_sensivel', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
    PERFORM rx_central_registrar('viu_dados_sensiveis', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', rx_central_ficha_sensivel(c)));
  END IF;

  -- ---------- desfazer (só os eventos desta função)
  IF p_acao = 'desfazer' THEN
    IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;
    SELECT * INTO rg FROM central_registro WHERE id = NULLIF(d ->> 'registro_id', '')::bigint FOR UPDATE;
    IF NOT FOUND OR rg.desfeito_em IS NOT NULL OR NOT rg.evento = ANY (rx_central_desfaziveis()) THEN RAISE EXCEPTION 'Nada para desfazer.'; END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = rg.detalhe ->> 'cliente_id' ORDER BY row_number LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
    IF rg.evento = 'recurso_liberado' THEN
      UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = 'desfeito pela Central'
       WHERE id = (rg.detalhe ->> 'liberacao_id')::bigint AND revogado_em IS NULL;
    ELSE
      -- Só desfaz se ninguém mudou esses campos depois (senão, desfaça primeiro a edição mais nova).
      FOR k IN SELECT jsonb_object_keys(rg.detalhe -> 'depois') LOOP
        IF COALESCE(to_jsonb(c) ->> k, '') <> COALESCE(rg.detalhe #>> ARRAY['depois', k], '') THEN
          RAISE EXCEPTION 'O campo "%" mudou de novo depois desta edição. Desfaça primeiro a edição mais nova.', k;
        END IF;
      END LOOP;
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', (rg.detalhe -> 'antes') || jsonb_build_object('cliente_id', c.cliente_id, 'atualizado_em', agora_txt));
    END IF;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    v_id := rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento, 'cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '↩️ Central RXSync: edição desfeita (' || rg.evento || ', ' || rx_central_nome(c) || ', ' || c.cliente_id || ').');
  END IF;

  -- ---------- a partir daqui: toda ação muda algo
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;

  -- Recurso: revogar pelo número da liberação
  IF p_acao = 'recurso_revogar' THEN
    IF rx_central_cfg('liberar_recursos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'liberar_recursos', 'mensagem', 'Edição desligada.'));
    END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = left(v_motivo, 300)
     WHERE id = NULLIF(d ->> 'id', '')::bigint AND revogado_em IS NULL RETURNING * INTO lib;
    IF lib.id IS NULL THEN RAISE EXCEPTION 'Liberação não encontrada ou já revogada.'; END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = lib.cliente_id ORDER BY row_number LIMIT 1;
    v_id := rx_central_registrar('recurso_revogado', jsonb_build_object('cliente_id', lib.cliente_id, 'recurso', lib.recurso, 'liberacao_id', lib.id, 'motivo', v_motivo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '🔓 Central RXSync: liberação de "' || lib.recurso || '" revogada para ' || rx_central_nome(c) || ' (' || lib.cliente_id || ').');
  END IF;

  -- Chave da API (Enterprise): limites por minuto e por dia
  IF p_acao = 'chave_api_limites' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'editar_chaves_api', 'mensagem', 'Edição desligada.'));
    END IF;
    IF COALESCE(d ->> 'limite_minuto', '') !~ '^\d{1,3}$' OR (d ->> 'limite_minuto')::int NOT BETWEEN 1 AND 600
       OR COALESCE(d ->> 'limite_dia', '') !~ '^\d{1,6}$' OR (d ->> 'limite_dia')::int NOT BETWEEN 1 AND 100000 THEN
      RAISE EXCEPTION 'Limites: por minuto de 1 a 600, por dia de 1 a 100.000.';
    END IF;
    SELECT jsonb_build_object('cliente_id', cliente_id, 'prefixo', prefixo, 'antes', jsonb_build_object('limite_minuto', limite_minuto, 'limite_dia', limite_dia))
      INTO r FROM api_chaves WHERE id = NULLIF(d ->> 'id', '')::bigint AND revogada_em IS NULL;
    IF r IS NULL THEN RAISE EXCEPTION 'Chave não encontrada ou revogada.'; END IF;
    UPDATE api_chaves SET limite_minuto = (d ->> 'limite_minuto')::int, limite_dia = (d ->> 'limite_dia')::int WHERE id = (d ->> 'id')::bigint;
    v_id := rx_central_registrar('chave_api_limites', r || jsonb_build_object('depois', jsonb_build_object('limite_minuto', (d ->> 'limite_minuto')::int, 'limite_dia', (d ->> 'limite_dia')::int)), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '🔑 Central RXSync: limites da chave ' || (r ->> 'prefixo') || '… mudaram (' || (r ->> 'cliente_id') || ').');
  END IF;

  -- Clínica de teste da cobrança (sandbox)
  -- Clínica de teste da cobrança: nela, plano e cobrança mudam mesmo com as chaves desligadas. Por isso pede CONFIRMAR
  -- e o nome da clínica digitado, e só aceita clínica NOVA de teste: nunca uma que já pagou ou que é cliente de verdade
  -- (Ativo, Pago ou Suspenso com modalidade contratado). Limpar (cliente_id vazio) pede só CONFIRMAR.
  IF p_acao = 'cobranca_teste_definir' THEN
    IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;
    IF COALESCE(d ->> 'cliente_id', '') <> '' THEN
      SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
      IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
      IF btrim(c.interna) = 'SIM' THEN RAISE EXCEPTION 'A clínica interna não tem cobrança (DEC-020): use uma clínica de teste criada pelo contratar.html.'; END IF;
      IF btrim(c.status) = 'Dados apagados' THEN RAISE EXCEPTION 'Os dados desta clínica já foram apagados.'; END IF;
      v_nome := rx_central_nome(c);
      IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
        RAISE EXCEPTION 'Digite o nome da clínica (%) para confirmar.', v_nome;
      END IF;
      IF btrim(COALESCE(c.asaas_ultimo_pagamento, '')) <> '' THEN
        RAISE EXCEPTION 'Esta clínica já teve pagamento confirmado: não pode ser a clínica de teste da cobrança. Crie uma clínica nova pelo contratar.html.';
      END IF;
      IF lower(btrim(c.status)) IN ('ativo', 'pago', 'suspenso') AND lower(btrim(c.modalidade)) = 'contratado' THEN
        RAISE EXCEPTION 'Esta clínica é cliente de verdade (% e contratado): não pode ser a clínica de teste da cobrança. Crie uma clínica nova pelo contratar.html.', btrim(c.status);
      END IF;
    END IF;
    v_txt := rx_central_cfg('cobranca_teste_cliente');
    UPDATE central_config SET valor = COALESCE(d ->> 'cliente_id', ''), atualizado_em = now() WHERE chave = 'cobranca_teste_cliente';
    v_id := rx_central_registrar('cobranca_teste_cliente', jsonb_build_object('cliente_id', COALESCE(d ->> 'cliente_id', ''), 'antes', v_txt), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'telegram', '🧪 Central RXSync: clínica de teste da cobrança ' || CASE WHEN COALESCE(d ->> 'cliente_id', '') = '' THEN 'desligada.'
        ELSE 'agora é ' || (d ->> 'cliente_id') || ' (' || v_nome || '). Plano e cobrança dela mudam mesmo com as chaves desligadas.' END);
  END IF;

  -- ---------- ações sobre uma clínica
  SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
  IF btrim(c.status) = 'Dados apagados' THEN RAISE EXCEPTION 'Os dados desta clínica já foram apagados.'; END IF;
  rec := rx_recursos(c); v_nome := rx_central_nome(c);
  v_teste := rx_central_cfg('cobranca_teste_cliente') = c.cliente_id;

  -- Chave de cada ação (as de plano e cobrança também valem para a clínica de teste da cobrança).
  v_chave := CASE
    WHEN p_acao = 'cliente_editar_empresa' THEN 'editar_empresa' WHEN p_acao = 'cliente_editar_assistente' THEN 'editar_assistente'
    WHEN p_acao = 'cliente_editar_configuracoes' THEN 'editar_configuracoes' WHEN p_acao = 'cliente_editar_recursos' THEN 'editar_recursos'
    WHEN p_acao IN ('editar_limites', 'franquia_aviso_registrar') THEN 'editar_limites'
    WHEN p_acao = 'recurso_liberar' THEN 'liberar_recursos'
    WHEN p_acao = 'plano_trocar' THEN 'editar_plano' WHEN p_acao = 'preco_especial' THEN 'editar_preco'
    WHEN p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar', 'pagamento_receber_dinheiro') THEN 'editar_cobranca'
    WHEN p_acao = 'asaas_foto_atualizar' THEN 'tela_cliente_asaas'
    WHEN p_acao = 'teste_estender' THEN 'editar_teste'
    WHEN p_acao IN ('situacao_suspender', 'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer') THEN 'editar_situacao'
    WHEN p_acao IN ('link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar') THEN 'editar_links' END;
  IF v_chave IS NULL THEN RAISE EXCEPTION 'Ação inválida.'; END IF;
  IF rx_central_cfg(v_chave) <> 'SIM' AND NOT (v_teste AND (p_acao = ANY (COBRANCA) OR v_chave = 'editar_situacao')) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_chave, 'mensagem', 'Edição desligada.'));
  END IF;
  IF p_acao = ANY (COBRANCA) AND btrim(c.interna) = 'SIM' THEN RAISE EXCEPTION 'A clínica interna não tem cobrança (DEC-020).'; END IF;

  -- ---------- edições do cadastro por grupo
  IF p_acao IN ('cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes', 'cliente_editar_recursos', 'editar_limites') THEN
    v_grupo := CASE p_acao WHEN 'cliente_editar_empresa' THEN 'empresa' WHEN 'cliente_editar_assistente' THEN 'assistente'
      WHEN 'cliente_editar_configuracoes' THEN 'configuracoes' WHEN 'cliente_editar_recursos' THEN 'recursos' ELSE 'limites' END;
    IF jsonb_typeof(d -> 'campos') IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Nada para salvar.'; END IF;
    FOR k IN SELECT jsonb_object_keys(d -> 'campos') LOOP
      IF NOT k = ANY (rx_central_campos(v_grupo)) THEN RAISE EXCEPTION 'O campo "%" não é editável aqui.', k; END IF;
      r := rx_central_validar(k, d -> 'campos' ->> k, c, rec);
      IF NOT (r ->> 'ok')::boolean THEN RAISE EXCEPTION '%', r ->> 'mensagem'; END IF;
      IF (r ->> 'valor') IS DISTINCT FROM COALESCE(to_jsonb(c) ->> k, '') THEN
        linha := linha || jsonb_build_object(k, r ->> 'valor');
        antes := antes || jsonb_build_object(k, COALESCE(to_jsonb(c) ->> k, ''));
        depois := depois || jsonb_build_object(k, r ->> 'valor');
      END IF;
    END LOOP;
    IF linha = '{}' THEN RAISE EXCEPTION 'Nada mudou.'; END IF;
    -- "Limitar franquia" só nas condições da cláusula 11.4.
    IF linha ->> 'limitar_franquia' = 'SIM' THEN
      v_txt := rx_central_pode_limitar(c);
      IF v_txt IS NOT NULL THEN RAISE EXCEPTION '%', v_txt; END IF;
    END IF;
    IF v_grupo = 'empresa' THEN
      -- Cópia fixa do aceite antes da primeira edição dos dados da empresa (se ainda não houver).
      INSERT INTO aceites_registro (cliente_id, razao_social, cnpj, tipo_pessoa, representante_nome, representante_cpf, email, telefone,
                                    endereco_faturamento, data_aceite, versao_termos, ip_aceite, aceite_dpa, aceite_termos, user_agent,
                                    plano, valor_mensal, valor_setup, ciclo, forma_pagamento)
      VALUES (c.cliente_id, c.razao_social, c.cnpj, c._tipo_pessoa, c.representante_nome, c.representante_cpf, c.email, c.telefone,
              c.endereco_faturamento, c.data_aceite, c.versao_termos, c.ip_aceite, c.aceite_dpa, c._aceite_termos, c._user_agent,
              c.plano, c.valor_mensal, c.valor_setup, c._ciclo, c._forma_pagamento)
      ON CONFLICT (cliente_id) DO NOTHING;
      -- No registro, CPF e CNPJ vão mascarados.
      SELECT jsonb_object_agg(e.key, rx_central_mascara(e.key, e.value #>> '{}')) INTO antes FROM jsonb_each(antes) e;
      SELECT jsonb_object_agg(e.key, rx_central_mascara(e.key, e.value #>> '{}')) INTO depois FROM jsonb_each(depois) e;
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha || jsonb_build_object('cliente_id', c.cliente_id, 'atualizado_em', agora_txt));
    -- E-mail novo também vai para o cliente no Asaas (como o painel faz).
    IF v_grupo = 'empresa' AND linha ? 'email' AND rx_asaas_id_ok(c.asaas_cliente_id) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'atualizar_email', 'POST', '/customers/' || btrim(c.asaas_cliente_id),
                                     jsonb_build_object('email', linha ->> 'email'), '{}', 'e-mail da empresa mudou na Central', p_sessao);
    END IF;
    v_id := rx_central_registrar('edicao_' || v_grupo, jsonb_build_object('cliente_id', c.cliente_id, 'campos', (SELECT jsonb_agg(x) FROM jsonb_object_keys(linha) x),
              'antes', antes, 'depois', depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', antes, 'depois', depois, 'registro_id', v_id,
        'pode_desfazer', v_grupo <> 'empresa', 'pedido_asaas', v_ped),
      'telegram', '✏️ Central RXSync: ' || v_grupo || ' de ' || v_nome || ' (' || c.cliente_id || ') mudou: '
        || (SELECT string_agg(x, ', ') FROM jsonb_object_keys(linha) x) || '.');
  END IF;

  -- ---------- aviso de limitação da franquia (cláusula 11.4): o Jean confirma que avisou a clínica
  IF p_acao = 'franquia_aviso_registrar' THEN
    v_id := rx_central_registrar('aviso_limitacao_franquia', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Aviso registrado. A limitação pode ser ligada a partir de ' || to_char(hoje + 15, 'DD/MM/YYYY') || ', se a clínica seguir acima da franquia.'),
      'telegram', '📣 Central RXSync: aviso de limitação da franquia registrado para ' || v_nome || ' (' || c.cliente_id || ').');
  END IF;

  -- ---------- liberar recurso de outro plano (DEC-063; os do Enterprise não entram)
  IF p_acao = 'recurso_liberar' THEN
    v_txt := COALESCE(d ->> 'recurso', '');
    IF NOT v_txt = ANY (rx_recursos_liberaveis()) THEN RAISE EXCEPTION 'Este recurso não pode ser liberado (os do Enterprise só com a troca de plano).'; END IF;
    IF NOT rx_plano_essencial(c.plano) THEN RAISE EXCEPTION 'O plano desta clínica já inclui esse recurso.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF COALESCE(d ->> 'ate', '') <> '' THEN
      v_dia := rx_central_dia(d ->> 'ate');
      IF v_dia IS NULL OR v_dia <= hoje THEN RAISE EXCEPTION 'A data de fim precisa ser depois de hoje.'; END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM recursos_liberados WHERE cliente_id = c.cliente_id AND recurso = v_txt AND revogado_em IS NULL AND (ate IS NULL OR ate >= hoje)) THEN
      RAISE EXCEPTION 'Esse recurso já está liberado para esta clínica.';
    END IF;
    -- Liberação vencida (com data de fim no passado) sai do caminho para a nova entrar.
    UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = 'venceu' WHERE cliente_id = c.cliente_id AND recurso = v_txt AND revogado_em IS NULL;
    INSERT INTO recursos_liberados (cliente_id, recurso, motivo, ate, sessao_id) VALUES (c.cliente_id, v_txt, left(v_motivo, 300), v_dia, p_sessao) RETURNING * INTO lib;
    v_id := rx_central_registrar('recurso_liberado', jsonb_build_object('cliente_id', c.cliente_id, 'recurso', v_txt, 'ate', v_dia, 'motivo', v_motivo, 'liberacao_id', lib.id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pode_desfazer', true, 'liberacao_id', lib.id,
        'mensagem', 'Liberado. O botão do recurso continua valendo: se estiver desligado, ligue em "Recursos".'),
      'telegram', '🔓 Central RXSync: "' || v_txt || '" liberado para ' || v_nome || ' (' || c.cliente_id || ')'
        || CASE WHEN v_dia IS NULL THEN ', sem data de fim.' ELSE ' até ' || to_char(v_dia, 'DD/MM/YYYY') || '.' END);
  END IF;

  -- ---------- plano e preço (DEC-064)
  IF p_acao IN ('plano_trocar', 'preco_especial') THEN
    IF btrim(c.status) IN ('Cancelado') THEN RAISE EXCEPTION 'Assinatura encerrada.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF p_acao = 'plano_trocar' THEN
      v_plano := CASE lower(btrim(COALESCE(d ->> 'plano', ''))) WHEN 'essencial' THEN 'Essencial' WHEN 'gestao' THEN 'Gestao' WHEN 'enterprise' THEN 'Enterprise' END;
      IF v_plano IS NULL THEN RAISE EXCEPTION 'Plano inválido (Essencial, Gestao ou Enterprise).'; END IF;
      IF v_plano = btrim(c.plano) THEN RAISE EXCEPTION 'A clínica já está nesse plano.'; END IF;
      IF v_plano = 'Enterprise' THEN
        v_num := rx_central_valor(d ->> 'valor');
        IF v_num <= 0 OR v_num > 100000 THEN RAISE EXCEPTION 'No Enterprise, informe o valor da proposta.'; END IF;
        IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica (proposta aceita).'; END IF;
        v_valor := rx_valor_txt(v_num);
      ELSE
        v_valor := rx_preco_oficial(v_plano, c._ciclo, c._forma_pagamento);
      END IF;
    ELSE
      v_plano := btrim(c.plano);
      v_num := rx_central_valor(d ->> 'valor');
      IF v_num <= 0 OR v_num > 100000 THEN RAISE EXCEPTION 'Valor inválido.'; END IF;
      IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica (obrigatório no preço especial).'; END IF;
      v_valor := rx_valor_txt(v_num);
      IF rx_central_valor(v_valor) = rx_central_valor(c.valor_mensal) THEN RAISE EXCEPTION 'O valor é o mesmo de hoje.'; END IF;
    END IF;
    antes := jsonb_build_object('plano', c.plano, 'valor_mensal', c.valor_mensal);
    depois := jsonb_build_object('plano', v_plano, 'valor_mensal', v_valor);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'plano', v_plano, 'valor_mensal', v_valor, 'atualizado_em', agora_txt));
    -- Com assinatura no Asaas: o 31 atualiza o valor (fila) e grava asaas_valor; sem: vale na primeira cobrança.
    IF rx_asaas_id_ok(c.asaas_assinatura_id) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'atualizar_valor', 'POST', '/subscriptions/' || btrim(c.asaas_assinatura_id),
                 jsonb_build_object('value', rx_central_valor(v_valor), 'updatePendingPayments', true),
                 jsonb_build_object('asaas_valor', rx_central_valor(v_valor)::text), v_motivo, p_sessao);
    END IF;
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, CASE WHEN p_acao = 'plano_trocar' THEN 'troca_plano' ELSE 'preco_especial' END,
            jsonb_build_object('antes', antes, 'depois', depois, 'pedido_asaas', v_ped), left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_id := rx_central_registrar(CASE WHEN p_acao = 'plano_trocar' THEN 'plano_trocado' ELSE 'preco_especial' END,
              jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', depois, 'pedido_asaas', v_ped), p_ip, p_nav, p_sessao);
    v_email := rx_central_email(c, 'Sua assinatura RXSync mudou',
      '<p>Conforme combinado com a nossa equipe, a assinatura de <strong>' || rx_html(v_nome) || '</strong> mudou'
      || CASE WHEN p_acao = 'plano_trocar' THEN ' para o plano <strong>' || CASE v_plano WHEN 'Gestao' THEN 'Gestão Inteligente' ELSE v_plano END || '</strong>' ELSE '' END
      || '. Novo valor: <strong>R$ ' || rx_html(v_valor) || '</strong>' || CASE WHEN v_ped IS NOT NULL THEN ', a partir da próxima cobrança em aberto' ELSE ', na primeira cobrança' END
      || '.</p><p>Este e-mail é o registro da alteração.</p>');
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', antes, 'depois', depois, 'registro_id', v_id, 'pode_desfazer', false, 'pedido_asaas', v_ped),
      'email_clinica', v_email,
      'telegram', '💳 Central RXSync: ' || CASE WHEN p_acao = 'plano_trocar' THEN 'plano' ELSE 'preço especial' END || ' de ' || v_nome || ' (' || c.cliente_id || '): '
        || btrim(c.plano) || ' R$ ' || c.valor_mensal || ' → ' || v_plano || ' R$ ' || v_valor || '.' || CASE WHEN v_ped IS NOT NULL THEN ' Asaas na fila (pedido ' || v_ped || ').' ELSE '' END);
  END IF;

  -- ---------- cobrança no Asaas (DEC-064): tudo vira pedido na fila
  IF p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar', 'pagamento_receber_dinheiro') AND length(v_motivo) < 5 THEN
    RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).';
  END IF;
  IF p_acao IN ('cobranca_vencimento', 'pagamento_receber_dinheiro') THEN
    -- A cobrança precisa estar na foto do Asaas, desta clínica, em aberto.
    SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x
     WHERE f.cliente_id = c.cliente_id AND x ->> 'id' = COALESCE(d ->> 'cobranca_id', '') LIMIT 1;
    IF cob IS NULL OR NOT rx_asaas_id_ok(cob ->> 'id') THEN RAISE EXCEPTION 'Cobrança não encontrada na foto do Asaas desta clínica. Atualize a foto.'; END IF;
    IF cob ->> 'status' NOT IN ('PENDING', 'OVERDUE') THEN RAISE EXCEPTION 'Esta cobrança não está em aberto (%).', cob ->> 'status'; END IF;
  END IF;

  IF p_acao = 'cobranca_proxima_data' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje OR v_dia > hoje + 60 THEN RAISE EXCEPTION 'Data entre amanhã e 60 dias.'; END IF;
    IF NOT rx_asaas_id_ok(c.asaas_assinatura_id) THEN RAISE EXCEPTION 'A clínica ainda não tem assinatura no Asaas.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'proxima_cobranca', 'POST', '/subscriptions/' || btrim(c.asaas_assinatura_id),
               jsonb_build_object('nextDueDate', v_dia::text), '{}', v_motivo, p_sessao);
    v_tg := 'próxima cobrança para ' || to_char(v_dia, 'DD/MM/YYYY');
  ELSIF p_acao = 'cobranca_vencimento' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje OR v_dia > hoje + 60 THEN RAISE EXCEPTION 'Data entre amanhã e 60 dias.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'mudar_vencimento', 'POST', '/payments/' || (cob ->> 'id'),
               jsonb_build_object('dueDate', v_dia::text), '{}', v_motivo, p_sessao);
    v_tg := 'vencimento da cobrança ' || (cob ->> 'id') || ' para ' || to_char(v_dia, 'DD/MM/YYYY');
  ELSIF p_acao = 'pagamento_receber_dinheiro' THEN
    v_num := COALESCE(NULLIF(rx_central_valor(d ->> 'valor'), 0), rx_central_valor(cob ->> 'valor'));
    v_dia := COALESCE(rx_central_dia(d ->> 'data'), hoje);
    IF v_dia > hoje OR v_dia < hoje - 60 THEN RAISE EXCEPTION 'Data do pagamento: hoje ou até 60 dias atrás.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'receber_dinheiro', 'POST', '/payments/' || (cob ->> 'id') || '/receiveInCash',
               jsonb_build_object('paymentDate', v_dia::text, 'value', v_num, 'notifyCustomer', false), '{}', v_motivo, p_sessao);
    v_tg := 'cobrança ' || (cob ->> 'id') || ' recebida em dinheiro (R$ ' || rx_valor_txt(v_num) || ')';
  ELSIF p_acao = 'implantacao_isentar' THEN
    IF rx_central_valor(c.valor_setup) = 0 THEN RAISE EXCEPTION 'A implantação já está isenta.'; END IF;
    IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica.'; END IF;
    IF rx_asaas_id_ok(c.asaas_taxa_id) THEN
      SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x WHERE f.cliente_id = c.cliente_id AND x ->> 'id' = btrim(c.asaas_taxa_id) LIMIT 1;
      IF cob IS NULL THEN RAISE EXCEPTION 'A taxa já foi criada no Asaas e não está na foto. Atualize a foto e tente de novo.'; END IF;
      IF cob ->> 'status' NOT IN ('PENDING', 'OVERDUE') THEN RAISE EXCEPTION 'A taxa não está em aberto (%): estorno fica fora da Central.', cob ->> 'status'; END IF;
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'cancelar_cobranca', 'DELETE', '/payments/' || btrim(c.asaas_taxa_id), '{}', '{}', v_motivo, p_sessao);
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'valor_setup', '0', 'atualizado_em', agora_txt));
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'isencao_implantacao', jsonb_build_object('antes', c.valor_setup, 'pedido_asaas', v_ped), left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_tg := 'implantação isenta (antes R$ ' || c.valor_setup || ')';
  END IF;
  IF p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'pagamento_receber_dinheiro', 'implantacao_isentar') THEN
    v_id := rx_central_registrar(p_acao, jsonb_build_object('cliente_id', c.cliente_id, 'pedido_asaas', v_ped, 'motivo', v_motivo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pedido_asaas', v_ped,
        'mensagem', CASE WHEN v_ped IS NULL THEN 'Pronto.' ELSE 'Pedido na fila: o Asaas é atualizado em até 15 minutos. Acompanhe em "Pedidos ao Asaas".' END),
      'telegram', '💳 Central RXSync: ' || v_tg || ' — ' || v_nome || ' (' || c.cliente_id || ').' || CASE WHEN v_ped IS NOT NULL THEN ' Pedido ' || v_ped || ' na fila.' ELSE '' END);
  END IF;

  IF p_acao = 'asaas_foto_atualizar' THEN
    IF NOT rx_asaas_id_ok(c.asaas_cliente_id) THEN RAISE EXCEPTION 'A clínica ainda não tem cadastro no Asaas.'; END IF;
    IF EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = c.cliente_id AND tipo = 'foto' AND status IN ('pendente', 'enviando')) THEN
      RAISE EXCEPTION 'Já há uma atualização da foto na fila.';
    END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'foto', 'GET', '/payments?customer=' || btrim(c.asaas_cliente_id) || '&limit=20', '{}', '{}', 'atualizar a foto', p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pedido_asaas', v_ped, 'mensagem', 'A foto do Asaas é atualizada em até 15 minutos.'));
  END IF;

  -- ---------- estender o teste (DEC-065): até 30 dias a mais no total, com aviso no Telegram
  IF p_acao = 'teste_estender' THEN
    IF lower(btrim(c.modalidade)) <> 'teste' THEN RAISE EXCEPTION 'A clínica não está em teste.'; END IF;
    IF btrim(c.status) NOT IN ('Ativo', 'Teste encerrado') OR rx_central_dia(c.trial_fim) IS NULL OR btrim(c.data_golive) = '' THEN
      RAISE EXCEPTION 'Só dá para estender um teste que já foi ao ar (com data de fim).';
    END IF;
    IF COALESCE(d ->> 'dias', '') !~ '^\d{1,2}$' OR (d ->> 'dias')::int NOT BETWEEN 1 AND 30 THEN RAISE EXCEPTION 'Dias: de 1 a 30.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF (SELECT COALESCE(sum((detalhe ->> 'dias')::int), 0) FROM combinados_comerciais WHERE cliente_id = c.cliente_id AND tipo = 'extensao_teste')
       + (d ->> 'dias')::int > 30 THEN
      RAISE EXCEPTION 'O teste só pode ganhar até 30 dias a mais no total.';
    END IF;
    v_dia := GREATEST(rx_central_dia(c.trial_fim), hoje - 1) + (d ->> 'dias')::int;
    -- Se a cobrança do fim do teste já foi criada, o vencimento dela vai junto (pela fila; precisa estar na foto).
    IF btrim(c.asaas_cobranca_em) <> '' AND rx_asaas_id_ok(c.asaas_assinatura_id) THEN
      SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x
       WHERE f.cliente_id = c.cliente_id AND x ->> 'assinatura' = btrim(c.asaas_assinatura_id) AND x ->> 'status' IN ('PENDING', 'OVERDUE')
       ORDER BY x ->> 'vencimento' LIMIT 1;
      IF cob IS NULL THEN RAISE EXCEPTION 'A cobrança do fim do teste já existe e não está na foto do Asaas. Atualize a foto e tente de novo.'; END IF;
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'mudar_vencimento', 'POST', '/payments/' || (cob ->> 'id'), jsonb_build_object('dueDate', v_dia::text), '{}', v_motivo, p_sessao);
    END IF;
    antes := jsonb_build_object('trial_fim', c.trial_fim, 'status', c.status, 'ativo', c.ativo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'trial_fim', v_dia::text, 'atualizado_em', agora_txt, 'expurgo_aviso', '')
          -- Sem o aviso de fim, o 25 avisa de novo 2 dias antes e o 30 não cobra antes disso (o pedido feito no painel fica).
          || CASE WHEN btrim(c.trial_aviso) !~ '^painel ' THEN jsonb_build_object('trial_aviso', '') ELSE '{}' END
          || CASE WHEN btrim(c.status) = 'Teste encerrado' THEN jsonb_build_object('status', 'Ativo', 'ativo', 'SIM') ELSE '{}' END;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha);
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'extensao_teste', jsonb_build_object('dias', (d ->> 'dias')::int, 'antes', c.trial_fim, 'depois', v_dia, 'pedido_asaas', v_ped),
            left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_id := rx_central_registrar('teste_estendido', jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em', 'pedido_asaas', v_ped), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pedido_asaas', v_ped,
        'mensagem', 'Teste até ' || to_char(v_dia, 'DD/MM/YYYY') || '.'),
      'telegram', '⏳ Central RXSync: teste de ' || v_nome || ' (' || c.cliente_id || ') estendido em ' || (d ->> 'dias') || ' dia(s), até '
        || to_char(v_dia, 'DD/MM/YYYY') || '.' || CASE WHEN btrim(c.status) = 'Teste encerrado' THEN ' A assistente voltou a atender.' ELSE '' END);
  END IF;

  -- ---------- situação (DEC-065)
  IF p_acao IN ('situacao_suspender', 'cancelamento_agendar') AND COALESCE(d ->> 'confirmacao_cliente', '') <> c.cliente_id THEN
    RAISE EXCEPTION 'Para confirmar, digite o código da clínica (%).', c.cliente_id;
  END IF;
  IF p_acao = 'situacao_suspender' THEN
    IF COALESCE(d ->> 'suspensao_motivo', '') NOT IN ('equipe', 'inadimplencia') THEN RAISE EXCEPTION 'Motivo da suspensão: equipe ou inadimplencia.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF btrim(c.status) IN ('Suspenso', 'Cancelado', 'Teste encerrado') THEN RAISE EXCEPTION 'A clínica já está %.', btrim(c.status); END IF;
    antes := jsonb_build_object('status', c.status, 'ativo', c.ativo, 'suspenso_em', c.suspenso_em, 'suspensao_motivo', c.suspensao_motivo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Suspenso', 'ativo', 'NAO', 'suspenso_em', hoje::text,
                                'suspensao_motivo', d ->> 'suspensao_motivo', 'atualizado_em', agora_txt);
    v_tg := '⛔ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') SUSPENSA (' || (d ->> 'suspensao_motivo') || '). A assistente parou de atender.';
  ELSIF p_acao = 'situacao_reativar' THEN
    IF btrim(c.status) <> 'Suspenso' THEN RAISE EXCEPTION 'A clínica não está suspensa.'; END IF;
    antes := jsonb_build_object('status', c.status, 'ativo', c.ativo, 'suspenso_em', c.suspenso_em, 'suspensao_motivo', c.suspensao_motivo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Ativo', 'ativo', 'SIM', 'suspenso_em', '', 'suspensao_motivo', '',
                                'inadimplencia_aviso', '', 'atualizado_em', agora_txt);
    v_tg := '✅ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') reativada. A assistente voltou a atender.';
  ELSIF p_acao = 'situacao_pausar' THEN
    -- Pausa a pedido da clínica (cláusula 8.4): só desliga o atendimento automático; a mensalidade continua.
    IF upper(btrim(c.ativo)) <> 'SIM' THEN RAISE EXCEPTION 'A assistente já está parada.'; END IF;
    antes := jsonb_build_object('ativo', c.ativo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'NAO', 'atualizado_em', agora_txt);
    v_tg := '⏸️ Central RXSync: assistente de ' || v_nome || ' (' || c.cliente_id || ') PAUSADA a pedido (cláusula 8.4).';
  ELSIF p_acao = 'situacao_retomar' THEN
    IF upper(btrim(c.ativo)) = 'SIM' THEN RAISE EXCEPTION 'A assistente já está atendendo.'; END IF;
    IF btrim(c.status) IN ('Suspenso', 'Teste encerrado', 'Cancelado') THEN RAISE EXCEPTION 'A clínica está %: use "Reativar" (ou estenda o teste).', btrim(c.status); END IF;
    antes := jsonb_build_object('ativo', c.ativo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'SIM', 'atualizado_em', agora_txt);
    v_tg := '▶️ Central RXSync: assistente de ' || v_nome || ' (' || c.cliente_id || ') voltou a atender.';
  ELSIF p_acao = 'cancelamento_agendar' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje THEN RAISE EXCEPTION 'A data do cancelamento precisa ser depois de hoje.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF btrim(c.status) = 'Cancelado' OR rx_central_dia(c.cancelar_em) IS NOT NULL THEN RAISE EXCEPTION 'Já há cancelamento agendado ou feito.'; END IF;
    antes := jsonb_build_object('cancelar_em', c.cancelar_em);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', v_dia::text, 'atualizado_em', agora_txt);
    v_email := rx_central_email(c, 'Encerramento da assinatura RXSync agendado',
      '<p>O encerramento da assinatura de <strong>' || rx_html(v_nome) || '</strong> foi agendado para <strong>' || to_char(v_dia, 'DD/MM/YYYY') || '</strong>.</p>');
    v_tg := '🗓️ Central RXSync: cancelamento de ' || v_nome || ' (' || c.cliente_id || ') agendado para ' || to_char(v_dia, 'DD/MM/YYYY') || ' (o 31 executa).';
  ELSIF p_acao = 'cancelamento_desfazer' THEN
    v_dia := rx_central_dia(c.cancelar_em);
    IF v_dia IS NULL THEN RAISE EXCEPTION 'Não há cancelamento agendado.'; END IF;
    IF v_dia <= hoje OR btrim(c.status) = 'Cancelado' THEN RAISE EXCEPTION 'O cancelamento já foi processado.'; END IF;
    antes := jsonb_build_object('cancelar_em', c.cancelar_em);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', '', 'atualizado_em', agora_txt);
    v_email := rx_central_email(c, 'Cancelamento desfeito — RXSync',
      '<p>O encerramento da assinatura de <strong>' || rx_html(v_nome) || '</strong> que estava agendado foi desfeito. Tudo continua como antes.</p>');
    v_tg := '↩️ Central RXSync: cancelamento de ' || v_nome || ' (' || c.cliente_id || ') desfeito.';
  END IF;
  IF p_acao IN ('situacao_suspender', 'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer') THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha);
    v_id := rx_central_registrar(p_acao, jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em', 'motivo', v_motivo),
              p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em'),
      'email_clinica', v_email, 'telegram', v_tg);
  END IF;

  -- ---------- links (DEC-065): o e-mail vai sempre para o e-mail do cadastro; o token nunca volta para a página
  IF p_acao IN ('link_painel_reenviar', 'link_painel_novo') THEN
    IF btrim(c.token_autoedicao) = '' THEN RAISE EXCEPTION 'A clínica ainda não tem painel (ele nasce no go-live).'; END IF;
    v_txt := CASE WHEN p_acao = 'link_painel_novo' THEN rx_token_28() ELSE btrim(c.token_autoedicao) END;
    IF p_acao = 'link_painel_novo' THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'token_autoedicao', v_txt, 'atualizado_em', agora_txt));
    END IF;
    v_email := rx_central_email(c, 'Seu link do Painel RXSync',
      '<p>Este é o link do Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>'
      || CASE WHEN p_acao = 'link_painel_novo' THEN ' (o link antigo deixou de funcionar)' ELSE '' END || ':</p>'
      || '<p><a href="https://rxsync.com.br/autoedicao.html?t=' || v_txt || '">Abrir o painel</a></p><p>Guarde este link: ele é o seu acesso.</p>');
  ELSIF p_acao = 'link_conectar_reenviar' THEN
    IF btrim(c.token_conexao) = '' THEN RAISE EXCEPTION 'A clínica não tem link de conexão (ele nasce no fim do onboarding).'; END IF;
    v_email := rx_central_email(c, 'Seu link para conectar o WhatsApp — RXSync',
      '<p>Este é o link para conectar o WhatsApp de <strong>' || rx_html(v_nome) || '</strong> à RXSync:</p>'
      || '<p><a href="https://rxsync.com.br/conectar.html?t=' || btrim(c.token_conexao) || '">Conectar o WhatsApp</a></p>');
  END IF;
  IF v_email IS NULL THEN RAISE EXCEPTION 'O e-mail do cadastro é inválido: corrija em "Empresa" antes.'; END IF;
  v_id := rx_central_registrar(CASE p_acao WHEN 'link_painel_novo' THEN 'token_painel_novo' ELSE 'link_reenviado' END,
            jsonb_build_object('cliente_id', c.cliente_id, 'link', CASE WHEN p_acao = 'link_conectar_reenviar' THEN 'conectar' ELSE 'painel' END), p_ip, p_nav, p_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'mensagem', 'Pronto: o link vai para o e-mail do cadastro.'),
    'email_clinica', v_email,
    'telegram', '🔗 Central RXSync: ' || CASE p_acao WHEN 'link_painel_novo' THEN 'token NOVO do painel (o antigo parou)' WHEN 'link_painel_reenviar' THEN 'link do painel reenviado'
      ELSE 'link de conexão reenviado' END || ' — ' || v_nome || ' (' || c.cliente_id || ').');
END $$;

-- ============================================================ funções da Central reescritas (027 e 028) com a aba Clientes

-- Ficha (sql/027) com a parte nova.
CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  v := jsonb_build_object(
    'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'razao_social', c.razao_social, 'representante', c.representante_nome,
    'email', c.email, 'telefone', c.telefone, 'plano', btrim(c.plano), 'status', btrim(c.status),
    'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
    'valor_mensal', rx_central_valor(c.valor_mensal), 'valor_setup', rx_central_valor(c.valor_setup), 'ciclo', c._ciclo,
    'forma_pagamento', c._forma_pagamento, 'aceite', rx_central_dia(c.data_aceite), 'versao_termos', c.versao_termos,
    'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim), 'onboarding', btrim(c.onboarding_status),
    'onboarding_expira', rx_central_dia(c.onboarding_expira), 'cancelar_em', rx_central_dia(c.cancelar_em),
    'suspenso_em', rx_central_dia(c.suspenso_em), 'aviso_atraso_em', rx_central_dia(c.inadimplencia_aviso),
    'ultimo_pagamento', rx_central_dia(c.asaas_ultimo_pagamento), 'origem', c._origem, 'sistema_gestao', c.sistema_gestao,
    'cidade', btrim(c._cidade) || CASE WHEN btrim(c._uf) <> '' THEN '/' || btrim(c._uf) ELSE '' END,
    'limites', jsonb_build_object('franquia_mensagens', c.franquia_mensagens, 'limitar_franquia', c.limitar_franquia,
                                  'dono_limite_dia', c.dono_limite_dia, 'relac_limite_dia', c.relac_limite_dia),
    'funcoes', jsonb_build_object('documentos', c.func_documentos, 'agendamento', c.func_agendamento, 'briefing', c.func_briefing,
      'lembretes', c.func_lembretes, 'fila', c.func_fila, 'feriados', c.func_feriados, 'reservio', c.func_reservio,
      'regras_linguagem', c.func_regras_linguagem, 'reconhecer', c.func_reconhecer, 'tipo_visita', c.func_tipo_visita,
      'empilhamento', c.func_empilhamento, 'medicos', c.func_medicos, 'preconsulta', c.func_preconsulta,
      'retorno', c.func_retorno, 'reativacao', c.func_reativacao, 'pesquisa', c.pesquisa_ativa,
      'assistente_dono', c.assistente_dono_ativa, 'link_agendamento', c.link_agendamento_ativo),
    'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
    'mensagens_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens WHERE cliente_id = c.cliente_id
                        AND dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date),
    'uso_30d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'recebidas', recebidas, 'enviadas', enviadas) ORDER BY dia), '[]')
                  FROM uso_mensagens WHERE cliente_id = c.cliente_id AND dia > rx_central_hoje() - 30),
    'medicos_ativos', (SELECT count(*) FROM medicos WHERE cliente_id = c.cliente_id AND ativo),
    'whatsapp', (SELECT to_jsonb(w) - 'cliente_id' FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id),
    'integracao', (SELECT jsonb_build_object('plataforma', plataforma, 'ativo', ativo, 'status', status, 'ultima_sync', ultima_sync,
                                             'ultimo_erro', ultimo_erro) FROM integracoes_agenda WHERE cliente_id = c.cliente_id LIMIT 1),
    'chaves_api_ativas', (SELECT count(*) FROM api_chaves WHERE cliente_id = c.cliente_id AND revogada_em IS NULL),
    'avisos_eventos', (SELECT jsonb_build_object('ativo', ativo, 'servidor', substring(url FROM '^https://([^/]+)'), 'atualizado_em', atualizado_em)
                         FROM avisos_destinos WHERE cliente_id = c.cliente_id),
    'ultimos_avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('recebido_em', recebido_em, 'categoria', categoria, 'tipo', tipo) ORDER BY recebido_em DESC), '[]')
                         FROM (SELECT * FROM central_avisos WHERE cliente_id = c.cliente_id ORDER BY recebido_em DESC LIMIT 20) t),
    'pode_reenviar_onboarding', btrim(c.status) = 'Aguardando dados' AND btrim(c.interna) <> 'SIM');
  -- Aba Clientes (sql/029): a parte completa só com a chave tela_cliente_completa (começa desligada).
  v := v || jsonb_build_object('suspensao_motivo', c.suspensao_motivo);
  IF rx_central_cfg('tela_cliente_completa') = 'SIM' THEN
    v := v || jsonb_build_object('completa', rx_central_ficha_completa(c));
  END IF;
  IF rx_central_cfg('tela_agregados_pacientes') = 'SIM' THEN
    v := v || jsonb_build_object('pacientes', (SELECT count(*) FROM pacientes WHERE cliente_id = c.cliente_id));
  END IF;
  RETURN jsonb_build_object('ok', true, 'cliente', v);
END $$;

-- A função que o workflow 04 chama (sql/028) com as ações da aba Clientes.
CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean;
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL));

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');

  ELSIF p_acao = 'senha_nova' THEN
    -- A senha é conferida antes do código: senha curta não gasta tentativa.
    IF length(COALESCE(d->>'senha', '')) < 12 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 12 caracteres.'));
    END IF;
    r := rx_central_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    v_primeira := a.senha_hash IS NULL;
    UPDATE central_acesso SET senha_hash = crypt(d->>'senha', gen_salt('bf', 12)), senha_trocada_em = now(), atualizado_em = now() WHERE id = 1;
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE encerrada_em IS NULL;
    UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;   -- códigos de entrada pendentes também caem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  ELSIF p_acao = 'config' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'chaves', (SELECT jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'descricao', descricao, 'fase', fase, 'so_por_sql', so_por_sql) ORDER BY fase, chave) FROM central_config),
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao)));

  ELSIF p_acao = 'ligar_chave' THEN
    -- Sem código (DEC-062): só "CONFIRMAR", como nas edições. Chave "só por SQL" continua recusada (DEC-057).
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Digite CONFIRMAR para confirmar.'));
    END IF;
    SELECT * INTO k FROM central_config WHERE chave = d->>'chave' FOR UPDATE;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave desconhecida.'));
    END IF;
    IF k.so_por_sql THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta chave só muda por SQL num pull request (DEC-057).'));
    END IF;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  -- Aba Clientes (sql/029): ações novas e os limites (com as regras da cláusula 11.4). O desfazer das edições novas
  -- fica aqui; o das antigas continua na rx_central_editar.
  IF p_acao IN ('cliente_sensivel', 'cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes',
                'cliente_editar_recursos', 'editar_limites', 'franquia_aviso_registrar', 'recurso_liberar', 'recurso_revogar',
                'plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                'pagamento_receber_dinheiro', 'asaas_foto_atualizar', 'teste_estender', 'cobranca_teste_definir', 'situacao_suspender',
                'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer',
                'link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar', 'chave_api_limites')
     OR (p_acao = 'desfazer' AND EXISTS (SELECT 1 FROM central_registro rg WHERE rg.id = NULLIF(d->>'registro_id', '')::bigint
                                          AND rg.evento = ANY (rx_central_desfaziveis()))) THEN
    BEGIN
      RETURN rx_central_cliente(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Edições (fase 3)
  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'chave_api_revogar', 'aviso_destino_definir',
                'aviso_destino_desligar', 'desfazer') THEN
    BEGIN
      RETURN rx_central_editar(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Telas (leitura)
  v_tela := CASE p_acao WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
    WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
    WHEN 'funil' THEN 'tela_funil' WHEN 'sessoes' THEN 'tela_sessoes' WHEN 'funil_completo' THEN 'tela_funil_completo'
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes' END;
  IF v_tela IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF rx_central_cfg(v_tela) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_tela, 'mensagem', 'Esta tela está desligada.'));
  END IF;
  r := CASE p_acao
    WHEN 'inicio' THEN rx_central_tela_inicio()
    WHEN 'clientes' THEN rx_central_tela_clientes()
    WHEN 'cliente' THEN rx_central_tela_cliente(d->>'cliente_id')
    WHEN 'dinheiro' THEN rx_central_tela_dinheiro()
    WHEN 'uso' THEN rx_central_tela_uso()
    WHEN 'sistema' THEN rx_central_tela_sistema()
    WHEN 'avisos' THEN rx_central_tela_avisos(d)
    WHEN 'funil' THEN rx_central_tela_funil()
    WHEN 'sessoes' THEN rx_central_tela_sessoes(v_sessao)
    WHEN 'funil_completo' THEN rx_central_tela_funil_completo()
    WHEN 'registro' THEN rx_central_tela_registro()
    WHEN 'chaves_api' THEN rx_central_tela_chaves_api()
    WHEN 'agregados' THEN rx_central_tela_agregados() END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;

-- Limpeza (sql/028) com as tabelas novas.
CREATE OR REPLACE FUNCTION rx_central_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'; n int;
BEGIN
  DELETE FROM central_registro WHERE quando < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('registro', n);
  DELETE FROM central_avisos WHERE recebido_em < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos', n);
  DELETE FROM central_falhas WHERE quando < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('falhas', n);
  DELETE FROM pedidos_demonstracao WHERE criado_em < now() - interval '180 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_demonstracao', n);
  DELETE FROM indicadores_dia WHERE dia < rx_central_hoje() - interval '25 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('indicadores', n);
  DELETE FROM central_desafios WHERE expira_em < now() - interval '1 day';
  -- Aba Clientes (sql/029): pedidos ao Asaas 12 meses; foto e liberações de clínica com os dados apagados (DEC-038).
  DELETE FROM central_pedidos_asaas WHERE criado_em < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_asaas', n);
  DELETE FROM asaas_fotos f USING cadastro c WHERE c.cliente_id = f.cliente_id AND btrim(c.status) = 'Dados apagados';
  DELETE FROM recursos_liberados l USING cadastro c WHERE c.cliente_id = l.cliente_id AND btrim(c.status) = 'Dados apagados';
  -- Sessões: a linha sai 30 dias depois do fim (a entrada e a saída continuam no registro, 12 meses).
  DELETE FROM central_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '30 minutes')) < now() - interval '30 days';
  RETURN r;
END $$;
