SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/307 · O "pare" e o "esquecer" que chegam atrasados não apagam o que a pessoa fez depois (DEC-530).
-- A Maria reenvia a saída (pessoa.saiu, o 46) por até 7 dias quando a RXSync não responde. Até aqui, a RXSync conferia o ocorrido_em e apagava tudo o
-- que existia na hora da chegada: quem voltou pelo site nesse meio perdia o pedido novo. O que muda:
--   1) rx_crm_fontes_novas (nova): o que a pessoa deixou no site depois da saída, e desde quando;
--   2) rx_crm_esquecer (a do sql/276): com a hora da saída (p_ate), só apaga e só bloqueia pelo código o que é de antes. Sem ela (o "Pediu para não
--      chamar" da Central), apaga tudo, como antes. Nos dois jeitos, saem também o nome, o e-mail e o WhatsApp da conta_codigos;
--   3) rx_crm_saiu_pela_maria (a do sql/276): o que o dono anotou ou marcou depois da volta passa ao lead novo;
--   4) rx_maria_pessoa_saiu (a do sql/274): passa a hora da saída, com 2 minutos de folga para o relógio (e nunca mais de 8 dias atrás), e o bloqueio vale desde ela.
-- O resultado é o de a saída ter chegado na hora: o de antes sai, o de depois fica, e a pessoa fica no CRM só com o dono (so_jean). O telefone continua
-- bloqueado para a Maria, para sempre. Na dúvida (o cadastro sem prova de que é de depois), apaga.
-- Quem usa: o 46 e a Central (rx_central_crm). Pode rodar de novo: sim. Apaga dado: não ao rodar. Nenhuma tabela nem coluna nova.
-- Quem for mexer nestas funções parte daqui.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) o que é de depois da saída
CREATE OR REPLACE FUNCTION rx_crm_fontes_novas(p_refs text[], p_ref text, p_ate timestamptz) RETURNS TABLE (fref text, em timestamptz, refeito boolean) LANGUAGE sql STABLE AS $$
  -- O código que a Maria citou (p_ref) ela já conhecia antes da saída: é de antes, diga o relógio o que disser.
  SELECT 'p-' || d.id, d.criado_em, false FROM pedidos_demonstracao d WHERE 'p-' || d.id = ANY (p_refs) AND d.id::text IS DISTINCT FROM p_ref AND d.criado_em > p_ate
  UNION ALL SELECT 'h-' || h.codigo, h.criado_em, false FROM chat_pedidos h WHERE 'h-' || h.codigo = ANY (p_refs) AND h.codigo IS DISTINCT FROM p_ref AND h.criado_em > p_ate
  UNION ALL SELECT 't-' || m.id, m.criado_em, false FROM mini_teste m WHERE 't-' || m.id = ANY (p_refs) AND m.id::text IS DISTINCT FROM p_ref AND m.criado_em > p_ate
  -- O cadastro não guarda quando nasceu. A prova é o ficha.iniciada (só quando a linha nasce) ou o código do "Criar a conta" (a cada pedido; com o mesmo
  -- e-mail, a pessoa refaz a linha de antes, e o código do cadastro é o mesmo). Sem prova, é de antes.
  UNION ALL SELECT 'c-' || c.cliente_id, COALESCE(x.nasceu, x.pediu), x.nasceu IS NULL FROM cadastro c,
    LATERAL (SELECT (SELECT min(s.criado_em) FROM maria_saida s WHERE s.tipo = 'ficha.iniciada' AND s.ref_externa = c.cliente_id AND s.criado_em > p_ate) AS nasceu,
                    (SELECT min(k.criado_em) FROM conta_codigos k WHERE k.cliente_id = c.cliente_id AND k.codigo_hash <> '' AND k.fim <> 'ja_tem_conta' AND k.criado_em > p_ate) AS pediu) x
   WHERE 'c-' || c.cliente_id = ANY (p_refs) AND COALESCE(x.nasceu, x.pediu) IS NOT NULL
