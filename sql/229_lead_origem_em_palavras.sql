SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/229 · A origem do lead em palavras: de onde a pessoa veio (ChatGPT, Google, Instagram, outro site...) (DEC-417).
-- O que é: a Central › Leads mostrava só a página ("página inicial"), mesmo quando o endereço trazia a fonte
--   (utm_source=chatgpt.com) ou o domínio de onde a pessoa veio (?ref=). Agora a origem diz primeiro a fonte, a partir
--   só do que já é gravado (a página com os utm_* e o ?ref=; as colunas utm_* do cadastro e do chat):
--   "ChatGPT (página inicial)", "Google, anúncio, campanha verao (/precos.html)", "outro site: exemplo.com.br",
--   "direto (página inicial)". Vale para os quatro tipos de lead (teste ao vivo, pedido de demonstração, chat e cadastro)
--   e para as clínicas sem lead do funil. Nada novo é coletado (a Política não muda).
--   1) rx_lead_fonte_nome: a lista fixa e pequena das fontes conhecidas (IAs, buscadores e redes), pelo domínio ou pelo
--      utm_source; fora dela, nulo.
--   2) rx_lead_fonte: a fonte de um endereço: o utm_source (a fonte dita pelo link) vem antes do ?ref= (o domínio de onde
--      a pessoa veio); com o identificador de clique do Google (gclid) e nada mais, "Google"; sem nada, "direto". Fora
--      da lista: "outro site: dominio" (ou o próprio utm_source, limpo).
--   3) rx_lead_origem (cópia do sql/172, reescrita): a fonte, o "anúncio" ou o "e-mail" (pelo utm_medium ou pelo gclid),
--      a campanha e a página entre parênteses. O gclid e o resto do endereço nunca aparecem.
--   4) rx_lead_origem_utm: monta o endereço a partir das colunas (a página e os utm_*) para a rx_lead_origem.
--   5) rx_leads_fontes (cópia do sql/143) e rx_leads_funil (cópia do sql/224): o cadastro e o chat passam a fonte e o
--      meio, não só a campanha.
--   6) rx_central_tela_funil (cópia do sql/155): o "Leads por fonte" do Crescimento junta pela fonte (sem a página).
-- Quem usa: o workflow 04 (Central › Leads e Análise › Crescimento), pela rx_leads e pela rx_leads_funil.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não. Muda tabela: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) as fontes conhecidas
CREATE OR REPLACE FUNCTION rx_lead_fonte_nome(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN t = '' THEN NULL
    WHEN t ~ '^rxsync(\.com\.br)?$' THEN 'direto'
    WHEN t ~ '^(chatgpt(\.com)?|chat\.openai\.com|openai(\.com)?)$' THEN 'ChatGPT'
    WHEN t ~ '^perplexity(\.ai)?$' THEN 'Perplexity'
    WHEN t ~ '^(gemini(\.google\.com)?|bard\.google\.com)$' THEN 'Gemini'
    WHEN t ~ '^claude(\.ai)?$' THEN 'Claude'
    WHEN t ~ '^copilot(\.microsoft\.com)?$' THEN 'Copilot'
    WHEN t ~ '^(google|google_?ads|adwords|google(\.[a-z]{2,3}){1,2}|[a-z0-9-]+\.google(\.[a-z]{2,3}){1,2})$' THEN 'Google'
    WHEN t ~ '^bing(\.com)?$' THEN 'Bing'
    WHEN t ~ '^duckduckgo(\.com)?$' THEN 'DuckDuckGo'
    WHEN t ~ '^(instagram(\.com)?|ig)$' THEN 'Instagram'
    WHEN t ~ '^(facebook(\.com)?|fb(\.com|\.me)?)$' THEN 'Facebook'
    WHEN t ~ '^(linkedin(\.com)?|lnkd\.in)$' THEN 'LinkedIn'
    WHEN t ~ '^(youtube(\.com)?|youtu\.be)$' THEN 'YouTube'
    WHEN t ~ '^(whatsapp(\.com)?|wa\.me)$' THEN 'WhatsApp'
    WHEN t ~ '^tiktok(\.com)?$' THEN 'TikTok'
    WHEN t ~ '^(x\.com|twitter(\.com)?|t\.co)$' THEN 'X (Twitter)'
  END
  FROM (SELECT regexp_replace(lower(btrim(COALESCE(p, ''))), '^((www|m|l|lm|mobile|web|api)\.)+', '') AS t) x
$$;
COMMENT ON FUNCTION rx_lead_fonte_nome(text) IS 'A lista fixa das fontes conhecidas do lead (sql/229, DEC-417), pelo domínio ou pelo utm_source: ChatGPT, Perplexity, Gemini, Claude, Copilot, Google, Bing, DuckDuckGo, Instagram, Facebook, LinkedIn, YouTube, WhatsApp, TikTok e X (Twitter); o próprio site é "direto"; fora da lista, nulo. Fonte nova entra num SQL novo.';

-- ============================================================ 2) a fonte de um endereço
CREATE OR REPLACE FUNCTION rx_lead_fonte(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  WITH c AS (
    SELECT NULLIF(left(regexp_replace(lower(replace(COALESCE(substring(COALESCE(p, '') FROM '[?&]utm_source=([^&#?]{1,80})'), ''), '%2E', '.')), '[^a-z0-9._-]', '', 'g'), 40), '') AS fonte,
           rx_lead_dominio(substring(COALESCE(p, '') FROM '[?&]ref=([^&#?]{1,90})')) AS dominio,
           COALESCE(p, '') ~ '[?&](gclid|gbraid|wbraid)=' AS clique_google
  )
  SELECT CASE
    WHEN fonte IS NOT NULL THEN COALESCE(rx_lead_fonte_nome(fonte), 'outro site: ' || rx_lead_dominio(fonte), fonte)
    WHEN dominio IS NOT NULL THEN COALESCE(rx_lead_fonte_nome(dominio), 'outro site: ' || dominio)
    WHEN clique_google THEN 'Google'
    ELSE 'direto' END
  FROM c
$$;
COMMENT ON FUNCTION rx_lead_fonte(text) IS 'A fonte do lead a partir do endereço gravado (sql/229, DEC-417): o utm_source vem antes do ?ref= (o domínio de onde a pessoa veio, sql/172); o gclid sozinho é "Google"; sem nada, "direto". Fora da lista da rx_lead_fonte_nome: "outro site: dominio" ou o próprio utm_source, limpo.';

-- ============================================================ 3) a origem em palavras
-- (cópia do sql/172, reescrita: a fonte primeiro, a página entre parênteses)
CREATE OR REPLACE FUNCTION rx_lead_origem(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  WITH c AS (
    SELECT NULLIF(btrim(COALESCE(p, '')), '') AS bruto,
           regexp_replace(regexp_replace(COALESCE(p, ''), '^https?://[^/]+', ''), '[?#].*$', '') AS caminho,
           NULLIF(btrim(regexp_replace(regexp_replace(COALESCE(substring(COALESCE(p, '') FROM '[?&]utm_campaign=([^&#?]{1,80})'), ''),
                  '\+|%20', ' ', 'g'), '[^[:alnum:] ._/-]', '', 'g')), '') AS campanha,
           lower(COALESCE(substring(COALESCE(p, '') FROM '[?&]utm_medium=([^&#?]{1,80})'), '')) AS meio,
           COALESCE(p, '') ~ '[?&](gclid|gbraid|wbraid)=' AS clique_google
  )
  SELECT CASE WHEN bruto IS NULL THEN NULL ELSE
           -- Sem fonte, mas com a campanha ou o meio: a campanha diz o bastante ("campanha verao", nunca "direto, campanha").
           concat_ws(', ', CASE WHEN rx_lead_fonte(p) <> 'direto' OR (campanha IS NULL AND meio = '' AND NOT clique_google) THEN rx_lead_fonte(p) END,
             CASE WHEN meio ~ '^(cpc|ppc|paid|paid[_-]?(search|social)|ads?|anuncio)$' OR (meio = '' AND clique_google) THEN 'anúncio'
                  WHEN meio ~ '^(e-?mail|newsletter)$' THEN 'e-mail' END,
             'campanha ' || campanha)
           || COALESCE(' (' || CASE WHEN caminho = '/' OR (caminho = '' AND bruto ~* '^https?://') THEN 'página inicial'
                                    WHEN caminho ~ '^/' THEN left(caminho, 80) END || ')', '')
         END
  FROM c
$$;
COMMENT ON FUNCTION rx_lead_origem(text) IS 'A origem do lead para a Central (sql/124, sql/171, sql/172; em palavras desde o sql/229, DEC-417): a fonte (rx_lead_fonte), o "anúncio" ou o "e-mail" (pelo utm_medium ou pelo gclid), a campanha e a página entre parênteses ("página inicial" no lugar de "/"), como "ChatGPT (página inicial)". O gclid e o resto do endereço nunca aparecem.';

-- ============================================================ 4) a origem a partir das colunas
CREATE OR REPLACE FUNCTION rx_lead_origem_utm(p_pagina text, p_fonte text, p_meio text, p_campanha text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT rx_lead_origem(NULLIF(COALESCE(NULLIF(btrim(COALESCE(p_pagina, '')), ''), '')
         || COALESCE(CASE WHEN COALESCE(p_pagina, '') LIKE '%?%' THEN '&' ELSE '?' END
                     || NULLIF(concat_ws('&', 'utm_source=' || NULLIF(btrim(p_fonte), ''), 'utm_medium=' || NULLIF(btrim(p_meio), ''),
                                         'utm_campaign=' || NULLIF(btrim(p_campanha), '')), ''), ''), ''))
$$;
COMMENT ON FUNCTION rx_lead_origem_utm(text, text, text, text) IS 'A origem do lead a partir das colunas (sql/229, DEC-417): a página (no chat, com o "?ref=") e os utm_* do cadastro ou do chat, pela rx_lead_origem; sem nada, nulo (a Central mostra "direto").';

-- ============================================================ 5) as fontes do lead e o funil, com a fonte e o meio
-- (cópia da versão valendo, do sql/143; os trechos marcados "sql/229")
CREATE OR REPLACE FUNCTION rx_leads_fontes()
 RETURNS TABLE (lead text, fonte text, ref text, criado_em timestamptz, nome text, clinica text, telefone text, email text,
                origem text, aceite_whatsapp boolean, detalhe jsonb, maria_tipo text)
 LANGUAGE sql STABLE AS $$
  WITH f AS (
    SELECT 'pedido'::text AS fonte, p.id::text AS ref, p.criado_em, NULLIF(btrim(p.nome), '') AS nome, NULLIF(btrim(p.clinica), '') AS clinica,
           NULLIF(btrim(p.telefone), '') AS telefone, NULLIF(lower(btrim(p.email)), '') AS email, rx_lead_origem(p.origem) AS origem,
           COALESCE(p.aceite_whatsapp, false) AS aceite_whatsapp,
           jsonb_build_object('plano_interesse', NULLIF(p.plano_interesse, ''), 'sistema_atual', NULLIF(p.sistema_atual, '')) AS detalhe,
           'formulario.enviado'::text AS maria_tipo
      FROM pedidos_demonstracao p
    UNION ALL
    SELECT 'teste', m.id::text, m.criado_em, NULL, NULLIF(btrim(m.clinica), ''), NULLIF(btrim(m.telefone), ''), NULL, rx_lead_origem(m.origem),
           COALESCE(m.aceite_whatsapp, false),
           jsonb_build_object('especialidade', COALESCE(m.config->>'rotulo', m.especialidade), 'mensagens', m.n_msgs,
                              'marcou_consulta', m.agendamento IS NOT NULL AND m.agendamento <> 'null'::jsonb),
           'mini_teste.concluido'
      FROM mini_teste m
    UNION ALL
    SELECT 'cadastro', c.cliente_id,
           -- A hora: a do aviso à Maria do cadastro começado (ficha.iniciada, 30 dias na maria_saida); senão, o atualizado_em
           -- (que o 20 grava só com a data: meio-dia, para errar no máximo 12 horas); sem nada, um dia fixo antigo.
           COALESCE((SELECT max(s.criado_em) FROM maria_saida s WHERE s.tipo = 'ficha.iniciada' AND s.ref_externa = c.cliente_id),
                    rx_lead_quando(c.atualizado_em) + CASE WHEN btrim(COALESCE(c.atualizado_em, '')) ~ '^\d{4}-\d{2}-\d{2}$' THEN interval '12 hours' ELSE interval '0' END,
                    timestamptz '2026-01-01 00:00-03'), NULLIF(btrim(c.representante_nome), ''),
           NULLIF(btrim(COALESCE(NULLIF(c._nome_fantasia, ''), c.razao_social)), ''), NULLIF(btrim(c.telefone), ''), NULLIF(lower(btrim(c.email)), ''),
           -- sql/229 (DEC-417): a fonte, o meio e a campanha do cadastro (antes, só a campanha).
           rx_lead_origem_utm(NULL, c.utm_source, c.utm_medium, c.utm_campaign),
           COALESCE(c.aceite_whatsapp, '') = 'SIM',
           jsonb_build_object('cliente_id', c.cliente_id, 'plano', NULLIF(c.plano, ''), 'ciclo', NULLIF(c._ciclo, '')),
           'ficha.iniciada'
      FROM cadastro c
     WHERE btrim(COALESCE(c.status, '')) = 'Lead sem aceite' AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
       AND btrim(COALESCE(c.data_aceite, '')) = ''
    UNION ALL
    -- sql/125 (DEC-266): o pedido do chat da Maria; a dúvida e o nome somem quando a Maria recebe (ou em 30 dias).
    -- sql/143 (DEC-291): a base_legal no detalhe (pedido_do_titular sem a caixa; consentimento nos de antes).
    SELECT 'chat', h.codigo, h.criado_em, NULLIF(btrim(COALESCE(h.nome, '')), ''), NULL, NULLIF(h.telefone, ''), NULL,
           -- sql/229 (DEC-417): a página (com o "?ref="), a fonte, o meio e a campanha do chat (antes, só a campanha).
           rx_lead_origem_utm(h.pagina, h.utm_source, h.utm_medium, h.utm_campaign),
           h.aceite_whatsapp, jsonb_build_object('duvida', h.duvida, 'rota', h.rota, 'entregue_em', h.entregue_em, 'base_legal', h.base_legal),
           'chat.iniciado'
      FROM chat_pedidos h
  ), k AS (
    SELECT f.*, rx_lead_chave(f.telefone, f.email) AS chave FROM f
  ), j AS (
    SELECT k.*, CASE WHEN k.email IS NULL THEN k.chave ELSE min(k.chave) OVER (PARTITION BY k.email) END AS chave_pessoa FROM k WHERE k.chave IS NOT NULL
  )
  SELECT md5(min(j.chave_pessoa) OVER (PARTITION BY j.chave)), j.fonte, j.ref, j.criado_em, j.nome, j.clinica, j.telefone, j.email, j.origem,
         j.aceite_whatsapp, j.detalhe, j.maria_tipo
    FROM j
