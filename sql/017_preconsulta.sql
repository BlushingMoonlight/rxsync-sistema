-- RXSync: pré-consulta, "Perguntas antes de agendar" (Projeto 1, Lote 4, itens 28 a 30).
-- O que é: um botão novo no cadastro (entra DESLIGADO, só vale no Gestão), a tabela das perguntas que a
--   clínica cadastra (gerais ou de um tipo de consulta, cada uma obrigatória ou opcional) e a tabela das
--   respostas que o paciente der antes de a consulta ser marcada. A resposta guarda uma cópia do texto da
--   pergunta, para continuar legível mesmo que a clínica mude ou desative a pergunta depois.
--   Limites (até 10 perguntas ativas por tipo, ou gerais; 300 caracteres por pergunta; 500 por resposta)
--   ficam nos workflows, não aqui.
--   rx_json_seguro: lê um texto como JSON sem nunca dar erro (texto ruim devolve o padrão), para a IA
--   mandar as respostas sem derrubar a gravação da consulta.
-- Quem usa: workflow 24 (painel: cadastra as perguntas, liga o botão e lista as respostas na agenda).
--   A IA (workflow 10) passa a usar num PR seguinte; até lá nada muda no atendimento.
-- Prazo de guarda das respostas (LGPD, item 11 da auditoria #7): a decidir antes de clínica real ligar.
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE ... IF NOT EXISTS e CREATE OR REPLACE; não apaga nada.
SET client_min_messages = warning;

-- Botão novo (função nova entra desligada: DEFAULT '').
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_preconsulta text NOT NULL DEFAULT ''; -- 28/29 · perguntas antes de agendar (SIM liga)

-- Perguntas da clínica (item 28). "Remover" no painel só desativa: as respostas antigas continuam.
CREATE TABLE IF NOT EXISTS perguntas_preconsulta (
  id                bigserial   PRIMARY KEY,               -- código da pergunta
  cliente_id        text        NOT NULL,                  -- a clínica dona da pergunta
  tipo_consulta_id  bigint      REFERENCES tipos_consulta (id), -- de qual tipo de consulta é; vazio = geral da clínica (vale para toda consulta)
  texto             text        NOT NULL,                  -- a pergunta como o paciente vai ler
  obrigatoria       boolean     NOT NULL DEFAULT false,    -- true = a consulta só é marcada com essa resposta
  ordem             integer     NOT NULL DEFAULT 0,        -- ordem em que a IA pergunta (menor primeiro)
  ativo             boolean     NOT NULL DEFAULT true,     -- false = removida pela clínica (não é mais perguntada)
  criado_em         timestamptz NOT NULL DEFAULT now(),
  atualizado_em     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS perguntas_preconsulta_cliente ON perguntas_preconsulta (cliente_id, tipo_consulta_id);

-- Respostas do paciente (itens 29 e 30). Excluir a consulta no painel apaga as respostas dela junto.
CREATE TABLE IF NOT EXISTS respostas_preconsulta (
  id              bigserial   PRIMARY KEY,
  cliente_id      text        NOT NULL,                    -- a clínica
  paciente_id     text,                                    -- o paciente (pacientes.paciente_id)
  agendamento_id  bigint      REFERENCES agendamentos (id) ON DELETE CASCADE, -- a consulta em que a resposta foi dada
  pergunta_id     bigint      REFERENCES perguntas_preconsulta (id), -- a pergunta respondida
  pergunta_texto  text        NOT NULL,                    -- cópia do texto da pergunta no momento da resposta
  resposta        text        NOT NULL,                    -- o que o paciente respondeu
  respondido_em   timestamptz NOT NULL DEFAULT now()       -- quando a resposta foi gravada
);
CREATE INDEX IF NOT EXISTS respostas_preconsulta_agendamento ON respostas_preconsulta (cliente_id, agendamento_id);
CREATE INDEX IF NOT EXISTS respostas_preconsulta_paciente ON respostas_preconsulta (cliente_id, paciente_id);

-- Lê p_texto como JSON. Vazio, nulo ou texto que não é JSON válido devolve p_padrao (nulo se não vier). Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_json_seguro(p_texto text, p_padrao json DEFAULT NULL) RETURNS json
LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  IF p_texto IS NULL OR btrim(p_texto) = '' THEN
    RETURN p_padrao;
  END IF;
  RETURN p_texto::json;
EXCEPTION WHEN others THEN
  RETURN p_padrao;
END;
$$;
