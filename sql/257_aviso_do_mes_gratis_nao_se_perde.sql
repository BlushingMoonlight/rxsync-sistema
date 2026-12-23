SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/257 · O aviso à equipe do e-mail do mês grátis: não diz que o mês vale quando ele não vale, e não se perde (DEC-457).
-- O que é:
--   1) rx_indicacao_mes_vale: o mês ganho ainda vale? Não, com a indicação em nao_valeu, o pagamento estornado ou quem
--      indicou de saída (os meses acabam com o contrato, Q-IND-9). Fora do programa, vale: o que já ganhou fica (DEC-428).
--      Sem isso, o aviso das 23 horas dizia "O mês grátis continua valendo" também nesses casos;
--   2) a coluna aviso_pendente: a rx_indicacao_emails_reservar (a do sql/255, com a mudança) só marca o aviso como pendente
--      e o segura por 30 minutos; a rx_indicacao_email_avisado o dá como feito, depois de ele sair. Se a rodada cair antes, o
--      aviso volta na seguinte (na dúvida, a equipe recebe duas vezes, nunca nenhuma).
-- Não muda a cobrança, o mês grátis nem o e-mail à clínica.
-- Quem usa: o workflow 31 ("Reservar e-mails do mês grátis" e "Confirmar aviso do mês grátis").
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE).
-- =====================================================================================================================

ALTER TABLE indicacao_emails ADD COLUMN IF NOT EXISTS aviso_pendente text NOT NULL DEFAULT '';
COMMENT ON COLUMN indicacao_emails.aviso_pendente IS 'O aviso à equipe que a rodada do 31 pegou e ainda não confirmou (nao_confirmado, prazo, lancado ou sem_email); vazio sem aviso ou depois de confirmado (sql/257, DEC-457).';

-- ============================================================ 1) o mês ainda vale? (o mesmo estorno da rx_indicacao_email_texto)
CREATE OR REPLACE FUNCTION rx_indicacao_mes_vale(p_id bigint) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM indicacoes i WHERE i.id = p_id AND i.mes_ganho_em IS NOT NULL AND i.estado <> 'nao_valeu'
    AND COALESCE((SELECT btrim(COALESCE(q.status, '')) NOT IN ('Cancelado', 'Dados apagados', 'Excluir agora') AND btrim(COALESCE(q.cancelar_em, '')) = ''
                    FROM cadastro q WHERE q.cliente_id = i.quem_indicou ORDER BY q.row_number LIMIT 1), false)
    AND NOT EXISTS (SELECT 1 FROM asaas_fotos f CROSS JOIN LATERAL jsonb_array_elements(f.cobrancas) x
                     WHERE f.cliente_id = i.indicado AND i.pagamento_id <> '' AND x->>'id' = i.pagamento_id
                       AND (x->>'status' LIKE 'REFUND%' OR x->>'status' LIKE 'CHARGEBACK%' OR x->>'status' = 'AWAITING_CHARGEBACK_REVERSAL')));
$$;
COMMENT ON FUNCTION rx_indicacao_mes_vale(bigint) IS 'O mês ganho da indicação ainda vale, para o aviso à equipe? Não, em nao_valeu, com o pagamento da indicada estornado na foto do Asaas ou com quem indicou sem cadastro, cancelada ou com a saída marcada; fora do programa, sim (sql/257, DEC-457).';

