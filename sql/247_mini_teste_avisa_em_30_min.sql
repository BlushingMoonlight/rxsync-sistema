SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/247 · O mini teste avisa a Maria em 30 minutos, não em 6 horas (DEC-440).
-- O que é:
--   1) rx_maria_tem_conta(telefone): se o telefone é de quem já criou a conta;
--   2) o mini teste que parou no meio (de 1 a 4 mensagens) entra na fila 30 minutos depois da última mensagem (antes, 6
--      horas depois de começar); o que usou as 5, na hora, como já era;
--   3) quem já criou a conta não gera o aviso, e o que estava esperando na fila fica como "venceu".
-- Um aviso por teste, como antes: quem voltou e chegou à 5ª mensagem depois do aviso não gera outro (o índice único do
-- tipo, do código e da ocorrência).
-- Quem usa: o gatilho do mini_teste (o 40) e o workflow 44 (o lote).
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: não; o teste das últimas 12 horas que ainda esperava
--   as 6 horas entra na primeira rodada do 44.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) quem já criou a conta
CREATE OR REPLACE FUNCTION rx_maria_tem_conta(p_telefone text) RETURNS boolean LANGUAGE sql STABLE AS $$
  -- A chave é a dos cadastros repetidos (sql/213): o DDD e os 8 últimos dígitos, nula no telefone genérico.
  SELECT EXISTS (SELECT 1 FROM cadastro c
    WHERE btrim(COALESCE(c.data_aceite, '')) <> '' AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
      AND btrim(COALESCE(c.status, '')) NOT IN ('', 'Lead sem aceite', 'Excluir agora', 'Dados apagados', 'Cancelado')
      AND rx_cadastro_tel_chave(p_telefone) IN (rx_cadastro_tel_chave(c.telefone), rx_cadastro_tel_chave(c.dono_whatsapp), rx_cadastro_tel_chave(c.numero_whatsapp)))
$$;
COMMENT ON FUNCTION rx_maria_tem_conta(text) IS 'Se o telefone (o da clínica, o do dono ou o da assistente) é de quem já criou a conta; a cancelada, a apagada e a interna não contam (sql/247, DEC-440). Quem usa: o gatilho do mini teste e a rx_maria_saida_lote.';

-- ============================================================ 2) o gatilho da 5ª mensagem (cópia do sql/122, com a conta)
CREATE OR REPLACE FUNCTION rx_maria_gatilho_mini_teste() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  -- O teste acaba na 5ª mensagem; o que para antes entra pela rx_maria_saida_lote, 30 minutos depois da última.
  IF NEW.n_msgs >= 5 AND COALESCE(OLD.n_msgs, 0) < 5 AND NOT rx_maria_tem_conta(NEW.telefone) THEN
    PERFORM rx_maria_evento('mini_teste.concluido', NEW.id::text);
  END IF;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  -- O aviso à Maria nunca derruba o teste do site.
  RAISE WARNING 'rx_maria_gatilho_mini_teste: %', SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_gatilho_mini_teste() IS 'O mini teste que chega à 5ª mensagem vira mini_teste.concluido, menos o de quem já criou a conta (sql/122; sql/247).';

-- ============================================================ 3) o lote (cópia da versão valendo, do sql/246; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_maria_saida_lote(p_limite integer DEFAULT 20)
RETURNS TABLE (evento_id uuid, tipo text, url text, chave text, corpo jsonb) LANGUAGE plpgsql AS $$
DECLARE v_url text; v_chave text; r record;
BEGIN
  -- sql/247 (DEC-440): 30 minutos depois da última mensagem (antes, 6 horas depois de começar), e só quem não tem conta.
  FOR r IN SELECT t.id FROM mini_teste t
            WHERE t.n_msgs BETWEEN 1 AND 4 AND t.atualizado_em < now() - interval '30 minutes' AND t.criado_em > now() - interval '12 hours'
              AND NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.tipo = 'mini_teste.concluido' AND s.ref_externa = t.id::text)
              AND NOT rx_maria_tem_conta(t.telefone)
  LOOP
    PERFORM rx_maria_evento('mini_teste.concluido', r.id::text);
  END LOOP;
  -- sql/135 (DEC-279): a clínica que parou de usar, uma vez por dia (só faz algo com o cliente.parou na maria_eventos).
  PERFORM rx_maria_parados();
  -- sql/246 (DEC-438): o que já tentou e perdeu a razão de ser não vai mais: o cadastro parado de quem concluiu, a
  -- implantação parada de quem saiu dela e a queda do WhatsApp que já voltou.
  UPDATE maria_saida s SET estado = 'venceu', corpo = NULL, fim_em = now()
   WHERE s.estado = 'pendente' AND s.tentativas > 0
     AND ((s.tipo = 'ficha.iniciada' AND EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = s.ref_externa AND btrim(COALESCE(c.data_aceite, '')) <> ''))
       OR (s.tipo = 'onboarding.parado' AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = s.ref_externa AND btrim(COALESCE(c.status, '')) = 'Em implantação'))
       OR (s.tipo = 'whatsapp.caiu' AND EXISTS (SELECT 1 FROM maria_saida v WHERE v.tipo = 'whatsapp.voltou' AND v.ref_externa = s.ref_externa AND v.criado_em > s.criado_em)));
  -- sql/247 (DEC-440): quem criou a conta enquanto o aviso do mini teste esperava não recebe a pergunta do teste.
  UPDATE maria_saida s SET estado = 'venceu', corpo = NULL, fim_em = now()
   WHERE s.estado = 'pendente' AND s.tipo = 'mini_teste.concluido' AND rx_maria_tem_conta(s.corpo #>> '{pessoa,telefone}');
  DELETE FROM maria_saida s WHERE s.estado <> 'pendente' AND s.fim_em < now() - interval '30 days';
  SELECT valor INTO v_url FROM config_segredos WHERE nome = 'maria_url';
  SELECT valor INTO v_chave FROM config_segredos WHERE nome = 'maria_eventos_chave';
  IF COALESCE(btrim(v_url), '') !~ '^https://' OR length(COALESCE(v_chave, '')) < 32 THEN
    -- Desligado: o que passou de 7 dias desiste aqui, sem aviso (nada foi tentado). Com a chave, o vencido vai a uma
    -- última tentativa, e o rx_maria_saida_resultado decide a desistência, que o 44 avisa.
    UPDATE maria_saida s SET estado = 'desistiu', corpo = NULL, fim_em = now()
     WHERE s.estado = 'pendente' AND s.criado_em < now() - interval '7 days';
    RETURN;
  END IF;
  RETURN QUERY
  WITH escolhidos AS (
    SELECT s.evento_id FROM maria_saida s
     WHERE s.estado = 'pendente' AND s.proxima_em <= now()
     ORDER BY s.criado_em LIMIT GREATEST(1, LEAST(COALESCE(p_limite, 20), 100))
     FOR UPDATE SKIP LOCKED)
  UPDATE maria_saida s SET proxima_em = now() + interval '5 minutes'
    FROM escolhidos e WHERE s.evento_id = e.evento_id
  RETURNING s.evento_id, s.tipo, rtrim(btrim(v_url), '/') || '/webhook/api/v1/eventos', v_chave, s.corpo;
END $$;