$$;

COMMENT ON FUNCTION rx_leads_fontes() IS 'Cada pedido de demonstração, teste ao vivo, cadastro parado antes do aceite e pedido do chat da Maria (com a base legal no detalhe, sql/143), com o lead (md5 da pessoa) a que pertence (sql/124, sql/125 e sql/143); a origem em palavras, com a fonte e o meio do cadastro e do chat, desde o sql/229 (DEC-417).';

-- (cópia da versão valendo, do sql/224; o trecho marcado "sql/229")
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
           -- sql/229 (DEC-417): a fonte, o meio e a campanha do cadastro (antes, só a campanha).
           rx_lead_origem_utm(NULL, c.utm_source, c.utm_medium, c.utm_campaign) AS origem,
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

COMMENT ON FUNCTION rx_leads_funil() IS 'O funil dos Leads da Central, do lead ao teste e à contratação (sql/224, DEC-407): uma linha por pessoa ou clínica, com a etapa (sem_resposta, conversa, teste, contratou ou encerrado) pela regra da Central (rx_teste_em_curso, rx_central_situacao) e só as clínicas que contam nos totais (rx_clinica_nos_totais). A clínica que chegou sem lead entra como "c-" e o código; a origem dela com a fonte e o meio desde o sql/229 (DEC-417). Quem usa: rx_central_leads.';

