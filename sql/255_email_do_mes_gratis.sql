SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/255 · O e-mail à clínica que ganhou 1 mês grátis por indicar outra (DEC-454, a parte 5 do programa de indicação).
-- O que é:
--   1) a tabela indicacao_emails: um e-mail por mês ganho. A linha nasce pelo gatilho, no momento em que a indicação ganha
--      o mês (mes_ganho_em sai de vazio), então nenhum ganho anterior a este arquivo manda e-mail. O gatilho nunca desfaz
--      o mês: se falhar, só avisa no log;
--   2) rx_indicacao_email_texto: qual dos dois textos aprovados pelo Jean (22/12/2026) vale agora, ou nenhum;
--   3) rx_indicacao_emails_reservar: das 8h às 20h, uma rodada por vez, devolve o e-mail pronto (a moldura da P12, ao
--      e-mail do cadastro) ou o aviso à equipe; segura cada linha por 30 minutos. As novas tentativas param 23 horas depois
--      da primeira, porque a chave de idempotência do Resend vale 24 horas: passado isso, repetir poderia duplicar;
--   4) rx_indicacao_email_gravar: grava o envio, só com o id do Resend.
-- Quem usa: o workflow 31, a cada 15 minutos ("Reservar e-mails do mês grátis" e "Gravar e-mail do mês grátis").
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) um e-mail por mês ganho
CREATE TABLE IF NOT EXISTS indicacao_emails (
  indicacao_id bigint PRIMARY KEY REFERENCES indicacoes (id) ON DELETE CASCADE,
  criado_em timestamptz NOT NULL DEFAULT now(),
  texto text NOT NULL DEFAULT '' CHECK (texto IN ('', 'cobranca', 'equipe')),
  primeira_em timestamptz,
  reservado_em timestamptz,
  tentativas integer NOT NULL DEFAULT 0,
  ultimo_erro text NOT NULL DEFAULT '',
  enviado_em timestamptz,
  resend_id text NOT NULL DEFAULT '',
  encerrado_em timestamptz,
  encerrado_motivo text NOT NULL DEFAULT ''
);
COMMENT ON TABLE indicacao_emails IS 'O e-mail do mês grátis à clínica que indicou (sql/255, DEC-454): um por mês ganho, nascido no momento do ganho. Sem endereço, nome nem valor. Sai junto com a indicação.';
COMMENT ON COLUMN indicacao_emails.indicacao_id IS 'A indicação que ganhou o mês (uma linha por indicação: nunca dois e-mails do mesmo mês).';
COMMENT ON COLUMN indicacao_emails.criado_em IS 'Quando o mês foi ganho (a linha nasce pelo gatilho).';
COMMENT ON COLUMN indicacao_emails.texto IS 'O texto da primeira tentativa: cobranca (a próxima cobrança não vai sair) ou equipe (a equipe lança no contrato). Vazio antes dela.';
COMMENT ON COLUMN indicacao_emails.primeira_em IS 'A primeira tentativa de envio; 23 horas depois, ninguém tenta mais (a chave de idempotência do Resend vale 24 horas).';
COMMENT ON COLUMN indicacao_emails.reservado_em IS 'A rodada do 31 que pegou o envio por último; outra só tenta 30 minutos depois.';
COMMENT ON COLUMN indicacao_emails.tentativas IS 'Quantas vezes o envio foi tentado.';
COMMENT ON COLUMN indicacao_emails.ultimo_erro IS 'O motivo da última falha (até 300 letras) ou "sem e-mail válido no cadastro" (o aviso à equipe já saiu).';
COMMENT ON COLUMN indicacao_emails.enviado_em IS 'Quando o Resend aceitou o envio.';
COMMENT ON COLUMN indicacao_emails.resend_id IS 'O id do envio no Resend (a prova do envio).';
COMMENT ON COLUMN indicacao_emails.encerrado_em IS 'Quando o e-mail deixou de poder sair (a equipe foi avisada).';
COMMENT ON COLUMN indicacao_emails.encerrado_motivo IS 'Por que não sai mais: nao_confirmado (23 horas sem o id do Resend), prazo (o vencimento da cobrança removida chegou perto) ou lancado (a equipe lançou o mês antes do e-mail).';

