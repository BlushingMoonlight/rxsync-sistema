-- Teste do sql/153 (a retomada do cadastro progressivo, o CP-6, DEC-303). Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os dados
-- são inventados.
-- Confere: desligada, nada sai; ligada sem a consulta à Maria (sem a URL, sem a chave ou com a consulta desligada), nada
-- sai; com a consulta, a 1ª vez 1 hora depois do começo, a quem parou no criar a conta, em "Sobre a clínica" ou em
-- "Conectar o WhatsApp", com o link certo, o "não quero receber" e o WhatsApp válido para a segunda consulta; uma vez só
-- a quem tem WhatsApp válido e a cadência a quem não tem, só em dia útil, das 9h às 21h; o teto do cadastro somando
-- antes e depois da conta, em até 5 dias do primeiro; o cadastro antigo primeiro, com o começo no dia em que a retomada
-- ligou, e fora depois de 30 dias; a interna, o no ar e o "Aceite registrado" fora; o lembrete do 25 já mandado conta
-- como feito; o envio gravado marca o lembrete do 25; o "não quero receber" vale para o e-mail, para sempre; a regra da
-- Maria como lista de permissão, uma etapa por vez; o aviso interno das falhas; o gatilho da conta sem WhatsApp à
-- Maria; e a limpeza do cadastro parado 30 dias depois do último contato, pelo e-mail ou pelo WhatsApp.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/47_retomada_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE TEMP TABLE lote AS SELECT * FROM rx_retomada_lote(30) LIMIT 0;
CREATE FUNCTION pg_temp.rodar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM lote; INSERT INTO lote SELECT * FROM rx_retomada_lote(30);
$$;
CREATE FUNCTION pg_temp.tem(p text) RETURNS boolean LANGUAGE sql AS $$ SELECT EXISTS (SELECT 1 FROM lote WHERE cliente_id = p); $$;
CREATE FUNCTION pg_temp.h(n numeric) RETURNS text LANGUAGE sql AS $$
  SELECT to_char((now() - n * interval '1 hour') AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
$$;

DELETE FROM estado_workflows WHERE workflow = '47_retomada';
UPDATE central_config SET valor = '' WHERE chave IN ('retomada_email', 'retomada_consulta_maria', 'retomada_maria_conectar');
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave');

-- Os cadastros. Do contratar novo: L1 (lead, código há 2 horas), L2 (lead, código há 30 minutos), C1 (conta em "Sobre a
-- clínica", há 3 horas, sem WhatsApp válido), W1 (conta em "Conectar o WhatsApp", há 2 horas), J1 (conta com o lembrete
-- do 25 já mandado). Do antigo: O1 (aguardando dados há 20 dias), O2 (aguardando dados há 40 dias). Fora: IN (interna),
-- AT (no ar), AR (aceite registrado).
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, modalidade, plano, data_golive, onboarding_status, data_aceite,
                      numero_whatsapp, aprovacao_conteudo, interna, representante_nome, nome_exibicao, atualizado_em, dono_whatsapp)
VALUES ('CLI-T153-L1', 'l1@clinica-t153.test', '41999996101', 'Lead sem aceite', 'NAO', '', '', '', '', '', '', '', '', 'Ana Inventada', '', to_char(now(), 'YYYY-MM-DD'), ''),
       ('CLI-T153-L2', 'l2@clinica-t153.test', '41999996102', 'Lead sem aceite', 'NAO', '', '', '', '', '', '', '', '', 'Bia Inventada', '', to_char(now(), 'YYYY-MM-DD'), ''),
       ('CLI-T153-C1', 'c1@clinica-t153.test', '123', 'Em teste', 'NAO', 'teste', '', '', '', pg_temp.h(3), '', '', '', 'Caio Inventado', '', '', ''),
       ('CLI-T153-W1', 'w1@clinica-t153.test', '41999996104', 'Em implantação', 'NAO', 'teste', '', '', 'Concluido', pg_temp.h(2), '41999996104', 'SIM', '', 'Davi Inventado', 'Clínica Nova Inventada', '', '41999996199'),
       ('CLI-T153-J1', 'j1@clinica-t153.test', '41999996105', 'Em implantação', 'NAO', 'teste', '', '', 'Concluido', pg_temp.h(2), '41999996105', 'SIM', '', 'Eva Inventada', '', '', ''),
       ('CLI-T153-O1', 'o1@clinica-t153.test', '41999996106', 'Aguardando dados', 'NAO', 'contratado', 'Essencial', '', 'Enviado', pg_temp.h(480), '', '', '', 'Fábio Inventado', '', '', ''),
       ('CLI-T153-O2', 'o2@clinica-t153.test', '41999996107', 'Aguardando dados', 'NAO', 'contratado', 'Essencial', '', 'Enviado', pg_temp.h(960), '', '', '', 'Gil Inventado', '', '', ''),
       ('CLI-T153-IN', 'in@clinica-t153.test', '41999996108', 'Em teste', 'NAO', 'teste', '', '', '', pg_temp.h(3), '', '', 'SIM', '', '', '', ''),
       ('CLI-T153-AT', 'at@clinica-t153.test', '41999996109', 'Ativo', 'SIM', 'teste', '', to_char(now(), 'YYYY-MM-DD'), 'Concluido', pg_temp.h(3), '41999996109', 'SIM', '', '', '', '', ''),
       ('CLI-T153-AR', 'ar@clinica-t153.test', '41999996110', 'Aceite registrado', 'NAO', 'contratado', 'Essencial', '', '', pg_temp.h(3), '', '', '', '', '', '', '');
INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, fim)
VALUES (rx_central_sha('l1@clinica-t153.test'), 'CLI-T153-L1', 'x', now() - interval '2 hours', now() - interval '105 minutes', ''),
       (rx_central_sha('l2@clinica-t153.test'), 'CLI-T153-L2', 'x', now() - interval '30 minutes', now() + interval '1 minute', '');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
SELECT x, 'termos', '2026-12-v12', 'cadastro_conta', '9.9.8.1', 'teste', now() FROM unnest(ARRAY['CLI-T153-C1', 'CLI-T153-W1', 'CLI-T153-J1', 'CLI-T153-IN', 'CLI-T153-AT', 'CLI-T153-AR']) x;
SELECT rx_teste_jornada_marcar('CLI-T153-J1', 'conectar', to_char(now(), 'YYYY-MM-DD'));

-- Onde parou e quando começou.
SELECT pg_temp.ok(rx_retomada_etapa('CLI-T153-L1') = 'conta' AND rx_retomada_etapa('CLI-T153-C1') = 'clinica' AND rx_retomada_etapa('CLI-T153-W1') = 'whatsapp'
  AND rx_retomada_etapa('CLI-T153-O1') = 'clinica' AND rx_retomada_etapa('CLI-T153-AT') = '' AND rx_retomada_etapa('CLI-T153-AR') = '' AND rx_retomada_etapa('CLI-T153-IN') = '',
  'a etapa: o criar a conta, "Sobre a clínica", "Conectar o WhatsApp"; nada no ar, no "Aceite registrado" e na interna');
SELECT pg_temp.ok(abs(extract(epoch FROM rx_retomada_inicio('CLI-T153-L1') - (now() - interval '2 hours'))) < 2, 'o começo do lead é o último código pedido');
SELECT pg_temp.ok(rx_retomada_quando('2026-12-11 15:00-03'::timestamptz, 2) = '2026-12-14 09:00-03'::timestamptz
  AND rx_retomada_quando('2026-12-11 15:00-03'::timestamptz, 3) = '2026-12-14 09:00-03'::timestamptz
  AND rx_retomada_quando('2026-12-08 15:00-03'::timestamptz, 3) = '2026-12-11 09:00-03'::timestamptz,
  'a cadência: a 2ª às 9h do dia útil seguinte (sexta leva à segunda), a 3ª às 9h do 4º dia corrido (sábado leva à segunda)');
SELECT pg_temp.ok(rx_retomada_janela('2026-12-08 09:00-03') AND rx_retomada_janela('2026-12-08 20:59-03')
  AND NOT rx_retomada_janela('2026-12-08 21:00-03') AND NOT rx_retomada_janela('2026-12-08 08:59-03')
  AND NOT rx_retomada_janela('2026-12-12 10:00-03') AND NOT rx_retomada_janela('2026-12-25 10:00-03'),
  'a janela da 2ª e da 3ª vez: dia útil, das 9h às 21h (nem depois das 21h, nem no sábado, nem no feriado)');

-- 1) Desligada: nada.
SELECT pg_temp.rodar();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM lote) AND NOT EXISTS (SELECT 1 FROM retomada_envios WHERE cliente_id LIKE 'CLI-T153-%'), 'desligada: nenhum e-mail e nada reservado');

