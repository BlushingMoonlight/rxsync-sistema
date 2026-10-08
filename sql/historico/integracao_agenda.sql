-- Integração de agenda com plataformas externas (por enquanto: Reservio)
-- Rodar uma vez no Postgres da RXSync, antes de importar o workflow "12 - Integração de agenda".

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Chave usada para criptografar os tokens de API dos clientes. É criada uma única vez, aqui no banco.
CREATE TABLE IF NOT EXISTS config_segredos (
  nome  text PRIMARY KEY,
  valor text NOT NULL
);
INSERT INTO config_segredos (nome, valor)
VALUES ('chave_integracao', encode(gen_random_bytes(32), 'hex'))
ON CONFLICT (nome) DO NOTHING;

-- Uma integração por cliente
CREATE TABLE IF NOT EXISTS integracoes_agenda (
  cliente_id     text PRIMARY KEY,
  plataforma     text NOT NULL,                 -- 'reservio'
  ativo          boolean NOT NULL DEFAULT true,
  token_cripto   bytea,                          -- token da API, criptografado (nunca volta para o navegador)
  business_id    text,                           -- negócio na plataforma
  business_nome  text,
  servico_id     text,                           -- serviço usado quando a assistente marca
  servico_nome   text,
  recurso_id     text,                           -- profissional/agenda (vazio = todos)
  recurso_nome   text,
  opcoes         jsonb NOT NULL DEFAULT '{}',    -- serviços e profissionais lidos da plataforma
  aviso_numero   text,                           -- WhatsApp de alertas da clínica (copiado do cadastro)
  aviso_instancia text,                          -- instância da Evolution da clínica
  fuso           text NOT NULL DEFAULT 'America/Sao_Paulo',
  ordem          text NOT NULL DEFAULT '-updatedAt', -- ordenação aceita pela API ao buscar agendamentos
  cursor_em      timestamptz,                    -- até onde já foi lido
  ultima_sync    timestamptz,
  status         text NOT NULL DEFAULT 'novo',   -- novo | ok | erro
  ultimo_erro    text,
  importar_horarios boolean NOT NULL DEFAULT true, -- usar os horários de atendimento da plataforma na grade da RXSync
  horarios       jsonb,                          -- última grade importada
  horarios_em    timestamptz,
  conectado_em   timestamptz NOT NULL DEFAULT now(),
  atualizado_em  timestamptz NOT NULL DEFAULT now()
);

-- (se a tabela já existia de uma versão anterior deste arquivo)
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS importar_horarios boolean NOT NULL DEFAULT true;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS horarios jsonb;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS horarios_em timestamptz;

-- Vínculo de cada consulta com a plataforma externa
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_plataforma text;  -- 'reservio' quando está ligada a um agendamento de lá
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_id text;          -- id do agendamento na plataforma
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS origem_externa text;      -- 'reservio' quando a consulta foi criada lá (importada)
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_aviso text;       -- cancel_avisado | cancel_plataforma | conflito | falha

CREATE UNIQUE INDEX IF NOT EXISTS agendamentos_externo_uk
  ON agendamentos (cliente_id, externo_plataforma, externo_id) WHERE externo_id IS NOT NULL;
