SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/276 · A Política v43 no ar e a porta dos contatos que a Maria procurou (DEC-487).
-- O que é:
--   1) rx_politica_vigente: a v43 vale, e a v42 continua aceita de quem abriu a página antes da troca;
--   2) crm_procurados a SIM: o 42 passa a aceitar quem a Maria procurou. Nada entra enquanto a crm_maria estiver desligada, e isto
--      não solta a prospecção: quem decide escrever é a Maria, com a pausa e as travas dela.
-- Só com a aprovação do Jean ao texto da Política, depois do sql/265 (a v42) e do PR da página no rxsync.
-- Quem usa: o 20 (o criar a conta), o 40 (o teste ao vivo) e o 42. Pode rodar de novo: sim. Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v43', 'aceitas', '["2026-12-v42", "2026-12-v43"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; as versões, cada uma no SQL dela: a v41 no sql/230, a v42 no sql/265, a v43 no sql/276, DEC-487, os contatos que a RXSync procura): a versão e as que as páginas ainda podem mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';

UPDATE central_config SET valor = 'SIM', atualizado_em = now() WHERE chave = 'crm_procurados';
