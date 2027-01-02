-- Teste do sql/364 (DEC-604), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve).
-- Tudo roda numa transação desfeita no fim. Confere os três sinais, quem fica de fora e as duas telas da Central.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_clinica_parando_sql364_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql
\i scripts/cenarios/04_clientes_dados.sql
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.marcar(p_de int, p_quantas int, p_servico text DEFAULT 'Consulta') RETURNS void LANGUAGE sql AS $$
  INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, criado_por, criado_em)
  SELECT 'CLI-TESTE-PAGO', 'Paciente Exemplo', '5548900000000', p_servico, t, t + interval '20 minutes', 'manual', now() - make_interval(days => p_de)
    FROM (SELECT date_trunc('day', now()) + interval '60 days' + make_interval(hours => 9) + make_interval(days => p_de, mins => 30 * n) AS t FROM generate_series(1, p_quantas) n) x $$;
CREATE FUNCTION pg_temp.hoje() RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM jsonb_array_elements(rx_central_tela_inicio() #> '{pendencias,clinicas_parando}') x WHERE x->>'cliente_id' = 'CLI-TESTE-PAGO' $$;

UPDATE cadastro SET status = 'Ativo', ativo = 'SIM', data_aceite = '01/01/2026, 10:00:00', data_golive = to_char(rx_central_hoje() - 60, 'YYYY-MM-DD'), cliente_desde = rx_central_hoje() - 60 WHERE cliente_id = 'CLI-TESTE-PAGO';
SELECT pg_temp.ok((SELECT rx_clinica_coluna(c) = 'ativo' FROM cadastro c WHERE cliente_id = 'CLI-TESTE-PAGO'), 'a clínica do teste é cliente, no ar');
SELECT pg_temp.ok((rx_clinica_sinais('CLI-TESTE-PAGO')->>'sem_entrar')::boolean AND rx_clinica_sinais('CLI-TESTE-PAGO')->'entrou_em' = 'null', 'nunca entrou: é sinal, sem data inventada');
INSERT INTO painel_registro (evento, cliente_id, quando) VALUES ('entrada', 'CLI-TESTE-PAGO', now() - interval '20 days'), ('entrada_errada', 'CLI-TESTE-PAGO', now());
SELECT pg_temp.ok((pg_temp.hoje()->>'dias_sem_entrar')::int = 20, 'Hoje: 20 dias sem entrar (a entrada errada não conta)');
INSERT INTO painel_registro (evento, cliente_id, quando) VALUES ('entrada', 'CLI-TESTE-PAGO', now() - interval '2 days');
SELECT pg_temp.ok(pg_temp.hoje() IS NULL, 'entrou há 2 dias e sem queda: sai de Hoje');
SELECT pg_temp.marcar(20, 5); SELECT pg_temp.marcar(3, 1);
SELECT pg_temp.ok(pg_temp.hoje() IS NULL, '5 antes e 1 agora: pouco para dizer que caiu');
SELECT pg_temp.marcar(21, 3);
SELECT pg_temp.ok((pg_temp.hoje()->>'consultas_cairam')::boolean AND (pg_temp.hoje()->>'consultas')::int = 1 AND (pg_temp.hoje()->>'consultas_antes')::int = 8, '8 antes e 1 agora: caíram');
SELECT pg_temp.marcar(4, 4, 'BLOQUEIO');
SELECT pg_temp.ok((pg_temp.hoje()->>'consultas')::int = 1, 'bloqueio da agenda não é consulta');
SELECT pg_temp.marcar(5, 4);
SELECT pg_temp.ok(pg_temp.hoje() IS NULL, '8 antes e 5 agora: não é metade, sai de Hoje');
INSERT INTO central_whatsapp (cliente_id, estado, desde) VALUES ('CLI-TESTE-PAGO', 'close', now() - interval '3 hours') ON CONFLICT (cliente_id) DO UPDATE SET estado = 'close', desde = EXCLUDED.desde;
SELECT pg_temp.ok((rx_central_tela_cliente('CLI-TESTE-PAGO') #>> '{cliente,sinais,whatsapp_fora_desde}') IS NOT NULL AND pg_temp.hoje() IS NULL, 'a ficha mostra o WhatsApp fora; Hoje não repete');
SELECT pg_temp.ok(rx_central_tela_cliente('CLI-TESTE-GES') #> '{cliente,sinais}' = 'null' AND rx_central_tela_cliente('CLI-TESTE-GES') #> '{cliente,coluna}' IS NOT NULL, 'em teste: sem sinais, e o resto da ficha como antes');
UPDATE cadastro SET data_golive = to_char(rx_central_hoje() - 5, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-TESTE-PAGO';
SELECT pg_temp.ok(rx_clinica_sinais('CLI-TESTE-PAGO') IS NULL, 'no ar há 5 dias: ainda não');
UPDATE cadastro SET data_golive = to_char(rx_central_hoje() - 60, 'YYYY-MM-DD'), interna = 'SIM' WHERE cliente_id = 'CLI-TESTE-PAGO';
SELECT pg_temp.ok(rx_clinica_sinais('CLI-TESTE-PAGO') IS NULL, 'clínica interna: fora');
SELECT pg_temp.ok(rx_clinica_sinais('CLI-NAO-EXISTE') IS NULL AND rx_central_tela_inicio() #> '{pendencias,whatsapp_fora}' IS NOT NULL, 'clínica que não existe: nada; as outras linhas de Hoje continuam');
ROLLBACK;
