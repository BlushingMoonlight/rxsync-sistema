-- RXSync: registro das fotos e PDFs que a assistente leu (Lote 15, plano Gestão).
-- Rodar UMA vez no Postgres RXSync ANTES de subir os workflows. Pode rodar de novo: não apaga nada.
CREATE TABLE IF NOT EXISTS documentos_recebidos (
    id           bigserial   PRIMARY KEY,
    cliente_id   text        NOT NULL,
    conta_id     bigint,
    conversa_id  bigint,
    nome_contato text,
    telefone     text,
    tipo         text        NOT NULL,   -- pedido_exame, carteirinha_convenio, resultado_exame...
    resumo       text,                   -- frase administrativa, sem conteúdo clínico
    dados        jsonb       NOT NULL DEFAULT '{}'::jsonb,
    arquivo_url  text,                   -- link do arquivo original no Chatwoot
    recebido_em  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS documentos_recebidos_cliente ON documentos_recebidos (cliente_id, recebido_em DESC);
