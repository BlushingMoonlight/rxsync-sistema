-- Teste do sql/146 (DEC-307): o detalhe novo vai para o mesmo chamado, num banco LOCAL com instalacao/, sql/historico/ e
-- sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita. Dados inventados.
-- Confere: rx_chamado_juntar junta só no chamado aberto da conversa em que a equipe já foi avisada, avisado ou atualizado
-- nas últimas 12 horas (nunca a urgência, nem num chamado já urgente; nunca no ambiente de teste, nunca no resolvido,
-- nunca o mesmo texto duas vezes), atualiza a hora do chamado sem mexer no avisado_em e nunca dá erro;
-- rx_chamado_registrar junta o motivo (a urgência na frente), marca equipe_avisada só com p_equipe e o aviso que chegou;
-- o painel mostra o chamado juntado pela última atualização; o sql/128 (rx_arquivo_para_equipe) ainda chama com 8
-- parâmetros.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/10_chamado_juntar_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

INSERT INTO cadastro (cliente_id, status, ativo, nome_exibicao) VALUES ('jt-a', 'Ativo', 'SIM', 'Clínica Inventada A');

-- o primeiro pedido: grava com a equipe avisada
SELECT pg_temp.ok(rx_chamado_registrar('jt-a', 801, 1, false, '', '+55 47 99999-0003', 'Pede o atestado para a academia', true, true), 'primeiro pedido gravado');
SELECT pg_temp.ok((SELECT equipe_avisada AND motivo = 'Pede o atestado para a academia' AND telefone = '5547999990003' FROM atendimento_chamados WHERE conversa_id = 801), 'equipe_avisada = true, motivo e telefone');

-- o detalhe novo: junta, sem outra linha
SELECT pg_temp.ok((rx_chamado_juntar('jt-a', 801, false, 'O arquivo do atestado chegou em branco', false)->>'juntou')::boolean, 'detalhe juntado');
SELECT pg_temp.ok((SELECT count(*) FROM atendimento_chamados WHERE cliente_id = 'jt-a') = 1, 'uma linha só');
SELECT pg_temp.ok((SELECT motivo FROM atendimento_chamados WHERE conversa_id = 801) = 'Pede o atestado para a academia Também: O arquivo do atestado chegou em branco', 'os dois motivos juntos');
SELECT pg_temp.ok((rx_chamado_juntar('jt-a', 801, false, 'o arquivo do atestado chegou em branco', false)->>'juntou')::boolean, 'o mesmo texto de novo: junta');
SELECT pg_temp.ok((SELECT motivo FROM atendimento_chamados WHERE conversa_id = 801) = 'Pede o atestado para a academia Também: O arquivo do atestado chegou em branco', 'o mesmo texto não entra duas vezes');

-- a urgência nunca junta (a equipe precisa do aviso, sempre)
SELECT pg_temp.ok(NOT (rx_chamado_juntar('jt-a', 801, true, 'Falta de ar', false)->>'juntou')::boolean, 'urgência não é juntada');
SELECT pg_temp.ok(rx_chamado_registrar('jt-a', 801, 1, true, '', '', 'Falta de ar', true, true), 'urgência gravada depois do aviso');
SELECT pg_temp.ok((SELECT urgente AND motivo LIKE 'Falta de ar Também: Pede o atestado%' FROM atendimento_chamados WHERE conversa_id = 801), 'a urgência vem na frente do motivo');
SELECT pg_temp.ok(NOT (rx_chamado_juntar('jt-a', 801, true, 'Piorou', false)->>'juntou')::boolean, 'num chamado já urgente, a urgência nova também avisa (não junta)');
SELECT pg_temp.ok((rx_chamado_juntar('jt-a', 801, false, 'Quer saber o horário', false)->>'juntou')::boolean, 'o detalhe comum num chamado urgente junta');

-- o ambiente de teste, outra conversa, sem cliente: nunca junta
SELECT pg_temp.ok(NOT (rx_chamado_juntar('jt-a', 801, false, 'x', true)->>'juntou')::boolean, 'teste não junta');
SELECT pg_temp.ok(NOT (rx_chamado_juntar('jt-a', 802, false, 'x', false)->>'juntou')::boolean, 'outra conversa não junta');
SELECT pg_temp.ok(NOT (rx_chamado_juntar('', 801, false, 'x', false)->>'juntou')::boolean AND NOT (rx_chamado_juntar('jt-a', NULL, false, 'x', false)->>'juntou')::boolean, 'sem clínica ou sem conversa: não junta');

