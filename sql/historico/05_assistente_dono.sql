-- RXSync: perguntas do dono ao assistente de gestão, contadas à parte da franquia (coluna dono em uso_mensagens).
-- Usada pelos workflows 13, 24 e 25. Depende de 04_uso_mensagens.sql.
-- Pode rodar de novo sem problema: não apaga nada.

ALTER TABLE uso_mensagens ADD COLUMN IF NOT EXISTS dono integer NOT NULL DEFAULT 0;
