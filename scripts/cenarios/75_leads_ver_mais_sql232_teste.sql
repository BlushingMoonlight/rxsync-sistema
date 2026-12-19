-- Teste do sql/232 (DEC-422): o "Ver mais" dos Leads da Central e o lead repetido na ficha.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, as clínicas, os telefones e os e-mails são inventados.
-- Confere: com 230 leads em Sem resposta, a lista vem de 100 em 100, diz se há mais, e as três páginas juntas trazem
-- cada lead uma vez só, na ordem de antes; o "desde" inválido vale 0; a ficha do lead sem aceite que repete uma conta
-- traz o código da conta e por que casou (sem nome nem e-mail); o lead com instância na Evolution leva "fora"; a conta,
-- o lead sem conta igual e o lead que já aceitou não levam o lead_repetido.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/75_leads_ver_mais_sql232_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_leads(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
DELETE FROM uso_mensagens; DELETE FROM cadastro;

-- 1) O "Ver mais": 230 leads sem resposta (o pedido de cada um, um por hora; alguns na mesma hora, para o desempate).
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em)
  SELECT 'Pessoa ' || i, 'Clínica ' || i, 'p' || i || '@exemplo.com.br', '4890000' || lpad(i::text, 4, '0'), now() - (i / 2) * interval '1 hour'
    FROM generate_series(1, 230) i;
CREATE TEMP TABLE p AS SELECT 0 AS n, pg_temp.c('leads', '{"visao": ""}') AS r
  UNION ALL SELECT 1, pg_temp.c('leads', '{"visao": "", "desde": "100"}')
  UNION ALL SELECT 2, pg_temp.c('leads', '{"visao": "", "desde": 200}');
SELECT pg_temp.ok((SELECT (r->'dados'->'contagem'->>'sem_resposta')::int = 230 FROM p WHERE n = 0), 'a contagem mostra os 230');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'leads') = 100 AND (r->'dados'->>'mais')::boolean AND (r->'dados'->>'desde')::int = 0 FROM p WHERE n = 0),
                  'a primeira página: 100 e "mais"');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'leads') = 100 AND (r->'dados'->>'mais')::boolean AND (r->'dados'->>'desde')::int = 100 FROM p WHERE n = 1),
                  'a segunda página: mais 100 e "mais"');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'leads') = 30 AND NOT (r->'dados'->>'mais')::boolean FROM p WHERE n = 2),
                  'a terceira página: os 30 do fim, sem "mais"');
CREATE TEMP TABLE todos AS SELECT p.n, e.ord, e.l->>'id' AS id, (e.l->>'primeiro')::timestamptz AS primeiro
  FROM p, jsonb_array_elements(p.r->'dados'->'leads') WITH ORDINALITY e(l, ord);
SELECT pg_temp.ok((SELECT count(DISTINCT id) = 230 AND count(*) = 230 FROM todos), 'as três páginas trazem cada lead uma vez só');
SELECT pg_temp.ok((SELECT bool_and(ok) FROM (SELECT primeiro >= lag(primeiro) OVER (ORDER BY n, ord) OR lag(primeiro) OVER (ORDER BY n, ord) IS NULL AS ok FROM todos) t),
                  'a ordem de antes em Sem resposta: o mais antigo primeiro, também entre as páginas');
SELECT pg_temp.ok((SELECT (r->'dados'->>'desde')::int = 0 AND jsonb_array_length(r->'dados'->'leads') = 100 FROM (SELECT pg_temp.c('leads', '{"visao": "", "desde": "-5"}') AS r) t),
                  'o "desde" inválido vale 0');
SELECT pg_temp.ok((SELECT NOT (r->'dados'->>'mais')::boolean AND jsonb_array_length(r->'dados'->'leads') = 0 FROM (SELECT pg_temp.c('leads', '{"visao": "contratou"}') AS r) t),
                  'a etapa vazia: sem "mais"');

-- 2) O lead repetido na ficha.
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, numero_whatsapp, status, modalidade, ativo, interna, data_aceite, instancia_evolution) VALUES
  ('CLI-R232-CONTA', 'Clínica Exemplo', 'Ana Exemplo', 'conta@exemplo.com.br', '41999990001', '41999990001', 'Em teste', 'teste', 'NAO', '', '2026-12-14 10:00:00', ''),
  ('CLI-R232-TEL', '', 'Ana Exemplo', 'lead1@exemplo.com.br', '(41) 99999-0001', '', 'Lead sem aceite', '', 'NAO', '', '', ''),
  ('CLI-R232-FORA', '', 'Outra Pessoa', 'conta@exemplo.com.br', '41988880002', '', 'Lead sem aceite', '', 'NAO', '', '', 'inst-r232'),
  ('CLI-R232-SO', '', 'Mais Alguém', 'lead3@exemplo.com.br', '41977770003', '', 'Lead sem aceite', '', 'NAO', '', '', ''),
  ('CLI-R232-ACEITE', '', 'Caio Teste', 'conta@exemplo.com.br', '41966660004', '', 'Lead sem aceite', '', 'NAO', '', '2026-12-10 10:00:00', '');
CREATE FUNCTION pg_temp.rep(p text) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_central_tela_cliente(p)->'cliente'->'lead_repetido' $$;
SELECT pg_temp.ok((SELECT pg_temp.rep('CLI-R232-TEL') = '{"conta": "CLI-R232-CONTA", "por": "o mesmo telefone e o mesmo nome do representante", "fora": false}'::jsonb),
                  'o mesmo telefone: a ficha traz o código da conta e por que casou, sem nome nem e-mail');
SELECT pg_temp.ok((SELECT pg_temp.rep('CLI-R232-FORA') = '{"conta": "CLI-R232-CONTA", "por": "o mesmo e-mail", "fora": true}'::jsonb),
                  'o mesmo e-mail, com instância na Evolution: "fora" (segue pelo 31)');
SELECT pg_temp.ok((SELECT pg_temp.rep('CLI-R232-SO') IS NULL AND pg_temp.rep('CLI-R232-CONTA') IS NULL AND pg_temp.rep('CLI-R232-ACEITE') IS NULL),
                  'sem conta igual, a própria conta e o lead que já aceitou: sem o lead_repetido');
SELECT pg_temp.ok((SELECT rx_central_tela_cliente('CLI-R232-TEL')->'cliente' ? 'indicacao'), 'a ficha continua com a Indicação (sql/147)');
SELECT pg_temp.ok((SELECT rx_central_tela_cliente('CLI-NAO-EXISTE') = rx_central_tela_cliente_ind('CLI-NAO-EXISTE')), 'a ficha que não existe responde como antes');
ROLLBACK;
