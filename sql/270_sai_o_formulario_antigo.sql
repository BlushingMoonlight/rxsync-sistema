-- 270 · Sai a rx_onboarding_preparar, com o workflow 22 (DEC-472)
--
-- O que é: apaga a função do fim do formulário antigo (sql/081, sql/203). Só o workflow 22 a chamava, e ele sai no mesmo
--   PR: desde a DEC-301 (07/12/2026) a página onboarding.html não tem script e só leva ao painel. Quem faz esse trabalho
--   é o workflow 29 (conta_minimo).
-- Não apaga dado nem coluna: o token_onboarding, o onboarding_status, o onboarding_expira e o onboarding_listas ficam.
-- Quem usa: ninguém. Sem CASCADE: se algo ainda depender dela, o arquivo para com erro e nada muda.
-- Pode rodar de novo: sim (IF EXISTS).
-- Voltar atrás: recriar pela definição do sql/203.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DROP FUNCTION IF EXISTS rx_onboarding_preparar(text, jsonb);
