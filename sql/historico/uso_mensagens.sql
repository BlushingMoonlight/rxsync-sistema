-- RXSync: contador de mensagens por cliente (franquia do Anexo I, cláusulas 4.6 e 11.4).
-- Rodar UMA vez no Postgres RXSync ANTES de subir os workflows do Lote 13.
-- Pode rodar de novo sem problema: não apaga nada.
CREATE TABLE IF NOT EXISTS uso_mensagens (
    cliente_id    text        NOT NULL,
    dia           date        NOT NULL,              -- dia no horário de Brasília
    recebidas     integer     NOT NULL DEFAULT 0,    -- mensagens do paciente respondidas pela assistente
    enviadas      integer     NOT NULL DEFAULT 0,    -- respostas, retomadas, lembretes e avisos de vaga
    atualizado_em timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT uso_mensagens_pkey PRIMARY KEY (cliente_id, dia)
);
