-- =====================================================================================================================
-- sql/366 · A Política 2027-01-v49: a citação da caixa do WhatsApp do site é a mesma da caixa (DEC-602).
-- O que é: a rx_politica_vigente na v49, com as da v44 à v48 aceitas de quem abriu a página antes da troca. O que muda na Política é
--   só a frase da caixa citada na seção 5, que passa a ser a do sql/365. Nada novo é coletado.
-- Quem usa: o 20 e o 40. Entra antes da página do rxsync-website, no mesmo dia: sem isto, a página mandaria a v49 e o registro ficaria
--   com a v48. Nenhum e-mail sai por causa deste arquivo. Apaga dado: não. Pode rodar de novo: sim.
-- Revert: aplicar de novo, num SQL novo, a rx_politica_vigente do sql/330.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2027-01-v49', 'aceitas', '["2026-12-v44", "2026-12-v45", "2026-12-v46", "2026-12-v47", "2026-12-v48", "2027-01-v49"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; cada versão no SQL dela: a v48 no sql/330, DEC-561, e a v49 no sql/366, DEC-602): a versão e as que as páginas ainda podem mandar (as anteriores, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';

SELECT rx_leitura_liberar();
