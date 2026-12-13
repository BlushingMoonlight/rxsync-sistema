-- Teste do sql/182 (DEC-341): o lead.atualizado que a Maria manda ao webhook /webhook/maria/lead (o workflow 48) e o que a
-- Central mostra no lead. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários
-- serve). Tudo roda numa transação desfeita no fim. Só pessoas, clínicas e telefones inventados.
-- Confere:
--   1) desligado (a chave maria_lead_atualizado vazia, ou sem o SHA-256 da chave da Maria): 503 e nada gravado;
--   2) chave errada, 401; outro tipo (o pessoa.saiu), 403; campo faltando, a mais ou fora do formato (a situação "saiu",
--      a data no futuro), 400 com o nome do campo;
--   3) o lead que a RXSync não conhece: 404, nada gravado;
--   4) o certo: 202, grava só a situação, a hora e o código (nada da conversa);
--   5) o mesmo evento de novo: 200 com duplicado; o mesmo evento_id com outro conteúdo: 409;
--   6) a Central: a lista traz a situação mais nova ("maria") e o lead aberto traz a linha do tempo com os eventos da
--      Maria e o pessoa.saiu; o lead sem nada da Maria vem com "maria" nulo; a Maria escreveu, o lead vai a "Em
--      conversa" (DEC-264, Q-LD-3), com uma marca só e sem "Você marcou"; "sem interesse" encerra como "Não quis", e
--      um evento depois não reabre;
--   7) mais de 120 num minuto: 429.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/48_maria_lead_sql182_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_leads(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;
CREATE FUNCTION pg_temp.ev(p_id text, p_ref text, p_sit text, p_quando text DEFAULT to_char(now() - interval '1 minute', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('versao', 1, 'evento_id', p_id, 'tipo', 'lead.atualizado', 'ocorrido_em', p_quando,
                            'ref_externa', p_ref, 'dados', jsonb_build_object('estado', p_sit)) $$;
CREATE FUNCTION pg_temp.m(p_chave text, p_corpo jsonb) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_maria_lead_atualizado(p_chave, p_corpo) $$;

UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave', 'maria_saida_chave_sha256');
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
DELETE FROM maria_lead_eventos; DELETE FROM maria_saiu_recebidos;
UPDATE cadastro SET status = 'Teste antigo' WHERE btrim(COALESCE(status, '')) = 'Lead sem aceite';
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_leads';
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa M', 'Clínica M', 'm@exemplo.com.br', '48900004801', now() - interval '3 hours');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa N', 'Clínica N', 'n@exemplo.com.br', '48900004802', now() - interval '2 hours');
CREATE TEMP TABLE t_ref AS SELECT (SELECT id::text FROM pedidos_demonstracao WHERE nome = 'Pessoa M') AS m, (SELECT id::text FROM pedidos_demonstracao WHERE nome = 'Pessoa N') AS n;
-- Os dois foram mandados à Maria (a maria_saida): só esses ela pode atualizar.
INSERT INTO maria_saida (tipo, ref_externa, criado_em) SELECT 'lead.novo', x, now() - interval '3 hours' FROM (SELECT m AS x FROM t_ref UNION ALL SELECT n FROM t_ref) s;

-- 1) desligado
-- Desde o sql/185 (DEC-341) a chave está ligada no banco; o teste desliga para conferir o desligado.
SELECT pg_temp.ok((SELECT valor FROM central_config WHERE chave = 'maria_lead_atualizado') = 'SIM', 'o sql/185 ligou a entrada (SIM)');
UPDATE central_config SET valor = '' WHERE chave = 'maria_lead_atualizado';
CREATE TEMP TABLE t_chave AS SELECT rx_maria_saida_chave_nova() AS k;
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu'))->>'codigo')::int = 503, 'com a chave da Maria, mas a entrada desligada: 503');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'maria_lead_atualizado';
DELETE FROM config_segredos WHERE nome = 'maria_saida_chave_sha256';
SELECT pg_temp.ok((pg_temp.m(repeat('k', 64), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu'))->>'codigo')::int = 503, 'ligada, mas sem o SHA-256 da chave: 503');
SELECT pg_temp.ok((SELECT count(*) FROM maria_lead_eventos) = 0, 'desligado não grava nada');
TRUNCATE t_chave; INSERT INTO t_chave SELECT rx_maria_saida_chave_nova();

-- 2) os erros
SELECT pg_temp.ok((pg_temp.m(repeat('x', 64), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu'))->>'codigo')::int = 401, 'chave errada: 401');
SELECT pg_temp.ok(pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu') || '{"tipo": "pessoa.saiu"}')
                  = '{"codigo": 403, "corpo": {"erro": "tipo_nao_permitido"}}', 'outro tipo: 403');
SELECT pg_temp.ok(pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu') - 'ocorrido_em')
                  = '{"codigo": 400, "corpo": {"erro": "campo", "campo": "ocorrido_em"}}', 'campo faltando: 400 com o nome');
SELECT pg_temp.ok(pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu') || '{"texto": "oi"}')
                  = '{"codigo": 400, "corpo": {"erro": "campo", "campo": "texto"}}', 'campo a mais (o texto da conversa): 400');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'saiu'))->'corpo'->>'campo') = 'dados', 'a situação "saiu" não entra aqui (é o pessoa.saiu): 400');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), jsonb_set(pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu'), '{dados,mensagem}', '"oi"'))->'corpo'->>'campo') = 'dados', 'algo a mais nos dados: 400');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev('nao-e-uuid', (SELECT m FROM t_ref), 'respondeu'))->'corpo'->>'campo') = 'evento_id', 'evento_id fora do formato: 400');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu') || '{"versao": 2}')->'corpo'->>'campo') = 'versao', 'outra versão: 400');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu', to_char(now() + interval '1 day', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')))->'corpo'->>'campo') = 'ocorrido_em', 'a data no futuro: 400');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu', '2026-13-45T10:00:00-03:00'))->'corpo'->>'campo') = 'ocorrido_em', 'a data impossível: 400');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, '  ', 'respondeu'))->'corpo'->>'campo') = 'ref_externa', 'o código vazio: 400');

