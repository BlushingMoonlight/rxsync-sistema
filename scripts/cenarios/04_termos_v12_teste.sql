-- Teste do sql/139 (DEC-286): os Termos v12 e a chave termos_v12 da Central, num banco LOCAL com instalacao/
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere:
--   1) com as chaves desligadas, a v12 vale nos contratos novos (e a v11, de quem abriu a página antes), e quem contratou
--      na v11 ou na v12 cria a senha do painel e não fica pendente nem ganha o aceite tácito de uma versão mais velha;
--   2) o criar a conta (rx_conta_pedir e rx_conta_confirmar, sql/139) grava a v12 em aceites_documentos, com o Anexo II
--      na mesma versão, e o que a cláusula 1.3 diz: o nome, o e-mail, o WhatsApp, a hora, o IP e o navegador no aceite,
--      sem CPF, CNPJ nem razão social; com dois pedidos de dados diferentes, o código do primeiro cria a conta com os
--      dados do primeiro;
--   3) ligar a termos_v12 sem confirmar, com o nome errado ou com a senha velha é recusado; com o nível 3 grava a data
--      uma vez; desligar e religar não mudam a data;
--   4) os 30 dias de quem já é cliente (em qualquer versão anterior, sem ligar a termos_v11) e, depois deles, só a v12;
--   5) ligada a termos_v11 antes, a v12 também passa por cima.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_termos_v12_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- Ponto de partida: a v7 ligada há 31 dias (a vigente de quem já é cliente) e as chaves da v8 à v12 desligadas.
DELETE FROM estado_workflows WHERE workflow = 'termos';
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v7_ligada_em', jsonb_build_object('em', now() - interval '31 days'));
UPDATE central_config SET valor = 'NAO' WHERE chave IN ('termos_v8', 'termos_v9', 'termos_v10', 'termos_v11', 'termos_v12');
DELETE FROM aceites_documentos WHERE cliente_id IN ('CLI-T12-V11', 'CLI-T12-V12', 'CLI-T12-V7');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent) VALUES
  ('CLI-T12-V11', 'termos', '2026-12-v11', 'cadastro_conta', '10.0.0.1', 'teste'),
  ('CLI-T12-V12', 'termos', '2026-12-v12', 'cadastro_conta', '10.0.0.1', 'teste'),
  ('CLI-T12-V7', 'termos', '2026-10-v7', 'contratacao', '10.0.0.1', 'teste');

-- 1) chaves desligadas
SELECT pg_temp.ok((SELECT valor FROM central_config WHERE chave = 'termos_v12') = 'NAO', 'a chave termos_v12 existe e começa desligada');
SELECT pg_temp.ok((SELECT descricao FROM central_config WHERE chave = 'termos_v11') LIKE '%não precisa ser ligada%', 'a termos_v11 diz que não precisa ser ligada');
SELECT pg_temp.ok(rx_termos_vigente()->>'versao' = '2026-10-v7', 'com as chaves desligadas, quem já é cliente segue na v7');
SELECT pg_temp.ok(rx_termos_vigente()->'aceitas_contrato' = '["2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10", "2026-12-v11", "2026-12-v12"]', 'a v12 vale nos contratos novos desde já (e as que já valiam, a v11 de quem abriu a página antes)');
SELECT pg_temp.ok(rx_termos_vigente()->'novas' = '["2026-11-v8", "2026-11-v9", "2026-12-v10", "2026-12-v11", "2026-12-v12"]', 'a v12 entra nas novas');
SELECT pg_temp.ok(rx_termos_vigente()->'aceitas' @> '["2026-12-v11", "2026-12-v12"]', 'a senha do painel aceita a v11 e a v12 de quem contratou nelas');
SELECT pg_temp.ok((rx_painel_termos('CLI-T12-V12', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE, 'quem contratou na v12 não fica pendente');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-T12-V12' AND versao = '2026-10-v7'), 'quem contratou na v12 não ganha o aceite tácito da v7');
SELECT pg_temp.ok((rx_painel_termos('CLI-T12-V11', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE, 'quem contratou na v11 também não fica pendente');

-- 2) o criar a conta grava a v12 (o que a cláusula 1.3 diz)
CREATE TEMP TABLE t_conta AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Pessoa Inventada T12', 'email', 't12@clinica-t12.test',
  'whatsapp', '41955550112', 'aceite', true, 'versao_termos', '2026-12-v12', 'versao_politica', '2026-12-v30', '_ua', 'iPad · Safari'),
  '9.9.12.1', 'iPad · Safari') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM t_conta), 'o pedido do código com a v12 é aceito');
