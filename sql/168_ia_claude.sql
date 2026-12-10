SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/168 · A IA das clínicas passa para o Claude, com a OpenAI de reserva (DEC-321; ADR 0017, item 10, do saas-standards).
-- O que é:
--   1) as duas chaves da entrada no ar, desligadas, num toque em Mais › Ajustes da Central:
--      - ia_claude_interna: o Claude na clínica interna (cadastro.interna = SIM) e na IA da Central (workflow 06);
--      - ia_claude_todas: o Claude em todas as clínicas. Mesmo ligada, uma clínica só passa ao Claude quando os Termos
--        2026-12-v13 (a Anthropic no Anexo II) já valem para ela: aceitou a v13, ou já passou o fim dos 30 dias do aviso
--        dela (cláusula 9 do Anexo II: a inclusão de suboperador é comunicada com 30 dias). Antes disso, ela fica na OpenAI;
--   2) a reserva (o padrão da Maria Luísa, DEC-069 e DEC-160 de lá): o crédito do Claude acabou, a reserva liga sozinha
--      e todas as conversas vão à OpenAI até o workflow 09 ver o Claude de volta (de hora em hora); outro erro do Claude
--      manda só aquela mensagem à OpenAI, com um aviso por dia; a recusa do Claude não vai à OpenAI (aviso por dia). O
--      estado fica em estado_workflows ('ia', 'reserva');
--   3) ia_uso: o consumo por dia, por origem (06, 10 ou 13), provedor e modelo: as chamadas, as falhas e os tokens de
--      entrada, de saída, lidos do cache e gravados no cache. Só números (nenhum texto, nenhum código de clínica);
--      apagado depois de 13 meses;
--   4) rx_ia_escolher(cliente, origem): quem responde esta chamada (o Claude ou a OpenAI), com o modelo e o esforço;
--   5) a Política de Privacidade v34 (rx_politica_vigente; a Anthropic como operadora na IA das clínicas e da Central);
--   6) os Termos 2026-12-v13 ganham a mudança da Anthropic no "O que muda" do aviso de 30 dias (a v13 ainda não foi
--      avisada a ninguém: se já foi, este arquivo para com erro e nada muda), e o aviso de 30 dias só sai no dia seguinte
--      ao da última mudança da versão (termos_versoes.mudou_em): a leva que entra no mesmo dia (os Termos v13 e as
--      Políticas v32, v33 e v34) vira um aviso só, no dia seguinte (rx_termos_avisos_reservar, cópia da do sql/142).
-- Quem usa: o workflow 08 (Perguntar à IA: rx_ia_escolher, rx_ia_uso_registrar, rx_ia_reserva_ligar, rx_ia_falha_avisar),
--   o 09 (Voltar à IA: rx_ia_reserva_ligada, rx_ia_reserva_desligar), o 04 (as chaves, na Central), o 20 (a Política,
--   pela rx_politica_vigente) e o 25 (o aviso dos Termos).
-- Pode rodar de novo: sim (IF NOT EXISTS, ON CONFLICT DO NOTHING, CREATE OR REPLACE; a mudança da v13 só entra uma vez).
-- =====================================================================================================================

-- ============================================================ 1) as chaves da entrada no ar
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('ia_claude_interna', 'NAO', 'IA no Claude (DEC-321), primeiro passo: a clínica interna e a IA da Central respondem pelo Claude, com a OpenAI de reserva. Desligada, tudo segue na OpenAI', 4, false),
  ('ia_claude_todas', 'NAO', 'IA no Claude (DEC-321), segundo passo: todas as clínicas respondem pelo Claude, com a OpenAI de reserva. Ligue depois de um dia sem problema na clínica interna. Cada clínica só passa quando os Termos v13 já valem para ela', 4, false)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 2) o consumo por dia (só números)
