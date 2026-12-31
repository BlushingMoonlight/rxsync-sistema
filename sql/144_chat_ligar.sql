SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/144 · Liga o chat do site do lado da RXSync (DEC-291): o chat.iniciado entra na chave maria_eventos.
-- O que é:
--   1) o chat.iniciado entra na maria_eventos da central_config, sem tirar nenhum tipo e sem repetir (se já estiver lá,
--      nada muda; a lista vazia vira só o chat.iniciado). Com ele na lista (e a URL e a chave da Maria na
--      config_segredos), a rx_chat_estado (sql/125) responde "no ar" e o pedido do chat vai à Maria;
--   2) a descrição da chave passa a listar os tipos de hoje e o que a lista decide (achado 10 da revisão da DEC-291).
-- É o último passo da ordem do Merge da DEC-291: depois do sql/143 (sem a caixa, a base legal), do site e do PR da Maria
-- que lê o consentimento.base_legal do chat.iniciado; antes disso, a Maria gravaria a base errada para os pedidos novos.
-- Desligar de novo é tirar o chat.iniciado da lista, num SQL por PR (a janela volta ao formulário de contato no mesmo
-- minuto). O touch point rxsync.chat da Maria já foi ligado pelo Jean em 06/12/2026.
-- Quem usa: o workflow 45 (o estado e o envio, pela rx_chat_estado e pela rx_maria_evento) e o 44 (a entrega).
-- Pode rodar de novo: sim (o UPDATE da lista só mexe quando falta o tipo; a descrição é a mesma).
-- =====================================================================================================================

-- ============================================================ 1) o chat.iniciado na lista
UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'chat.iniciado' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',chat.iniciado' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('chat.iniciado' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

-- ============================================================ 2) a descrição com os tipos de hoje
UPDATE central_config
   SET descricao = 'Os tipos de aviso à Maria que entram na fila, separados por vírgula. O lead novo (ficha.iniciada, mini_teste.concluido, formulario.enviado) vai sempre que a URL e a chave da Maria existirem, sem depender desta lista (DEC-261, sql/123). A lista decide os outros: do site, ficha.concluida e chat.iniciado (o chat do site, ligado no sql/144, DEC-291); das clínicas, onboarding.parado, teste.acabando, whatsapp.caiu, whatsapp.voltou, cliente.golive, cliente.cancelamento, cliente.parou e cobranca.atrasada (sql/135, DEC-279). Vazio = só o lead novo, e só com a chave. Muda por SQL num PR, na ordem do plano da Maria (sql/122, DEC-260)'
 WHERE chave = 'maria_eventos';
