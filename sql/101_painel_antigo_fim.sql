-- sql/101: o fim do painel antigo de autoedição (#268, par 2; DEC-213, que conclui a DEC-212).
-- O que é: apaga as assinaturas antigas (as que recebiam o token do endereço) que o sql/100 deixou de propósito até os
--   workflows novos subirem: rx_painel_token(sessão, token), rx_painel_papel(sessão, token),
--   rx_painel_pode(sessão, token, ação, dados), rx_painel_cadastro_gravar(linha, sessão, token, ação),
--   rx_painel_cliente(sessão, token, código, clínica) e a rx_conexao_achar(token) do sql/040, a última que ainda achava
--   a clínica pelo token do painel. Ficam só as do sql/100, sem o token.
-- Quem usa: ninguém (os workflows 12, 13, 23, 24, 29 e 32 chamam as do sql/100 desde o par 1; o verificar.mjs confere).
-- Pode rodar de novo: DROP FUNCTION IF EXISTS.
-- Antes de aplicar: os workflows do par 1 publicados (o "Publicar no banco e no n8n" do PR #270 verde).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DROP FUNCTION IF EXISTS rx_painel_token(text, text);
DROP FUNCTION IF EXISTS rx_painel_papel(text, text);
DROP FUNCTION IF EXISTS rx_painel_pode(text, text, text, jsonb);
DROP FUNCTION IF EXISTS rx_painel_cadastro_gravar(jsonb, text, text, text);
DROP FUNCTION IF EXISTS rx_painel_cliente(text, text, text, text);
DROP FUNCTION IF EXISTS rx_conexao_achar(text);

-- Conferência: de cada uma sobra só a assinatura do sql/100.
DO $$
DECLARE v text;
BEGIN
  SELECT string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ', ') INTO v
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace AND n.nspname = 'public'
   WHERE p.proname IN ('rx_painel_token', 'rx_painel_papel', 'rx_painel_pode', 'rx_painel_cadastro_gravar', 'rx_painel_cliente', 'rx_conexao_achar')
   GROUP BY p.proname HAVING count(*) > 1;
  IF v IS NOT NULL THEN RAISE EXCEPTION 'sql/101: sobrou assinatura antiga: %', v; END IF;
  RAISE NOTICE 'sql/101: conferências ok';
END $$;
