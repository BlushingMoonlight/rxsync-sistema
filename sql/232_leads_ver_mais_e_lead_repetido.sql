SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/232 · Os Leads da Central com o "Ver mais" e o diálogo do lead repetido com os códigos (DEC-422).
-- O que é:
--   1) rx_central_lead_repetido (nova): na ficha do lead sem aceite que repete uma conta da mesma clínica (a mesma regra
--      do "Excluir a clínica", rx_cadastro_conta_igual, sql/212 e sql/213), o código da conta, por que casou (o mesmo
--      telefone ou o mesmo e-mail, e o nome do representante junto) e se o lead tem algo fora do banco (instância na
--      Evolution, cliente no Asaas ou caixa no Chatwoot), quando ele segue o caminho de sempre, pelo 31. Só códigos:
--      nem nome nem e-mail. Nula quando não é lead repetido.
--   2) rx_central_tela_cliente (a do sql/147, a ficha): a de antes mais o "lead_repetido" da ficha, para o diálogo do
--      "Excluir a clínica" dizer qual lead sai e qual conta continua igual, antes do toque.
--   3) rx_central_leads (cópia da do sql/224): a lista de cada etapa vem de 100 em 100, a partir de "desde", e diz se
--      há mais ("mais"); a ordem é a mesma, com o lead no fim para desempatar. Antes, a lista parava em 100 sem aviso.
-- O que não muda: o "Excluir a clínica" (rx_central_clinicas), as contagens, o lead aberto, as marcas e o workflow 04
--   (manda tudo para cá e devolve a ficha como vem).
-- Quem usa: o workflow 04 (a Central: a ficha e Leads).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) o lead repetido, na ficha
CREATE OR REPLACE FUNCTION rx_central_lead_repetido(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('conta', d.cliente_id,
           'por', CASE WHEN rx_cadastro_tel_chave(c.telefone) IN (rx_cadastro_tel_chave(d.telefone), rx_cadastro_tel_chave(d.numero_whatsapp))
                         OR rx_cadastro_tel_chave(c.numero_whatsapp) IN (rx_cadastro_tel_chave(d.telefone), rx_cadastro_tel_chave(d.numero_whatsapp)) THEN 'o mesmo telefone'
                       ELSE 'o mesmo e-mail' END
             || CASE WHEN lower(regexp_replace(btrim(COALESCE(c.representante_nome, '')), '\s+', ' ', 'g')) ~ '^\S+ \S+'
                      AND lower(regexp_replace(btrim(COALESCE(c.representante_nome, '')), '\s+', ' ', 'g'))
                        = lower(regexp_replace(btrim(COALESCE(d.representante_nome, '')), '\s+', ' ', 'g')) THEN ' e o mesmo nome do representante' ELSE '' END,
           -- o mesmo teste do sql/213: com algo fora do banco, o lead segue o caminho de sempre, pelo 31, e recebe o e-mail.
           'fora', btrim(COALESCE(c.instancia_evolution, '')) <> '' OR btrim(COALESCE(c.asaas_cliente_id, '')) <> ''
             OR btrim(COALESCE(c.asaas_assinatura_id, '')) <> '' OR btrim(COALESCE(c.website_token, '')) <> ''
             OR btrim(COALESCE(c.inbox_id, '')) <> '' OR btrim(COALESCE(c.inbox_id_whatsapp, '')) <> '' OR btrim(COALESCE(c.inbox_id_teste, '')) <> '')
    FROM cadastro c CROSS JOIN LATERAL rx_cadastro_conta_igual(c) d
   WHERE c.cliente_id = p_cliente AND btrim(COALESCE(c.status, '')) = 'Lead sem aceite' AND btrim(COALESCE(c.data_aceite, '')) = ''
     AND d.cliente_id IS NOT NULL
   LIMIT 1
$$;
COMMENT ON FUNCTION rx_central_lead_repetido(text) IS 'O lead sem aceite que repete uma conta da mesma clínica, para a ficha da Central (sql/232, DEC-422): o código da conta (conta), por que casou (por) e se o lead tem algo fora do banco (fora: segue pelo 31, com o e-mail). A mesma regra do "Excluir a clínica" (rx_cadastro_conta_igual, sql/212 e sql/213). Só códigos, nunca nome nem e-mail. Nula quando não é lead repetido. Quem usa: rx_central_tela_cliente.';

-- ============================================================ 2) a ficha, com o lead repetido
-- (a do sql/147, com o trecho marcado "sql/232")
CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN jsonb_typeof(b->'cliente') = 'object'
           THEN jsonb_set(b, '{cliente}', (b->'cliente') || jsonb_build_object('indicacao', rx_indicacao_da_clinica(p_cliente))
                  -- sql/232 (DEC-422): o lead repetido, para o diálogo do "Excluir a clínica".
                  || CASE WHEN rx_central_lead_repetido(p_cliente) IS NULL THEN '{}'::jsonb
                          ELSE jsonb_build_object('lead_repetido', rx_central_lead_repetido(p_cliente)) END)
           ELSE b END
    FROM (SELECT rx_central_tela_cliente_ind(p_cliente) AS b) t