$$;
COMMENT ON FUNCTION rx_crm_fontes_novas(text[], text, timestamptz) IS 'Das fontes do site dadas, as que a pessoa deixou depois da hora dada, e desde quando; "refeito" é o cadastro de antes que ela refez depois (sql/307, DEC-530). Sem a hora, nenhuma. Quem usa: rx_crm_esquecer e rx_crm_saiu_pela_maria.';

-- ============================================================ 2) apagar só o que é de antes (cópia do sql/276; os trechos marcados)
DROP FUNCTION IF EXISTS rx_crm_esquecer(bigint, text, text, text, text);
CREATE OR REPLACE FUNCTION rx_crm_esquecer(p_id bigint, p_motivo text, p_por text, p_ref text DEFAULT NULL, p_telefone text DEFAULT NULL, p_ate timestamptz DEFAULT NULL) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE p record; v_id uuid := gen_random_uuid(); v_tel text; v_chave text; v_refs text[]; v_codigos text[]; v_sha text; v_set text; v_novas text[]; v_refeitos text[];
BEGIN
  SELECT * INTO p FROM rx_crm_pessoas(p_id);
  IF NOT FOUND THEN RETURN false; END IF;
  -- sql/307: o que a pessoa deixou no site depois do pedido fica; o cadastro de antes que ela refez depois fica só com o que ela mandou depois.
  SELECT COALESCE(array_agg(n.fref), '{}'), COALESCE(array_agg(n.fref) FILTER (WHERE n.refeito), '{}') INTO v_novas, v_refeitos FROM rx_crm_fontes_novas((p.l).refs, p_ref, p_ate) n;
  -- A linha que já nasceu depois, só com o que é de depois, não tem nada a apagar (o mesmo pedido chega uma vez por código): fica só com o dono.
  IF (p.l).criado_em > p_ate AND NOT (p.l).da_maria AND cardinality((p.l).refs) > 0 AND (p.l).refs <@ v_novas AND cardinality(v_refeitos) = 0
     AND ((p.l).cliente_id IS NULL OR COALESCE(rx_lead_quando((p.c).data_aceite) > p_ate, false)) THEN
    UPDATE crm_leads l SET so_jean = true, dono = 'jean' WHERE l.id = p_id;
    RETURN true;
  END IF;
  -- Quem pediu é um número (com ou sem o 9). Só saem e são bloqueadas as fontes dele e a que a Maria citou; o mesmo e-mail não prova nada.
  v_tel := COALESCE(NULLIF(btrim(COALESCE(p_telefone, '')), ''), p.telefone);
  v_chave := rx_lead_chave(v_tel, NULL);
  SELECT COALESCE(array_agg(r), '{}') INTO v_refs FROM unnest((p.l).refs) r
   WHERE NOT r = ANY (v_novas) AND (substr(r, 3) = p_ref OR EXISTS (SELECT 1 FROM rx_leads_fontes() f WHERE rx_lead_fref(f.fonte, f.ref) = r
           AND CASE WHEN v_chave IS NOT NULL THEN rx_lead_chave(f.telefone, NULL) = v_chave ELSE rx_lead_chave(f.telefone, NULL) IS NULL AND f.email = p.email END));
  SELECT COALESCE(array_agg(DISTINCT x), '{}') INTO v_codigos FROM (SELECT substr(r, 3) FROM unnest(v_refs) r
    UNION ALL SELECT d.cliente_id FROM cadastro d WHERE d.cliente_id = (p.l).cliente_id AND (d.cliente_id = p_ref OR (rx_lead_chave(d.telefone, NULL) = v_chave AND NOT COALESCE(rx_lead_quando(d.data_aceite) > p_ate, false)))) t(x) WHERE x IS NOT NULL;
  -- O Jean marcou: a Maria precisa saber, e apagar do lado dela. O aviso entra na fila antes do bloqueio, só com os códigos.
  IF p_por = 'jean' AND rx_central_cfg('crm_maria') = 'SIM' THEN
    INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (v_id, 'crm.saiu', (p.l).codigo,
      jsonb_build_object('versao', 1, 'evento_id', v_id, 'tipo', 'crm.saiu', 'ocorrido_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00',
                         'ref_externa', (p.l).codigo, 'dados', jsonb_build_object('motivo', p_motivo, 'refs', to_jsonb(v_codigos)))) ON CONFLICT DO NOTHING;
  END IF;
  -- O que ainda ia à Maria sobre a pessoa sai da fila; o bloqueio fica para sempre, só com códigos que não deixam ler o número.
  UPDATE maria_saida s SET estado = 'saiu', corpo = NULL, fim_em = now() WHERE s.estado = 'pendente' AND s.tipo <> 'crm.saiu'
     AND (s.ref_externa = (p.l).codigo OR s.ref_externa = ANY (v_codigos) OR rx_maria_telefone_sha(s.corpo #>> '{pessoa,telefone}') = ANY (SELECT rx_maria_telefone_sha(f) FROM unnest(rx_maria_telefone_formas(v_tel)) f));
  INSERT INTO maria_bloqueados (tipo, valor, motivo, desde) SELECT 'ref', x, p_motivo, LEAST(p_ate, now()) FROM unnest(v_codigos || (p.l).codigo) x ON CONFLICT (tipo, valor) DO NOTHING;
  v_sha := rx_maria_telefone_sha(v_tel);
  IF v_sha IS NOT NULL THEN INSERT INTO maria_bloqueados (tipo, valor, motivo, desde) VALUES ('telefone', v_sha, p_motivo, LEAST(p_ate, now())) ON CONFLICT (tipo, valor) DO NOTHING; END IF;
  -- As fontes do site: sai quem é a pessoa e o que ela escreveu; fica a linha, com a data, para as contagens.
  UPDATE pedidos_demonstracao SET nome = '', clinica = '', email = '', telefone = '', sistema_atual = '' WHERE 'p-' || id = ANY (v_refs);
  UPDATE chat_pedidos SET nome = NULL, telefone = '', duvida = NULL, atraso_avisado_em = COALESCE(atraso_avisado_em, now()) WHERE 'h-' || codigo = ANY (v_refs);
  UPDATE mini_teste SET nome = '', telefone = '', clinica = '', profissionais = '[]', historico = '[]', config = '{}', agendamento = NULL WHERE 't-' || id = ANY (v_refs);
  -- O cadastro parado antes do aceite também, com os campos das rotinas de apagar e o que a pessoa escreveu sobre a clínica; quem tem conta
  -- segue as regras do contrato, e só as mensagens dela param.
  SELECT string_agg(format('%I = %L', x, ''), ', ') INTO v_set FROM unnest(rx_cadastro_campos_pessoais() || ARRAY['aceite_whatsapp', 'aceite_whatsapp_em', 'aceite_whatsapp_texto', 'tipo_negocio', 'descricao_curta',
    'sistema_gestao', 'servicos', 'nao_oferecemos', 'horario_funcionamento', 'horario_humano', 'convenios_parcerias', 'politica_agendamento', 'politica_precos', 'saudacao', 'restricoes', 'nunca_dizer', 'mensagem_fora_horario', 'catalogo_de_vendas']) x;
  EXECUTE 'UPDATE cadastro SET ' || v_set || ', status = ''Dados apagados'', expurgo_em = $1 WHERE ''c-'' || cliente_id = ANY ($2) AND btrim(COALESCE(data_aceite, '''')) = '''' AND btrim(COALESCE(status, '''')) = ''Lead sem aceite'''
    USING to_char(rx_central_hoje(), 'YYYY-MM-DD'), v_refs;
  -- sql/307: o cadastro refeito: sai tudo, menos o que o "Criar a conta" grava de novo a cada pedido, e a data dele passa a ser a do pedido novo.
  SELECT string_agg(format('%I = %L', x, ''), ', ') INTO v_set FROM unnest(rx_cadastro_campos_pessoais() || ARRAY['tipo_negocio', 'descricao_curta',
    'sistema_gestao', 'servicos', 'nao_oferecemos', 'horario_funcionamento', 'horario_humano', 'convenios_parcerias', 'politica_agendamento', 'politica_precos', 'saudacao', 'restricoes', 'nunca_dizer', 'mensagem_fora_horario', 'catalogo_de_vendas']) x
   WHERE x NOT IN ('representante_nome', 'email', 'telefone');
  -- Como no de cima, quem criou a conta neste meio-tempo não é tocado.
  EXECUTE 'UPDATE cadastro SET ' || v_set || ' WHERE ''c-'' || cliente_id = ANY ($1) AND btrim(COALESCE(data_aceite, '''')) = '''' AND btrim(COALESCE(status, '''')) = ''Lead sem aceite'''
    USING v_refeitos;
  UPDATE cadastro SET aceite_whatsapp = '', aceite_whatsapp_em = '', aceite_whatsapp_texto = '' WHERE 'c-' || cliente_id = ANY (v_refeitos) AND btrim(COALESCE(data_aceite, '')) = ''
     AND btrim(COALESCE(status, '')) = 'Lead sem aceite' AND NOT COALESCE(rx_lead_quando(aceite_whatsapp_em) > p_ate, false);
  UPDATE maria_saida s SET criado_em = n.em FROM rx_crm_fontes_novas(v_refeitos, p_ref, p_ate) n WHERE s.tipo = 'ficha.iniciada' AND 'c-' || s.ref_externa = n.fref;
  -- sql/307: o nome, o e-mail e o WhatsApp do pedido de código do "Criar a conta" de quem não criou a conta. A linha fica (os limites e as contagens, por
  -- 90 dias); a prova do aceite de quem tem contrato não é tocada.
  UPDATE conta_codigos k SET aceite = k.aceite - 'nome' - 'email' - 'whatsapp' WHERE k.aceite ?| ARRAY['nome', 'email', 'whatsapp'] AND (p_ate IS NULL OR k.criado_em <= p_ate)
     AND ('c-' || k.cliente_id = ANY (v_refs || v_refeitos) OR rx_lead_chave(k.aceite->>'whatsapp', NULL) = v_chave)
     AND NOT EXISTS (SELECT 1 FROM cadastro d WHERE d.cliente_id = k.cliente_id AND btrim(COALESCE(d.data_aceite, '')) <> '');
  DELETE FROM maria_lead_eventos WHERE ref_externa = ANY (v_codigos);
  -- Leva as atividades e as anotações junto. As fontes de outro número que estavam nesta linha ficam soltas, e a rodada dá a elas o lead delas.
  DELETE FROM crm_leads WHERE id = p_id;
  INSERT INTO crm_saidas AS s (dia, motivo, n) VALUES (rx_central_hoje(), 'parou', 1) ON CONFLICT (dia, motivo) DO UPDATE SET n = s.n + 1;
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_crm_esquecer(bigint, text, text, text, text, timestamptz) IS 'A pessoa pediu para parar ou ser esquecida (sql/274, DEC-486; sql/276, DEC-487): apaga o lead, as atividades e o que ela deixou no site, só do número de quem pediu (com e sem o 9), bloqueia pelo código que não deixa ler o número e conta 1 em Perdidos. Com a hora da saída (p_ate, sql/307, DEC-530), só o que é de antes dela. Quem tem conta segue as regras do contrato. Quem usa: o 46 e a Central ("Pediu para não chamar"). Não tem volta.';

-- ============================================================ 3) o que o dono fez depois da volta (cópia do sql/276; o trecho marcado)
DROP FUNCTION IF EXISTS rx_crm_saiu_pela_maria(text, text, text);
CREATE OR REPLACE FUNCTION rx_crm_saiu_pela_maria(p_ref text, p_telefone text, p_motivo text, p_ate timestamptz) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE v_id bigint; n int := 0; a crm_leads; v_desde timestamptz; v_notas crm_atividades[]; v_fez text[]; v_novo bigint;
BEGIN
  IF rx_central_cfg('crm_maria') <> 'SIM' THEN RETURN 0; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_crm'));
  FOR v_id IN SELECT l.id FROM crm_leads l WHERE l.codigo = p_ref OR l.cliente_id = p_ref OR p_ref = ANY (SELECT substr(r, 3) FROM unnest(l.refs) r)
                OR l.chave = rx_lead_chave(p_telefone, NULL) LOOP
    -- sql/307: o que o dono fez depois que a pessoa voltou é do lead novo. "Voltou" = o primeiro pedido depois da saída, ou o contrato.
    SELECT * INTO a FROM crm_leads l WHERE l.id = v_id;
    SELECT min(t.em) INTO v_desde FROM (SELECT f.em FROM rx_crm_fontes_novas(a.refs, p_ref, p_ate) f
      UNION ALL SELECT GREATEST(p_ate, rx_lead_quando(c.data_aceite)) FROM cadastro c WHERE c.cliente_id = a.cliente_id) t;
    v_notas := ARRAY(SELECT x FROM crm_atividades x WHERE x.lead_id = v_id AND x.quem = 'jean' AND x.em > v_desde ORDER BY x.id);
    IF rx_crm_esquecer(v_id, p_motivo, 'maria', p_ref, p_telefone, p_ate) THEN n := n + 1; END IF;
    CONTINUE WHEN cardinality(v_notas) = 0 OR EXISTS (SELECT 1 FROM crm_leads l WHERE l.id = v_id);
    PERFORM rx_crm_sincronizar();
    SELECT l.id INTO v_novo FROM crm_leads l WHERE l.cliente_id = a.cliente_id OR l.chave = a.chave ORDER BY (l.cliente_id = a.cliente_id) DESC NULLS LAST LIMIT 1;
    CONTINUE WHEN v_novo IS NULL;
    INSERT INTO crm_atividades (lead_id, em, quem, o_que, assunto, motivo, texto, recebido_em) SELECT v_novo, x.em, x.quem, x.o_que, x.assunto, x.motivo, x.texto, x.recebido_em FROM unnest(v_notas) x;
    v_fez := ARRAY(SELECT x.o_que FROM unnest(v_notas) x);
    UPDATE crm_leads l SET proposta_em = CASE WHEN a.proposta_em > v_desde THEN a.proposta_em END, conversou_em = CASE WHEN 'conversou' = ANY (v_fez) THEN a.conversou_em END,
           perdido_em = CASE WHEN 'perdido' = ANY (v_fez) THEN a.perdido_em END, motivo = CASE WHEN 'perdido' = ANY (v_fez) THEN a.motivo END, reaberto_em = CASE WHEN a.reaberto_em > v_desde THEN a.reaberto_em END,
           coluna_mao = CASE WHEN a.coluna_mao_em > v_desde THEN a.coluna_mao END, coluna_mao_em = CASE WHEN a.coluna_mao_em > v_desde THEN a.coluna_mao_em END,
           plano_provavel = CASE WHEN 'plano_mudou' = ANY (v_fez) THEN a.plano_provavel END, ciclo_provavel = CASE WHEN 'plano_mudou' = ANY (v_fez) THEN a.ciclo_provavel END,
           jean_resolvido_em = CASE WHEN a.jean_resolvido_em > v_desde THEN a.jean_resolvido_em END
     WHERE l.id = v_novo;
    IF v_fez && ARRAY['acao_mudou', 'acao_feita'] AND a.dono = 'jean' THEN
      UPDATE crm_leads l SET acao_id = a.acao_id, acao = a.acao, acao_nota = a.acao_nota, acao_em = a.acao_em, jean_motivo = a.jean_motivo, jean_por = a.jean_por WHERE l.id = v_novo;
    END IF;
    PERFORM rx_crm_publicar(v_novo, true);
  END LOOP;
  IF n > 0 THEN PERFORM rx_crm_sincronizar(); END IF;   -- quem dividia a linha volta já com a dela
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_crm_saiu_pela_maria(text, text, text, timestamptz) IS 'O 46 recebeu a saída: apaga a pessoa do CRM e das fontes do site, só com a crm_maria ligada (sql/274, DEC-486), só o que é de antes da hora dada; o que o dono fez depois da volta passa ao lead novo (sql/307, DEC-530).';

-- ============================================================ 4) o que a Maria manda (cópia do sql/274; os trechos marcados "sql/307" e o "desde" do bloqueio)
CREATE OR REPLACE FUNCTION rx_maria_pessoa_saiu(p_chave text, p_corpo jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  v_sha text; v_conteudo text; v_antes text; v_ref text; v_motivo text; v_tel text; v_tel_sha text; k text; v_ate timestamptz;
  v_campos constant text[] := ARRAY['dados', 'evento_id', 'ocorrido_em', 'pessoa', 'ref_externa', 'tipo', 'versao'];
  r_campo constant jsonb := '{"erro": "campo"}';
BEGIN
  -- Desligado: sem o SHA-256 da chave, nada é conferido nem gravado (a Maria tenta de novo depois).
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_saida_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$' THEN RETURN jsonb_build_object('codigo', 503, 'corpo', '{"erro": "desligado"}'::jsonb); END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN
    RETURN jsonb_build_object('codigo', 401, 'corpo', '{"erro": "chave"}'::jsonb);
  END IF;
  IF (SELECT count(*) FROM maria_saiu_recebidos WHERE recebido_em > now() - interval '1 minute') >= 60 THEN
    RETURN jsonb_build_object('codigo', 429, 'corpo', '{"erro": "limite", "tente_depois_min": 1}'::jsonb);
  END IF;
  -- Os campos: exatamente os do contrato, nenhum a mais.
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 16384 THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "corpo"}');
  END IF;
  FOR k IN SELECT jsonb_object_keys(p_corpo) LOOP
    IF NOT k = ANY (v_campos) THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', k)); END IF;
  END LOOP;
  FOREACH k IN ARRAY v_campos LOOP
    IF NOT p_corpo ? k THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', k)); END IF;
  END LOOP;
  IF jsonb_typeof(p_corpo->'tipo') <> 'string' THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "tipo"}'); END IF;
  IF p_corpo->>'tipo' <> 'pessoa.saiu' THEN RETURN jsonb_build_object('codigo', 403, 'corpo', '{"erro": "tipo_nao_permitido"}'::jsonb); END IF;
  IF p_corpo->'versao' <> '1'::jsonb THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "versao"}'); END IF;
  IF jsonb_typeof(p_corpo->'evento_id') <> 'string' OR p_corpo->>'evento_id' !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "evento_id"}');
  END IF;
  IF jsonb_typeof(p_corpo->'ocorrido_em') <> 'string' OR p_corpo->>'ocorrido_em' !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
  END IF;
  BEGIN
    -- sql/307 (DEC-530): a saída vale para o que existia até a hora do pedido, com 2 minutos a mais: um relógio adiantado não deixa dado de antes.
    -- A Maria reenvia por até 7 dias: hora com mais de 8 é relógio quebrado e vale como 8 dias atrás, para o cadastro de quem não voltou sair.
    v_ate := GREATEST(LEAST((p_corpo->>'ocorrido_em')::timestamptz, now()), now() - interval '8 days') + interval '2 minutes';
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
  END;
  v_ref := btrim(p_corpo->>'ref_externa');
  IF jsonb_typeof(p_corpo->'ref_externa') <> 'string' OR btrim(v_ref) = '' OR length(v_ref) > 100 THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ref_externa"}');
  END IF;
  IF jsonb_typeof(p_corpo->'pessoa') <> 'object' OR (SELECT count(*) FROM jsonb_object_keys(p_corpo->'pessoa')) <> 1
     OR jsonb_typeof(p_corpo->'pessoa'->'telefone_hmac') IS DISTINCT FROM 'string' OR p_corpo#>>'{pessoa,telefone_hmac}' !~ '^[0-9a-f]{64}$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "pessoa"}');
  END IF;
  v_motivo := p_corpo#>>'{dados,motivo}';
  IF jsonb_typeof(p_corpo->'dados') <> 'object' OR (SELECT count(*) FROM jsonb_object_keys(p_corpo->'dados')) <> 1
     OR jsonb_typeof(p_corpo->'dados'->'motivo') IS DISTINCT FROM 'string' OR v_motivo NOT IN ('pare', 'esquecer') THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "dados"}');
  END IF;

  -- O repetido: o mesmo conteúdo é ignorado (200); outro conteúdo com o mesmo evento_id é recusado (409).
  v_conteudo := encode(sha256(convert_to(p_corpo::text, 'UTF8')), 'hex');
  PERFORM pg_advisory_xact_lock(hashtext('maria_saiu:' || (p_corpo->>'evento_id')));
  SELECT conteudo INTO v_antes FROM maria_saiu_recebidos WHERE evento_id = (p_corpo->>'evento_id')::uuid;
  IF FOUND THEN
    IF v_antes = v_conteudo THEN
      RETURN jsonb_build_object('codigo', 200, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', true));
    END IF;
    RETURN jsonb_build_object('codigo', 409, 'corpo', '{"erro": "evento_id_repetido"}'::jsonb);
  END IF;

  -- Achar a pessoa pelo código. O HMAC do telefone usa a chave da Maria, que a RXSync não tem: não serve para achar a
  -- pessoa e não é guardado (só entra no resumo do conteúdo). O código que a RXSync não conhece recebe 202 e nada muda.
  -- sql/274 (DEC-486): antes, põe no CRM quem acabou de chegar pelo site; sem isso, o "pare" que chega antes da rodada não apagaria o contato.
  PERFORM rx_crm_sincronizar();
  v_tel := rx_maria_ref_telefone(v_ref);
  INSERT INTO maria_saiu_recebidos (evento_id, conteudo, ref_externa, motivo, achou)
  VALUES ((p_corpo->>'evento_id')::uuid, v_conteudo, v_ref, v_motivo, v_tel IS NOT NULL);
  IF v_tel IS NOT NULL THEN
    INSERT INTO maria_bloqueados (tipo, valor, motivo, desde) VALUES ('ref', v_ref, v_motivo, LEAST(v_ate, now())) ON CONFLICT (tipo, valor) DO NOTHING;
    v_tel_sha := rx_maria_telefone_sha(v_tel);
    IF v_tel_sha IS NOT NULL THEN
      INSERT INTO maria_bloqueados (tipo, valor, motivo, desde) VALUES ('telefone', v_tel_sha, v_motivo, LEAST(v_ate, now())) ON CONFLICT (tipo, valor) DO NOTHING;
    END IF;
    -- O que ainda ia à Maria sobre essa pessoa sai da fila, no estado próprio "saiu" (sem aviso: não é falha), e o
    -- pedido do chat dela não vira o alerta "a Maria não recebeu" (a rx_chat_atrasados pula quem já tem a marca).
    UPDATE chat_pedidos h SET atraso_avisado_em = now() WHERE h.codigo = v_ref AND h.atraso_avisado_em IS NULL;
    -- sql/250 (DEC-448): o mesmo número com ou sem o 9 é a mesma pessoa.
    UPDATE maria_saida s SET estado = 'saiu', corpo = NULL, fim_em = now()
     WHERE s.estado = 'pendente'
       AND (s.ref_externa = v_ref OR rx_maria_telefone_sha(s.corpo #>> '{pessoa,telefone}') = ANY (SELECT rx_maria_telefone_sha(f) FROM unnest(rx_maria_telefone_formas(v_tel)) f));
    -- sql/274 (DEC-486): com o CRM ligado, os dados da pessoa saem na hora. Se falhar, nada fica pela metade: a Maria tenta de novo.
    PERFORM rx_crm_saiu_pela_maria(v_ref, v_tel, v_motivo, v_ate);
  END IF;
  DELETE FROM maria_saiu_recebidos WHERE recebido_em < now() - interval '90 days';
  RETURN jsonb_build_object('codigo', 202, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', false));
END $$;
COMMENT ON FUNCTION rx_maria_pessoa_saiu(text, jsonb) IS 'A saída que a Maria manda (o 46): confere a chave, os campos, o limite e o repetido, bloqueia a pessoa para a Maria e, com o CRM ligado, apaga os dados dela (sql/134, DEC-278; sql/274, DEC-486), só os de antes do ocorrido_em (sql/307, DEC-530).';
COMMENT ON COLUMN maria_bloqueados.desde IS 'Desde quando a pessoa saiu: a hora do pedido dela, também quando o aviso chega atrasado (sql/307, DEC-530).';

SELECT rx_leitura_liberar();