-- 2) Ligada, sem a consulta à Maria: nada sai (sem a URL e a chave; com elas e a consulta desligada; com a chave curta).
--    O dia em que ligou: há 2 horas (o cadastro antigo conta dali).
UPDATE central_config SET valor = 'SIM' WHERE chave = 'retomada_email';
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('47_retomada', 'ligada', jsonb_build_object('em', now() - interval '2 hours'));
SELECT pg_temp.rodar();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM lote) AND NOT EXISTS (SELECT 1 FROM retomada_envios WHERE cliente_id LIKE 'CLI-T153-%'),
  'ligada sem a URL e a chave da Maria: nenhum e-mail (a decisão é não mandar, nunca mandar)');
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test/'), ('maria_eventos_chave', repeat('k', 40))
ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
SELECT pg_temp.rodar();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM lote) AND NOT EXISTS (SELECT 1 FROM retomada_envios WHERE cliente_id LIKE 'CLI-T153-%'),
  'a URL e a chave da Maria com a consulta desligada: nenhum e-mail');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'retomada_consulta_maria';
UPDATE config_segredos SET valor = 'curta' WHERE nome = 'maria_eventos_chave';
SELECT pg_temp.rodar();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM lote), 'a consulta ligada com a chave da Maria inválida: nenhum e-mail');
UPDATE config_segredos SET valor = repeat('k', 40) WHERE nome = 'maria_eventos_chave';
SELECT pg_temp.rodar();
SELECT pg_temp.ok(pg_temp.tem('CLI-T153-L1') AND pg_temp.tem('CLI-T153-C1') AND pg_temp.tem('CLI-T153-W1') AND pg_temp.tem('CLI-T153-O1'),
  'ligada: o lead, a conta em "Sobre a clínica", a conta sem conectar e o cadastro antigo recebem a 1ª vez');
SELECT pg_temp.ok(NOT pg_temp.tem('CLI-T153-L2') AND NOT pg_temp.tem('CLI-T153-O2') AND NOT pg_temp.tem('CLI-T153-IN') AND NOT pg_temp.tem('CLI-T153-AT') AND NOT pg_temp.tem('CLI-T153-AR'),
  'fora: antes de 1 hora, o cadastro antigo de mais de 30 dias, a interna, o no ar e o "Aceite registrado"');
SELECT pg_temp.ok((SELECT cliente_id FROM lote ORDER BY id LIMIT 1) = 'CLI-T153-O1', 'o cadastro antigo vem primeiro (DEC-281)');
SELECT pg_temp.ok((SELECT resultado FROM retomada_envios WHERE cliente_id = 'CLI-T153-J1') = 'jornada_25' AND NOT pg_temp.tem('CLI-T153-J1'),
  'o lembrete de conectar do 25 já mandado: a vez conta como feita, sem outro e-mail');
SELECT pg_temp.ok((SELECT bool_and(decisao = 'consultar' AND consulta_url = 'https://maria.exemplo.test/webhook/api/v1/leads' AND length(consulta_chave) = 40) FROM lote),
  'com a consulta ligada: cada e-mail pede antes a consulta /leads da Maria, com a chave');
SELECT pg_temp.ok((SELECT consulta_telefone FROM lote WHERE cliente_id = 'CLI-T153-L1') = '5541999996101' AND (SELECT consulta_telefone FROM lote WHERE cliente_id = 'CLI-T153-C1') = ''
  AND (SELECT bool_and(consulta_telefone !~ '@') FROM lote), 'a segunda consulta vai pelo WhatsApp válido (nunca pelo e-mail); sem WhatsApp válido, não há segunda consulta');
SELECT pg_temp.ok((SELECT html LIKE '%https://rxsync.com.br/contratar.html%' AND assunto = 'Sua conta na RXSync ficou pela metade' FROM lote WHERE cliente_id = 'CLI-T153-L1')
  AND (SELECT html LIKE '%/painel/#codigo%' AND html LIKE '%Sobre a clínica%' FROM lote WHERE cliente_id = 'CLI-T153-C1')
  AND (SELECT html LIKE '%Conectar o WhatsApp%' AND html LIKE '%Clínica Nova Inventada%' FROM lote WHERE cliente_id = 'CLI-T153-W1'),
  'o link volta ao ponto onde parou: o criar a conta, ou o painel com o passo que falta');
SELECT pg_temp.ok((SELECT bool_and(html ~ 'parar-de-receber\.html#[0-9a-f]{64}' AND parar ~ '/webhook/retomada/parar\?t=[0-9a-f]{64}$' AND html LIKE '%max-width:600px%' AND html NOT LIKE '%garant%') FROM lote),
  'todo e-mail tem o "não quero receber" (no rodapé e no List-Unsubscribe), na moldura da P12, sem promessa');
SELECT pg_temp.ok((SELECT count(*) FROM retomada_links WHERE cliente_id LIKE 'CLI-T153-%') = 4 AND NOT EXISTS (SELECT 1 FROM retomada_links WHERE token_hash ~ '@'),
  'um link por e-mail, só com os resumos');

