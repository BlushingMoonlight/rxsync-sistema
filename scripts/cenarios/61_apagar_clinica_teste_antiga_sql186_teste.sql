-- Teste do sql/186 (DEC-343): a RX-TESTE-INTERNA sai, e nenhuma outra clínica é tocada. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve; nele o sql/186 já rodou, e o teste põe a antiga de volta como antes). Tudo roda numa transação desfeita
-- no fim. Dados inventados.
-- Confere:
--   1) as travas: a antiga ainda como clínica de teste da cobrança, ou sem a marca de interna: nada sai;
--   2) com tudo certo: as linhas da antiga saem das tabelas da exclusão de conta e o cadastro fica "Excluir agora";
--   3) a prova: as linhas de todas as outras clínicas (uma de verdade, inventada, e a RX-TESTE), em toda tabela com
--      cliente_id, ficam iguais, linha por linha; o cadastro delas não muda;
--   4) rodar de novo não faz nada; depois do 31 ("Dados apagados"), a rx_clinica_teste_remover tira a linha do cadastro.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/61_apagar_clinica_teste_antiga_sql186_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- A antiga como era antes do sql/186 (no banco-modelo, ele já rodou): interna, "Em implantação".
INSERT INTO cadastro (cliente_id, interna, status) VALUES ('RX-TESTE-INTERNA', 'SIM', 'Em implantação') ON CONFLICT DO NOTHING;
UPDATE cadastro SET interna = 'SIM', status = 'Em implantação', ativo = 'SIM' WHERE cliente_id = 'RX-TESTE-INTERNA';

-- Os dados: a mesma coisa na antiga, na RX-TESTE e numa clínica de verdade inventada (CLI-T186).
INSERT INTO cadastro (cliente_id, status, interna, email) VALUES ('CLI-T186', 'Ativo', '', 'contato@clinica-inventada.test');
INSERT INTO pacientes (paciente_id, cliente_id) SELECT 'P-T186-' || x, x FROM unnest(ARRAY['RX-TESTE-INTERNA', 'RX-TESTE', 'CLI-T186']) x;
INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, inicio, fim)
  SELECT x, 'Paciente Inventado', '48900000186', now() + interval '1 day', now() + interval '1 day 30 min'
    FROM unnest(ARRAY['RX-TESTE-INTERNA', 'RX-TESTE', 'CLI-T186']) x;
INSERT INTO medicos (cliente_id, nome) SELECT x, 'Dra. Inventada' FROM unnest(ARRAY['RX-TESTE-INTERNA', 'RX-TESTE', 'CLI-T186']) x;
INSERT INTO uso_mensagens (cliente_id, dia) SELECT x, current_date FROM unnest(ARRAY['RX-TESTE-INTERNA', 'RX-TESTE', 'CLI-T186']) x;
INSERT INTO api_chaves (cliente_id, prefixo, hash) SELECT x, 'pfx' || length(x), md5(x) FROM unnest(ARRAY['RX-TESTE-INTERNA', 'RX-TESTE', 'CLI-T186']) x;
INSERT INTO painel_usuarios (cliente_id, email) VALUES ('RX-TESTE-INTERNA', 'antiga@exemplo-inventado.test'), ('CLI-T186', 'dono@clinica-inventada.test')
  ON CONFLICT DO NOTHING;

-- Uma foto de todas as linhas de toda tabela com cliente_id, fora da antiga (o md5 de cada linha), para o fim.
CREATE TEMP TABLE foto (tabela text, linha text);
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT c.table_name FROM information_schema.columns c JOIN information_schema.tables x
             ON x.table_schema = c.table_schema AND x.table_name = c.table_name AND x.table_type = 'BASE TABLE'
            WHERE c.table_schema = 'public' AND c.column_name = 'cliente_id' ORDER BY 1 LOOP
    EXECUTE format('INSERT INTO foto SELECT %L, md5(z::text) FROM %I z WHERE z.cliente_id IS DISTINCT FROM ''RX-TESTE-INTERNA''', t, t);
  END LOOP;
END $$;
SELECT pg_temp.ok((SELECT count(*) > 0 FROM foto WHERE linha IS NOT NULL), 'a foto das outras clínicas tem linhas');

