-- Teste do sql/151 (o CP-5 do cadastro progressivo: o resto em contexto e o fim do cadastro antigo, DEC-301). Num banco
-- LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação
-- desfeita no fim; os dados são inventados.
-- Confere, para cada estado em que uma clínica pode ter parado no cadastro antigo: o passo do primeiro acesso, o
-- "‹ Sobre a clínica" (primeiro_voltar) e o pedido do WhatsApp da clínica (primeiro_numero); a chave do painel que o
-- sql/151 dá a quem está no meio e não a tinha (e só a essas); o mínimo com o responsável técnico (a recusa sem ele, o
-- registro da aprovação, o número do cadastro antigo, o que o onboarding já mandou fica como está) e a conta nova que
-- fez o mínimo antes do sql/151 e volta ao "Sobre a clínica" para a aprovação, sem perder a conexão.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/53_cadastro_progressivo_sql151_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.sessao(p_cliente text, p_token text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES (p_cliente, lower(p_cliente) || '@clinica-t151.test', 'dono');
  INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
    SELECT rx_central_sha(p_token), id, cliente_id, now() + interval '8 hours', 'codigo' FROM painel_usuarios WHERE cliente_id = p_cliente;
$$;
CREATE FUNCTION pg_temp.minimo(p_token text, p_extra jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta_minimo(p_token, '{"nome": "Clínica Inventada", "o_que_atende": "Clínica geral", "horario_texto": "Segunda a sexta, das 8h às 18h"}'::jsonb || p_extra,
    '9.9.7.1', 'iPad · Safari')->'resposta';
$$;
CREATE FUNCTION pg_temp.c(p_cliente text) RETURNS cadastro LANGUAGE sql AS $$ SELECT * FROM cadastro WHERE cliente_id = p_cliente; $$;

-- Os estados. Do cadastro antigo: LS (lead sem aceite), AR (aceite registrado, sem pagar), PG (pago, antes do 21), ET (em
-- teste, onboarding enviado), AD (aguardando dados, sem a chave), AI (aguardando dados, interna), OI (em implantação: o
-- onboarding foi mandado e parou no conectar, sem a chave), AT (no ar). Da conta nova: NI (fez o mínimo antes do sql/151).
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, modalidade, plano, chave_interna, data_golive, onboarding_status,
                      data_aceite, numero_whatsapp, aprovacao_conteudo, interna, instancia_evolution, token_conexao, nome_exibicao)
VALUES ('CLI-T151-LS', 'ls@clinica-t151.test', '41999995101', 'Lead sem aceite', 'NAO', '', '', '', '', '', '', '', '', '', '', '', ''),
       ('CLI-T151-AR', 'ar@clinica-t151.test', '41999995102', 'Aceite registrado', 'NAO', 'contratado', 'Essencial', '', '', '', '2026-12-01 10:00:00', '', '', '', '', '', ''),
       ('CLI-T151-PG', 'pg@clinica-t151.test', '41999995103', 'Pago', 'NAO', 'contratado', 'Essencial', '', '', '', '2026-12-01 10:00:00', '', '', '', '', '', ''),
       ('CLI-T151-ET', 'et@clinica-t151.test', '41999995104', 'Em teste', 'NAO', 'teste', 'Gestao', 'T151ETabcdefghijkmnopqrstu', '', 'Enviado', '2026-12-01 10:00:00', '', '', '', '', '', ''),
       ('CLI-T151-AD', 'ad@clinica-t151.test', '41999995105', 'Aguardando dados', 'NAO', 'contratado', 'Essencial', '', '', 'Enviado', '2026-12-01 10:00:00', '', '', '', '', '', ''),
       ('CLI-T151-AI', 'ai@clinica-t151.test', '41999995106', 'Aguardando dados', 'NAO', 'contratado', 'Essencial', '', '', 'Enviado', '2026-12-01 10:00:00', '', '', 'SIM', '', '', ''),
       ('CLI-T151-OI', 'oi@clinica-t151.test', '41999995107', 'Em implantação', 'NAO', 'contratado', 'Essencial', '', '', 'Concluido', '2026-12-01 10:00:00', '41999995170', 'SIM', '', 'cli-t151-oi', 'T151OIconexaoabcdefghijkmn', 'Clínica do Onboarding'),
       ('CLI-T151-AT', 'at@clinica-t151.test', '41999995108', 'Ativo', 'SIM', 'contratado', 'Essencial', '', '2026-11-01 10:00:00', 'Concluido', '2026-10-20 10:00:00', '41999995180', 'SIM', '', 'cli-t151-at', 'T151ATconexaoabcdefghijkmn', 'Clínica no Ar'),
       ('CLI-T151-NI', 'ni@clinica-t151.test', '41999995109', 'Em implantação', 'NAO', 'teste', '', 'T151NIabcdefghijkmnopqrstu', '', 'Concluido', '2026-12-05 10:00:00', '41999995109', '', '', 'cli-t151-ni', 'T151NIconexaoabcdefghijkmn', 'Clínica Nova');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
VALUES ('CLI-T151-NI', 'termos', '2026-12-v12', 'cadastro_conta', '9.9.7.2', 'teste', now());

-- 1) A chave do painel (o passo 5 do sql/151, rodado de novo aqui): só quem está no meio, sem go-live e fora a interna.
-- O sql/151 é da época em que a coluna se chamava token_autoedicao (antes do sql/203, DEC-376): o nome antigo volta só
-- enquanto ele roda de novo, dentro da transação desfeita no fim.
ALTER TABLE cadastro RENAME COLUMN chave_interna TO token_autoedicao;
\ir ../../sql/151_cadastro_progressivo_contexto.sql
ALTER TABLE cadastro RENAME COLUMN token_autoedicao TO chave_interna;
SELECT pg_temp.ok(length((pg_temp.c('CLI-T151-AD')).chave_interna) = 28 AND length((pg_temp.c('CLI-T151-OI')).chave_interna) = 28,
  '"Aguardando dados" e "Em implantação" sem a chave ganham a chave do painel');