-- 3) O resultado: enviado marca o lembrete do 25; a próxima rodada não manda de novo.
SELECT rx_retomada_gravar(id, 're_' || id) FROM lote WHERE cliente_id <> 'CLI-T153-W1';
SELECT pg_temp.ok(rx_retomada_gravar((SELECT id FROM lote WHERE cliente_id = 'CLI-T153-W1'), '') = false, 'sem o id do Resend: não conta como enviado');
SELECT pg_temp.ok((SELECT resultado FROM retomada_envios WHERE cliente_id = 'CLI-T153-W1') = 'falhou', 'sem o id do Resend: falhou');
SELECT pg_temp.ok((SELECT resultado FROM retomada_envios WHERE cliente_id = 'CLI-T153-C1') = 'enviado'
  AND EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '25_jornada' AND chave = 'CLI-T153-C1' AND valor ? 'conectar'), 'enviado, com o id; o 25 não manda o lembrete de conectar depois');
SELECT pg_temp.rodar();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM lote), 'a próxima rodada: nada (WhatsApp válido = uma vez; a 2ª vez sem WhatsApp só no dia útil seguinte)');
-- Sem WhatsApp válido, a 2ª vez: o começo de C1 vai para 3 dias atrás (e a 1ª, para 2 dias atrás).
UPDATE cadastro SET data_aceite = pg_temp.h(30) WHERE cliente_id = 'CLI-T153-C1';
UPDATE retomada_envios SET criado_em = now() - interval '29 hours' WHERE cliente_id = 'CLI-T153-C1';
UPDATE estado_workflows SET valor = jsonb_build_object('em', now() - interval '40 hours') WHERE workflow = '47_retomada' AND chave = 'ligada';
SELECT pg_temp.rodar();
-- A 2ª vez só sai na janela (dia útil, das 9h às 21h): o resultado depende da hora em que o teste roda.
SELECT pg_temp.ok(CASE WHEN rx_retomada_janela(now())
    THEN pg_temp.tem('CLI-T153-C1') AND (SELECT n FROM retomada_envios WHERE id = (SELECT id FROM lote WHERE cliente_id = 'CLI-T153-C1')) = 2
    ELSE NOT pg_temp.tem('CLI-T153-C1') AND NOT EXISTS (SELECT 1 FROM retomada_envios WHERE cliente_id = 'CLI-T153-C1' AND n = 2) END
  AND NOT pg_temp.tem('CLI-T153-L1') AND NOT pg_temp.tem('CLI-T153-O1'),
  'sem WhatsApp válido: a 2ª vez no dia útil seguinte, só das 9h às 21h; com WhatsApp válido, não');
SELECT rx_retomada_gravar(id, 're_' || id) FROM lote;

-- 3a) O teto é do cadastro, somando antes e depois da conta, em até 5 dias do primeiro e-mail.
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, modalidade, data_aceite, representante_nome) VALUES
  ('CLI-T153-X1', 'x1@clinica-t153.test', '41999996131', 'Em teste', 'NAO', 'teste', pg_temp.h(3), 'Xavier Inventado'),
  ('CLI-T153-Y1', 'y1@clinica-t153.test', '9', 'Em teste', 'NAO', 'teste', pg_temp.h(3), 'Yara Inventada'),
  ('CLI-T153-Z1', 'z1@clinica-t153.test', '9', 'Em teste', 'NAO', 'teste', pg_temp.h(3), 'Zeca Inventado');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
SELECT x, 'termos', '2026-12-v12', 'cadastro_conta', '9.9.8.2', 'teste', now() FROM unnest(ARRAY['CLI-T153-X1', 'CLI-T153-Y1', 'CLI-T153-Z1']) x;
INSERT INTO retomada_envios (cliente_id, fase, n, etapa, resultado, resend_id, criado_em, fim_em) VALUES
  ('CLI-T153-X1', 'lead', 1, 'conta', 'enviado', 're_x', now() - interval '20 hours', now() - interval '20 hours'),
  ('CLI-T153-Y1', 'lead', 1, 'conta', 'enviado', 're_y1', now() - interval '3 days', now() - interval '3 days'),
  ('CLI-T153-Y1', 'lead', 2, 'conta', 'enviado', 're_y2', now() - interval '2 days', now() - interval '2 days'),
  ('CLI-T153-Y1', 'lead', 3, 'conta', 'enviado', 're_y3', now() - interval '1 day', now() - interval '1 day'),
  ('CLI-T153-Z1', 'lead', 1, 'conta', 'enviado', 're_z', now() - interval '6 days', now() - interval '6 days');
