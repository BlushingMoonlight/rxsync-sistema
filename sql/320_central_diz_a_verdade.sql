-- 320 - O WhatsApp fora do ar na Central e os "Números que ela não responde" (DEC-553).
-- O que é: três consertos, cada um só no trecho.
--     1) rx_central_whatsapp_gravar: o "desde" só recomeça quando o WhatsApp cai ou volta. Antes, uma oscilação entre dois
--        estados de fora do ar ("close", "connecting", "erro") fazia uma queda de dias parecer de agora.
--     2) rx_central_tela_inicio_base: a clínica que a vigia parou porque o WhatsApp caiu continua em "WhatsApp desconectado".
--        Antes, 10 minutos depois da queda, a assistente parava (ativo NAO, DEC-331) e a pendência sumia do Hoje.
--     3) rx_central_validar: os números separados por linha, ponto e vírgula ou barra não viram mais um número só, que a
--        assistente respondia; e o pedaço que não é um telefone com DDD é recusado, como no assistente de gestão (DEC-209).
-- Quem usa: o workflow 05 (o estado do WhatsApp) e o 04 (a Central).
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não.
-- Mudadas só no trecho (um SQL futuro parte desta versão): as três funções acima.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $do$
DECLARE v text := pg_get_functiondef('rx_central_whatsapp_gravar(jsonb)'::regprocedure);
        antes text := $a$CASE WHEN central_whatsapp.estado = EXCLUDED.estado THEN$a$;
BEGIN
  IF strpos(v, 'sql/320') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/320: a rx_central_whatsapp_gravar mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$CASE WHEN (central_whatsapp.estado = 'open') = (EXCLUDED.estado = 'open')   -- sql/320 (DEC-553): só caiu ou voltou recomeça
                   THEN$a$);
END $do$;

DO $do$
DECLARE v text := pg_get_functiondef('rx_central_tela_inicio_base()'::regprocedure);
        antes text := $a$WHERE w.estado <> 'open' AND c.ligado)$a$;
BEGIN
  IF strpos(v, 'sql/320') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/320: a rx_central_tela_inicio_base mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$WHERE w.estado <> 'open' AND (c.ligado OR c.caiu))   -- sql/320 (DEC-553): também a que a vigia parou pela queda
                       $a$);
END $do$;

DO $do$
DECLARE v text := pg_get_functiondef((SELECT p.oid FROM pg_proc p WHERE p.proname = 'rx_central_validar'));
        antes text := $a$unnest(string_to_array(COALESCE(p_valor, ''), ',')) s) z WHERE t <> '';$a$;
BEGIN
  IF strpos(v, 'sql/320') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/320: a rx_central_validar mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$regexp_split_to_table(COALESCE(p_valor, ''), '[,;/\n\r]+') s) z WHERE t <> '';   -- sql/320 (DEC-553)
    IF EXISTS (SELECT 1 FROM unnest(string_to_array(v, ',')) s WHERE s <> '' AND length(s) NOT BETWEEN 10 AND 13) THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Confira os números: cada um com DDD, separados por vírgula.');
    END IF;$a$);
END $do$;
