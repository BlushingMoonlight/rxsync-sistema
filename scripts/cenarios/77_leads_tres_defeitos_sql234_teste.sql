-- Teste do sql/234 (DEC-425): a clínica ligada a dois leads aparece uma vez só nos Leads (#525), a clínica interna nunca é "a
-- conta igual" (#511) e o cadastro novo acha o lead de antes pelo telefone (#509).
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, as clínicas, os telefones e os e-mails são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/77_leads_tres_defeitos_sql234_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_situacao';
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.leads(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_leads(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;
CREATE FUNCTION pg_temp.ac(p interval) RETURNS text LANGUAGE sql AS $$ SELECT to_char(now() AT TIME ZONE 'America/Sao_Paulo' - p, 'YYYY-MM-DD HH24:MI:SS') $$;
CREATE FUNCTION pg_temp.pedir(p_nome text, p_email text, p_tel text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta_pedir(jsonb_build_object('nome', p_nome, 'email', p_email, 'whatsapp', p_tel, 'aceite', true), '10.0.0.9', 'iPad · Safari') $$;

UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
DELETE FROM uso_mensagens; DELETE FROM conta_codigos; DELETE FROM cadastro;

-- ============================================================ 1) uma clínica, uma linha nos Leads
-- Dois leads da mesma clínica: um pelo telefone, outro pelo e-mail. Mais uma clínica ligada a um lead só, e uma em teste.
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES
  ('Pessoa Um', 'Clínica Dupla', 'um234@exemplo.com.br', '48900002341', now() - interval '5 hours'),
  ('Pessoa Dois', 'Clínica Dupla', 'dois234@exemplo.com.br', '48900002342', now() - interval '4 hours'),
  ('Pessoa Tres', 'Clínica Simples', 'tres234@exemplo.com.br', '48900002343', now() - interval '4 hours'),
  ('Pessoa Quatro', 'Clínica Teste', 'quatro234@exemplo.com.br', '48900002344', now() - interval '4 hours'),
  ('Pessoa Solta', 'Clínica Solta', 'solta234@exemplo.com.br', '48900002345', now() - interval '4 hours');
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite, trial_fim) VALUES
  -- o telefone da clínica é o do lead Um e o e-mail é o do lead Dois
  ('CLI-D234', 'Clínica Dupla', 'Pessoa Um', 'dois234@exemplo.com.br', '48900002341', 'Ativo', 'contratado', 'SIM', '', pg_temp.ac('2 hours'), ''),
  ('CLI-S234', 'Clínica Simples', 'Pessoa Tres', 'tres234@exemplo.com.br', '48900002343', 'Ativo', 'contratado', 'SIM', '', pg_temp.ac('2 hours'), ''),
  ('CLI-T234', 'Clínica Teste', 'Pessoa Quatro', 'quatro234@exemplo.com.br', '48900002344', 'Em teste', 'teste', 'SIM', '', pg_temp.ac('2 hours'), '2026-12-30');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM rx_leads_funil() WHERE cliente_id = 'CLI-D234'),
  'antes de tudo: o funil tem de fato os dois leads da mesma clínica (a regra de um por clínica fica na Central)');
SELECT pg_temp.ok((SELECT r->'dados'->'contagem' = '{"sem_resposta": 1, "sem_resposta_24h": 0, "conversa": 0, "teste": 1, "contratou": 2, "encerrados": 0}'::jsonb
                     FROM pg_temp.leads('leads', '{"visao": "contratou"}') r),
  'a contagem: a clínica dupla conta uma vez (Contratou 2: a dupla e a simples; Em teste 1; Sem resposta 1)');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'leads') = 2 AND (SELECT count(DISTINCT x->>'cliente_id') FROM jsonb_array_elements(r->'dados'->'leads') x) = 2
                     FROM pg_temp.leads('leads', '{"visao": "contratou"}') r),
  'a lista do Contratou: duas linhas, uma por clínica, e a lista bate com a contagem');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'leads') = 1 FROM pg_temp.leads('leads', '{"visao": "teste"}') r)
                  AND (SELECT jsonb_array_length(r->'dados'->'leads') = 1 FROM pg_temp.leads('leads', '{"visao": "sem_resposta"}') r),
  'as outras etapas seguem com a sua pessoa');
