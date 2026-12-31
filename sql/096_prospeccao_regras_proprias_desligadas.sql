-- sql/096: as regras próprias da prospecção ficam desligadas (DEC-211, etapa E2 da prospecção mais simples).
-- O que é: a tela da Central deixa de mostrar as regras próprias (só as 4 fixas, para leitura, no fim de Números). Para
--   nenhuma regra invisível pausar ou reduzir uma campanha, as regras próprias que estiverem ligadas são desligadas. As
--   linhas ficam no banco (com o padrão valendo); as 4 fixas não mudam e continuam rodando no workflow 53
--   (rx_prosp_regras_rodar). O teste A/B, os relatórios detalhados, "Anotar" e Custos também saem da tela e ficam no banco,
--   sem mudança aqui.
-- Quem usa: workflow 53 (rx_prosp_regras_rodar, que só roda regras ligadas).
-- Pode rodar de novo: sim (o UPDATE não acha nada na segunda vez).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

UPDATE prosp_regras SET ligada = false, atualizada_em = now() WHERE NOT fixa AND ligada;