SELECT pg_temp.rodar();
SELECT pg_temp.ok(rx_retomada_etapa('CLI-T153-X1') = 'clinica' AND NOT pg_temp.tem('CLI-T153-X1'),
  'com WhatsApp válido: um e-mail no cadastro todo (o do lead conta; a conta não recebe outro)');
SELECT pg_temp.ok(NOT pg_temp.tem('CLI-T153-Y1'), 'sem WhatsApp válido: até 3 no cadastro todo (os 3 do lead contam)');
SELECT pg_temp.ok(NOT pg_temp.tem('CLI-T153-Z1'), 'nada depois de 5 dias do primeiro e-mail do cadastro');

-- 4) O "não quero receber": vale para o e-mail, para sempre, e a resposta é sempre a mesma.
SELECT pg_temp.ok((rx_retomada_parar(repeat('0', 64))->>'ok')::boolean AND (rx_retomada_parar('nada')->>'ok')::boolean AND NOT EXISTS (SELECT 1 FROM retomada_parar WHERE cliente_id LIKE 'CLI-T153-%'),
  'o token errado recebe a mesma resposta e não grava nada');
CREATE TEMP TABLE tok AS SELECT substring(html FROM 'parar-de-receber\.html#([0-9a-f]{64})') AS t FROM rx_retomada_email('CLI-T153-L2', 'conta', repeat('a', 64)) x(j), LATERAL (SELECT j->>'html' AS html) y;
INSERT INTO retomada_links (token_hash, cliente_id, email_hash) VALUES (rx_central_sha(repeat('b', 64)), 'CLI-T153-L2', rx_central_sha('l2@clinica-t153.test'));
SELECT pg_temp.ok((SELECT t FROM tok) = repeat('a', 64), 'o token vai no link depois do "#"');
SELECT rx_retomada_parar(upper(repeat('b', 64)));
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM retomada_parar WHERE email_hash = rx_central_sha('l2@clinica-t153.test') AND origem = 'email'), 'o "não quero receber" grava o resumo do e-mail');
UPDATE conta_codigos SET criado_em = now() - interval '3 hours' WHERE cliente_id = 'CLI-T153-L2';
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, atualizado_em) VALUES ('CLI-T153-L3', 'L2@clinica-t153.test', '41999996111', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD'));
INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, fim) VALUES (rx_central_sha('l2@clinica-t153.test'), 'CLI-T153-L3', 'x', now() - interval '3 hours', now(), '');
SELECT pg_temp.rodar();
SELECT pg_temp.ok(NOT pg_temp.tem('CLI-T153-L2') AND NOT pg_temp.tem('CLI-T153-L3'), 'quem parou não recebe mais, nem num cadastro novo com o mesmo e-mail');

-- 5) A consulta à Maria: a lista de permissão.
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, atualizado_em) VALUES
  ('CLI-T153-M1', 'm1@clinica-t153.test', '41999996121', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-M2', 'm2@clinica-t153.test', '41999996122', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-M3', 'm3@clinica-t153.test', '41999996123', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-M4', 'm4@clinica-t153.test', '41999996124', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-M5', 'm5@clinica-t153.test', '41999996125', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-M6', 'm6@clinica-t153.test', '41999996126', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-M7', 'm7@clinica-t153.test', '41999996127', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD'));
INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, fim)
SELECT rx_central_sha(lower(c.email)), c.cliente_id, 'x', now() - interval '2 hours', now(), '' FROM cadastro c WHERE c.cliente_id LIKE 'CLI-T153-M%';
SELECT pg_temp.rodar();
SELECT pg_temp.ok((SELECT count(*) FROM lote WHERE cliente_id LIKE 'CLI-T153-M%') = 7, 'a consulta ligada: os 7 cadastros novos pedem a consulta');
CREATE FUNCTION pg_temp.d(p_cli text, p jsonb) RETURNS text LANGUAGE sql AS $$ SELECT rx_retomada_decidir((SELECT id FROM lote WHERE cliente_id = p_cli), p); $$;
SELECT pg_temp.ok(pg_temp.d('CLI-T153-M1', '{"statusCode": 200, "body": {"achou": false}}') = 'mandar', 'a Maria não conhece a pessoa: manda');
SELECT pg_temp.ok(pg_temp.d('CLI-T153-M2', '{"statusCode": 200, "body": {"achou": true, "etapa": "respondeu", "parou": false, "ultimo_contato_em": "2026-01-01T10:00:00-03:00"}}') = 'em_conversa',
  'a pessoa respondeu à Maria: não manda');
