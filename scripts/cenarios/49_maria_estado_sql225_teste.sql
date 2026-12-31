-- Teste do sql/225 (DEC-410): a Maria pergunta à RXSync o estado de uma clínica ou de um lead (o workflow 49, POST
-- /webhook/maria/estado). Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários
-- serve). Tudo roda numa transação desfeita no fim. Só clínicas, pessoas e telefones inventados.
-- Confere:
--   1) desligado (a chave maria_estado vazia, sem o SHA-256 da chave de leitura, ou ele igual ao da escrita): 503;
--   2) a chave errada: 401; a chave de escrita (a do 46 e do 48) não lê: 401; a chave de leitura não grava (o 46 e o 48
--      recusam com 401) e a leitura é só SELECT (STABLE, SECURITY DEFINER, sem EXECUTE para PUBLIC, não muda nada);
--   3) o corpo: "marca" ou outro campo, 400 com o nome; tipo ou ref errados, 400;
--   4) quem a Maria não conhece: a clínica que nunca passou pela maria_saida, a interna, a bloqueada pelo "pare" e o
--      código que não existe recebem o mesmo 404, sem dado;
--   5) a clínica certa: 200 só com a lista fixa de campos; a cobrança atrasada sai como "atrasada" e os dias, nunca o
--      valor nem o link; nada de nome, telefone, e-mail ou documento; a resposta tem menos de 1 KB;
--   6) o caso de aceite (Q-API-5): a clínica que já contratou aparece "No ar", com a cobrança "em_dia";
--   7) o lead: a etapa, o que a Maria registrou por último, se tem conta e se parou;
--   8) o limite: a mesma clínica 2 vezes em 10 segundos, 429; 60 chamadas num minuto, 429;
--   9) o registro guarda a hora, o tipo, o código e o resultado, nunca a resposta; a limpeza do 03 tira o de 90 dias.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/49_maria_estado_sql225_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
-- A data de Brasília, a mesma que a rx_maria_estado usa (com o current_date, em UTC, o teste falhava entre 21h e meia-noite).
CREATE FUNCTION pg_temp.hoje() RETURNS date LANGUAGE sql STABLE AS $$ SELECT (now() AT TIME ZONE 'America/Sao_Paulo')::date $$;
CREATE FUNCTION pg_temp.p(p_chave text, p_tipo text, p_ref text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_maria_estado_pedido(p_chave, jsonb_build_object('tipo', p_tipo, 'ref', p_ref)) $$;

-- Ponto de partida: nada vai à Maria por gatilho; a fila, o bloqueio e o registro vazios; quatro clínicas e um pedido
-- de demonstração inventados.
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave', 'maria_saida_chave_sha256', 'maria_estado_chave_sha256');
DELETE FROM maria_saida; DELETE FROM maria_bloqueados; DELETE FROM maria_lead_eventos; DELETE FROM maria_estado_registro;
DELETE FROM pedidos_demonstracao; DELETE FROM mini_teste; DELETE FROM leads_marcas;
UPDATE cadastro SET status = 'Teste antigo' WHERE btrim(COALESCE(status, '')) = 'Lead sem aceite';
-- A: contratada, no ar, com o aviso de atraso de 3 dias atrás (o 31 grava no 5º dia: 8 dias de atraso).
INSERT INTO cadastro (cliente_id, status, modalidade, plano, ativo, data_golive, inadimplencia_aviso, valor_mensal, asaas_valor, asaas_link,
                      representante_nome, telefone, email, cnpj, razao_social, nome_exibicao, data_aceite)
VALUES ('CLI-T49-A', 'Ativo', 'contratado', 'Gestao', 'SIM', to_char(pg_temp.hoje() - 40, 'YYYY-MM-DD'), to_char(pg_temp.hoje() - 3, 'YYYY-MM-DD'),
        '397,00', '397.00', 'https://exemplo.test/fatura-t49', 'Pessoa Inventada A', '48900004901', 'a49@exemplo.test', '00000000000191',
        'Clínica Inventada A Ltda', 'Clínica Inventada A', to_char(pg_temp.hoje() - 60, 'YYYY-MM-DD'));
-- B: era teste e já contratou (o caso de aceite, Q-API-5).
INSERT INTO cadastro (cliente_id, status, modalidade, plano, ativo, data_golive, trial_fim, telefone, data_aceite)
VALUES ('CLI-T49-B', 'Ativo', 'contratado', 'Essencial', 'SIM', to_char(pg_temp.hoje() - 10, 'YYYY-MM-DD'), to_char(pg_temp.hoje() + 2, 'YYYY-MM-DD'),
        '48900004902', to_char(pg_temp.hoje() - 20, 'YYYY-MM-DD'));
-- C: existe, mas nunca passou pela fila da Maria. I: a interna. X: a que pediu para parar.
INSERT INTO cadastro (cliente_id, status, modalidade, plano, telefone) VALUES ('CLI-T49-C', 'Ativo', 'contratado', 'Gestao', '48900004903');
INSERT INTO cadastro (cliente_id, status, modalidade, plano, telefone, interna) VALUES ('CLI-T49-I', 'Ativo', 'contratado', 'Gestao', '48900004904', 'SIM');
INSERT INTO cadastro (cliente_id, status, modalidade, plano, telefone) VALUES ('CLI-T49-X', 'Ativo', 'contratado', 'Gestao', '48900004905');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa Inventada L', 'Clínica L', 'l49@exemplo.test', '48900004906', now() - interval '3 hours');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa Inventada M', 'Clínica M', 'm49@exemplo.test', '48900004907', now() - interval '2 hours');
-- L foi mandado à Maria; M, não.
CREATE TEMP TABLE t_ref AS SELECT (SELECT id::text FROM pedidos_demonstracao WHERE nome = 'Pessoa Inventada L') AS l,
                                  (SELECT id::text FROM pedidos_demonstracao WHERE nome = 'Pessoa Inventada M') AS m;
