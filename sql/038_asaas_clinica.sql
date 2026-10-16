-- RXSync: cobrança pelo Asaas DA CLÍNICA, um link de pagamento por consulta (DEC-092; pacote "pagamento, agenda e
--   exclusão", PR 2). NÃO tem nada a ver com o Asaas da própria RXSync (workflows 30 e 31, tabela cadastro.asaas_*).
-- O que é:
--   1) a ligação da clínica com a conta Asaas DELA (integracoes_pagamento): a chave da API cifrada com a mesma
--      chave_integracao do token do Reservio (config_segredos), que nunca volta ao navegador; o código público que vai no
--      endereço do aviso e o resumo (sha256) do token que o Asaas manda em cada aviso;
--   2) os links de pagamento criados para cada consulta (pagamentos_consulta), sem nome nem telefone do paciente;
--   3) o valor da consulta: por tipo de consulta (modo médicos) e o valor padrão da clínica;
--   4) o registro dos aceites de documentos feitos depois da contratação (aceites_documentos), como o "li e concordo" dos
--      Termos v4 ao conectar o Asaas; imutável, como o aceites_registro;
--   5) as funções: o link da consulta passa a vir do Asaas quando a clínica conectou a conta e a consulta tem valor
--      (rx_pagamento_dados; sem Asaas ou sem valor, vale o link fixo do sql/037); a remarcação leva junto o link pago; o
--      workflow 32 lê a chave só pelas funções rx_pagamento_asaas_*; o aviso do Asaas só marca a consulta como paga
--      depois de conferir o token e de reler o pagamento no Asaas; aviso de pagamento que não é de um link criado pela
--      RXSync é descartado sem gravar (ajuste B do Jean).
-- Quem usa: workflow 32 (todas as funções rx_pagamento_asaas_*), workflow 10 (rx_pagamento_a_enviar, que agora devolve
--   também as consultas que precisam de link do Asaas), workflow 11 (rx_pagamento_link, sem mudança de uso), workflow 24
--   (valor padrão e valor do tipo), workflows 25 e 31 (rx_clinica_apagar, que passa a apagar as tabelas novas).
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE ... IF NOT EXISTS / CREATE OR REPLACE FUNCTION e o gatilho
--   recriado; não apaga nada nem muda dado que já existe.
SET client_min_messages = warning;

-- 1) Ligação com o Asaas da clínica. Uma por clínica.
CREATE TABLE IF NOT EXISTS integracoes_pagamento (
  cliente_id          text        PRIMARY KEY,                    -- a clínica
  plataforma          text        NOT NULL DEFAULT 'asaas',       -- por enquanto só 'asaas'
  ativo               boolean     NOT NULL DEFAULT true,          -- false = desligada (não cobra pelo Asaas; vale o link fixo)
  chave_cripto        bytea       NOT NULL,                       -- chave da API do Asaas da clínica, cifrada com chave_integracao (nunca volta ao navegador)
  ambiente            text        NOT NULL,                       -- producao ou sandbox, pelo começo da chave (só informação na tela)
  conta_nome          text        NOT NULL DEFAULT '',            -- nome da conta no Asaas, para a clínica conferir (só o nome)
  webhook_id          text        NOT NULL DEFAULT '',            -- código do aviso criado no Asaas da clínica (para apagar ao desconectar)
  webhook_publico     text        NOT NULL UNIQUE,                -- código sorteado que vai no endereço do aviso (?c=...); nunca é o cliente_id
  webhook_token_hash  text        NOT NULL,                       -- sha256 (hex) do token que o Asaas manda no cabeçalho asaas-access-token
  status              text        NOT NULL DEFAULT 'ok',          -- ok ou erro (último contato com o Asaas)
  ultimo_erro         text,                                       -- última mensagem de erro, sem dado de paciente; vazio = nenhum
  conectado_em        timestamptz NOT NULL DEFAULT now(),         -- quando a clínica conectou
  atualizado_em       timestamptz NOT NULL DEFAULT now()          -- última mudança
);

