SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/187 · A Política de Privacidade 2026-12-v38 (DEC-288, o passo 16 do plano da Maria): o Chatwoot sai do site.
-- O que é: a rx_politica_vigente passa à v38 (sem o chat da equipe no site, que era o Chatwoot, e sem o prazo das
-- conversas dele); a v37 continua aceita, para quem abriu a página de criar a conta antes da troca. Nada mais muda: a
-- rx_conta_pedir já grava a versão que a página mandou quando ela é uma das aceitas e, senão, a vigente.
-- O número: a DEC-288 tinha reservado o sql/140, mas um arquivo com número menor que o do último aplicado rodaria antes
-- dos sql/143 a sql/183 no banco de teste (que aplica tudo em ordem) e depois deles na produção (que aplica só o que
-- falta); por isso este é o próximo número livre, e o 140 fica vago.
-- Quem usa: rx_conta_pedir (workflow 20, o criar a conta).
-- Pode rodar de novo: sim (CREATE OR REPLACE).
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v38', 'aceitas', '["2026-12-v37", "2026-12-v38"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303; v34 no sql/168, DEC-321, a Anthropic na IA das clínicas; v35 no sql/172, DEC-325, o domínio de onde a pessoa veio; v36 no sql/173, DEC-326, o assistente de gestão no painel em todos os planos; v37 no sql/183, DEC-341, o andamento do contato da Maria com o lead, 90 dias; v38 no sql/187, DEC-288, o Chatwoot fora do site): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';
