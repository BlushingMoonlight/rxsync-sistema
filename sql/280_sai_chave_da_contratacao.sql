SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/280 · Saem do cadastro as colunas contratacao_chave_hash e contratacao_chave_ate (DEC-490). APAGA DADO.
-- O que é: a chave de uso único da página de contratação antiga (sql/083), que valia 2 horas. Quem a sorteava e quem a lia saíram no
--   sql/271 (DEC-473), e nada mais usa as colunas. Em 23/12/2026, 5 das 16 linhas ainda tinham uma chave, todas vencidas.
-- O Jean aprovou apagar em 23/12/2026. Só entra depois do snapshot do dia da Hostinger (DEC-222): sem ele, não tem volta.
-- Trava: tira a coluna só com o cadastro livre; se alguém o segurar por mais de 5 segundos, falha sem mudar nada, e a publicação se
--   roda de novo. Sem CASCADE: se algo ainda depender delas, também para sem mudar nada.
-- Quem usa: ninguém. Pode rodar de novo: sim. Apaga dado: SIM, só essas duas colunas.
-- =====================================================================================================================
SET client_min_messages = warning;

ALTER TABLE cadastro DROP COLUMN IF EXISTS contratacao_chave_hash, DROP COLUMN IF EXISTS contratacao_chave_ate;