-- 2) Links de pagamento do Asaas, um por consulta (o paciente preenche os dados dele na página do Asaas; aqui não fica
--    nome, telefone nem CPF).
CREATE TABLE IF NOT EXISTS pagamentos_consulta (
  id              bigserial     PRIMARY KEY,                      -- número interno
  cliente_id      text          NOT NULL,                         -- a clínica
  agendamento_id  bigint        NOT NULL,                         -- a consulta (na remarcação, passa para a consulta nova)
  plataforma      text          NOT NULL DEFAULT 'asaas',         -- por enquanto só 'asaas'
  link_id         text          NOT NULL,                         -- código do link de pagamento no Asaas (vem em payment.paymentLink no aviso)
  url             text          NOT NULL,                         -- endereço do link que o paciente recebe
  valor           numeric(10,2) NOT NULL CHECK (valor > 0),       -- valor cobrado
  situacao        text          NOT NULL DEFAULT 'aberto',        -- aberto, pago, estornado, valor_diferente ou desativado
  cobranca_id     text,                                           -- código da cobrança paga no Asaas (pay_...); vazio = ainda não pago
  valor_pago      numeric(10,2),                                  -- valor que o Asaas confirmou; vazio = ainda não pago
  criado_em       timestamptz   NOT NULL DEFAULT now(),           -- quando o link foi criado
  pago_em         timestamptz,                                    -- quando o Asaas confirmou; vazio = não pago
  desativado_em   timestamptz                                     -- quando o link foi desativado (consulta cancelada, passou, paga por outro meio ou desconectou)
);
CREATE UNIQUE INDEX IF NOT EXISTS pagamentos_consulta_link ON pagamentos_consulta (cliente_id, link_id);
CREATE INDEX IF NOT EXISTS pagamentos_consulta_agendamento ON pagamentos_consulta (cliente_id, agendamento_id);
CREATE INDEX IF NOT EXISTS pagamentos_consulta_abertos ON pagamentos_consulta (cliente_id) WHERE situacao = 'aberto';

-- 3) Valor da consulta.
ALTER TABLE tipos_consulta ADD COLUMN IF NOT EXISTS valor numeric(10,2) CHECK (valor IS NULL OR (valor > 0 AND valor <= 100000)); -- valor cobrado pelo Asaas neste tipo; vazio = valor padrão da clínica
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pagamento_valor_padrao text NOT NULL DEFAULT ''; -- valor da consulta sem tipo (ex.: 350.00); vazio = sem cobrança pelo Asaas (vale o link fixo)

-- 4) Aceites de documentos depois da contratação (ex.: Termos v4 ao conectar o Asaas). Não é editado nem apagado.
CREATE TABLE IF NOT EXISTS aceites_documentos (
  id          bigserial   PRIMARY KEY,                -- número
  cliente_id  text        NOT NULL,                   -- a clínica
  documento   text        NOT NULL,                   -- termos (por enquanto)
  versao      text        NOT NULL,                   -- versão aceita (ex.: 2026-10-v4)
  contexto    text        NOT NULL,                   -- onde foi aceito (ex.: asaas_clinica = tela de conectar o Asaas no painel)
  ip          text        NOT NULL DEFAULT '',        -- IP de quem aceitou
  user_agent  text        NOT NULL DEFAULT '',        -- navegador de quem aceitou (até 300 letras)
  aceito_em   timestamptz NOT NULL DEFAULT now()      -- quando
);
CREATE INDEX IF NOT EXISTS aceites_documentos_cliente ON aceites_documentos (cliente_id, documento, versao);
CREATE OR REPLACE FUNCTION rx_aceite_documento_imutavel() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'aceites_documentos não é editado nem apagado (prova do aceite).';
END $$;
DROP TRIGGER IF EXISTS aceites_documentos_imutavel ON aceites_documentos;
CREATE TRIGGER aceites_documentos_imutavel BEFORE UPDATE OR DELETE ON aceites_documentos
  FOR EACH ROW EXECUTE FUNCTION rx_aceite_documento_imutavel();

-- Valor em texto ("350", "350,00", "350.00") para número. Vazio, zero, negativo ou acima de 100.000 = NULL. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_valor_dinheiro(p text) RETURNS numeric LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE v numeric;
BEGIN
  IF btrim(COALESCE(p, '')) !~ '^\d{1,6}([.,]\d{1,2})?$' THEN RETURN NULL; END IF;
  v := replace(btrim(p), ',', '.')::numeric;
  RETURN CASE WHEN v > 0 AND v <= 100000 THEN round(v, 2) END;
EXCEPTION WHEN others THEN RETURN NULL;
END $$;