SELECT pg_temp.ok((SELECT aceite->>'versao_termos' FROM conta_codigos WHERE id = (SELECT (r->>'codigo_id')::bigint FROM t_conta)) = '2026-12-v12', 'o pedido guarda a v12');
-- O código vai no e-mail; aqui ele é trocado por um conhecido, para confirmar.
UPDATE conta_codigos SET codigo_hash = crypt('121212', gen_salt('bf', 4)) WHERE id = (SELECT (r->>'codigo_id')::bigint FROM t_conta);
CREATE TEMP TABLE t_conf AS SELECT rx_conta_confirmar(jsonb_build_object('email', 't12@clinica-t12.test', 'codigo', '121212'), '9.9.12.1', 'iPad · Safari') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM t_conf), 'o código certo cria a conta');
CREATE TEMP TABLE t_cli AS SELECT r->'resposta'->>'cliente_id' AS c FROM t_conf;
SELECT pg_temp.ok((SELECT count(*) FROM aceites_documentos a, t_cli WHERE a.cliente_id = t_cli.c AND a.contexto = 'cadastro_conta'
  AND ((a.documento IN ('termos', 'dpa') AND a.versao = '2026-12-v12') OR (a.documento = 'politica' AND a.versao = '2026-12-v30'))
  AND a.ip = '9.9.12.1' AND a.user_agent <> '' AND a.aceito_em IS NOT NULL) = 3, 'o aceite grava os Termos v12 e o Anexo II na v12, a Política, a hora, o IP e o navegador');
SELECT pg_temp.ok((SELECT c.versao_termos = '2026-12-v12' AND c.representante_nome = 'Pessoa Inventada T12' AND c.email = 't12@clinica-t12.test'
  AND c.telefone = '41955550112' AND btrim(COALESCE(c.data_aceite, '')) <> '' AND c.ip_aceite = '9.9.12.1'
  AND c.cnpj = '' AND c.representante_cpf = '' AND c.razao_social = '' FROM cadastro c, t_cli WHERE c.cliente_id = t_cli.c),
  'o cadastro guarda o nome, o e-mail, o WhatsApp, a data e o IP do aceite e a v12, sem CPF, CNPJ nem razão social');
SELECT pg_temp.ok((SELECT r->'email'->>'html' LIKE '%termos/2026-12-v12.html%' FROM t_conf), 'o e-mail da conta criada leva o link da v12');
SELECT pg_temp.ok((rx_painel_termos((SELECT c FROM t_cli), '9.9.12.1', 'teste')->>'pendente')::boolean IS FALSE, 'a conta criada na v12 não fica pendente');
SELECT pg_temp.ok((SELECT a.nome = 'Pessoa Inventada T12' AND a.email = 't12@clinica-t12.test' AND a.whatsapp = '41955550112'
  FROM aceites_documentos a, t_cli WHERE a.cliente_id = t_cli.c AND a.documento = 'termos' AND a.contexto = 'cadastro_conta'),
  'o aceite guarda o nome, o e-mail e o WhatsApp de quem aceitou (a cláusula 1.3)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE contexto <> 'cadastro_conta' AND (nome <> '' OR email <> '' OR whatsapp <> '')),
  'nome, e-mail e WhatsApp só no contexto cadastro_conta');

-- 2b) dois pedidos com dados diferentes: o primeiro código cria a conta com os dados do primeiro pedido
CREATE TEMP TABLE t_p1 AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Primeira Pessoa T12', 'email', 'dois@clinica-t12.test',
  'whatsapp', '41955550121', 'aceite', true, 'versao_termos', '2026-12-v12', 'versao_politica', '2026-12-v30'), '9.9.12.3', 'iPad · Safari') AS r;
