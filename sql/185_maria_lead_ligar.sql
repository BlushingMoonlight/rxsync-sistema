SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/185 · A entrada do lead atualizado pela Maria liga (DEC-341, o passo 3 da ordem de ligar do #447): a chave
--   maria_lead_atualizado da central_config passa a SIM.
-- O que é: com a chave ligada, o workflow 48 (POST /webhook/maria/lead) deixa de responder 503 e a
--   rx_maria_lead_atualizado (sql/182) passa a conferir e gravar o lead.atualizado da Maria: o estado e a hora na
--   maria_lead_eventos e a marca da Maria na leads_marcas ("Em conversa" ou "Não quis"). Nenhuma função muda; a descrição
--   da chave na central_config passa a dizer quando ela ligou.
-- Só entra depois de: o sql/182 e o workflow 48 (o #447), a Política v37 em vigor (sql/183) e o lado da Maria, o envio
--   desligado (marialuisa-sistema#223, DEC-396). Depois do Merge, o Jean liga o envio pela Maria ("liga rxsync.lead").
-- Quem usa: o workflow 48, sem mudar nó (pela função do sql/182).
-- Pode rodar de novo: sim (o mesmo UPDATE). Desligar é outro PR, com a chave vazia de novo (a Maria recebe 503 e tenta
--   depois).
-- =====================================================================================================================

UPDATE central_config
   SET valor = 'SIM',
       descricao = 'A entrada do lead.atualizado da Maria (workflow 48): vazio = desligada (tudo recebe 503); SIM = liga. Ligada pelo sql/185 (DEC-341), depois do envio da Maria (marialuisa-sistema#223); desligar é outro PR, só por SQL'
 WHERE chave = 'maria_lead_atualizado';
