-- RXSync: correções da auditoria de 23/10/2026 (#189) no PR B da #191.
-- O que é (cada parte com o seu título abaixo):
--   1) link de pagamento pela equipe (#139, item 2): a rx_pagamento_equipe_soltar solta a reserva do envio quando o
--      pedido para antes do WhatsApp (o Asaas não criou o link, o paciente não tem contato ou conversa na caixa da clínica).
--      Antes, a reserva ficava presa 2 minutos e o "Enviar link agora" respondia "já está sendo enviado".
-- Quem usa: workflow 24 (Soltar reserva (equipe)).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE FUNCTION; não muda dado que já existe.
-- Revert: os workflows de antes deste PR não chamam nada daqui; com este arquivo aplicado, eles continuam funcionando.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ========== 1) Soltar a reserva do link de pagamento (#139, item 2) ==========
-- Só solta a reserva que ESTE pedido fez: o 24 só chama quando a rx_pagamento_equipe devolveu ok (reservou) e o envio
-- parou antes do WhatsApp. Consulta já enviada não muda. Devolve true se soltou.
CREATE OR REPLACE FUNCTION rx_pagamento_equipe_soltar(p_cliente text, p_agendamento bigint) RETURNS boolean
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE agendamentos SET pagamento_link_reservado_em = NULL
  WHERE cliente_id = p_cliente AND id = p_agendamento AND pagamento_link_enviado_em IS NULL
    AND pagamento_link_reservado_em IS NOT NULL;
  RETURN FOUND;
END $$;
COMMENT ON FUNCTION rx_pagamento_equipe_soltar(text, bigint) IS 'Solta a reserva do envio do link de pagamento quando o pedido da equipe parou antes do WhatsApp (#139, item 2; sql/062). Quem usa: workflow 24.';