UPDATE conta_codigos SET criado_em = criado_em - interval '2 minutes', codigo_hash = crypt('111111', gen_salt('bf', 4))
 WHERE id = (SELECT (r->>'codigo_id')::bigint FROM t_p1);
CREATE TEMP TABLE t_p2 AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Segunda Pessoa T12', 'email', 'dois@clinica-t12.test',
  'whatsapp', '41955550122', 'aceite', true, 'versao_termos', '2026-12-v12', 'versao_politica', '2026-12-v30'), '9.9.12.4', 'iPad · Safari') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM t_p1) AND (SELECT (r->'resposta'->>'ok')::boolean FROM t_p2), 'os dois pedidos são aceitos');
SELECT pg_temp.ok((SELECT representante_nome FROM cadastro WHERE lower(email) = 'dois@clinica-t12.test') = 'Segunda Pessoa T12', 'o segundo pedido reescreveu o lead');
CREATE TEMP TABLE t_c1 AS SELECT rx_conta_confirmar(jsonb_build_object('email', 'dois@clinica-t12.test', 'codigo', '111111'), '9.9.12.3', 'iPad · Safari') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM t_c1), 'o código do primeiro pedido cria a conta');
SELECT pg_temp.ok((SELECT c.representante_nome = 'Primeira Pessoa T12' AND c.telefone = '41955550121' FROM cadastro c
  WHERE c.cliente_id = (SELECT r->'resposta'->>'cliente_id' FROM t_c1)), 'a conta nasce com o nome e o WhatsApp do primeiro pedido, não com os do segundo');
SELECT pg_temp.ok((SELECT bool_and(a.nome = 'Primeira Pessoa T12' AND a.whatsapp = '41955550121' AND a.email = 'dois@clinica-t12.test' AND a.ip = '9.9.12.3')
  FROM aceites_documentos a WHERE a.cliente_id = (SELECT r->'resposta'->>'cliente_id' FROM t_c1) AND a.contexto = 'cadastro_conta'),
  'o aceite gravado é o do primeiro pedido (nome, e-mail, WhatsApp e IP)');

-- 3) a chave
CREATE FUNCTION pg_temp.chave(p_valor text, p_conf text, p_nome text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_termos_v12('ligar_chave', repeat('1', 64),
    jsonb_build_object('chave', 'termos_v12', 'valor', p_valor, 'confirmacao', p_conf, 'confirmacao_nome', p_nome), '10.0.0.1', 'iPad · Safari') -> 'resposta' $$;
CREATE FUNCTION pg_temp.data() RETURNS timestamptz LANGUAGE sql AS $$
  SELECT (valor->>'em')::timestamptz FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v12_ligada_em' $$;
SELECT pg_temp.ok((pg_temp.chave('SIM', '', '')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar sem confirmar é recusado');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v11')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar com o nome errado é recusado');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v1')->>'ok')::boolean IS FALSE AND pg_temp.data() IS NULL, 'ligar com o nome pela metade é recusado');
UPDATE central_sessoes SET senha_em = now() - interval '13 hours';
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v12')->>'pedir_senha')::boolean IS TRUE AND pg_temp.data() IS NULL, 'senha velha: pede a senha de novo');
UPDATE central_sessoes SET senha_em = now();
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'termos V12')->>'ok')::boolean AND pg_temp.data() IS NOT NULL, 'ligar com o nível 3 grava a data');
SELECT pg_temp.ok(rx_termos_vigente()->>'versao' = '2026-12-v12' AND rx_termos_vigente()->'aceitas_contrato' = '["2026-12-v12"]', 'depois de ligar, a v12 vale e o contrato novo só aceita a v12');
SELECT pg_temp.ok(rx_termos_vigente()->'recusadas_contrato' = '["2026-10-v6", "2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10", "2026-12-v11"]', 'o contrato novo recusa da v6 à v11');
SELECT pg_temp.ok((rx_conta_pedir(jsonb_build_object('nome', 'Outra Pessoa T12', 'email', 't12b@clinica-t12.test', 'whatsapp', '41955550113',
  'aceite', true, 'versao_termos', '2026-12-v11', 'versao_politica', '2026-12-v30'), '9.9.12.2', 'teste')->'resposta'->>'termos_mudaram')::boolean,
  'depois de ligar, a página antiga com a v11 recebe "Os Termos mudaram"');
