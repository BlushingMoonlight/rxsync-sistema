-- Teste do sql/179 (DEC-333): a clínica de teste nova, RX-TESTE, direto no banco. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere:
--   1) a clínica existe, interna, com o e-mail do dono, e zerada (sem consulta, paciente, conversa, uso, cobrança, marco);
--   2) o dono do painel existe, sem senha; rodar o sql/179 de novo não duplica nada nem muda os tokens;
--   3) nenhum disparo: nem lead (rx_leads, mesmo como "Lead sem aceite"), nem evento à Maria (rx_maria_evento e
--      rx_maria_evento_cliente, com todos os tipos ligados), nem passo parado do cadastro (rx_retomada_etapa), nem aviso
--      dos Termos (rx_termos_com_conta, mesmo com os Termos aceitos), nem marco da medição (cadastro_marcos);
--   4) a prova do contrário: a mesma clínica sem a marca de interna vira lead e gera evento à Maria (o teste mede algo);
--   5) a RX-TESTE-INTERNA antiga e a clínica de teste da cobrança não mudam.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/60_clinica_teste_nova_sql179_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- O que existia antes (a antiga e a chave da cobrança), para conferir no fim que nada mudou.
CREATE TEMP TABLE antes AS
  SELECT (SELECT to_jsonb(c) FROM cadastro c WHERE c.cliente_id = 'RX-TESTE-INTERNA') AS antiga,
         (SELECT valor FROM central_config WHERE chave = 'cobranca_teste_cliente') AS cobranca;

-- O sql/301 (DEC-523) trocou depois o e-mail dela: aqui volta o que o sql/179 gravou.
UPDATE cadastro SET email = 'jean@rxsync.com.br' WHERE cliente_id = 'RX-TESTE';
UPDATE painel_usuarios SET email = 'jean@rxsync.com.br' WHERE cliente_id = 'RX-TESTE' AND papel = 'dono';

-- 1) A clínica, zerada.
SELECT pg_temp.ok((SELECT count(*) = 1 FROM cadastro WHERE cliente_id = 'RX-TESTE'), 'a RX-TESTE existe');
SELECT pg_temp.ok((SELECT interna = 'SIM' AND email = 'jean@rxsync.com.br' AND status = 'Em implantação'
                     AND length(chave_interna) = 28 FROM cadastro WHERE cliente_id = 'RX-TESTE'),
                  'interna, com o e-mail do dono, em implantação e com a chave do painel');
DO $$
DECLARE t text; n bigint; tot bigint := 0;
BEGIN
  FOR t IN SELECT c.table_name FROM information_schema.columns c JOIN information_schema.tables x
             ON x.table_schema = c.table_schema AND x.table_name = c.table_name AND x.table_type = 'BASE TABLE'
            WHERE c.table_schema = 'public' AND c.column_name = 'cliente_id'
              AND c.table_name NOT IN ('cadastro', 'painel_usuarios')
  LOOP
    EXECUTE format('SELECT count(*) FROM %I WHERE cliente_id = %L', t, 'RX-TESTE') INTO n;
    IF n > 0 THEN RAISE NOTICE 'linha em %: %', t, n; END IF;
    tot := tot + n;
  END LOOP;
  PERFORM pg_temp.ok(tot = 0, 'zerada: nenhuma linha da RX-TESTE fora do cadastro e do dono do painel');
END $$;

-- 2) O dono e o rodar de novo.
SELECT pg_temp.ok((SELECT count(*) = 1 FROM painel_usuarios WHERE cliente_id = 'RX-TESTE' AND email = 'jean@rxsync.com.br'
                     AND papel = 'dono' AND senha_hash IS NULL AND desativado_em IS NULL), 'o dono do painel, sem senha');
CREATE TEMP TABLE tokens AS SELECT token_conexao, chave_interna FROM cadastro WHERE cliente_id = 'RX-TESTE';
-- O sql/179 é da época em que a coluna se chamava token_autoedicao (antes do sql/203, DEC-376): o nome antigo volta só
-- enquanto ele roda de novo, dentro da transação desfeita no fim.
ALTER TABLE cadastro RENAME COLUMN chave_interna TO token_autoedicao;
\i sql/179_clinica_teste_nova.sql
ALTER TABLE cadastro RENAME COLUMN token_autoedicao TO chave_interna;
SET client_min_messages = notice;
SELECT pg_temp.ok((SELECT count(*) = 1 FROM cadastro WHERE cliente_id = 'RX-TESTE')
              AND (SELECT count(*) = 1 FROM painel_usuarios WHERE email = 'jean@rxsync.com.br'), 'rodar de novo não duplica');
SELECT pg_temp.ok((SELECT c.token_conexao = t.token_conexao AND c.chave_interna = t.chave_interna
                     FROM cadastro c, tokens t WHERE c.cliente_id = 'RX-TESTE'), 'rodar de novo não troca os tokens');

