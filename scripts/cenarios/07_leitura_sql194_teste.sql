-- Teste do sql/194 (DEC-353): a leitura do orquestrador. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados
-- (o banco-modelo dos cenários serve), rodado da raiz do repositório. Tudo roda numa transação desfeita no fim (o
-- usuário rx_leitura também); a clínica, as pessoas, os telefones e os segredos são inventados.
-- Confere, como rx_leitura: lê o cadastro e a conversa, mas não a config_segredos, a visão nem coluna de token, senha,
-- hash, totp ou o código público do aviso do Asaas; não cria no public;
-- não grava nada (nem por função); as leituras prontas respondem; a consulta livre recusa escrita, catálogo, segredo,
-- função fora da lista e dois comandos, corta em 1.000 linhas e para no tempo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/07_leitura_sql194_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
-- Tenta um comando como rx_leitura; devolve se foi recusado por permissão ou por só leitura.
CREATE FUNCTION pg_temp.recusa(p_sql text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN false;
EXCEPTION WHEN insufficient_privilege OR read_only_sql_transaction THEN RETURN true; END $$;
GRANT EXECUTE ON FUNCTION pg_temp.ok(boolean, text), pg_temp.recusa(text) TO PUBLIC;

CREATE ROLE rx_leitura NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE;
DO $$ BEGIN EXECUTE format('GRANT USAGE ON SCHEMA %s TO rx_leitura', pg_my_temp_schema()::regnamespace); END $$;
CREATE VIEW public.v194_teste AS SELECT cliente_id, token_conexao FROM cadastro;
SELECT pg_temp.ok(rx_leitura_liberar() LIKE 'rx_leitura lê %', 'a liberação roda com o usuário criado');
SELECT pg_temp.ok(NOT has_table_privilege('rx_leitura', 'public.v194_teste', 'SELECT'), 'a visão fica fora da liberação');
SELECT pg_temp.ok(NOT has_column_privilege('rx_leitura', 'central_acesso', 'totp_pendente', 'SELECT'), 'o totp pendente fica fora');
SELECT pg_temp.ok(NOT has_column_privilege('rx_leitura', 'integracoes_pagamento', 'webhook_publico', 'SELECT'), 'o código público do aviso do Asaas fica fora');
SELECT pg_temp.ok(NOT has_schema_privilege('rx_leitura', 'public', 'CREATE'), 'não cria no esquema public');
INSERT INTO config_segredos (nome, valor) VALUES ('teste_194', 'segredo-inventado') ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
INSERT INTO cadastro (cliente_id, status, plano, modalidade, nome_exibicao, email, telefone, token_conexao, trial_fim, atualizado_em)
  VALUES ('CLI-990', 'Em teste', 'Essencial', 'teste', 'Clínica Inventada', 'contato@exemplo.invalid', '48900000990', 'tok-inventado',
          to_char(current_date + 5, 'YYYY-MM-DD'), to_char(current_date, 'YYYY-MM-DD'));
INSERT INTO central_whatsapp (cliente_id, estado, desde, verificado_em) VALUES ('CLI-990', 'desconectado', now(), now());
INSERT INTO cadastro (cliente_id, status, nome_exibicao) SELECT 'CLI-T' || g, 'Lead sem aceite', 'Teste ' || g FROM generate_series(1, 1100) g;

SET LOCAL ROLE rx_leitura;
-- 1) Lê o que pode, nunca o segredo
SELECT pg_temp.ok((SELECT email FROM cadastro WHERE cliente_id = 'CLI-990') = 'contato@exemplo.invalid', 'lê o e-mail sem máscara (decisão do Jean)');
SELECT pg_temp.ok(pg_temp.recusa('SELECT valor FROM config_segredos'), 'a config_segredos fica fora');
SELECT pg_temp.ok(pg_temp.recusa('SELECT token_conexao FROM cadastro'), 'o token do cadastro fica fora');
SELECT pg_temp.ok(pg_temp.recusa('SELECT senha_hash FROM painel_usuarios'), 'o hash da senha fica fora');
SELECT pg_temp.ok(pg_temp.recusa('SELECT * FROM cadastro'), 'o SELECT * do cadastro esbarra nas colunas secretas');
-- 2) Não grava nada
SELECT pg_temp.ok(pg_temp.recusa('UPDATE cadastro SET status = ''x'' WHERE cliente_id = ''CLI-990'''), 'não grava no cadastro');
SELECT pg_temp.ok(pg_temp.recusa('DELETE FROM central_whatsapp'), 'não apaga');
SELECT pg_temp.ok(pg_temp.recusa('CREATE TABLE public.x194 (a int)'), 'não cria tabela');
SELECT pg_temp.ok(pg_temp.recusa('INSERT INTO central_whatsapp (cliente_id, estado) VALUES (''CLI-991'', ''conectado'')'), 'o INSERT direto é recusado');
SELECT pg_temp.ok(pg_temp.recusa('SELECT rx_tabela_atualizar(''cadastro'', ''cliente_id'', ''{"cliente_id": "CLI-990", "status": "x"}''::jsonb)'), 'não grava por função (a função esbarra na permissão)');
-- 3) As leituras prontas
SELECT pg_temp.ok((rx_leitura_clinica('990')->'cadastro'->>'nome_exibicao') = 'Clínica Inventada', 'a clínica pelo número');
SELECT pg_temp.ok(NOT (rx_leitura_clinica('CLI-990')->'cadastro') ? 'token_conexao', 'a clínica sem o token');
SELECT pg_temp.ok(rx_leitura_clinica('CLI-000') ? 'erro', 'a clínica que não existe');
SELECT pg_temp.ok((rx_leitura_whatsapp()->0->>'estado') = 'desconectado', 'o WhatsApp desconectado primeiro');
SELECT pg_temp.ok(rx_leitura_testes() @> '[{"cliente_id": "CLI-990"}]', 'o teste aberto');
SELECT pg_temp.ok(jsonb_typeof(rx_leitura_falhas()->'abertas') = 'array', 'as falhas');
SELECT pg_temp.ok(jsonb_typeof(rx_leitura_leads(30)) = 'array', 'os leads');
SELECT pg_temp.ok(rx_leitura_cadastros_parados() @> '[{"cliente_id": "CLI-990"}]', 'o cadastro parado');
SELECT pg_temp.ok(NOT rx_leitura_dicionario('') @> '[{"tabela": "config_segredos"}]', 'o dicionário sem a config_segredos');
SELECT pg_temp.ok(NOT rx_leitura_dicionario('cadastro') @> '[{"coluna": "token_conexao"}]', 'o dicionário sem a coluna secreta');
-- 4) A consulta livre
SELECT pg_temp.ok((rx_leitura_consultar('SELECT count(*) AS n FROM cadastro WHERE status = ''Em teste''')->'linhas'->0->>'n')::int >= 1, 'conta');
SELECT pg_temp.ok((rx_leitura_consultar('SELECT cliente_id FROM cadastro;')->>'quantas')::int = 1000, 'corta em 1.000 linhas');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT cliente_id FROM cadastro')->>'cortado' LIKE 'cortado%', 'diz que cortou');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT 1; DELETE FROM cadastro') ? 'erro', 'dois comandos');
SELECT pg_temp.ok(rx_leitura_consultar('DELETE FROM cadastro') ? 'erro', 'não começa com SELECT');
SELECT pg_temp.ok(rx_leitura_consultar('WITH x AS (DELETE FROM cadastro RETURNING 1) SELECT * FROM x') ? 'erro', 'escrita dentro do WITH');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT valor FROM config_segredos') ? 'erro', 'a config_segredos');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT prosrc FROM pg_proc') ? 'erro', 'o catálogo');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT set_config(''default_transaction_read_only'', ''off'', false)') ? 'erro', 'mudar ajuste');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT rx_tabela_atualizar(''cadastro'', ''cliente_id'', ''{}''::jsonb)') ? 'erro', 'função fora da lista');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT token_conexao FROM cadastro') ? 'erro', 'a coluna secreta');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT 1 -- x') ? 'erro', 'comentário');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT ''a') ? 'erro', 'aspas sem fechar');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT ''DELETE; pg_proc'' AS t')->'linhas'->0->>'t' IS NULL, 'texto entre aspas com ponto e vírgula recusado');
SELECT pg_temp.ok(rx_leitura_consultar('SELECT ''delete do pg_'' AS t')->'linhas'->0->>'t' = 'delete do pg_', 'palavra dentro do texto entre aspas não conta');
SET LOCAL statement_timeout = '300ms';
SELECT pg_temp.ok(rx_leitura_consultar('SELECT count(*) FROM cadastro a, cadastro b, cadastro c')->>'erro' LIKE 'a consulta passou%', 'para no tempo');
RESET statement_timeout;
RESET ROLE;
ROLLBACK;