SELECT pg_temp.ok((pg_temp.c('CLI-T151-ET')).chave_interna = 'T151ETabcdefghijkmnopqrstu' AND (pg_temp.c('CLI-T151-NI')).chave_interna = 'T151NIabcdefghijkmnopqrstu',
  'a chave que já existe fica');
SELECT pg_temp.ok((pg_temp.c('CLI-T151-AI')).chave_interna = '' AND (pg_temp.c('CLI-T151-AT')).chave_interna = ''
  AND (pg_temp.c('CLI-T151-AR')).chave_interna = '' AND (pg_temp.c('CLI-T151-LS')).chave_interna = '',
  'a interna, a que está no ar, o aceite sem pagamento e o lead ficam sem chave');
SELECT pg_temp.ok((pg_temp.c('CLI-T151-OI')).numero_whatsapp = '41999995170' AND (pg_temp.c('CLI-T151-OI')).onboarding_status = 'Concluido',
  'nada mais muda nessas linhas');

-- 2) O passo do primeiro acesso, o voltar e o número, em cada estado.
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T151-LS') = '' AND rx_painel_primeiro('CLI-T151-AR') = '' AND rx_painel_primeiro('CLI-T151-PG') = ''
  AND rx_painel_primeiro('CLI-T151-AT') = '', 'o lead, o aceite sem pagamento, o pago antes do 21 e a clínica no ar: o painel de sempre');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T151-ET') = 'clinica' AND rx_painel_primeiro('CLI-T151-AD') = 'clinica',
  'em teste ou aguardando dados, sem o onboarding mandado: "Sobre a clínica"');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T151-OI') = 'whatsapp', 'quem mandou o onboarding e parou no conectar: "Conectar o WhatsApp"');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T151-NI') = 'clinica', 'a conta nova "Em implantação" sem a aprovação do RT volta a "Sobre a clínica"');
SELECT pg_temp.ok((rx_painel_primeiro_extra('CLI-T151-ET')->>'primeiro_voltar')::boolean AND (rx_painel_primeiro_extra('CLI-T151-ET')->>'primeiro_numero')::boolean,
  'o cadastro antigo antes do onboarding: pode voltar ao D3, e o D3 pede o WhatsApp da clínica');