-- 3) o lead desconhecido
SELECT pg_temp.ok(pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, 'CLI-NAO-EXISTE', 'respondeu')) = '{"codigo": 404, "corpo": {"erro": "lead_desconhecido"}}', 'o lead que a RXSync não conhece: 404');
SELECT pg_temp.ok((SELECT count(*) FROM maria_lead_eventos) = 0, 'os erros não gravam nada');

-- 4) e 5) o certo, o repetido e o conflito
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev('0b7e1c2a-9d1f-4c55-8c1e-000000004801', (SELECT m FROM t_ref), 'conversa_abriu', to_char(now() - interval '2 hours', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')))->>'codigo')::int = 202, 'conversa_abriu: 202');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev('0b7e1c2a-9d1f-4c55-8c1e-000000004802', ' ' || (SELECT m FROM t_ref) || ' ', 'pediu_link', to_char(now() - interval '1 hour', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')))->>'codigo')::int = 202, 'pediu_link (o código com espaço em volta): 202');
SELECT pg_temp.ok((SELECT count(*) FROM maria_lead_eventos WHERE ref_externa = (SELECT m FROM t_ref)) = 2, 'duas situações gravadas no lead M');
SELECT pg_temp.ok((SELECT array_agg(column_name::text ORDER BY column_name) FROM information_schema.columns WHERE table_name = 'maria_lead_eventos')
                  = ARRAY['conteudo', 'evento_id', 'ocorrido_em', 'recebido_em', 'ref_externa', 'situacao'], 'a tabela guarda só a situação, a hora e o código (nada da conversa)');
