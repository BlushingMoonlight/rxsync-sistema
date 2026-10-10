-- RXSync: médicos, tipos de consulta e agenda por médico — Projeto 1, Lote 3a (itens 22, 23 e 25).
-- O que é: um botão novo no cadastro ("Agenda por médico", entra DESLIGADO, só vale no Gestão) e as
--   tabelas onde a clínica cadastra os médicos, os tipos de consulta de cada um, a grade de cada um e o
--   liga/desliga por médico. Consultas e vagas da fila ganham uma coluna que diz de qual médico são.
--   Tudo o que já existe fica com o médico vazio, e vazio quer dizer "da clínica inteira".
--   A grade de cada médico fica numa tabela própria (grade_medicos), e não em grade_horarios: assim
--   nada que já lê ou regrava a grade da clínica (workflows 10, 12, 22 e 24) muda ou apaga a do médico.
-- Quem usa: workflow 24 (painel: cadastra e lê). A IA (workflow 10) e a fila (workflow 11) passam a
--   usar numa etapa seguinte; até lá nada muda no atendimento.
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE ... IF NOT EXISTS; não apaga nada.
SET client_min_messages = warning;

-- Botão novo (função nova entra desligada: DEFAULT '').
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_medicos text NOT NULL DEFAULT ''; -- 22/25 · agenda por médico (SIM liga)

-- Médicos da clínica (item 22). "Remover" no painel só desativa: o histórico e as consultas continuam.
CREATE TABLE IF NOT EXISTS medicos (
  id             bigserial   PRIMARY KEY,               -- código do médico (é por ele que a IA escolhe, nunca pelo nome)
  cliente_id     text        NOT NULL,                  -- a clínica dona do médico
  nome           text        NOT NULL,                  -- nome como o paciente conhece (ex.: Dra. Ana Souza)
  ativo          boolean     NOT NULL DEFAULT true,     -- false = removido pela clínica (não recebe consulta nova)
  criado_em      timestamptz NOT NULL DEFAULT now(),
  atualizado_em  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS medicos_cliente ON medicos (cliente_id);

-- Tipos de consulta de cada médico (item 23). A IA passa a usar a duração e o prazo numa etapa seguinte.
CREATE TABLE IF NOT EXISTS tipos_consulta (
  id                  bigserial   PRIMARY KEY,
  cliente_id          text        NOT NULL,             -- a clínica (sempre a mesma do médico)
  medico_id           bigint      NOT NULL REFERENCES medicos (id), -- de qual médico é esta consulta
  nome                text        NOT NULL,             -- ex.: Primeira consulta, Retorno
  duracao_min         integer     NOT NULL CHECK (duracao_min BETWEEN 5 AND 480),  -- duração em minutos
  prazo_retorno_dias  integer     CHECK (prazo_retorno_dias IS NULL OR prazo_retorno_dias BETWEEN 1 AND 730), -- vazio = sem retorno
  ativo               boolean     NOT NULL DEFAULT true, -- false = removido pela clínica
  criado_em           timestamptz NOT NULL DEFAULT now(),
  atualizado_em       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS tipos_consulta_medico ON tipos_consulta (cliente_id, medico_id);

-- Grade de cada médico (item 25). Médico sem linha aqui usa a grade geral da clínica (grade_horarios).
CREATE TABLE IF NOT EXISTS grade_medicos (
  id           bigserial PRIMARY KEY,
  cliente_id   text      NOT NULL,                      -- a clínica (sempre a mesma do médico)
  medico_id    bigint    NOT NULL REFERENCES medicos (id), -- de qual médico é a faixa
  dia_semana   smallint  NOT NULL CHECK (dia_semana BETWEEN 0 AND 6), -- 0 = domingo ... 6 = sábado
  hora_inicio  time      NOT NULL,                      -- início da faixa de atendimento
  hora_fim     time      NOT NULL,                      -- fim da faixa de atendimento
  CHECK (hora_fim > hora_inicio)
);
CREATE INDEX IF NOT EXISTS grade_medicos_medico ON grade_medicos (cliente_id, medico_id, dia_semana);

-- Liga/desliga POR MÉDICO (decisão da issue #15: tabela própria, nunca colunas no cadastro).
-- Sem linha = vale o padrão da função. Primeira função: 'agendamento' (a IA agenda para este médico),
-- que já existe hoje, então o padrão é ligado.
CREATE TABLE IF NOT EXISTS funcoes_medico (
  cliente_id     text        NOT NULL,                  -- a clínica
  medico_id      bigint      NOT NULL REFERENCES medicos (id), -- o médico
  funcao         text        NOT NULL,                  -- nome da função (ex.: agendamento)
  ligado         boolean     NOT NULL,                  -- true = ligada para este médico
  atualizado_em  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (cliente_id, medico_id, funcao)
);

-- De qual médico é a consulta / a vaga. Vazio = da clínica inteira (vale para todos os médicos).
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS medico_id bigint;      -- médico da consulta ou do bloqueio
ALTER TABLE fila_espera  ADD COLUMN IF NOT EXISTS vaga_medico_id bigint; -- médico da vaga oferecida
CREATE INDEX IF NOT EXISTS agendamentos_medico ON agendamentos (cliente_id, medico_id, inicio) WHERE medico_id IS NOT NULL;
