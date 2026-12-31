SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/310 · A Política 2026-12-v46: o que o pedido do código de criar a conta guarda, por inteiro (DEC-534).
-- O que é: a rx_politica_vigente na v46, com a v44 e a v45 aceitas de quem abriu a página antes da troca (as três são do mesmo mês, e a v45 e a v46, do
--   mesmo dia). Sem isto, a página nova mandaria a v46 e o registro ficaria com a v45.
-- Nenhum e-mail sai por causa deste arquivo: a versão só é lida ao criar a conta e no teste ao vivo. Nenhuma outra função muda. Apaga dado: não.
-- Quem usa: o 20 e o 40. Entra antes da página do rxsync-website, no mesmo dia. Pode rodar de novo: sim.
-- =====================================================================================================================
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v46', 'aceitas', '["2026-12-v44", "2026-12-v45", "2026-12-v46"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; as versões, cada uma no SQL dela: a v44 no sql/284, a v45 no sql/305, a v46 no sql/310, DEC-534): a versão e as que as páginas ainda podem mandar (as anteriores, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';