-- A que fica é a de atividade mais nova (o aceite da clínica é mais novo que os dois leads, então a ordem final é a do lead).
SELECT pg_temp.ok((SELECT x->>'id' = (SELECT lead FROM rx_leads_funil() WHERE cliente_id = 'CLI-D234' ORDER BY ultimo DESC, lead LIMIT 1)
                     FROM pg_temp.leads('leads', '{"visao": "contratou"}') r, jsonb_array_elements(r->'dados'->'leads') x WHERE x->>'cliente_id' = 'CLI-D234'),
  'fica a linha do lead de atividade mais nova');
-- Os dois leads continuam abrindo a ficha, com a etapa.
SELECT pg_temp.ok((SELECT bool_and(pg_temp.leads('lead', jsonb_build_object('id', f.lead))->'dados'->>'etapa' = 'contratou') FROM rx_leads_funil() f WHERE f.cliente_id = 'CLI-D234'),
  'os dois leads da clínica dupla abrem e dizem Contratou');

-- ============================================================ 2) a clínica interna nunca é a conta igual
DELETE FROM cadastro; DELETE FROM pedidos_demonstracao;
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite) VALUES
  ('CLI-000', 'Clínica Interna', 'Pessoa Interna', 'interna234@exemplo.com.br', '41900002350', 'Ativo', 'contratado', 'SIM', 'SIM', '2026-01-01 10:00:00'),
  ('CLI-L2A', '', 'Lead Dois A', 'interna234@exemplo.com.br', '41900002351', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-L2B', '', 'Lead Dois B', 'outro234@exemplo.com.br', '41900002350', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-R2', 'Clínica Real', 'Pessoa Real', 'real234@exemplo.com.br', '41900002352', 'Ativo', 'contratado', 'SIM', '', '2026-11-01 10:00:00'),
  ('CLI-L2C', '', 'Lead Dois C', 'real234@exemplo.com.br', '41900002353', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-X2', 'Clínica Marcada', 'Pessoa Marcada', 'marcada234@exemplo.com.br', '41900002354', 'Ativo', 'contratado', 'SIM', 'SIM', '2026-11-01 10:00:00'),
  ('CLI-L2D', '', 'Lead Dois D', 'marcada234@exemplo.com.br', '41900002355', 'Lead sem aceite', '', 'NAO', '', '');
SELECT pg_temp.ok((SELECT rx_cadastro_conta_igual(c) IS NULL OR (rx_cadastro_conta_igual(c)).cliente_id IS NULL FROM cadastro c WHERE c.cliente_id = 'CLI-L2A'),
  'o lead com o e-mail da clínica interna: sem conta igual');
SELECT pg_temp.ok((SELECT (rx_cadastro_conta_igual(c)).cliente_id IS NULL FROM cadastro c WHERE c.cliente_id = 'CLI-L2B'),
  'o lead com o telefone da clínica interna (CLI-000): sem conta igual');
SELECT pg_temp.ok((SELECT (rx_cadastro_conta_igual(c)).cliente_id IS NULL FROM cadastro c WHERE c.cliente_id = 'CLI-L2D'),
  'o lead com o e-mail de uma clínica marcada como interna: sem conta igual');
SELECT pg_temp.ok((SELECT (rx_cadastro_conta_igual(c)).cliente_id = 'CLI-R2' FROM cadastro c WHERE c.cliente_id = 'CLI-L2C'),
  'a clínica de verdade continua sendo a conta igual');
SELECT pg_temp.ok((SELECT rx_central_lead_repetido('CLI-L2B') IS NULL AND rx_central_lead_repetido('CLI-L2C') ->> 'conta' = 'CLI-R2'),
  'a ficha: sem lead repetido para a interna, com ele para a de verdade');

-- ============================================================ 3) o lead de antes com o mesmo telefone
-- O pedido nunca aproveita nem regrava o lead de outro e-mail; depois que a conta nasce (e-mail confirmado), o lead antigo com
-- o mesmo telefone é o lead repetido dela (DEC-396), sem a conta herdar nada.
CREATE FUNCTION pg_temp.confirmar(p_email text, p_codigo_id bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  UPDATE conta_codigos SET codigo_hash = crypt('234234', gen_salt('bf', 4)) WHERE id = p_codigo_id;
  RETURN rx_conta_confirmar(jsonb_build_object('email', p_email, 'codigo', '234234'), '10.0.0.9', 'iPad · Safari');
END $$;
DELETE FROM cadastro; DELETE FROM conta_codigos;
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite,
                      aceite_whatsapp, utm_source, utm_campaign) VALUES
  ('CLI-A3', '', 'Pessoa Antiga', 'antigo234@exemplo.com.br', '(41) 90000-2361', 'Lead sem aceite', '', 'NAO', '', '', 'SIM', 'antiga', 'antiga'),
  ('CLI-G3', '', 'Pessoa Mesmo Email', 'mesmo234@exemplo.com.br', '41900002365', 'Lead sem aceite', '', 'NAO', '', '', '', '', '');
