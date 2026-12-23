-- Teste do sql/074 (P4 da #203): o chamado sai sozinho quando a equipe responde, e a hora em que a assistente volta, num
-- banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita.
-- Confere: rx_pausa_minutos faz a mesma conta do workflow 10; rx_chamado_respondido fecha só o chamado aberto da conversa
-- (e da conta), marca resolvido_pela_resposta e nunca dá erro; rx_chamados_painel devolve volta_em pela pausa da clínica
-- (vazio no pedido com a pausa desligada e no aviso que não chegou; 2 horas na urgência com a pausa desligada).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/10_chamado_resposta_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- a pausa: a mesma conta do 10
SELECT pg_temp.ok(rx_pausa_minutos('') = 120, 'vazio = 2 horas');
SELECT pg_temp.ok(rx_pausa_minutos(NULL) = 120, 'nulo = 2 horas');
SELECT pg_temp.ok(rx_pausa_minutos('10m') = 10, '"10m" = 10 minutos');
SELECT pg_temp.ok(rx_pausa_minutos('4') = 240, '"4" = 4 horas');
SELECT pg_temp.ok(rx_pausa_minutos('1,5') = 90, '"1,5" = 1 hora e meia');
SELECT pg_temp.ok(rx_pausa_minutos('100') = 4320, 'no máximo 72 horas');
SELECT pg_temp.ok(rx_pausa_minutos('9999m') = 4320, 'no máximo 4.320 minutos');
SELECT pg_temp.ok(rx_pausa_minutos('nao') IS NULL AND rx_pausa_minutos('Não') IS NULL AND rx_pausa_minutos('0') IS NULL, '"nao" e "0" = não pausa');
SELECT pg_temp.ok(rx_pausa_minutos('qualquer') = 120, 'texto estranho = 2 horas');

INSERT INTO cadastro (cliente_id, status, ativo, nome_exibicao, pausa_humano_horas) VALUES
  ('ch-a', 'Ativo', 'SIM', 'Clínica A', '30m'), ('ch-b', 'Ativo', 'SIM', 'Clínica B', 'nao');
INSERT INTO atendimento_chamados (cliente_id, conversa_id, conta_id, urgente, aviso_enviado, equipe_avisada, atualizado_em) VALUES
  ('ch-a', 7001, 1, false, true, true, now() - interval '10 minutes'),
  ('ch-a', 7002, 1, false, false, false, now()),
  ('ch-b', 7003, 1, false, true, true, now()),
  ('ch-b', 7004, 1, true, true, true, now()),
  ('ch-b', 7001, 2, false, true, true, now());

-- a hora em que a assistente volta
SELECT pg_temp.ok((SELECT (e->>'volta_em')::timestamptz FROM json_array_elements(rx_chamados_painel('ch-a')) e WHERE e->>'motivo' = '' AND (e->>'aviso_enviado')::boolean)
  BETWEEN now() + interval '19 minutes' AND now() + interval '21 minutes', 'pausa de 30 minutos: volta 30 minutos depois do acionamento');
SELECT pg_temp.ok((SELECT count(*) FROM json_array_elements(rx_chamados_painel('ch-a')) e WHERE NOT (e->>'aviso_enviado')::boolean AND e->>'volta_em' IS NULL) = 1,
  'aviso que não chegou: ela não parou (volta_em vazio)');
SELECT pg_temp.ok((SELECT count(*) FROM json_array_elements(rx_chamados_painel('ch-b')) e WHERE NOT (e->>'urgente')::boolean AND e->>'volta_em' IS NULL) = 2,
  'pausa desligada num pedido: ela não parou');
SELECT pg_temp.ok((SELECT (e->>'volta_em')::timestamptz FROM json_array_elements(rx_chamados_painel('ch-b')) e WHERE (e->>'urgente')::boolean)
  BETWEEN now() + interval '119 minutes' AND now() + interval '121 minutes', 'pausa desligada na urgência: 2 horas');

-- a equipe respondeu na conversa 7001 da conta 1: só esse chamado sai
SELECT pg_temp.ok(rx_chamado_respondido(1, 7001) = 1, 'fecha um chamado');
SELECT pg_temp.ok((SELECT resolvido_em IS NOT NULL AND resolvido_pela_resposta AND resolvido_por IS NULL FROM atendimento_chamados WHERE conversa_id = 7001 AND conta_id = 1),
  'fechado, marcado como pela resposta da equipe');
SELECT pg_temp.ok((SELECT resolvido_em IS NULL FROM atendimento_chamados WHERE conversa_id = 7001 AND conta_id = 2), 'a mesma conversa em outra conta continua aberta');
SELECT pg_temp.ok((SELECT count(*) FROM atendimento_chamados WHERE resolvido_em IS NULL) = 4, 'os outros continuam abertos');
SELECT pg_temp.ok(json_array_length(rx_chamados_painel('ch-a')) = 1, 'some do painel');
SELECT pg_temp.ok(rx_chamado_respondido(1, 7001) = 0, 'de novo: nada a fechar');
SELECT pg_temp.ok(rx_chamado_respondido(1, NULL) = 0, 'sem conversa: nada');
SELECT pg_temp.ok(rx_chamado_respondido(NULL, 7003) = 1, 'conta vazia = conta 1');

ROLLBACK;