-- 5) O que vale para o pagamento desta consulta: {modo, link, valor} ou NULL (nada a mandar).
--   - mesmas travas do sql/037: botão func_pagamento_link, lembrete (pagamento_no_lembrete), consulta confirmada, não
--     bloqueio, não paga, ainda não começou; no modo médicos, médico com 'paga_consultorio' = NULL;
--   - modo 'asaas': a clínica tem o Asaas conectado E a consulta tem valor (o do tipo, no modo médicos, senão o valor
--     padrão). link = o link do Asaas já criado para a consulta (aberto) ou NULL (o workflow 32 cria);
--   - modo 'fixo': o link do tipo (modo médicos) ou o link geral (sql/037). Sem link fixo, NULL.
CREATE OR REPLACE FUNCTION rx_pagamento_dados(p_cliente text, p_agendamento bigint, p_lembrete boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c record; a record; v_modo boolean; v_tipo_link text; v_tipo_valor numeric; v_valor numeric; v_link text;
BEGIN
  SELECT x.func_pagamento_link, x.pagamento_link, x.pagamento_no_lembrete, x.pagamento_valor_padrao INTO c
  FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND OR upper(btrim(c.func_pagamento_link)) <> 'SIM' THEN RETURN NULL; END IF;
  IF p_lembrete AND upper(btrim(c.pagamento_no_lembrete)) <> 'SIM' THEN RETURN NULL; END IF;
  SELECT g.status, g.servico, g.pago_em, g.inicio, g.medico_id, g.tipo_consulta_id INTO a
  FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND OR a.status <> 'confirmado' OR COALESCE(a.servico, '') = 'BLOQUEIO' OR a.pago_em IS NOT NULL
     OR a.inicio <= now() THEN
    RETURN NULL;
  END IF;
  v_modo := rx_modo_medicos(p_cliente);
  IF v_modo THEN
    IF a.medico_id IS NOT NULL AND COALESCE((SELECT f.ligado FROM funcoes_medico f WHERE f.cliente_id = p_cliente
         AND f.medico_id = a.medico_id AND f.funcao = 'paga_consultorio'), false) THEN
      RETURN NULL;
    END IF;
    IF a.tipo_consulta_id IS NOT NULL THEN
      SELECT rx_link_https(t.link_pagamento), t.valor INTO v_tipo_link, v_tipo_valor FROM tipos_consulta t
      WHERE t.cliente_id = p_cliente AND t.id = a.tipo_consulta_id;
    END IF;
  END IF;
  v_valor := COALESCE(v_tipo_valor, rx_valor_dinheiro(c.pagamento_valor_padrao));
  IF v_valor IS NOT NULL AND EXISTS (SELECT 1 FROM integracoes_pagamento i WHERE i.cliente_id = p_cliente AND i.ativo) THEN
    SELECT p.url INTO v_link FROM pagamentos_consulta p
    WHERE p.cliente_id = p_cliente AND p.agendamento_id = p_agendamento AND p.situacao = 'aberto' AND p.valor = v_valor
    ORDER BY p.id DESC LIMIT 1;
    RETURN jsonb_build_object('modo', 'asaas', 'link', v_link, 'valor', v_valor);
  END IF;
  v_link := COALESCE(v_tipo_link, rx_link_https(c.pagamento_link));
  IF v_link IS NULL THEN RETURN NULL; END IF;
  RETURN jsonb_build_object('modo', 'fixo', 'link', v_link, 'valor', NULL);
END $$;

-- O link desta consulta, ou NULL (mesma assinatura do sql/037; o workflow 11 usa). No modo Asaas, só o link já criado:
-- a rotina do workflow 32 cria antes os links das consultas que vão receber lembrete.
CREATE OR REPLACE FUNCTION rx_pagamento_link(p_cliente text, p_agendamento bigint, p_lembrete boolean DEFAULT false)
RETURNS text LANGUAGE sql STABLE AS $$
  SELECT rx_pagamento_dados(p_cliente, p_agendamento, p_lembrete) ->> 'link'
$$;

-- Remarcação pela IA (regras do sql/037, ajuste C). No modo Asaas, o link pago passa para a consulta nova.
CREATE OR REPLACE FUNCTION rx_pagamento_herdar(p_cliente text, p_agendamento bigint) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE n record; v_ids bigint[];
BEGIN
  SELECT g.id, g.paciente_id, g.conversa_id INTO n FROM agendamentos g
  WHERE g.cliente_id = p_cliente AND g.id = p_agendamento AND g.criado_por = 'ia' AND g.status = 'confirmado'
    AND g.pago_em IS NULL AND g.paciente_id IS NOT NULL AND g.conversa_id IS NOT NULL;
  IF NOT FOUND THEN RETURN false; END IF;
  IF (SELECT count(*) FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.paciente_id = n.paciente_id
        AND g.conversa_id = n.conversa_id AND g.criado_por = 'ia' AND g.status = 'confirmado'
        AND g.criado_em > now() - interval '30 minutes') <> 1 THEN
    RETURN false;
  END IF;
  SELECT array_agg(o.id) INTO v_ids FROM agendamentos o
  WHERE o.cliente_id = p_cliente AND o.id <> n.id AND o.paciente_id = n.paciente_id AND o.conversa_id = n.conversa_id
    AND o.status = 'cancelado' AND o.alterado_por = 'ia' AND o.alterado_em > now() - interval '30 minutes'
    AND o.pago_em IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM agendamentos h WHERE h.cliente_id = p_cliente AND h.pago_herdado_de = o.id);
  IF COALESCE(array_length(v_ids, 1), 0) <> 1 THEN RETURN false; END IF;
  UPDATE agendamentos SET pago_em = (SELECT o.pago_em FROM agendamentos o WHERE o.id = v_ids[1]),
                          pago_origem = 'remarcada', pago_herdado_de = v_ids[1]
  WHERE id = n.id AND pago_em IS NULL;
  IF NOT FOUND THEN RETURN false; END IF;
  UPDATE pagamentos_consulta SET agendamento_id = n.id
  WHERE cliente_id = p_cliente AND agendamento_id = v_ids[1] AND situacao = 'pago';
  RETURN true;
