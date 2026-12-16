SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/223 · Os avisos de e-mail recebido: e-mails diferentes viram avisos separados (DEC-406; decisão do Jean de
--   15/12/2026, 21h52, sobre a DEC-404 e o sql/220).
-- O que é:
--   1) rx_aviso_email_marcas(texto): lê do fim do texto do aviso "E-mail recebido" as duas marcas que o workflow 41 põe
--      ("(assunto #xxxxxxxx, mensagem #yyyyyyyy)": 8 letras de um resumo do assunto e da mensagem, que não deixam ler
--      nenhum dos dois, DEC-154) e devolve o resto do texto (quem mandou, pelo domínio) e as duas marcas; "-" é o
--      assunto ou a mensagem vazios;
--   2) rx_central_aviso_chegou (cópia da do sql/220): no tipo email_recebido, o repetido é só o mesmo e-mail: o mesmo
--      remetente (o resto do texto) e o mesmo assunto ou a mesma mensagem. Dois e-mails diferentes da mesma clínica são
--      dois avisos. O aviso sem as marcas (gravado antes do 41 novo) nunca junta. Os outros tipos não mudam.
-- O que não muda: os avisos já gravados (os que o sql/220 juntou não se separam: o texto deles era o mesmo e não diz
--   qual e-mail era; nada é apagado).
-- Quem usa: o gatilho central_avisos_chegou (o workflow 02 e os SQL que gravam aviso); o workflow 41 manda as marcas.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) as marcas do e-mail
CREATE OR REPLACE FUNCTION rx_aviso_email_marcas(p_texto text, OUT resto text, OUT assunto text, OUT mensagem text) LANGUAGE sql IMMUTABLE AS $$
  SELECT m[1], NULLIF(m[2], '-'), NULLIF(m[3], '-')
    FROM (SELECT regexp_match(COALESCE(p_texto, ''), '^(.*) \(assunto #([0-9a-f]{8}|-), mensagem #([0-9a-f]{8}|-)\)$') AS m) x
$$;
COMMENT ON FUNCTION rx_aviso_email_marcas(text) IS 'As marcas do aviso "E-mail recebido" (DEC-406, sql/223): o resto do texto (o remetente, pelo domínio) e as marcas do assunto e da mensagem que o workflow 41 põe no fim; nulas sem a marca ou com o "-" (vazio).';

-- ============================================================ 2) o gatilho de cada aviso novo
-- Copiado do sql/220. Mudança (sql/223, DEC-406): o trecho marcado, a chave do repetido no email_recebido.
CREATE OR REPLACE FUNCTION rx_central_aviso_chegou() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_antes int; e record;
BEGIN
  -- 4) o par fecha o aviso aberto da mesma clínica ou da mesma falha (vai para o Histórico; nada é apagado).
  IF NEW.tipo = 'whatsapp_voltou' AND NEW.cliente_id <> '' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL AND tipo = 'whatsapp_caiu' AND cliente_id = NEW.cliente_id;
  ELSIF NEW.tipo = 'reativado_apos_atraso' AND NEW.cliente_id <> '' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL AND tipo = 'pagamento_atrasado' AND cliente_id = NEW.cliente_id;
  ELSIF NEW.tipo = 'falha_voltou' AND NEW.falha_id IS NOT NULL THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL AND tipo IN ('falha_nova', 'falha_continua') AND falha_id = NEW.falha_id;
  END IF;
  IF NOT rx_aviso_pede_acao(NEW.tipo) THEN
    -- 2) o registro nasce lido: Histórico, sem contador.
    NEW.lido_em := COALESCE(NEW.lido_em, now());
  ELSIF NEW.lido_em IS NULL THEN
    -- 3) o repetido ainda não lido: o novo leva as vezes dele, e o antigo vai para o Histórico.
    -- A trava pela chave: dois avisos iguais ao mesmo tempo entram um depois do outro, e o segundo vê o primeiro.
    PERFORM pg_advisory_xact_lock(hashtext('central_avisos:' || COALESCE(NEW.tipo, '') || ':' || COALESCE(NEW.cliente_id, '') || ':' || COALESCE(NEW.falha_id::text, '')));
    IF NEW.tipo = 'email_recebido' THEN
      -- sql/223 (DEC-406): só o mesmo e-mail junta: o mesmo remetente e o mesmo assunto ou a mesma mensagem (as marcas
      -- do 41). Sem as marcas, cada e-mail é um aviso.
      e := rx_aviso_email_marcas(NEW.texto);
      WITH juntados AS (
        UPDATE central_avisos a SET lido_em = now()
         WHERE a.lido_em IS NULL AND a.tipo = NEW.tipo AND a.cliente_id = NEW.cliente_id AND a.falha_id IS NOT DISTINCT FROM NEW.falha_id
           AND e.resto IS NOT NULL
           AND EXISTS (SELECT 1 FROM rx_aviso_email_marcas(a.texto) x
                        WHERE x.resto = e.resto AND (x.assunto = e.assunto OR x.mensagem = e.mensagem))
        RETURNING a.vezes)
      SELECT COALESCE(sum(vezes), 0)::int INTO v_antes FROM juntados;
    ELSE
      WITH juntados AS (
        UPDATE central_avisos SET lido_em = now()
         WHERE lido_em IS NULL AND tipo = NEW.tipo AND cliente_id = NEW.cliente_id AND falha_id IS NOT DISTINCT FROM NEW.falha_id
           AND (NEW.cliente_id <> '' OR NEW.falha_id IS NOT NULL OR texto = NEW.texto)
        RETURNING vezes)
      SELECT COALESCE(sum(vezes), 0)::int INTO v_antes FROM juntados;
    END IF;
    NEW.vezes := COALESCE(NEW.vezes, 1) + v_antes;
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_central_aviso_chegou() IS 'Antes de gravar cada aviso da Central (DEC-404, sql/220): o par fecha o aberto (WhatsApp, atraso, falha), o registro nasce lido e o repetido não lido vira um só com as vezes somadas (o antigo fica lido, no Histórico). No e-mail recebido, só o mesmo e-mail (o mesmo remetente e o mesmo assunto ou a mesma mensagem) junta (DEC-406, sql/223).';

SELECT rx_leitura_liberar();
