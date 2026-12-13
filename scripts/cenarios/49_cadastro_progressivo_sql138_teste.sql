-- Teste do sql/138 (o contratar novo e o painel no primeiro acesso, DEC-285). Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os dados
-- são inventados.
-- Confere: a versão da Política gravada no código (a aceita fica, a outra vira a vigente); o passo do primeiro acesso
-- (clinica, whatsapp ou vazio) para a conta ainda sem go-live (desde o sql/151, DEC-301, também a do cadastro antigo:
-- a em teste vai a "Sobre a clínica", a em implantação a "Conectar o WhatsApp"); e que o termos_estado leva o passo sem
-- mudar o resto (a equipe fica igual); e que a limpeza
-- de todo dia (rx_limpeza_prazos, o 03) apaga o pedido do código com mais de 90 dias.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/49_cadastro_progressivo_sql138_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.pedir(p_email text, p_tel text, p_politica text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta('conta_pedir', jsonb_build_object('nome', 'Pessoa Inventada', 'email', p_email, 'whatsapp', p_tel, 'aceite', true,
    'versao_termos', rx_termos_vigente()->>'versao',  -- a versão mais nova do banco, não uma fixa
    'versao_politica', p_politica), '9.9.8.' || right(p_tel, 1), 'iPhone · Safari');
$$;
CREATE FUNCTION pg_temp.politica(p_email text) RETURNS text LANGUAGE sql AS $$
  SELECT aceite->>'versao_politica' FROM conta_codigos WHERE email_hash = rx_central_sha(p_email) ORDER BY id DESC LIMIT 1;
$$;
CREATE FUNCTION pg_temp.sessao(p_cliente text, p_papel text, p_token text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES (p_cliente, lower(p_cliente) || '-' || p_papel || '@clinica-t138.test', p_papel);
  INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
    SELECT rx_central_sha(p_token), id, cliente_id, now() + interval '8 hours', 'codigo' FROM painel_usuarios
     WHERE cliente_id = p_cliente AND papel = p_papel;
$$;
CREATE FUNCTION pg_temp.estado(p_token text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_painel('termos_estado', p_token, '{}', '9.9.8.9', 'iPad · Safari')->'resposta';
$$;

-- 1) A versão da Política (a v38 desde o sql/187, DEC-288, com a v37 ainda aceita).
SELECT pg_temp.ok(rx_politica_vigente()->>'versao' = '2026-12-v38' AND (rx_politica_vigente()->'aceitas') ? '2026-12-v37', 'a Política vigente é a v38, com a v37 aceita');
SELECT pg_temp.pedir('p30@clinica-t138.test', '41999993101', '2026-12-v38');
SELECT pg_temp.pedir('p29@clinica-t138.test', '41999993102', '2026-12-v37');
SELECT pg_temp.pedir('pxx@clinica-t138.test', '41999993103', 'v-qualquer');
SELECT pg_temp.pedir('pvz@clinica-t138.test', '41999993104', '');
SELECT pg_temp.ok(pg_temp.politica('p30@clinica-t138.test') = '2026-12-v38' AND pg_temp.politica('p29@clinica-t138.test') = '2026-12-v37',
  'a versão aceita que a página mandou fica gravada');
SELECT pg_temp.ok(pg_temp.politica('pxx@clinica-t138.test') = '2026-12-v38' AND pg_temp.politica('pvz@clinica-t138.test') = '2026-12-v38',
  'a versão desconhecida ou vazia vira a vigente');

-- 2) O primeiro acesso. N (conta nova, antes do mínimo), W (conta nova, depois do mínimo), L (conta nova no ar),
-- A (cadastro antigo em implantação, no conectar), T (cadastro antigo em teste).
INSERT INTO cadastro (cliente_id, email, status, ativo, modalidade, plano, token_autoedicao, data_golive, onboarding_status, data_aceite, versao_termos)
VALUES ('CLI-T138P-N', 'n@clinica-t138.test', 'Em teste', 'NAO', 'teste', '', 'T138PNabcdefghijkmnopqrstu', '', 'Minimo', '2026-12-06 09:00:00', (rx_termos_vigente()->>'versao')),
       ('CLI-T138P-W', 'w@clinica-t138.test', 'Em implantação', 'NAO', 'teste', '', 'T138PWabcdefghijkmnopqrstu', '', 'Concluido', '2026-12-06 09:00:00', (rx_termos_vigente()->>'versao')),
       ('CLI-T138P-L', 'l@clinica-t138.test', 'Ativo', 'SIM', 'teste', '', 'T138PLabcdefghijkmnopqrstu', '2026-12-06 10:00:00', 'Concluido', '2026-12-06 09:00:00', (rx_termos_vigente()->>'versao')),
       ('CLI-T138P-A', 'a@clinica-t138.test', 'Em implantação', 'NAO', 'contratado', 'Essencial', 'T138PAabcdefghijkmnopqrstu', '', 'Concluido', '2026-11-20 09:00:00', (rx_termos_vigente()->>'versao')),
       ('CLI-T138P-T', 't@clinica-t138.test', 'Em teste', 'NAO', 'teste', 'Gestao', 'T138PTabcdefghijkmnopqrstu', '', 'Enviado', '2026-11-20 09:00:00', (rx_termos_vigente()->>'versao'));
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
SELECT x, 'termos', (rx_termos_vigente()->>'versao'), 'cadastro_conta', '9.9.8.7', 'teste', now() FROM unnest(ARRAY['CLI-T138P-N', 'CLI-T138P-W', 'CLI-T138P-L']) x;
UPDATE cadastro SET aprovacao_conteudo = 'SIM' WHERE cliente_id = 'CLI-T138P-W';   -- o mínimo grava a aprovação do RT (sql/151)
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T138P-N') = 'clinica', 'a conta nova antes do mínimo vai a "Sobre a clínica"');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T138P-W') = 'whatsapp', 'a conta nova depois do mínimo vai a "Conectar o WhatsApp"');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T138P-L') = '', 'a conta nova no ar vê o painel de sempre');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T138P-A') = 'whatsapp' AND rx_painel_primeiro('CLI-T138P-T') = 'clinica',
  'o cadastro antigo continua no primeiro acesso, de onde parou (sql/151)');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-NAO-EXISTE') = '' AND rx_painel_primeiro(NULL) = '', 'cliente que não existe: vazio');