END $$;

-- Workflow 10, depois de a IA responder (sql/037): agora devolve [{id, inicio, modo, link, valor}]. Modo 'asaas' sem
-- link = o workflow 10 pede ao 32 para criar. Modo 'fixo' sem link não entra. No máximo 3. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_pagamento_a_enviar(p_cliente text, p_conversa bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r record; v jsonb; v_saida jsonb := '[]'::jsonb;
BEGIN
  IF COALESCE(p_cliente, '') = '' OR p_conversa IS NULL THEN RETURN v_saida; END IF;
  FOR r IN SELECT g.id, g.inicio FROM agendamentos g
           WHERE g.cliente_id = p_cliente AND g.conversa_id = p_conversa AND g.criado_por = 'ia'
             AND g.status = 'confirmado' AND g.pagamento_link_enviado_em IS NULL
             AND g.criado_em > now() - interval '30 minutes'
           ORDER BY g.inicio LIMIT 3 LOOP
    PERFORM rx_pagamento_herdar(p_cliente, r.id);
    v := rx_pagamento_dados(p_cliente, r.id, false);
    IF v IS NOT NULL AND (v ->> 'modo' = 'asaas' OR v ->> 'link' IS NOT NULL) THEN
      v_saida := v_saida || (jsonb_build_object('id', r.id, 'inicio', r.inicio) || v);
    END IF;
  END LOOP;
  RETURN v_saida;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_pagamento_a_enviar: %', SQLERRM;
  RETURN '[]'::jsonb;
END $$;

-- Ambiente pela chave: produção começa com $aact_prod_, sandbox com $aact_hmlg_. Outra coisa = NULL (chave recusada).
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_ambiente(p_chave text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN length(COALESCE(p_chave, '')) > 300 THEN NULL
              WHEN COALESCE(p_chave, '') ~ '^\$aact_prod_\S{20,}$' THEN 'producao'
              WHEN COALESCE(p_chave, '') ~ '^\$aact_hmlg_\S{20,}$' THEN 'sandbox' END
$$;

-- Painel (workflow 32, /pagamento-clinica): acha a clínica pelo token do painel e prepara a ação. Devolve
-- {ok, cliente_id, nome_exibicao, email, situacao{...}} e, conforme a ação:
--   conectar: publico e token novos (o 32 cria o aviso no Asaas com eles);
--   desconectar: a chave (decifrada, só para o 32 apagar o aviso e desativar os links abertos), webhook_id e links_abertos.
-- A chave nunca entra em 'situacao' (o que volta ao navegador). Nunca dá erro: falha = {ok: false, erro}.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_situacao(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT jsonb_build_object('conectado', i.ativo, 'ambiente', i.ambiente, 'conta_nome', i.conta_nome,
                     'desde', i.conectado_em, 'status', i.status, 'ultimo_erro', i.ultimo_erro,
                     'links_abertos', (SELECT count(*) FROM pagamentos_consulta p WHERE p.cliente_id = i.cliente_id AND p.situacao = 'aberto'),
                     'pagos_30_dias', (SELECT count(*) FROM pagamentos_consulta p WHERE p.cliente_id = i.cliente_id AND p.situacao = 'pago' AND p.pago_em > now() - interval '30 days'))
                   FROM integracoes_pagamento i WHERE i.cliente_id = p_cliente),
                  jsonb_build_object('conectado', false))
$$;

CREATE OR REPLACE FUNCTION rx_pagamento_asaas_painel(p_token text, p_acao text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c record; i record; v jsonb;
BEGIN
  IF COALESCE(p_token, '') !~ '^[A-Za-z0-9]{28}$' OR COALESCE(p_acao, '') NOT IN ('situacao', 'conectar', 'desconectar') THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'dados');
  END IF;
  SELECT x.cliente_id, x.nome_exibicao, x.email, x.ativo INTO c FROM cadastro x
  WHERE x.token_autoedicao = p_token ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND OR COALESCE(c.cliente_id, '') = '' THEN RETURN jsonb_build_object('ok', false, 'erro', 'token'); END IF;
  v := jsonb_build_object('ok', true, 'acao', p_acao, 'cliente_id', c.cliente_id, 'nome_exibicao', COALESCE(c.nome_exibicao, ''),
                          'email', lower(btrim(COALESCE(c.email, ''))), 'situacao', rx_pagamento_asaas_situacao(c.cliente_id));
  SELECT * INTO i FROM integracoes_pagamento WHERE cliente_id = c.cliente_id;
  IF p_acao = 'conectar' THEN
    IF FOUND THEN RETURN v || jsonb_build_object('ok', false, 'erro', 'ja_conectado'); END IF;
    RETURN v || jsonb_build_object('publico', rx_token_28(), 'token', rx_token_28() || rx_token_28());
  ELSIF p_acao = 'desconectar' THEN
    IF NOT FOUND THEN RETURN v || jsonb_build_object('ok', false, 'erro', 'nao_conectado'); END IF;
    RETURN v || jsonb_build_object('chave', pgp_sym_decrypt(i.chave_cripto, (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')),
      'webhook_id', i.webhook_id,
      'links_abertos', COALESCE((SELECT jsonb_agg(p.link_id ORDER BY p.id DESC) FROM (SELECT * FROM pagamentos_consulta p
                                  WHERE p.cliente_id = c.cliente_id AND p.situacao = 'aberto' ORDER BY p.id DESC LIMIT 30) p), '[]'::jsonb));
  END IF;
  RETURN v;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_pagamento_asaas_painel: %', SQLERRM;
  RETURN jsonb_build_object('ok', false, 'erro', 'interno');
END $$;

-- Conectar (depois que o 32 conferiu a chave no Asaas e criou o aviso): grava a chave cifrada, o resumo do token e o
-- aceite dos Termos (aceites_documentos). Recusa chave com formato errado. Devolve {ok, situacao} ou {ok: false, erro}.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_conectar(p_cliente text, p_chave text, p_conta_nome text, p_webhook_id text,
  p_publico text, p_token text, p_versao_termos text, p_ip text, p_user_agent text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_amb text := rx_pagamento_asaas_ambiente(p_chave);
BEGIN
  IF COALESCE(p_cliente, '') = '' OR v_amb IS NULL OR COALESCE(p_publico, '') !~ '^[A-Za-z0-9]{28}$'
     OR length(COALESCE(p_token, '')) < 32 OR COALESCE(p_versao_termos, '') = '' THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'dados');
  END IF;
  INSERT INTO integracoes_pagamento (cliente_id, chave_cripto, ambiente, conta_nome, webhook_id, webhook_publico, webhook_token_hash)
  VALUES (p_cliente, pgp_sym_encrypt(p_chave, (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')), v_amb,
          left(btrim(COALESCE(p_conta_nome, '')), 120), left(btrim(COALESCE(p_webhook_id, '')), 80), p_publico,
          encode(digest(p_token, 'sha256'), 'hex'));
  INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
  VALUES (p_cliente, 'termos', p_versao_termos, 'asaas_clinica', left(btrim(COALESCE(p_ip, '')), 60), left(COALESCE(p_user_agent, ''), 300));
  RETURN jsonb_build_object('ok', true, 'situacao', rx_pagamento_asaas_situacao(p_cliente));
EXCEPTION WHEN unique_violation THEN
  RETURN jsonb_build_object('ok', false, 'erro', 'ja_conectado');
END $$;

-- Desconectar: apaga a chave e marca os links abertos como desativados (o 32 já tentou apagá-los no Asaas). Os links
-- pagos ficam (histórico da consulta).
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_desconectar(p_cliente text) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  UPDATE pagamentos_consulta SET situacao = 'desativado', desativado_em = now() WHERE cliente_id = p_cliente AND situacao = 'aberto';
  DELETE FROM integracoes_pagamento WHERE cliente_id = p_cliente;
  RETURN jsonb_build_object('ok', true, 'situacao', rx_pagamento_asaas_situacao(p_cliente));
END $$;

-- Workflow 10 → 32: prepara os links a criar. Confere de novo, no banco, cada consulta da lista (o 10 não decide o
-- valor). Devolve {ok, chave, nome_exibicao, fuso, itens: [{id, inicio, valor}]} só das consultas no modo Asaas e ainda
-- sem link; {ok: false} se a clínica não tem Asaas.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_preparar(p_cliente text, p_ids jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c record; v_itens jsonb := '[]'::jsonb; r record; d jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM integracoes_pagamento i WHERE i.cliente_id = p_cliente AND i.ativo) OR jsonb_typeof(p_ids) <> 'array' THEN
    RETURN jsonb_build_object('ok', false);
  END IF;
  SELECT x.nome_exibicao, x.fuso_horario INTO c FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  FOR r IN SELECT g.id, g.inicio FROM agendamentos g WHERE g.cliente_id = p_cliente
             AND g.id IN (SELECT (e #>> '{}')::bigint FROM jsonb_array_elements(p_ids) e WHERE (e #>> '{}') ~ '^\d{1,15}$')
           ORDER BY g.inicio LIMIT 20 LOOP
    d := rx_pagamento_dados(p_cliente, r.id, false);
    IF d ->> 'modo' = 'asaas' AND d ->> 'link' IS NULL THEN
      v_itens := v_itens || jsonb_build_object('id', r.id, 'inicio', r.inicio, 'valor', (d ->> 'valor')::numeric);
    END IF;
  END LOOP;
  RETURN jsonb_build_object('ok', true, 'itens', v_itens, 'nome_exibicao', COALESCE(c.nome_exibicao, ''),
    'fuso', COALESCE(NULLIF(btrim(c.fuso_horario), ''), 'America/Sao_Paulo'),
    'chave', pgp_sym_decrypt((SELECT i.chave_cripto FROM integracoes_pagamento i WHERE i.cliente_id = p_cliente),
                             (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')));
END $$;

-- Grava os links que o 32 criou: [{id, link_id, url, valor}]. Só para consulta da clínica; link repetido é ignorado.
-- Devolve quantos gravou.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_links(p_cliente text, p_links jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  IF jsonb_typeof(p_links) <> 'array' THEN RETURN 0; END IF;
  INSERT INTO pagamentos_consulta (cliente_id, agendamento_id, link_id, url, valor)
  SELECT p_cliente, g.id, x.link_id, x.url, x.valor
  FROM jsonb_to_recordset(p_links) AS x(id bigint, link_id text, url text, valor numeric)
  JOIN agendamentos g ON g.cliente_id = p_cliente AND g.id = x.id
  WHERE COALESCE(x.link_id, '') ~ '^[A-Za-z0-9_-]{1,64}$' AND rx_link_https(x.url) IS NOT NULL AND x.valor > 0
  ON CONFLICT (cliente_id, link_id) DO NOTHING;
  GET DIAGNOSTICS n = ROW_COUNT;
  UPDATE integracoes_pagamento SET status = 'ok', ultimo_erro = NULL, atualizado_em = now() WHERE cliente_id = p_cliente AND n > 0;
  RETURN n;
END $$;

-- Erro ao falar com o Asaas da clínica (só a mensagem do Asaas, sem dado de paciente).
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_erro(p_cliente text, p_erro text) RETURNS void LANGUAGE sql AS $$
  UPDATE integracoes_pagamento SET status = 'erro', ultimo_erro = left(COALESCE(p_erro, ''), 300), atualizado_em = now()
  WHERE cliente_id = p_cliente;
$$;

-- Aviso do Asaas (workflow 32, /asaas-clinica?c=<publico>). Confere o token pelo resumo (sha256) e diz se o aviso
-- interessa: evento de pagamento (PAYMENT_RECEIVED, PAYMENT_CONFIRMED ou PAYMENT_REFUNDED) de um link criado pela
-- RXSync para a clínica. Devolve {valido, interessa} e, se interessa, {cliente_id, pc_id, chave} para o 32 reler o
-- pagamento no Asaas. NÃO grava nada (aviso que não interessa é descartado sem gravar; ajuste B).
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_aviso(p_publico text, p_token text, p_evento text, p_link_id text)
RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE i record; v_pc bigint;
BEGIN
  IF COALESCE(p_publico, '') !~ '^[A-Za-z0-9]{28}$' OR length(COALESCE(p_token, '')) < 32 THEN
    RETURN jsonb_build_object('valido', false, 'interessa', false);
  END IF;
  SELECT * INTO i FROM integracoes_pagamento WHERE webhook_publico = p_publico AND ativo;
  IF NOT FOUND OR i.webhook_token_hash <> encode(digest(p_token, 'sha256'), 'hex') THEN
    RETURN jsonb_build_object('valido', false, 'interessa', false);
  END IF;
  IF COALESCE(p_evento, '') NOT IN ('PAYMENT_RECEIVED', 'PAYMENT_CONFIRMED', 'PAYMENT_REFUNDED') OR COALESCE(p_link_id, '') = '' THEN
    RETURN jsonb_build_object('valido', true, 'interessa', false);
  END IF;
  SELECT p.id INTO v_pc FROM pagamentos_consulta p WHERE p.cliente_id = i.cliente_id AND p.link_id = p_link_id;
  IF v_pc IS NULL THEN RETURN jsonb_build_object('valido', true, 'interessa', false); END IF;
  RETURN jsonb_build_object('valido', true, 'interessa', true, 'cliente_id', i.cliente_id, 'pc_id', v_pc,
    'chave', pgp_sym_decrypt(i.chave_cripto, (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')));
END $$;

-- Depois de reler o pagamento no Asaas (GET /payments/{id}): marca a consulta como paga (origem asaas) ou desfaz no
-- estorno. Só vale se o pagamento relido é do mesmo link. Valor menor que o cobrado não marca (fica 'valor_diferente',
-- para a equipe da clínica ver). Devolve {ok, acao}.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_confirmar(p_cliente text, p_pc_id bigint, p_pagamento jsonb)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE pc record; v_status text := COALESCE(p_pagamento ->> 'status', ''); v_valor numeric; v_pago boolean;
BEGIN
  SELECT * INTO pc FROM pagamentos_consulta WHERE id = p_pc_id AND cliente_id = p_cliente FOR UPDATE;
  IF NOT FOUND OR COALESCE(p_pagamento ->> 'paymentLink', '') <> pc.link_id OR COALESCE(p_pagamento ->> 'id', '') !~ '^pay_[A-Za-z0-9]{1,64}$' THEN
    RETURN jsonb_build_object('ok', false, 'acao', 'nao_confere');
  END IF;
  v_valor := CASE WHEN COALESCE(p_pagamento ->> 'value', '') ~ '^\d{1,7}(\.\d{1,2})?$' THEN (p_pagamento ->> 'value')::numeric END;
  IF v_status IN ('RECEIVED', 'CONFIRMED', 'RECEIVED_IN_CASH') THEN
    IF v_valor IS NULL OR v_valor < pc.valor THEN
      UPDATE pagamentos_consulta SET situacao = 'valor_diferente', cobranca_id = p_pagamento ->> 'id', valor_pago = v_valor WHERE id = pc.id;
      RETURN jsonb_build_object('ok', true, 'acao', 'valor_diferente');
    END IF;
    UPDATE pagamentos_consulta SET situacao = 'pago', cobranca_id = p_pagamento ->> 'id', valor_pago = v_valor,
                                   pago_em = COALESCE(pago_em, now()) WHERE id = pc.id;
    PERFORM rx_agenda_pago(p_cliente, pc.agendamento_id, true, 'asaas');
    RETURN jsonb_build_object('ok', true, 'acao', 'pago');
  ELSIF v_status = 'REFUNDED' THEN
    UPDATE pagamentos_consulta SET situacao = 'estornado' WHERE id = pc.id;
    SELECT (pago_origem = 'asaas') INTO v_pago FROM agendamentos WHERE cliente_id = p_cliente AND id = pc.agendamento_id;
    IF v_pago THEN PERFORM rx_agenda_pago(p_cliente, pc.agendamento_id, false, 'asaas'); END IF;
    RETURN jsonb_build_object('ok', true, 'acao', 'estornado');
  END IF;
  RETURN jsonb_build_object('ok', true, 'acao', 'ignorado');
END $$;

-- Rotina do 32 (a cada 15 minutos), por clínica com o Asaas ligado:
--   desativar: links abertos de consulta cancelada, apagada, já paga por outro meio ou que já começou (até 30);
--   gerar: consultas confirmadas e não pagas das próximas 75 horas que vão receber lembrete com o link
--          (pagamento_no_lembrete) e ainda não têm link do Asaas (até 20).
-- Devolve [{cliente_id, chave, nome_exibicao, fuso, desativar: [{pc_id, link_id}], gerar: [{id, inicio, valor}]}],
-- só das clínicas com algo a fazer.
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_rotina() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE i record; v_saida jsonb := '[]'::jsonb; v_des jsonb; v_ger jsonb; r record; d jsonb; c record;
BEGIN
  FOR i IN SELECT * FROM integracoes_pagamento WHERE ativo LOOP
    SELECT COALESCE(jsonb_agg(jsonb_build_object('pc_id', x.id, 'link_id', x.link_id)), '[]'::jsonb) INTO v_des FROM (
      SELECT p.id, p.link_id FROM pagamentos_consulta p LEFT JOIN agendamentos g ON g.cliente_id = p.cliente_id AND g.id = p.agendamento_id
      WHERE p.cliente_id = i.cliente_id AND p.situacao = 'aberto'
        AND (g.id IS NULL OR g.status <> 'confirmado' OR g.pago_em IS NOT NULL OR g.inicio <= now())
      ORDER BY p.id LIMIT 30) x;
    v_ger := '[]'::jsonb;
    FOR r IN SELECT g.id, g.inicio FROM agendamentos g
             WHERE g.cliente_id = i.cliente_id AND g.status = 'confirmado' AND g.pago_em IS NULL AND COALESCE(g.servico, '') <> 'BLOQUEIO'
               AND g.inicio > now() AND g.inicio < now() + interval '75 hours'
               AND NOT EXISTS (SELECT 1 FROM pagamentos_consulta p WHERE p.cliente_id = g.cliente_id AND p.agendamento_id = g.id AND p.situacao = 'aberto')
             ORDER BY g.inicio LIMIT 20 LOOP
      d := rx_pagamento_dados(i.cliente_id, r.id, true);
      IF d ->> 'modo' = 'asaas' AND d ->> 'link' IS NULL THEN
        v_ger := v_ger || jsonb_build_object('id', r.id, 'inicio', r.inicio, 'valor', (d ->> 'valor')::numeric);
      END IF;
    END LOOP;
    IF jsonb_array_length(v_des) > 0 OR jsonb_array_length(v_ger) > 0 THEN
      SELECT x.nome_exibicao, x.fuso_horario INTO c FROM cadastro x WHERE x.cliente_id = i.cliente_id ORDER BY x.row_number LIMIT 1;
      v_saida := v_saida || jsonb_build_object('cliente_id', i.cliente_id, 'desativar', v_des, 'gerar', v_ger,
        'nome_exibicao', COALESCE(c.nome_exibicao, ''), 'fuso', COALESCE(NULLIF(btrim(c.fuso_horario), ''), 'America/Sao_Paulo'),
        'chave', pgp_sym_decrypt(i.chave_cripto, (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')));
    END IF;
  END LOOP;
  RETURN v_saida;
END $$;

-- Links desativados pela rotina (o Asaas confirmou, ou o link já não existia lá).
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_desativados(p_cliente text, p_pc_ids jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  UPDATE pagamentos_consulta SET situacao = 'desativado', desativado_em = now()
  WHERE cliente_id = p_cliente AND situacao = 'aberto'
    AND id IN (SELECT (e #>> '{}')::bigint FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_pc_ids) = 'array' THEN p_pc_ids ELSE '[]'::jsonb END) e
               WHERE (e #>> '{}') ~ '^\d{1,15}$');
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;

-- Fim do teste (workflow 25) e do contrato (workflow 31): a mesma função do sql/026, agora também com as tabelas do
-- Asaas da clínica. O aviso criado no Asaas da clínica fica lá: sem a chave e sem a linha, os avisos que chegarem são
-- recusados pelo token (rx_pagamento_asaas_aviso).
CREATE OR REPLACE FUNCTION rx_clinica_apagar(p_cliente_id text) RETURNS json LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'::jsonb; n int;
BEGIN
  IF COALESCE(btrim(p_cliente_id), '') = '' THEN RAISE EXCEPTION 'rx_clinica_apagar: cliente vazio'; END IF;
  -- Asaas da clínica (sql/038): a chave cifrada e os links das consultas. O registro do aceite (aceites_documentos)
  -- fica, como o aceites_registro: é prova do contrato.
  DELETE FROM pagamentos_consulta    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pagamentos', n);
  DELETE FROM integracoes_pagamento  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao_pagamento', n);
  DELETE FROM respostas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('respostas', n);
  DELETE FROM perguntas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('perguntas', n);
  DELETE FROM agendamentos          WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('agendamentos', n);
  DELETE FROM grade_horarios        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('grade', n);
  DELETE FROM fila_espera           WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('fila', n);
  DELETE FROM documentos_recebidos  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('documentos', n);
  DELETE FROM uso_mensagens         WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('uso', n);
  DELETE FROM integracoes_agenda    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao', n);
  DELETE FROM feriados_config       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('feriados', n);
  DELETE FROM grade_medicos         WHERE cliente_id = p_cliente_id;
  DELETE FROM funcoes_medico        WHERE cliente_id = p_cliente_id;
  DELETE FROM tipos_consulta        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('tipos', n);
  DELETE FROM medicos               WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('medicos', n);
  DELETE FROM relacionamento_envios WHERE cliente_id = p_cliente_id;
  DELETE FROM api_envios            WHERE cliente_id = p_cliente_id;
  DELETE FROM api_uso               WHERE cliente_id = p_cliente_id;
  DELETE FROM api_chaves            WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('chaves', n);
  DELETE FROM avisos_saida          WHERE cliente_id = p_cliente_id;
  DELETE FROM avisos_destinos       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos_destino', n);
  DELETE FROM clinica_ultimo_envio  WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes_juntados    WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes_exclusoes   WHERE cliente_id = p_cliente_id;
  DELETE FROM importacoes_pacientes WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes             WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pacientes', n);
  RETURN r::json;
END $$;

