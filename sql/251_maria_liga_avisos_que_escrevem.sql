SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/251 · Liga os 4 avisos que fazem a Maria escrever à clínica (DEC-449), por ordem do Jean em 22/12/2026.
-- O que é: o whatsapp.caiu, o whatsapp.voltou, o teste.acabando e o cliente.golive entram na maria_eventos da central_config, no
--   fim, sem tirar nenhum tipo e sem repetir. Do lado da Maria, os touch points deles já estão ligados: desde 11/12/2026, o
--   rxsync.whatsapp_caiu, o rxsync.teste_acabando e o rxsync.checkin; desde 22/12/2026, o rxsync.textos_fixos e o
--   rxsync.teste_abertura. Com este SQL, as mensagens passam a sair.
-- Só vale para o que acontecer daqui em diante: a queda, o fim de teste e o go-live de antes não geram aviso.
-- Desligar é tirar o tipo da lista, num SQL por PR, ou desligar o touch point na Maria.
-- Quem usa: os gatilhos do cadastro e da estado_workflows, e o workflow 44.
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: só a chave maria_eventos.
-- =====================================================================================================================
SET client_min_messages = warning;

UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'whatsapp.caiu' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',whatsapp.caiu' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('whatsapp.caiu' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'whatsapp.voltou' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',whatsapp.voltou' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('whatsapp.voltou' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'teste.acabando' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',teste.acabando' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('teste.acabando' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'cliente.golive' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',cliente.golive' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('cliente.golive' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

-- A descrição da lista.
UPDATE central_config
   SET descricao = descricao || ' Ligados no sql/251 (DEC-449), por ordem do Jean: whatsapp.caiu, whatsapp.voltou, teste.acabando e cliente.golive.'
 WHERE chave = 'maria_eventos' AND descricao NOT LIKE '%sql/251%';
