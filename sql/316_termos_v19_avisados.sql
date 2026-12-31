-- 316 - O aviso dos Termos v19 mandado à mão, registrado (DEC-501, a do aviso à mão).
-- O que é: o Jean mandou em 31/12/2026, do e-mail dele, o aviso de 30 dias da versão 2026-12-v19 às três clínicas que
--   faltavam. Fica registrado com a rx_termos_aviso_manual (sql/142): a v19 vale para cada uma em 30/01/2027, ou antes, se
--   ela aceitar no painel. Só os códigos das clínicas; o e-mail sai do cadastro.
-- Quem usa: o painel (a faixa "Termos atualizados") e o aceite no primeiro uso depois da data.
-- Pode rodar de novo: sim (não muda aviso que já saiu). Apaga dado: não. Manda e-mail: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

SELECT rx_termos_aviso_manual('2026-12-v19', DATE '2026-12-31', ARRAY['CLI-904', 'CLI-915', 'CLI-918']);
