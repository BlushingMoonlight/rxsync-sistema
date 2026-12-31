-- Teste do sql/212 (DEC-396): o "Excluir a clínica" da Central num lead sem aceite que repete uma conta da mesma clínica.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, os telefones e os e-mails são inventados.
-- Confere: o motivo continua pedido; o lead com o mesmo telefone ou o mesmo e-mail de entrada do dono de uma conta sai na hora (desde o sql/213, a
-- mesma pessoa sozinha não casa),
-- sem e-mail à clínica, sem o "agora" ao 31 e sem o cancelar_em, com os dados pessoais apagados e a linha "Dados
-- apagados"; a resposta diz qual conta continua igual; a conta não muda; o lead sem conta igual (e o de nome sem
-- sobrenome) segue o caminho de antes, pelo 31, mas sem o e-mail (desde o sql/233, DEC-424); a conta já cancelada não conta como igual.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/66_lead_repetido_sql212_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_situacao';
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.excluir(p_cliente text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_clinicas('cliente_excluir', repeat('1', 64),
    jsonb_build_object('cliente_id', p_cliente, 'confirmacao', 'CONFIRMAR', 'motivo', 'Cadastro repetido',
      'confirmacao_nome', (SELECT rx_central_nome(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY row_number LIMIT 1)),
    '10.0.0.1', 'iPad · Safari') $$;

DELETE FROM cadastro WHERE cliente_id LIKE 'CLI-R212-%';
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, numero_whatsapp, status, modalidade, ativo, interna, data_aceite) VALUES
  ('CLI-R212-CONTA', 'Clínica Exemplo', 'Ana Exemplo', 'conta@exemplo.com.br', '41999990001', '41999990001', 'Em teste', 'teste', 'NAO', '', '2026-12-14 10:00:00'),
  ('CLI-R212-TEL', '', 'Outra Pessoa', 'lead1@exemplo.com.br', '(41) 99999-0001', '', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-R212-MAIL', '', 'Mais Alguém', 'dono@exemplo.com.br', '41988880002', '', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-R212-NOME', '', '  ana   EXEMPLO ', 'lead3@exemplo.com.br', '41977770003', '', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-R212-SO', '', 'Ana', 'lead4@exemplo.com.br', '41966660004', '', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-R212-CANC', 'Clínica Cancelada', 'Bia Exemplo', 'canc@exemplo.com.br', '41955550005', '', 'Cancelado', 'contratado', 'NAO', '', '2026-10-01 10:00:00'),
  ('CLI-R212-LCANC', '', 'Caio Teste', 'lead6@exemplo.com.br', '41955550005', '', 'Lead sem aceite', '', 'NAO', '', '');
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-R212-CONTA', 'dono@exemplo.com.br', 'dono');

-- o mesmo telefone (com máscara)
CREATE TEMP TABLE r1 AS SELECT pg_temp.excluir('CLI-R212-TEL') AS r;
SELECT pg_temp.ok((SELECT (r -> 'resposta' ->> 'ok') = 'true' AND r -> 'email_clinica' IS NULL AND r -> 'agora' IS NULL FROM r1),
  'o mesmo telefone: excluído, sem e-mail à clínica e sem o "agora" ao 31');
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'mensagem' LIKE '%o mesmo telefone%CLI-R212-CONTA%continua igual%' FROM r1), 'a resposta diz por quê e qual conta continua igual');
SELECT pg_temp.ok((SELECT status = 'Dados apagados' AND representante_nome = '' AND email = '' AND telefone = '' AND btrim(COALESCE(cancelar_em, '')) = ''
                   FROM cadastro WHERE cliente_id = 'CLI-R212-TEL'), 'o lead fica "Dados apagados", sem os dados pessoais e sem o cancelar_em');
SELECT pg_temp.ok((SELECT status = 'Em teste' AND email = 'conta@exemplo.com.br' AND telefone = '41999990001' FROM cadastro WHERE cliente_id = 'CLI-R212-CONTA'),
  'a conta não muda');
SELECT pg_temp.ok((SELECT count(*) FROM central_registro WHERE evento = 'lead_repetido_excluido' AND detalhe ->> 'conta' = 'CLI-R212-CONTA') = 1, 'o registro da Central');

-- o e-mail de entrada do dono da conta
SELECT pg_temp.ok((SELECT (r -> 'resposta' ->> 'ok') = 'true' AND r -> 'email_clinica' IS NULL FROM (SELECT pg_temp.excluir('CLI-R212-MAIL') AS r) x),
  'o mesmo e-mail de entrada do dono: sem e-mail');
-- a mesma pessoa sozinha não casa desde o sql/213 (o homônimo): o caminho de antes, com o e-mail (o 67 testa o nome junto)
SELECT pg_temp.ok((SELECT jsonb_typeof(r -> 'email_clinica') IS DISTINCT FROM 'object' FROM (SELECT pg_temp.excluir('CLI-R212-NOME') AS r) x),
  'só a mesma pessoa (sql/213): o caminho de antes, mas sem o e-mail (lead sem aceite, sql/233)');
-- só o primeiro nome igual: o caminho de antes
CREATE TEMP TABLE r4 AS SELECT pg_temp.excluir('CLI-R212-SO') AS r;
SELECT pg_temp.ok((SELECT jsonb_typeof(r -> 'email_clinica') IS DISTINCT FROM 'object' AND r -> 'agora' IS NOT NULL FROM r4)
  AND (SELECT btrim(cancelar_em) <> '' AND status = 'Lead sem aceite' FROM cadastro WHERE cliente_id = 'CLI-R212-SO'),
  'sem conta igual (só o primeiro nome): o caminho de antes, pelo 31, mas sem o e-mail (lead sem aceite, sql/233)');
-- a conta já cancelada não conta como igual
SELECT pg_temp.ok((SELECT jsonb_typeof(r -> 'email_clinica') IS DISTINCT FROM 'object' AND r -> 'agora' IS NOT NULL FROM (SELECT pg_temp.excluir('CLI-R212-LCANC') AS r) x),
  'a conta cancelada não conta: o caminho de antes (sem o e-mail, lead sem aceite, sql/233)');
ROLLBACK;
