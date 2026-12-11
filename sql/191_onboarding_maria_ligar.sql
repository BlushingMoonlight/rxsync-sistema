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
--   3) a descrição da maria_eventos diz que o onboarding.parado está ligado;
--   4) o teto do pago parado: a clínica que já pagou e não foi ao ar (o 25 repete o parado_aviso aos 15 e 30 dias e a cada
--      30) gera o onboarding.parado no máximo 3 vezes; depois só o Jean (o aviso interno do 25 segue). O teto é da RXSync, na
--      rx_maria_gatilho_cliente (a do sql/135 com uma condição a mais): conta os onboarding.parado já postos na fila da
--      clínica com 15 dias parada ou mais, fora o do "conectar". O do teste parado no 3º dia (dias_parado 3) e o do "conectar"
--      não entram na conta. A duplicata entre o aviso do "conectar" e o do 3º dia é segurada pela Maria (uma vez por pessoa e
--      por vez aberta).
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

-- ============================================================ 4) o teto de 3 do pago parado
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cliente() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_dias integer;
BEGIN
  -- O 25 grava o parado_aviso no teste parado (3 dias) e no contrato parado (15, 30 e a cada 30 dias); o "Adiar
  -- encerramento" também o regrava no "Aceite registrado", que não é implantação parada.
  IF btrim(NEW.parado_aviso) <> '' AND NEW.parado_aviso IS DISTINCT FROM OLD.parado_aviso
     AND NEW.status IN ('Em teste', 'Aguardando dados', 'Em implantação', 'Pago') AND btrim(NEW.data_golive) = '' THEN
    v_dias := rx_maria_data(NEW.parado_aviso) - rx_maria_data(NEW.data_aceite);
    -- DEC-348: o pago parado (15 dias ou mais) vai à Maria no máximo 3 vezes por clínica; depois, só o Jean.
    IF COALESCE(v_dias, 0) < 15
       OR (SELECT count(*) FROM maria_saida s
            WHERE s.tipo = 'onboarding.parado' AND s.ref_externa = NEW.cliente_id AND s.ocorrencia <> 'conectar'
              AND COALESCE((s.corpo #>> '{dados,dias_parado}')::integer, 0) >= 15) < 3 THEN
      PERFORM rx_maria_evento_cliente('onboarding.parado', NEW.cliente_id, NEW.parado_aviso,
        jsonb_build_object('etapa', NEW.status, 'dias_parado', v_dias));
    END IF;
  END IF;
  -- Só o aviso do 25 (a data AAAA-MM-DD); o 24 grava 'painel <data>' quando a clínica pede para pagar o teste pelo
  -- painel, que não é o teste acabando.
  IF btrim(NEW.trial_aviso) ~ '^\d{4}-\d{2}-\d{2}$' AND btrim(COALESCE(OLD.trial_aviso, '')) = '' THEN
    PERFORM rx_maria_evento_cliente('teste.acabando', NEW.cliente_id, NEW.trial_fim,
      jsonb_build_object('termina_em', NULLIF(NEW.trial_fim, ''), 'plano', NULLIF(NEW.plano, '')));
  END IF;
  IF btrim(NEW.data_golive) <> '' AND btrim(COALESCE(OLD.data_golive, '')) = '' THEN
    PERFORM rx_maria_evento_cliente('cliente.golive', NEW.cliente_id, NEW.data_golive,
      jsonb_build_object('golive_em', NEW.data_golive, 'plano', NULLIF(NEW.plano, '')));
  END IF;
  RETURN NULL;
END $$;
