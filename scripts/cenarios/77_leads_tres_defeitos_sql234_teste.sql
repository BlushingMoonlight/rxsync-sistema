-- Teste do sql/234 (DEC-425): a clínica ligada a dois leads aparece uma vez só nos Leads (#525), a clínica interna nunca é "a
-- conta igual" (#511) e o cadastro novo acha o lead de antes pelo telefone (#509).
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, as clínicas, os telefones e os e-mails são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/77_leads_tres_defeitos_sql234_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_situacao';
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.leads(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_leads(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;
CREATE FUNCTION pg_temp.ac(p interval) RETURNS text LANGUAGE sql AS $$ SELECT to_char(now() AT TIME ZONE 'America/Sao_Paulo' - p, 'YYYY-MM-DD HH24:MI:SS') $$;
CREATE FUNCTION pg_temp.pedir(p_nome text, p_email text, p_tel text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta_pedir(jsonb_build_object('nome', p_nome, 'email', p_email, 'whatsapp', p_tel, 'aceite', true), '10.0.0.9', 'iPad · Safari') $$;

UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
DELETE FROM uso_mensagens; DELETE FROM conta_codigos; DELETE FROM cadastro;

-- ============================================================ 1) uma clínica, uma linha nos Leads
-- Dois leads da mesma clínica: um pelo telefone, outro pelo e-mail. Mais uma clínica ligada a um lead só, e uma em teste.
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES
  ('Pessoa Um', 'Clínica Dupla', 'um234@exemplo.com.br', '48900002341', now() - interval '5 hours'),
  ('Pessoa Dois', 'Clínica Dupla', 'dois234@exemplo.com.br', '48900002342', now() - interval '4 hours'),
  ('Pessoa Tres', 'Clínica Simples', 'tres234@exemplo.com.br', '48900002343', now() - interval '4 hours'),
  ('Pessoa Quatro', 'Clínica Teste', 'quatro234@exemplo.com.br', '48900002344', now() - interval '4 hours'),
  ('Pessoa Solta', 'Clínica Solta', 'solta234@exemplo.com.br', '48900002345', now() - interval '4 hours');
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite, trial_fim) VALUES
  -- o telefone da clínica é o do lead Um e o e-mail é o do lead Dois
  ('CLI-D234', 'Clínica Dupla', 'Pessoa Um', 'dois234@exemplo.com.br', '48900002341', 'Ativo', 'contratado', 'SIM', '', pg_temp.ac('2 hours'), ''),
  ('CLI-S234', 'Clínica Simples', 'Pessoa Tres', 'tres234@exemplo.com.br', '48900002343', 'Ativo', 'contratado', 'SIM', '', pg_temp.ac('2 hours'), ''),
  ('CLI-T234', 'Clínica Teste', 'Pessoa Quatro', 'quatro234@exemplo.com.br', '48900002344', 'Em teste', 'teste', 'SIM', '', pg_temp.ac('2 hours'), '2026-12-30');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM rx_leads_funil() WHERE cliente_id = 'CLI-D234'),
  'antes de tudo: o funil tem de fato os dois leads da mesma clínica (a regra de um por clínica fica na Central)');
SELECT pg_temp.ok((SELECT r->'dados'->'contagem' = '{"sem_resposta": 1, "sem_resposta_24h": 0, "conversa": 0, "teste": 1, "contratou": 2, "encerrados": 0}'::jsonb
                     FROM pg_temp.leads('leads', '{"visao": "contratou"}') r),
  'a contagem: a clínica dupla conta uma vez (Contratou 2: a dupla e a simples; Em teste 1; Sem resposta 1)');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'leads') = 2 AND (SELECT count(DISTINCT x->>'cliente_id') FROM jsonb_array_elements(r->'dados'->'leads') x) = 2
                     FROM pg_temp.leads('leads', '{"visao": "contratou"}') r),
  'a lista do Contratou: duas linhas, uma por clínica, e a lista bate com a contagem');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'dados'->'leads') = 1 FROM pg_temp.leads('leads', '{"visao": "teste"}') r)
                  AND (SELECT jsonb_array_length(r->'dados'->'leads') = 1 FROM pg_temp.leads('leads', '{"visao": "sem_resposta"}') r),
  'as outras etapas seguem com a sua pessoa');
