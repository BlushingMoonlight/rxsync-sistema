-- RXSync: aviso interno no máximo 1 vez por dia (Projeto 1, fechamento, PR 3; issue #7, item 7).
-- O que é: uma tabela pequena que anota "este aviso já foi mandado hoje" (dia no horário de Brasília). O primeiro
--   pedido do dia grava a linha e manda o aviso; os outros encontram a linha e não mandam de novo. Começa com o aviso
--   do mini teste do site quando ele bate o teto de 300 testes em 24 horas (assunto 'mini_teste_teto').
-- Quem usa: workflow 40 (mini teste do site, nó "Criar teste").
-- Pode rodar de novo sem problema: só CREATE TABLE IF NOT EXISTS; não apaga nada. Uma linha por assunto por dia.
SET client_min_messages = warning;

CREATE TABLE IF NOT EXISTS avisos_internos_dia (
  assunto   text        NOT NULL,               -- qual aviso (ex.: 'mini_teste_teto')
  dia       date        NOT NULL,               -- o dia em que o aviso foi mandado (horário de Brasília)
  criado_em timestamptz NOT NULL DEFAULT now(), -- quando foi mandado
  PRIMARY KEY (assunto, dia)
);
