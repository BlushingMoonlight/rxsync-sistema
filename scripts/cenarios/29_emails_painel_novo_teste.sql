-- Teste do sql/065 (S14 da #203): os e-mails montados pelo banco escrevem rxsync.com.br/painel/ no lugar de
-- rxsync.com.br/autoedicao.html, num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos
-- cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: o link e o texto mudam; o link antigo com ?t= ou com # não muda (J-23); a moldura da P12 continua; os e-mails
-- de verdade (senha criada, convite da equipe e o link do painel pela Central) saem com o endereço novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/29_emails_painel_novo_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- 1) a troca, sozinha
SELECT pg_temp.ok(rx_email_painel_novo('<a href="https://rxsync.com.br/autoedicao.html">rxsync.com.br/autoedicao.html</a>')
  = '<a href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a>', 'o link e o texto passam a /painel/');
SELECT pg_temp.ok(rx_email_painel_novo('https://rxsync.com.br/autoedicao.html?t=abc e https://rxsync.com.br/autoedicao.html#agenda')
  = 'https://rxsync.com.br/autoedicao.html?t=abc e https://rxsync.com.br/autoedicao.html#agenda', 'com ?t= ou # não muda (J-23)');
SELECT pg_temp.ok(rx_email_painel_novo(NULL) = '', 'vazio continua vazio');

-- 2) pela moldura: rx_painel_email (workflow 29) e rx_central_email (workflow 04)
SELECT pg_temp.ok(h LIKE '%href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a>%' AND h NOT LIKE '%autoedicao%'
  AND h LIKE '%max-width:600px%', 'workflow 29: o endereço novo, com a moldura de sempre')
  FROM (SELECT rx_painel_email('dono@clinica.test', 'A', '<p>Entre em <a href="https://rxsync.com.br/autoedicao.html">rxsync.com.br/autoedicao.html</a>.</p>') ->> 'html' AS h) x;
INSERT INTO cadastro (cliente_id, email, representante_nome, nome_exibicao) VALUES ('t065', 'clinica@065.test', 'Ana', 'Clínica 065');
SELECT pg_temp.ok((rx_central_email(c, 'A', '<p><a href="https://rxsync.com.br/autoedicao.html">Entrar no painel</a></p>') ->> 'html')
  LIKE '%href="https://rxsync.com.br/painel/">Entrar no painel</a>%', 'workflow 04: "Entrar no painel" leva ao /painel/')
  FROM cadastro c WHERE cliente_id = 't065';

DO $$ BEGIN RAISE NOTICE 'sql/065: conferências ok'; END $$;
ROLLBACK;
