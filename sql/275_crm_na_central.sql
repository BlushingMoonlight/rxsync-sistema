SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/275 · O CRM dos leads na Central e a previsão da receita (DEC-485; o desenho: DEC-458 a DEC-460; as telas: rxsync#300).
-- O que é:
--   1) rx_crm_lista: cada pessoa, com o que espera o Jean; rx_crm_item e rx_crm_linha: o item da lista e o que aconteceu;
--   2) rx_crm_receita: hoje, se todos os leads fecharem e o mais provável, uma clínica uma vez só;
--   3) rx_central_crm: as ações do 04 (crm_leads, crm_lead, receita, crm_acao, crm_dono, crm_mover, crm_plano, crm_nota, crm_reabrir,
--      crm_perdido e o desfazer delas);
--   4) o Hoje com "leads_esperam".
-- Tudo atrás da chave tela_leads_crm, que nasce desligada: sem ela, as ações respondem "Esta tela está desligada".
-- Pode rodar de novo: sim. Apaga dado: não ao rodar; "Pediu para não chamar" (nível 2) apaga o contato da pessoa.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) as pessoas
CREATE OR REPLACE FUNCTION rx_crm_lista()
 RETURNS TABLE (id bigint, l crm_leads, c cadastro, nome text, clinica text, telefone text, email text, origem_texto text, ultimo timestamptz, primeiro timestamptz, relacao text,
                etapa_codigo text, motivo_codigo text, perdido_em timestamptz, temperatura text, teste_fim date, plano jsonb, valor numeric, apagar_em date, aberto boolean, espera boolean)
 LANGUAGE sql STABLE AS $$
  SELECT p.id, p.l, p.c, p.nome, p.clinica, p.telefone, p.email, p.origem_texto, p.ultimo, p.primeiro, p.relacao, p.etapa_codigo, p.motivo_codigo, p.perdido_em, p.temperatura, p.teste_fim,
         p.plano, p.valor, p.apagar_em, p.relacao = 'lead' AND p.etapa_codigo <> 'perdido',
         p.relacao = 'lead' AND p.etapa_codigo <> 'perdido' AND (
           -- quem chegou há menos de 10 minutos ainda é da Maria; depois disso, sem conversa, espera o Jean
           (p.etapa_codigo = 'chegou' AND p.ultimo < now() - interval '10 minutes' AND COALESCE((p.l).acao_em, rx_central_hoje()) <= rx_central_hoje())
           OR ((p.l).acao IS NULL AND p.etapa_codigo <> 'chegou')
           OR ((p.l).dono = 'jean' AND (p.l).acao_em <= rx_central_hoje())
           OR ((p.l).acao_parada_por IS NULL AND (p.l).acao_em < rx_central_hoje() - 1))
    FROM rx_crm_pessoas() p;
$$;
COMMENT ON FUNCTION rx_crm_lista() IS 'As pessoas do CRM para a Central, com "aberto" e "espera" (sql/275, DEC-485). Espera o Jean: a ação dele que venceu, quem está sem próxima ação, a da Maria vencida há mais de 1 dia sem motivo, e quem veio sozinho e não teve conversa em 10 minutos.';