SELECT pg_temp.ok(NOT (rx_painel_primeiro_extra('CLI-T151-OI')->>'primeiro_voltar')::boolean AND NOT (rx_painel_primeiro_extra('CLI-T151-OI')->>'primeiro_numero')::boolean,
  'quem mandou o onboarding: sem "‹ Sobre a clínica" e sem pedir o número de novo');
SELECT pg_temp.ok((rx_painel_primeiro_extra('CLI-T151-NI')->>'primeiro_voltar')::boolean AND NOT (rx_painel_primeiro_extra('CLI-T151-NI')->>'primeiro_numero')::boolean,
  'a conta nova: pode voltar, e o número é o do criar a conta');
SELECT pg_temp.ok(rx_painel_primeiro_extra('CLI-NAO-EXISTE') = '{"primeiro_voltar": false, "primeiro_numero": false}'::jsonb, 'cliente que não existe: tudo falso');
SELECT pg_temp.sessao('CLI-T151-' || x, repeat(t, 32)) FROM (VALUES ('ET', 'a5'), ('OI', 'b5'), ('NI', 'c5'), ('AT', 'd5')) v(x, t);
SELECT pg_temp.ok(rx_painel('termos_estado', repeat('a5', 32), '{}', '9.9.7.3', 'iPad · Safari')->'resposta' @> '{"primeiro_acesso": "clinica", "primeiro_voltar": true, "primeiro_numero": true}',
  'o termos_estado leva o passo, o voltar e o número');

-- 3) O mínimo do cadastro antigo em teste: pede o WhatsApp da clínica e o RT; grava a aprovação e prepara a conexão.
SELECT pg_temp.ok(pg_temp.minimo(repeat('a5', 32), '{"resp_tecnico_nome": "Dra. Inventada", "resp_tecnico_conselho": "CRO-PR 00000", "declaracao_rt": true}')->>'campo' = 'whatsapp',
  'sem o WhatsApp da clínica, o cadastro antigo não passa');
SELECT pg_temp.ok(pg_temp.minimo(repeat('a5', 32), '{"whatsapp": "41999995140"}')->>'campo' = 'resp_tecnico_nome', 'sem o responsável técnico, não passa');
SELECT pg_temp.ok(pg_temp.minimo(repeat('a5', 32), '{"whatsapp": "41999995140", "resp_tecnico_nome": "Dra. Inventada", "resp_tecnico_conselho": "CR"}')->>'campo' = 'resp_tecnico_conselho',
  'sem o registro no conselho, não passa');
SELECT pg_temp.ok(pg_temp.minimo(repeat('a5', 32), '{"whatsapp": "41999995140", "resp_tecnico_nome": "Dra. Inventada", "resp_tecnico_conselho": "CRO-PR 00000", "declaracao_rt": false}')->>'campo' = 'declaracao_rt',
  'sem a declaração, não passa');
SELECT pg_temp.ok((pg_temp.c('CLI-T151-ET')).status = 'Em teste', 'e nada foi gravado');
SELECT pg_temp.ok((pg_temp.minimo(repeat('a5', 32), '{"whatsapp": "+55 (41) 99999-5140", "resp_tecnico_nome": "Dra.  Inventada", "resp_tecnico_conselho": "CRO-PR 00000", "declaracao_rt": true}')->>'ok')::boolean,
  'com tudo, passa');