CREATE OR REPLACE FUNCTION rx_indicacao_email_gatilho() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO indicacao_emails (indicacao_id) VALUES (NEW.id) ON CONFLICT (indicacao_id) DO NOTHING;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_indicacao_email_gatilho: %', SQLSTATE;   -- o e-mail nunca desfaz o mês grátis
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_indicacao_email_gatilho() IS 'Gatilho da indicacoes (sql/255, DEC-454): o mês acabou de ser ganho, então nasce o e-mail dele. Nunca dá erro.';
DROP TRIGGER IF EXISTS indicacoes_email_trg ON indicacoes;
CREATE TRIGGER indicacoes_email_trg AFTER UPDATE ON indicacoes
  FOR EACH ROW WHEN (OLD.mes_ganho_em IS NULL AND NEW.mes_ganho_em IS NOT NULL) EXECUTE FUNCTION rx_indicacao_email_gatilho();

-- ============================================================ 2) qual texto vale agora
CREATE OR REPLACE FUNCTION rx_indicacao_email_texto(p_id bigint, p_hoje date DEFAULT NULL) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE i indicacoes; q cadastro; v_hoje date := COALESCE(p_hoje, rx_indicacao_hoje()); v_equipe boolean;
BEGIN
  SELECT * INTO i FROM indicacoes WHERE id = p_id;
  SELECT * INTO q FROM cadastro WHERE cliente_id = i.quem_indicou ORDER BY row_number LIMIT 1;
  -- Quem indicou saiu, está cancelada ou foi tirada do programa; o programa desligado; o ganho que deixou de valer.
  IF i.id IS NULL OR q.cliente_id IS NULL OR i.mes_ganho_em IS NULL OR i.estado = 'nao_valeu' OR NOT rx_indicacao_age()
     OR btrim(COALESCE(q.status, '')) IN ('Cancelado', 'Dados apagados', 'Excluir agora', 'Teste encerrado')
     OR btrim(COALESCE(q.cancelar_em, '')) <> '' OR rx_indicacao_fora(q.cliente_id) THEN RETURN ''; END IF;
  -- O pagamento da indicada estornado depois do ganho, pela foto do Asaas.
  IF EXISTS (SELECT 1 FROM asaas_fotos f CROSS JOIN LATERAL jsonb_array_elements(f.cobrancas) x
              WHERE f.cliente_id = i.indicado AND i.pagamento_id <> '' AND x->>'id' = i.pagamento_id
                AND (x->>'status' LIKE 'REFUND%' OR x->>'status' LIKE 'CHARGEBACK%' OR x->>'status' = 'AWAITING_CHARGEBACK_REVERSAL')) THEN RETURN ''; END IF;
  -- A mesma divisão da rx_indicacao_rodada: o Pix combinado e o anual à vista, a equipe lança.
  v_equipe := upper(btrim(COALESCE(q.pagamento_fora_asaas, ''))) = 'SIM'
           OR (lower(btrim(COALESCE(q._ciclo, ''))) = 'anual' AND lower(btrim(COALESCE(q._forma_pagamento, ''))) = 'avista');
  IF v_equipe AND (i.estado = 'mes_ganho' OR (i.estado = 'conferir' AND i.motivo IN ('pix_combinado', 'anual_a_vista'))) THEN RETURN 'equipe'; END IF;
  IF i.estado <> 'mes_usado' THEN RETURN ''; END IF;
  IF COALESCE(i.cobranca_removida, '') = '' THEN RETURN 'lancado'; END IF;
  -- A cobrança já saiu do Asaas. O texto diz "daqui a 3 dias ou mais": depois disso, ele não vale mais.
  IF i.vencimento_removido IS NULL OR i.vencimento_removido < v_hoje + 3 THEN RETURN 'prazo'; END IF;
  -- E só se ela era mesmo a próxima: a assinatura é a mesma, e nenhuma outra pendente vence antes (a que o Asaas recusou
  -- tirar, ou a de outro mês ganho ainda na fila).
  IF v_equipe OR COALESCE(i.detalhe->'alvo'->>'assinatura', '') <> btrim(COALESCE(q.asaas_assinatura_id, '')) OR EXISTS (
       SELECT 1 FROM asaas_fotos f CROSS JOIN LATERAL jsonb_array_elements(f.cobrancas) x
        WHERE f.cliente_id = q.cliente_id AND x->>'assinatura' = btrim(q.asaas_assinatura_id) AND COALESCE((x->>'taxa')::boolean, false) = false
          AND x->>'status' = 'PENDING' AND COALESCE(x->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$'
          AND (x->>'vencimento')::date >= v_hoje + 3 AND (x->>'vencimento')::date < i.vencimento_removido
          AND NOT EXISTS (SELECT 1 FROM indicacoes o WHERE o.cobranca_removida = x->>'id')) THEN RETURN ''; END IF;
  RETURN 'cobranca';
END $$;
COMMENT ON FUNCTION rx_indicacao_email_texto(bigint, date) IS 'O e-mail do mês grátis agora (sql/255, DEC-454): cobranca (a próxima cobrança já saiu do Asaas), equipe (Pix combinado ou anual à vista), prazo ou lancado (não cabe mais) ou vazio (nada sai por enquanto: a cobrança ainda não saiu, o estorno, quem indicou cancelada ou fora do programa).';

-- ============================================================ 3) o e-mail pronto
CREATE OR REPLACE FUNCTION rx_indicacao_emails_reservar(p_limite integer DEFAULT 20, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (indicacao_id bigint, para text, assunto text, html text, aviso_equipe text) LANGUAGE plpgsql AS $$
#variable_conflict use_column
DECLARE m indicacao_emails; c cadastro; v_local timestamp := p_agora AT TIME ZONE 'America/Sao_Paulo'; v_texto text; v_fim text; e jsonb; n int := 0;
BEGIN
  IF extract(hour FROM v_local) < 8 OR extract(hour FROM v_local) >= 20 THEN RETURN; END IF;
  IF NOT pg_try_advisory_xact_lock(hashtext('rx_indicacao_emails_reservar')) THEN RETURN; END IF;
  FOR m IN SELECT x.* FROM indicacao_emails x WHERE x.enviado_em IS NULL AND x.encerrado_em IS NULL
             AND (x.reservado_em IS NULL OR x.reservado_em <= p_agora - interval '30 minutes') ORDER BY x.criado_em, x.indicacao_id FOR UPDATE LOOP
    EXIT WHEN n >= GREATEST(COALESCE(p_limite, 20), 0);
    SELECT k.* INTO c FROM cadastro k JOIN indicacoes i ON i.quem_indicou = k.cliente_id WHERE i.id = m.indicacao_id ORDER BY k.row_number LIMIT 1;
    v_texto := rx_indicacao_email_texto(m.indicacao_id, v_local::date);
    indicacao_id := m.indicacao_id; para := ''; assunto := ''; html := ''; aviso_equipe := '';
    v_fim := CASE WHEN m.primeira_em <= p_agora - interval '23 hours' THEN 'nao_confirmado' WHEN m.primeira_em IS NULL AND v_texto IN ('prazo', 'lancado') THEN v_texto END;
    IF v_fim IS NOT NULL THEN
      UPDATE indicacao_emails x SET encerrado_em = p_agora, encerrado_motivo = v_fim WHERE x.indicacao_id = m.indicacao_id;
      aviso_equipe := 'O e-mail do mês grátis de ' || COALESCE(rx_central_nome(c), '?') || ' (' || COALESCE(c.cliente_id, '?') || ') ' || CASE v_fim
        WHEN 'nao_confirmado' THEN 'ficou 23 horas sem a confirmação do Resend' || CASE WHEN m.ultimo_erro <> '' THEN ' (' || m.ultimo_erro || ')' ELSE '' END
          || ' e não será tentado de novo. Confira no Resend se ele saiu antes de avisar a clínica.'
        WHEN 'prazo' THEN 'não saiu a tempo: a cobrança que o mês grátis tirou venceria em menos de 3 dias. Avise a clínica.'
        ELSE 'não saiu: o mês já foi lançado à mão. Passe a nova data à clínica.' END || ' O mês grátis continua valendo.';
      n := n + 1; RETURN NEXT; CONTINUE;
    END IF;
    CONTINUE WHEN v_texto NOT IN ('cobranca', 'equipe') OR (m.texto <> '' AND m.texto <> v_texto);
    e := rx_central_email(c, 'Você ganhou 1 mês grátis — RXSync', '<p>A clínica que você indicou pagou a primeira mensalidade e já passaram os 7 dias, então você ganhou 1 mês grátis. '
      || CASE v_texto WHEN 'cobranca' THEN 'Ele vale para a sua próxima cobrança com vencimento daqui a 3 dias ou mais, que não vai sair.'
                      ELSE 'A equipe vai lançar no seu contrato e te passa a nova data.' END || ' Obrigada pela indicação.</p>');
    IF e IS NULL THEN
      CONTINUE WHEN m.ultimo_erro = 'sem e-mail válido no cadastro';
      UPDATE indicacao_emails x SET ultimo_erro = 'sem e-mail válido no cadastro' WHERE x.indicacao_id = m.indicacao_id;
      aviso_equipe := rx_central_nome(c) || ' (' || c.cliente_id || ') ganhou 1 mês grátis, mas não tem e-mail válido no cadastro. Corrigido o e-mail, o aviso sai sozinho.';
      n := n + 1; RETURN NEXT; CONTINUE;
    END IF;
    UPDATE indicacao_emails x SET texto = v_texto, primeira_em = COALESCE(x.primeira_em, p_agora), reservado_em = p_agora, tentativas = x.tentativas + 1, ultimo_erro = ''
     WHERE x.indicacao_id = m.indicacao_id;
    para := e->>'para'; assunto := e->>'assunto'; html := e->>'html';
    n := n + 1; RETURN NEXT;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_indicacao_emails_reservar(integer, timestamptz) IS 'O 31 ("Reservar e-mails do mês grátis", sql/255, DEC-454): das 8h às 20h, uma rodada por vez, os e-mails do mês grátis prontos (reservados por 30 minutos, até 23 horas da primeira tentativa) e os avisos à equipe do que não pode sair.';

-- ============================================================ 4) o resultado do envio
CREATE OR REPLACE FUNCTION rx_indicacao_email_gravar(p_id bigint, p_resend_id text, p_erro text, p_agora timestamptz DEFAULT now()) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_id text := left(btrim(COALESCE(p_resend_id, '')), 120);
BEGIN
  IF v_id <> '' THEN
    UPDATE indicacao_emails SET enviado_em = p_agora, resend_id = v_id, ultimo_erro = '', encerrado_em = NULL, encerrado_motivo = ''
     WHERE indicacao_id = p_id AND enviado_em IS NULL;
  ELSE
    UPDATE indicacao_emails SET ultimo_erro = left(COALESCE(NULLIF(btrim(p_erro), ''), 'o Resend não devolveu o id do envio'), 300)
     WHERE indicacao_id = p_id AND enviado_em IS NULL;
  END IF;
  RETURN jsonb_build_object('gravado', FOUND, 'enviado', v_id <> '');
END $$;
COMMENT ON FUNCTION rx_indicacao_email_gravar(bigint, text, text, timestamptz) IS 'O 31 ("Gravar e-mail do mês grátis", sql/255, DEC-454): só com o id do Resend o e-mail conta como enviado; sem ele, guarda o motivo e a rodada seguinte tenta de novo com a mesma chave de idempotência.';

SELECT rx_leitura_liberar();