INSERT INTO maria_saida (tipo, ref_externa, criado_em) VALUES
  ('cobranca.atrasada', 'CLI-T49-A', now() - interval '3 days'), ('teste.acabando', 'CLI-T49-B', now() - interval '12 days'),
  ('cliente.golive', 'CLI-T49-I', now() - interval '5 days'), ('cliente.golive', 'CLI-T49-X', now() - interval '5 days');
INSERT INTO maria_saida (tipo, ref_externa, criado_em) SELECT 'formulario.enviado', l, now() - interval '3 hours' FROM t_ref;
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', 'CLI-T49-X', 'pare');
INSERT INTO central_whatsapp (cliente_id, estado, desde, verificado_em) VALUES ('CLI-T49-A', 'open', now() - interval '30 days', now())
  ON CONFLICT (cliente_id) DO UPDATE SET estado = 'open', desde = EXCLUDED.desde;
INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas) VALUES ('CLI-T49-A', pg_temp.hoje() - 2, 5, 5)
  ON CONFLICT DO NOTHING;

-- 1) desligado
SELECT pg_temp.ok((SELECT valor FROM central_config WHERE chave = 'maria_estado') = 'SIM', 'o sql/227 ligou a consulta (SIM)');
UPDATE central_config SET valor = '' WHERE chave = 'maria_estado';
CREATE TEMP TABLE t_chave AS SELECT rx_maria_estado_chave_nova() AS leitura, rx_maria_saida_chave_nova() AS escrita;
SELECT pg_temp.ok((pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-A')->>'codigo')::int = 503, 'com a chave certa, mas desligada: 503');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'maria_estado';
UPDATE config_segredos SET valor = (SELECT valor FROM config_segredos WHERE nome = 'maria_saida_chave_sha256') WHERE nome = 'maria_estado_chave_sha256';
SELECT pg_temp.ok((pg_temp.p((SELECT escrita FROM t_chave), 'clinica', 'CLI-T49-A')->>'codigo')::int = 503, 'a chave de leitura igual à de escrita: 503 (têm de ser separadas)');
DELETE FROM config_segredos WHERE nome = 'maria_estado_chave_sha256';
SELECT pg_temp.ok((pg_temp.p(repeat('k', 64), 'clinica', 'CLI-T49-A')->>'codigo')::int = 503, 'sem o SHA-256 da chave de leitura: 503');
UPDATE t_chave SET leitura = rx_maria_estado_chave_nova();
SELECT pg_temp.ok((SELECT count(*) FROM maria_estado_registro) = 0, 'desligado não registra nada');

-- 2) as chaves
SELECT pg_temp.ok(pg_temp.p(repeat('x', 64), 'clinica', 'CLI-T49-A') = '{"codigo": 401, "corpo": {"erro": "chave"}}', 'chave errada: 401');
SELECT pg_temp.ok((pg_temp.p('', 'clinica', 'CLI-T49-A')->>'codigo')::int = 401, 'sem chave: 401');
SELECT pg_temp.ok((pg_temp.p((SELECT escrita FROM t_chave), 'clinica', 'CLI-T49-A')->>'codigo')::int = 401, 'a chave de escrita (46 e 48) não lê: 401');
SELECT pg_temp.ok((rx_maria_lead_atualizado((SELECT leitura FROM t_chave), jsonb_build_object('versao', 1, 'evento_id', gen_random_uuid(),
                    'tipo', 'lead.atualizado', 'ocorrido_em', to_char(now() - interval '1 minute', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
                    'ref_externa', (SELECT l FROM t_ref), 'dados', jsonb_build_object('estado', 'respondeu')))->>'codigo')::int = 401,
                  'a chave de leitura não grava o lead.atualizado (48): 401');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT leitura FROM t_chave), jsonb_build_object('versao', 1, 'evento_id', gen_random_uuid(),
                    'tipo', 'pessoa.saiu', 'ocorrido_em', '2026-12-05T10:00:00-03:00', 'ref_externa', 'CLI-T49-A',
                    'pessoa', jsonb_build_object('telefone_hmac', repeat('ab', 32)), 'dados', jsonb_build_object('motivo', 'pare')))->>'codigo')::int = 401,
                  'a chave de leitura não grava o pessoa.saiu (46): 401');
