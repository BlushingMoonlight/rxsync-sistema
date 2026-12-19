-- Teste do sql/233 (DEC-424): o lead sem aceite sem e-mail de encerramento (#509), o lead de clínica de teste fora do funil
-- dos Leads da Central (#518) e o "Em teste até" só na clínica que está de fato em teste (#520).
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, as clínicas, os telefones e os e-mails são inventados.
-- Confere: o "Excluir a clínica" no lead que nunca aceitou os Termos não manda e-mail (e segue pelo 31), e a clínica de
-- verdade continua recebendo o "Encerramento"; o lead ligado à clínica da cobrança de teste (DEC-399) não aparece em
-- nenhuma lista nem contagem dos Leads, e o ligado a uma clínica que conta aparece; a clínica de teste em "Excluir agora",
-- "Aguardando dados" ou "Congelado" não está mais "em teste" (situação, plano e liberar recurso), a em teste de verdade
-- continua, e o funil dos Leads a mantém na etapa "teste".
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/76_tres_consertos_sql233_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_situacao';
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.excluir(p_cliente text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_clinicas('cliente_excluir', repeat('1', 64),
    jsonb_build_object('cliente_id', p_cliente, 'confirmacao', 'CONFIRMAR', 'motivo', 'Cadastro sem aceite',
      'confirmacao_nome', (SELECT rx_central_nome(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY row_number LIMIT 1)),
    '10.0.0.1', 'iPad · Safari') $$;
CREATE FUNCTION pg_temp.leads(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_leads(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;
CREATE FUNCTION pg_temp.ac(p interval) RETURNS text LANGUAGE sql AS $$ SELECT to_char(now() AT TIME ZONE 'America/Sao_Paulo' - p, 'YYYY-MM-DD HH24:MI:SS') $$;

UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
DELETE FROM uso_mensagens; DELETE FROM cadastro;

-- ============================================================ 1) o lead sem aceite não recebe o e-mail de encerramento
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite) VALUES
  ('CLI-L233', '', 'Pessoa Sem Aceite', 'lead233@exemplo.com.br', '41900002331', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-V233', 'Clínica Verdadeira', 'Pessoa Verdadeira', 'verd233@exemplo.com.br', '41900002332', 'Ativo', 'contratado', 'SIM', '', '2026-11-01 10:00:00');
CREATE TEMP TABLE r1 AS SELECT pg_temp.excluir('CLI-L233') AS r;
SELECT pg_temp.ok((SELECT (r -> 'resposta' ->> 'ok') = 'true' AND jsonb_typeof(r -> 'email_clinica') IS DISTINCT FROM 'object'
                          AND r -> 'agora' -> 0 ->> 'acao' = 'desconectar'
                          AND r -> 'resposta' ->> 'mensagem' LIKE 'Nenhum e-mail foi para a clínica (lead sem aceite). Contrato encerrado hoje%' FROM r1)
                  AND (SELECT btrim(cancelar_em) <> '' FROM cadastro WHERE cliente_id = 'CLI-L233'),
  'o lead que nunca aceitou os Termos: encerra pelo 31, sem o e-mail "Encerramento"');
CREATE TEMP TABLE r2 AS SELECT pg_temp.excluir('CLI-V233') AS r;
SELECT pg_temp.ok((SELECT jsonb_typeof(r -> 'email_clinica') = 'object' AND r -> 'email_clinica' ->> 'para' = 'verd233@exemplo.com.br'
                          AND r -> 'email_clinica' ->> 'assunto' LIKE 'Encerramento da assinatura RXSync%' FROM r2),
  'a clínica de verdade continua recebendo o e-mail de encerramento');

-- ============================================================ 2) o lead de clínica de teste fora do funil dos Leads
DELETE FROM cadastro;
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES
  ('Pessoa Teste', 'Clínica Teste', 'q233@exemplo.com.br', '48900002333', now() - interval '3 hours'),
  ('Pessoa Normal', 'Clínica Normal', 'n233@exemplo.com.br', '48900002334', now() - interval '3 hours'),
  ('Pessoa Solta', 'Clínica Solta', 's233@exemplo.com.br', '48900002335', now() - interval '3 hours');
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite, trial_fim) VALUES
  ('CLI-Q233', 'Clínica Teste', 'Pessoa Teste', 'q233@exemplo.com.br', '48900002333', 'Em teste', 'teste', 'SIM', '', pg_temp.ac('2 hours'), '2026-12-30'),
  ('CLI-N233', 'Clínica Normal', 'Pessoa Normal', 'n233@exemplo.com.br', '48900002334', 'Ativo', 'contratado', 'SIM', '', pg_temp.ac('2 hours'), '');
UPDATE central_config SET valor = 'CLI-Q233' WHERE chave = 'cobranca_teste_cliente';
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_leads() WHERE telefone = '48900002333') AND NOT EXISTS (SELECT 1 FROM rx_leads_funil() WHERE cliente_id = 'CLI-Q233' OR lead = 'c-CLI-Q233'),
  'o lead da clínica de teste da cobrança não está no funil');
SELECT pg_temp.ok((SELECT NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r->'dados'->'leads') x WHERE x->>'telefone' = '48900002333' OR x->>'cliente_id' = 'CLI-Q233')
                          AND r->'dados'->'contagem' = '{"sem_resposta": 1, "sem_resposta_24h": 0, "conversa": 0, "teste": 0, "contratou": 1, "encerrados": 0}'::jsonb
                     FROM pg_temp.leads('leads', '{}') r), 'a Central: nem na lista nem na contagem (a solta em Sem resposta, a normal em Contratou)');