SELECT pg_temp.ok(pg_temp.d('CLI-T153-M3', jsonb_build_object('statusCode', 200, 'body', jsonb_build_object('achou', true, 'etapa', 'contatado', 'parou', false,
  'ultimo_contato_em', to_char(now() - interval '10 hours', 'YYYY-MM-DD"T"HH24:MI:SSOF')))) = 'em_conversa', 'o último contato da Maria há menos de 72 horas: não manda');
SELECT pg_temp.ok(pg_temp.d('CLI-T153-M4', jsonb_build_object('statusCode', 200, 'body', jsonb_build_object('achou', true, 'etapa', 'sem_resposta', 'parou', false,
  'ultimo_contato_em', to_char(now() - interval '5 days', 'YYYY-MM-DD"T"HH24:MI:SSOF')))) = 'mandar', 'sem resposta e o último contato há 5 dias: manda');
SELECT pg_temp.ok((SELECT maria_contato_em FROM retomada_envios WHERE cliente_id = 'CLI-T153-M4') < now() - interval '4 days', 'o último contato da Maria fica gravado (a limpeza conta dele)');
SELECT pg_temp.ok(pg_temp.d('CLI-T153-M5', '{"statusCode": 200, "body": {"achou": true, "etapa": "saiu", "parou": true}}') = 'parou', 'parou com a Maria: não manda');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM retomada_parar WHERE email_hash = rx_central_sha('m5@clinica-t153.test') AND origem = 'maria'), 'parou com a Maria: nunca mais');
SELECT pg_temp.ok(pg_temp.d('CLI-T153-M6', '{"error": {"message": "timeout"}}') = 'consulta_falhou'
  AND pg_temp.d('CLI-T153-M7', '{"statusCode": 401, "body": {"erro": "chave"}}') = 'consulta_falhou', 'a consulta que falha (sem resposta ou 401): não manda');
SELECT pg_temp.ok((SELECT string_agg(cliente_id || '=' || resultado, ',' ORDER BY cliente_id) FROM retomada_envios WHERE cliente_id LIKE 'CLI-T153-M%')
  = 'CLI-T153-M1=reservado,CLI-T153-M2=em_conversa,CLI-T153-M3=em_conversa,CLI-T153-M4=reservado,CLI-T153-M5=parou,CLI-T153-M6=consulta_falhou,CLI-T153-M7=consulta_falhou',
  'o que não manda fica gravado como resultado da vez; o que manda espera o envio');

-- 6) A lista de permissão, uma etapa por vez (marialuisa sql/052): só a_contatar, contatado e sem_resposta, com o último
--    contato há mais de 72 horas (a a_contatar também sem contato); qualquer outra etapa, e a desconhecida, não manda.
CREATE FUNCTION pg_temp.e(p_etapa text, p_horas numeric) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_id bigint;
BEGIN
  INSERT INTO retomada_envios (cliente_id, fase, n, etapa) VALUES ('CLI-T153-E-' || md5(random()::text), 'lead', 1, 'conta') RETURNING id INTO v_id;
  RETURN rx_retomada_decidir(v_id, jsonb_build_object('statusCode', 200, 'body', jsonb_build_object('achou', true, 'etapa', p_etapa, 'parou', false,
    'ultimo_contato_em', CASE WHEN p_horas IS NULL THEN NULL ELSE to_char(now() - p_horas * interval '1 hour', 'YYYY-MM-DD"T"HH24:MI:SSOF') END)));
END $$;
SELECT pg_temp.ok(pg_temp.e('a_contatar', NULL) = 'mandar', 'a_contatar, sem contato nenhum: manda');
SELECT pg_temp.ok(pg_temp.e('a_contatar', 100) = 'mandar', 'a_contatar, o último contato há mais de 72 horas: manda');
SELECT pg_temp.ok(pg_temp.e('a_contatar', 10) = 'em_conversa', 'a_contatar, o último contato há menos de 72 horas: não manda');
SELECT pg_temp.ok(pg_temp.e('contatado', 100) = 'mandar', 'contatado, há mais de 72 horas: manda');
SELECT pg_temp.ok(pg_temp.e('contatado', 71) = 'em_conversa', 'contatado, há menos de 72 horas: não manda');
SELECT pg_temp.ok(pg_temp.e('contatado', NULL) = 'em_conversa', 'contatado, sem a hora do último contato: não manda');
SELECT pg_temp.ok(pg_temp.e('sem_resposta', 100) = 'mandar', 'sem_resposta, há mais de 72 horas: manda');
SELECT pg_temp.ok(pg_temp.e('sem_resposta', 30) = 'em_conversa', 'sem_resposta, há menos de 72 horas: não manda');
SELECT pg_temp.ok(pg_temp.e('interessado', 500) = 'em_conversa', 'interessado: não manda, mesmo com o contato antigo');
SELECT pg_temp.ok(pg_temp.e('lead', 500) = 'em_conversa', 'lead: não manda');
SELECT pg_temp.ok(pg_temp.e('agora_nao', 500) = 'em_conversa', 'agora_nao: não manda');
SELECT pg_temp.ok(pg_temp.e('sem_interesse', 500) = 'em_conversa', 'sem_interesse: não manda');
SELECT pg_temp.ok(pg_temp.e('respondeu', 500) = 'em_conversa' AND pg_temp.e('proposta_recebida', 500) = 'em_conversa'
  AND pg_temp.e('quer_fechar', 500) = 'em_conversa' AND pg_temp.e('precisa_do_jean', 500) = 'em_conversa', 'as etapas de conversa: não mandam');