CREATE TABLE IF NOT EXISTS ia_uso (
  dia            date    NOT NULL,              -- o dia da chamada (Brasília)
  origem         text    NOT NULL,              -- quem pediu: 06 (IA da Central), 10 (assistente da clínica) ou 13 (assistente de gestão)
  provedor       text    NOT NULL,              -- claude ou openai
  modelo         text    NOT NULL,              -- o modelo que respondeu
  chamadas       integer NOT NULL DEFAULT 0,    -- chamadas que responderam
  falhas         integer NOT NULL DEFAULT 0,    -- chamadas que falharam (erro, crédito acabado ou recusa)
  entrada        bigint  NOT NULL DEFAULT 0,    -- tokens de entrada sem cache
  saida          bigint  NOT NULL DEFAULT 0,    -- tokens de saída (com o raciocínio do modelo)
  cache_leitura  bigint  NOT NULL DEFAULT 0,    -- tokens de entrada lidos do cache (cache_read_input_tokens; na OpenAI, cached_tokens)
  cache_escrita  bigint  NOT NULL DEFAULT 0,    -- tokens de entrada gravados no cache (cache_creation_input_tokens; na OpenAI, cache_write_tokens)
  PRIMARY KEY (dia, origem, provedor, modelo)
);
COMMENT ON TABLE ia_uso IS 'O consumo da IA por dia, origem, provedor e modelo (sql/168, DEC-321): só números, para conferir o cache (ADR 0017, item 10) e o custo. Apagado depois de 13 meses.';
COMMENT ON COLUMN ia_uso.dia IS 'O dia da chamada, em Brasília.';
COMMENT ON COLUMN ia_uso.origem IS 'Quem pediu: 06 (IA da Central), 10 (assistente da clínica) ou 13 (assistente de gestão).';
COMMENT ON COLUMN ia_uso.provedor IS 'Quem respondeu: claude ou openai.';
COMMENT ON COLUMN ia_uso.modelo IS 'O modelo que respondeu.';
COMMENT ON COLUMN ia_uso.chamadas IS 'Chamadas que responderam.';
COMMENT ON COLUMN ia_uso.falhas IS 'Chamadas que falharam (erro, crédito acabado ou recusa); a mensagem seguiu pela reserva quando deu.';
COMMENT ON COLUMN ia_uso.entrada IS 'Tokens de entrada cobrados pelo preço cheio (sem os do cache).';
COMMENT ON COLUMN ia_uso.saida IS 'Tokens de saída, com o raciocínio do modelo.';
COMMENT ON COLUMN ia_uso.cache_leitura IS 'Tokens de entrada lidos do cache (Claude: cache_read_input_tokens; OpenAI: cached_tokens).';
COMMENT ON COLUMN ia_uso.cache_escrita IS 'Tokens de entrada gravados no cache (Claude: cache_creation_input_tokens; OpenAI: cache_write_tokens).';

