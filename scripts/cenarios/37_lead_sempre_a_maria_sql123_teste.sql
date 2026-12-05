-- Teste do sql/123 (DEC-261): o lead novo vai sempre à Maria quando a URL e a chave dela existem. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita
-- no fim; as clínicas, os telefones e os e-mails são inventados, e a chave é de teste.
-- Confere: sem a chave e com a lista vazia, nada entra; com a chave e a lista vazia, o cadastro começado, o pedido de
-- demonstração e o teste ao vivo entram, e o aceite (ficha.concluida) não; com a lista, o aceite entra; sem a chave e
-- com a lista, segue a lista (como no sql/122).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/37_lead_sempre_a_maria_sql123_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao;
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave');
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';

-- Sem a chave, lista vazia: nada.
INSERT INTO cadastro (cliente_id, status, email, telefone) VALUES ('CLI-L01', 'Lead sem aceite', 'l01@exemplo.com.br', '48900000031');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Pessoa L', 'Clínica L', 'l02@exemplo.com.br', '48900000032');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida), 'sem a chave e com a lista vazia, nada entra na fila');

-- Só a URL, sem a chave: nada.
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test/');
INSERT INTO cadastro (cliente_id, status, email, telefone) VALUES ('CLI-L02', 'Lead sem aceite', 'l03@exemplo.com.br', '48900000033');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida), 'só com a URL, nada entra');

-- Com a URL e a chave, lista vazia: o lead novo entra sempre.
INSERT INTO config_segredos (nome, valor) VALUES ('maria_eventos_chave', 'curta');
INSERT INTO cadastro (cliente_id, status, email, telefone) VALUES ('CLI-L06', 'Lead sem aceite', 'l09@exemplo.com.br', '48900000040');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida), 'com a chave curta demais, nada entra (a mesma regra do lote)');
UPDATE config_segredos SET valor = repeat('k', 40) WHERE nome = 'maria_eventos_chave';
INSERT INTO cadastro (cliente_id, status, email, telefone, _origem) VALUES ('CLI-L03', 'Lead sem aceite', 'l04@exemplo.com.br', '48900000034', 'https://rxsync.com.br/?gclid=XYZ123');
INSERT INTO cadastro (cliente_id, status, email, telefone, interna) VALUES ('CLI-L04', 'Lead sem aceite', 'l05@exemplo.com.br', '48900000035', 'SIM');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Pessoa M', 'Clínica M', 'l06@exemplo.com.br', '48900000036');
INSERT INTO mini_teste (telefone, clinica, especialidade) VALUES ('5548900000037', 'Clínica N', 'pediatria');
UPDATE mini_teste SET n_msgs = 5 WHERE telefone = '5548900000037';
SELECT pg_temp.ok((SELECT count(*) = 1 FROM maria_saida WHERE tipo = 'ficha.iniciada' AND ref_externa = 'CLI-L03'), 'com a chave, o cadastro começado entra sem a lista; o interno não');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida WHERE ref_externa = 'CLI-L04'), 'a clínica interna não entra');
SELECT pg_temp.ok((SELECT corpo->'origem'->>'referrer' = 'https://rxsync.com.br/' FROM maria_saida WHERE ref_externa = 'CLI-L03'), 'a página de origem vai sem o identificador do clique');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM maria_saida WHERE tipo = 'formulario.enviado'), 'com a chave, o pedido de demonstração entra sem a lista');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM maria_saida WHERE tipo = 'mini_teste.concluido'), 'com a chave, o teste ao vivo entra sem a lista');
UPDATE cadastro SET status = 'Em teste', data_aceite = '2026-12-05 10:00:00' WHERE cliente_id = 'CLI-L03';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida WHERE tipo = 'ficha.concluida'), 'o aceite continua na lista: vazia, não entra');

-- O aceite com a lista.
UPDATE central_config SET valor = 'ficha.concluida' WHERE chave = 'maria_eventos';
UPDATE cadastro SET data_aceite = '' WHERE cliente_id = 'CLI-L03';
UPDATE cadastro SET data_aceite = '2026-12-05 10:01:00' WHERE cliente_id = 'CLI-L03';
SELECT pg_temp.ok((SELECT count(*) = 1 FROM maria_saida WHERE tipo = 'ficha.concluida'), 'com a lista, o aceite entra');

-- Sem a chave, com a lista: como no sql/122.
DELETE FROM config_segredos WHERE nome = 'maria_eventos_chave';
UPDATE central_config SET valor = 'formulario.enviado' WHERE chave = 'maria_eventos';
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Pessoa O', 'Clínica O', 'l07@exemplo.com.br', '48900000038');
INSERT INTO cadastro (cliente_id, status, email, telefone) VALUES ('CLI-L05', 'Lead sem aceite', 'l08@exemplo.com.br', '48900000039');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM maria_saida WHERE tipo = 'formulario.enviado'), 'sem a chave, o tipo da lista entra');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida WHERE ref_externa = 'CLI-L05'), 'sem a chave, o tipo fora da lista não entra');
ROLLBACK;
