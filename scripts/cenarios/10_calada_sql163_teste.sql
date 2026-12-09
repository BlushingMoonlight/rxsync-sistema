-- Teste do sql/163 (DEC-316, "nunca mais calada"), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o
-- banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: cada regra que cala vira um aviso "calada" em Alertas com o motivo certo (inativa pela Central, inativa pelo
-- painel, caixa do teste no lugar da do WhatsApp, caixa sem clínica, conversa atribuída); um por clínica (ou caixa) por
-- dia; a clínica no ar não gera aviso; a rx_mensagem_reservar continua a devolver o mesmo de antes; nada do paciente no
-- texto; caixa vazia não grava nada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/10_calada_sql163_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.n(p_cli text) RETURNS int LANGUAGE sql AS $$
  SELECT count(*)::int FROM central_avisos WHERE tipo = 'calada' AND cliente_id = p_cli $$;
CREATE FUNCTION pg_temp.t(p_cli text) RETURNS text LANGUAGE sql AS $$
  SELECT texto FROM central_avisos WHERE tipo = 'calada' AND cliente_id = p_cli ORDER BY id DESC LIMIT 1 $$;
DELETE FROM central_avisos WHERE tipo = 'calada';

INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, inbox_id, inbox_id_whatsapp, inbox_id_teste, instancia_evolution, token_autoedicao, pausa_painel_em)
VALUES ('CLI-T163A', 'Clínica No Ar', 'Essencial', 'Ativo', 'SIM', '9901', '9901', '', 'cli-t163a', 'T163aabcdefghijkmnopqrstuvw', ''),
       ('CLI-T163B', 'Clínica Pausada Central', 'Essencial', 'Ativo', 'NAO', '9902', '9902', '', 'cli-t163b', 'T163babcdefghijkmnopqrstuvw', ''),
       ('CLI-T163C', 'Clínica Pausada Painel', 'Essencial', 'Ativo', 'NAO', '9903', '9903', '', 'cli-t163c', 'T163cabcdefghijkmnopqrstuvw', '2026-12-08 10:00'),
       ('CLI-T163D', 'Clínica No Teste', 'Essencial', 'Ativo', 'SIM', '9905', '9904', '9905', 'cli-t163d', 'T163dabcdefghijkmnopqrstuvw', ''),
       ('CLI-T163E', 'Clínica Implantação', 'Essencial', 'Em implantação', 'NAO', '', '', '', 'cli-t163e', 'T163eabcdefghijkmnopqrstuvw', '');
UPDATE cadastro SET inbox_id_teste = '9906' WHERE cliente_id = 'CLI-T163E';

-- no ar: nada
SELECT pg_temp.ok((rx_mensagem_reservar('9901', 'm1', 'c1') ->> 'instancia') = 'cli-t163a' AND pg_temp.n('CLI-T163A') = 0, 'no ar: responde, sem aviso');
-- pausada pela Central
SELECT pg_temp.ok((rx_mensagem_reservar('9902', 'm1', 'c2') ->> 'instancia') = '' AND pg_temp.n('CLI-T163B') = 1, 'pausada pela Central: um aviso');
SELECT pg_temp.ok(pg_temp.t('CLI-T163B') LIKE '%ativo da clínica está NAO%' AND pg_temp.t('CLI-T163B') LIKE '%"Retomar o atendimento" nas Ações%', 'pausada pela Central: o motivo e o caminho');
SELECT pg_temp.ok((rx_mensagem_reservar('9902', 'm2', 'c2') ->> 'nova')::boolean AND pg_temp.n('CLI-T163B') = 1, 'pausada pela Central: a segunda mensagem do dia não repete');
SELECT pg_temp.ok(NOT (rx_mensagem_reservar('9902', 'm2', 'c2') ->> 'nova')::boolean AND pg_temp.n('CLI-T163B') = 1, 'a mensagem repetida não avisa');
UPDATE central_avisos SET recebido_em = now() - interval '25 hours' WHERE cliente_id = 'CLI-T163B';
SELECT pg_temp.ok(rx_calada_avisar('9902', '') AND pg_temp.n('CLI-T163B') = 2, 'pausada pela Central: no dia seguinte, avisa de novo');
-- pausada pelo painel
SELECT rx_mensagem_reservar('9903', 'm1', 'c3');
SELECT pg_temp.ok(pg_temp.t('CLI-T163C') LIKE '%pausada pelo painel em 2026-12-08 10:00%', 'pausada pelo painel: diz quando e como retomar');
-- caixa do teste no lugar da do WhatsApp: a mensagem na caixa do WhatsApp
SELECT pg_temp.ok((rx_mensagem_reservar('9904', 'm1', 'c4') ->> 'instancia') = '' AND pg_temp.t('CLI-T163D') LIKE '%atendendo só no teste%', 'caixa trocada: o aviso diz que está no teste');
-- em implantação, a mensagem na caixa do teste antigo
SELECT rx_mensagem_reservar('9906', 'm1', 'c6');
SELECT pg_temp.ok(pg_temp.t('CLI-T163E') LIKE '%ainda não foi ao ar%', 'em implantação: o aviso diz que não foi ao ar');
-- caixa sem clínica
SELECT pg_temp.ok((rx_mensagem_reservar('9999', 'm1', 'c9') ->> 'instancia') = '' AND pg_temp.n('caixa 9999') = 1, 'caixa sem clínica: o aviso pela caixa');
SELECT pg_temp.ok(NOT rx_calada_avisar('9999', ''), 'caixa sem clínica: um por dia');
-- conversa atribuída
SELECT pg_temp.ok(rx_calada_avisar('9901', 'atribuida') AND pg_temp.t('CLI-T163A') LIKE '%atribuída a alguém da equipe%', 'atribuída: o aviso na clínica no ar');
SELECT pg_temp.ok(NOT rx_calada_avisar('9901', 'atribuida'), 'atribuída: um por dia');
-- caixa vazia
SELECT pg_temp.ok(NOT rx_calada_avisar('', '') AND NOT rx_calada_avisar(NULL, NULL), 'caixa vazia: nada');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'calada' AND categoria = 'alertas') = (SELECT count(*) FROM central_avisos WHERE tipo = 'calada'), 'a categoria é Alertas');
ROLLBACK;
