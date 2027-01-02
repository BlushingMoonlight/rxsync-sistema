-- =====================================================================================================================
-- sql/377 · O teste ao vivo do site responde pelo Claude (DEC-607; decisão do Jean de 01/01/2027).
-- O que é: rx_ia_mini_teste_modelo() (cópia da do sql/282) devolve sempre o Claude Haiku 5.5. A chave ia_nova não muda mais o
--   mini teste. O preço do Haiku 5.5 já está na central_config (sql/240).
-- Quem usa: o workflow 40 ("Reservar mensagem"). Se ele falhar, o 40 pergunta ao Claude Sonnet 5.6.
-- Com o 40 de antes no ar (o minuto entre o SQL e o workflow): a OpenAI não conhece o nome, e ele cai no "modelo de antes".
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- Revert: aplicar de novo, num SQL novo, a rx_ia_mini_teste_modelo do sql/282, com o 40 de antes.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_ia_mini_teste_modelo() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'claude-haiku-5-5'::text;
$$;
COMMENT ON FUNCTION rx_ia_mini_teste_modelo() IS 'O modelo do mini teste do site (sql/377, DEC-607): o Claude Haiku 5.5. Quem usa: workflow 40 ("Reservar mensagem").';