SELECT pg_temp.ok(pg_temp.e('etapa_nova_qualquer', 500) = 'em_conversa' AND pg_temp.e('', 500) = 'em_conversa', 'a etapa desconhecida ou vazia: não manda');
SELECT pg_temp.ok(rx_retomada_decidir((SELECT id FROM retomada_envios WHERE cliente_id LIKE 'CLI-T153-E-%' AND resultado = 'reservado' LIMIT 1),
    '{"statusCode": 200, "body": {"achou": true, "etapa": "contatado", "ultimo_contato_em": "ontem"}}') = 'consulta_falhou',
  'a hora do último contato ilegível: não manda');
DELETE FROM retomada_envios WHERE cliente_id LIKE 'CLI-T153-E-%';

-- 6a) O aviso interno: 3 falhas (a consulta ou o Resend) numa hora, no máximo um a cada 3 horas, sem dado pessoal.
DELETE FROM estado_workflows WHERE workflow = '47_retomada' AND chave = 'alerta';
UPDATE retomada_envios SET fim_em = now() - interval '2 hours' WHERE resultado IN ('consulta_falhou', 'falhou');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_retomada_alerta()), 'menos de 3 falhas na última hora: nenhum aviso');
UPDATE retomada_envios SET fim_em = now() WHERE cliente_id IN ('CLI-T153-M6', 'CLI-T153-M7', 'CLI-T153-W1');
CREATE TEMP TABLE alerta AS SELECT * FROM rx_retomada_alerta();
SELECT pg_temp.ok((SELECT count(*) FROM alerta) = 1 AND (SELECT texto LIKE '%3 vezes na última hora: 2 consultas à Maria e 1 envio pelo Resend%' AND texto !~ '@|CLI-' FROM alerta),
  '3 falhas na última hora: um aviso, sem dado pessoal');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_retomada_alerta()), 'o aviso não se repete antes de 3 horas');

-- 7) O gatilho da conta sem WhatsApp à Maria: desligado, nada; ligado, um onboarding.parado (conectar_whatsapp), uma vez.
DELETE FROM maria_saida WHERE ref_externa LIKE 'CLI-T153-%';
UPDATE central_config SET valor = 'onboarding.parado' WHERE chave = 'maria_eventos';
SELECT pg_temp.ok(rx_retomada_maria_conectar() = 0, 'o gatilho desligado: nada');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'retomada_maria_conectar';
SELECT rx_retomada_maria_conectar();
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-T153-W1' AND tipo = 'onboarding.parado' AND ocorrencia = 'conectar'
    AND corpo#>>'{dados,etapa}' = 'conectar_whatsapp' AND corpo#>>'{pessoa,telefone}' = '5541999996199') = 1,
  'a conta criada sem conectar há mais de 1 hora: o onboarding.parado (conectar_whatsapp), ao WhatsApp do responsável');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_saida WHERE ref_externa IN ('CLI-T153-J1', 'CLI-T153-O1', 'CLI-T153-AT') AND tipo = 'onboarding.parado'),
  'sem outro número além do da clínica (que vira o da assistente), do cadastro antigo ou no ar: nada');
SELECT rx_retomada_maria_conectar();
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-T153-W1' AND tipo = 'onboarding.parado') = 1, 'uma vez por conta');

-- 8) A limpeza: o lead parado perde os dados pessoais 30 dias depois do último contato, pelo e-mail ou pelo WhatsApp.
UPDATE retomada_envios SET fim_em = now() - interval '31 days', criado_em = now() - interval '31 days' WHERE cliente_id = 'CLI-T153-L1';
UPDATE conta_codigos SET criado_em = now() - interval '32 days' WHERE cliente_id = 'CLI-T153-L1';
INSERT INTO maria_saida (tipo, ref_externa, ocorrencia, criado_em) VALUES ('lead.novo', 'CLI-T153-L1', 'teste', now() - interval '10 days');
DELETE FROM estado_workflows WHERE workflow = '47_retomada' AND chave = 'limpeza';
SELECT pg_temp.ok(rx_retomada_limpar() = 0 AND (SELECT email FROM cadastro WHERE cliente_id = 'CLI-T153-L1') <> '',
  'o último aviso à Maria (o WhatsApp) há 10 dias: o cadastro fica');
