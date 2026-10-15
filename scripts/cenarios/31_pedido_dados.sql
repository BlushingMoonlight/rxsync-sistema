-- Banco LOCAL do simulador (depois do 04_central_dados.sql e do 04_clientes_dados.sql): um pedido ao Asaas pendente na
-- fila (atualizar o valor da assinatura sub_teste1 para 599 e, se der certo, gravar asaas_valor). Nunca na produção.
DELETE FROM central_pedidos_asaas;
SELECT rx_asaas_pedido_criar('CLI-TESTE-ESS', 'atualizar_valor', 'POST', '/subscriptions/sub_teste1',
  '{"value": 599, "updatePendingPayments": true}', '{"asaas_valor": "599"}', 'teste', NULL);
