-- RXSync: relacionamento com o paciente (Projeto 1, Lote 6, itens 37 e 38).
-- O que é: dois botões novos no cadastro (aviso de retorno vencido e convite para quem sumiu), que entram
--   DESLIGADOS e só valem no plano Gestão Inteligente; os ajustes deles (prazo de retorno padrão, dias sem
--   contato e limite de envios por dia); a marca de "não quer receber esses avisos" no paciente; e o registro de
--   cada envio, que serve para os limites (por hora, por dia e nas 2 primeiras semanas), para mandar só um aviso por
--   consulta e para parar depois de 2 convites sem resposta.
-- Quem usa: workflow 14 (Relacionamento) escolhe e manda os avisos e grava o registro; workflow 10 (IA) grava a marca
--   de "não contatar" quando o paciente pede (ferramenta nao_contatar); workflow 03 apaga o registro com mais de
--   400 dias. Lembretes de consultas marcadas não usam nada disto e continuam como sempre.
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE ... IF NOT EXISTS; não apaga nada.
SET client_min_messages = warning;

-- Botões e ajustes (função nova entra desligada: DEFAULT ''). Texto, como as outras colunas do cadastro.
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_retorno     text NOT NULL DEFAULT ''; -- 37 · avisar retorno vencido (SIM liga)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_reativacao  text NOT NULL DEFAULT ''; -- 38 · convidar quem sumiu (SIM liga)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS retorno_prazo_dias text NOT NULL DEFAULT ''; -- prazo de retorno padrão em dias, para consulta sem tipo; vazio = não avisa
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS reativacao_dias  text NOT NULL DEFAULT ''; -- dias sem contato para convidar: 90, 180 ou 365; vazio = 180
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS relac_limite_dia text NOT NULL DEFAULT ''; -- envios por dia (retorno + convite), de 10 a 100; vazio = 30

-- Paciente pediu para não receber avisos de retorno nem convites (respondeu SAIR ou pediu de outro jeito).
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS nao_contatar_em timestamptz; -- quando pediu; vazio = pode receber

-- Registro de cada aviso (enviado, com erro, pulado ou parado).
CREATE TABLE IF NOT EXISTS relacionamento_envios (
  id              bigserial   PRIMARY KEY,                -- código do registro
  cliente_id      text        NOT NULL,                   -- a clínica
  paciente_id     text        NOT NULL,                   -- o paciente (pacientes.paciente_id)
  tipo            text        NOT NULL,                   -- retorno (item 37) ou reativacao (item 38)
  agendamento_id  bigint,                                 -- retorno: a consulta que venceu; reativacao: a última consulta
  status          text        NOT NULL,                   -- enviado, erro, pulado (não mandou agora) ou parado (não manda mais)
  motivo          text        NOT NULL DEFAULT '',        -- por que foi pulado ou parado (ex.: pediu para parar)
  conversa_id     bigint,                                 -- conversa do Chatwoot usada no envio
  enviado_em      timestamptz NOT NULL DEFAULT now()      -- quando foi registrado
);
CREATE INDEX IF NOT EXISTS relacionamento_envios_cliente ON relacionamento_envios (cliente_id, enviado_em);
CREATE INDEX IF NOT EXISTS relacionamento_envios_paciente ON relacionamento_envios (cliente_id, paciente_id, tipo);
