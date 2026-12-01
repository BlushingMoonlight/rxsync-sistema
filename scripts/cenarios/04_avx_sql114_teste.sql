-- Teste do sql/114 (DEC-229): os avisos da AVX saem da Central. Num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os dados são de teste.
-- Confere: só os avisos da categoria avx saem (os outros ficam); o assunto avx sai das preferências de notificação, o
-- aparelho que só recebia a AVX perde a inscrição e o resto fica; a rx_central_extra não aceita mais o assunto avx; rodar de novo dá o mesmo resultado.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_avx_sql114_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM central_avisos; DELETE FROM central_push;

INSERT INTO central_avisos (categoria, tipo, texto) VALUES
  ('avx', 'outro', '🔴 AVX · Novo contato pelo site: Fulano de Teste, fulano@exemplo.test'),
  ('avx', 'outro', '🔴 AVX · Novo contato pelo site: Beltrana de Teste'),
  ('sistema', 'outro', '🔴 AVX · Novo contato pelo site: Cicrano de Teste'),
  ('vendas', 'outro', 'Pedido de demonstração (teste)'),
  ('alertas', 'outro', 'Aviso de teste');
INSERT INTO central_push (endpoint, chave_hash, assuntos)
SELECT 'https://push.exemplo.test/' || n, 'h' || n, a
  FROM (VALUES (1, ARRAY['alertas', 'avx']), (2, ARRAY['avx']), (3, ARRAY['vendas']), (4, ARRAY['avx', 'avx'])) v(n, a);

\i sql/114_avx_sai_da_central.sql
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE categoria = 'avx') = 0, 'os avisos da AVX saem');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_avisos WHERE texto LIKE '%AVX%'), 'também o contato da AVX que caiu em Sistema');
SELECT pg_temp.ok((SELECT array_agg(categoria ORDER BY categoria) FROM central_avisos) = ARRAY['alertas', 'vendas'], 'os outros avisos ficam');
SELECT pg_temp.ok((SELECT array_agg(array_to_string(assuntos, ',') ORDER BY endpoint) FROM central_push) = ARRAY['alertas', 'vendas'],
  'o assunto avx sai das preferências; o aparelho só da AVX (mesmo repetido) perde a inscrição (não passa a receber tudo); o resto fica');
SELECT pg_temp.ok(position('''avx''' IN pg_get_functiondef('rx_central_extra(text, text, jsonb, text, text)'::regprocedure)) = 0,
  'a rx_central_extra não tem mais o assunto avx');

\i sql/114_avx_sai_da_central.sql
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos) = 2 AND (SELECT count(*) FROM central_push) = 2, 'rodar de novo dá o mesmo resultado');

ROLLBACK;