CREATE TEMP TABLE r1 AS SELECT pg_temp.pedir('Pessoa Nova A', 'novo234@exemplo.com.br', '41900002361') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM r1)
                  AND (SELECT count(*) FROM cadastro) = 3
                  AND (SELECT cliente_id FROM conta_codigos ORDER BY id DESC LIMIT 1) <> 'CLI-A3'
                  AND (SELECT (email, representante_nome, aceite_whatsapp, utm_source) = ('antigo234@exemplo.com.br', 'Pessoa Antiga', 'SIM', 'antiga')
                         FROM cadastro WHERE cliente_id = 'CLI-A3'),
  'o pedido com outro e-mail e o telefone do lead antigo: nasce o cadastro novo, e o lead antigo fica como estava');
CREATE TEMP TABLE r6 AS SELECT pg_temp.pedir('Pessoa Mesmo Email', 'mesmo234@exemplo.com.br', '41900002366') AS r;
SELECT pg_temp.ok((SELECT cliente_id FROM conta_codigos ORDER BY id DESC LIMIT 1) = 'CLI-G3' AND (SELECT count(*) FROM cadastro) = 3,
  'o mesmo e-mail continua achando o lead, como antes');
-- A confirma: a conta nasce com os dados de A, e o lead antigo do mesmo telefone vira o lead repetido dela.
CREATE TEMP TABLE c1 AS SELECT pg_temp.confirmar('novo234@exemplo.com.br', (SELECT (r->>'codigo_id')::bigint FROM r1)) AS r;
CREATE TEMP TABLE cli_a AS SELECT r->'resposta'->>'cliente_id' AS c FROM c1;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM c1) AND (SELECT c FROM cli_a) <> 'CLI-A3'
                  AND (SELECT (email, representante_nome) = ('novo234@exemplo.com.br', 'Pessoa Nova A') AND COALESCE(utm_source, '') = '' AND COALESCE(aceite_whatsapp, '') <> 'SIM'
                         FROM cadastro WHERE cliente_id = (SELECT c FROM cli_a)),
  'A confirma: a conta nasce no cadastro novo, com os dados de A e nada herdado do lead antigo (nem aceite do WhatsApp, nem utm)');
SELECT pg_temp.ok((SELECT (rx_cadastro_conta_igual(c)).cliente_id = (SELECT c FROM cli_a) FROM cadastro c WHERE c.cliente_id = 'CLI-A3')
                  AND rx_central_lead_repetido('CLI-A3') ->> 'conta' = (SELECT c FROM cli_a),
  'depois da conta nascer, o lead antigo do mesmo telefone é o lead repetido dela (DEC-396)');

