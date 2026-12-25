SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/284 · Os Termos 2026-12-v19 e a Política 2026-12-v44 (DEC-494): as cópias de segurança como elas são (Cláusulas 6.5 e
-- 19.3) e a aprovação do responsável técnico, opcional, com o jeito de registrar antes e depois do go-live (Cláusula 9).
-- O que é: 1) o ajuste termos_aviso_automatico, desligado (DEC-501): a rx_termos_avisos_reservar (workflow 25) não reserva
-- nem grava nada, e nenhum e-mail sai sozinho por causa de uma versão nova; quem avisa as clínicas é o Jean, à mão, e o
-- envio se registra com a rx_termos_aviso_manual (sql/142). Entra antes da linha da v19, na mesma transação; 2) a linha da
-- v19 na termos_versoes, com a data do documento (24/12/2026) e o que muda; a faixa "Termos atualizados" do painel aparece
-- para o aceite, sem data enquanto a clínica não for avisada; 3) a rx_politica_vigente na v44, com a v43 aceita de quem
-- abriu a página antes da troca. Nenhuma outra função muda.
-- Quem usa: 25 (o ajuste); 20, 29 e 32 (os Termos); 20 e 40 (a Política). Entra antes da página no rxsync, no mesmo dia.
-- Pode rodar de novo: sim (ON CONFLICT DO NOTHING; a v19 só entra uma vez). Apaga dado: não.
-- =====================================================================================================================

-- 1) O aviso automático dos Termos fica desligado, para esta versão e para as próximas (decisão do Jean de 24/12/2026).
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('termos_aviso_automatico', 'NAO', 'Aviso dos Termos: com NAO, nenhum e-mail sai sozinho quando os Termos mudam; o Jean avisa as clínicas à mão. Com SIM, o e-mail de 30 dias sai sozinho', 4, true)
ON CONFLICT (chave) DO NOTHING;

