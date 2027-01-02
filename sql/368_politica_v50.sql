-- =====================================================================================================================
-- sql/368 · A Política 2027-01-v50: os retornos da assistente da RXSync, as mensagens novas ao paciente e o fim da frase que o
--   Jean não quer mais (DEC-616).
-- O que é: a rx_politica_vigente na v50, com as da v44 à v49 aceitas de quem abriu a página antes da troca. O texto passa a dizer o que
--   o sistema já faz; nada novo é coletado.
-- Quem usa: o 20 e o 40. Entra antes da página do rxsync-website, no mesmo dia: sem isto, a página mandaria a v50 e o registro ficaria
--   com a v49. Nenhum e-mail sai por causa deste arquivo. Apaga dado: não. Pode rodar de novo: sim.
-- Revert: aplicar de novo, num SQL novo, a rx_politica_vigente do sql/366.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2027-01-v50', 'aceitas', '["2026-12-v44", "2026-12-v45", "2026-12-v46", "2026-12-v47", "2026-12-v48", "2027-01-v49", "2027-01-v50"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; cada versão no SQL dela: a v49 no sql/366, DEC-602, e a v50 no sql/368, DEC-616): a versão e as que as páginas ainda podem mandar (as anteriores, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';

SELECT rx_leitura_liberar();
