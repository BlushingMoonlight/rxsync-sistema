-- Teste do sql/192 (DEC-349): a limpeza diária (rx_central_limpar, workflow 03) apaga a falha fechada há mais de 90 dias e
-- deixa a aberta e a fechada há menos; a Central mostra o estado certo ("aberta", "voltou" com 3 sucessos, "fechada" a
-- que o sql/189 fechou por silêncio). Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos
-- cenários serve), rodado da raiz do repositório. Tudo roda numa transação desfeita no fim; os nomes são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/64_falhas_fechadas_sql192_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM central_avisos; DELETE FROM central_falhas_estado;
INSERT INTO central_falhas_estado (id, workflow, tipo, no, primeira_em, ultima_em, resolvida_em, sucessos) VALUES
  (901, '03 - Sistema - Exemplo', 'erro', 'Nó A', now() - interval '200 days', now() - interval '120 days', now() - interval '100 days', 3),
  (902, '03 - Sistema - Exemplo', 'erro 2', 'Nó B', now() - interval '60 days', now() - interval '50 days', now() - interval '40 days', 3),
  (903, '05 - Sistema - Exemplo', 'erro', 'Nó C', now() - interval '10 days', now() - interval '9 days', now() - interval '8 days', 0),
  (904, '05 - Sistema - Exemplo', 'erro 2', 'Nó D', now() - interval '200 days', now() - interval '150 days', NULL, 1);

-- 1) A Central: aberta, voltou (3 sucessos seguidos) ou fechada (o sql/189, por silêncio).
INSERT INTO central_avisos (categoria, tipo, texto, falha_id) VALUES ('falhas', 'falha_voltou', 'Exemplo 902', 902), ('falhas', 'falha_voltou', 'Exemplo 903', 903), ('falhas', 'falha_nova', 'Exemplo 904', 904);
SELECT pg_temp.ok((SELECT string_agg(CASE WHEN f.resolvida_em IS NULL THEN 'aberta' WHEN f.sucessos >= 3 THEN 'voltou' ELSE 'fechada' END, ',' ORDER BY f.id)
  FROM central_falhas_estado f WHERE f.id IN (902, 903, 904)) = 'voltou,fechada,aberta', 'o estado da regra do avisos_ver: voltou, fechada e aberta');
SELECT pg_temp.ok(position('WHEN f.sucessos >= 3 THEN ''voltou'' ELSE ''fechada''' IN pg_get_functiondef('rx_central_extra(text, text, jsonb, text, text)'::regprocedure)) > 0,
  'o avisos_ver da Central devolve "voltou" e "fechada"');

-- 2) A limpeza: só a fechada há mais de 90 dias sai; a aberta antiga fica.
SELECT pg_temp.ok((rx_central_limpar()->>'falhas_fechadas')::int = 1, 'a limpeza apaga 1 falha fechada há mais de 90 dias');
SELECT pg_temp.ok((SELECT string_agg(id::text, ',' ORDER BY id) FROM central_falhas_estado) = '902,903,904', 'ficam a fechada há menos de 90 dias e a aberta');
ROLLBACK;
