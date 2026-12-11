SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/183 · A Política de Privacidade 2026-12-v37 (DEC-341): o andamento do contato da Maria com quem pediu contato
-- pelo site (o lead.atualizado: só a situação, a hora e o código do pedido, nunca a conversa) chega à RXSync e fica
-- 90 dias.
-- O que é: a rx_politica_vigente passa à v37, e a página de criar a conta aceita a v36 e a v37 (a v36 é de quem abriu a
-- página antes da troca). Nada é ligado aqui: a entrada do workflow 48 continua desligada (a chave
-- maria_lead_atualizado da central_config vazia), e quem liga é um SQL num PR depois deste, quando a Maria tiver o envio.
-- Quem usa: rx_conta_pedir (workflow 20, o criar a conta).
-- Pode rodar de novo: sim (CREATE OR REPLACE).
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v37', 'aceitas', '["2026-12-v36", "2026-12-v37"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303; v34 no sql/168, DEC-321, a Anthropic na IA das clínicas; v35 no sql/172, DEC-325, o domínio de onde a pessoa veio; v36 no sql/173, DEC-326, o assistente de gestão no painel em todos os planos; v37 no sql/183, DEC-341, o andamento do contato da Maria com o lead, 90 dias): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';