CREATE TEMP TABLE t_data AS SELECT pg_temp.data() AS em;
SELECT pg_temp.ok((pg_temp.chave('NAO', '', '')->>'ok')::boolean AND pg_temp.data() = (SELECT em FROM t_data) AND rx_termos_vigente()->>'versao' = '2026-12-v12', 'desligar não muda a data nem volta a versão anterior');
SELECT pg_temp.ok((pg_temp.chave('SIM', 'CONFIRMAR', 'Termos v12')->>'ok')::boolean AND pg_temp.data() = (SELECT em FROM t_data), 'religar não muda a data');
SELECT pg_temp.ok((rx_central_termos_v12('ligar_chave', repeat('1', 64), '{"chave": "termos_v11", "valor": "SIM"}', '', '')->'resposta'->>'ok')::boolean IS FALSE, 'só a termos_v12 passa por aqui');

-- 4) os 30 dias de quem já é cliente (a termos_v11 nunca foi ligada)
SELECT pg_temp.ok(rx_termos_vigente()->'aceitas' @> '["2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10", "2026-12-v11", "2026-12-v12"]', 'nos 30 dias, quem já é cliente pode estar em qualquer versão da v7 à v12');
SELECT pg_temp.ok((rx_painel_termos('CLI-T12-V7', '10.0.0.1', 'teste')->>'pendente')::boolean IS TRUE, 'nos 30 dias, quem está na v7 vê a faixa dos Termos v12');
SELECT pg_temp.ok((rx_painel_termos('CLI-T12-V11', '10.0.0.1', 'teste')->>'pendente')::boolean IS TRUE, 'nos 30 dias, quem está na v11 também vê a faixa dos Termos v12');
SELECT pg_temp.ok(rx_painel_termos('CLI-T12-V7', '10.0.0.1', 'teste')->>'link' = 'https://rxsync.com.br/termos/2026-12-v12.html', 'a faixa aponta para a página da v12');
UPDATE estado_workflows SET valor = jsonb_build_object('em', now() - interval '31 days') WHERE workflow = 'termos' AND chave = 'v12_ligada_em';
SELECT pg_temp.ok(rx_termos_vigente()->'aceitas' = '["2026-12-v12"]', 'dia 31: só a v12');
SELECT pg_temp.ok((rx_painel_termos('CLI-T12-V7', '10.0.0.1', 'teste')->>'tacito')::boolean IS TRUE, 'dia 31: quem está na v7 passa à v12 pelo uso');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-T12-V7' AND versao = '2026-12-v12' AND contexto = 'uso_apos_vigencia'), 'dia 31: o aceite tácito gravado é o da v12');

-- 5) a termos_v11 ligada antes da v12 (o caminho de quem ligou as duas)
DELETE FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v12_ligada_em';
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v11_ligada_em', jsonb_build_object('em', now() - interval '40 days'));
SELECT pg_temp.ok(rx_termos_vigente()->>'versao' = '2026-12-v11' AND rx_termos_vigente()->'aceitas_contrato' = '["2026-12-v11", "2026-12-v12"]', 'só a v11 ligada: a v11 vale, e a v12 nos contratos novos');
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v12_ligada_em', jsonb_build_object('em', now()));
SELECT pg_temp.ok(rx_termos_vigente()->>'versao' = '2026-12-v12' AND rx_termos_vigente()->'aceitas' = '["2026-12-v11", "2026-12-v12"]', 'as duas ligadas: a v12 vale, com a v11 nos 30 dias');

DO $$ BEGIN RAISE NOTICE 'sql/139: conferências ok'; END $$;
ROLLBACK;
