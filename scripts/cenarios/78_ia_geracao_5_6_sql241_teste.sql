-- Teste do sql/241 (DEC-431): a IA da RXSync no Claude Sonnet 5.6, com o preço da geração 5.6 no custo do mês.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; clínicas e números inventados.
-- Confere: com a ia_claude_todas ligada, o 10, o 13 e a Central (06) vão ao claude-sonnet-5-6 com os esforços de antes;
-- desligada, e com a reserva ligada, a OpenAI de sempre; o Sonnet 5.6 e o Opus 5.6 têm os 4 preços (os mesmos da 5.5) e
-- não caem em "sem preço"; o Sonnet 5.5 segue com preço (as linhas de antes da troca).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/78_ia_geracao_5_6_sql241_teste.sql
BEGIN;
SET client_min_messages = warning;
DELETE FROM ia_uso;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.cfg(p_chave text, p_valor text) RETURNS void LANGUAGE sql AS $$
  UPDATE central_config SET valor = p_valor WHERE chave = p_chave $$;
CREATE FUNCTION pg_temp.reg(p text) RETURNS boolean LANGUAGE sql AS $$ SELECT rx_ia_uso_registrar(p::jsonb) $$;

INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos, interna) VALUES
  ('CLI-T241-A', 'a@clinica-t241.test', 'Clínica T241 A', 'Ativo', 'SIM', 'contratado', '2026-12-v14', 'NAO');

-- 1) quem responde
SELECT pg_temp.ok(rx_ia_escolher('CLI-T241-A', '10')->>'provedor' = 'openai', 'as chaves desligadas: a OpenAI, como antes');
SELECT pg_temp.cfg('ia_claude_todas', 'SIM');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T241-A', '10') = '{"provedor": "claude", "modelo": "claude-sonnet-5-6", "esforco": "low", "reserva": false}'::jsonb
    AND rx_ia_escolher('CLI-T241-A', '13') = '{"provedor": "claude", "modelo": "claude-sonnet-5-6", "esforco": "low", "reserva": false}'::jsonb
    AND rx_ia_escolher('', '06') = '{"provedor": "claude", "modelo": "claude-sonnet-5-6", "esforco": "medium", "reserva": false}'::jsonb,
  'ligada: o Sonnet 5.6 no 10 e no 13 (esforço baixo) e na Central (médio)');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T241-A', '99')->>'provedor' = 'openai', 'origem desconhecida: a OpenAI');

-- 2) o preço da geração 5.6
SELECT pg_temp.ok(rx_ia_preco('claude-sonnet-5-6', 'entrada') = 2 AND rx_ia_preco('claude-sonnet-5-6', 'saida') = 10
    AND rx_ia_preco('claude-sonnet-5-6', 'cache_leitura') = 0.1 AND rx_ia_preco('claude-sonnet-5-6', 'cache_escrita') = 2.5,
  'o Sonnet 5.6: 2; 10; 0,10; 2,50');
SELECT pg_temp.ok(rx_ia_preco('claude-opus-5-6', 'entrada') = 4 AND rx_ia_preco('claude-opus-5-6', 'saida') = 20
    AND rx_ia_preco('claude-opus-5-6', 'cache_leitura') = 0.2 AND rx_ia_preco('claude-opus-5-6', 'cache_escrita') = 5,
  'o Opus 5.6: 4; 20; 0,20; 5');
SELECT pg_temp.ok(rx_ia_preco('claude-sonnet-5-5', 'entrada') = 2, 'o Sonnet 5.5 segue com preço');

-- 1 milhão de cada no Sonnet 5.6 (US$ 14,60), 1 milhão de entrada e de saída no Opus 5.6 (US$ 24) e 1 milhão de saída no
-- Sonnet 5.5 (US$ 10): US$ 48,60, nenhum sem preço
SELECT pg_temp.reg('{"origem":"10","provedor":"claude","modelo":"claude-sonnet-5-6","ok":true,"entrada":1000000,"saida":1000000,"cache_leitura":1000000,"cache_escrita":1000000}');
SELECT pg_temp.reg('{"origem":"06","provedor":"claude","modelo":"claude-opus-5-6","ok":true,"entrada":1000000,"saida":1000000}');
SELECT pg_temp.reg('{"origem":"13","provedor":"claude","modelo":"claude-sonnet-5-5","ok":true,"saida":1000000}');
SELECT pg_temp.ok((rx_ia_custo_mes()->>'total_dolares')::numeric = 48.60, 'o custo do mês com a geração 5.6 e a 5.5');
SELECT pg_temp.ok(rx_ia_custo_mes()->'sem_preco' = '[]'::jsonb, 'nenhum modelo sem preço');

-- 3) a reserva: quem iria ao Claude vai à OpenAI, marcado
SELECT pg_temp.ok(rx_ia_reserva_ligar('credito'), 'a reserva liga (crédito do Claude acabado)');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T241-A', '10') = '{"provedor": "openai", "modelo": "gpt-5.6-luna", "esforco": "none", "reserva": true}'::jsonb,
  'com a reserva ligada: a OpenAI, marcada "reserva"');
ROLLBACK;
