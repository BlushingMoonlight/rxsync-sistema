-- Teste do sql/236 (DEC-427): o programa de indicação ligado. Num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório (o \i).
-- Tudo roda numa transação desfeita no fim; as clínicas, os códigos e os documentos são inventados.
-- Confere: a chave ligada e só por SQL; com o Asaas em produção, o código de toda clínica que pode indicar vale (e não o
-- da que está em teste nem o da interna); o painel mostra o link ao dono; o código do link fica no lead; as indicações
-- agem; o sql/236 roda de novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/78_indicacao_ligar_sql236_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.pedir(p_email text, p_tel text, p_cod text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta_pedir(jsonb_build_object('nome', 'Pessoa Exemplo', 'email', p_email, 'whatsapp', p_tel, 'aceite', 'true', 'indicacao', p_cod), '10.0.0.' || (random() * 200)::int, 'teste')
$$;

-- O sql/236 roda de novo sem erro.
\i sql/236_indicacao_ligar.sql
SELECT pg_temp.ok((SELECT valor = 'SIM' AND so_por_sql FROM central_config WHERE chave = 'indicacao_ligada'), 'a chave ligada e só por SQL');
SELECT pg_temp.ok(rx_indicacao_ligada(), 'rx_indicacao_ligada: verdadeiro');

-- O Asaas em produção (o sql/205 veio antes) e sem a clínica de teste da cobrança.
UPDATE central_config SET valor = 'producao' WHERE chave = 'asaas_ambiente';
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) SELECT 'asaas_ambiente', 'producao', 'teste', 4, true
 WHERE NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'asaas_ambiente');
UPDATE central_config SET valor = '' WHERE chave = 'cobranca_teste_cliente';
SELECT pg_temp.ok(rx_indicacao_age(), 'em produção, com a chave, as indicações agem');

INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, cnpj, status, modalidade, plano, valor_mensal, asaas_ultimo_pagamento, interna, trial_fim)
VALUES ('CLI-T184-A', 'Clínica Exemplo A', 'a184@exemplo.invalid', '48900018401', '44.444.444/0001-44', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-20', '', ''),
       ('CLI-T184-T', 'Clínica Exemplo T', 't184@exemplo.invalid', '48900018402', '', 'Em teste', 'teste', 'Gestão', '599,00', '', '', '2026-12-20'),
       ('CLI-T184-I', 'Clínica Exemplo I', 'i184@exemplo.invalid', '48900018403', '', 'Ativo', 'contratado', 'Gestão', '599,00', '2026-11-20', 'SIM', '');

SELECT pg_temp.ok(rx_indicacao_vale_para('CLI-T184-A') AND rx_indicacao_vale_para('CLI-T184-T'), 'ligado: vale para todas, sem a clínica de teste da cobrança');
SELECT pg_temp.ok((rx_indicacao_quem((SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T184-A'))).cliente_id = 'CLI-T184-A', 'o código da clínica que pagou vale');
SELECT pg_temp.ok((SELECT COALESCE(indicacao_codigo, '') = '' FROM cadastro WHERE cliente_id = 'CLI-T184-T'), 'a clínica em teste não tem código');
SELECT pg_temp.ok((SELECT COALESCE(indicacao_codigo, '') = '' FROM cadastro WHERE cliente_id = 'CLI-T184-I'), 'a interna não tem código');

-- O painel: o link ao dono de quem pagou; a clínica em teste vê que abre depois do pagamento; a interna, nada.
SELECT pg_temp.ok((SELECT (p->>'pode')::boolean AND p->>'link' = 'https://rxsync.com.br/contratar.html?indicacao=' || (SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T184-A')
                     FROM (SELECT rx_indicacao_painel('CLI-T184-A') p) x), 'o painel de quem pagou: o link');
SELECT pg_temp.ok((SELECT NOT (p->>'pode')::boolean AND NOT (p ? 'link') FROM (SELECT rx_indicacao_painel('CLI-T184-T') p) x), 'o painel da clínica em teste: sem link');
SELECT pg_temp.ok(rx_indicacao_painel('CLI-T184-I') IS NULL, 'o painel da interna: nada');

-- O código do link fica no lead (o pedido e a conferência em comandos separados: o mesmo comando não vê o lead novo).
SELECT pg_temp.ok((pg_temp.pedir('n184@exemplo.invalid', '(48) 90001-8404', (SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T184-A'))->'resposta'->>'ok')::boolean, 'o pedido com o código');
SELECT pg_temp.ok((SELECT indicacao_recebida FROM cadastro WHERE lower(email) = 'n184@exemplo.invalid' ORDER BY row_number LIMIT 1)
                  = (SELECT indicacao_codigo FROM cadastro WHERE cliente_id = 'CLI-T184-A'), 'o código do link fica no lead');

ROLLBACK;
