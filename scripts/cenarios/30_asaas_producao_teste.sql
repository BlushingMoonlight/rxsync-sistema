-- Teste do sql/084 (#66; #225, item 16; DEC-185): o Asaas da RXSync na produção. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: a rx_asaas_api passa para a produção; as clínicas de teste (interna e a de teste da cobrança) perdem os números
-- do sandbox; a clínica de verdade fica como estava e gera um aviso em Financeiro (uma vez só, mesmo rodando de novo);
-- a cobranca_teste_cliente volta a vazio.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/30_asaas_producao_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

UPDATE central_config SET valor = 'sandbox' WHERE chave = 'asaas_ambiente';
UPDATE central_config SET valor = 'CLI-ASP-T' WHERE chave = 'cobranca_teste_cliente';
DELETE FROM central_avisos WHERE tipo = 'asaas_sandbox_sobrou';
INSERT INTO cadastro (cliente_id, nome_exibicao, status, interna, asaas_cliente_id, asaas_assinatura_id, asaas_link, asaas_cobranca_em)
VALUES ('CLI-ASP-I', 'Interna', 'Ativo', 'SIM', 'cus_i', 'sub_i', 'https://sandbox.asaas.com/i/x', '2026-10-01'),
       ('CLI-ASP-T', 'Teste da cobrança', 'Ativo', '', 'cus_t', 'sub_t', '', ''),
       ('CLI-ASP-R', 'De verdade', 'Ativo', '', 'cus_r', 'sub_r', '', '');
SELECT pg_temp.ok(rx_asaas_api() LIKE '%sandbox%', 'antes: sandbox');

\i sql/084_asaas_producao.sql
SELECT pg_temp.ok(rx_asaas_api() = 'https://api.asaas.com/v3', 'depois: a API de produção');
SELECT pg_temp.ok((SELECT asaas_cliente_id || asaas_assinatura_id || asaas_link || asaas_cobranca_em FROM cadastro WHERE cliente_id = 'CLI-ASP-I') = '', 'a clínica interna perde os números do sandbox');
SELECT pg_temp.ok((SELECT asaas_cliente_id || asaas_assinatura_id FROM cadastro WHERE cliente_id = 'CLI-ASP-T') = '', 'a clínica de teste da cobrança também');
SELECT pg_temp.ok((SELECT asaas_cliente_id FROM cadastro WHERE cliente_id = 'CLI-ASP-R') = 'cus_r', 'a clínica de verdade fica como estava');
SELECT pg_temp.ok(rx_central_cfg('cobranca_teste_cliente') = '', 'a cobranca_teste_cliente volta a vazio');
SELECT pg_temp.ok((SELECT interna FROM cadastro WHERE cliente_id = 'CLI-ASP-T') = 'SIM', 'a clínica de teste da cobrança vira interna (o 30 e o 31 a deixam de fora)');
SELECT pg_temp.ok((SELECT interna FROM cadastro WHERE cliente_id = 'CLI-ASP-R') = '', 'a clínica de verdade continua não interna');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'asaas_sandbox_sobrou' AND categoria = 'financeiro' AND texto NOT LIKE '%De verdade%') = 1, 'um aviso em Financeiro, sem o nome da clínica');

\i sql/084_asaas_producao.sql
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'asaas_sandbox_sobrou') = 1, 'rodar de novo não repete o aviso');
ROLLBACK;