-- A que fica é a de atividade mais nova (o aceite da clínica é mais novo que os dois leads, então a ordem final é a do lead).
SELECT pg_temp.ok((SELECT x->>'id' = (SELECT lead FROM rx_leads_funil() WHERE cliente_id = 'CLI-D234' ORDER BY ultimo DESC, lead LIMIT 1)
                     FROM pg_temp.leads('leads', '{"visao": "contratou"}') r, jsonb_array_elements(r->'dados'->'leads') x WHERE x->>'cliente_id' = 'CLI-D234'),
  'fica a linha do lead de atividade mais nova');
-- Os dois leads continuam abrindo a ficha, com a etapa.
SELECT pg_temp.ok((SELECT bool_and(pg_temp.leads('lead', jsonb_build_object('id', f.lead))->'dados'->>'etapa' = 'contratou') FROM rx_leads_funil() f WHERE f.cliente_id = 'CLI-D234'),
  'os dois leads da clínica dupla abrem e dizem Contratou');

-- ============================================================ 2) a clínica interna nunca é a conta igual
DELETE FROM cadastro; DELETE FROM pedidos_demonstracao;
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite) VALUES
  ('CLI-000', 'Clínica Interna', 'Pessoa Interna', 'interna234@exemplo.com.br', '41900002350', 'Ativo', 'contratado', 'SIM', 'SIM', '2026-01-01 10:00:00'),
  ('CLI-L2A', '', 'Lead Dois A', 'interna234@exemplo.com.br', '41900002351', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-L2B', '', 'Lead Dois B', 'outro234@exemplo.com.br', '41900002350', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-R2', 'Clínica Real', 'Pessoa Real', 'real234@exemplo.com.br', '41900002352', 'Ativo', 'contratado', 'SIM', '', '2026-11-01 10:00:00'),
  ('CLI-L2C', '', 'Lead Dois C', 'real234@exemplo.com.br', '41900002353', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-X2', 'Clínica Marcada', 'Pessoa Marcada', 'marcada234@exemplo.com.br', '41900002354', 'Ativo', 'contratado', 'SIM', 'SIM', '2026-11-01 10:00:00'),
  ('CLI-L2D', '', 'Lead Dois D', 'marcada234@exemplo.com.br', '41900002355', 'Lead sem aceite', '', 'NAO', '', '');
SELECT pg_temp.ok((SELECT rx_cadastro_conta_igual(c) IS NULL OR (rx_cadastro_conta_igual(c)).cliente_id IS NULL FROM cadastro c WHERE c.cliente_id = 'CLI-L2A'),
  'o lead com o e-mail da clínica interna: sem conta igual');
SELECT pg_temp.ok((SELECT (rx_cadastro_conta_igual(c)).cliente_id IS NULL FROM cadastro c WHERE c.cliente_id = 'CLI-L2B'),
  'o lead com o telefone da clínica interna (CLI-000): sem conta igual');
SELECT pg_temp.ok((SELECT (rx_cadastro_conta_igual(c)).cliente_id IS NULL FROM cadastro c WHERE c.cliente_id = 'CLI-L2D'),
  'o lead com o e-mail de uma clínica marcada como interna: sem conta igual');
SELECT pg_temp.ok((SELECT (rx_cadastro_conta_igual(c)).cliente_id = 'CLI-R2' FROM cadastro c WHERE c.cliente_id = 'CLI-L2C'),
  'a clínica de verdade continua sendo a conta igual');
SELECT pg_temp.ok((SELECT rx_central_lead_repetido('CLI-L2B') IS NULL AND rx_central_lead_repetido('CLI-L2C') ->> 'conta' = 'CLI-R2'),
  'a ficha: sem lead repetido para a interna, com ele para a de verdade');

-- ============================================================ 3) o cadastro novo acha o lead de antes pelo telefone
DELETE FROM cadastro; DELETE FROM conta_codigos;
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite) VALUES
  ('CLI-A3', '', 'Pessoa Antiga', 'antigo234@exemplo.com.br', '(41) 90000-2361', 'Lead sem aceite', '', 'NAO', '', ''),     -- outro e-mail
  ('CLI-B3', '', 'Pessoa Do Chat', '', '41900002362', 'Lead sem aceite', '', 'NAO', '', ''),                                 -- sem e-mail (chat, Maria)
  ('CLI-C3', '', 'Dupla Um', 'c1234@exemplo.com.br', '41900002363', 'Lead sem aceite', '', 'NAO', '', ''),                   -- dois leads, um telefone
  ('CLI-D3', '', 'Dupla Dois', 'c2234@exemplo.com.br', '41900002363', 'Lead sem aceite', '', 'NAO', '', ''),
  ('CLI-E3', '', 'Pessoa Generica', 'g1234@exemplo.com.br', '41999999999', 'Lead sem aceite', '', 'NAO', '', ''),           -- telefone genérico
  ('CLI-F3', '', 'Pessoa Interna', 'f234@exemplo.com.br', '41900002364', 'Lead sem aceite', '', 'NAO', 'SIM', ''),
  ('CLI-G3', '', 'Pessoa Mesmo Email', 'mesmo234@exemplo.com.br', '41900002365', 'Lead sem aceite', '', 'NAO', '', '');     -- o e-mail ainda acha primeiro