-- o arquivo (sql/128) abre o chamado sem aviso: o pedido seguinte não junta, avisa e marca
SELECT pg_temp.ok((rx_arquivo_para_equipe('jt-a', 803, 1, '', '5547999990004', false)->>'chamado')::boolean, 'o arquivo abre o chamado (8 parâmetros)');
SELECT pg_temp.ok((SELECT NOT equipe_avisada FROM atendimento_chamados WHERE conversa_id = 803), 'chamado do arquivo: equipe_avisada = false');
SELECT pg_temp.ok(NOT (rx_chamado_juntar('jt-a', 803, false, 'Quer falar com a recepção', false)->>'juntou')::boolean, 'pedido depois do arquivo não junta');
SELECT pg_temp.ok(rx_chamado_registrar('jt-a', 803, 1, false, '', '', 'Quer falar com a recepção', true, true), 'pedido depois do arquivo gravado');
SELECT pg_temp.ok((SELECT equipe_avisada AND motivo LIKE 'Mandou foto%Também: Quer falar com a recepção' FROM atendimento_chamados WHERE conversa_id = 803), 'depois do aviso: marcado e os motivos juntos');

-- o aviso que não chegou não marca
SELECT pg_temp.ok(rx_chamado_registrar('jt-a', 804, 1, false, '', '', 'Quer remarcar', false, true), 'aviso que não chegou gravado');
SELECT pg_temp.ok((SELECT NOT equipe_avisada FROM atendimento_chamados WHERE conversa_id = 804), 'aviso que não chegou: equipe_avisada = false');
SELECT pg_temp.ok(NOT (rx_chamado_juntar('jt-a', 804, false, 'x', false)->>'juntou')::boolean, 'sem aviso, não junta');

-- resolvido ou com mais de 48 horas: não junta
UPDATE atendimento_chamados SET resolvido_em = now() WHERE conversa_id = 803;
SELECT pg_temp.ok(NOT (rx_chamado_juntar('jt-a', 803, false, 'x', false)->>'juntou')::boolean, 'resolvido não junta');
-- o juntado atualiza a hora do chamado, não a do aviso; fora das 12 horas, não junta (avisa de novo)
UPDATE atendimento_chamados SET criado_em = now() - interval '47 hours', atualizado_em = now() - interval '11 hours',
       avisado_em = now() - interval '11 hours' WHERE conversa_id = 801;
SELECT pg_temp.ok((rx_chamado_juntar('jt-a', 801, false, 'Mais um detalhe', false)->>'juntou')::boolean, 'avisado há 11 horas: junta');
SELECT pg_temp.ok((SELECT atualizado_em > now() - interval '1 minute' AND avisado_em < now() - interval '10 hours' FROM atendimento_chamados WHERE conversa_id = 801), 'juntar muda o atualizado_em e não o avisado_em');
UPDATE atendimento_chamados SET criado_em = now() - interval '50 hours' WHERE conversa_id = 801;
SELECT pg_temp.ok((SELECT json_array_length(rx_chamados_painel('jt-a')) >= 1), 'o painel tem chamados');
SELECT pg_temp.ok((SELECT bool_or((e->>'motivo') LIKE '%Mais um detalhe%') FROM json_array_elements(rx_chamados_painel('jt-a')) e), 'criado há 50 horas, atualizado agora: continua em Hoje');
UPDATE atendimento_chamados SET atualizado_em = now() - interval '13 hours' WHERE conversa_id = 801;
SELECT pg_temp.ok(NOT (rx_chamado_juntar('jt-a', 801, false, 'x', false)->>'juntou')::boolean, 'atualizado há mais de 12 horas não junta (avisa de novo)');
UPDATE atendimento_chamados SET atualizado_em = now() - interval '49 hours' WHERE conversa_id = 801;
SELECT pg_temp.ok(NOT (SELECT COALESCE(bool_or((e->>'motivo') LIKE '%Mais um detalhe%'), false) FROM json_array_elements(rx_chamados_painel('jt-a')) e), 'atualizado há mais de 48 horas: sai de Hoje');
SELECT pg_temp.ok(rx_chamado_registrar('jt-a', 801, 1, false, '', '', 'Pedido novo', true, true), 'pedido depois das 48 horas gravado');
SELECT pg_temp.ok((SELECT count(*) FROM atendimento_chamados WHERE conversa_id = 801) = 2, 'depois das 48 horas, outra linha');

-- o motivo nunca passa de 600 letras
SELECT rx_chamado_registrar('jt-a', 805, 1, false, '', '', repeat('a', 300), true, true);
SELECT rx_chamado_juntar('jt-a', 805, false, repeat('b', 300), false);
SELECT rx_chamado_juntar('jt-a', 805, false, repeat('c', 300), false);
SELECT pg_temp.ok((SELECT length(motivo) = 600 FROM atendimento_chamados WHERE conversa_id = 805), 'motivo até 600 letras');

ROLLBACK;
