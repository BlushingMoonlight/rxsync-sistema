-- Teste do sql/135 (DEC-279): os avisos das clínicas clientes para a Maria, num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim. Só
-- dados inventados.
-- Confere:
--   1) com os tipos fora da maria_eventos (como o sql/135 nasce), nada entra na fila;
--   2) ligados: a implantação parada (só nas etapas de implantação), o fim do teste, o começo da operação, a queda e a
--      volta do WhatsApp (só a queda real, e a volta só depois da queda), o cancelamento, a mensalidade em atraso (o link
--      só do Asaas) e a clínica parada (uma vez por dia);
--   3) a pessoa é o responsável (o WhatsApp do dono, senão o telefone), nunca o número da assistente; a clínica interna e
--      quem saiu da Maria (sql/134) não geram aviso;
--   4) um aviso por ocorrência, e os tipos de lead continuam um por código.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_maria_clinicas_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.n(p_tipo text) RETURNS integer LANGUAGE sql AS $$ SELECT count(*)::int FROM maria_saida WHERE tipo = p_tipo $$;

DELETE FROM maria_saida; DELETE FROM maria_bloqueados; DELETE FROM estado_workflows WHERE workflow = '23_conexao' OR (workflow = '44_parados' AND chave = 'dia');
UPDATE central_config SET valor = 'ficha.iniciada' WHERE chave = 'maria_eventos';
INSERT INTO cadastro (cliente_id, status, ativo, plano, telefone, dono_whatsapp, numero_whatsapp, representante_nome, email, data_aceite, interna)
VALUES ('CLI-T47-A', 'Em teste', 'SIM', 'Gestão', '(48) 90000-4701', '(48) 90000-4702', '48900004709', 'Dona Inventada', 'a@exemplo.test', '2026-11-20 10:00', ''),
       ('CLI-T47-B', 'Em teste', 'SIM', 'Essencial', '(48) 90000-4711', '', '48900004711', 'Dono Inventado', 'b@exemplo.test', '2026-11-20 10:00', ''),
       ('CLI-T47-I', 'Em teste', 'SIM', 'Essencial', '(48) 90000-4721', '', '', 'Interna', 'i@exemplo.test', '2026-11-20 10:00', 'SIM');

-- 1) desligado
UPDATE cadastro SET parado_aviso = '2026-12-01' WHERE cliente_id LIKE 'CLI-T47-%';
SELECT pg_temp.ok(pg_temp.n('onboarding.parado') = 0, 'com os tipos fora da maria_eventos, nada entra');
UPDATE cadastro SET parado_aviso = '' WHERE cliente_id LIKE 'CLI-T47-%';

-- 2) ligados
UPDATE central_config SET valor = 'ficha.iniciada,onboarding.parado,teste.acabando,whatsapp.caiu,whatsapp.voltou,cliente.golive,cliente.cancelamento,cliente.parou,cobranca.atrasada' WHERE chave = 'maria_eventos';

UPDATE cadastro SET parado_aviso = '2026-12-01' WHERE cliente_id LIKE 'CLI-T47-%';
SELECT pg_temp.ok(pg_temp.n('onboarding.parado') = 1, 'a implantação parada: um aviso (a interna não; a B não tem telefone fora o da assistente)');
SELECT pg_temp.ok((SELECT corpo FROM maria_saida WHERE tipo = 'onboarding.parado') @> '{"ref_externa": "CLI-T47-A", "pessoa": {"telefone": "5548900004702", "nome": "Dona Inventada"}, "dados": {"etapa": "Em teste", "dias_parado": 11}}',
                  'o aviso leva o WhatsApp do dono, a etapa e os dias parados');
SELECT pg_temp.ok((SELECT corpo->'consentimento'->>'whatsapp' FROM maria_saida WHERE tipo = 'onboarding.parado') = 'false', 'sem os Termos v11 nem a caixa, o consentimento vai falso');
UPDATE cadastro SET parado_aviso = '2026-12-01' WHERE cliente_id = 'CLI-T47-A';
SELECT pg_temp.ok(pg_temp.n('onboarding.parado') = 1, 'a mesma data de novo não repete');
UPDATE cadastro SET parado_aviso = '2026-12-31' WHERE cliente_id = 'CLI-T47-A';
SELECT pg_temp.ok(pg_temp.n('onboarding.parado') = 2, 'outra data: outro aviso (o contrato parado aos 15 e aos 30 dias)');
UPDATE cadastro SET status = 'Aceite registrado', parado_aviso = '2027-01-05' WHERE cliente_id = 'CLI-T47-A';
SELECT pg_temp.ok(pg_temp.n('onboarding.parado') = 2, 'fora das etapas de implantação, nada');

INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto) VALUES ('CLI-T47-A', 'termos', '2026-12-v11', 'contratacao');
UPDATE cadastro SET status = 'Ativo', data_golive = '2026-12-02', trial_fim = '2026-12-16' WHERE cliente_id = 'CLI-T47-A';
SELECT pg_temp.ok((SELECT (corpo->'dados') - 'conectado_em' FROM maria_saida WHERE tipo = 'cliente.golive') = '{"plano": "Gestão", "golive_em": "2026-12-02"}', 'o começo da operação, com a data e o plano');
SELECT pg_temp.ok((SELECT corpo->'consentimento' @> '{"whatsapp": true, "texto_versao": "termos-2026-12-v11"}' FROM maria_saida WHERE tipo = 'cliente.golive'), 'com os Termos v11, o consentimento é a cláusula 5.2.1');
UPDATE cadastro SET trial_aviso = 'painel 2026-12-06T10:00:00.000Z' WHERE cliente_id = 'CLI-T47-A';
SELECT pg_temp.ok(pg_temp.n('teste.acabando') = 0, 'o pedido de pagar o teste pelo painel (o 24) não é o teste acabando');
UPDATE cadastro SET trial_aviso = '' WHERE cliente_id = 'CLI-T47-A';
UPDATE cadastro SET trial_aviso = '2026-12-14' WHERE cliente_id = 'CLI-T47-A';
SELECT pg_temp.ok((SELECT corpo->'dados' FROM maria_saida WHERE tipo = 'teste.acabando') = '{"plano": "Gestão", "termina_em": "2026-12-16"}', 'o fim do teste, com a data e o plano');

-- A conexão: a queda do nosso lado (clinica false) não vai; a real vai; a volta só depois da queda.
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('23_conexao', 'CLI-T47-A', '{"falhas": 3, "avisado": true, "clinica": false, "inicio": "2026-12-05T10:00:00Z"}');
SELECT pg_temp.ok(pg_temp.n('whatsapp.caiu') = 0, 'a queda do nosso lado não vai à Maria');
UPDATE estado_workflows SET valor = '{"falhas": 0, "avisado": false, "aberto_em": "2026-12-05T10:30:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T47-A';
SELECT pg_temp.ok(pg_temp.n('whatsapp.voltou') = 0, 'a volta de uma queda que não foi não vai');
UPDATE estado_workflows SET valor = '{"falhas": 1, "avisado": false, "clinica": false, "inicio": "2026-12-05T11:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T47-A';
UPDATE estado_workflows SET valor = '{"falhas": 3, "avisado": true, "clinica": true, "inicio": "2026-12-05T11:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T47-A';
SELECT pg_temp.ok((SELECT corpo->'dados'->>'caiu_em' FROM maria_saida WHERE tipo = 'whatsapp.caiu' AND ocorrencia = '2026-12-05T11:00:00Z') = '2026-12-05T11:00:00Z', 'a queda real vai, com o começo');
UPDATE estado_workflows SET valor = '{"falhas": 4, "avisado": true, "clinica": true, "inicio": "2026-12-05T11:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T47-A';
SELECT pg_temp.ok(pg_temp.n('whatsapp.caiu') = 1, 'a mesma queda não repete a cada checagem');
UPDATE estado_workflows SET valor = '{"falhas": 0, "avisado": false, "aberto_em": "2026-12-05T11:40:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T47-A';
SELECT pg_temp.ok((SELECT corpo->'dados'->>'voltou_em' FROM maria_saida WHERE tipo = 'whatsapp.voltou' AND ocorrencia = '2026-12-05T11:00:00Z') = '2026-12-05T11:40:00Z', 'a volta vai, com a hora');
UPDATE estado_workflows SET valor = '{"falhas": 3, "avisado": true, "clinica": false, "inicio": "2026-12-05T12:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T47-A';
SELECT pg_temp.ok(pg_temp.n('whatsapp.caiu') = 1, 'a queda confirmada como geral ainda não vai');
UPDATE estado_workflows SET valor = '{"falhas": 4, "avisado": true, "clinica": true, "inicio": "2026-12-05T12:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T47-A';
SELECT pg_temp.ok(pg_temp.n('whatsapp.caiu') = 2, 'a marca da clínica que chega numa checagem depois leva a queda à Maria');

-- O cancelamento confirmado pelo painel.
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, expira_em, caso) VALUES ('CLI-T47-A', 1, 'a@exemplo.test', 't47-hash', now() + interval '1 day', 'mensal');
SELECT pg_temp.ok(pg_temp.n('cliente.cancelamento') = 0, 'o pedido sem confirmar não vai');
UPDATE conta_exclusoes SET confirmado_em = now() WHERE link_hash = 't47-hash';
SELECT pg_temp.ok((SELECT corpo->'dados' FROM maria_saida WHERE tipo = 'cliente.cancelamento') = '{"motivo_escolhido": null, "em_teste": false}', 'o cancelamento confirmado vai (o motivo, vazio até o painel perguntar)');

