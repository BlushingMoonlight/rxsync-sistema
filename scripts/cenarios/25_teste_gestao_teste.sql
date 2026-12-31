-- Teste do sql/068 (DEC-166): o teste grátis novo libera o Gestão pela rx_recursos, num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: o teste novo no Essencial libera os recursos do Gestão e o limite de 2.000 nas informações extras, nunca o
-- Enterprise; o teste aceito antes do sql/068 não muda; o teste encerrado volta ao Essencial; o contratado no Essencial
-- não muda; a clínica interna fica de fora; a lista do que o Essencial não inclui só aparece no Essencial.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/25_teste_gestao_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
UPDATE estado_workflows SET valor = jsonb_build_object('em', '2026-10-27 12:00:00-03'::timestamptz) WHERE workflow = 'teste_gestao' AND chave = 'desde';
INSERT INTO cadastro (cliente_id, status, plano, modalidade, data_aceite, interna) VALUES
  ('tg-novo', 'Ativo', 'Essencial', 'teste', '2026-10-27 12:30:00', ''),
  ('tg-novo-ges', 'Ativo', 'Gestao', 'teste', '2026-10-28 09:00:00', ''),
  ('tg-velho', 'Ativo', 'Essencial', 'teste', '2026-10-27 11:59:59', ''),
  ('tg-fim', 'Teste encerrado', 'Essencial', 'teste', '2026-10-28 09:00:00', ''),
  ('tg-contrato', 'Ativo', 'Essencial', 'contratado', '2026-10-28 09:00:00', ''),
  ('tg-interna', 'Ativo', 'Essencial', 'teste', '2026-10-28 09:00:00', 'SIM');
CREATE FUNCTION pg_temp.r(p text) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_recursos(c) FROM cadastro c WHERE cliente_id = p $$;
SELECT pg_temp.ok((pg_temp.r('tg-novo')->>'fila')::boolean AND (pg_temp.r('tg-novo')->>'assistente_dono')::boolean AND (pg_temp.r('tg-novo')->>'pacientes')::boolean
  AND (pg_temp.r('tg-novo')->>'info_extra')::int = 2000 AND NOT (pg_temp.r('tg-novo')->>'enterprise')::boolean AND (pg_temp.r('tg-novo')->>'teste_gestao')::boolean,
  'teste novo no Essencial: os recursos do Gestão e 2.000 nas informações extras, sem o Enterprise');
SELECT pg_temp.ok(NOT (pg_temp.r('tg-velho')->>'fila')::boolean AND (pg_temp.r('tg-velho')->>'info_extra')::int = 500, 'teste aceito antes do sql/068: nada muda');
SELECT pg_temp.ok(NOT (pg_temp.r('tg-fim')->>'fila')::boolean, 'teste encerrado: volta ao Essencial');
SELECT pg_temp.ok(NOT (pg_temp.r('tg-contrato')->>'fila')::boolean, 'contratado no Essencial: nada muda');
SELECT pg_temp.ok(NOT (pg_temp.r('tg-interna')->>'fila')::boolean, 'clínica interna: fica de fora');
SELECT pg_temp.ok(jsonb_array_length(rx_teste_jornada(c)->'nao_inclui') = 8, 'Essencial: a lista do que não inclui') FROM cadastro c WHERE cliente_id = 'tg-novo';
SELECT pg_temp.ok(jsonb_array_length(rx_teste_jornada(c)->'nao_inclui') = 0 AND (rx_teste_jornada(c)->>'novo')::boolean, 'Gestão: lista vazia') FROM cadastro c WHERE cliente_id = 'tg-novo-ges';
SELECT pg_temp.ok(NOT (rx_teste_jornada(c)->>'novo')::boolean, 'teste antigo: sem jornada') FROM cadastro c WHERE cliente_id = 'tg-velho';
SELECT pg_temp.ok(rx_teste_jornada_marcar('tg-novo', 'resumo', '2026-10-29') AND NOT rx_teste_jornada_marcar('tg-novo', 'outro', '2026-10-29'), 'marcar: só resumo ou conectar');
SELECT pg_temp.ok((SELECT valor->>'resumo' FROM estado_workflows WHERE workflow = '25_jornada' AND chave = 'tg-novo') = '2026-10-29', 'marcar: grava o dia');
DO $$ BEGIN RAISE NOTICE 'sql/068: conferências ok'; END $$;
ROLLBACK;
