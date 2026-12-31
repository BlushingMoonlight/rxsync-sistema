SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/230 · A Política de Privacidade 2026-12-v41 (DEC-418): a assistente virtual pode perguntar como a pessoa conheceu
-- a RXSync.
-- O que é: a rx_politica_vigente passa à v41 (a assistente virtual da RXSync pode perguntar, uma vez, como a pessoa
-- conheceu a RXSync, e guarda só a fonte, de uma lista fechada; seções 3, 5 e 8); a v40 continua aceita, para quem abriu
-- a página de criar a conta antes da troca. Nada mais muda: a rx_conta_pedir já grava a versão que a página mandou
-- quando ela é uma das aceitas e, senão, a vigente. A pergunta e a fonte ficam no servidor da assistente, não neste banco.
-- O número: o sql/206 está reservado para o #429; o 207 ao 229 já entraram.
-- Quem usa: rx_conta_pedir (workflow 20, o criar a conta).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v41', 'aceitas', '["2026-12-v40", "2026-12-v41"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303; v34 no sql/168, DEC-321, a Anthropic na IA das clínicas; v35 no sql/172, DEC-325, o domínio de onde a pessoa veio; v36 no sql/173, DEC-326, o assistente de gestão no painel em todos os planos; v37 no sql/183, DEC-341, o andamento do contato da Maria com o lead, 90 dias; v38 no sql/187, DEC-288, o Chatwoot fora do site; v39 no sql/210, DEC-394, o Google Ads fora do site; v40 no sql/219, DEC-403, o nome do plano "Gestão"; v41 no sql/230, DEC-418, a pergunta de como a pessoa conheceu a RXSync): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';
