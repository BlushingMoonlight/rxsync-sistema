-- Teste do sql/216 (DEC-399): as clínicas de teste fora dos totais da Central, com uma regra só (rx_clinica_nos_totais).
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as clínicas são inventadas.
-- Confere: a regra (a de verdade conta; a interna, a CLI-000 e a de teste da cobrança, não); e as contagens que passam
-- por ela (os cadastros do funil, o total de mensagens de 30 dias, as métricas e o Hoje) só veem a de verdade.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/69_clinicas_teste_sql216_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;

-- o banco só com as 4 clínicas deste teste
DELETE FROM uso_mensagens; DELETE FROM cadastro;
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, numero_whatsapp, status, modalidade, ativo, interna, data_aceite,
                      instancia_evolution, asaas_cliente_id, website_token) VALUES
  ('CLI-V216', 'Clínica Verdade', 'Ana Exemplo', 'v@exemplo.com.br', '41999990216', '', 'Ativo', 'contratado', 'SIM', '', to_char(now() - interval '2 days', 'YYYY-MM-DD HH24:MI:SS'), '', '', ''),
  ('CLI-I216', 'Clínica Interna', 'Bia Exemplo', 'i@exemplo.com.br', '41999991216', '', 'Ativo', 'contratado', 'SIM', 'SIM', to_char(now() - interval '2 days', 'YYYY-MM-DD HH24:MI:SS'), '', '', ''),
  ('CLI-000', 'RXSync', 'Caio Exemplo', 'z@exemplo.com.br', '41999992216', '', 'Ativo', 'contratado', 'SIM', '', to_char(now() - interval '2 days', 'YYYY-MM-DD HH24:MI:SS'), '', '', ''),
  ('CLI-C216', 'Clínica Cobrança', 'Duda Exemplo', 'c@exemplo.com.br', '41999993216', '', 'Ativo', 'contratado', 'SIM', '', to_char(now() - interval '2 days', 'YYYY-MM-DD HH24:MI:SS'), '', '', '');
UPDATE central_config SET valor = 'CLI-C216' WHERE chave = 'cobranca_teste_cliente';
INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas)
  SELECT k, rx_central_hoje() - 1, 10, 5 FROM unnest(ARRAY['CLI-V216', 'CLI-I216', 'CLI-000', 'CLI-C216']) k;

-- a regra
SELECT pg_temp.ok((SELECT rx_clinica_nos_totais(c) FROM cadastro c WHERE cliente_id = 'CLI-V216'), 'a clínica de verdade conta');
SELECT pg_temp.ok((SELECT NOT rx_clinica_nos_totais(c) FROM cadastro c WHERE cliente_id = 'CLI-I216'), 'a interna (interna = SIM) não conta');
SELECT pg_temp.ok((SELECT NOT rx_clinica_nos_totais(c) FROM cadastro c WHERE cliente_id = 'CLI-000'), 'a CLI-000, sem a marca, não conta');
SELECT pg_temp.ok((SELECT NOT rx_clinica_nos_totais(c) FROM cadastro c WHERE cliente_id = 'CLI-C216'), 'a de teste da cobrança não conta');
SELECT pg_temp.ok(rx_clinica_nos_totais('CLI-V216') AND NOT rx_clinica_nos_totais('CLI-C216') AND NOT rx_clinica_nos_totais('CLI-000'),
  'pelo código, a mesma regra');
SELECT pg_temp.ok(rx_clinica_nos_totais('CLI-NAO-EXISTE'), 'o código que não está no cadastro conta (fora a CLI-000)');

-- as contagens
SELECT pg_temp.ok((rx_central_funil_dias(30) -> 'totais' ->> 'cadastros_contratacao')::int = 1, 'o funil conta só o cadastro de verdade');
SELECT pg_temp.ok((SELECT sum((x ->> 'mensagens')::int) FROM jsonb_array_elements(rx_central_tela_uso() -> 'total_30d') x) = 15,
  'o total de mensagens de 30 dias soma só a de verdade (15, não 60)');
SELECT pg_temp.ok(jsonb_array_length(rx_central_tela_uso() -> 'clinicas') = 4, 'a lista do uso por clínica continua com todas');
SELECT pg_temp.ok(rx_central_metricas()::text NOT LIKE '%CLI-C216%' AND rx_central_metricas()::text NOT LIKE '%CLI-I216%', 'as métricas não citam as de teste');
SELECT pg_temp.ok(rx_central_tela_inicio_base()::text NOT LIKE '%CLI-000%' AND rx_central_tela_inicio_base()::text NOT LIKE '%Clínica Cobrança%', 'o Hoje não cita as de teste');

-- a cobranca_teste_cliente vazia: a clínica volta a contar
UPDATE central_config SET valor = '' WHERE chave = 'cobranca_teste_cliente';
SELECT pg_temp.ok((SELECT rx_clinica_nos_totais(c) FROM cadastro c WHERE cliente_id = 'CLI-C216'), 'sem a marca da cobrança, ela conta');
ROLLBACK;
