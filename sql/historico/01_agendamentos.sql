-- RXSync: agenda das clínicas: consultas (marcadas pela assistente, pela equipe ou importadas do Reservio) e bloqueios de horário (servico = 'BLOQUEIO').
-- Tabela original, criada antes deste repositório; arquivo reconstruído a partir do banco em 08/10/2026.
-- Usada pelos workflows 10, 11, 12, 13, 24, 25 e 31.
-- Pode rodar de novo sem problema: não apaga nada.

CREATE TABLE IF NOT EXISTS agendamentos (
    id                  bigserial   PRIMARY KEY,
    cliente_id          text        NOT NULL,
    nome_paciente       text        NOT NULL,
    telefone_paciente   text        NOT NULL,
    servico             text,                                     -- nome do serviço, ou 'BLOQUEIO' para horário bloqueado
    inicio              timestamptz NOT NULL,
    fim                 timestamptz NOT NULL,
    status              text        NOT NULL DEFAULT 'confirmado', -- confirmado | cancelado
    criado_por          text        NOT NULL DEFAULT 'ia',         -- ia | manual
    observacoes         text,
    briefing            text,                                     -- resumo da conversa para a equipe
    visto               boolean     NOT NULL DEFAULT false,       -- a equipe já viu no painel
    criado_em           timestamptz NOT NULL DEFAULT now(),
    conversa_id         bigint,                                   -- conversa no Chatwoot
    conta_id            bigint,                                   -- conta no Chatwoot
    -- lembretes de consulta (workflow 11)
    lembretes_enviados  text        DEFAULT '',                   -- lembretes já mandados (ex.: 24,2)
    presenca_confirmada boolean     DEFAULT false,
    presenca_em         timestamptz,
    -- lista de espera (workflow 11): a vaga deste cancelamento já foi oferecida
    vaga_tratada        boolean     DEFAULT false,
    CONSTRAINT agendamentos_status_check     CHECK (status = ANY (ARRAY['confirmado'::text, 'cancelado'::text])),
    CONSTRAINT agendamentos_criado_por_check CHECK (criado_por = ANY (ARRAY['ia'::text, 'manual'::text])),
    CONSTRAINT agendamentos_check            CHECK (fim > inicio)
);
CREATE INDEX IF NOT EXISTS idx_agendamentos_cliente_inicio ON agendamentos (cliente_id, inicio);
CREATE INDEX IF NOT EXISTS ix_agendamentos_lembrete        ON agendamentos (cliente_id, status, inicio);
CREATE INDEX IF NOT EXISTS ix_agendamentos_conversa        ON agendamentos (cliente_id, conversa_id);
-- (as colunas da pesquisa de satisfação e da integração com o Reservio vêm de pesquisa_satisfacao.sql e integracao_agenda.sql)
