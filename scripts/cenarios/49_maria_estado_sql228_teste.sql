-- Teste do sql/228 (DEC-415): as travas do limite da consulta do estado pela Maria (a rx_maria_estado_pedido do sql/225,
-- o workflow 49). Duas chamadas ao mesmo tempo, de duas conexões ao mesmo banco (a segunda pelo dblink), não passam
-- juntas. Roda num banco LOCAL descartável (a cópia do banco-modelo que o rodar_testes.mjs cria para cada teste avulso):
-- os dados ficam gravados de verdade (a segunda conexão só vê o que já foi gravado), e o banco é apagado depois. Só
-- clínicas inventadas.
-- Confere:
--   1) a mesma clínica, duas chamadas juntas: a segunda espera a primeira terminar e recebe 429 (1 a cada 10 segundos);
--      sem a trava, as duas recebiam 200;
--   2) o limite geral, com 59 chamadas no último minuto e duas juntas de clínicas diferentes: a segunda espera e recebe
--      429 (60 por minuto); sem a trava, as duas passavam (61 no minuto);
--   3) o contrato não mudou: a chave errada não pega trava (responde 401 na hora, mesmo com a trava do limite ocupada);
--      a chamada certa sozinha continua 200, e o corpo do 429 é o mesmo de antes.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco descartável> -f scripts/cenarios/49_maria_estado_sql228_teste.sql
SET client_min_messages = warning;
CREATE EXTENSION IF NOT EXISTS dblink;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;

-- Ponto de partida (gravado: a outra conexão precisa ver): ligado, a chave de leitura, três clínicas inventadas que a
-- Maria conhece, o registro vazio.
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
UPDATE central_config SET valor = 'SIM' WHERE chave = 'maria_estado';
DELETE FROM config_segredos WHERE nome IN ('maria_saida_chave_sha256', 'maria_estado_chave_sha256');
DELETE FROM maria_saida; DELETE FROM maria_bloqueados; DELETE FROM maria_estado_registro;
INSERT INTO cadastro (cliente_id, status, modalidade, plano, ativo, data_golive, telefone)
SELECT 'CLI-T228-' || x, 'Ativo', 'contratado', 'Gestao', 'SIM', to_char(current_date - 30, 'YYYY-MM-DD'), '4890000228' || n
  FROM (VALUES ('A', 1), ('B', 2), ('C', 3)) v(x, n);
INSERT INTO maria_saida (tipo, ref_externa, criado_em) SELECT 'cliente.golive', 'CLI-T228-' || x, now() - interval '5 days' FROM unnest(ARRAY['A', 'B', 'C']) x;
CREATE TABLE t228_chave AS SELECT rx_maria_estado_chave_nova() AS leitura;
CREATE FUNCTION pg_temp.corpo(p_ref text) RETURNS text LANGUAGE sql AS $$
  SELECT format('SELECT rx_maria_estado_pedido(%L, %L::jsonb)::text', (SELECT leitura FROM t228_chave), jsonb_build_object('tipo', 'clinica', 'ref', p_ref)) $$;
SELECT dblink_connect('outra', 'dbname=' || current_database() || ' user=' || current_user);

-- 1) a mesma clínica, duas chamadas juntas
BEGIN;
CREATE TEMP TABLE t_1 AS SELECT rx_maria_estado_pedido((SELECT leitura FROM t228_chave), '{"tipo": "clinica", "ref": "CLI-T228-A"}') AS r;
SELECT dblink_send_query('outra', pg_temp.corpo('CLI-T228-A'));
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 1, 'a mesma clínica: a segunda chamada espera a primeira (a trava)');
COMMIT;
SELECT pg_temp.ok((SELECT (r->>'codigo')::int = 200 FROM t_1), 'a mesma clínica: a primeira recebe 200');
SELECT pg_temp.ok((SELECT r::jsonb = '{"codigo": 429, "corpo": {"erro": "limite", "tente_depois_s": 10}}'
                     FROM dblink_get_result('outra') AS x(r text)), 'a mesma clínica: a segunda recebe 429 (1 a cada 10 segundos), com o corpo de antes');
SELECT * FROM dblink_get_result('outra') AS x(r text);
SELECT pg_temp.ok((SELECT count(*) FROM maria_estado_registro WHERE ref_externa = 'CLI-T228-A' AND resultado = 200) = 1, 'a mesma clínica: um 200 só no registro');

-- 2) o limite geral: 59 no último minuto e duas juntas, de clínicas diferentes
DELETE FROM maria_estado_registro;
INSERT INTO maria_estado_registro (tipo, ref_externa, resultado) SELECT 'clinica', 'CLI-T228-Z' || g, 404 FROM generate_series(1, 59) g;
BEGIN;
CREATE TEMP TABLE t_2 AS SELECT rx_maria_estado_pedido((SELECT leitura FROM t228_chave), '{"tipo": "clinica", "ref": "CLI-T228-B"}') AS r;
SELECT dblink_send_query('outra', pg_temp.corpo('CLI-T228-C'));
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 1, 'o limite geral: a segunda chamada (outra clínica) espera a primeira (a trava)');
COMMIT;
SELECT pg_temp.ok((SELECT (r->>'codigo')::int = 200 FROM t_2), 'o limite geral: a 60ª chamada do minuto recebe 200');
SELECT pg_temp.ok((SELECT r::jsonb = '{"codigo": 429, "corpo": {"erro": "limite", "tente_depois_s": 60}}'
                     FROM dblink_get_result('outra') AS x(r text)), 'o limite geral: a 61ª recebe 429, com o corpo de antes');
SELECT * FROM dblink_get_result('outra') AS x(r text);
SELECT pg_temp.ok((SELECT count(*) FROM maria_estado_registro WHERE chamado_em > now() - interval '1 minute' AND resultado <> 429) = 60,
                  'o limite geral: nunca mais de 60 passam no minuto');

-- 3) a chave errada não pega trava: com a trava do limite ocupada, ela responde 401 na hora
DELETE FROM maria_estado_registro;
BEGIN;
SELECT pg_advisory_xact_lock(hashtext('rx_maria_estado|limite'));
SELECT dblink_send_query('outra', format('SELECT rx_maria_estado_pedido(%L, %L::jsonb)::text', repeat('x', 64), '{"tipo": "clinica", "ref": "CLI-T228-C"}'));
SELECT pg_sleep(1);
SELECT pg_temp.ok(dblink_is_busy('outra') = 0, 'a chave errada não espera a trava');
SELECT pg_temp.ok((SELECT r::jsonb = '{"codigo": 401, "corpo": {"erro": "chave"}}' FROM dblink_get_result('outra') AS x(r text)), 'a chave errada: 401, como antes');
SELECT * FROM dblink_get_result('outra') AS x(r text);
COMMIT;
SELECT pg_temp.ok((rx_maria_estado_pedido((SELECT leitura FROM t228_chave), '{"tipo": "clinica", "ref": "CLI-T228-C"}')->>'codigo')::int = 200,
                  'a chamada certa sozinha: 200, como antes');

SELECT dblink_disconnect('outra');