SELECT pg_temp.ok((SELECT count(*) FROM maria_lead_eventos) = 0 AND (SELECT count(*) FROM maria_bloqueados) = 1, 'nada foi gravado com a chave de leitura');
SELECT pg_temp.ok((SELECT p.provolatile = 's' AND p.prosecdef FROM pg_proc p WHERE p.oid = 'rx_maria_estado(text,text)'::regprocedure),
                  'a leitura é STABLE (o Postgres recusa escrita nela) e SECURITY DEFINER');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p, aclexplode(COALESCE(p.proacl, acldefault('f', p.proowner))) a
                               WHERE p.oid IN ('rx_maria_estado(text,text)'::regprocedure, 'rx_maria_estado_pedido(text,jsonb)'::regprocedure,
                                               'rx_maria_estado_chave_nova()'::regprocedure)
                                 AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'), 'PUBLIC não executa as funções novas');
CREATE TEMP TABLE t_antes AS SELECT (SELECT count(*) FROM maria_saida) AS s, (SELECT count(*) FROM maria_estado_registro) AS r,
                                    (SELECT md5(string_agg(to_jsonb(c)::text, '' ORDER BY c.cliente_id)) FROM cadastro c) AS cad;
SELECT rx_maria_estado('clinica', 'CLI-T49-A');
SELECT pg_temp.ok((SELECT s = (SELECT count(*) FROM maria_saida) AND r = (SELECT count(*) FROM maria_estado_registro)
                          AND cad = (SELECT md5(string_agg(to_jsonb(c)::text, '' ORDER BY c.cliente_id)) FROM cadastro c) FROM t_antes),
                  'a leitura sozinha não muda nada');

-- 3) o corpo
SELECT pg_temp.ok(rx_maria_estado_pedido((SELECT leitura FROM t_chave), '{"tipo": "clinica", "ref": "CLI-T49-A", "marca": "rxsync"}')
                  = '{"codigo": 400, "corpo": {"erro": "campo", "campo": "marca"}}', '"marca" no corpo: 400 (a marca vem da chave)');