UPDATE maria_saida SET criado_em = now() - interval '31 days' WHERE ref_externa = 'CLI-T153-L1';
UPDATE retomada_envios SET maria_contato_em = now() - interval '5 days' WHERE cliente_id = 'CLI-T153-L1';
DELETE FROM estado_workflows WHERE workflow = '47_retomada' AND chave = 'limpeza';
SELECT pg_temp.ok(rx_retomada_limpar() = 0, 'o último contato da Maria que a consulta contou há 5 dias: o cadastro fica');
UPDATE retomada_envios SET maria_contato_em = now() - interval '40 days' WHERE cliente_id = 'CLI-T153-L1';
DELETE FROM estado_workflows WHERE workflow = '47_retomada' AND chave = 'limpeza';
SELECT pg_temp.ok(rx_retomada_limpar() = 1, 'a limpeza apaga um cadastro parado');
SELECT pg_temp.ok((SELECT status = 'Dados apagados' AND email = '' AND telefone = '' AND representante_nome = '' FROM cadastro WHERE cliente_id = 'CLI-T153-L1'),
  'o cadastro parado antes da conta: os dados pessoais saem 30 dias depois do último contato, pelo e-mail ou pelo WhatsApp');
SELECT pg_temp.ok(rx_retomada_limpar() = 0, 'a limpeza roda uma vez por dia');

-- 9) O "pare" dito à Maria (o pessoa.saiu do 46 grava a maria_bloqueados): o resumo do e-mail entra no "parar" da
--    retomada, e um cadastro novo com o mesmo e-mail e outro telefone não recebe nada.
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, atualizado_em) VALUES
  ('CLI-T153-P1', 'P1@clinica-t153.test', '41999996201', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-P4', 'p4@clinica-t153.test', '41999996204', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD'));
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', 'CLI-T153-P1', 'pare');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM retomada_parar WHERE email_hash = rx_central_sha('p1@clinica-t153.test') AND origem = 'maria' AND cliente_id = 'CLI-T153-P1'),
  'a pessoa saiu da Maria (pelo código): o resumo do e-mail do cadastro entra no "parar" da retomada');
SELECT pg_temp.ok(rx_maria_telefone_sha('41999996204') IS NOT NULL, 'o código do telefone existe no banco de teste');
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('telefone', rx_maria_telefone_sha('41999996204'), 'pare');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM retomada_parar WHERE email_hash = rx_central_sha('p4@clinica-t153.test') AND origem = 'maria'),
  'a pessoa saiu da Maria (pelo telefone): o resumo do e-mail do cadastro com aquele WhatsApp entra no "parar"');
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, atualizado_em) VALUES
  ('CLI-T153-P2', 'p1@CLINICA-t153.test', '41999996202', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-P5', 'p4@clinica-t153.test', '41999996205', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD')),
  ('CLI-T153-P3', 'p3@clinica-t153.test', '41999996203', 'Lead sem aceite', 'NAO', to_char(now(), 'YYYY-MM-DD'));
INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, fim) VALUES
  (rx_central_sha('p1@clinica-t153.test'), 'CLI-T153-P2', 'x', now() - interval '3 hours', now(), ''),
  (rx_central_sha('p4@clinica-t153.test'), 'CLI-T153-P5', 'x', now() - interval '3 hours', now(), ''),
  (rx_central_sha('p3@clinica-t153.test'), 'CLI-T153-P3', 'x', now() - interval '3 hours', now(), '');
SELECT pg_temp.rodar();
SELECT pg_temp.ok(pg_temp.tem('CLI-T153-P3'), 'o controle (outro e-mail, sem "pare") entra no lote');
SELECT pg_temp.ok(NOT pg_temp.tem('CLI-T153-P2') AND NOT pg_temp.tem('CLI-T153-P5'),
  'o cadastro novo com o mesmo e-mail e outro telefone não recebe nada (o "pare" pelo código e pelo telefone)');
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', 'CLI-T153-NAOEXISTE', 'pare');
SELECT pg_temp.ok((SELECT count(*) FROM retomada_parar WHERE cliente_id = 'CLI-T153-NAOEXISTE') = 0, 'o código que não é um cadastro não grava nada');

ROLLBACK;
