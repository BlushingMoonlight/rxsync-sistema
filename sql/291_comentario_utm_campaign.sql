SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/291 · O que a cadastro.utm_campaign guarda hoje, em português simples (o comentário do sql/121 citava um uso que acabou).
-- O que é: só o comentário da coluna. Nenhum dado, função nem permissão muda. Pode rodar de novo: sim.
-- Quem grava: o workflow 20, pela função do sql/139. Quem lê: a origem do lead (rx_lead_origem_utm), o e-mail do cadastro novo e o aviso à Maria.
-- =====================================================================================================================
COMMENT ON COLUMN cadastro.utm_campaign IS 'O nome da campanha do link por onde a pessoa chegou ao site antes de criar a conta (o utm_campaign do endereço): só letras, números e . _ + -, até 80. Vale o último que veio; vazio = chegou sem campanha. Aparece na origem do lead (sql/291).';