-- 3) O termos_estado leva o passo; o resto fica igual.
SELECT pg_temp.sessao('CLI-T138P-' || x, 'dono', repeat(t, 32)) FROM (VALUES ('N', 'a1'), ('W', 'b1'), ('A', 'c1')) v(x, t);
SELECT pg_temp.sessao('CLI-T138P-N', 'equipe', repeat('e1', 32));
SELECT pg_temp.ok(pg_temp.estado(repeat('a1', 32))->>'primeiro_acesso' = 'clinica' AND (pg_temp.estado(repeat('a1', 32))->>'ok')::boolean
  AND pg_temp.estado(repeat('a1', 32))->>'papel' = 'dono' AND NOT (pg_temp.estado(repeat('a1', 32))->>'pendente')::boolean,
  'o dono da conta nova recebe o passo "clinica", sem Termos pendentes');
SELECT pg_temp.ok(pg_temp.estado(repeat('b1', 32))->>'primeiro_acesso' = 'whatsapp', 'depois do mínimo, o passo "whatsapp"');
SELECT pg_temp.ok(pg_temp.estado(repeat('c1', 32))->>'primeiro_acesso' = 'whatsapp', 'o dono do cadastro antigo em implantação recebe o passo "whatsapp" (sql/151)');
SELECT pg_temp.ok(NOT (pg_temp.estado(repeat('e1', 32)) ? 'primeiro_acesso') AND pg_temp.estado(repeat('e1', 32))->>'papel' = 'equipe',
  'a equipe recebe a resposta de antes, sem o passo');

-- 4) A limpeza de todo dia (o 03) apaga o pedido do código com mais de 90 dias, sem esperar um pedido novo.
INSERT INTO conta_codigos (email_hash, codigo_hash, criado_em, expira_em)
VALUES (rx_central_sha('velho@clinica-t138.test'), 'x', now() - interval '91 days', now() - interval '91 days' + interval '15 minutes'),
       (rx_central_sha('novo@clinica-t138.test'), 'x', now() - interval '89 days', now() - interval '89 days' + interval '15 minutes');
SELECT rx_limpeza_prazos();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM conta_codigos WHERE email_hash = rx_central_sha('velho@clinica-t138.test')),
  'a rx_limpeza_prazos apaga o pedido do código com mais de 90 dias');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM conta_codigos WHERE email_hash = rx_central_sha('novo@clinica-t138.test')),
  'e mantém o de 89 dias');
SELECT pg_temp.ok(rx_limpeza_prazos() ?& ARRAY['pacientes_exclusoes', 'mini_teste', 'cadastro_5_anos', 'cadastro_parado_12_meses', 'chamados', 'leads_marcas', 'chat_textos', 'chat_pedidos'],
  'a resposta da rx_limpeza_prazos segue com as mesmas chaves');
SELECT pg_temp.ok((SELECT provolatile FROM pg_proc WHERE proname = 'rx_politica_vigente') = 's', 'a rx_politica_vigente é STABLE');
ROLLBACK;
