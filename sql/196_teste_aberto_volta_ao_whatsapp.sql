SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/196 · As clínicas com o teste aberto voltam ao WhatsApp (DEC-352, resposta 2: "conectou, volta sozinho").
-- O que é: o teste antigo trocava o inbox_id da clínica pela caixa do teste, e a assistente parava de responder no
--   WhatsApp até alguém tocar em "Voltar a atender no WhatsApp". O teste novo roda em paralelo (o workflow 23 não
--   troca mais a caixa; o 10 acha a clínica também pela caixa do teste). Este arquivo devolve, uma vez, o inbox_id à caixa
--   do WhatsApp de quem ainda está com o teste aberto, no molde da rx_teste_fechar (sql/193, DEC-351):
--     só age onde o go-live foi feito (data_golive), inbox_id = inbox_id_teste E o inbox_id_whatsapp não está vazio (a
--     regra da rx_teste_aberto); sem a caixa do WhatsApp guardada (quem nunca conectou) ou antes do go-live, fica como está;
--     não mexe no ativo (o testar antigo gravava ativo SIM, e não há como distinguir esse SIM de um legítimo: a lista do
--     PR traz as clínicas com uma marca de pausa, para o Jean decidir uma a uma pela Central) e não apaga nada;
--     a caixa do teste continua guardada (inbox_id_teste): o link do teste segue valendo.
-- A ordem: vem no mesmo PR do 23, do 10 e do 24 novos. A Action aplica os SQL antes de publicar os workflows (uns segundos):
--   nessa janela, o testar antigo poderia trocar a caixa de novo, mas o 24 novo fecha o teste ao abrir o painel, o
--   "Voltar" (o whatsapp do 23) fecha de verdade e o conectar também (rx_teste_fechar): nada fica preso.
-- Quem usa: ninguém depois do Merge (é a correção de uma vez).
-- Pode rodar de novo: sim (rodar de novo não acha ninguém: o inbox_id já é a caixa do WhatsApp). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

UPDATE cadastro
   SET inbox_id = btrim(inbox_id_whatsapp)
 WHERE btrim(COALESCE(data_golive, '')) <> ''                               -- a mesma regra da rx_teste_aberto (sql/193)
   AND btrim(COALESCE(inbox_id, '')) <> ''
   AND btrim(COALESCE(inbox_id, '')) = btrim(COALESCE(inbox_id_teste, ''))
   AND btrim(COALESCE(inbox_id_whatsapp, '')) <> '';