$$;
COMMENT ON FUNCTION rx_central_tela_cliente(text) IS 'A ficha da clínica na Central: a de antes (rx_central_tela_cliente_ind) mais o bloco Indicação da Cobrança (sql/147, DEC-297) e, no lead sem aceite que repete uma conta, o lead_repetido (sql/232, DEC-422).';

-- ============================================================ 3) os Leads, com o "Ver mais"
-- (cópia da versão valendo, do sql/224; os trechos marcados "sql/232")
CREATE OR REPLACE FUNCTION rx_central_leads(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        v_lead text; v_visao text; v_desde int; l record; v_id bigint; v_reg bigint; rg record; v_motivo text; r jsonb;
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
    -- sql/232 (DEC-422): o "Ver mais": a lista vem de 100 em 100, a partir de "desde" (0 na primeira), e diz se há mais.
    v_desde := CASE WHEN COALESCE(d->>'desde', '') ~ '^\d{1,6}$' THEN (d->>'desde')::int ELSE 0 END;
    WITH x AS MATERIALIZED (SELECT * FROM rx_leads_funil())
    SELECT jsonb_build_object(
      'visao', v_visao,
      'desde', v_desde,
      'mais', (SELECT count(*) FROM x WHERE x.etapa = CASE v_visao WHEN 'encerrados' THEN 'encerrado' ELSE v_visao END) > v_desde + 100,
      'contagem', jsonb_build_object(
        'sem_resposta', (SELECT count(*) FROM x WHERE x.etapa = 'sem_resposta'),
        'sem_resposta_24h', (SELECT count(*) FROM x WHERE x.etapa = 'sem_resposta' AND x.ultimo < now() - interval '24 hours'),
        'conversa', (SELECT count(*) FROM x WHERE x.etapa = 'conversa'),
        'teste', (SELECT count(*) FROM x WHERE x.etapa = 'teste'),
        'contratou', (SELECT count(*) FROM x WHERE x.etapa = 'contratou'),
        'encerrados', (SELECT count(*) FROM x WHERE x.etapa = 'encerrado')),
      'leads', COALESCE((SELECT jsonb_agg(rx_lead_item(to_jsonb(y)) || jsonb_build_object('etapa', y.etapa, 'situacao', y.situacao) ORDER BY y.ord)
                           FROM (SELECT z.*, row_number() OVER (ORDER BY CASE WHEN v_visao = 'sem_resposta' THEN z.ultimo END ASC, z.ultimo DESC, z.lead) AS ord FROM (SELECT * FROM x z WHERE z.etapa = CASE v_visao WHEN 'encerrados' THEN 'encerrado' ELSE v_visao END
                                  -- sql/232: a mesma ordem de antes, com o lead no fim para o "Ver mais" não repetir nem pular ninguém.
                                  ORDER BY CASE WHEN v_visao = 'sem_resposta' THEN z.ultimo END ASC, z.ultimo DESC, z.lead
                                  OFFSET v_desde LIMIT 100) z) y), '[]'))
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
COMMENT ON FUNCTION rx_central_leads(text, text, jsonb, text, text) IS 'A seção Leads da Central (sql/124, DEC-264): leads (a lista de uma etapa do funil, de 100 em 100 com o "Ver mais" desde o sql/232, DEC-422, e as contagens; as etapas Em teste e Contratou desde o sql/224, DEC-407), lead (um lead, com as fontes e a linha do tempo, com o que a Maria fez desde o sql/182), lead_marcar ("Já respondi", sem confirmação), lead_encerrar (com o motivo) e o desfazer das duas. O workflow 04 manda para cá.';
