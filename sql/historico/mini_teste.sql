-- Mini teste do site (index.html, seção "Teste a assistente agora")
-- Rodar uma vez no Postgres da RXSync, antes de ativar o workflow "11 - Mini teste do site".
-- Guarda cada teste: dados que o visitante preencheu, a agenda de exemplo, a conversa e o agendamento.
-- O próprio workflow apaga testes com mais de 90 dias (prazo informado na Política de Privacidade).

CREATE TABLE IF NOT EXISTS mini_teste (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  criado_em     timestamptz NOT NULL DEFAULT now(),
  atualizado_em timestamptz NOT NULL DEFAULT now(),
  telefone      text NOT NULL,              -- WhatsApp do visitante, só dígitos, com 55
  clinica       text NOT NULL,
  especialidade text NOT NULL,              -- chave do modelo pré-configurado (ex.: cardiologia)
  profissionais jsonb NOT NULL DEFAULT '[]', -- até 3 nomes
  config        jsonb NOT NULL DEFAULT '{}', -- serviços, valores e convênios de exemplo usados no teste
  agenda        jsonb NOT NULL DEFAULT '{}', -- dias, horários e ocupados da agenda de exemplo
  historico     jsonb NOT NULL DEFAULT '[]', -- [{r: 'u'|'a', t: texto}]
  n_msgs        int   NOT NULL DEFAULT 0,    -- mensagens já usadas (máximo 5)
  agendamento   jsonb,                       -- consulta marcada no teste, se houver
  origem        text,                        -- página e parâmetros (utm) de onde veio
  ip_hash       text                         -- md5 do IP, só para limitar abuso
);

CREATE INDEX IF NOT EXISTS mini_teste_telefone_idx ON mini_teste (telefone, criado_em);
CREATE INDEX IF NOT EXISTS mini_teste_ip_idx ON mini_teste (ip_hash, criado_em);
CREATE INDEX IF NOT EXISTS mini_teste_criado_idx ON mini_teste (criado_em);
