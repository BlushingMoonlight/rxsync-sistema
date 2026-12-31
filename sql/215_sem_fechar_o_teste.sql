SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/215 · Saem a rx_teste_fechar e a rx_teste_aberto (DEC-398; DEC-351 e DEC-352, sql/193).
-- O que é: as duas funções fechavam o teste aberto de antes da DEC-352 (o inbox_id na caixa do teste): o 23 ao conectar
--   ("Fechar o teste ao conectar" e o "whatsapp" do painel em cache) e o 24 ao abrir o painel. Desde a DEC-352 o teste
--   nunca troca a caixa, o sql/196 devolveu a caixa a quem estava com o teste aberto e, em 15/12/2026, nenhuma clínica
--   tinha o teste aberto. O 23 e o 24 já não as chamam (o PR anterior, publicado antes deste SQL). A rx_leitura_testes
--   (sql/194) tem a regra escrita nela e não depende delas.
-- Quem usa: ninguém.
-- Pode rodar de novo: sim (IF EXISTS). Apaga dado: não (só as duas funções).
-- =====================================================================================================================
SET client_min_messages = warning;

DROP FUNCTION IF EXISTS rx_teste_fechar(text);
DROP FUNCTION IF EXISTS rx_teste_aberto(cadastro);