-- Soma uma chamada. p: {origem, provedor, modelo, ok, entrada, saida, cache_leitura, cache_escrita}. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_ia_uso_registrar(p jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  v_origem text := left(regexp_replace(COALESCE(p->>'origem', ''), '[^0-9]', '', 'g'), 2);
  v_prov text := CASE WHEN p->>'provedor' IN ('claude', 'openai') THEN p->>'provedor' ELSE 'outro' END;
  v_modelo text := left(regexp_replace(COALESCE(p->>'modelo', ''), '[^a-zA-Z0-9._-]', '', 'g'), 60);
  n bigint;
BEGIN
  IF v_origem NOT IN ('06', '10', '13') THEN RETURN false; END IF;
  INSERT INTO ia_uso AS u (dia, origem, provedor, modelo, chamadas, falhas, entrada, saida, cache_leitura, cache_escrita)
  VALUES (rx_central_hoje(), v_origem, v_prov, v_modelo,
          CASE WHEN (p->>'ok')::boolean IS TRUE THEN 1 ELSE 0 END, CASE WHEN (p->>'ok')::boolean IS TRUE THEN 0 ELSE 1 END,
          GREATEST(COALESCE((p->>'entrada')::bigint, 0), 0), GREATEST(COALESCE((p->>'saida')::bigint, 0), 0),
          GREATEST(COALESCE((p->>'cache_leitura')::bigint, 0), 0), GREATEST(COALESCE((p->>'cache_escrita')::bigint, 0), 0))
  ON CONFLICT (dia, origem, provedor, modelo) DO UPDATE SET
    chamadas = u.chamadas + EXCLUDED.chamadas, falhas = u.falhas + EXCLUDED.falhas, entrada = u.entrada + EXCLUDED.entrada,
    saida = u.saida + EXCLUDED.saida, cache_leitura = u.cache_leitura + EXCLUDED.cache_leitura, cache_escrita = u.cache_escrita + EXCLUDED.cache_escrita;
  -- A limpeza dos 13 meses, uma vez por dia (a primeira chamada do dia grava a marca em avisos_internos_dia).
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('ia_uso_limpeza', rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING 1 INTO n;
  IF n IS NOT NULL THEN DELETE FROM ia_uso WHERE dia < rx_central_hoje() - interval '13 months'; END IF;
  RETURN true;
EXCEPTION WHEN others THEN RETURN false;
END $$;
COMMENT ON FUNCTION rx_ia_uso_registrar(jsonb) IS 'Soma uma chamada da IA no consumo do dia (sql/168, DEC-321): só números; nunca dá erro. Quem usa: workflow 08 ("Registrar o uso").';

-- ============================================================ 3) a reserva
-- O estado: estado_workflows ('ia', 'reserva') = {"ligada": true|false, "desde": "...", "motivo": "credito"}.
CREATE OR REPLACE FUNCTION rx_ia_reserva_ligada() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT (valor->>'ligada')::boolean FROM estado_workflows WHERE workflow = 'ia' AND chave = 'reserva'), false);
$$;
COMMENT ON FUNCTION rx_ia_reserva_ligada() IS 'A reserva da IA está ligada (o crédito do Claude acabou e tudo vai à OpenAI)? sql/168, DEC-321.';

