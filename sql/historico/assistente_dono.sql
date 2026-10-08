-- RXSync: assistente de gestão do dono (Lote 16). Conta as perguntas ao assistente, à parte da franquia.
-- Rodar UMA vez, DEPOIS do 1_uso_mensagens.sql. Pode rodar de novo: não apaga nada.
ALTER TABLE uso_mensagens ADD COLUMN IF NOT EXISTS dono integer NOT NULL DEFAULT 0;