SELECT pg_temp.ok((pg_temp.c('CLI-T151-ET')).numero_whatsapp = '41999995140', 'o WhatsApp da clínica fica só com os dígitos, sem o 55 (nunca o celular pessoal do contratar)');
SELECT pg_temp.ok((SELECT status = 'Em implantação' AND onboarding_status = 'Concluido' AND instancia_evolution = 'cli-t151-et' AND length(token_conexao) = 28
  AND resp_tecnico_nome = 'Dra. Inventada' AND resp_tecnico_conselho = 'CRO-PR 00000' AND aprovacao_conteudo = 'SIM'
  AND data_aprovacao ~ '^\d{2}/\d{2}/\d{4}, \d{2}:\d{2}:\d{2}$'
  AND aprovacao_registro ~ '^Declaração do responsável técnico no painel \(Sobre a clínica\): Dra\. Inventada \(CRO-PR 00000\), em .+, versão do conteúdo [0-9a-f]{8}\.$'
  FROM cadastro WHERE cliente_id = 'CLI-T151-ET'), 'grava a aprovação do RT (cláusula 9.2), "Em implantação" e a conexão');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T151-ET') = 'whatsapp' AND NOT (rx_painel_primeiro_extra('CLI-T151-ET')->>'primeiro_voltar')::boolean,
  'depois do mínimo, o cadastro antigo vai a "Conectar o WhatsApp", sem voltar');

-- 4) Quem mandou o onboarding não passa pelo mínimo: o que ele deu fica como está.
SELECT pg_temp.ok(NOT (pg_temp.minimo(repeat('b5', 32), '{"resp_tecnico_nome": "Dra. Inventada", "resp_tecnico_conselho": "CRO-PR 00000", "declaracao_rt": true}')->>'ok')::boolean
  AND (pg_temp.c('CLI-T151-OI')).nome_exibicao = 'Clínica do Onboarding', 'quem mandou o onboarding não regrava pelo mínimo');
SELECT pg_temp.ok(NOT (pg_temp.minimo(repeat('d5', 32), '{"resp_tecnico_nome": "Dra. Inventada", "resp_tecnico_conselho": "CRO-PR 00000", "declaracao_rt": true}')->>'ok')::boolean,
  'a clínica no ar não passa pelo mínimo');

-- 5) A conta nova que fez o mínimo antes do sql/151: dá a aprovação e segue "Em implantação", com a mesma conexão.
SELECT pg_temp.ok((pg_temp.minimo(repeat('c5', 32), '{"resp_tecnico_nome": "Dr. Inventado", "resp_tecnico_conselho": "CRM-PR 00000", "declaracao_rt": "SIM"}')->>'ok')::boolean,
  'a conta nova passa pelo mínimo de novo, agora com o RT');
SELECT pg_temp.ok((SELECT status = 'Em implantação' AND aprovacao_conteudo = 'SIM' AND instancia_evolution = 'cli-t151-ni' AND token_conexao = 'T151NIconexaoabcdefghijkmn'
  AND numero_whatsapp = '41999995109' FROM cadastro WHERE cliente_id = 'CLI-T151-NI'), 'e segue "Em implantação", com a mesma conexão e o mesmo número');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T151-NI') = 'whatsapp', 'e vai a "Conectar o WhatsApp"');
-- O "Reenviar o onboarding" da Central (sql/152): a resposta fala do e-mail "Entrar no painel", sem link novo nem antigo.
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_onboarding';
INSERT INTO cadastro (cliente_id, email, status, ativo, modalidade, onboarding_status, interna)
VALUES ('CLI-T152-RO', 'ro@clinica-t152.test', 'Aguardando dados', 'SIM', 'teste', 'Enviado', '');
CREATE TEMP TABLE t_ro AS SELECT rx_central_editar('reenviar_onboarding', '{"cliente_id": "CLI-T152-RO", "confirmacao": "CONFIRMAR"}', NULL, '9.9.9.9', 'teste') AS r;
SELECT pg_temp.ok((SELECT (r->'resposta'->>'ok')::boolean AND r->'resposta'->>'mensagem' = 'Pronto. O workflow 21 manda o e-mail "Entrar no painel" em até 10 minutos.'
  AND r->'resposta'->>'mensagem' !~ 'link' FROM t_ro), 'o "Reenviar o onboarding" diz o e-mail "Entrar no painel", sem link');
SELECT pg_temp.ok((SELECT status = 'Em teste' AND onboarding_status = 'Nao enviado' FROM cadastro WHERE cliente_id = 'CLI-T152-RO'), 'e a clínica volta ao ponto em que o 21 manda o e-mail');
ROLLBACK;
