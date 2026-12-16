SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/226 · As caixas de teste que não existem mais no Chatwoot saem do cadastro (DEC-411).
-- O que é: o inbox_id_teste da CLI-914 (a caixa 40) e o da CLI-904 (a caixa 42) apontam para caixas apagadas do Chatwoot.
--   Este arquivo esvazia esses dois campos, cada um só se ainda tiver exatamente esse número. Nada mais muda.
-- Por que é seguro: quem lê o inbox_id_teste (o 10 para achar a clínica pela caixa, o 23 para reaproveitar a caixa do
--   teste, o 24 nas caixas da conversa, o 25 e o 31 para apagar a caixa) já trata a caixa que não existe como vazia: o 23
--   confere no Chatwoot e, sem a caixa, cria outra; o 10 nunca recebe mensagem de caixa que não existe; o 25 e o 31 apagam
--   com neverError. Com o campo vazio, o comportamento é o mesmo, só sem o número morto.
-- O que não muda: o inbox_id e o inbox_id_whatsapp de ninguém. Os das canceladas (CLI-000 e CLI-916) ficam: o 31 ainda os
--   lê na exclusão da cancelada, e a "Limpar cadastro" de lá os zera. A CLI-915 também fica como está: a caixa dela só vai
--   ao cadastro no go-live (o "Resolver inbox" do 23 acha a caixa pela instância), e gravar antes faria o painel (24)
--   achar que o WhatsApp já conectou.
-- Quem usa: este arquivo (uma vez) e o teste scripts/cenarios/73_caixas_teste_sql226_teste.sql.
-- Pode rodar de novo: sim (só muda o campo que ainda tiver o número). Apaga dado: só os dois números de caixas que não
--   existem mais.
-- =====================================================================================================================
UPDATE cadastro SET inbox_id_teste = ''
 WHERE (cliente_id = 'CLI-914' AND btrim(COALESCE(inbox_id_teste, '')) = '40')
    OR (cliente_id = 'CLI-904' AND btrim(COALESCE(inbox_id_teste, '')) = '42');
