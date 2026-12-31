SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/224 · Os Leads da Central com o funil inteiro: do lead ao teste e à contratação, numa tela só (DEC-407).
-- O que é:
--   1) rx_leads (cópia da do sql/126): a clínica ligada ao lead é a que conta nos totais (rx_clinica_nos_totais, DEC-399);
--      o lead ligado só a clínicas que não contam (a interna, a marcada como teste, a CLI-000, a de teste da cobrança)
--      sai da lista, também do número do Hoje e da medição do Crescimento. Antes, o lead ligado à clínica interna
--      ficava em "Sem resposta".
--   2) rx_leads_funil (nova): cada pessoa numa etapa só: Sem resposta, Em conversa (o lead sem clínica, como antes),
--      Em teste (rx_teste_em_curso, DEC-392), Contratou (a contratada que não cancelou) e Encerrado (o lead encerrado, o
--      teste que terminou sem contratar e a contratada cancelada), com a situação da clínica (rx_central_situacao,
--      DEC-402 e DEC-403). A clínica que aceitou os Termos sem ter sido lead também entra. Antes, a clínica que terminou
--      o cadastro e foi ao ar em teste sumia dos Leads (sem lead) ou ficava em Encerrados como "virou cliente".
--   3) rx_central_leads (cópia da do sql/182): a ação leads lista uma etapa do funil e conta todas (teste e contratou
--      são novas); o lead aberto leva a etapa e a situação.
-- O que não muda: as marcas ("Já respondi", "Encerrar o lead"), o lead aberto, o workflow 04 (manda tudo para cá).
-- Quem usa: o workflow 04 (Central › Leads); o Hoje e o Crescimento leem a rx_leads.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) os leads, sem os ligados a clínicas que não contam
-- (cópia da versão valendo, do sql/126; os trechos marcados "sql/224")
CREATE OR REPLACE FUNCTION rx_leads()
 RETURNS TABLE (lead text, ultimo timestamptz, primeiro timestamptz, nome text, clinica text, telefone text, email text, origem text,
                fontes text[], aceite_whatsapp boolean, estado text, motivo text, marca_id bigint, marca_em timestamptz, cliente_id text,
                refs text[])
 LANGUAGE sql STABLE AS $$
  WITH f AS (SELECT x.*, rx_lead_fref(x.fonte, x.ref) AS fref FROM rx_leads_fontes() x),
  l AS (
    SELECT f.lead, max(f.criado_em) AS ultimo, min(f.criado_em) AS primeiro,
           (array_agg(f.nome ORDER BY f.criado_em DESC) FILTER (WHERE f.nome IS NOT NULL))[1] AS nome,
           (array_agg(f.clinica ORDER BY f.criado_em DESC) FILTER (WHERE f.clinica IS NOT NULL))[1] AS clinica,
           (array_agg(f.telefone ORDER BY f.criado_em DESC) FILTER (WHERE f.telefone IS NOT NULL))[1] AS telefone,
           (array_agg(f.email ORDER BY f.criado_em DESC) FILTER (WHERE f.email IS NOT NULL))[1] AS email,
           (array_agg(f.origem ORDER BY f.criado_em DESC) FILTER (WHERE f.origem IS NOT NULL))[1] AS origem,
           array_agg(DISTINCT f.fonte) AS fontes, bool_or(f.aceite_whatsapp) AS aceite_whatsapp, array_agg(DISTINCT f.fref) AS refs
      FROM f GROUP BY f.lead
  ),
  -- As chaves válidas de cada lead e de cada cliente (o telefone com 12 ou 13 dígitos, o e-mail com @), calculadas uma vez.
  lk AS (
    SELECT DISTINCT f.lead, v.k FROM f, LATERAL (VALUES (rx_lead_chave(f.telefone, NULL)), (rx_lead_chave(NULL, f.email))) v(k) WHERE v.k IS NOT NULL
  ),
  ck AS (
    SELECT DISTINCT c.cliente_id, v.k, rx_clinica_nos_totais(c) AS conta FROM cadastro c, LATERAL (VALUES (rx_lead_chave(c.telefone, NULL)), (rx_lead_chave(NULL, c.email))) v(k)
     WHERE v.k IS NOT NULL AND btrim(COALESCE(c.data_aceite, '')) <> '' AND btrim(COALESCE(c.status, '')) NOT IN ('Lead sem aceite', 'Dados apagados')
  ),
  -- sql/224 (DEC-407): a clínica ligada é a que conta nos totais (rx_clinica_nos_totais); o lead ligado só a clínicas que
  -- não contam (a interna, a marcada como teste, a CLI-000, a de teste da cobrança) sai da lista.
  cl AS (SELECT lk.lead, min(ck.cliente_id) FILTER (WHERE ck.conta) AS cliente_id,
                NOT bool_or(ck.conta) AS so_fora
           FROM lk JOIN ck ON ck.k = lk.k GROUP BY lk.lead),
  -- A marca mais nova que não foi desfeita, de qualquer fonte do lead.
  mk AS (
    SELECT DISTINCT ON (f.lead) f.lead, m.id, m.estado, m.motivo, m.criado_em
      FROM f JOIN leads_marcas m ON f.fref = ANY (m.fontes) AND m.desfeito_em IS NULL
     ORDER BY f.lead, m.criado_em DESC, m.id DESC
  )
  SELECT l.lead, l.ultimo, l.primeiro, l.nome, l.clinica, l.telefone, l.email, l.origem, l.fontes, l.aceite_whatsapp,
         CASE WHEN cl.cliente_id IS NOT NULL THEN 'encerrado'
              WHEN mk.id IS NOT NULL AND (mk.criado_em >= l.ultimo OR mk.motivo = 'parou') THEN mk.estado
              ELSE 'sem_resposta' END,
         CASE WHEN cl.cliente_id IS NOT NULL THEN 'cliente'
              WHEN mk.id IS NOT NULL AND (mk.criado_em >= l.ultimo OR mk.motivo = 'parou') THEN mk.motivo END,
         CASE WHEN cl.cliente_id IS NULL AND mk.id IS NOT NULL AND (mk.criado_em >= l.ultimo OR mk.motivo = 'parou') THEN mk.id END,
         CASE WHEN cl.cliente_id IS NULL AND mk.id IS NOT NULL AND (mk.criado_em >= l.ultimo OR mk.motivo = 'parou') THEN mk.criado_em END,
         cl.cliente_id, l.refs
    FROM l LEFT JOIN cl ON cl.lead = l.lead LEFT JOIN mk ON mk.lead = l.lead
   WHERE NOT COALESCE(cl.so_fora, false)
