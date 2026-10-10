-- RXSync: índices para achar o cliente pelo token sem varrer a tabela toda (auditoria #9 e #25).
-- Os webhooks do painel, onboarding, conexão, integração e assistente passaram a buscar a linha
-- pelo token no próprio SQL (WHERE token_* = ...). Estes índices deixam essa busca rápida conforme
-- o número de clientes cresce. O token_autoedicao já tem índice (criado em sql/historico/11).
-- Quem usa: workflows 22 (token_onboarding) e 23 (token_conexao).
-- Pode rodar de novo sem problema: cria só se ainda não existir.

CREATE INDEX IF NOT EXISTS cadastro_token_onboarding_idx ON cadastro (token_onboarding);
CREATE INDEX IF NOT EXISTS cadastro_token_conexao_idx    ON cadastro (token_conexao);
