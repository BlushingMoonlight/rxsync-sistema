-- Teste do sql/139 (DEC-286): o registro do aceite dos Termos v12 no criar a conta, num banco LOCAL com instalacao/
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: o criar a conta (rx_conta_pedir e rx_conta_confirmar, sql/139) grava os Termos vigentes (a v12 no sql/139;
-- hoje, a da rx_termos_vigente) em aceites_documentos, com o
-- Anexo II na mesma versão, e o que a cláusula 1.3 diz: o nome, o e-mail, o WhatsApp, a hora, o IP e o navegador no
-- aceite, sem CPF, CNPJ nem razão social; com dois pedidos de dados diferentes, o código do primeiro cria a conta com os
-- dados do primeiro. A chave termos_v12 e os 30 dias saíram no sql/142 (DEC-290): o teste deles é o
-- 25_termos_sem_chave_teste.sql.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_termos_v12_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- 2) o criar a conta grava a versão vigente dos Termos (o que a cláusula 1.3 diz; a v12 no sql/139, hoje a vigente)
CREATE TEMP TABLE t_conta AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Pessoa Inventada T12', 'email', 't12@clinica-t12.test',
  'whatsapp', '41955550112', 'aceite', true, 'versao_termos', rx_termos_vigente()->>'versao', 'versao_politica', rx_politica_vigente()->>'versao', '_ua', 'iPad · Safari'),
  '9.9.12.1', 'iPad · Safari') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM t_conta), 'o pedido do código com os Termos vigentes é aceito');
SELECT pg_temp.ok((SELECT aceite->>'versao_termos' FROM conta_codigos WHERE id = (SELECT (r->>'codigo_id')::bigint FROM t_conta)) = rx_termos_vigente()->>'versao', 'o pedido guarda os Termos vigentes');
-- O código vai no e-mail; aqui ele é trocado por um conhecido, para confirmar.
UPDATE conta_codigos SET codigo_hash = crypt('121212', gen_salt('bf', 4)) WHERE id = (SELECT (r->>'codigo_id')::bigint FROM t_conta);
CREATE TEMP TABLE t_conf AS SELECT rx_conta_confirmar(jsonb_build_object('email', 't12@clinica-t12.test', 'codigo', '121212'), '9.9.12.1', 'iPad · Safari') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM t_conf), 'o código certo cria a conta');
CREATE TEMP TABLE t_cli AS SELECT r->'resposta'->>'cliente_id' AS c FROM t_conf;
SELECT pg_temp.ok((SELECT count(*) FROM aceites_documentos a, t_cli WHERE a.cliente_id = t_cli.c AND a.contexto = 'cadastro_conta'
  AND ((a.documento IN ('termos', 'dpa') AND a.versao = rx_termos_vigente()->>'versao') OR (a.documento = 'politica' AND a.versao = rx_politica_vigente()->>'versao'))
  AND a.ip = '9.9.12.1' AND a.user_agent <> '' AND a.aceito_em IS NOT NULL) = 3, 'o aceite grava os Termos vigentes e o Anexo II na mesma versão, a Política vigente, a hora, o IP e o navegador');
SELECT pg_temp.ok((SELECT c.versao_termos = rx_termos_vigente()->>'versao' AND c.representante_nome = 'Pessoa Inventada T12' AND c.email = 't12@clinica-t12.test'
  AND c.telefone = '41955550112' AND btrim(COALESCE(c.data_aceite, '')) <> '' AND c.ip_aceite = '9.9.12.1'
  AND c.cnpj = '' AND c.representante_cpf = '' AND c.razao_social = '' FROM cadastro c, t_cli WHERE c.cliente_id = t_cli.c),
  'o cadastro guarda o nome, o e-mail, o WhatsApp, a data e o IP do aceite e os Termos vigentes, sem CPF, CNPJ nem razão social');
SELECT pg_temp.ok((SELECT r->'email'->>'html' LIKE '%termos/' || (rx_termos_vigente()->>'versao') || '.html%' FROM t_conf), 'o e-mail da conta criada leva o link dos Termos vigentes');
SELECT pg_temp.ok((rx_painel_termos((SELECT c FROM t_cli), '9.9.12.1', 'teste')->>'pendente')::boolean IS FALSE, 'a conta criada nos Termos vigentes não fica pendente');
SELECT pg_temp.ok((SELECT a.nome = 'Pessoa Inventada T12' AND a.email = 't12@clinica-t12.test' AND a.whatsapp = '41955550112'
  FROM aceites_documentos a, t_cli WHERE a.cliente_id = t_cli.c AND a.documento = 'termos' AND a.contexto = 'cadastro_conta'),
  'o aceite guarda o nome, o e-mail e o WhatsApp de quem aceitou (a cláusula 1.3)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE contexto <> 'cadastro_conta' AND (nome <> '' OR email <> '' OR whatsapp <> '')),
  'nome, e-mail e WhatsApp só no contexto cadastro_conta');

-- 2b) dois pedidos com dados diferentes: o primeiro código cria a conta com os dados do primeiro pedido
CREATE TEMP TABLE t_p1 AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Primeira Pessoa T12', 'email', 'dois@clinica-t12.test',
  'whatsapp', '41955550121', 'aceite', true, 'versao_termos', rx_termos_vigente()->>'versao', 'versao_politica', rx_politica_vigente()->>'versao'), '9.9.12.3', 'iPad · Safari') AS r;
UPDATE conta_codigos SET criado_em = criado_em - interval '2 minutes', codigo_hash = crypt('111111', gen_salt('bf', 4))
 WHERE id = (SELECT (r->>'codigo_id')::bigint FROM t_p1);
CREATE TEMP TABLE t_p2 AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Segunda Pessoa T12', 'email', 'dois@clinica-t12.test',
  'whatsapp', '41955550122', 'aceite', true, 'versao_termos', rx_termos_vigente()->>'versao', 'versao_politica', rx_politica_vigente()->>'versao'), '9.9.12.4', 'iPad · Safari') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM t_p1) AND (SELECT (r->'resposta'->>'ok')::boolean FROM t_p2), 'os dois pedidos são aceitos');
SELECT pg_temp.ok((SELECT representante_nome FROM cadastro WHERE lower(email) = 'dois@clinica-t12.test') = 'Segunda Pessoa T12', 'o segundo pedido reescreveu o lead');
CREATE TEMP TABLE t_c1 AS SELECT rx_conta_confirmar(jsonb_build_object('email', 'dois@clinica-t12.test', 'codigo', '111111'), '9.9.12.3', 'iPad · Safari') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM t_c1), 'o código do primeiro pedido cria a conta');
SELECT pg_temp.ok((SELECT c.representante_nome = 'Primeira Pessoa T12' AND c.telefone = '41955550121' FROM cadastro c
  WHERE c.cliente_id = (SELECT r->'resposta'->>'cliente_id' FROM t_c1)), 'a conta nasce com o nome e o WhatsApp do primeiro pedido, não com os do segundo');
SELECT pg_temp.ok((SELECT bool_and(a.nome = 'Primeira Pessoa T12' AND a.whatsapp = '41955550121' AND a.email = 'dois@clinica-t12.test' AND a.ip = '9.9.12.3')
  FROM aceites_documentos a WHERE a.cliente_id = (SELECT r->'resposta'->>'cliente_id' FROM t_c1) AND a.contexto = 'cadastro_conta'),
  'o aceite gravado é o do primeiro pedido (nome, e-mail, WhatsApp e IP)');

DO $$ BEGIN RAISE NOTICE 'sql/139: conferências ok'; END $$;
ROLLBACK;
