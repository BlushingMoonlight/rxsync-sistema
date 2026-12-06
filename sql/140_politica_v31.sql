SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/140 · A Política de Privacidade v31 (DEC-288, o passo 16 do plano da Maria: o Chatwoot sai do site).
-- O que é: rx_politica_vigente passa à v31 (sem a conversa no chat do site, o prazo dela e o cookie do chat do site); a
--   v30 continua aceita, para quem abriu a página de criar a conta antes da troca. Nada mais muda: a rx_conta_pedir
--   (sql/138) já grava a versão que a página mandou quando ela é uma das aceitas e, senão, a vigente.
-- Quem usa: rx_conta_pedir (workflow 20, conta_pedir).
-- Pode rodar de novo: sim (CREATE OR REPLACE).
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v31', 'aceitas', '["2026-12-v30", "2026-12-v31"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; a v31 no sql/140, DEC-288): a versão e as que a página de criar a conta ainda pode mandar (a v30 de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';