-- O bloqueio do revisor: A pede com o e-mail dela e o telefone X; B, de outro IP, pede com o e-mail dela e o mesmo telefone.
DELETE FROM cadastro; DELETE FROM conta_codigos;
-- Uma clínica que indica (a do cenário 55), para A pedir com o código de indicação dela.
INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, cnpj, status, modalidade, plano, valor_mensal, asaas_ultimo_pagamento, interna)
VALUES ('CLI-I234', 'Clínica Que Indica', 'i234@exemplo.com.br', '48900002379', '33.333.333/0001-33', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-20', '');
UPDATE central_config SET valor = 'sandbox' WHERE chave = 'asaas_ambiente';
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) SELECT 'asaas_ambiente', 'sandbox', 'teste', 4, true
 WHERE NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'asaas_ambiente');
UPDATE central_config SET valor = '' WHERE chave = 'cobranca_teste_cliente';
UPDATE central_config SET valor = 'SIM' WHERE chave = 'indicacao_ligada';
CREATE TEMP TABLE ra AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Pessoa A', 'email', 'a234@exemplo.com.br', 'whatsapp', '41900002370', 'aceite', true,
  'aceite_whatsapp', true, 'utm_source', 'campanhaa', 'origem', 'https://rxsync.com.br/criar-conta/',
  'indicacao', (SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-I234')), '10.0.1.1', 'iPad · Safari') AS r;
CREATE TEMP TABLE cli_pa AS SELECT cliente_id AS c FROM conta_codigos WHERE id = (SELECT (r->>'codigo_id')::bigint FROM ra);
CREATE TEMP TABLE rb AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Pessoa B', 'email', 'b234@exemplo.com.br', 'whatsapp', '41900002370', 'aceite', true),
  '10.0.2.2', 'Android · Chrome') AS r;
CREATE TEMP TABLE cli_pb AS SELECT cliente_id AS c FROM conta_codigos WHERE id = (SELECT (r->>'codigo_id')::bigint FROM rb);
SELECT pg_temp.ok((SELECT c FROM cli_pa) <> (SELECT c FROM cli_pb)
                  AND (SELECT (email, representante_nome) = ('a234@exemplo.com.br', 'Pessoa A') AND indicacao_recebida <> '' AND _origem <> '' FROM cadastro WHERE cliente_id = (SELECT c FROM cli_pa))
                  AND (SELECT (email, representante_nome) = ('b234@exemplo.com.br', 'Pessoa B') AND COALESCE(aceite_whatsapp, '') <> 'SIM' AND COALESCE(utm_source, '') = ''
                         AND COALESCE(_origem, '') = '' AND COALESCE(indicacao_recebida, '') = '' FROM cadastro WHERE cliente_id = (SELECT c FROM cli_pb)),
  'B pede com o mesmo telefone: B ganha o cadastro dele, o de A fica com o e-mail, o nome e a indicação de A, e B não herda nada de A (nem aceite, utm, origem ou indicação)');
CREATE TEMP TABLE ca AS SELECT pg_temp.confirmar('a234@exemplo.com.br', (SELECT (r->>'codigo_id')::bigint FROM ra)) AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM ca) AND (SELECT r->'resposta'->>'cliente_id' FROM ca) = (SELECT c FROM cli_pa)
                  AND (SELECT (email, representante_nome, aceite_whatsapp, utm_source) = ('a234@exemplo.com.br', 'Pessoa A', 'SIM', 'campanhaa')
                         FROM cadastro WHERE cliente_id = (SELECT c FROM cli_pa))
                  AND (SELECT (email, representante_nome) = ('b234@exemplo.com.br', 'Pessoa B') AND COALESCE(aceite_whatsapp, '') <> 'SIM' AND COALESCE(utm_source, '') = '' AND COALESCE(indicacao_recebida, '') = ''
                         FROM cadastro WHERE cliente_id = (SELECT c FROM cli_pb)),
  'A confirma normalmente: a conta é a de A, com os dados de A, e o cadastro de B continua só com os dados de B');
ROLLBACK;