-- 1) As travas: nada sai.
UPDATE central_config SET valor = 'RX-TESTE-INTERNA' WHERE chave = 'cobranca_teste_cliente';
\i sql/186_apagar_clinica_teste_antiga.sql
SELECT pg_temp.ok((SELECT count(*) = 1 FROM pacientes WHERE cliente_id = 'RX-TESTE-INTERNA'), 'trava: ainda a clínica de teste da cobrança, nada sai');
UPDATE central_config SET valor = 'RX-TESTE' WHERE chave = 'cobranca_teste_cliente';
UPDATE cadastro SET interna = '' WHERE cliente_id = 'RX-TESTE-INTERNA';
\i sql/186_apagar_clinica_teste_antiga.sql
SELECT pg_temp.ok((SELECT count(*) = 1 FROM pacientes WHERE cliente_id = 'RX-TESTE-INTERNA')
                  AND (SELECT status FROM cadastro WHERE cliente_id = 'RX-TESTE-INTERNA') = 'Em implantação', 'trava: sem a marca de interna, nada sai');
UPDATE cadastro SET interna = 'SIM' WHERE cliente_id = 'RX-TESTE-INTERNA';

-- 2) Com tudo certo.
\i sql/186_apagar_clinica_teste_antiga.sql
SELECT pg_temp.ok((SELECT count(*) = 0 FROM pacientes WHERE cliente_id = 'RX-TESTE-INTERNA')
                  AND (SELECT count(*) = 0 FROM agendamentos WHERE cliente_id = 'RX-TESTE-INTERNA')
                  AND (SELECT count(*) = 0 FROM medicos WHERE cliente_id = 'RX-TESTE-INTERNA')
                  AND (SELECT count(*) = 0 FROM uso_mensagens WHERE cliente_id = 'RX-TESTE-INTERNA')
                  AND (SELECT count(*) = 0 FROM api_chaves WHERE cliente_id = 'RX-TESTE-INTERNA')
                  AND (SELECT count(*) = 0 FROM painel_usuarios WHERE cliente_id = 'RX-TESTE-INTERNA'), 'as linhas da antiga saíram');
SELECT pg_temp.ok((SELECT status = 'Excluir agora' AND ativo = 'NAO' FROM cadastro WHERE cliente_id = 'RX-TESTE-INTERNA'), 'a antiga fica "Excluir agora", para o 31');

-- 3) A prova: as outras clínicas, linha por linha, iguais.
DO $$
DECLARE t text; n bigint;
BEGIN
  CREATE TEMP TABLE depois (tabela text, linha text);
  FOR t IN SELECT DISTINCT tabela FROM foto LOOP
    EXECUTE format('INSERT INTO depois SELECT %L, md5(z::text) FROM %I z WHERE z.cliente_id IS DISTINCT FROM ''RX-TESTE-INTERNA''', t, t);
  END LOOP;
  SELECT count(*) INTO n FROM ((SELECT * FROM foto EXCEPT ALL SELECT * FROM depois) UNION ALL (SELECT * FROM depois EXCEPT ALL SELECT * FROM foto)) d;
  IF n <> 0 THEN RAISE EXCEPTION 'ERRO: % linha(s) de outra clínica mudaram', n; END IF;
  RAISE NOTICE 'ok: nenhuma linha de outra clínica mudou (% linhas conferidas)', (SELECT count(*) FROM foto);
END $$;
SELECT pg_temp.ok((SELECT count(*) = 1 FROM pacientes WHERE cliente_id = 'CLI-T186') AND (SELECT count(*) = 1 FROM pacientes WHERE cliente_id = 'RX-TESTE'),
                  'a clínica de verdade e a RX-TESTE ficam com os pacientes');

-- 4) De novo não faz nada; depois do 31, a linha do cadastro sai pela regra de sempre.
\i sql/186_apagar_clinica_teste_antiga.sql
SELECT pg_temp.ok((SELECT status = 'Excluir agora' FROM cadastro WHERE cliente_id = 'RX-TESTE-INTERNA'), 'rodar de novo não muda nada');
UPDATE cadastro SET status = 'Dados apagados' WHERE cliente_id = 'RX-TESTE-INTERNA';
SELECT pg_temp.ok(rx_clinica_teste_remover('RX-TESTE-INTERNA') = 1 AND rx_clinica_teste_remover('CLI-T186') = 0
                  AND (SELECT count(*) = 1 FROM cadastro WHERE cliente_id = 'CLI-T186'), 'depois do 31, só a antiga sai do cadastro');

ROLLBACK;