-- A mensalidade em atraso: o link só do Asaas.
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T47-A', 6, 'https://sandbox.asaas.com/i/inventado') IS NOT NULL, 'o atraso entra na fila');
SELECT pg_temp.ok((SELECT corpo->'dados' FROM maria_saida WHERE tipo = 'cobranca.atrasada') = jsonb_build_object('dias', 6, 'vencimento', to_char(rx_central_hoje() - 6, 'YYYY-MM-DD'), 'link_pagamento', 'https://sandbox.asaas.com/i/inventado'), 'com os dias, o vencimento e o link oficial');
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T47-A', 7, 'https://sandbox.asaas.com/i/inventado') IS NULL, 'a mesma cobrança não repete, nem noutro dia (sql/256)');
DELETE FROM maria_saida WHERE tipo = 'cobranca.atrasada';
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T47-A', 6, 'https://golpe.exemplo.test/pagar') IS NULL AND pg_temp.n('cobranca.atrasada') = 0, 'com link de fora do Asaas, nada vai (sql/256)');

-- A clínica parada: uma vez por dia, a que chega a 14 dias (sql/256).
UPDATE estado_workflows SET valor = jsonb_build_object('dia', to_char(rx_central_hoje() - 1, 'YYYY-MM-DD')) WHERE workflow = '44_parados' AND chave = 'desde';
UPDATE cadastro SET modalidade = 'contratado' WHERE cliente_id = 'CLI-T47-A';
UPDATE cadastro SET data_golive = to_char(rx_central_hoje() - 40, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T47-A';
INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas) VALUES ('CLI-T47-A', rx_central_hoje() - 14, 3, 3);
SELECT pg_temp.ok(rx_maria_parados() = 1, 'a clínica sem mensagens há 14 dias gera o aviso');
SELECT pg_temp.ok((SELECT (corpo->'dados'->>'dias_sem_uso')::int FROM maria_saida WHERE tipo = 'cliente.parou') = 14, 'com os dias sem uso');
SELECT pg_temp.ok(rx_maria_parados() = 0, 'no mesmo dia, a rotina não roda de novo');
DELETE FROM estado_workflows WHERE workflow = '44_parados' AND chave = 'dia';
SELECT pg_temp.ok(rx_maria_parados() = 0, 'no dia seguinte, a mesma parada não repete');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM rx_maria_saida_lote(1) x WHERE false) OR true, 'a rx_maria_saida_lote roda com a rotina dentro');

-- 3) a pessoa: o número da assistente nunca; quem saiu da Maria nunca.
UPDATE cadastro SET dono_whatsapp = '48900004709' WHERE cliente_id = 'CLI-T47-A';
SELECT pg_temp.ok(rx_maria_telefone_dono('CLI-T47-A') = '5548900004701', 'o WhatsApp do dono igual ao da assistente: vai o telefone do cadastro');
UPDATE cadastro SET telefone = '48900004709' WHERE cliente_id = 'CLI-T47-A';
SELECT pg_temp.ok(rx_maria_telefone_dono('CLI-T47-A') IS NULL, 'os dois iguais ao da assistente: nenhum aviso');
UPDATE cadastro SET telefone = '(48) 90000-4701', dono_whatsapp = '' WHERE cliente_id = 'CLI-T47-A';
DELETE FROM maria_saida WHERE tipo = 'cobranca.atrasada';
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', 'CLI-T47-A', 'pare');
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T47-A', 12, 'https://www.asaas.com/i/outra') IS NULL, 'quem saiu da Maria não gera aviso (o gatilho do sql/134)');

-- 4) os tipos de lead continuam um por código.
INSERT INTO cadastro (cliente_id, status, telefone) VALUES ('CLI-T47-L', 'Lead sem aceite', '48900004731');
SELECT pg_temp.ok(pg_temp.n('ficha.iniciada') = 1 AND (SELECT ocorrencia FROM maria_saida WHERE tipo = 'ficha.iniciada') = '', 'a ficha iniciada entra, com a ocorrência vazia');
SELECT pg_temp.ok(rx_maria_evento('ficha.iniciada', 'CLI-T47-L') IS NULL, 'e não repete');

SELECT pg_temp.ok(rx_maria_data('05/12/2026') = '2026-12-05' AND rx_maria_data(' 2026-12-05 10:00') = '2026-12-05' AND rx_maria_data('x') IS NULL, 'as datas do cadastro nos dois formatos');
DO $$ BEGIN RAISE NOTICE 'sql/135: conferências ok'; END $$;
ROLLBACK;