SELECT pg_temp.ok(rx_maria_estado_pedido((SELECT leitura FROM t_chave), '{"tipo": "clinica", "ref": "CLI-T49-A", "sql": "select 1"}')
                  = '{"codigo": 400, "corpo": {"erro": "campo", "campo": "sql"}}', 'outro campo: 400 com o nome');
SELECT pg_temp.ok(rx_maria_estado_pedido((SELECT leitura FROM t_chave), '{"tipo": "paciente", "ref": "CLI-T49-A"}')
                  = '{"codigo": 400, "corpo": {"erro": "campo", "campo": "tipo"}}', 'tipo fora da lista: 400');
SELECT pg_temp.ok(rx_maria_estado_pedido((SELECT leitura FROM t_chave), '{"tipo": "clinica", "ref": ""}')
                  = '{"codigo": 400, "corpo": {"erro": "campo", "campo": "ref"}}', 'ref vazio: 400');
SELECT pg_temp.ok((rx_maria_estado_pedido((SELECT leitura FROM t_chave), '[1]')->>'codigo')::int = 400, 'corpo que não é objeto: 400');
SELECT pg_temp.ok((rx_maria_estado_pedido((SELECT leitura FROM t_chave), jsonb_build_object('tipo', 'clinica', 'ref', repeat('a', 2100)))->>'codigo')::int = 400,
                  'corpo maior que 2 KB: 400');

-- 4) quem a Maria não conhece: o mesmo 404
SELECT pg_temp.ok(pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-C') = '{"codigo": 404, "corpo": {"erro": "desconhecido"}}',
                  'a clínica que nunca passou pela fila da Maria: 404');
SELECT pg_temp.ok(pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-I') = '{"codigo": 404, "corpo": {"erro": "desconhecido"}}',
                  'a clínica interna: 404');
SELECT pg_temp.ok(pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-X') = '{"codigo": 404, "corpo": {"erro": "desconhecido"}}',
                  'a clínica que pediu para parar: 404');
SELECT pg_temp.ok(pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-NAO') = '{"codigo": 404, "corpo": {"erro": "desconhecido"}}',
                  'o código que não existe: o mesmo 404');
SELECT pg_temp.ok(pg_temp.p((SELECT leitura FROM t_chave), 'lead', (SELECT m FROM t_ref)) = '{"codigo": 404, "corpo": {"erro": "desconhecido"}}',
                  'o lead que nunca foi à Maria: 404');

-- 5) a clínica certa: só a lista fixa
CREATE TEMP TABLE t_a AS SELECT pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-A') AS r;
SELECT pg_temp.ok((SELECT (r->>'codigo')::int = 200 FROM t_a), 'a clínica que a Maria conhece: 200');
SELECT pg_temp.ok((SELECT array_agg(k ORDER BY k) FROM t_a, jsonb_object_keys(r->'corpo') k)
                  = ARRAY['agenda_volta_em', 'cancelamento_em', 'cancelamento_pedido', 'cobranca', 'cobranca_dias_atraso', 'consultado_em', 'etapa', 'etapa_codigo', 'no_ar_desde',
                          'plano', 'ref', 'relacao', 'teste_fim', 'tipo', 'ultima_mensagem_ha_dias', 'whatsapp_conectado', 'whatsapp_desde'],
                  'nenhum campo fora da lista fixa');
SELECT pg_temp.ok((SELECT r->'corpo'->>'etapa' = 'No ar' AND r->'corpo'->>'plano' = 'Gestão' AND (r->'corpo'->'whatsapp_conectado')::boolean
                          AND (r->'corpo'->>'ultima_mensagem_ha_dias')::int = 2 FROM t_a), 'no ar, Gestão, WhatsApp conectado, última mensagem há 2 dias');
SELECT pg_temp.ok((SELECT r->'corpo'->>'cobranca' = 'atrasada' AND (r->'corpo'->>'cobranca_dias_atraso')::int = 8 FROM t_a),
                  'a cobrança sai como "atrasada há 8 dias"');