$$;
COMMENT ON FUNCTION rx_leads() IS 'Os leads da Central, um por pessoa, com o estado: sem_resposta, conversa ou encerrado (virou cliente, não quis, pediu para parar ou sem retorno). A marca vale até a pessoa fazer algo novo, menos o "pediu para parar" (sql/124, DEC-264; a referência da fonte pela rx_lead_fref desde o sql/126; desde o sql/224, DEC-407, o lead ligado só a clínicas que não contam nos totais sai).';

-- ============================================================ 2) o funil
CREATE OR REPLACE FUNCTION rx_leads_funil()
 RETURNS TABLE (lead text, ultimo timestamptz, primeiro timestamptz, nome text, clinica text, telefone text, email text, origem text,
                fontes text[], aceite_whatsapp boolean, estado text, motivo text, marca_id bigint, marca_em timestamptz, cliente_id text,
                refs text[], etapa text, situacao text)
 LANGUAGE sql STABLE AS $$
  WITH x AS MATERIALIZED (SELECT * FROM rx_leads()),
  -- As clínicas que aceitaram os Termos e contam nos totais, com a etapa pela regra da Central: no teste em curso
  -- (rx_teste_em_curso), "teste"; o teste que terminou sem contratar, ou a contratada cancelada, "encerrado"; a
  -- contratada, "contratou". A situação é a que a Central mostra (rx_central_situacao).
  c AS MATERIALIZED (
    SELECT c.cliente_id, rx_central_nome(c) AS nome_clinica, rx_central_situacao(c) AS situacao,
           NULLIF(btrim(c.representante_nome), '') AS nome, NULLIF(btrim(c.telefone), '') AS telefone, NULLIF(lower(btrim(c.email)), '') AS email,
           rx_lead_origem(COALESCE('?x=1&utm_campaign=' || NULLIF(btrim(c.utm_campaign), ''), '')) AS origem,
           COALESCE(c.aceite_whatsapp, '') = 'SIM' AS aceite_whatsapp,
           COALESCE(rx_lead_quando(c.data_aceite), rx_lead_quando(c.atualizado_em), timestamptz '2026-01-01 00:00-03') AS aceite_em,
           CASE WHEN rx_teste_em_curso(c) THEN 'teste'
                WHEN lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' OR btrim(COALESCE(c.status, '')) = 'Cancelado' THEN 'encerrado'
                ELSE 'contratou' END AS etapa,
           CASE WHEN rx_teste_em_curso(c) THEN NULL
                WHEN lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' THEN 'teste_encerrado'
                WHEN btrim(COALESCE(c.status, '')) = 'Cancelado' THEN 'cancelou' END AS motivo
      FROM cadastro c
     WHERE btrim(COALESCE(c.data_aceite, '')) <> '' AND btrim(COALESCE(c.status, '')) NOT IN ('Lead sem aceite', 'Dados apagados')
       AND rx_clinica_nos_totais(c)
  )
  -- O lead (com ou sem clínica): sem clínica, a etapa é o estado do lead; com ela, a etapa da clínica.
  SELECT x.lead, GREATEST(x.ultimo, c.aceite_em), x.primeiro, x.nome, COALESCE(c.nome_clinica, x.clinica), x.telefone, x.email, x.origem,
         x.fontes, x.aceite_whatsapp, x.estado, CASE WHEN c.cliente_id IS NULL THEN x.motivo ELSE c.motivo END, x.marca_id, x.marca_em,
         x.cliente_id, x.refs,
         CASE WHEN c.cliente_id IS NOT NULL THEN c.etapa WHEN x.estado IN ('sem_resposta', 'conversa') THEN x.estado ELSE 'encerrado' END,
         c.situacao
    FROM x LEFT JOIN c ON c.cliente_id = x.cliente_id
  UNION ALL
  -- A clínica que chegou sem lead (o cadastro foi direto ao aceite, sem pedido, teste ao vivo nem chat): entra com a
  -- referência "c-" e o código, sem fontes (na Central, o toque abre a ficha).
  SELECT 'c-' || c.cliente_id, c.aceite_em, c.aceite_em, c.nome, c.nome_clinica, c.telefone, c.email, c.origem,
         '{}'::text[], c.aceite_whatsapp, 'encerrado', c.motivo, NULL::bigint, NULL::timestamptz, c.cliente_id, '{}'::text[],
         c.etapa, c.situacao
    FROM c WHERE NOT EXISTS (SELECT 1 FROM x WHERE x.cliente_id = c.cliente_id)
