SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/191 · Liga o aviso à Maria de quem criou a conta e parou no meio do cadastro (DEC-348, decisão do Jean de 11/12/2026).
-- O que é, no molde do sql/144:
--   1) "Sobre a clínica": o onboarding.parado (o do workflow 25, sql/135, DEC-279) entra na maria_eventos da
--      central_config, sem tirar nenhum tipo e sem repetir (se já estiver lá, nada muda; a lista vazia vira só o
--      onboarding.parado);
--   2) "Conectar o WhatsApp": a chave retomada_maria_conectar (sql/153, DEC-303) passa a SIM; o gatilho
--      rx_retomada_maria_conectar põe o onboarding.parado (etapa conectar_whatsapp) na fila, uma vez por conta, entre 1 hora
--      e 5 dias depois do aceite;
--   3) a descrição da maria_eventos diz que o onboarding.parado está ligado.
-- As chaves são da central_config (configuração, sem segredo); a URL e a chave da Maria seguem na config_segredos. O touch
-- point rxsync.onboarding da Maria já está ligado. Não liga a retomada por e-mail (retomada_email e retomada_consulta_maria
-- seguem como estão).
-- Desligar de novo é tirar o onboarding.parado da lista e pôr a retomada_maria_conectar vazia, num SQL por PR.
-- Quem usa: o workflow 25 (o parado_aviso), o 44 (a entrega) e o rx_retomada_maria_conectar (o de 15 em 15 minutos, 47).
-- Pode rodar de novo: sim (o UPDATE da lista só mexe quando falta o tipo; a chave só muda se ainda não for SIM).
-- =====================================================================================================================

-- ============================================================ 1) o onboarding.parado na lista
UPDATE central_config
   SET valor = CASE WHEN btrim(COALESCE(valor, '')) = '' THEN 'onboarding.parado' ELSE regexp_replace(valor, '\s*,?\s*$', '') || ',onboarding.parado' END,
       atualizado_em = now()
 WHERE chave = 'maria_eventos'
   AND NOT ('onboarding.parado' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',')));

-- ============================================================ 2) a conta sem WhatsApp conectado
UPDATE central_config
   SET valor = 'SIM', atualizado_em = now()
 WHERE chave = 'retomada_maria_conectar' AND upper(btrim(COALESCE(valor, ''))) <> 'SIM';

-- ============================================================ 3) a descrição da lista
UPDATE central_config
   SET descricao = 'Os tipos de aviso à Maria que entram na fila, separados por vírgula. O lead novo (ficha.iniciada, mini_teste.concluido, formulario.enviado) vai sempre que a URL e a chave da Maria existirem, sem depender desta lista (DEC-261, sql/123). A lista decide os outros: do site, ficha.concluida e chat.iniciado (o chat do site, ligado no sql/144, DEC-291); das clínicas, onboarding.parado (ligado no sql/191, DEC-348: quem parou em "Sobre a clínica"; quem parou em "Conectar o WhatsApp" vai também pela chave retomada_maria_conectar), teste.acabando, whatsapp.caiu, whatsapp.voltou, cliente.golive, cliente.cancelamento, cliente.parou e cobranca.atrasada (sql/135, DEC-279). Vazio = só o lead novo, e só com a chave. Muda por SQL num PR, na ordem do plano da Maria (sql/122, DEC-260)'
 WHERE chave = 'maria_eventos';