-- ============================================================ 6) o Crescimento: os leads por fonte
-- (cópia da versão valendo, do sql/155; o trecho marcado "sql/229")
CREATE OR REPLACE FUNCTION rx_central_tela_funil()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  -- A medição dos leads (Q-LD-6): os que chegaram em 30 dias, os respondidos em 24 horas, a mediana até a primeira marca
  -- do Jean, os que viraram cliente e as origens. E a medição do cadastro progressivo por semana (sql/155, DEC-304).
  WITH l AS (
    SELECT x.*, (SELECT min(m.criado_em) FROM leads_marcas m WHERE m.fontes && x.refs AND m.desfeito_em IS NULL) AS resp
      FROM rx_leads() x WHERE x.primeiro > now() - interval '30 days'
  )
  SELECT rx_central_funil_dias(30) || jsonb_build_object('leads', jsonb_build_object(
    'total', (SELECT count(*) FROM l),
    'pedidos', (SELECT count(*) FROM l WHERE 'pedido' = ANY (l.fontes)),
    'testes', (SELECT count(*) FROM l WHERE 'teste' = ANY (l.fontes)),
    'cadastros', (SELECT count(*) FROM l WHERE 'cadastro' = ANY (l.fontes)),
    'respondidos_24h', (SELECT count(*) FROM l WHERE l.resp IS NOT NULL AND l.resp <= l.primeiro + interval '24 hours'),
    'mediana_min', (SELECT round(extract(epoch FROM percentile_cont(0.5) WITHIN GROUP (ORDER BY l.resp - l.primeiro)) / 60)::int FROM l WHERE l.resp IS NOT NULL),
    'clientes', (SELECT count(*) FROM l WHERE l.motivo = 'cliente'),
    -- sql/229 (DEC-417): junta pela fonte (o começo da origem, antes do meio, da campanha e da página), não pela origem inteira.
    'por_origem', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'leads', n) ORDER BY n DESC, o), '[]')
                     FROM (SELECT split_part(split_part(COALESCE(l.origem, 'direto'), ' (', 1), ', ', 1) AS o, count(*) AS n FROM l GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 8) t)),
    'cadastro', rx_central_cadastro_medicao(12));
$$;

COMMENT ON FUNCTION rx_central_tela_funil() IS 'Crescimento, 30 dias: os números, o por dia, a medição dos leads (sql/124, DEC-264; por fonte desde o sql/229, DEC-417) e a do cadastro progressivo por semana (sql/155, DEC-304).';
