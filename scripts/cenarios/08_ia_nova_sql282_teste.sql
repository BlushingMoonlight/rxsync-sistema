-- Teste do sql/282 (DEC-492): os modelos novos da IA por chave, num banco LOCAL (o banco-modelo dos cenários serve). Tudo
-- roda numa transação desfeita no fim. Só clínicas inventadas.
-- Confere: desligadas, a resposta é a do sql/178, letra por letra; a ia_nova só pega a clínica interna, a Central e o
--   mini teste; a ia_nova_todas pega todas; desligar só a ia_nova volta tudo na chamada seguinte; a reserva; e o preço do modelo novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/08_ia_nova_sql282_teste.sql
BEGIN;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.cfg(p_chave text, p_valor text) RETURNS void LANGUAGE sql AS $$
  UPDATE central_config SET valor = p_valor WHERE chave = p_chave $$;
CREATE FUNCTION pg_temp.antes(p_cli text, p_origem text) RETURNS boolean LANGUAGE sql AS $$
  SELECT rx_ia_escolher(p_cli, p_origem) = jsonb_build_object('provedor', 'claude', 'modelo', 'claude-sonnet-5-5',
    'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false) $$;
CREATE FUNCTION pg_temp.nova(p_cli text, p_origem text) RETURNS boolean LANGUAGE sql AS $$
  SELECT rx_ia_escolher(p_cli, p_origem) = jsonb_build_object('provedor', 'claude', 'modelo', 'claude-sonnet-5-6',
    'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false, 'nova', true, 'openai', 'gpt-6-luna') $$;
INSERT INTO cadastro (cliente_id, nome_exibicao, status, ativo, interna) VALUES
  ('CLI-T282-C', 'Clínica T282 C', 'Ativo', 'SIM', 'NAO'), ('CLI-T282-I', 'Clínica T282 I', 'Ativo', 'SIM', 'SIM');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM central_config WHERE chave IN ('ia_nova', 'ia_nova_todas') AND valor = 'NAO' AND NOT so_por_sql),
  'as duas chaves nascem desligadas, e o Jean as muda na Central');
SELECT pg_temp.cfg('ia_claude_todas', 'SIM');
SELECT pg_temp.ok(pg_temp.antes('CLI-T282-C', '10') AND pg_temp.antes('CLI-T282-I', '13') AND pg_temp.antes('', '06')
  AND rx_ia_mini_teste_modelo() = 'gpt-5.6-luna', 'desligadas: tudo como antes');
SELECT pg_temp.cfg('ia_nova_todas', 'SIM');
SELECT pg_temp.ok(pg_temp.antes('CLI-T282-C', '10') AND pg_temp.antes('CLI-T282-I', '10') AND rx_ia_mini_teste_modelo() = 'gpt-5.6-luna',
  'só a ia_nova_todas, sem a ia_nova: tudo como antes');
SELECT pg_temp.cfg('ia_nova_todas', 'NAO');
SELECT pg_temp.cfg('ia_nova', 'SIM');
SELECT pg_temp.ok(pg_temp.antes('CLI-T282-C', '10') AND pg_temp.antes('CLI-T282-C', '13') AND pg_temp.antes('nao-existe', '10') AND pg_temp.antes(NULL, '10'),
  'ia_nova: a clínica de cliente (e a desconhecida) continua como antes');
SELECT pg_temp.ok(pg_temp.nova('CLI-T282-I', '10') AND pg_temp.nova('CLI-T282-I', '13') AND pg_temp.nova('', '06') AND rx_ia_mini_teste_modelo() = 'gpt-6-luna',
  'ia_nova: a clínica interna, a Central e o mini teste nos modelos novos');
SELECT pg_temp.cfg('ia_nova_todas', 'SIM');
SELECT pg_temp.ok(pg_temp.nova('CLI-T282-C', '10') AND pg_temp.nova('CLI-T282-C', '13'), 'ia_nova_todas: a clínica de cliente nos modelos novos');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T282-C', '99')->>'modelo' = 'gpt-5.6-luna' AND rx_ia_escolher('CLI-T282-C', NULL)->>'provedor' = 'openai',
  'origem desconhecida: a OpenAI de antes');
SELECT pg_temp.ok(rx_ia_reserva_ligar('credito'), 'a reserva liga');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T282-C', '10') = '{"provedor": "openai", "modelo": "gpt-6-luna", "esforco": "none", "reserva": true, "nova": true, "openai": "gpt-6-luna"}'::jsonb,
  'com a reserva, o GPT-6 Luna');
SELECT pg_temp.ok(rx_ia_reserva_desligar(), 'a reserva desliga');
SELECT pg_temp.cfg('ia_nova', 'NAO');
SELECT pg_temp.ok(pg_temp.antes('CLI-T282-C', '10') AND pg_temp.antes('CLI-T282-I', '10') AND rx_ia_mini_teste_modelo() = 'gpt-5.6-luna',
  'desligou só a ia_nova: tudo volta na chamada seguinte');
SELECT pg_temp.ok(rx_ia_preco('claude-sonnet-5-6', 'entrada') = 2 AND rx_ia_preco('claude-sonnet-5-6', 'saida') = 10
  AND rx_ia_preco('claude-sonnet-5-6', 'cache_leitura') = 0.1 AND rx_ia_preco('claude-sonnet-5-6', 'cache_escrita') = 2.5
  AND rx_ia_preco('gpt-6-luna', 'saida') = 0.5, 'os preços dos modelos novos');
ROLLBACK;