-- Cópia da do sql/168, só com a conferência do ajuste no começo.
CREATE OR REPLACE FUNCTION rx_termos_avisos_reservar(p_limite integer DEFAULT 40, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (cliente_id text, versao text, para text, assunto text, html text, vale_em text, tentativa integer, aviso_equipe text)
 LANGUAGE plpgsql
AS $function$
#variable_conflict use_column
DECLARE
  v_local timestamp := p_agora AT TIME ZONE 'America/Sao_Paulo'; v_hoje date := v_local::date; a termos_versoes; c cadastro;
  v_vale date; v_antes text; v_corpo text; v_lista text; v_extra text; e jsonb; x termos_versoes; v_tent integer;
BEGIN
  -- sql/284 (DEC-501): desligado (o padrão), nada é reservado nem gravado: nem o e-mail, nem o aviso de "sem e-mail
  -- válido". Quem avisa é o Jean, à mão, e o envio se registra com a rx_termos_aviso_manual.
  IF upper(btrim(rx_central_cfg('termos_aviso_automatico'))) <> 'SIM' THEN RETURN; END IF;
  IF extract(hour FROM v_local) < 8 OR extract(hour FROM v_local) >= 20 THEN RETURN; END IF;
  IF NOT pg_try_advisory_xact_lock(hashtext('rx_termos_avisos_reservar')) THEN RETURN; END IF;
  a := rx_termos_atual(v_hoje);
  IF a.versao IS NULL THEN RETURN; END IF;
  -- sql/168: a leva do mesmo dia vira um aviso só (a versão ou a mudança nova espera o dia seguinte).
  IF (COALESCE(a.mudou_em, a.criado_em) AT TIME ZONE 'America/Sao_Paulo')::date >= v_hoje THEN RETURN; END IF;
  v_vale := GREATEST(v_hoje, a.publicada_em) + 30;
  -- Sem e-mail válido: o aviso ao Jean, uma vez por clínica e por versão.
  FOR c IN
    SELECT k.* FROM cadastro k
     WHERE rx_termos_com_conta(k) AND NOT rx_termos_email_valido(k.email) AND NOT rx_termos_aceitou(k.cliente_id, a.versao)
       AND NOT EXISTS (SELECT 1 FROM termos_avisos t WHERE t.cliente_id = k.cliente_id AND t.versao = a.versao)
     ORDER BY k.row_number
  LOOP
    INSERT INTO termos_avisos AS t (cliente_id, versao, email, versao_antes, ultimo_erro)
    VALUES (c.cliente_id, a.versao, '', COALESCE(rx_termos_ultima_aceita(c.cliente_id), ''), 'sem e-mail válido no cadastro')
    ON CONFLICT ON CONSTRAINT termos_avisos_cliente_id_versao_key DO NOTHING;
    IF FOUND THEN
      cliente_id := c.cliente_id; versao := a.versao; para := ''; assunto := ''; html := ''; vale_em := ''; tentativa := 0;
      aviso_equipe := 'A clínica ' || c.cliente_id || ' não tem e-mail válido no cadastro: o aviso de 30 dias dos Termos ' || a.versao
        || ' não saiu. Ela segue na versão anterior; corrigido o e-mail, o aviso sai na rodada seguinte.';
      RETURN NEXT;
    END IF;
  END LOOP;
  FOR c IN
    SELECT k.* FROM cadastro k
     WHERE rx_termos_com_conta(k) AND rx_termos_email_valido(k.email) AND NOT rx_termos_aceitou(k.cliente_id, a.versao)
       AND NOT EXISTS (SELECT 1 FROM termos_avisos t WHERE t.cliente_id = k.cliente_id AND t.versao = a.versao
                        AND (t.enviado_em IS NOT NULL OR t.reservado_em > p_agora - interval '30 minutes'))
     ORDER BY k.row_number LIMIT GREATEST(COALESCE(p_limite, 40), 0)
  LOOP
    v_antes := COALESCE(rx_termos_ultima_aceita(c.cliente_id), '');
    INSERT INTO termos_avisos AS t (cliente_id, versao, email, versao_antes, reservado_em)
    VALUES (c.cliente_id, a.versao, lower(btrim(c.email)), v_antes, p_agora)
    ON CONFLICT ON CONSTRAINT termos_avisos_cliente_id_versao_key DO UPDATE
      SET reservado_em = EXCLUDED.reservado_em, email = EXCLUDED.email, versao_antes = EXCLUDED.versao_antes
      WHERE t.enviado_em IS NULL AND (t.reservado_em IS NULL OR t.reservado_em <= p_agora - interval '30 minutes')
    RETURNING t.tentativas INTO v_tent;
    IF NOT FOUND THEN CONTINUE; END IF;   -- outra rodada pegou ou o aviso já saiu: não devolve
    -- O que muda nesta versão e, para quem está numa versão mais antiga, o das versões do meio (as que têm o que mudou).
    SELECT string_agg('<li>' || CASE WHEN m->>'titulo' <> '' THEN '<strong>' || rx_html(m->>'titulo') || '</strong> ' ELSE '' END || rx_html(m->>'texto') || '</li>', '' ORDER BY n)
      INTO v_lista FROM jsonb_array_elements(a.mudancas) WITH ORDINALITY AS z(m, n);
    v_extra := '';
    FOR x IN SELECT * FROM termos_versoes v WHERE rx_termos_num(v.versao) < rx_termos_num(a.versao)
               AND rx_termos_num(v.versao) > COALESCE(rx_termos_num(v_antes), 0) AND jsonb_array_length(v.mudancas) > 0
             ORDER BY rx_termos_num(v.versao) DESC LOOP
      SELECT v_extra || '<p>Se a sua clínica está numa versão anterior à ' || rx_html(x.versao) || ', valem também as mudanças dessa versão:</p><ul>'
          || string_agg('<li>' || CASE WHEN m->>'titulo' <> '' THEN '<strong>' || rx_html(m->>'titulo') || '</strong> ' ELSE '' END || rx_html(m->>'texto') || '</li>', '' ORDER BY n) || '</ul>'
        INTO v_extra FROM jsonb_array_elements(x.mudancas) WITH ORDINALITY AS z(m, n);
    END LOOP;
    v_corpo := '<p>Olá,</p>'
      || '<p>Publicamos uma versão nova dos Termos de Uso da RXSync, a ' || rx_html(a.versao) || '. Ela passa a valer para a sua clínica depois de <strong>'
      || rx_termos_data_texto(v_vale) || '</strong> (30 dias depois deste aviso). Se preferir, você pode aceitar antes, pela faixa "Termos atualizados" do painel.</p>'
      || CASE WHEN COALESCE(v_lista, '') <> '' THEN '<p>O que muda:</p><ul>' || v_lista || '</ul>' ELSE '' END
      || v_extra
      || '<p>O texto completo, com a lista do que mudou, está em: <a href="https://rxsync.com.br/termos/' || rx_html(a.versao) || '.html">https://rxsync.com.br/termos/'
      || rx_html(a.versao) || '.html</a></p>'
      || '<p>' || CASE WHEN a.nota <> '' THEN rx_html(a.nota) || ' ' ELSE '' END
      || 'Se a clínica continuar usando a RXSync depois de <strong>' || rx_termos_data_texto(v_vale) || '</strong>, a versão nova passa a valer (cláusula 20.4). '
      || 'Se entender que a mudança prejudica a sua clínica, você pode encerrar o contrato sem custo até essa data (cláusula 20.3). '
      || 'Para isso, ou para qualquer dúvida, responda este e-mail.</p>'
      || '<p>Equipe RXSync</p>';
    e := rx_painel_email(c.email, 'Os Termos de Uso da RXSync mudaram (versão ' || a.versao || ')', v_corpo);
    cliente_id := c.cliente_id; versao := a.versao; para := e->>'para'; assunto := e->>'assunto'; html := e->>'html'; vale_em := to_char(v_vale, 'YYYY-MM-DD');
    tentativa := COALESCE(v_tent, 0) + 1; aviso_equipe := '';
    RETURN NEXT;
  END LOOP;
END $function$;
COMMENT ON FUNCTION rx_termos_avisos_reservar(integer, timestamptz) IS 'O aviso de 30 dias dos Termos (sql/142, DEC-290; o dia seguinte no sql/168, DEC-321; o ajuste no sql/284, DEC-501): só com a termos_aviso_automatico em SIM (o padrão é NAO, e então nada é reservado nem gravado); uma rodada por vez (trava de transação); só a partir do dia seguinte ao da última mudança da versão mais nova (a leva do mesmo dia vira um aviso só); a clínica com conta sem e-mail válido vira um aviso ao Jean (uma vez por versão); até p_limite clínicas com conta ainda sem aviso da versão mais nova, das 8h às 20h, com o e-mail montado, a data (hoje + 30, que entra na chave de idempotência) e o número da tentativa; reserva por 30 minutos e só devolve a linha que mudou. Quem usa: workflow 25 ("Reservar avisos dos Termos").';

-- 2) Os Termos v19.
INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-12-v19', '2026-12-24', jsonb_build_array(
     jsonb_build_object('titulo', 'As cópias de segurança (Cláusulas 6.5 e 19.3):',
       'texto', 'os Termos passam a dizer que o servidor da RXSync é copiado pelo serviço do provedor de hospedagem, em regra uma vez por semana. Não há cópia diária: numa restauração, o que foi registrado depois da última cópia pode se perder. As cópias não servem para recuperar os dados de uma clínica em separado, e não há prazo de restauração assumido. O que for eliminado no fim do contrato sai também das cópias em até 30 dias.'),
     jsonb_build_object('titulo', 'A aprovação do conteúdo pelo responsável técnico (Cláusulas 9.1, 9.2 e 9.4):',
       'texto', 'continua opcional. Antes de a assistente entrar no ar, ela é registrada no painel; depois, a clínica que quiser pode mandá-la por escrito à RXSync.')),
   'Nada muda no seu plano, no valor nem na cobrança.')
ON CONFLICT (versao) DO NOTHING;

-- 3) A Política v44.
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v44', 'aceitas', '["2026-12-v43", "2026-12-v44"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; as versões, cada uma no SQL dela: a v42 no sql/265, a v43 no sql/276, a v44 no sql/284, DEC-494): a versão e as que as páginas ainda podem mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';