CREATE OR REPLACE FUNCTION rx_crm_item(p jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('lead', p #> '{l,codigo}', 'versao', p #> '{l,versao}', 'cliente_id', p #> '{l,cliente_id}', 'nome', p->'nome', 'clinica', p->'clinica', 'telefone', p->'telefone', 'email', p->'email',
    'origem', p #> '{l,origem}', 'origem_detalhe', COALESCE(p #>> '{l,origem_detalhe}', p->>'origem_texto'), 'etapa_codigo', p->'etapa_codigo', 'motivo_codigo', p->'motivo_codigo',
    'perdido_em', p->'perdido_em', 'temperatura', p->'temperatura', 'dono', p #> '{l,dono}', 'acao_id', p #> '{l,acao_id}', 'acao', p #> '{l,acao}', 'acao_nota', p #> '{l,acao_nota}',
    'acao_em', p #> '{l,acao_em}', 'acao_vencida', COALESCE((p #>> '{l,acao_em}')::date < rx_central_hoje(), false), 'acao_parada_por', p #> '{l,acao_parada_por}',
    'tentativa', p #> '{l,tentativa}', 'tentativas_max', p #> '{l,tentativas_max}', 'teste_fim', p->'teste_fim', 'valor', p->'valor')
    || (SELECT jsonb_build_object('junto_de', max(o.codigo), 'junto_de_nome', max(COALESCE(o.nome, (SELECT COALESCE(q.nome, q.clinica) FROM rx_crm_pessoas(o.id) q))))
          FROM crm_leads o WHERE o.id = (p #>> '{l,junto_de}')::bigint);
$$;
COMMENT ON FUNCTION rx_crm_item(jsonb) IS 'Um lead na lista da Central (sql/275, DEC-485): recebe a linha da rx_crm_lista em jsonb.';

CREATE OR REPLACE FUNCTION rx_crm_linha(p_lead bigint, p_refs text[], p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('em', x.em, 'quem', x.quem, 'o_que', x.o_que, 'assunto', x.assunto, 'motivo', x.motivo, 'texto', x.texto) ORDER BY x.em DESC, x.ordem DESC), '[]')
    FROM (SELECT * FROM (
      SELECT a.em, a.quem, a.o_que, a.assunto, a.motivo, a.texto, a.id AS ordem FROM crm_atividades a WHERE a.lead_id = p_lead
      UNION ALL
      SELECT f.criado_em, 'pessoa', CASE f.fonte WHEN 'pedido' THEN 'pedido' WHEN 'teste' THEN 'teste_ao_vivo' WHEN 'chat' THEN 'chat' ELSE 'cadastro' END, NULL, NULL, f.origem, 0
        FROM rx_leads_fontes() f WHERE rx_lead_fref(f.fonte, f.ref) = ANY (p_refs)
      UNION ALL
      -- o que a Maria contou pelo lead.atualizado (o 48)
      SELECT e.ocorrido_em, CASE e.situacao WHEN 'conversa_abriu' THEN 'maria' ELSE 'pessoa' END,
             CASE e.situacao WHEN 'conversa_abriu' THEN 'escreveu' WHEN 'sem_interesse' THEN 'sem_interesse' ELSE 'respondeu' END, CASE e.situacao WHEN 'pediu_link' THEN 'link' END, NULL, NULL, 0
        FROM maria_lead_eventos e WHERE e.situacao <> 'virou_teste' AND e.ref_externa = ANY (SELECT substr(r, 3) FROM unnest(p_refs) r)
      UNION ALL
      SELECT m.criado_em, 'jean', CASE m.estado WHEN 'conversa' THEN 'conversou' ELSE 'perdido' END, NULL, CASE m.motivo WHEN 'sem_retorno' THEN 'sem_resposta' ELSE m.motivo END, NULL, 0
        FROM leads_marcas m WHERE m.fontes && p_refs AND m.desfeito_em IS NULL AND m.por IS DISTINCT FROM 'maria'
      UNION ALL
      SELECT k.em, 'sistema', CASE k.marco WHEN 'whatsapp' THEN 'no_ar' WHEN 'pago' THEN 'pagou' ELSE k.marco END, NULL, NULL, NULL, 0
        FROM cadastro_marcos k WHERE k.cliente_id = p_cliente AND k.marco IN ('conta', 'whatsapp', 'plano', 'pago')) t
      ORDER BY em DESC, ordem DESC LIMIT 100) x;
$$;
COMMENT ON FUNCTION rx_crm_linha(bigint, text[], text) IS 'O que aconteceu com a pessoa, do mais novo ao mais velho, até 100 (sql/275, DEC-485): o que ela fez no site, o que a Maria contou, o que o Jean fez e os marcos da conta.';

-- ============================================================ 2) a previsão
CREATE OR REPLACE FUNCTION rx_crm_receita() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH a AS MATERIALIZED (SELECT x.etapa_codigo, x.valor, (x.l).junto_de IS NULL AS conta FROM rx_crm_lista() x WHERE x.aberto),
  e AS (SELECT k.codigo, k.ordem, count(a.*) AS pessoas, count(a.*) FILTER (WHERE a.conta) AS clinicas, COALESCE(sum(a.valor) FILTER (WHERE a.conta), 0) AS valor,
               count(a.*) FILTER (WHERE a.conta AND a.valor IS NULL) AS sem_preco, rx_crm_peso(k.codigo) AS peso
          FROM unnest(ARRAY['procurado', 'chegou', 'conversa', 'teste', 'fechando']) WITH ORDINALITY k(codigo, ordem) LEFT JOIN a ON a.etapa_codigo = k.codigo GROUP BY 1, 2)
  SELECT jsonb_build_object('clinicas', sum(clinicas), 'valor', sum(valor), 'provavel', sum(round(valor * peso, 2)), 'sem_preco', sum(sem_preco),
    'etapas', jsonb_agg(jsonb_build_object('codigo', codigo, 'pessoas', pessoas, 'clinicas', clinicas, 'valor', valor, 'peso', peso, 'provavel', round(valor * peso, 2), 'sem_preco', sem_preco) ORDER BY ordem)) FROM e;
$$;
COMMENT ON FUNCTION rx_crm_receita() IS 'Quanto os leads abertos somariam por mês, por etapa: o valor inteiro e o vezes a chance (sql/275, DEC-485). Uma clínica conta uma vez, mesmo com duas pessoas; o Enterprise sem preço fica fora da soma e em sem_preco.';

-- ============================================================ 3) as ações da Central
CREATE OR REPLACE FUNCTION rx_central_crm(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav); r jsonb; p record; l crm_leads; rg central_registro;
        v_desde int; v_busca text; v_dig text; v_id bigint; v_atv bigint; v_reg bigint; v_msg text; v_em date; v_antes jsonb; v_total int; v text;
        v_hoje date := rx_central_hoje();
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
  IF COALESCE(rx_central_cfg('tela_leads_crm'), '') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_leads_crm', 'mensagem', 'Esta tela está desligada.'));
  END IF;
  -- Os fatos primeiro: quem chegou, criou conta ou pagou desde a última vez já aparece na etapa certa.
  PERFORM rx_crm_sincronizar();

  -- ---------------------------------------- as leituras
  IF p_acao = 'receita' THEN
    PERFORM rx_receita_movimentar();
    r := rx_receita_hoje();
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r || jsonb_build_object('leads', rx_crm_receita(), 'mes', rx_receita_mes())));
  END IF;

  IF p_acao = 'crm_leads' THEN
    v := CASE WHEN d->>'visao' IN ('funil', 'perdidos') THEN d->>'visao' ELSE 'fazer' END;
    v_desde := CASE WHEN COALESCE(d->>'desde', '') ~ '^\d{1,6}$' THEN (d->>'desde')::int ELSE 0 END;
    v_busca := NULLIF(rx_texto_busca(left(COALESCE(d->>'busca', ''), 80)), '');
    v_dig := NULLIF(regexp_replace(COALESCE(d->>'busca', ''), '\D', '', 'g'), '');
    WITH x AS MATERIALIZED (SELECT * FROM rx_crm_lista()),
    f AS (SELECT x.*, row_number() OVER (ORDER BY
            CASE WHEN v = 'perdidos' THEN extract(epoch FROM x.perdido_em) END DESC NULLS LAST,
            CASE WHEN v = 'fazer' THEN COALESCE((x.l).acao_em, v_hoje) END,
            array_position(ARRAY['quente', 'morno', 'frio'], x.temperatura), x.ultimo DESC, x.id) AS o
            FROM x WHERE CASE v WHEN 'fazer' THEN x.espera WHEN 'perdidos' THEN x.relacao = 'lead' AND NOT x.aberto ELSE x.aberto END
             AND (v = 'fazer' OR v_busca IS NULL OR rx_texto_busca(concat_ws(' ', x.nome, x.clinica, x.email, (x.l).codigo)) LIKE '%' || replace(replace(v_busca, '%', ''), '_', '') || '%'
                  OR (length(v_dig) >= 4 AND regexp_replace(COALESCE(x.telefone, ''), '\D', '', 'g') LIKE '%' || v_dig || '%'))
             AND (v <> 'funil' OR ((COALESCE(d->>'etapa', '') = '' OR x.etapa_codigo = d->>'etapa') AND (COALESCE(d->>'temperatura', '') = '' OR x.temperatura = d->>'temperatura')
                                   AND (COALESCE(d->>'dono', '') = '' OR (x.l).dono = d->>'dono')))),
    s AS (SELECT COALESCE(sum(n), 0) AS n FROM crm_saidas WHERE dia > v_hoje - 365)
    SELECT jsonb_build_object(
      'contagem', jsonb_build_object('fazer', (SELECT count(*) FROM x WHERE espera), 'funil', (SELECT count(*) FROM x WHERE aberto AND (x.l).junto_de IS NULL),
                                     'perdidos', (SELECT count(*) FROM x WHERE relacao = 'lead' AND NOT aberto) + (SELECT n FROM s)),
      'leads', COALESCE((SELECT jsonb_agg(rx_crm_item(to_jsonb(f)) ORDER BY f.o) FROM f WHERE f.o > v_desde AND f.o <= v_desde + 100), '[]'),
      'total', (SELECT count(*) FROM f), 'clinicas', (SELECT count(*) FROM f WHERE (f.l).junto_de IS NULL), 'desde', v_desde, 'mais', (SELECT count(*) FROM f) > v_desde + 100)
      || CASE v WHEN 'fazer' THEN jsonb_build_object('maria', (SELECT jsonb_build_object(
             'hoje', count(*) FILTER (WHERE (x.l).acao_parada_por IS NULL AND (x.l).acao_em <= v_hoje), 'depois', count(*) FILTER (WHERE (x.l).acao_parada_por IS NULL AND (x.l).acao_em > v_hoje),
             'paradas', count((x.l).acao_parada_por), 'parada_por', mode() WITHIN GROUP (ORDER BY (x.l).acao_parada_por)) FROM x WHERE aberto AND (x.l).dono = 'maria' AND (x.l).acao IS NOT NULL))
         WHEN 'perdidos' THEN jsonb_build_object('motivos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('codigo', m.k, 'n', m.n) ORDER BY m.n DESC, m.k), '[]')
             FROM (SELECT motivo_codigo AS k, count(*) AS n FROM x WHERE relacao = 'lead' AND NOT aberto GROUP BY 1 UNION ALL SELECT 'parou', n FROM s WHERE n > 0) m))
         ELSE jsonb_build_object('etapas', rx_crm_receita()->'etapas') END
      INTO r;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  -- ---------------------------------------- o "Desfazer"
  IF p_acao = 'desfazer' THEN
    SELECT * INTO rg FROM central_registro WHERE id = CASE WHEN COALESCE(d->>'registro_id', '') ~ '^\d{1,18}$' THEN (d->>'registro_id')::bigint END AND evento = 'crm_mudou';
    SELECT * INTO l FROM crm_leads WHERE codigo = rg.detalhe->>'lead' FOR UPDATE;
    IF rg.id IS NULL OR rg.desfeito_em IS NOT NULL OR l.id IS NULL OR (l.desfazer->>'registro')::bigint IS DISTINCT FROM rg.id OR (l.desfazer->>'versao')::int <> l.versao THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead já mudou de novo: não dá mais para desfazer.'));
    END IF;
    UPDATE crm_leads k SET (dono, acao_id, acao, acao_nota, acao_em, acao_parada_por, acao_adiada_em, proposta_em, plano_provavel, ciclo_provavel, perdido_em, motivo, reaberto_em, conversou_em, desfazer)
      = (SELECT a.dono, a.acao_id, a.acao, a.acao_nota, a.acao_em, a.acao_parada_por, a.acao_adiada_em, a.proposta_em, a.plano_provavel, a.ciclo_provavel, a.perdido_em, a.motivo, a.reaberto_em, a.conversou_em, NULL::jsonb
           FROM jsonb_populate_record(NULL::crm_leads, l.desfazer->'antes') a) WHERE k.id = l.id;
    DELETE FROM crm_atividades WHERE lead_id = l.id AND id = ANY (SELECT x::bigint FROM jsonb_array_elements_text(l.desfazer->'atividades') x);
    PERFORM rx_crm_publicar(l.id, true);
    UPDATE crm_leads SET versao_jean = versao WHERE id = l.id;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    PERFORM rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento), v_ip, v_nav, v_sessao);
    PERFORM rx_crm_avisar_maria();
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Desfeito.'));
  END IF;

  -- ---------------------------------------- a pessoa: o LEAD-, a conta, ou o endereço antigo dos e-mails e avisos
  IF COALESCE(d->>'lead', '') ~ '^LEAD-\d{6,18}$' THEN SELECT k.id INTO v_id FROM crm_leads k WHERE k.codigo = d->>'lead';
  ELSIF COALESCE(d->>'lead', '') <> '' THEN
    SELECT k.id INTO v_id FROM crm_leads k WHERE k.refs && ARRAY(SELECT rx_lead_fref(f.fonte, f.ref) FROM rx_leads_fontes() f WHERE f.lead = rx_lead_resolver(btrim(d->>'lead'))) ORDER BY k.id LIMIT 1;
  ELSIF COALESCE(d->>'cliente_id', '') <> '' THEN SELECT k.id INTO v_id FROM crm_leads k WHERE k.cliente_id = d->>'cliente_id'; END IF;
  SELECT * INTO p FROM rx_crm_lista() x WHERE x.id = v_id;
  IF p.id IS NULL THEN
    IF p_acao = 'crm_lead' AND COALESCE(d->>'cliente_id', '') <> '' THEN   -- a interna e a de teste não estão no CRM
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', jsonb_build_object('cliente_id', d->>'cliente_id', 'relacao', (SELECT rx_relacao(c) FROM cadastro c WHERE c.cliente_id = d->>'cliente_id' LIMIT 1),
        'atividades', rx_crm_linha(NULL, '{}', d->>'cliente_id'))));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead não existe mais (os dados saem no prazo da Política, ou quando a pessoa pede).'));
  END IF;
  l := p.l;

  IF p_acao = 'crm_lead' THEN
    r := rx_crm_item(to_jsonb(p)) || jsonb_build_object('relacao', p.relacao, 'cidade', l.cidade, 'especialidade', l.especialidade, 'primeiro', p.primeiro, 'apagar_em', p.apagar_em, 'proposta_em', l.proposta_em,
      'plano', p.plano, 'so_jean', l.so_jean, 'atividades', rx_crm_linha(l.id, l.refs, l.cliente_id),
      'fontes_detalhe', (SELECT COALESCE(jsonb_agg(jsonb_build_object('fonte', f.fonte, 'ref', f.ref, 'criado_em', f.criado_em, 'nome', f.nome, 'clinica', f.clinica, 'telefone', f.telefone, 'email', f.email, 'origem', f.origem,
                                 'aceite_whatsapp', f.aceite_whatsapp, 'detalhe', f.detalhe || CASE WHEN f.fonte = 'teste' THEN jsonb_build_object('conversa', (SELECT m.historico FROM mini_teste m WHERE m.id::text = f.ref)) ELSE '{}' END)
                                 ORDER BY f.criado_em DESC), '[]') FROM rx_leads_fontes() f WHERE rx_lead_fref(f.fonte, f.ref) = ANY (l.refs)));
    PERFORM rx_central_registrar('viu_lead', jsonb_build_object('lead', l.codigo), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  -- ---------------------------------------- o que o Jean muda
  IF p_acao NOT IN ('crm_acao', 'crm_dono', 'crm_mover', 'crm_plano', 'crm_nota', 'crm_reabrir', 'crm_perdido') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.')); END IF;
  IF p.relacao = 'cliente' AND p_acao <> 'crm_nota' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'versao_velha', true, 'mensagem', 'Já é cliente: o que fazer fica na ficha da clínica.')); END IF;
  IF p_acao <> 'crm_nota' AND COALESCE(d->>'versao', '') <> l.versao::text THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'versao_velha', true, 'mensagem', 'Este lead mudou enquanto a tela estava aberta. Confira e tente de novo.'));
  END IF;
  v_antes := to_jsonb(l) - 'desfazer';

  IF p_acao = 'crm_perdido' AND d->>'motivo' = 'parou' THEN
    r := rx_central_conferir_nivel('crm_perdido', d, 2);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    PERFORM rx_crm_esquecer(l.id, 'pare', 'jean');
    PERFORM rx_central_registrar('crm_apagado', jsonb_build_object('lead', l.codigo), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pode_desfazer', false, 'mensagem',
      CASE WHEN rx_central_cfg('crm_maria') = 'SIM' THEN 'Contato apagado.' ELSE 'Contato apagado aqui. A Maria ainda não está ligada ao CRM: peça a ela para não chamar mais esta pessoa.' END));
  END IF;

  IF p_acao = 'crm_acao' THEN
    v_em := rx_central_dia(d->>'em');
    IF COALESCE(d->>'acao', '') NOT IN ('abrir', 'responder', 'retorno', 'mandar_link', 'ajudar_a_configurar', 'voltar_a_falar', 'conferir_pagamento', 'ligar', 'outra') OR COALESCE(d->>'dono', '') NOT IN ('maria', 'jean')
       OR v_em IS NULL OR v_em < v_hoje OR v_em > v_hoje + 730 OR length(COALESCE(d->>'nota', '')) > 120 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o que fazer, quem faz e um dia de hoje em diante.'));
    END IF;
    IF d->>'dono' = 'maria' AND l.so_jean THEN v_msg := 'so_jean'; END IF;
    IF v_msg IS NULL THEN
      IF COALESCE(d->>'acao_feita', '') <> '' AND l.acao_id::text = d->>'acao_feita' THEN INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'acao_feita') RETURNING id INTO v_atv;
      ELSE INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'acao_mudou') RETURNING id INTO v_atv; END IF;
      UPDATE crm_leads SET acao_id = nextval('crm_acao_seq'), acao = d->>'acao', acao_nota = NULLIF(btrim(COALESCE(d->>'nota', '')), ''), acao_em = v_em, dono = d->>'dono', acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
    END IF;
  ELSIF p_acao = 'crm_dono' THEN
    IF COALESCE(d->>'dono', '') NOT IN ('maria', 'jean') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha quem cuida.')); END IF;
    IF d->>'dono' = 'maria' AND l.so_jean THEN v_msg := 'so_jean';
    ELSE
      INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'dono_mudou') RETURNING id INTO v_atv;
      -- A mesma ação, com número novo: a Maria que já tinha lido a de antes não a faz por cima do Jean.
      UPDATE crm_leads SET dono = d->>'dono', acao_id = CASE WHEN acao IS NOT NULL THEN nextval('crm_acao_seq') END, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
    END IF;
  ELSIF p_acao = 'crm_mover' THEN
    IF COALESCE(d->>'etapa', '') NOT IN ('conversa', 'fechando') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o que aconteceu.')); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', CASE d->>'etapa' WHEN 'conversa' THEN 'conversou' ELSE 'proposta' END) RETURNING id INTO v_atv;
    UPDATE crm_leads SET proposta_em = CASE WHEN d->>'etapa' = 'fechando' THEN now() END, conversou_em = CASE WHEN d->>'etapa' = 'conversa' THEN now() ELSE conversou_em END, contato_em = now() WHERE id = l.id;
  ELSIF p_acao = 'crm_plano' THEN
    IF COALESCE(d->>'plano', '') NOT IN ('essencial', 'gestao', 'enterprise') OR COALESCE(d->>'ciclo', 'mensal') NOT IN ('mensal', 'anual') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o plano e o pagamento.')); END IF;
    -- O preço combinado tem uma fonte só, a Maria (crm.preco): a tela mostra, não grava.
    IF NULLIF(rx_central_valor(d->>'preco_combinado'), 0) IS DISTINCT FROM l.preco_combinado THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O preço combinado vem da Maria: diga a ela o valor, e ele aparece aqui. Deixe o campo como estava para mudar só o plano.'));
    END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'plano_mudou') RETURNING id INTO v_atv;
    UPDATE crm_leads SET plano_provavel = d->>'plano', ciclo_provavel = COALESCE(d->>'ciclo', 'mensal') WHERE id = l.id;
  ELSIF p_acao = 'crm_nota' THEN
    IF btrim(COALESCE(d->>'nota', '')) = '' OR length(d->>'nota') > 500 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva a nota (até 500 letras).')); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que, texto) VALUES (l.id, 'jean', 'nota', btrim(d->>'nota')) RETURNING id INTO v_atv;
  ELSIF p_acao = 'crm_reabrir' THEN
    IF p.etapa_codigo <> 'perdido' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'versao_velha', true, 'mensagem', 'Este lead já está no funil.')); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'reabriu') RETURNING id INTO v_atv;
    UPDATE crm_leads SET reaberto_em = GREATEST(clock_timestamp(), p.perdido_em + interval '1 millisecond', p.ultimo), perdido_em = NULL, motivo = NULL WHERE id = l.id;
  ELSE
    IF COALESCE(d->>'motivo', '') NOT IN ('nao_quis', 'sem_resposta', 'preco', 'ja_tem_outro', 'falta_funcao', 'nao_e_o_publico') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o motivo.')); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que, motivo) VALUES (l.id, 'jean', 'perdido', d->>'motivo') RETURNING id INTO v_atv;
    UPDATE crm_leads SET perdido_em = GREATEST(clock_timestamp(), p.ultimo, reaberto_em), motivo = d->>'motivo', acao_id = NULL, acao = NULL, acao_nota = NULL, acao_em = NULL, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
  END IF;
  IF v_msg = 'so_jean' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta pessoa pediu para a Maria não escrever e voltou pelo site: só você pode falar com ela.')); END IF;

  PERFORM rx_crm_publicar(l.id, p_acao <> 'crm_nota');
  v_reg := rx_central_registrar('crm_mudou', jsonb_build_object('lead', l.codigo, 'acao', p_acao), v_ip, v_nav, v_sessao);
  UPDATE crm_leads k SET versao_jean = CASE WHEN p_acao = 'crm_nota' THEN k.versao_jean ELSE k.versao END,
         desfazer = jsonb_build_object('registro', v_reg, 'versao', k.versao, 'antes', v_antes, 'atividades', jsonb_build_array(v_atv)) WHERE k.id = l.id RETURNING * INTO l;
  PERFORM rx_crm_avisar_maria();
  IF p_acao = 'crm_mover' AND l.etapa_codigo <> d->>'etapa' THEN
    v_msg := 'Anotado. A etapa continua a mesma, porque a pessoa já tem conta.';
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_strip_nulls(jsonb_build_object('ok', true, 'mensagem', v_msg, 'registro_id', v_reg, 'pode_desfazer', true, 'versao', l.versao)));
EXCEPTION WHEN others THEN
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'aviso_equipe', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
COMMENT ON FUNCTION rx_central_crm(text, text, jsonb, text, text) IS 'O CRM dos leads e a previsão na Central (sql/275, DEC-485): confere a sessão e a chave tela_leads_crm, acerta o CRM com os fatos e faz a ação. A escrita confere a versão e tem "Desfazer", menos o "Pediu para não chamar", que apaga (nível 2). Quem usa: o 04.';

-- ============================================================ 4) o Hoje
-- (cópia do sql/147; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_set(b, '{pendencias}', COALESCE(b->'pendencias', '{}') || rx_central_tela_inicio_indicacoes()
           -- sql/275 (DEC-485): quantos leads esperam o Jean, só com o CRM ligado.
           || CASE WHEN rx_central_cfg('tela_leads_crm') = 'SIM' THEN jsonb_build_object('leads_esperam', (SELECT count(*) FROM rx_crm_lista() x WHERE x.espera)) ELSE '{}' END)
    FROM (SELECT rx_central_tela_inicio_ind() AS b) t
$$;

SELECT rx_leitura_liberar();
