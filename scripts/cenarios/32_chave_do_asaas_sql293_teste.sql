-- Teste do sql/293 (DEC-515): a leitura semanal da chave do Asaas de cada clínica. Num banco LOCAL (o banco-modelo dos cenários
-- serve); tudo roda numa transação desfeita no fim. Dados inventados, nenhuma chave verdadeira.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/32_chave_do_asaas_sql293_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
INSERT INTO config_segredos (nome, valor) SELECT 'chave_integracao', 'segredo-local-do-teste' WHERE NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'chave_integracao');
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, plano, ativo, status, modalidade, func_pagamento_link)
SELECT 'CLI-T293-' || k, 'Clínica <' || k || '>', 'Ana Inventada', 'clinica' || k || '@exemplo.com', 'Gestao', 'SIM', 'Ativo', 'contratado', 'SIM' FROM generate_series(1, 5) k;
SELECT rx_pagamento_asaas_conectar('CLI-T293-' || k, '$aact_hmlg_SOMENTEFORMATODETESTExxxxxxxxx' || k, 'Conta', 'wh' || k, 'PUBLICO293PUBLICO293PUBLICO' || k, 'TOKEN293TESTETOKEN293TESTETOKEN293TESTE' || k, '2026-11-v8', '127.0.0.1', 'teste') FROM generate_series(1, 5) k;
CREATE FUNCTION pg_temp.vez() RETURNS text LANGUAGE sql AS $$ SELECT COALESCE(string_agg(e->>'cliente_id', ','), '') FROM jsonb_array_elements(rx_pagamento_asaas_rotina()) e WHERE (e->>'conferir')::boolean $$;
CREATE FUNCTION pg_temp.i(k int) RETURNS integracoes_pagamento LANGUAGE sql AS $$ SELECT * FROM integracoes_pagamento WHERE cliente_id = 'CLI-T293-' || k $$;
CREATE FUNCTION pg_temp.emails(k int) RETURNS bigint LANGUAGE sql AS $$ SELECT count(*) FROM emails_saida WHERE cliente_id = 'CLI-T293-' || k $$;
CREATE FUNCTION pg_temp.avisos(k int) RETURNS bigint LANGUAGE sql AS $$ SELECT count(*) FROM central_avisos WHERE cliente_id = 'CLI-T293-' || k AND tipo = 'chave_asaas_recusada' $$;

SELECT pg_temp.ok(pg_temp.vez() = '', 'quem conectou há menos de 7 dias não é lida');
UPDATE integracoes_pagamento SET conectado_em = now() - interval '8 days' WHERE cliente_id IN ('CLI-T293-1', 'CLI-T293-2');
SELECT pg_temp.ok(pg_temp.vez() = 'CLI-T293-1', 'uma clínica por rodada');
SELECT pg_temp.ok(pg_temp.vez() = 'CLI-T293-2', 'na rodada seguinte, a outra: a que ficou sem resposta não segura a fila');
SELECT pg_temp.ok(pg_temp.vez() = '', 'sem resposta, ninguém tenta de novo no mesmo dia');
UPDATE integracoes_pagamento SET conferir_tentada_em = now() - interval '25 hours' WHERE cliente_id = 'CLI-T293-1';
SELECT pg_temp.ok(pg_temp.vez() = 'CLI-T293-1', 'no dia seguinte, tenta de novo');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-1', '', (pg_temp.i(1)).conectado_em) = '' AND (pg_temp.i(1)).conferida_em IS NULL, 'sem resposta não conta como conferida');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-1', 'ok', (pg_temp.i(1)).conectado_em) = 'ok' AND (pg_temp.i(1)).conferida_em IS NOT NULL AND pg_temp.emails(1) + pg_temp.avisos(1) = 0, 'a chave que vale fica conferida, sem aviso');
UPDATE integracoes_pagamento SET conferir_tentada_em = now() - interval '6 days', conferida_em = now() - interval '6 days' WHERE cliente_id = 'CLI-T293-1';
SELECT pg_temp.ok(pg_temp.vez() = '', 'conferida há 6 dias: espera');
UPDATE integracoes_pagamento SET conferir_tentada_em = now() - interval '7 days', conferida_em = now() - interval '7 days' WHERE cliente_id = 'CLI-T293-1';
SELECT pg_temp.ok(pg_temp.vez() = 'CLI-T293-1', 'há 7 dias: é a vez dela');

