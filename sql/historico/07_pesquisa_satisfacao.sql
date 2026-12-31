-- RXSync: pesquisa de satisfação depois da consulta (colunas em agendamentos).
-- Usada pelos workflows 10, 13 e 24. Depende de 01_agendamentos.sql.
-- Pode rodar de novo sem problema: não apaga nada.

ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pesquisa_enviada_em    timestamptz;  -- quando a pergunta foi enviada (ou descartada)
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pesquisa_nota          smallint;     -- 0 a 10
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pesquisa_respondida_em timestamptz;
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS pesquisa_comentario    text;         -- o que o paciente comentou, ou 'não enviada: motivo'
-- Consultas que já passaram antes de ligar a pesquisa não recebem a pergunta atrasada.
UPDATE agendamentos SET pesquisa_enviada_em = now(), pesquisa_comentario = 'não enviada: consulta anterior à pesquisa'
WHERE pesquisa_enviada_em IS NULL AND fim < now();
