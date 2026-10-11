-- RXSync: tipo de consulta em cada agendamento — Projeto 1, Lote 3b (item 24).
-- O que é: uma coluna nova em agendamentos que diz de qual tipo de consulta (tipos_consulta) ela é.
--   Entra vazia em tudo o que já existe; vazio = consulta sem tipo (continua valendo, com a duração que tem).
--   A duração da consulta nova sai do tipo: quem grava (IA ou painel) calcula o fim pela duração do tipo.
-- Quem usa: workflow 10 (a IA grava o tipo escolhido) e workflow 24 (painel: grava, confere e lista).
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE INDEX ... IF NOT EXISTS; não apaga nada.
SET client_min_messages = warning;

ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS tipo_consulta_id bigint REFERENCES tipos_consulta (id); -- tipo da consulta (vazio = sem tipo)
CREATE INDEX IF NOT EXISTS agendamentos_tipo ON agendamentos (cliente_id, tipo_consulta_id) WHERE tipo_consulta_id IS NOT NULL;