$$;
COMMENT ON FUNCTION rx_leads_funil() IS 'O funil dos Leads da Central, do lead ao teste e à contratação (sql/224, DEC-407): uma linha por pessoa ou clínica, com a etapa (sem_resposta, conversa, teste, contratou ou encerrado) pela regra da Central (rx_teste_em_curso, rx_central_situacao) e só as clínicas que contam nos totais (rx_clinica_nos_totais). A clínica que chegou sem lead entra como "c-" e o código. Quem usa: rx_central_leads.';

-- ============================================================ 3) a Central
-- (cópia da versão valendo, do sql/182; os trechos marcados "sql/224")
CREATE OR REPLACE FUNCTION rx_central_leads(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        v_lead text; v_visao text; l record; v_id bigint; v_reg bigint; rg record; v_motivo text; r jsonb;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF rx_central_cfg('tela_leads') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_leads', 'mensagem', 'Esta tela está desligada.'));
  END IF;

  IF p_acao = 'leads' THEN
    -- sql/224 (DEC-407): o funil inteiro, uma etapa por pessoa (rx_leads_funil), com o Em teste e o Contratou.
    v_visao := CASE WHEN d->>'visao' IN ('conversa', 'teste', 'contratou', 'encerrados') THEN d->>'visao' ELSE 'sem_resposta' END;
    WITH x AS MATERIALIZED (SELECT * FROM rx_leads_funil())
    SELECT jsonb_build_object(
      'visao', v_visao,
      'contagem', jsonb_build_object(
        'sem_resposta', (SELECT count(*) FROM x WHERE x.etapa = 'sem_resposta'),
        'sem_resposta_24h', (SELECT count(*) FROM x WHERE x.etapa = 'sem_resposta' AND x.ultimo < now() - interval '24 hours'),
        'conversa', (SELECT count(*) FROM x WHERE x.etapa = 'conversa'),
        'teste', (SELECT count(*) FROM x WHERE x.etapa = 'teste'),
        'contratou', (SELECT count(*) FROM x WHERE x.etapa = 'contratou'),
        'encerrados', (SELECT count(*) FROM x WHERE x.etapa = 'encerrado')),
      'leads', COALESCE((SELECT jsonb_agg(rx_lead_item(to_jsonb(y)) || jsonb_build_object('etapa', y.etapa, 'situacao', y.situacao) ORDER BY CASE WHEN v_visao = 'sem_resposta' THEN y.ultimo END ASC, y.ultimo DESC)
                           FROM (SELECT * FROM x z WHERE z.etapa = CASE v_visao WHEN 'encerrados' THEN 'encerrado' ELSE v_visao END
                                  ORDER BY CASE WHEN v_visao = 'sem_resposta' THEN z.ultimo END ASC, z.ultimo DESC LIMIT 100) y), '[]'))
      INTO r;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  IF p_acao = 'lead' THEN
    v_lead := rx_lead_resolver(btrim(COALESCE(d->>'id', '')));
    SELECT * INTO l FROM rx_leads() x WHERE x.lead = v_lead;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead não existe mais (os dados saem no prazo da Política).'));
    END IF;
    r := rx_lead_item(to_jsonb(l))
      -- sql/224 (DEC-407): a etapa no funil e a situação da clínica (nulas no lead que saiu do funil: a clínica não conta).
      || COALESCE((SELECT jsonb_build_object('etapa', f.etapa, 'situacao', f.situacao) FROM rx_leads_funil() f WHERE f.lead = v_lead), '{}')
      || jsonb_build_object(
      'fontes_detalhe', (SELECT COALESCE(jsonb_agg(jsonb_build_object('fonte', f.fonte, 'ref', f.ref, 'criado_em', f.criado_em, 'nome', f.nome,
                                 'clinica', f.clinica, 'telefone', f.telefone, 'email', f.email, 'origem', f.origem, 'aceite_whatsapp', f.aceite_whatsapp,
                                 'detalhe', f.detalhe
                                 -- a conversa do teste só aqui, no lead aberto (pesada para a lista).
                                 || CASE WHEN f.fonte = 'teste' THEN jsonb_build_object('conversa', (SELECT m.historico FROM mini_teste m WHERE m.id::text = f.ref)) ELSE '{}' END)
                                 ORDER BY f.criado_em DESC), '[]') FROM rx_leads_fontes() f WHERE f.lead = v_lead),
      -- A linha do tempo: o que a pessoa fez, o que a Maria recebeu e as marcas do Jean (as desfeitas não aparecem).
      'linha', (SELECT COALESCE(jsonb_agg(t.x ORDER BY t.quando DESC), '[]') FROM (
          SELECT f.criado_em AS quando, jsonb_build_object('quando', f.criado_em, 'tipo', f.fonte) AS x FROM rx_leads_fontes() f WHERE f.lead = v_lead
          UNION ALL
          SELECT s.criado_em, jsonb_build_object('quando', s.criado_em, 'tipo', 'maria_avisada') FROM rx_leads_fontes() f
            JOIN maria_saida s ON s.tipo = f.maria_tipo AND s.ref_externa = f.ref WHERE f.lead = v_lead
          UNION ALL
          SELECT s.fim_em, jsonb_build_object('quando', s.fim_em, 'tipo', CASE WHEN s.estado = 'entregue' THEN 'maria_recebeu' ELSE 'maria_nao_recebeu' END,
                                              'codigo', s.ultimo_codigo) FROM rx_leads_fontes() f
            JOIN maria_saida s ON s.tipo = f.maria_tipo AND s.ref_externa = f.ref WHERE f.lead = v_lead AND s.fim_em IS NOT NULL
          UNION ALL
          SELECT m.criado_em, jsonb_build_object('quando', m.criado_em, 'tipo', 'marca_' || m.estado, 'motivo', m.motivo, 'por', m.por)
            FROM leads_marcas m WHERE m.fontes && l.refs AND m.desfeito_em IS NULL
             AND NOT (m.por = 'maria' AND m.motivo IS DISTINCT FROM 'parou')
          UNION ALL
          -- sql/182 (DEC-341): o que a Maria fez com o lead (a situação e a hora em que aconteceu, sem o texto da conversa).
          SELECT e.quando, jsonb_build_object('quando', e.quando, 'tipo', 'maria_' || e.situacao) FROM rx_lead_maria_eventos(l.refs) e) t));
    PERFORM rx_central_registrar('viu_lead', jsonb_build_object('lead', left(v_lead, 8)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  IF p_acao IN ('lead_marcar', 'lead_encerrar') THEN
    v_lead := rx_lead_resolver(btrim(COALESCE(d->>'id', '')));
    SELECT * INTO l FROM rx_leads() x WHERE x.lead = v_lead;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead não existe mais.'));
    END IF;
    IF l.motivo = 'cliente' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead já é cliente: o que fazer fica na ficha da clínica.'));
    END IF;
    IF p_acao = 'lead_encerrar' THEN
      v_motivo := d->>'motivo';
      IF v_motivo IS NULL OR v_motivo NOT IN ('nao_quis', 'parou', 'sem_retorno') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o motivo.'));
      END IF;
    END IF;
    INSERT INTO leads_marcas (lead, estado, motivo, por, fontes) VALUES (v_lead, CASE WHEN p_acao = 'lead_marcar' THEN 'conversa' ELSE 'encerrado' END, v_motivo, 'jean', l.refs)
      RETURNING id INTO v_id;
    v_reg := rx_central_registrar(CASE WHEN p_acao = 'lead_marcar' THEN 'lead_marcado' ELSE 'lead_encerrado' END,
                                  jsonb_build_object('marca_id', v_id, 'lead', left(v_lead, 8), 'motivo', v_motivo), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_reg, 'pode_desfazer', true,
      'mensagem', CASE WHEN p_acao = 'lead_marcar' THEN 'Marcado como em conversa.' ELSE 'Lead encerrado.' END));
  END IF;

  -- O "Desfazer" da mensagem rápida (a ação geral desfazer, que o 04 manda para cá quando o registro é de um lead).
  IF p_acao = 'desfazer' THEN
    SELECT * INTO rg FROM central_registro WHERE id = NULLIF(d->>'registro_id', '')::bigint AND evento IN ('lead_marcado', 'lead_encerrado');
    IF NOT FOUND OR rg.desfeito_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não há o que desfazer.'));
    END IF;
    UPDATE leads_marcas SET desfeito_em = now() WHERE id = (rg.detalhe->>'marca_id')::bigint AND desfeito_em IS NULL;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    PERFORM rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Desfeito.'));
  END IF;

  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'aviso_equipe', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
COMMENT ON FUNCTION rx_central_leads(text, text, jsonb, text, text) IS 'A seção Leads da Central (sql/124, DEC-264): leads (a lista de uma etapa do funil e as contagens; as etapas Em teste e Contratou desde o sql/224, DEC-407), lead (um lead, com as fontes e a linha do tempo, com o que a Maria fez desde o sql/182), lead_marcar ("Já respondi", sem confirmação), lead_encerrar (com o motivo) e o desfazer das duas. O workflow 04 manda para cá.';