SELECT pg_temp.ok((SELECT NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r->'dados'->'leads') x WHERE x->>'cliente_id' = 'CLI-Q233')
                     FROM pg_temp.leads('leads', '{"visao": "teste"}') r), 'a etapa Em teste não traz a clínica de teste');
-- esvaziada a cobranca_teste_cliente, a clínica volta a contar (a regra única, DEC-399)
UPDATE central_config SET valor = '' WHERE chave = 'cobranca_teste_cliente';
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM rx_leads_funil() WHERE cliente_id = 'CLI-Q233' AND etapa = 'teste'), 'esvaziada a cobranca_teste_cliente, ela volta ao funil, em teste');

-- ============================================================ 3) o "Em teste até" só na clínica que está de fato em teste
DELETE FROM pedidos_demonstracao; DELETE FROM cadastro;
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite, trial_fim) VALUES
  ('CLI-T233', 'Clínica Em Teste', 'Pessoa T', 't233@exemplo.com.br', '48900002341', 'Em teste', 'teste', 'SIM', '', pg_temp.ac('1 day'), '2026-12-30'),
  ('CLI-E233', 'Clínica Excluir', 'Pessoa E', 'e233@exemplo.com.br', '48900002342', 'Excluir agora', 'teste', 'NAO', '', pg_temp.ac('1 day'), '2026-12-30'),
  ('CLI-A233', 'Clínica Aguardando', 'Pessoa A', 'a233@exemplo.com.br', '48900002343', 'Aguardando dados', 'teste', 'NAO', '', pg_temp.ac('1 day'), '2026-12-30'),
  ('CLI-G233', 'Clínica Congelada', 'Pessoa G', 'g233@exemplo.com.br', '48900002344', 'Congelado', 'teste', 'NAO', '', pg_temp.ac('1 day'), '2026-12-30');
SELECT pg_temp.ok((SELECT rx_teste_em_curso(c) AND rx_central_situacao(c) = 'Em teste até 30/12/2026' AND rx_central_plano(c) = 'Teste (Gestão)'
                     FROM cadastro c WHERE cliente_id = 'CLI-T233'), 'a em teste de verdade: continua, com o "Em teste até"');
SELECT pg_temp.ok((SELECT NOT bool_or(rx_teste_em_curso(c)) AND bool_and(rx_central_situacao(c) = btrim(c.status)) AND bool_and(rx_central_plano(c) <> 'Teste (Gestão)')
                     FROM cadastro c WHERE cliente_id IN ('CLI-E233', 'CLI-A233', 'CLI-G233')),
  '"Excluir agora", "Aguardando dados" e "Congelado": a situação é o status e o plano não é "Teste (Gestão)"');
-- o funil dos Leads mantém a clínica de teste nesses três status na etapa "teste" (e não em "encerrado")
SELECT pg_temp.ok((SELECT bool_and(etapa = 'teste' AND motivo IS NULL) AND count(*) = 3 FROM rx_leads_funil() WHERE cliente_id IN ('CLI-E233', 'CLI-A233', 'CLI-G233')),
  'o funil dos Leads: as três seguem na etapa "teste"');
ROLLBACK;
