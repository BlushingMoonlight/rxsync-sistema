-- Teste do sql/288 (DEC-509): às 23h50, a rodada do 44 anota o que entrou e saiu da receita, antes do CRM, sem depender das chaves dele nem
-- do erro dele; a falha de cada parte vira um aviso em Falhas, um por dia. Num banco LOCAL com tudo aplicado (o banco-modelo dos cenários).
-- Tudo numa transação desfeita no fim. Só dados inventados. A hora do teste é a do relógio: o 23:50 da função vira 00:00 aqui.
-- Uso, na raiz do repositório: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/94_rodada_receita_sql288_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.rodar() RETURNS boolean LANGUAGE plpgsql AS $$ BEGIN UPDATE crm_rodada SET em = NULL; RETURN rx_crm_rodada(); END $$;
CREATE FUNCTION pg_temp.receita() RETURNS bigint LANGUAGE sql AS $$ SELECT count(*) FROM receita_movimentos $$;
CREATE FUNCTION pg_temp.avisos(p text) RETURNS bigint LANGUAGE sql AS $$ SELECT count(*) FROM central_avisos WHERE categoria = 'falhas' AND texto LIKE p $$;
CREATE FUNCTION pg_temp.chaves(p text) RETURNS void LANGUAGE sql AS $$ UPDATE central_config SET valor = p WHERE chave IN ('tela_leads_crm', 'crm_maria') $$;
CREATE FUNCTION pg_temp.clinica(p text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO cadastro (cliente_id, status, ativo, modalidade, valor_mensal, _forma_pagamento, data_aceite, data_golive, asaas_ultimo_pagamento)
  VALUES (p, 'Ativo', 'SIM', 'contratado', '299', 'PIX', rx_central_hoje()::text, rx_central_hoje()::text, rx_central_hoje()::text) $$;
DELETE FROM cadastro; DELETE FROM receita_movimentos; DELETE FROM central_avisos;

SELECT pg_temp.ok(pg_get_functiondef('rx_crm_rodada()'::regprocedure) LIKE '%''23:50''%', 'a hora é a de antes: 23h50');
-- fora da hora: nada na receita
DO $$ BEGIN EXECUTE replace(pg_get_functiondef('rx_crm_rodada()'::regprocedure), '>= ''23:50''', '< ''00:00'''); END $$;
SELECT pg_temp.clinica('CLI-T288-A');
SELECT pg_temp.rodar();
SELECT pg_temp.ok(pg_temp.receita() = 0, 'fora da hora, a receita não é anotada');
DO $$ BEGIN EXECUTE replace(pg_get_functiondef('rx_crm_rodada()'::regprocedure), '< ''00:00''', '>= ''00:00'''); END $$;

-- as chaves do CRM desligadas
SELECT pg_temp.chaves('NAO');
SELECT pg_temp.ok(NOT pg_temp.rodar() AND pg_temp.receita() = 1, 'com as chaves do CRM desligadas, a receita é anotada');
SELECT pg_temp.rodar();
SELECT pg_temp.ok(pg_temp.receita() = 1 AND NOT rx_crm_rodada(), 'sem mudança, nada de novo; antes de 5 minutos, não roda');

-- o CRM falha: a receita fica
SELECT pg_temp.chaves('SIM');
SELECT pg_get_functiondef('rx_crm_sincronizar()'::regprocedure) AS f_crm, pg_get_functiondef('rx_receita_movimentar(boolean)'::regprocedure) AS f_receita \gset
CREATE OR REPLACE FUNCTION rx_crm_sincronizar() RETURNS void LANGUAGE plpgsql AS $$
BEGIN DELETE FROM receita_movimentos; RAISE EXCEPTION 'falha simulada do CRM'; END $$;
SELECT pg_temp.clinica('CLI-T288-B');
SELECT pg_temp.rodar();
SELECT pg_temp.ok(pg_temp.receita() = 2, 'o CRM falha e se desfaz sozinho; a receita fica gravada');
SELECT pg_temp.ok(pg_temp.avisos('%CRM dos leads%P0001%') = 1 AND pg_temp.avisos('%simulada%') = 0, 'a falha do CRM chega a Falhas, só com o código');
SELECT pg_temp.rodar();
SELECT pg_temp.ok(pg_temp.avisos('%') = 1, 'a mesma falha não avisa de novo no dia');
:f_crm;

-- a receita falha: o CRM segue
CREATE OR REPLACE FUNCTION rx_receita_movimentar(p_inicio boolean DEFAULT false) RETURNS integer LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'falha simulada da receita'; END $$;
DELETE FROM crm_leads;
SELECT pg_temp.rodar();
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads WHERE cliente_id LIKE 'CLI-T288-%') = 2, 'a receita falha e o CRM segue');
SELECT pg_temp.ok(pg_temp.avisos('%Receita%P0001%') = 1, 'a falha da receita chega a Falhas');
:f_receita;
SELECT pg_temp.ok(pg_temp.rodar() AND pg_temp.avisos('%') = 2, 'consertadas, a rodada volta ao normal sem aviso novo');
ROLLBACK;