CREATE TEMP TABLE t_dup AS SELECT pg_temp.ev('0b7e1c2a-9d1f-4c55-8c1e-000000004801', (SELECT m FROM t_ref), 'conversa_abriu', to_char(now() - interval '2 hours', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')) AS c;
SELECT pg_temp.ok((SELECT c FROM t_dup) IS NOT NULL, 'o corpo do repetido');
SELECT pg_temp.ok(pg_temp.m((SELECT k FROM t_chave), (SELECT c FROM t_dup))
                  = '{"codigo": 200, "corpo": {"recebido": true, "evento_id": "0b7e1c2a-9d1f-4c55-8c1e-000000004801", "duplicado": true}}', 'o mesmo evento de novo: 200 com duplicado');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev('0b7e1c2a-9d1f-4c55-8c1e-000000004801', (SELECT m FROM t_ref), 'sem_interesse'))->>'codigo')::int = 409, 'o mesmo evento_id com outro conteúdo: 409');
SELECT pg_temp.ok((SELECT count(*) FROM maria_lead_eventos) = 2, 'o repetido e o conflito não gravam');

-- 6) a Central
INSERT INTO maria_saiu_recebidos (evento_id, conteudo, ref_externa, motivo, achou) VALUES (gen_random_uuid(), repeat('0', 64), (SELECT n FROM t_ref), 'pare', true);
CREATE TEMP TABLE t_lista AS SELECT pg_temp.c('leads', '{"visao": "conversa"}') AS r;
CREATE TEMP TABLE t_lista2 AS SELECT pg_temp.c('leads', '{}') AS r;
SELECT pg_temp.ok((SELECT (r->>'ok')::boolean FROM t_lista), 'a lista abre');
SELECT pg_temp.ok((SELECT x->'maria'->>'situacao' FROM t_lista, jsonb_array_elements(r->'dados'->'leads') x WHERE x->>'nome' = 'Pessoa M') = 'pediu_link', 'na lista, o lead M traz a situação mais nova (pediu_link)');
SELECT pg_temp.ok((SELECT x->>'estado' FROM jsonb_array_elements(pg_temp.c('leads', '{"visao": "conversa"}')->'dados'->'leads') x WHERE x->>'nome' = 'Pessoa M') = 'conversa', 'a Maria escreveu: o lead M foi a Em conversa (Q-LD-3)');
SELECT pg_temp.ok((SELECT count(*) FROM leads_marcas WHERE por = 'maria' AND estado = 'conversa') = 1, 'uma marca da Maria só (o segundo evento não repete)');
SELECT pg_temp.ok((SELECT x->'maria'->>'situacao' FROM t_lista2, jsonb_array_elements(r->'dados'->'leads') x WHERE x->>'nome' = 'Pessoa N') = 'saiu', 'o pessoa.saiu aparece como "saiu"');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa O', 'Clínica O', 'o@exemplo.com.br', '48900004803', now() - interval '1 hour');
SELECT pg_temp.ok((SELECT x->'maria' FROM jsonb_array_elements(pg_temp.c('leads', '{}')->'dados'->'leads') x WHERE x->>'nome' = 'Pessoa O') = 'null'::jsonb, 'o lead sem nada da Maria: "maria" nulo');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT id::text FROM pedidos_demonstracao WHERE nome = 'Pessoa O'), 'respondeu'))->>'codigo')::int = 404,
  'o lead que existe, mas nunca foi mandado à Maria: 404 (revisão)');
