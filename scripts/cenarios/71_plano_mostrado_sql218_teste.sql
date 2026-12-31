-- Teste do sql/218 (DEC-402): o plano e a situação que a Central mostra, numa regra só.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as clínicas são inventadas.
-- Confere: "Gestao" aparece como "Gestão"; a clínica no teste em curso aparece com "Teste (Gestão)" e "Em teste até
-- dd/mm/aaaa", também com o status "Ativo"; o teste encerrado e a clínica que paga ficam como estão; a lista de
-- Clientes, a ficha, o Uso, o Financeiro e o cartão do assistente mandam o mesmo; o valor gravado não muda.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/71_plano_mostrado_sql218_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;

DELETE FROM uso_mensagens; DELETE FROM cadastro;
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, numero_whatsapp, status, modalidade, ativo, interna, data_aceite,
                      instancia_evolution, asaas_cliente_id, website_token, plano, valor_mensal, trial_fim) VALUES
  ('CLI-P218', 'Clínica Paga', 'Ana Exemplo', 'p@exemplo.com.br', '41999990218', '', 'Ativo', 'contratado', 'SIM', '', to_char(now() - interval '40 days', 'YYYY-MM-DD HH24:MI:SS'), '', '', '', 'Gestao', '497,00', ''),
  ('CLI-T218', 'Clínica Teste', 'Bia Exemplo', 't@exemplo.com.br', '41999991218', '', 'Ativo', 'teste', 'SIM', '', to_char(now() - interval '3 days', 'YYYY-MM-DD HH24:MI:SS'), '', '', '', '', '', '2026-12-20'),
  ('CLI-E218', 'Clínica Escolheu', 'Caio Exemplo', 'e@exemplo.com.br', '41999992218', '', 'Em teste', 'teste', 'SIM', '', to_char(now() - interval '3 days', 'YYYY-MM-DD HH24:MI:SS'), '', '', '', 'Essencial', '', ''),
  ('CLI-F218', 'Clínica Fim', 'Duda Exemplo', 'f@exemplo.com.br', '41999993218', '', 'Teste encerrado', 'teste', 'NAO', '', to_char(now() - interval '20 days', 'YYYY-MM-DD HH24:MI:SS'), '', '', '', '', '', '2026-12-01');
-- quem paga entra em "pagantes"; só estar contratada e no ar, não (sql/272, DEC-484)
UPDATE cadastro SET asaas_ultimo_pagamento = to_char(now() - interval '10 days', 'YYYY-MM-DD') WHERE cliente_id = 'CLI-P218';

-- as regras
SELECT pg_temp.ok(rx_plano_nome('Gestao') = 'Gestão' AND rx_plano_nome(' gestao inteligente') = 'Gestão inteligente'
                  AND rx_plano_nome('Gestão') = 'Gestão' AND rx_plano_nome('Essencial') = 'Essencial' AND rx_plano_nome(NULL) = '', 'o nome do plano com o acento');
SELECT pg_temp.ok((SELECT rx_central_plano(c) = 'Gestão' AND rx_central_situacao(c) = 'Ativo' FROM cadastro c WHERE cliente_id = 'CLI-P218'), 'a que paga: Gestão, Ativo');
SELECT pg_temp.ok((SELECT rx_central_plano(c) = 'Teste (Gestão)' AND rx_central_situacao(c) = 'Em teste até 20/12/2026' FROM cadastro c WHERE cliente_id = 'CLI-T218'),
                  'a do teste com o status Ativo: Teste (Gestão), Em teste até o fim');
SELECT pg_temp.ok((SELECT rx_central_plano(c) = 'Teste (Gestão)' AND rx_central_situacao(c) = 'Em teste' FROM cadastro c WHERE cliente_id = 'CLI-E218'),
                  'no teste, o plano escolhido não muda o que vale; sem o fim, só Em teste');
SELECT pg_temp.ok((SELECT rx_central_plano(c) = 'Sem plano' AND rx_central_situacao(c) = 'Teste encerrado' FROM cadastro c WHERE cliente_id = 'CLI-F218'),
                  'o teste encerrado sem plano: Sem plano, Teste encerrado');

-- as telas da Central
SELECT pg_temp.ok((SELECT x->>'plano_nome' = 'Teste (Gestão)' AND x->>'situacao_nome' = 'Em teste até 20/12/2026' AND x->>'status' = 'Ativo' AND x->>'plano' = ''
                     FROM jsonb_array_elements(rx_central_tela_clientes()->'clientes') x WHERE x->>'cliente_id' = 'CLI-T218'),
                  'Clientes: o mostrado ao lado do gravado (as ações seguem com o gravado)');
SELECT pg_temp.ok((SELECT x->>'plano_nome' = 'Gestão' FROM jsonb_array_elements(rx_central_tela_clientes()->'clientes') x WHERE x->>'cliente_id' = 'CLI-P218'), 'Clientes: Gestão');
SELECT pg_temp.ok((SELECT rx_central_tela_cliente_ind('CLI-T218')->'cliente'->>'situacao_nome' = 'Em teste até 20/12/2026'
                      AND rx_central_tela_cliente('CLI-T218')->'cliente'->>'plano_nome' = 'Teste (Gestão)'), 'a ficha');
SELECT pg_temp.ok((SELECT x->>'plano_nome' = 'Teste (Gestão)' FROM jsonb_array_elements(rx_central_tela_uso()->'clinicas') x WHERE x->>'cliente_id' = 'CLI-T218'), 'Uso');
SELECT pg_temp.ok((SELECT x->>'plano_nome' = 'Teste (Gestão)' FROM jsonb_array_elements(rx_central_tela_dinheiro()->'testes') x WHERE x->>'cliente_id' = 'CLI-T218'), 'Financeiro: os testes');
SELECT pg_temp.ok((SELECT x->>'plano_nome' = 'Gestão' FROM jsonb_array_elements(rx_central_tela_dinheiro()->'pagantes') x WHERE x->>'cliente_id' = 'CLI-P218'), 'Financeiro: os pagantes');
SELECT pg_temp.ok((SELECT r->>'situacao' = 'Em teste até 20/12/2026' AND r->>'plano' = 'Teste (Gestão)' FROM rx_central_ia_antes('teste_estender', '{"cliente_id": "CLI-T218"}') r),
                  'o cartão da proposta do assistente');
SELECT pg_temp.ok(position('''situacao_nome'', rx_central_situacao(x)' IN pg_get_functiondef('rx_indicacao_item(indicacoes)'::regprocedure)) > 0, 'Indicações: a situação da indicada');
SELECT pg_temp.ok(position('Gestao' IN pg_get_functiondef('rx_central_validar(text,text,cadastro,jsonb)'::regprocedure)) = 0
                  AND position('Gestao ou Enterprise' IN pg_get_functiondef('rx_central_cliente(text,jsonb,bigint,text,text)'::regprocedure)) = 0
                  AND position('rx_plano_nome(v_plano)' IN pg_get_functiondef('rx_central_cliente(text,jsonb,bigint,text,text)'::regprocedure)) > 0,
                  'a mensagem do recurso e o aviso da troca de plano sem "Gestao"');
SELECT pg_temp.ok((SELECT plano = 'Gestao' FROM cadastro WHERE cliente_id = 'CLI-P218'), 'o valor gravado não muda');
ROLLBACK;
