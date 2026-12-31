-- Teste do sql/246 (DEC-438): "Maria: avisada" só com o evento gravado por ela. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados. Tudo numa transação desfeita no fim; as pessoas e os telefones são inventados.
-- Confere: na fila e com o 500, a linha do tempo não diz "avisada"; o 200 sem o recebido não entrega; o 202 com ele, sim;
-- a espera cresce até 1 hora; o 401 tenta de novo e avisa; a 5ª falha avisa uma vez; a 100ª e os 7 dias desistem; o evento
-- que perdeu a razão de ser não vai.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_maria_avisada_sql246_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao;
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test/'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
UPDATE central_config SET valor = 'ficha.iniciada,ficha.concluida,mini_teste.concluido,formulario.enviado' WHERE chave = 'maria_eventos';
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_leads';
INSERT INTO central_sessoes (token_hash, expira_em) VALUES (rx_central_sha(repeat('a2', 32)), now() + interval '1 day');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Pessoa Inventada', 'Clínica Inventada', 'p246@exemplo.com.br', '48900000246');
CREATE FUNCTION pg_temp.ev() RETURNS uuid LANGUAGE sql AS $$ SELECT evento_id FROM maria_saida WHERE tipo = 'formulario.enviado' $$;
-- As linhas da Maria na linha do tempo do lead, pela mesma chamada da Central.
CREATE FUNCTION pg_temp.linha() RETURNS text LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  r := rx_central_leads('lead', repeat('a2', 32), jsonb_build_object('id', (SELECT lead FROM rx_leads_fontes() WHERE fonte = 'pedido')), '', '');
  RETURN (SELECT string_agg((x->>'tipo') || COALESCE(':' || (x->>'codigo'), ''), ' | ') FROM jsonb_array_elements(r->'resposta'->'dados'->'linha') x WHERE x->>'tipo' LIKE 'maria_%');
END $$;

SELECT pg_temp.ok(pg_temp.linha() = 'maria_nao_recebeu:na fila', 'na fila, não diz avisada: ' || COALESCE(pg_temp.linha(), 'nada'));
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), 500, false) = 'reenviar', '500 = tenta de novo');
SELECT pg_temp.ok(pg_temp.linha() = 'maria_nao_recebeu:tentando de novo, 1 tentativa, código 500', 'com o 500, diz que tenta de novo: ' || pg_temp.linha());
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), 200, false) = 'reenviar', 'o 200 sem o recebido não entrega');
SELECT pg_temp.ok((SELECT corpo IS NOT NULL AND estado = 'pendente' FROM maria_saida WHERE evento_id = pg_temp.ev()), 'e o corpo fica');
SELECT rx_maria_saida_resultado(pg_temp.ev(), 500, false), rx_maria_saida_resultado(pg_temp.ev(), 0, NULL);
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), 500, false) = 'atrasado', 'a 5ª falha seguida avisa');
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), 500, false) = 'reenviar', 'a 6ª não avisa de novo');
SELECT rx_maria_saida_resultado(pg_temp.ev(), 500, false) FROM generate_series(1, 6);
SELECT pg_temp.ok((SELECT tentativas = 12 AND proxima_em = now() + interval '1 hour' FROM maria_saida WHERE evento_id = pg_temp.ev()), 'a espera cresce até 1 hora, nunca 17');
-- O 400 e o 409 sem o erro do contrato (vazio) não são da Maria: o aviso fica (sql/311, DEC-535); com ele, encerram.
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), c, NULL) = 'reenviar', c || ' sem o corpo do contrato tenta de novo') FROM (VALUES (400), (409), (200)) v(c);
SELECT pg_temp.ok((SELECT corpo IS NOT NULL AND estado = 'pendente' FROM maria_saida WHERE evento_id = pg_temp.ev()), 'e o corpo continua na fila');
SAVEPOINT sem_erro;
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), 409, false) = 'erro', 'o 409 com o erro do contrato encerra');
ROLLBACK TO sem_erro;
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), 202, true) = 'entregue', '202 com o recebido = entregue');
SELECT pg_temp.ok(pg_temp.linha() = 'maria_avisada', 'agora, e só agora, diz avisada: ' || pg_temp.linha());

-- A chave recusada não perde o lead; a 100ª tentativa e os 7 dias desistem.
UPDATE maria_saida SET estado = 'pendente', fim_em = NULL, corpo = '{}', tentativas = 0;
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), 401, false) = 'atrasado', '401 avisa na 1ª e tenta de novo');
UPDATE maria_saida SET tentativas = 99;
SELECT pg_temp.ok(rx_maria_saida_resultado(pg_temp.ev(), 500, false) = 'desistiu', 'a 100ª desiste');
SELECT pg_temp.ok(pg_temp.linha() = 'maria_nao_recebeu:não avisada, código 500', 'e a linha diz não avisada: ' || pg_temp.linha());
UPDATE maria_saida SET estado = 'pendente', fim_em = NULL, corpo = '{}', tentativas = 3, criado_em = now() - interval '4 days';
SELECT rx_maria_saida_resultado(pg_temp.ev(), 500, false);
SELECT pg_temp.ok((SELECT proxima_em = now() + interval '6 hours' FROM maria_saida), 'depois do 3º dia, de 6 em 6 horas');
DELETE FROM maria_saida;

-- O que perdeu a razão de ser enquanto esperava.
INSERT INTO cadastro (cliente_id, status, email, telefone) VALUES ('CLI-T46', 'Lead sem aceite', 't46@exemplo.com.br', '48900000247'),
  ('CLI-T47', 'Em implantação', 't47@exemplo.com.br', '48900000248'), ('CLI-T48', 'Ativo', 't48@exemplo.com.br', '48900000249');
DELETE FROM maria_saida;
INSERT INTO maria_saida (tipo, ref_externa, corpo, tentativas) VALUES ('ficha.iniciada', 'CLI-T46', '{}', 2), ('onboarding.parado', 'CLI-T47', '{}', 2),
  ('onboarding.parado', 'CLI-T48', '{}', 2), ('ficha.iniciada', 'CLI-T48', '{}', 0);
SELECT pg_temp.ok((SELECT count(*) = 3 FROM rx_maria_saida_lote(20)) , 'a implantação parada de quem já saiu dela não vai');
SELECT pg_temp.ok((SELECT estado = 'venceu' AND corpo IS NULL FROM maria_saida WHERE tipo = 'onboarding.parado' AND ref_externa = 'CLI-T48'), 'e fica como vencida, sem o corpo');
UPDATE cadastro SET data_aceite = '2026-12-22 10:00:00' WHERE cliente_id = 'CLI-T46';
UPDATE maria_saida SET proxima_em = now() WHERE estado = 'pendente';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_maria_saida_lote(20) WHERE tipo = 'ficha.iniciada' AND corpo = '{}' AND evento_id IN (SELECT evento_id FROM maria_saida WHERE ref_externa = 'CLI-T46')), 'o cadastro parado de quem concluiu não vai');
ROLLBACK;
