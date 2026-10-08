-- RXSync: lista de espera (plano Gestão). Quando uma consulta é cancelada, o workflow 11 oferece a vaga a quem está aqui.
-- Tabela original, criada antes deste repositório; arquivo reconstruído a partir do banco em 08/10/2026.
-- Usada pelos workflows 10, 11, 13, 24, 25 e 31.
-- Pode rodar de novo sem problema: não apaga nada.

CREATE TABLE IF NOT EXISTS fila_espera (
    id              bigserial     PRIMARY KEY,
    cliente_id      text          NOT NULL,
    conta_id        bigint        NOT NULL DEFAULT '1'::bigint,   -- conta no Chatwoot
    conversa_id     bigint        NOT NULL,                       -- conversa no Chatwoot
    nome            text          NOT NULL,
    telefone        text          NOT NULL,
    servico         text,                                         -- vazio = qualquer serviço
    preferencia     text,                                         -- dias e horários que a pessoa prefere
    status          text          NOT NULL DEFAULT 'aguardando',  -- aguardando, oferecida, aceita, expirada ou removida
    vaga_inicio     timestamptz,                                  -- vaga oferecida agora
    vaga_fim        timestamptz,
    oferecida_em    timestamptz,
    expira_em       timestamptz,                                  -- até quando a oferta vale
    vagas_recusadas timestamptz[] NOT NULL DEFAULT '{}',          -- vagas que a pessoa já recusou
    criado_em       timestamptz   NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_fila_cliente_status ON fila_espera (cliente_id, status, criado_em);
CREATE INDEX IF NOT EXISTS ix_fila_conversa       ON fila_espera (cliente_id, conversa_id, status);