SELECT pg_temp.ok((SELECT r::text !~ '397|fatura|exemplo\.test|Pessoa Inventada|Clínica Inventada|00000000000191|48900004901|R\$' FROM t_a),
                  'o valor e o link da cobrança, o nome, o telefone, o e-mail e o documento nunca saem');
SELECT pg_temp.ok((SELECT octet_length((r->'corpo')::text) < 1024 FROM t_a), 'a resposta tem menos de 1 KB');

-- 6) o caso de aceite (Q-API-5): a clínica que já contratou não recebe o teste.acabando
CREATE TEMP TABLE t_b AS SELECT pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-B') AS r;
SELECT pg_temp.ok((SELECT (r->>'codigo')::int = 200 AND r->'corpo'->>'etapa' = 'No ar' AND r->'corpo'->>'cobranca' = 'em_dia'
                          AND r->'corpo'->'teste_fim' = 'null'::jsonb FROM t_b),
                  'a clínica que já contratou: No ar e em dia (a Maria não manda o teste.acabando)');

-- 7) o lead
INSERT INTO maria_lead_eventos (evento_id, conteudo, ref_externa, situacao, ocorrido_em)
  SELECT gen_random_uuid(), 'x', l, 'respondeu', now() - interval '1 hour' FROM t_ref;
CREATE TEMP TABLE t_l AS SELECT pg_temp.p((SELECT leitura FROM t_chave), 'lead', (SELECT l FROM t_ref)) AS r;
SELECT pg_temp.ok((SELECT (r->>'codigo')::int = 200 FROM t_l), 'o lead que a Maria conhece: 200');
SELECT pg_temp.ok((SELECT array_agg(k ORDER BY k) FROM t_l, jsonb_object_keys(r->'corpo') k)
                  = ARRAY['agenda_volta_em', 'consultado_em', 'etapa', 'etapa_codigo', 'maria_ultimo', 'maria_ultimo_em', 'parou', 'ref', 'relacao', 'tem_conta', 'tipo'],
                  'o lead: nenhum campo fora da lista fixa');
SELECT pg_temp.ok((SELECT r->'corpo'->>'maria_ultimo' = 'respondeu' AND NOT (r->'corpo'->'tem_conta')::boolean AND NOT (r->'corpo'->'parou')::boolean
                          AND r::text !~ 'Pessoa Inventada|l49@|48900004906' FROM t_l), 'o lead: o que a Maria registrou, sem conta, não parou, sem contato');

-- 8) o limite
SELECT pg_temp.ok(pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-A') = '{"codigo": 429, "corpo": {"erro": "limite", "tente_depois_s": 10}}',
                  'a mesma clínica de novo em 10 segundos: 429');
INSERT INTO maria_estado_registro (tipo, ref_externa, resultado) SELECT 'clinica', 'CLI-T49-Z' || g, 404 FROM generate_series(1, 60) g;
SELECT pg_temp.ok((pg_temp.p((SELECT leitura FROM t_chave), 'clinica', 'CLI-T49-B')->>'codigo')::int = 429, '60 chamadas num minuto: 429');

-- 9) o registro e a limpeza
SELECT pg_temp.ok((SELECT count(*) FROM maria_estado_registro WHERE ref_externa = 'CLI-T49-A' AND resultado = 200) = 1
                  AND (SELECT count(*) FROM maria_estado_registro WHERE resultado = 404 AND ref_externa = 'CLI-T49-C') = 1,
                  'o registro guarda o tipo, o código e o resultado');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'maria_estado_registro'
                               AND column_name NOT IN ('id', 'chamado_em', 'tipo', 'ref_externa', 'resultado')), 'o registro não tem a resposta');
DELETE FROM maria_estado_registro WHERE ref_externa LIKE 'CLI-T49-Z%';
UPDATE maria_estado_registro SET chamado_em = now() - interval '91 days' WHERE ref_externa = 'CLI-T49-C';
SELECT rx_limpeza_prazos();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_estado_registro WHERE ref_externa = 'CLI-T49-C')
                  AND EXISTS (SELECT 1 FROM maria_estado_registro WHERE ref_externa = 'CLI-T49-A'), 'a limpeza do 03 tira o registro de mais de 90 dias');

ROLLBACK;
