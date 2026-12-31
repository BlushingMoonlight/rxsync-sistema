-- RXSync: dias e horários de atendimento de cada clínica (em quais faixas a assistente pode marcar). Uma linha por faixa.
-- Tabela original, criada antes deste repositório; arquivo reconstruído a partir do banco em 08/10/2026.
-- Usada pelos workflows 10, 12, 22, 24, 25 e 31.
-- Pode rodar de novo sem problema: não apaga nada.

CREATE TABLE IF NOT EXISTS grade_horarios (
    id          bigserial PRIMARY KEY,
    cliente_id  text      NOT NULL,
    dia_semana  smallint  NOT NULL,   -- 0 = domingo ... 6 = sábado
    hora_inicio time      NOT NULL,
    hora_fim    time      NOT NULL,
    CONSTRAINT grade_horarios_dia_semana_check CHECK (dia_semana >= 0 AND dia_semana <= 6),
    CONSTRAINT grade_horarios_fim_check        CHECK (hora_fim > hora_inicio)
);
CREATE INDEX IF NOT EXISTS idx_grade_cliente_dia ON grade_horarios (cliente_id, dia_semana);
