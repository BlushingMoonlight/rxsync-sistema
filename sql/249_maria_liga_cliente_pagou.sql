SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/249 · Liga na lista de avisos à Maria o primeiro pagamento, que só faz ela parar (DEC-447).
-- O que é: o cliente.pagou (sql/248, DEC-441) entra na maria_eventos da central_config, no fim, sem tirar nenhum tipo e sem
--   repetir. Do lado da Maria (sql/280 e DEC-531 do marialuisa-sistema), ele para o texto que pergunta do fim do teste e o da
--   conta sem WhatsApp, e nunca escreve a ninguém. Enquanto o touch point rxsync.textos_fixos estiver desligado lá, ela só
--   registra que recebeu.
-- Só vale para o pagamento feito daqui em diante: nada é mandado por quem já pagou.
-- Desligar é tirar o cliente.pagou da lista, num SQL por PR.
-- Quem usa: o gatilho do cadastro (rx_maria_gatilho_cliente) e o workflow 44.
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: só a chave maria_eventos.
-- =====================================================================================================================
SET client_min_messages = warning;

UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'cliente.pagou' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',cliente.pagou' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('cliente.pagou' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

-- A descrição da lista.
UPDATE central_config
   SET descricao = replace(descricao, 'cliente.pagou (sql/248, DEC-441: só depois de a Maria conhecer o tipo)', 'cliente.pagou (ligado no sql/249, DEC-447: só faz a Maria parar)')
 WHERE chave = 'maria_eventos';