SELECT rx_pagamento_asaas_erro('CLI-T293-2', 'HTTP 400');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-2', 'ok', (pg_temp.i(2)).conectado_em) = 'ok' AND (pg_temp.i(2)).status = 'erro', 'a chave que vale não apaga outro erro (o de um link)');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-2', 'recusada', (pg_temp.i(2)).conectado_em) = 'avisada' AND pg_temp.emails(2) = 1 AND pg_temp.avisos(2) = 1, 'a primeira recusa: um e-mail à clínica e um aviso na Central');
SELECT pg_temp.ok((SELECT para = 'clinica2@exemplo.com' AND html LIKE '%Clínica &lt;2&gt;%' AND html NOT LIKE '%aact_%' AND enviado_em IS NULL FROM emails_saida WHERE cliente_id = 'CLI-T293-2'), 'o e-mail vai ao endereço do cadastro, com o nome protegido e sem a chave');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-2', 'recusada', (pg_temp.i(2)).conectado_em) = 'recusada' AND pg_temp.emails(2) = 1 AND pg_temp.avisos(2) = 1, 'a segunda recusa não avisa de novo');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM rx_emails_retomar(20) r WHERE r.chave LIKE 'chave-asaas-CLI-T293-2-%' AND r.aviso = ''), 'o 31 pega o e-mail guardado');
SELECT pg_temp.ok((SELECT enviar AND para = 'clinica2@exemplo.com' FROM rx_email_reservar(jsonb_build_object('chave', (SELECT chave FROM emails_saida WHERE cliente_id = 'CLI-T293-2')))), 'e o 33 o manda pela chave');
SELECT rx_email_gravar((SELECT id FROM emails_saida WHERE cliente_id = 'CLI-T293-2'), 're_teste', '');
SELECT pg_temp.ok((SELECT enviado_em IS NOT NULL AND html = '' AND para = '' AND aviso_pendente = '' FROM emails_saida WHERE cliente_id = 'CLI-T293-2'), 'enviado: sobra só a prova, sem aviso extra à equipe');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-2', 'ok', (pg_temp.i(2)).conectado_em, now() + interval '7 days') = 'ok' AND (pg_temp.i(2)).recusada_em IS NULL AND (pg_temp.i(2)).status = 'ok' AND (pg_temp.i(2)).ultimo_erro IS NULL, 'a chave voltou: a marca e o erro saem');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_avisos WHERE cliente_id = 'CLI-T293-2' AND tipo = 'chave_asaas_recusada' AND lido_em IS NULL), 'e o aviso aberto vai para o Histórico');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-2', 'recusada', (pg_temp.i(2)).conectado_em, now() + interval '14 days') = 'avisada' AND pg_temp.emails(2) = 2, 'parou de novo depois: avisa de novo');
UPDATE cadastro SET email = '' WHERE cliente_id = 'CLI-T293-3';
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-3', 'recusada', (pg_temp.i(3)).conectado_em) = 'avisada' AND pg_temp.avisos(3) = 1, 'sem e-mail no cadastro, a Central é avisada do mesmo jeito');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-NAO', 'recusada', now()) = '', 'a clínica que desconectou no meio não quebra a rodada');
-- Só a clínica no ar e com o link ligado recebe o e-mail.
UPDATE cadastro SET ativo = 'NAO' WHERE cliente_id = 'CLI-T293-4';
UPDATE cadastro SET func_pagamento_link = 'NAO' WHERE cliente_id = 'CLI-T293-5';
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-4', 'recusada', (pg_temp.i(4)).conectado_em) = 'avisada' AND pg_temp.emails(4) = 0 AND pg_temp.avisos(4) = 1, 'a clínica parada: só a Central é avisada');
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-5', 'recusada', (pg_temp.i(5)).conectado_em) = 'avisada' AND pg_temp.emails(5) = 0 AND pg_temp.avisos(5) = 1, 'com o link de pagamento desligado: só a Central é avisada');
-- A chave trocada no meio da rodada: a recusa da antiga não marca a nova.
SELECT pg_temp.ok(rx_pagamento_asaas_chave('CLI-T293-1', 'recusada', (pg_temp.i(1)).conectado_em - interval '1 minute') = '' AND (pg_temp.i(1)).recusada_em IS NULL AND (pg_temp.i(1)).status = 'ok' AND pg_temp.emails(1) + pg_temp.avisos(1) = 0, 'trocou a chave no meio: a recusa da antiga não conta');
-- Recusada: lida todo dia, até voltar.
UPDATE integracoes_pagamento SET conferida_em = now(), conferir_tentada_em = NULL;
UPDATE integracoes_pagamento SET conferida_em = now() - interval '23 hours' WHERE cliente_id = 'CLI-T293-4';
SELECT pg_temp.ok(pg_temp.vez() = '', 'recusada, conferida há 23 horas: espera');
UPDATE integracoes_pagamento SET conferida_em = now() - interval '25 hours' WHERE cliente_id IN ('CLI-T293-1', 'CLI-T293-4');
SELECT pg_temp.ok(pg_temp.vez() = 'CLI-T293-4' AND pg_temp.vez() = '', 'há mais de 1 dia: só a recusada é lida, e a que vale espera os 7 dias');
ROLLBACK;