CREATE TEMP TABLE t_lead AS SELECT pg_temp.c('lead', jsonb_build_object('id', (SELECT x->>'id' FROM t_lista, jsonb_array_elements(r->'dados'->'leads') x WHERE x->>'nome' = 'Pessoa M'))) AS r;
SELECT pg_temp.ok((SELECT count(*) FROM t_lead, jsonb_array_elements(r->'dados'->'linha') x WHERE x->>'tipo' IN ('maria_conversa_abriu', 'maria_pediu_link')) = 2, 'a linha do tempo traz as duas situações da Maria');
SELECT pg_temp.ok((SELECT (r->'dados'->'linha'->0->>'tipo') FROM t_lead) = 'maria_pediu_link', 'a mais nova em cima');
SELECT pg_temp.ok((SELECT count(*) FROM t_lead, jsonb_array_elements(r->'dados'->'linha') x WHERE x->>'tipo' LIKE 'marca_%') = 0, 'a marca da Maria não aparece como "Você marcou"');
-- "sem interesse" encerra como "Não quis"; o lead encerrado pelo Jean não muda.
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'sem_interesse'))->>'codigo')::int = 202, 'sem_interesse: 202');
SELECT pg_temp.ok((SELECT x->>'motivo' FROM jsonb_array_elements(pg_temp.c('leads', '{"visao": "encerrados"}')->'dados'->'leads') x WHERE x->>'nome' = 'Pessoa M') = 'nao_quis', 'sem interesse: o lead M encerrado como Não quis');
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu'))->>'codigo')::int = 202
                  AND (SELECT count(*) FROM leads_marcas WHERE por = 'maria') = 2, 'depois de encerrado, um evento novo da Maria não reabre o lead');

-- Fora de ordem (revisão): um "sem interesse" mais velho que um "respondeu" já recebido entra na linha do tempo, mas não encerra.
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa P', 'Clínica P', 'p@exemplo.com.br', '48900004804', now() - interval '4 hours');
INSERT INTO maria_saida (tipo, ref_externa, criado_em) SELECT 'lead.novo', id::text, now() - interval '4 hours' FROM pedidos_demonstracao WHERE nome = 'Pessoa P';
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT id::text FROM pedidos_demonstracao WHERE nome = 'Pessoa P'), 'respondeu', to_char(now() - interval '1 hour', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')))->>'codigo')::int = 202
                  AND (pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT id::text FROM pedidos_demonstracao WHERE nome = 'Pessoa P'), 'sem_interesse', to_char(now() - interval '3 hours', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')))->>'codigo')::int = 202,
  'P: respondeu (1 h atrás) e depois chega um sem_interesse de 3 h atrás: os dois 202');
SELECT pg_temp.ok((SELECT x->>'estado' FROM jsonb_array_elements(pg_temp.c('leads', '{"visao": "conversa"}')->'dados'->'leads') x WHERE x->>'nome' = 'Pessoa P') = 'conversa'
                  AND NOT EXISTS (SELECT 1 FROM leads_marcas m WHERE m.por = 'maria' AND m.estado = 'encerrado' AND m.lead = (SELECT x->>'id' FROM jsonb_array_elements(pg_temp.c('leads', '{"visao": "conversa"}')->'dados'->'leads') x WHERE x->>'nome' = 'Pessoa P')),
  'o sem_interesse fora de ordem não encerra o P (fica Em conversa)');

-- 7) a limpeza de todo dia (o 03): os eventos de mais de 90 dias saem mesmo sem evento novo.
UPDATE maria_lead_eventos SET recebido_em = now() - interval '91 days' WHERE situacao = 'conversa_abriu';
SELECT pg_temp.ok((rx_limpeza_prazos()->>'maria_lead_eventos')::int >= 1, 'a rx_limpeza_prazos conta os eventos de mais de 90 dias');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_lead_eventos WHERE situacao = 'conversa_abriu'), 'e eles saíram');

-- 8) o limite
INSERT INTO maria_lead_eventos (evento_id, conteudo, ref_externa, situacao, ocorrido_em) SELECT gen_random_uuid(), 'x', 'CLI-X', 'respondeu', now() FROM generate_series(1, 120);
SELECT pg_temp.ok((pg_temp.m((SELECT k FROM t_chave), pg_temp.ev(gen_random_uuid()::text, (SELECT m FROM t_ref), 'respondeu'))->>'codigo')::int = 429, 'mais de 120 num minuto: 429');
ROLLBACK;