-- ============================================================ 2) o aviso só conta depois de sair
CREATE OR REPLACE FUNCTION rx_indicacao_emails_reservar(p_limite integer DEFAULT 20, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (indicacao_id bigint, para text, assunto text, html text, aviso_equipe text) LANGUAGE plpgsql AS $$
#variable_conflict use_column
DECLARE m indicacao_emails; c cadastro; v_local timestamp := p_agora AT TIME ZONE 'America/Sao_Paulo'; v_texto text; v_fim text; v_vale boolean; e jsonb; n int := 0;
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
      UPDATE indicacao_emails x SET aviso_pendente = v_fim, reservado_em = p_agora WHERE x.indicacao_id = m.indicacao_id;
      v_vale := rx_indicacao_mes_vale(m.indicacao_id);
      aviso_equipe := 'O e-mail do mês grátis de ' || COALESCE(rx_central_nome(c), '?') || ' (' || COALESCE(c.cliente_id, '?') || ') ' || CASE v_fim
        WHEN 'nao_confirmado' THEN 'ficou 23 horas sem a confirmação do Resend' || CASE WHEN m.ultimo_erro <> '' THEN ' (' || m.ultimo_erro || ')' ELSE '' END
          || ' e não será tentado de novo. Confira no Resend se ele saiu' || CASE WHEN v_vale THEN ' antes de avisar a clínica.' ELSE '.' END
        WHEN 'prazo' THEN 'não saiu a tempo: a cobrança que o mês grátis tirou venceria em menos de 3 dias. Avise a clínica.'
        ELSE 'não saiu: o mês já foi lançado à mão. Passe a nova data à clínica.' END || CASE WHEN v_vale THEN ' O mês grátis continua valendo.' ELSE '' END;
      n := n + 1; RETURN NEXT; CONTINUE;
    END IF;
    CONTINUE WHEN v_texto NOT IN ('cobranca', 'equipe') OR (m.texto <> '' AND m.texto <> v_texto);
    e := rx_central_email(c, 'Você ganhou 1 mês grátis — RXSync', '<p>A clínica que você indicou pagou a primeira mensalidade e já passaram os 7 dias, então você ganhou 1 mês grátis. '
      || CASE v_texto WHEN 'cobranca' THEN 'Ele vale para a sua próxima cobrança com vencimento daqui a 3 dias ou mais, que não vai sair.'
                      ELSE 'A equipe vai lançar no seu contrato e te passa a nova data.' END || ' Obrigada pela indicação.</p>');
    IF e IS NULL THEN
      CONTINUE WHEN m.ultimo_erro = 'sem e-mail válido no cadastro';
      UPDATE indicacao_emails x SET aviso_pendente = 'sem_email', reservado_em = p_agora WHERE x.indicacao_id = m.indicacao_id;
      aviso_equipe := rx_central_nome(c) || ' (' || c.cliente_id || ') ganhou 1 mês grátis, mas não tem e-mail válido no cadastro. Corrigido o e-mail, o aviso sai sozinho.';
      n := n + 1; RETURN NEXT; CONTINUE;
    END IF;
    UPDATE indicacao_emails x SET texto = v_texto, primeira_em = COALESCE(x.primeira_em, p_agora), reservado_em = p_agora, aviso_pendente = '', tentativas = x.tentativas + 1, ultimo_erro = ''
     WHERE x.indicacao_id = m.indicacao_id;
    para := e->>'para'; assunto := e->>'assunto'; html := e->>'html';
    n := n + 1; RETURN NEXT;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_indicacao_emails_reservar(integer, timestamptz) IS 'O 31 ("Reservar e-mails do mês grátis", sql/255, DEC-454): das 8h às 20h, uma rodada por vez, os e-mails do mês grátis prontos (reservados por 30 minutos, até 23 horas da primeira tentativa) e os avisos à equipe do que não pode sair. Desde o sql/257 (DEC-457), o aviso só conta como dado na rx_indicacao_email_avisado; sem ela, volta 30 minutos depois.';

CREATE OR REPLACE FUNCTION rx_indicacao_email_avisado(p_ids jsonb, p_agora timestamptz DEFAULT now()) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE n integer;
BEGIN
  UPDATE indicacao_emails SET
         encerrado_em = CASE WHEN aviso_pendente = 'sem_email' THEN encerrado_em ELSE p_agora END,
         encerrado_motivo = CASE WHEN aviso_pendente = 'sem_email' THEN encerrado_motivo ELSE aviso_pendente END,
         ultimo_erro = CASE WHEN aviso_pendente = 'sem_email' THEN 'sem e-mail válido no cadastro' ELSE ultimo_erro END,
         reservado_em = NULL, aviso_pendente = ''
   WHERE aviso_pendente <> '' AND enviado_em IS NULL
     AND indicacao_id IN (SELECT v::bigint FROM jsonb_array_elements_text(COALESCE(p_ids, '[]')) v);
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_indicacao_email_avisado(jsonb, timestamptz) IS 'O 31 ("Confirmar aviso do mês grátis", sql/257, DEC-457): os avisos à equipe que saíram contam como dados: o e-mail se encerra ou, sem e-mail válido no cadastro, espera a correção.';

SELECT rx_leitura_liberar();
