-- RXSync: dados pessoais e prazos (#158, #67, #99, #161, #98 e N-12; DEC-131, DEC-134 e DEC-135; pacote 4b do PR 1 de
--   22/10/2026).
-- O que é (cada parte com o seu título abaixo):
--   1) mini teste do site fora do Telegram (W-02): a lista dos testes (clínica, WhatsApp, conversa) passa a ficar só na
--      Central › Funil (rx_central_tela_funil, cópia do sql/027), por 90 dias, como o pedido de demonstração (DEC-061);
-- Quem usa: workflow 04 (Central), e os outros citados em cada parte.
-- Pode rodar de novo sem problema: CREATE OR REPLACE, ADD COLUMN IF NOT EXISTS e CREATE TABLE IF NOT EXISTS.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão; só os trechos marcados "sql/059" mudam):
--   rx_central_tela_funil (sql/027).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) mini teste fora do Telegram (W-02, DEC-134)

-- rx_central_tela_funil copiada do sql/027. Mudança (sql/059): a lista dos mini testes (os 50 mais novos, 90 dias), que
-- antes ia inteira ao Telegram de Vendas. Só a Central vê (tela_funil); o Telegram leva só a especialidade e a origem.
CREATE OR REPLACE FUNCTION rx_central_tela_funil() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT rx_central_funil_dias(30) || jsonb_build_object(
    'pedidos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criado_em', criado_em, 'nome', nome, 'clinica', clinica, 'email', email,
                  'telefone', telefone, 'sistema_atual', sistema_atual, 'plano_interesse', plano_interesse) ORDER BY criado_em DESC), '[]')
                  FROM (SELECT * FROM pedidos_demonstracao ORDER BY criado_em DESC LIMIT 50) t),
    -- sql/059 (DEC-134): os mini testes, no lugar do Telegram.
    'mini_testes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criado_em', criado_em, 'clinica', clinica,
                  'especialidade', COALESCE(config->>'rotulo', especialidade), 'profissionais', profissionais, 'telefone', telefone,
                  'origem', left(COALESCE(origem, ''), 200), 'mensagens', n_msgs, 'agendamento', agendamento, 'conversa', historico)
                  ORDER BY criado_em DESC), '[]')
                  FROM (SELECT * FROM mini_teste WHERE criado_em > now() - interval '90 days' ORDER BY criado_em DESC LIMIT 50) t));
$$;
