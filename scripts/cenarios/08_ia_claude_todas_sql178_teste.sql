-- Teste do sql/178 (DEC-332): todas as clínicas no Claude com a ia_claude_todas, sem esperar os Termos v14, e a OpenAI
-- de reserva, num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo
-- roda numa transação desfeita no fim. Só clínicas inventadas.
-- Confere:
--   1) as duas chaves desligadas: a clínica sem o aceite da v14 fica na OpenAI (como antes);
--   2) a ia_claude_todas ligada: a clínica sem o aceite da v14 (na v12, sem aviso; só com a v13; no último dia do aviso)
--      e a que aceitou vão ao Claude, no 10 e no 13, com o esforço baixo; a Central (06) também, com o médio; origem
--      desconhecida, a OpenAI;
--   3) com ela desligada e só a ia_claude_interna: a clínica comum fica na OpenAI e a interna no Claude (como antes);
--   4) a reserva: ligada, a clínica sem o aceite vai à OpenAI marcada "reserva": true; desligada, volta ao Claude;
--   5) a descrição da chave diz que ela vale para todas na hora, e o valor nasce desligado.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/08_ia_claude_todas_sql178_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.hoje() RETURNS date LANGUAGE sql AS $$ SELECT (now() AT TIME ZONE 'America/Sao_Paulo')::date $$;
CREATE FUNCTION pg_temp.cfg(p_chave text, p_valor text) RETURNS void LANGUAGE sql AS $$
  UPDATE central_config SET valor = p_valor WHERE chave = p_chave $$;
CREATE FUNCTION pg_temp.prov(p_cli text, p_origem text) RETURNS text LANGUAGE sql AS $$
  SELECT rx_ia_escolher(p_cli, p_origem)->>'provedor' $$;

-- As clínicas inventadas: N (na v12, sem aviso, sem aceite da v14), T (aceitou só a v13), P (aviso da v14 que vence
-- hoje: ainda não vale), A (aceitou a v14), I (interna, na v12).
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos, interna) VALUES
  ('CLI-T178-N', 'n@clinica-t178.test', 'Clínica T178 N', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO'),
  ('CLI-T178-T', 't@clinica-t178.test', 'Clínica T178 T', 'Ativo', 'SIM', 'contratado', '2026-12-v13', 'NAO'),
  ('CLI-T178-P', 'p@clinica-t178.test', 'Clínica T178 P', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO'),
  ('CLI-T178-A', 'a@clinica-t178.test', 'Clínica T178 A', 'Ativo', 'SIM', 'contratado', '2026-12-v14', 'NAO'),
  ('CLI-T178-I', 'i@clinica-t178.test', 'Clínica T178 I', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'SIM');
INSERT INTO termos_avisos (cliente_id, versao, email, versao_antes, enviado_em, vale_em, resend_id) VALUES
  ('CLI-T178-P', '2026-12-v14', 'p@clinica-t178.test', '2026-12-v12', now() - interval '30 days', pg_temp.hoje(), 'resend-t178-p');
SELECT pg_temp.ok(NOT rx_ia_claude_termos_ok('CLI-T178-N') AND NOT rx_ia_claude_termos_ok('CLI-T178-T') AND NOT rx_ia_claude_termos_ok('CLI-T178-P'),
  'as clínicas N, T e P não têm os Termos v14 valendo');

-- 1) As duas chaves desligadas.
SELECT pg_temp.ok((SELECT count(*) = 2 FROM central_config WHERE chave IN ('ia_claude_interna', 'ia_claude_todas') AND valor = 'NAO'),
  'as duas chaves nascem desligadas');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T178-N', '10') = '{"provedor": "openai", "modelo": "gpt-5.6-luna", "esforco": "none", "reserva": false}'::jsonb
    AND pg_temp.prov('CLI-T178-A', '13') = 'openai' AND pg_temp.prov('', '06') = 'openai',
  'desligadas: a clínica sem o aceite da v14 (e todas) na OpenAI, como antes');

-- 2) A ia_claude_todas ligada.
SELECT pg_temp.cfg('ia_claude_todas', 'SIM');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T178-N', '10') = '{"provedor": "claude", "modelo": "claude-sonnet-5-5", "esforco": "low", "reserva": false}'::jsonb
    AND rx_ia_escolher('CLI-T178-N', '13') = '{"provedor": "claude", "modelo": "claude-sonnet-5-5", "esforco": "low", "reserva": false}'::jsonb,
  'ligada: a clínica sem o aceite da v14 cai no Claude (10 e 13, esforço baixo)');
SELECT pg_temp.ok(pg_temp.prov('CLI-T178-T', '10') = 'claude' AND pg_temp.prov('CLI-T178-P', '13') = 'claude'
    AND pg_temp.prov('CLI-T178-A', '10') = 'claude' AND pg_temp.prov('CLI-T178-I', '10') = 'claude',
  'ligada: só com a v13, no último dia do aviso, com o aceite e a interna, todas no Claude');
SELECT pg_temp.ok(rx_ia_escolher('', '06') = '{"provedor": "claude", "modelo": "claude-sonnet-5-5", "esforco": "medium", "reserva": false}'::jsonb,
  'ligada: a Central (06) no Claude, esforço médio');
SELECT pg_temp.ok(pg_temp.prov('CLI-T178-N', '99') = 'openai' AND pg_temp.prov('CLI-T178-N', NULL) = 'openai', 'origem desconhecida: a OpenAI');

-- 3) Desligada, só a interna: como antes.
SELECT pg_temp.cfg('ia_claude_todas', 'NAO');
SELECT pg_temp.cfg('ia_claude_interna', 'SIM');
SELECT pg_temp.ok(pg_temp.prov('CLI-T178-N', '10') = 'openai' AND pg_temp.prov('CLI-T178-A', '13') = 'openai' AND pg_temp.prov('CLI-T178-I', '10') = 'claude',
  'sem a ia_claude_todas: a clínica comum (com ou sem o aceite) na OpenAI, a interna no Claude');
SELECT pg_temp.cfg('ia_claude_interna', 'NAO');

-- 4) A reserva OpenAI continua. Uma chamada por comando: a ordem dentro de um AND não é garantida.
SELECT pg_temp.cfg('ia_claude_todas', 'SIM');
SELECT pg_temp.ok(rx_ia_reserva_ligar('credito'), 'a reserva liga (crédito do Claude acabado)');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T178-N', '10') = '{"provedor": "openai", "modelo": "gpt-5.6-luna", "esforco": "none", "reserva": true}'::jsonb,
  'com a reserva ligada, a clínica sem o aceite vai à OpenAI, marcada como reserva');
SELECT pg_temp.ok(rx_ia_escolher('', '06')->>'provedor' = 'openai' AND (rx_ia_escolher('', '06')->>'reserva')::boolean,
  'com a reserva, a Central também vai à OpenAI');
SELECT pg_temp.ok(rx_ia_reserva_desligar(), 'a reserva desliga');
SELECT pg_temp.ok(pg_temp.prov('CLI-T178-N', '10') = 'claude', 'sem a reserva, a clínica volta ao Claude');

-- 5) A descrição da chave.
SELECT pg_temp.ok((SELECT descricao LIKE '%DEC-332%' AND descricao LIKE '%sem esperar o aceite dos Termos v14%' FROM central_config WHERE chave = 'ia_claude_todas'),
  'a descrição da chave diz que vale para todas na hora');

ROLLBACK;
