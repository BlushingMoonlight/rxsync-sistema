-- =====================================================================================================================
-- sql/377 · O teste ao vivo do site responde pelo Claude, e a Política 2027-01-v51 (DEC-607; decisão do Jean de 01/01/2027).
-- O que é: 1) rx_ia_mini_teste_modelo() (cópia da do sql/282) devolve sempre o Claude Haiku 5.5. A chave ia_nova não muda mais o
--   mini teste. O preço do Haiku 5.5 já está na central_config (sql/240).
--   2) a rx_politica_vigente na v51 (a OpenAI deixa de gerar respostas), com as da v44 à v50 aceitas de quem abriu a página antes
--   da troca. Entra antes da página do rxsync-website, no mesmo dia.
-- Quem usa: o workflow 40 ("Reservar mensagem"); a Política, o 20 e o 40. Se ele falhar, o 40 pergunta ao Claude Sonnet 5.6.
-- Com o 40 de antes no ar (o minuto entre o SQL e o workflow): a OpenAI não conhece o nome, e ele cai no "modelo de antes".
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- Revert: aplicar de novo, num SQL novo, a rx_ia_mini_teste_modelo do sql/282 e a rx_politica_vigente do sql/368, com o 40 de antes.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_ia_mini_teste_modelo() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'claude-haiku-5-5'::text;
$$;
COMMENT ON FUNCTION rx_ia_mini_teste_modelo() IS 'O modelo do mini teste do site (sql/377, DEC-607): o Claude Haiku 5.5. Quem usa: workflow 40 ("Reservar mensagem").';

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2027-01-v51', 'aceitas', '["2026-12-v44", "2026-12-v45", "2026-12-v46", "2026-12-v47", "2026-12-v48", "2027-01-v49", "2027-01-v50", "2027-01-v51"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; cada versão no SQL dela: a v48 no sql/330, DEC-561; a v49 no sql/366, DEC-602; a v50 no sql/368, DEC-616; e a v51 no sql/377, DEC-607): a versão e as que as páginas ainda podem mandar (as anteriores, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';
