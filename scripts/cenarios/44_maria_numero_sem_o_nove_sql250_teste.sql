-- Teste do sql/250 (DEC-448): o número da assistente e o de quem pediu para parar, com ou sem o 9. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados. Tudo numa transação desfeita no fim; os dados são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_maria_numero_sem_o_nove_sql250_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM maria_saida; DELETE FROM maria_bloqueados;
INSERT INTO config_segredos (nome, valor) VALUES ('maria_bloqueio_segredo', repeat('s', 40)) ON CONFLICT (nome) DO NOTHING;
UPDATE central_config SET valor = 'onboarding.parado,cliente.golive' WHERE chave = 'maria_eventos';
INSERT INTO cadastro (cliente_id, status, telefone, dono_whatsapp, numero_whatsapp, email, data_aceite, interna)
VALUES ('CLI-T250-A', 'Em implantação', '(48) 98412-5101', '', '554884125101', 'a@exemplo.test', '2026-01-10 10:00', ''),        -- a assistente sem o 9
       ('CLI-T250-B', 'Em implantação', '4884125111', '', '5548984125111', 'b@exemplo.test', '2026-01-10 10:00', ''),              -- a conta sem o 9
       ('CLI-T250-C', 'Em implantação', '47984125121', '', '554884125121', 'c@exemplo.test', '2026-01-10 10:00', ''),              -- outro DDD, o mesmo final
       ('CLI-T250-D', 'Em implantação', '48984125131', '4884125131', '5548984125131', 'd@exemplo.test', '2026-01-10 10:00', ''),   -- o dono também é o da assistente, sem o 9
       ('CLI-T250-E', 'Em implantação', '48984125141', '48984125142', '554884125141', 'e@exemplo.test', '2026-01-10 10:00', ''),   -- o dono tem outro
       ('CLI-T250-F', 'Em implantação', '48984125151', '', '', 'f@exemplo.test', '2026-01-10 10:00', '');                          -- ainda sem o número da assistente
SELECT pg_temp.ok(rx_maria_telefone_dono('CLI-T250-A') IS NULL, 'a assistente gravada sem o 9 é o mesmo número da conta');
SELECT pg_temp.ok(rx_maria_telefone_dono('CLI-T250-B') IS NULL, 'a conta sem o 9 é o mesmo número da assistente');
SELECT pg_temp.ok(rx_maria_telefone_dono('CLI-T250-C') = '5547984125121', 'DDD diferente com o mesmo final é outro número');
SELECT pg_temp.ok(rx_maria_telefone_dono('CLI-T250-D') IS NULL, 'nem pelo WhatsApp do dono, nem pelo da conta');
SELECT pg_temp.ok(rx_maria_telefone_dono('CLI-T250-E') = '5548984125142', 'o dono com outro número continua recebendo');
SELECT pg_temp.ok(rx_maria_telefone_dono('CLI-T250-F') = '5548984125151', 'sem o número da assistente, vale o da conta');

-- O onboarding.parado, que está ligado: não vai ao número da assistente; ao outro, vai.
SELECT pg_temp.ok(rx_maria_evento_cliente('onboarding.parado', 'CLI-T250-A', 'x', '{}') IS NULL, 'o onboarding.parado não vai ao número da assistente sem o 9');
SELECT pg_temp.ok(rx_maria_evento_cliente('onboarding.parado', 'CLI-T250-C', 'x', '{}') IS NOT NULL, 'e vai ao de outro DDD');
SELECT rx_maria_evento_cliente('cliente.golive', 'CLI-T250-A', 'x', '{}');
SELECT pg_temp.ok((SELECT corpo->'pessoa' = '{"nome": null, "telefone": null, "email": null}' FROM maria_saida WHERE tipo = 'cliente.golive' AND ref_externa = 'CLI-T250-A'), 'o aviso do teste vai só com o código');

-- Quem pediu para parar.
SELECT pg_temp.ok(rx_maria_telefone_formas('48984125161') = ARRAY['5548984125161', '554884125161'] AND rx_maria_telefone_formas('554884125161') = ARRAY['554884125161', '5548984125161'], 'as duas formas do celular');
SELECT pg_temp.ok(rx_maria_telefone_formas('4832225161') = ARRAY['554832225161'], 'o fixo tem uma forma só');
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('telefone', rx_maria_telefone_sha('48984125161'), 'pare'), ('telefone', rx_maria_telefone_sha('4884125171'), 'pare');
SELECT pg_temp.ok(rx_maria_bloqueado('', '554884125161') AND rx_maria_bloqueado('', '48984125161'), 'parou com o 9: vale sem o 9');
SELECT pg_temp.ok(rx_maria_bloqueado('', '5548984125171') AND rx_maria_bloqueado('', '4884125171'), 'parou sem o 9: vale com o 9');
SELECT pg_temp.ok(NOT rx_maria_bloqueado('', '47984125161') AND NOT rx_maria_bloqueado('', '48984125162') AND NOT rx_maria_bloqueado('', '') AND NOT rx_maria_bloqueado(NULL, NULL), 'outro DDD, outro número ou nenhum: não');

-- O pessoa.saiu tira da fila o que ia à mesma pessoa na outra forma.
DELETE FROM maria_saida; DELETE FROM maria_bloqueados;
CREATE TEMP TABLE t_chave AS SELECT rx_maria_saida_chave_nova() AS k;
INSERT INTO maria_saida (tipo, ref_externa, corpo) VALUES ('mini_teste.concluido', 't250-1', '{"pessoa": {"telefone": "554884125151"}}'), ('mini_teste.concluido', 't250-2', '{"pessoa": {"telefone": "5547984125151"}}');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), jsonb_build_object('versao', 1, 'evento_id', gen_random_uuid()::text, 'tipo', 'pessoa.saiu', 'ocorrido_em', '2026-01-12T10:00:00-03:00',
  'ref_externa', 'CLI-T250-F', 'pessoa', jsonb_build_object('telefone_hmac', repeat('a', 64)), 'dados', '{"motivo": "pare"}'::jsonb))->>'codigo')::int = 202, 'o pessoa.saiu é aceito');
SELECT pg_temp.ok((SELECT estado = 'saiu' AND corpo IS NULL FROM maria_saida WHERE ref_externa = 't250-1'), 'o aviso na fila com o mesmo número sem o 9 sai');
SELECT pg_temp.ok((SELECT estado = 'pendente' FROM maria_saida WHERE ref_externa = 't250-2'), 'o de outro DDD fica');
ROLLBACK;