-- Liga a reserva. Devolve true só para quem ligou (o aviso sai uma vez).
CREATE OR REPLACE FUNCTION rx_ia_reserva_ligar(p_motivo text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_antes boolean;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_ia_reserva'));
  v_antes := rx_ia_reserva_ligada();
  IF v_antes THEN RETURN false; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor, atualizado_em)
  VALUES ('ia', 'reserva', jsonb_build_object('ligada', true, 'desde', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI'), 'motivo', left(COALESCE(p_motivo, ''), 40)), now())
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_ia_reserva_ligar(text) IS 'Liga a reserva da IA (o crédito do Claude acabou): tudo vai à OpenAI até o 09 ver o Claude de volta. Devolve true só na troca, para o aviso sair uma vez (sql/168, DEC-321).';

-- Desliga a reserva. Devolve true só para quem desligou.
CREATE OR REPLACE FUNCTION rx_ia_reserva_desligar() RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_ia_reserva'));
  IF NOT rx_ia_reserva_ligada() THEN RETURN false; END IF;
  UPDATE estado_workflows SET valor = jsonb_build_object('ligada', false, 'desde', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI'), 'motivo', ''), atualizado_em = now()
   WHERE workflow = 'ia' AND chave = 'reserva';
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_ia_reserva_desligar() IS 'Desliga a reserva da IA (o Claude voltou, workflow 09). Devolve true só na troca, para o aviso sair uma vez (sql/168, DEC-321).';

-- Um aviso por dia de cada assunto (a falha do Claude que foi à OpenAI, a recusa). Devolve true só no primeiro do dia.
CREATE OR REPLACE FUNCTION rx_ia_falha_avisar(p_assunto text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_ok boolean;
BEGIN
  IF p_assunto NOT IN ('erro', 'recusa', 'openai') THEN RETURN false; END IF;
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('ia_' || p_assunto, rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING true INTO v_ok;
  RETURN COALESCE(v_ok, false);
END $$;
COMMENT ON FUNCTION rx_ia_falha_avisar(text) IS 'O aviso de falha da IA sai uma vez por dia por assunto (erro do Claude, recusa, falha da OpenAI): sql/168, DEC-321.';

-- ============================================================ 4) quem responde
-- Os Termos 2026-12-v13 (a Anthropic no Anexo II) já valem para esta clínica? Aceitou a v13 ou uma mais nova, ou já
-- passou o fim dos 30 dias do aviso da v13 (ou de uma mais nova) que recebeu.
CREATE OR REPLACE FUNCTION rx_ia_claude_termos_ok(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE(rx_termos_num(rx_termos_ultima_aceita(p_cliente)), 0) >= 13
      OR EXISTS (SELECT 1 FROM termos_avisos t WHERE t.cliente_id = p_cliente AND rx_termos_num(t.versao) >= 13
                    AND t.enviado_em IS NOT NULL AND t.vale_em IS NOT NULL AND rx_central_hoje() > t.vale_em);
$$;
COMMENT ON FUNCTION rx_ia_claude_termos_ok(text) IS 'Os Termos v13, com a Anthropic no Anexo II, já valem para a clínica (aceite da v13 ou mais nova, ou o fim dos 30 dias do aviso)? Só então ela pode passar ao Claude (sql/168, DEC-321).';

-- Quem responde: {"provedor": "claude"|"openai", "modelo", "esforco", "reserva"}. p_origem: 06, 10 ou 13. Nunca dá erro
-- (na dúvida, a OpenAI, que é o que já roda hoje).
CREATE OR REPLACE FUNCTION rx_ia_escolher(p_cliente text, p_origem text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_reserva boolean := rx_ia_reserva_ligada();
  v_interna boolean := upper(btrim(rx_central_cfg('ia_claude_interna'))) = 'SIM';
  v_todas boolean := upper(btrim(rx_central_cfg('ia_claude_todas'))) = 'SIM';
  v_cli_interna boolean := EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = COALESCE(p_cliente, '') AND upper(btrim(COALESCE(interna, ''))) = 'SIM');
  v_claude boolean;
BEGIN
  IF p_origem = '06' THEN v_claude := v_interna OR v_todas;
  ELSIF p_origem IN ('10', '13') THEN
    v_claude := (v_interna AND v_cli_interna) OR (v_todas AND (v_cli_interna OR rx_ia_claude_termos_ok(COALESCE(p_cliente, ''))));
  ELSE v_claude := false;
  END IF;
  IF v_claude AND NOT v_reserva THEN
    -- O Sonnet 5.5 nas três (conversa com ferramentas); o esforço baixo na conversa com o paciente e com o dono, o médio
    -- na Central (várias consultas antes de responder). O Haiku 5.5 fica para as tarefas simples (o 09 confere com ele).
    RETURN jsonb_build_object('provedor', 'claude', 'modelo', 'claude-sonnet-5-5', 'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false);
  END IF;
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-5.6-luna', 'esforco', 'none', 'reserva', v_claude AND v_reserva);
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('provedor', 'openai', 'modelo', 'gpt-5.6-luna', 'esforco', 'none', 'reserva', false);
END $$;
COMMENT ON FUNCTION rx_ia_escolher(text, text) IS 'Quem responde a chamada da IA (sql/168, DEC-321): o Claude (Sonnet 5.5) com as chaves ia_claude_interna (a clínica interna e a Central) ou ia_claude_todas (as clínicas com os Termos v13 valendo), fora da reserva; senão, a OpenAI de hoje. Quem usa: workflow 08 ("Escolher o provedor").';

-- ============================================================ 5) a Política v34
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v34', 'aceitas', '["2026-12-v33", "2026-12-v34"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303; v34 no sql/168, DEC-321, a Anthropic na IA das clínicas): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';

-- ============================================================ 6) os Termos v13 e o aviso único da leva
ALTER TABLE termos_versoes ADD COLUMN IF NOT EXISTS mudou_em timestamptz;
UPDATE termos_versoes SET mudou_em = criado_em WHERE mudou_em IS NULL;
ALTER TABLE termos_versoes ALTER COLUMN mudou_em SET DEFAULT now();
COMMENT ON COLUMN termos_versoes.mudou_em IS 'A última mudança da linha (a entrada ou uma mudança no que muda; sql/168, DEC-321). O aviso de 30 dias da versão só sai a partir do dia seguinte (Brasília): as versões e as mudanças que entram no mesmo dia viram um aviso só.';

-- A Anthropic entra no "O que muda" da v13, que ainda não foi avisada a ninguém. Se algum aviso da v13 já saiu (ou está
-- reservado), a v13 avisada não falava da Anthropic: para aqui, nada muda, e a Anthropic vira uma versão nova num PR
-- próprio (o Claude não liga para as clínicas antes disso, pela rx_ia_claude_termos_ok).
DO $$
DECLARE v_item jsonb := jsonb_build_object('titulo', 'A Anthropic como suboperadora (Anexo II, item 9):',
  'texto', 'as respostas da assistente virtual e do assistente de gestão passam a ser geradas pela Anthropic, nos Estados Unidos, com a OpenAI como reserva quando a Anthropic não responde. A OpenAI continua transcrevendo os áudios e lendo as fotos e os documentos enviados pelos pacientes. Os dados enviados são os mesmos de hoje.');
BEGIN
  IF EXISTS (SELECT 1 FROM termos_versoes WHERE versao = '2026-12-v13' AND NOT mudancas @> jsonb_build_array(v_item)) THEN
    IF EXISTS (SELECT 1 FROM termos_avisos WHERE versao = '2026-12-v13' AND (enviado_em IS NOT NULL OR reservado_em IS NOT NULL)) THEN
      RAISE EXCEPTION 'sql/168: o aviso dos Termos 2026-12-v13 já saiu para alguma clínica; a Anthropic precisa de uma versão nova dos Termos (DEC-321)';
    END IF;
    UPDATE termos_versoes SET mudancas = mudancas || jsonb_build_array(v_item), mudou_em = now() WHERE versao = '2026-12-v13';
  END IF;
END $$;

-- rx_termos_avisos_reservar copiada do sql/142. Mudança (sql/168, DEC-321): o aviso da versão mais nova só sai a partir
-- do dia seguinte ao da última mudança dela (mudou_em, ou criado_em), em Brasília. O resto é igual.
CREATE OR REPLACE FUNCTION rx_termos_avisos_reservar(p_limite integer DEFAULT 40, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (cliente_id text, versao text, para text, assunto text, html text, vale_em text, tentativa integer, aviso_equipe text)
 LANGUAGE plpgsql
AS $function$
#variable_conflict use_column
DECLARE
  v_local timestamp := p_agora AT TIME ZONE 'America/Sao_Paulo'; v_hoje date := v_local::date; a termos_versoes; c cadastro;
  v_vale date; v_antes text; v_corpo text; v_lista text; v_extra text; e jsonb; x termos_versoes; v_tent integer;
BEGIN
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
COMMENT ON FUNCTION rx_termos_avisos_reservar(integer, timestamptz) IS 'O aviso de 30 dias dos Termos (sql/142, DEC-290; o dia seguinte no sql/168, DEC-321): uma rodada por vez (trava de transação); só a partir do dia seguinte ao da última mudança da versão mais nova (a leva do mesmo dia vira um aviso só); a clínica com conta sem e-mail válido vira um aviso ao Jean (uma vez por versão); até p_limite clínicas com conta ainda sem aviso da versão mais nova, das 8h às 20h, com o e-mail montado, a data (hoje + 30, que entra na chave de idempotência) e o número da tentativa; reserva por 30 minutos e só devolve a linha que mudou. Quem usa: workflow 25 ("Reservar avisos dos Termos").';