-- 3) Nenhum disparo. Todos os eventos da Maria ligados, para a marca de interna ser a única coisa que segura.
UPDATE central_config SET valor = 'ficha.iniciada,ficha.concluida,cliente.ativo,cliente.cancelou,cliente.conectou,cliente.atrasou,cliente.parado'
 WHERE chave = 'maria_eventos';
INSERT INTO central_config (chave, valor) SELECT 'maria_eventos', 'ficha.iniciada,ficha.concluida,cliente.ativo,cliente.cancelou,cliente.conectou,cliente.atrasou,cliente.parado'
 WHERE NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'maria_eventos');
CREATE TEMP TABLE saida0 AS SELECT count(*) AS n FROM maria_saida;
UPDATE cadastro SET status = 'Lead sem aceite', telefone = '5548900000179' WHERE cliente_id = 'RX-TESTE';
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_leads() l WHERE l.cliente_id = 'RX-TESTE' OR 'RX-TESTE' = ANY (l.refs)
                                 OR l.email = 'jean@rxsync.com.br'), 'não vira lead (nem como "Lead sem aceite")');
SELECT pg_temp.ok(rx_maria_evento('ficha.iniciada', 'RX-TESTE') IS NULL, 'sem evento ficha.iniciada à Maria');
SELECT pg_temp.ok(rx_maria_evento('ficha.concluida', 'RX-TESTE') IS NULL, 'sem evento ficha.concluida à Maria');
SELECT pg_temp.ok(rx_maria_evento_cliente('cliente.ativo', 'RX-TESTE', 'x179', '{}'::jsonb) IS NULL, 'sem evento de cliente à Maria');
SELECT pg_temp.ok(rx_retomada_etapa('RX-TESTE') = '', 'sem passo parado do cadastro: a Maria não é avisada dela');
UPDATE cadastro SET status = 'Ativo', ativo = 'SIM', data_aceite = '2026-12-10 10:00:00', data_golive = '2026-12-10',
                    versao_termos = (SELECT max(versao) FROM termos_versoes) WHERE cliente_id = 'RX-TESTE';
SELECT pg_temp.ok(NOT rx_termos_com_conta(c), 'sem o aviso de 30 dias dos Termos') FROM cadastro c WHERE c.cliente_id = 'RX-TESTE';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM cadastro_marcos WHERE cliente_id = 'RX-TESTE'), 'sem marco da medição do cadastro');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida) = (SELECT n FROM saida0), 'nada novo na maria_saida (nem pelos gatilhos)');

-- 4) A prova do contrário: sem a marca, a mesma clínica gera o evento e vira lead.
UPDATE cadastro SET interna = '', status = 'Lead sem aceite', data_aceite = '', data_golive = '' WHERE cliente_id = 'RX-TESTE';
SELECT pg_temp.ok(rx_maria_evento('ficha.iniciada', 'RX-TESTE') IS NOT NULL, 'sem a marca, o evento à Maria sairia');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM rx_leads() l WHERE l.cliente_id = 'RX-TESTE' OR 'RX-TESTE' = ANY (l.refs)
                             OR l.email = 'jean@rxsync.com.br'), 'sem a marca, viraria lead');

-- 5) A antiga e a chave da cobrança não mudaram.
SELECT pg_temp.ok((SELECT a.antiga IS NOT DISTINCT FROM (SELECT to_jsonb(c) FROM cadastro c WHERE c.cliente_id = 'RX-TESTE-INTERNA')
                     FROM antes a), 'a RX-TESTE-INTERNA não mudou');
SELECT pg_temp.ok((SELECT a.cobranca IS NOT DISTINCT FROM (SELECT valor FROM central_config WHERE chave = 'cobranca_teste_cliente')
                     FROM antes a), 'a clínica de teste da cobrança não mudou');
-- o e-mail do dono já numa clínica de verdade: o sql/179 não grava nada e não dá erro (a publicação segue)
SAVEPOINT antes_outra;
DELETE FROM painel_usuarios WHERE cliente_id = 'RX-TESTE';
DELETE FROM cadastro WHERE cliente_id = 'RX-TESTE';
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-OUTRA-179', 'jean@rxsync.com.br', 'dono');
ALTER TABLE cadastro RENAME COLUMN chave_interna TO token_autoedicao;
\i sql/179_clinica_teste_nova.sql
ALTER TABLE cadastro RENAME COLUMN token_autoedicao TO chave_interna;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = 'RX-TESTE')
  AND (SELECT count(*) FROM painel_usuarios WHERE email = 'jean@rxsync.com.br') = 1,
  'e-mail já em outra clínica: nada é gravado, sem erro');
ROLLBACK TO SAVEPOINT antes_outra;

ROLLBACK;
