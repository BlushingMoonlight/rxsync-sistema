SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/296 · A assinatura nova no Asaas nasce sem a oferta do Pix Automático (DEC-516).
-- O que é: desde 29/10/2026 o Asaas oferece sozinho o débito automático a quem paga uma assinatura criada por API. A
--   rx_asaas_pedido_criar passa a pôr pixAutomaticAuthorizationMode = DISABLED em toda criação de assinatura que vai pela fila (hoje, a
--   clínica reativada: assinatura_recriar). A outra criação é o workflow 30 ("Quem cobrar"), que manda o mesmo campo.
-- Quem usa: todos os que gravam pedido ao Asaas (a Central, o 29, a indicação); o 31 executa.
-- Apaga dado: não. Pode rodar de novo: sim.
-- Refeita inteira a partir do sql/029 (um SQL futuro parte desta versão): rx_asaas_pedido_criar.
-- =====================================================================================================================
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION rx_asaas_pedido_criar(p_cliente text, p_tipo text, p_metodo text, p_caminho text, p_corpo jsonb,
                                                 p_efeito jsonb, p_motivo text, p_sessao bigint) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v bigint;
BEGIN
  IF p_metodo NOT IN ('GET', 'POST', 'DELETE') OR p_caminho !~ '^/[A-Za-z0-9_/?=&.-]+$' THEN
    RAISE EXCEPTION 'Pedido ao Asaas inválido.';
  END IF;
  -- DEC-516: só na criação; na mudança de uma assinatura (/subscriptions/sub_...), o Asaas ignora o campo.
  INSERT INTO central_pedidos_asaas (cliente_id, tipo, metodo, caminho, corpo, efeito, motivo, sessao_id)
  VALUES (p_cliente, p_tipo, p_metodo, p_caminho,
          COALESCE(p_corpo, '{}') || CASE WHEN p_metodo = 'POST' AND p_caminho = '/subscriptions' THEN '{"pixAutomaticAuthorizationMode": "DISABLED"}'::jsonb ELSE '{}'::jsonb END,
          COALESCE(p_efeito, '{}'), left(COALESCE(p_motivo, ''), 300), p_sessao)
  RETURNING id INTO v;
  RETURN v;
END $$;
COMMENT ON FUNCTION rx_asaas_pedido_criar(text, text, text, text, jsonb, jsonb, text, bigint) IS 'Põe um pedido na fila do 31 ao Asaas (sql/029). A assinatura nova vai sem a oferta do Pix Automático (sql/296, DEC-516).';

-- O pedido que já estava na fila e ainda não saiu.
UPDATE central_pedidos_asaas SET corpo = corpo || '{"pixAutomaticAuthorizationMode": "DISABLED"}'::jsonb
 WHERE status = 'pendente' AND metodo = 'POST' AND caminho = '/subscriptions';
