-- RXSync: endereço novo do n8n (n8n.rxsync.com.br) nos destinos de avisos de eventos guardados no banco (#90, DEC-052).
-- O que é: troca o nome antigo (rxsync-n8n-e38038-187-127-49-110.sslip.io) pelo novo no endereço de quem recebe os
--   avisos de eventos. Hoje só o receptor de teste da clínica interna (RX-TESTE-INTERNA, /webhook/avisos-teste) pode
--   apontar para o próprio n8n (docs/api.md); se ele não foi cadastrado, este arquivo não muda nada.
-- Quem usa: workflow 27 (Avisos de eventos), que lê avisos_destinos.url para enviar os avisos.
-- Pode rodar de novo sem problema: só mexe em endereço que ainda tem o nome antigo; não apaga nada.
SET client_min_messages = warning;

UPDATE avisos_destinos
   SET url = replace(url, 'rxsync-n8n-e38038-187-127-49-110.sslip.io', 'n8n.rxsync.com.br'),  -- só troca o nome do servidor
       atualizado_em = now()                                                                     -- anota a mudança
 WHERE url LIKE '%rxsync-n8n-e38038-187-127-49-110.sslip.io%';
