-- RXSync: impede que dois clientes tenham o mesmo asaas_cliente_id (auditoria #15).
-- Sem isso, um pagamento do Asaas pode cair na linha errada e marcar o cliente errado como Pago.
-- Quem usa: workflow 30 (Cobrança Asaas), ao identificar o cliente pelo asaas_cliente_id.
-- Pode rodar de novo sem problema: cria o índice só se ainda não existir.
--
-- IMPORTANTE: só cria o índice se NÃO houver duplicados hoje. Se houver, não cria e deixa
-- um aviso no log (NOTICE), para não derrubar a publicação. Nesse caso, limpe os duplicados
-- (cada asaas_cliente_id em uma só linha) e rode de novo este tipo de correção num SQL futuro.

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM cadastro
    WHERE COALESCE(asaas_cliente_id, '') <> ''
    GROUP BY asaas_cliente_id
    HAVING count(*) > 1
  ) THEN
    RAISE NOTICE 'Índice único de asaas_cliente_id NÃO criado: há asaas_cliente_id repetido no cadastro. Limpe os duplicados e crie um SQL novo para refazer o índice.';
  ELSE
    -- Índice parcial: só vale para linhas com asaas_cliente_id preenchido (as vazias não conflitam entre si).
    CREATE UNIQUE INDEX IF NOT EXISTS cadastro_asaas_cliente_uk
      ON cadastro (asaas_cliente_id)
      WHERE COALESCE(asaas_cliente_id, '') <> '';
  END IF;
END $$;
