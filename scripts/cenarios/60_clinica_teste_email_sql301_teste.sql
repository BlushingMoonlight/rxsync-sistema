-- Teste do sql/301 (DEC-523): o e-mail da clínica de teste RX-TESTE passa a ser o institucional. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo numa transação desfeita no fim.
-- O banco-modelo já passou pelo sql/301: o teste põe antes o e-mail que o sql/299 grava, e confere:
--   1) o cadastro e o dono ficam com o endereço novo; as sessões, os aparelhos e os códigos dela caem, e os de outra clínica, não;
--   2) nada mais muda no banco: nem Maria, e-mail, Asaas, aviso ou contato de aviso;
--   3) o dono entra com o código no endereço novo, e o antigo não entra mais;
--   4) rodar de novo não muda nada, nem derruba a sessão aberta;
--   5) o endereço em outra conta (no painel ou no cadastro), a RX-TESTE sem a marca de interna ou sem dono: erro, e nada muda;
--   6) sem a RX-TESTE, nada muda e não há erro.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/60_clinica_teste_email_sql301_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
-- O conteúdo de cada tabela, num resumo: o que mudar aparece pelo nome.
CREATE FUNCTION pg_temp.foto() RETURNS TABLE (tabela text, resumo text) LANGUAGE plpgsql AS $$
DECLARE t text;
BEGIN
  FOR t IN SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE' LOOP
    tabela := t;
    EXECUTE format('SELECT md5(COALESCE(string_agg(x::text, chr(10) ORDER BY x::text), '''')) FROM %I x', t) INTO resumo;
    RETURN NEXT;
  END LOOP;
END $$;

SELECT pg_temp.ok((SELECT email = 'acesso@rxsync.com.br' FROM cadastro WHERE cliente_id = 'RX-TESTE')
              AND (SELECT count(*) = 1 FROM painel_usuarios WHERE cliente_id = 'RX-TESTE' AND email = 'acesso@rxsync.com.br' AND papel = 'dono'),
                  'depois de todos os SQL, o cadastro e o dono têm o endereço institucional');

-- Como o sql/299 deixou, com uma sessão, um aparelho e códigos abertos; e outra clínica com os dela. Os eventos da Maria ligados:
-- a marca de interna é a única coisa que segura.
UPDATE central_config SET valor = 'ficha.iniciada,ficha.concluida,cliente.ativo,cliente.golive,cliente.pagou,onboarding.parado,teste.acabando' WHERE chave = 'maria_eventos';
UPDATE cadastro SET email = 'antes@clinica.test' WHERE cliente_id = 'RX-TESTE';
UPDATE painel_usuarios SET email = 'antes@clinica.test' WHERE cliente_id = 'RX-TESTE' AND papel = 'dono';
INSERT INTO cadastro (cliente_id, email, nome_exibicao) VALUES ('CLI-OUTRA-301', 'outra@clinica.test', 'Outra Clínica');
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-OUTRA-301', 'outra@clinica.test', 'dono'), ('RX-TESTE', 'equipe@clinica.test', 'equipe');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em) SELECT 'sessao-' || id, id, cliente_id, now() + interval '8 hours' FROM painel_usuarios WHERE email LIKE '%@clinica.test';
INSERT INTO painel_aparelhos (usuario_id, atual_hash, vence_em) SELECT id, 'aparelho-' || id, now() + interval '90 days' FROM painel_usuarios WHERE email LIKE '%@clinica.test';
INSERT INTO painel_desafios (hash, finalidade, usuario_id, codigo_hash, expira_em) SELECT 'desafio-' || id, 'entrar', id, 'x', now() + interval '10 minutes' FROM painel_usuarios WHERE email LIKE '%@clinica.test';
INSERT INTO painel_codigos (codigo_sha, cliente_id, quem, para, vence_em) VALUES ('codigo-rx', 'RX-TESTE', 'dono', '24', now() + interval '3 minutes'), ('codigo-outra', 'CLI-OUTRA-301', 'dono', '24', now() + interval '3 minutes');
CREATE TEMP TABLE f0 AS SELECT * FROM pg_temp.foto();
CREATE TEMP TABLE c0 AS SELECT to_jsonb(c) - 'email' - 'atualizado_em' AS j FROM cadastro c WHERE cliente_id = 'RX-TESTE';
SAVEPOINT como_o_299;

-- 1) e 2) A troca.
\i sql/301_email_da_clinica_de_teste.sql
SET client_min_messages = notice;
SELECT pg_temp.ok((SELECT email = 'acesso@rxsync.com.br' FROM cadastro WHERE cliente_id = 'RX-TESTE')
              AND (SELECT count(*) = 1 FROM painel_usuarios WHERE cliente_id = 'RX-TESTE' AND papel = 'dono' AND email = 'acesso@rxsync.com.br'), 'o cadastro e o dono com o endereço novo');
SELECT pg_temp.ok((SELECT to_jsonb(c) - 'email' - 'atualizado_em' = c0.j FROM cadastro c, c0 WHERE c.cliente_id = 'RX-TESTE'), 'o resto do cadastro fica igual, também os contatos de aviso');
SELECT pg_temp.ok((SELECT array_agg(n.tabela ORDER BY n.tabela) = ARRAY['cadastro', 'painel_aparelhos', 'painel_codigos', 'painel_desafios', 'painel_sessoes', 'painel_usuarios']
                     FROM pg_temp.foto() n JOIN f0 USING (tabela) WHERE n.resumo <> f0.resumo), 'só o cadastro e as tabelas da entrada mudaram: nada à Maria, nenhum e-mail, aviso ou cobrança');
SELECT pg_temp.ok((SELECT count(*) = 2 AND bool_and(encerrada_em IS NOT NULL) FROM painel_sessoes WHERE cliente_id = 'RX-TESTE')
              AND NOT EXISTS (SELECT 1 FROM painel_aparelhos a JOIN painel_usuarios u ON u.id = a.usuario_id WHERE u.cliente_id = 'RX-TESTE')
              AND (SELECT count(*) = 2 AND bool_and(d.usado_em IS NOT NULL) FROM painel_desafios d JOIN painel_usuarios u ON u.id = d.usuario_id WHERE u.cliente_id = 'RX-TESTE')
              AND (SELECT usado_em IS NOT NULL FROM painel_codigos WHERE codigo_sha = 'codigo-rx'), 'as sessões, os aparelhos e os códigos dela caíram, também os da equipe');
SELECT pg_temp.ok((SELECT u.email = 'outra@clinica.test' AND s.encerrada_em IS NULL AND a.id IS NOT NULL AND d.usado_em IS NULL
                     FROM painel_usuarios u JOIN painel_sessoes s ON s.usuario_id = u.id JOIN painel_aparelhos a ON a.usuario_id = u.id JOIN painel_desafios d ON d.usuario_id = u.id
                    WHERE u.cliente_id = 'CLI-OUTRA-301')
              AND (SELECT usado_em IS NULL FROM painel_codigos WHERE codigo_sha = 'codigo-outra'), 'a outra clínica continua como estava');

-- 3) A entrada.
SELECT pg_temp.ok(NOT (rx_painel_preparar('entrar_email', '{"email":"antes@clinica.test"}', '192.0.2.30', 'iPad') ? 'email_codigo'), 'o e-mail antigo não recebe mais código');
CREATE TEMP TABLE pedido AS SELECT rx_painel_preparar('entrar_email', '{"email":"acesso@rxsync.com.br"}', '192.0.2.31', 'iPad') AS r;
SELECT pg_temp.ok((SELECT r->'email_codigo'->>'para' = 'acesso@rxsync.com.br' FROM pedido), 'o código vai ao endereço novo');
CREATE TEMP TABLE entrou AS SELECT rx_painel('entrar_codigo', NULL, jsonb_build_object('desafio', r->>'desafio',
    'codigo', substring(r::text FROM 'painel: (\d{6})')), '192.0.2.31', 'iPad')->'resposta' AS r FROM pedido;
SELECT pg_temp.ok((SELECT (r->>'ok')::boolean AND r->>'sessao' ~ '^[0-9a-f]{64}$' FROM entrou), 'entra com o código');

-- 4) De novo, com a sessão aberta.
CREATE TEMP TABLE f1 AS SELECT * FROM pg_temp.foto();
\i sql/301_email_da_clinica_de_teste.sql
SET client_min_messages = notice;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_temp.foto() n JOIN f1 USING (tabela) WHERE n.resumo <> f1.resumo), 'a segunda vez não muda nada, e a sessão aberta fica');

-- 5) O que para com erro. O arquivo roda inteiro; o erro desfaz tudo até o savepoint, e o texto dele fica na LAST_ERROR_MESSAGE.
\set ON_ERROR_STOP 0
ROLLBACK TO SAVEPOINT como_o_299;
UPDATE painel_usuarios SET email = 'acesso@rxsync.com.br' WHERE cliente_id = 'CLI-OUTRA-301';
SAVEPOINT caso;
\i sql/301_email_da_clinica_de_teste.sql
\set parou :ERROR
ROLLBACK TO SAVEPOINT caso;
SELECT pg_temp.ok(:'parou'::boolean AND :'LAST_ERROR_MESSAGE' LIKE '%já é de outra conta%' AND (SELECT email = 'antes@clinica.test' FROM cadastro WHERE cliente_id = 'RX-TESTE'), 'o endereço na entrada de outra clínica: erro, e nada muda') \gset
\if :ERROR
  \quit 3
\endif
ROLLBACK TO SAVEPOINT como_o_299;
UPDATE cadastro SET email = ' Acesso@rxsync.com.br' WHERE cliente_id = 'CLI-OUTRA-301';
SAVEPOINT caso;
\i sql/301_email_da_clinica_de_teste.sql
\set parou :ERROR
ROLLBACK TO SAVEPOINT caso;
SELECT pg_temp.ok(:'parou'::boolean AND :'LAST_ERROR_MESSAGE' LIKE '%já é de outra conta%', 'o endereço no cadastro de outra clínica: erro') \gset
\if :ERROR
  \quit 3
\endif
ROLLBACK TO SAVEPOINT como_o_299;
UPDATE cadastro SET interna = '' WHERE cliente_id = 'RX-TESTE';
SAVEPOINT caso;
\i sql/301_email_da_clinica_de_teste.sql
\set parou :ERROR
ROLLBACK TO SAVEPOINT caso;
SELECT pg_temp.ok(:'parou'::boolean AND :'LAST_ERROR_MESSAGE' LIKE '%não está marcada como interna%', 'sem a marca de interna: erro') \gset
\if :ERROR
  \quit 3
\endif
ROLLBACK TO SAVEPOINT como_o_299;
UPDATE painel_usuarios SET desativado_em = now() WHERE cliente_id = 'RX-TESTE' AND papel = 'dono';
SAVEPOINT caso;
\i sql/301_email_da_clinica_de_teste.sql
\set parou :ERROR
ROLLBACK TO SAVEPOINT caso;
SELECT pg_temp.ok(:'parou'::boolean AND :'LAST_ERROR_MESSAGE' LIKE '%tem 0 dono(s)%', 'sem dono: erro') \gset
\if :ERROR
  \quit 3
\endif
\set ON_ERROR_STOP 1

-- 6) Sem a RX-TESTE.
ROLLBACK TO SAVEPOINT como_o_299;
UPDATE cadastro SET cliente_id = 'RX-TESTE-FORA' WHERE cliente_id = 'RX-TESTE';
\i sql/301_email_da_clinica_de_teste.sql
SET client_min_messages = notice;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE email = 'acesso@rxsync.com.br'), 'sem a RX-TESTE no cadastro, nada muda e não há erro');
ROLLBACK;
