-- Teste do sql/100 (DEC-212): os e-mails montados pelo banco escrevem rxsync.com.br/painel/ direto, sem a troca que o
-- sql/065 fazia (a rx_email_painel_novo saiu), e nenhum fala mais do link que entrava sem senha. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere também o que o sql/100 tirou: a chave do link, o "reenviar o link do painel" e a ação de criar a senha pelo link.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/29_emails_endereco_do_painel_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- 1) as funções que montam os e-mails do painel: o endereço novo escrito direto
SELECT pg_temp.ok(pg_get_functiondef(p.oid) LIKE '%rxsync.com.br/painel/%' AND pg_get_functiondef(p.oid) NOT LIKE '%autoedicao.html%'
  AND pg_get_functiondef(p.oid) NOT LIKE '%link antigo%', p.proname || ': rxsync.com.br/painel/ escrito direto, sem o endereço de antes')
  FROM pg_proc p WHERE p.proname IN ('rx_painel', 'rx_painel_equipe_convidar', 'rx_central_cliente') ORDER BY p.proname;
SELECT pg_temp.ok((SELECT count(*) FROM pg_proc WHERE proname IN ('rx_painel', 'rx_painel_equipe_convidar', 'rx_central_cliente')) = 3, 'as três funções existem, uma versão de cada');

-- 2) a moldura não mexe mais no corpo
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'rx_email_painel_novo'), 'a rx_email_painel_novo saiu');
SELECT pg_temp.ok(h LIKE '%href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a>%' AND h LIKE '%max-width:600px%', 'workflow 29: o endereço como foi escrito, com a moldura de sempre')
  FROM (SELECT rx_painel_email('dono@clinica.test', 'A', '<p>Entre em <a href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a>.</p>') ->> 'html' AS h) x;

-- 3) o que saiu junto
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'painel_link_antigo'), 'a chave do link saiu da central_config');
SELECT pg_temp.ok(to_regclass('painel_reenvios') IS NULL AND NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'rx_painel_reenvio'), 'o "reenviar o link do painel" saiu (tabela e função)');
SELECT pg_temp.ok((rx_painel_preparar('senha_pedir_link', '{"token":"TOKENQUALQUERTOKENQUALQUER12"}', '10.0.0.1', 'teste') -> 'resposta' ->> 'mensagem') = 'Ação inválida.', 'criar a senha pelo link: ação inválida');
SELECT rx_painel_limpar();
SELECT pg_temp.ok(true, 'a limpeza do painel roda sem a painel_reenvios');

-- 4) só a sessão acha a clínica: o token que vinha no endereço não vale em nenhuma função
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, token_autoedicao, token_conexao, conexao_link_ate)
VALUES ('t100', 'clinica@100.test', 'Clínica 100', 'Ativo', 'SIM', 'TokenDoPainelDaClinica100abc', 'TokenDaConexaoDaClinica100ab', now() + interval '1 hour');
INSERT INTO painel_usuarios (cliente_id, email, senha_hash) VALUES ('t100', 'clinica@100.test', 'x');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em) SELECT rx_central_sha(repeat('ab', 32)), id, cliente_id, now() + interval '8 hours' FROM painel_usuarios WHERE cliente_id = 't100';
SELECT pg_temp.ok(rx_painel_token(repeat('ab', 32)) = 'TokenDoPainelDaClinica100abc', 'pela sessão: a chave interna da clínica');
SELECT pg_temp.ok(rx_painel_token('') IS NULL AND rx_painel_token('TokenDoPainelDaClinica100abc') IS NULL, 'sem sessão: nada, mesmo com o token certo no lugar dela');
SELECT pg_temp.ok(rx_painel_papel(repeat('ab', 32)) = 'dono' AND rx_painel_papel('TokenDoPainelDaClinica100abc') IS NULL, 'o papel vem só da sessão');
SELECT pg_temp.ok(rx_painel_cliente(repeat('ab', 32), '', '') = 't100' AND rx_painel_cliente('TokenDoPainelDaClinica100abc', '', '') IS NULL, 'o 13 acha a clínica pela sessão, nunca pelo token');
SELECT pg_temp.ok((SELECT count(*) FROM rx_conexao_achar('TokenDoPainelDaClinica100abc', '')) = 0, '/conectar: o token do painel não acha a clínica');
SELECT pg_temp.ok((SELECT via || ':' || prazo_ok FROM rx_conexao_achar('TokenDaConexaoDaClinica100ab', '')) = 'conexao:true', '/conectar: o token da conexão continua valendo, com o prazo');
SELECT pg_temp.ok((SELECT via FROM rx_conexao_achar('', repeat('ab', 32))) = 'painel', '/conectar: pela sessão do painel, via painel');
-- 5) sql/101 (par 2 da #268, DEC-213): as assinaturas antigas, com o token, não existem mais
SELECT pg_temp.ok(to_regprocedure('rx_painel_token(text, text)') IS NULL AND to_regprocedure('rx_painel_papel(text, text)') IS NULL AND to_regprocedure('rx_painel_pode(text, text, text, jsonb)') IS NULL
  AND to_regprocedure('rx_painel_cadastro_gravar(jsonb, text, text, text)') IS NULL AND to_regprocedure('rx_painel_cliente(text, text, text, text)') IS NULL AND to_regprocedure('rx_conexao_achar(text)') IS NULL, 'as 6 assinaturas antigas (com o token) saíram');
SELECT pg_temp.ok(to_regprocedure('rx_painel_token(text)') IS NOT NULL AND to_regprocedure('rx_painel_pode(text, text, jsonb)') IS NOT NULL AND to_regprocedure('rx_conexao_achar(text, text)') IS NOT NULL, 'as do sql/100 continuam');
SELECT rx_painel_acao('t100', '', 'salvar', 'link', '10.0.0.1', 'teste');
SELECT pg_temp.ok((SELECT detalhe->>'via' FROM painel_registro WHERE cliente_id = 't100' ORDER BY id DESC LIMIT 1) = 'sessao', 'o registro não grava mais a via "link"');

DO $$ BEGIN RAISE NOTICE 'sql/100: conferências ok'; END $$;
ROLLBACK;
