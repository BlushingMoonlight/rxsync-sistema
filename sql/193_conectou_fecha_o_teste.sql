SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/193 · Conectou o WhatsApp, o teste aberto fecha (DEC-351).
-- O que é: o caso de 11/12/2026 (a clínica do caso de 11/12 ficou parada com o teste aberto). Ao conectar ou reconectar
--   o WhatsApp, o teste aberto fecha sozinho e a assistente volta a atender no WhatsApp, sem clique:
--     rx_teste_aberto(cadastro): a clínica no ar está com o teste aberto (go-live feito, a caixa do WhatsApp guardada e
--       o inbox_id em outra caixa, a do teste). A mesma regra do atendendo_teste do workflow 24;
--     rx_teste_fechar(cliente): fecha o teste aberto (o inbox_id volta à caixa do WhatsApp) e devolve se fechou.
--   O teste aberto antes do go-live já fecha no go-live (o "Ligar o cliente" do 23 grava a caixa do WhatsApp).
-- Quem usa: o workflow 23 ("Fechar o teste ao conectar", no "Reconectar ou trocar o número" e no "Conectar").
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION rx_teste_aberto(c cadastro) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT btrim(COALESCE(c.data_golive, '')) <> ''
     AND btrim(COALESCE(c.inbox_id_whatsapp, '')) <> ''
     AND btrim(COALESCE(c.inbox_id, '')) <> ''
     AND btrim(COALESCE(c.inbox_id, '')) <> btrim(COALESCE(c.inbox_id_whatsapp, ''));
$$;
COMMENT ON FUNCTION rx_teste_aberto(cadastro) IS 'Se a clínica no ar está com o teste aberto: go-live feito, caixa do WhatsApp guardada e o inbox_id em outra caixa (a do teste). A mesma regra do atendendo_teste do workflow 24 (sql/193, DEC-351).';

CREATE OR REPLACE FUNCTION rx_teste_fechar(p_cliente text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE c cadastro;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL OR NOT rx_teste_aberto(c) THEN RETURN false; END IF;
  UPDATE cadastro SET inbox_id = inbox_id_whatsapp WHERE cliente_id = c.cliente_id;
  RETURN true;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_teste_fechar: %', SQLERRM;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_teste_fechar(text) IS 'Fecha o teste aberto da clínica (o inbox_id volta à caixa do WhatsApp) e devolve se fechou; sem teste aberto, ou antes do go-live, fica igual. Nunca dá erro. Quem usa: o 23, ao conectar ou reconectar o WhatsApp (sql/193, DEC-351).';