CREATE TEMP TABLE r1 AS SELECT pg_temp.pedir('Pessoa Antiga', 'novo234@exemplo.com.br', '41900002361') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean FROM r1)
                  AND (SELECT count(*) FROM cadastro) = 7
                  AND (SELECT cliente_id FROM conta_codigos ORDER BY id DESC LIMIT 1) = 'CLI-A3'
                  AND (SELECT email FROM cadastro WHERE cliente_id = 'CLI-A3') = 'novo234@exemplo.com.br',
  'o lead com outro e-mail e o telefone com máscara: o pedido novo o aproveita (nenhum cadastro novo, o e-mail do pedido passa a ser o dele)');
CREATE TEMP TABLE r2 AS SELECT pg_temp.pedir('Pessoa Do Chat', 'chat234@exemplo.com.br', '+55 (41) 90000-2362') AS r;
SELECT pg_temp.ok((SELECT (cliente_id) FROM conta_codigos ORDER BY id DESC LIMIT 1) = 'CLI-B3' AND (SELECT count(*) FROM cadastro) = 7,
  'o lead sem e-mail (chat ou Maria), o telefone com +55: aproveitado');
CREATE TEMP TABLE r3 AS SELECT pg_temp.pedir('Outra Pessoa', 'dupla234@exemplo.com.br', '41900002363') AS r;
SELECT pg_temp.ok((SELECT count(*) FROM cadastro) = 8 AND (SELECT cliente_id FROM conta_codigos ORDER BY id DESC LIMIT 1) NOT IN ('CLI-C3', 'CLI-D3'),
  'dois leads com o mesmo telefone: não junta nenhum (pessoas diferentes), nasce o cadastro novo');
CREATE TEMP TABLE r4 AS SELECT pg_temp.pedir('Pessoa Generica', 'novog234@exemplo.com.br', '41999999999') AS r;
SELECT pg_temp.ok((SELECT count(*) FROM cadastro) = 9 AND (SELECT cliente_id FROM conta_codigos ORDER BY id DESC LIMIT 1) <> 'CLI-E3',
  'o telefone genérico (dígitos todos iguais) não junta');
CREATE TEMP TABLE r5 AS SELECT pg_temp.pedir('Pessoa Interna', 'novof234@exemplo.com.br', '41900002364') AS r;
SELECT pg_temp.ok((SELECT count(*) FROM cadastro) = 10 AND (SELECT cliente_id FROM conta_codigos ORDER BY id DESC LIMIT 1) <> 'CLI-F3',
  'o cadastro interno não é aproveitado');
CREATE TEMP TABLE r6 AS SELECT pg_temp.pedir('Pessoa Mesmo Email', 'mesmo234@exemplo.com.br', '41900002366') AS r;
SELECT pg_temp.ok((SELECT cliente_id FROM conta_codigos ORDER BY id DESC LIMIT 1) = 'CLI-G3' AND (SELECT count(*) FROM cadastro) = 10,
  'o mesmo e-mail continua achando o lead, como antes');
CREATE TEMP TABLE r7 AS SELECT pg_temp.pedir('Pessoa Nova', 'nova234@exemplo.com.br', '41900002367') AS r;
SELECT pg_temp.ok((SELECT count(*) FROM cadastro) = 11, 'sem lead nenhum: nasce o cadastro novo, como antes');
ROLLBACK;
