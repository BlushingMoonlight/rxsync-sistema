SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/124 · Os leads na Central (DEC-264; o desenho em docs/front/leads.md) e o teto de e-mails de lead ao Jean (DEC-267).
-- O que é:
--   1) leads_marcas: as marcas do Jean em cada lead ("Já respondi", "Encerrar o lead"), com desfazer; guarda as
--      referências das fontes do lead (p-, t-, c- e o código), nunca o telefone nem o e-mail, e vale enquanto uma delas
--      existir (o lead que ganha ou perde uma fonte continua com a marca); sai em 12 meses e quando nenhuma fonte sobra;
--   2) rx_leads_fontes / rx_leads: os leads juntados pela pessoa (o mesmo telefone ou e-mail): o pedido de demonstração
--      (pedidos_demonstracao, 180 dias), o teste ao vivo (mini_teste, 90 dias) e o cadastro parado antes do aceite
--      (cadastro "Lead sem aceite"); o estado (Sem resposta, Em conversa, Encerrado) sai das marcas e do cadastro que
--      aceitou os Termos (virou cliente);
--   3) rx_central_leads: as ações da Central (leads, lead, lead_marcar, lead_encerrar e o desfazer delas), com a chave
--      tela_leads (nasce ligada, como as outras telas de leitura);
--   4) o Hoje ganha "leads sem resposta" (atenção depois de 24 horas) e o Crescimento perde as listas (Q-LD-1);
--   5) rx_lead_email_cota: o teto de e-mails de lead novo ao Jean por dia (leads_email_teto, 30 no começo); quando passa,
--      um e-mail só avisa que os próximos ficam só na Central › Leads;
--   6) a limpeza diária (o 03) apaga as marcas velhas e as sem lead.
-- Quem usa: o workflow 04 (Central) e os 20, 40 e 41 (o teto); o 03 (a limpeza).
-- Pode rodar de novo: sim (IF NOT EXISTS, ON CONFLICT DO NOTHING e CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) as marcas
CREATE TABLE IF NOT EXISTS leads_marcas (
  id          bigserial PRIMARY KEY,
  lead        text NOT NULL,
  estado      text NOT NULL,
  motivo      text,
  por         text NOT NULL DEFAULT 'jean',
  criado_em   timestamptz NOT NULL DEFAULT now(),
  desfeito_em timestamptz,
  fontes      text[] NOT NULL DEFAULT '{}'
);
ALTER TABLE leads_marcas ADD COLUMN IF NOT EXISTS fontes text[] NOT NULL DEFAULT '{}';
DO $$ BEGIN
  ALTER TABLE leads_marcas ADD CONSTRAINT leads_marcas_estado_ck CHECK (estado IN ('conversa', 'encerrado'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN
  ALTER TABLE leads_marcas ADD CONSTRAINT leads_marcas_motivo_ck CHECK (motivo IS NULL OR motivo IN ('nao_quis', 'parou', 'sem_retorno'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
CREATE INDEX IF NOT EXISTS leads_marcas_lead_ix ON leads_marcas (lead, criado_em DESC);
CREATE INDEX IF NOT EXISTS leads_marcas_fontes_ix ON leads_marcas USING gin (fontes);
COMMENT ON TABLE leads_marcas IS 'As marcas do Jean nos leads da Central (Já respondi, Encerrar o lead), com desfazer; 12 meses, e saem quando o lead some (sql/124, DEC-264).';
COMMENT ON COLUMN leads_marcas.id IS 'O número da marca.';
COMMENT ON COLUMN leads_marcas.lead IS 'O código do lead na hora da marca (o md5 da chave da pessoa, o mesmo da página): só para o registro; a marca vale pelas fontes.';
COMMENT ON COLUMN leads_marcas.fontes IS 'As fontes do lead na hora da marca: p-<pedido>, t-<teste> e c-<código do cadastro>. A marca vale para o lead que tiver qualquer uma delas.';
COMMENT ON COLUMN leads_marcas.estado IS 'conversa (o Jean respondeu) ou encerrado.';
COMMENT ON COLUMN leads_marcas.motivo IS 'No encerrado: nao_quis, parou (pediu para parar) ou sem_retorno. Virou cliente não é marca: sai do cadastro.';
COMMENT ON COLUMN leads_marcas.por IS 'Quem marcou: jean (pela Central). A Maria entra quando devolver o lead.atualizado (DEC-264, Q-LD-2).';
COMMENT ON COLUMN leads_marcas.criado_em IS 'Quando foi marcada.';
COMMENT ON COLUMN leads_marcas.desfeito_em IS 'Quando o Jean desfez (a marca deixa de valer e fica para o registro).';

-- ============================================================ 2) os leads
-- A chave da pessoa: o telefone (só dígitos, com o 55) quando tem 12 ou 13 dígitos; senão, o e-mail em minúsculas.
CREATE OR REPLACE FUNCTION rx_lead_chave(p_tel text, p_email text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  -- Sem FROM, para o Postgres poder embutir a função na consulta (é chamada uma vez por fonte e por cliente).
  SELECT CASE WHEN length(rx_maria_telefone(p_tel)) BETWEEN 12 AND 13 THEN 't' || rx_maria_telefone(p_tel)
              WHEN lower(btrim(COALESCE(p_email, ''))) ~ '^[^@\s]+@[^@\s]+$' THEN 'e' || lower(btrim(COALESCE(p_email, ''))) END
$$;
COMMENT ON FUNCTION rx_lead_chave(text, text) IS 'A chave da pessoa nos leads (sql/124): t + o telefone com o 55, ou e + o e-mail; nulo sem os dois.';

-- A origem sem o identificador do clique: o caminho da página e a campanha (utm_campaign), como no e-mail ao Jean (DEC-261).
CREATE OR REPLACE FUNCTION rx_lead_origem(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT NULLIF(btrim(concat_ws(' · ',
           NULLIF(regexp_replace(regexp_replace(COALESCE(p, ''), '^https?://[^/]+', ''), '[?#].*$', ''), ''),
           'campanha ' || NULLIF(substring(COALESCE(p, '') FROM '[?&]utm_campaign=([^&#]{1,80})'), ''))), '')
$$;
COMMENT ON FUNCTION rx_lead_origem(text) IS 'A origem do lead para a Central (sql/124): o caminho da página e a campanha, sem o resto do endereço (o gclid nunca aparece).';

-- O texto de data e hora do cadastro (AAAA-MM-DD HH:MM[:SS], horário de Brasília) em timestamptz; inválido = nulo.
CREATE OR REPLACE FUNCTION rx_lead_quando(p text) RETURNS timestamptz LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE v text := left(btrim(COALESCE(p, '')), 19);
BEGIN
  IF v !~ '^\d{4}-\d{2}-\d{2}([ T]\d{2}:\d{2}(:\d{2})?)?$' THEN RETURN NULL; END IF;
  RETURN (replace(v, 'T', ' ')::timestamp) AT TIME ZONE 'America/Sao_Paulo';
EXCEPTION WHEN others THEN RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_lead_quando(text) IS 'Data e hora do cadastro (texto, horário de Brasília) em timestamptz; inválida = nulo (sql/124).';

-- Cada coisa que a pessoa fez (uma linha por fonte), já com a chave da pessoa. A mesma pessoa com dois telefones e o
-- mesmo e-mail vira um lead só (o menor das chaves do mesmo e-mail).
-- Limite conhecido: a junção não é transitiva (A e B pelo e-mail, B e C pelo telefone, C e D por outro e-mail podem ficar
-- em dois leads); a marca vale pelas fontes, então nada se perde, só a lista mostra a pessoa duas vezes.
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
           rx_lead_origem(COALESCE(NULLIF(concat_ws('&', '?x=1', 'utm_campaign=' || NULLIF(c.utm_campaign, '')), '?x=1'), '') || ''),
           COALESCE(c.aceite_whatsapp, '') = 'SIM',
           jsonb_build_object('cliente_id', c.cliente_id, 'plano', NULLIF(c.plano, ''), 'ciclo', NULLIF(c._ciclo, '')),
           'ficha.iniciada'
      FROM cadastro c
     WHERE btrim(COALESCE(c.status, '')) = 'Lead sem aceite' AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
       AND btrim(COALESCE(c.data_aceite, '')) = ''
  ), k AS (
    SELECT f.*, rx_lead_chave(f.telefone, f.email) AS chave FROM f
  ), j AS (
    SELECT k.*, CASE WHEN k.email IS NULL THEN k.chave ELSE min(k.chave) OVER (PARTITION BY k.email) END AS chave_pessoa FROM k WHERE k.chave IS NOT NULL
  )
  SELECT md5(min(j.chave_pessoa) OVER (PARTITION BY j.chave)), j.fonte, j.ref, j.criado_em, j.nome, j.clinica, j.telefone, j.email, j.origem,
         j.aceite_whatsapp, j.detalhe, j.maria_tipo
    FROM j
$$;
COMMENT ON FUNCTION rx_leads_fontes() IS 'Cada pedido de demonstração, teste ao vivo e cadastro parado antes do aceite, com o lead (md5 da pessoa) a que pertence (sql/124, DEC-264).';

-- Um lead por linha, com o estado. Virou cliente: o mesmo telefone ou e-mail num cadastro que aceitou os Termos.
CREATE OR REPLACE FUNCTION rx_leads()
 RETURNS TABLE (lead text, ultimo timestamptz, primeiro timestamptz, nome text, clinica text, telefone text, email text, origem text,
                fontes text[], aceite_whatsapp boolean, estado text, motivo text, marca_id bigint, marca_em timestamptz, cliente_id text,
                refs text[])
 LANGUAGE sql STABLE AS $$
  WITH f AS (SELECT x.*, left(x.fonte, 1) || '-' || x.ref AS fref FROM rx_leads_fontes() x),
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
    SELECT DISTINCT c.cliente_id, v.k FROM cadastro c, LATERAL (VALUES (rx_lead_chave(c.telefone, NULL)), (rx_lead_chave(NULL, c.email))) v(k)
     WHERE v.k IS NOT NULL AND btrim(COALESCE(c.data_aceite, '')) <> '' AND btrim(COALESCE(c.status, '')) NOT IN ('Lead sem aceite', 'Dados apagados')
       AND upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
  ),
  cl AS (SELECT lk.lead, min(ck.cliente_id) AS cliente_id FROM lk JOIN ck ON ck.k = lk.k GROUP BY lk.lead),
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
$$;
COMMENT ON FUNCTION rx_leads() IS 'Os leads da Central, um por pessoa, com o estado: sem_resposta, conversa ou encerrado (virou cliente, não quis, pediu para parar ou sem retorno). A marca vale até a pessoa fazer algo novo, menos o "pediu para parar" (sql/124, DEC-264).';

-- ============================================================ 3) as ações da Central
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('tela_leads', 'SIM', 'Leads: pedidos de demonstração, testes ao vivo e cadastros parados, um por pessoa, com o estado (sql/124, DEC-264)', 1, false),
  ('leads_email_teto', '30', 'Quantos e-mails de lead novo vão ao Jean por dia (20, 40 e 41); passou, um e-mail só avisa e o resto fica na Central › Leads (sql/124, DEC-267)', 2, true)
ON CONFLICT (chave) DO NOTHING;

-- O lead pedido pela página: o md5 (32 letras), o WhatsApp que o e-mail ao Jean cita (w-<dígitos>, no pedido e no teste ao vivo)
-- ou a fonte (p-<pedido>, t-<teste>, c-<código>).
CREATE OR REPLACE FUNCTION rx_lead_resolver(p text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN p ~ '^[0-9a-f]{32}$' THEN p
    WHEN p ~ '^w-\d{10,13}$' THEN (SELECT f.lead FROM rx_leads_fontes() f WHERE rx_maria_telefone(f.telefone) = rx_maria_telefone(substr(p, 3))
                                    ORDER BY f.criado_em DESC LIMIT 1)
    WHEN p ~ '^[ptc]-.{1,64}$' THEN (SELECT f.lead FROM rx_leads_fontes() f
                                      WHERE f.fonte = CASE left(p, 1) WHEN 'p' THEN 'pedido' WHEN 't' THEN 'teste' ELSE 'cadastro' END
                                        AND f.ref = substr(p, 3) LIMIT 1)
  END
$$;
COMMENT ON FUNCTION rx_lead_resolver(text) IS 'O lead a partir do que a página manda: o md5, o WhatsApp (w-) ou a fonte do e-mail ao Jean (p-, t- ou c- e o código) (sql/124).';

CREATE OR REPLACE FUNCTION rx_lead_item(l jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', l->>'lead', 'nome', l->'nome', 'clinica', l->'clinica', 'telefone', l->'telefone', 'email', l->'email',
    'origem', l->'origem', 'fontes', l->'fontes', 'ultimo', l->'ultimo', 'primeiro', l->'primeiro',
    'horas', floor(extract(epoch FROM now() - (l->>'ultimo')::timestamptz) / 3600)::int,
    'aceite_whatsapp', l->'aceite_whatsapp', 'estado', l->'estado', 'motivo', l->'motivo', 'marca_id', l->'marca_id', 'marca_em', l->'marca_em',
    'cliente_id', l->'cliente_id')
$$;
COMMENT ON FUNCTION rx_lead_item(jsonb) IS 'Um lead (uma linha da rx_leads em jsonb) no formato da Central (sql/124).';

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
    v_visao := CASE WHEN d->>'visao' IN ('conversa', 'encerrados') THEN d->>'visao' ELSE 'sem_resposta' END;
    WITH x AS MATERIALIZED (SELECT * FROM rx_leads())
    SELECT jsonb_build_object(
      'visao', v_visao,
      'contagem', jsonb_build_object(
        'sem_resposta', (SELECT count(*) FROM x WHERE x.estado = 'sem_resposta'),
        'sem_resposta_24h', (SELECT count(*) FROM x WHERE x.estado = 'sem_resposta' AND x.ultimo < now() - interval '24 hours'),
        'conversa', (SELECT count(*) FROM x WHERE x.estado = 'conversa'),
        'encerrados', (SELECT count(*) FROM x WHERE x.estado = 'encerrado')),
      'leads', COALESCE((SELECT jsonb_agg(rx_lead_item(to_jsonb(y)) ORDER BY CASE WHEN v_visao = 'sem_resposta' THEN y.ultimo END ASC, y.ultimo DESC)
                           FROM (SELECT * FROM x z WHERE z.estado = CASE v_visao WHEN 'encerrados' THEN 'encerrado' ELSE v_visao END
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
    r := rx_lead_item(to_jsonb(l)) || jsonb_build_object(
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
            FROM leads_marcas m WHERE m.fontes && l.refs AND m.desfeito_em IS NULL) t));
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
COMMENT ON FUNCTION rx_central_leads(text, text, jsonb, text, text) IS 'A seção Leads da Central (sql/124, DEC-264): leads (a lista de uma visão e as contagens), lead (um lead, com as fontes e a linha do tempo), lead_marcar ("Já respondi", sem confirmação), lead_encerrar (com o motivo) e o desfazer das duas. O workflow 04 manda para cá.';

-- ============================================================ 4) o Hoje e o Crescimento
-- O Hoje: a função de antes fica com outro nome (uma vez só) e a nova junta os leads sem resposta.
DO $$ BEGIN
  IF to_regprocedure('rx_central_tela_inicio_base()') IS NULL THEN
    ALTER FUNCTION rx_central_tela_inicio() RENAME TO rx_central_tela_inicio_base;
  END IF;
END $$;
COMMENT ON FUNCTION rx_central_tela_inicio_base() IS 'O Hoje até o sql/084 (sem mudança, com outro nome desde o sql/124): a rx_central_tela_inicio parte dele.';
CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_set(b, '{pendencias}', COALESCE(b->'pendencias', '{}') || (
    SELECT jsonb_build_object('leads_sem_resposta', count(*), 'leads_24h', count(*) FILTER (WHERE x.ultimo < now() - interval '24 hours'),
                              'leads_mais_antigo', min(x.ultimo))
      FROM rx_leads() x WHERE x.estado = 'sem_resposta' AND rx_central_cfg('tela_leads') = 'SIM'))
    FROM (SELECT rx_central_tela_inicio_base() AS b) t
$$;
COMMENT ON FUNCTION rx_central_tela_inicio() IS 'O Hoje da Central: o de antes (rx_central_tela_inicio_base) mais os leads sem resposta, os de mais de 24 horas e o mais antigo (sql/124, DEC-264).';

-- O Crescimento fica só com a análise (Q-LD-1): os números e o por dia; as listas passam aos Leads.
CREATE OR REPLACE FUNCTION rx_central_tela_funil()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  -- A medição dos leads (Q-LD-6): os que chegaram em 30 dias, os respondidos em 24 horas, a mediana até a primeira marca
  -- do Jean, os que viraram cliente e as origens.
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
    'por_origem', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'leads', n) ORDER BY n DESC, o), '[]')
                     FROM (SELECT COALESCE(l.origem, 'direto') AS o, count(*) AS n FROM l GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 8) t)));
$$;
COMMENT ON FUNCTION rx_central_tela_funil() IS 'Crescimento, 30 dias: os números, o por dia e a medição dos leads (sql/124: as listas de pedidos e de testes ao vivo passaram à seção Leads, DEC-264).';
UPDATE central_config SET descricao = 'Crescimento: os números e o por dia dos pedidos de demonstração, testes ao vivo e cadastros dos últimos 30 dias (as listas ficam em Leads, sql/124)'
 WHERE chave = 'tela_funil';

-- ============================================================ 5) o teto de e-mails de lead ao Jean
-- Conta os e-mails de lead do dia (Brasília) em estado_workflows ('leads', 'email_dia'). Devolve mandar (até o teto),
-- resumo (o primeiro depois do teto: um e-mail só avisa) e o teto. O e-mail do aceite (cliente novo) não conta.
CREATE OR REPLACE FUNCTION rx_lead_email_cota(p_tipo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_dia text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'); v_teto int; v_n int;
BEGIN
  IF p_tipo = 'aceite' THEN RETURN jsonb_build_object('mandar', true, 'resumo', false); END IF;
  v_teto := COALESCE(NULLIF(substr(regexp_replace(rx_central_cfg('leads_email_teto'), '\D', '', 'g'), 1, 6), '')::int, 30);
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('leads', 'email_dia', jsonb_build_object('dia', v_dia, 'n', 1))
  ON CONFLICT (workflow, chave) DO UPDATE
    SET valor = CASE WHEN estado_workflows.valor->>'dia' = v_dia
                     THEN jsonb_build_object('dia', v_dia, 'n', COALESCE((estado_workflows.valor->>'n')::int, 0) + 1)
                     ELSE jsonb_build_object('dia', v_dia, 'n', 1) END,
        atualizado_em = now()
  RETURNING (valor->>'n')::int INTO v_n;
  RETURN jsonb_build_object('mandar', v_n <= v_teto, 'resumo', v_n = v_teto + 1, 'teto', v_teto, 'n', v_n);
END $$;
COMMENT ON FUNCTION rx_lead_email_cota(text) IS 'O teto de e-mails de lead novo ao Jean por dia (leads_email_teto; sql/124, DEC-267): mandar até o teto, resumo no primeiro depois dele, nada no resto do dia. O aceite (cliente novo) não conta.';

-- ============================================================ 6) a limpeza diária
-- As marcas de 12 meses e as de lead que já saiu (os dados saem no prazo de cada fonte).
CREATE OR REPLACE FUNCTION rx_leads_marcas_limpar() RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  DELETE FROM leads_marcas m WHERE m.criado_em < now() - interval '12 months'
     OR NOT EXISTS (SELECT 1 FROM rx_leads_fontes() f WHERE left(f.fonte, 1) || '-' || f.ref = ANY (m.fontes));
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_leads_marcas_limpar() IS 'Apaga as marcas dos leads com mais de 12 meses e as que não têm mais nenhuma fonte (sql/124). Chamada todo dia pela rx_limpeza_prazos (03).';

CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int; v_cad int; v_cham int; v_parado int; v_marcas int;
BEGIN
  DELETE FROM pacientes_exclusoes x
   WHERE x.excluido_em < now() - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = x.cliente_id
                      AND (btrim(COALESCE(c.status, '')) <> 'Dados apagados' OR COALESCE(rx_data_segura(c.expurgo_em), v_hoje) > v_hoje - interval '5 years'));
  GET DIAGNOSTICS n = ROW_COUNT;
  -- Os pedidos de envio das conversas (#67, sql/059): 12 meses, como o registro da Central.
  DELETE FROM conversas_envios WHERE pedido_em < now() - interval '12 months';
  -- sql/062 (N-35): o mini teste do site (telefone e conversa do visitante) sai 90 dias depois, todo dia, como diz a
  -- Política; antes, só saía quando alguém criava um teste novo.
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  GET DIAGNOSTICS v_mini = ROW_COUNT;
  -- sql/065 (#190, DEC-168): os dados pessoais do cadastro, 5 anos depois do fim do contrato ou do teste.
  v_cad := rx_cadastro_cinco_anos();
  -- sql/121 (DEC-259): o cadastro parado há 12 meses.
  v_parado := rx_cadastro_parado_doze_meses();
  -- sql/067 (S3): os chamados de "Precisam de você" saem 30 dias depois, e na hora em que a clínica fica com os dados apagados.
  DELETE FROM atendimento_chamados h WHERE h.criado_em < now() - interval '30 days'
     OR EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = h.cliente_id AND btrim(COALESCE(c.status, '')) = 'Dados apagados');
  GET DIAGNOSTICS v_cham = ROW_COUNT;
  -- sql/124 (DEC-264): as marcas dos leads, depois do mini teste e do cadastro parado (o lead que saiu leva as marcas).
  v_marcas := rx_leads_marcas_limpar();
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'cadastro_parado_12_meses', v_parado, 'chamados', v_cham,
                            'leads_marcas', v_marcas);
END $$;
COMMENT ON FUNCTION rx_limpeza_prazos() IS 'Prazos do sistema que o workflow 03 apaga todo dia: exclusões do titular (5 anos), pedidos de envio das conversas (12 meses), mini teste (90 dias), cadastro 5 anos depois do fim, cadastro parado há 12 meses (sql/121), chamados de "Precisam de você" (30 dias) e as marcas dos leads (12 meses ou sem o lead, sql/124). sql/059, 062, 065, 067, 107, 121 e 124.';

-- O assistente da Central (o 06) passa a conhecer o lugar "Leads" (a lista dos lugares é gerada pelo scripts/ia_listas.mjs).
-- (cópia da versão valendo; sql/124: com Leads entre os lugares da Central)
CREATE OR REPLACE FUNCTION rx_central_ia_prompt()
 RETURNS text
 LANGUAGE sql
 STABLE
AS $$
  SELECT 'Você é o assistente da Central RXSync, a ferramenta interna em que o Jean (dono da RXSync) administra as clínicas clientes. '
    || 'Hoje é ' || to_char(rx_central_hoje(), 'DD/MM/YYYY') || ' (horário de Brasília).' || E'\n\n'
    || 'Regras fixas:' || E'\n'
    || '- Responda em português do Brasil, curto e direto, em tópicos quando ajudar.' || E'\n'
    || '- Use só o que as ferramentas devolverem e diga de que tela veio cada número. Se não souber, diga que não sabe.' || E'\n'
    || '- Para mudar qualquer coisa, use a ferramenta "propor". Nada muda sem o Jean tocar em Confirmar na tela; nunca diga que já mudou.' || E'\n'
    || '- Nunca peça, mostre nem tente descobrir CPF, CNPJ, senhas, chaves, tokens, dados de pacientes nem o texto das conversas do teste ao vivo do site. '
    || 'Os e-mails e números aparecem mascarados de propósito: não tente adivinhar o valor completo.' || E'\n'
    || '- Segurança (senha, sair, aparelhos, acessos), chaves da API e exportar ficam fora: diga ao Jean para usar a tela.' || E'\n'
    || '- Você não dá orientação clínica, diagnóstico nem prescrição.' || E'\n'
    || '- Formato: texto simples para ler no celular. Negrito só com um asterisco de cada lado (*assim*), nunca dois; listas com "• "; sem títulos com # e sem tabelas.' || E'\n'
    -- lugares-ia: começo (gerado pelo scripts/ia_listas.mjs --gravar; não edite à mão)
    || '- Lugares da Central: quando indicar onde fazer algo na Central, use só um destes caminhos, escritos assim: Agregados de pacientes; Ajustes da Central; API (Enterprise); Avisos; Clientes; Crescimento; Financeiro; Leads; Métricas; Saúde do sistema; Segurança; Segurança › Registro; Uso e limites. Nunca invente outro caminho; se não souber o lugar, diga para procurar pelo nome na busca da Central.' || E'\n'
    || '- Lugares do painel da clínica (o que a clínica vê em /painel/): quando disser onde a clínica muda algo, use só um destes caminhos (entre parênteses, o que fica em cada lugar): Agenda; Agenda › Ajustes da agenda; Agenda › Ajustes da agenda › Feriados (Bloquear feriados); Agenda › Ajustes da agenda › Horários de atendimento; Agenda › Ajustes da agenda › Integração e planilhas; Agenda › Ajustes da agenda › Integração e planilhas › Importações da agenda; Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema; Agenda › Ajustes da agenda › Integração e planilhas › Link de agendamento do seu sistema (Enviar link de agendamento, Link de agendamento); Agenda › Ajustes da agenda › Integração e planilhas › Reservio (Integração com o Reservio); Agenda › Ajustes da agenda › Médicos e tipos (Agenda por médico); Agenda › Ajustes da agenda › Perguntas antes de agendar (Perguntas antes de agendar); Agenda › Ajustes da agenda › Receber dos pacientes (Mandar o link de pagamento depois de marcar, Link de pagamento da clínica, Frase que vai junto, Valor da consulta, para o Asaas, Mandar também no lembrete); Agenda › Ajustes da agenda › Regras da agenda (Duração da consulta, Intervalo entre consultas, Antecedência mínima, Marcar com até quantos dias, Fuso horário, Agrupar pacientes); Agenda › Documentos; Agenda › Lista de espera; Agenda › Mais › Bloquear horário; Agenda › Nova consulta; Assistente; Assistente › Informações extras (Informações extras); Assistente › Jeito de conversar (Primeira mensagem, Tom de voz, Horário de funcionamento, Horário da equipe, Fora do horário da equipe, Política de privacidade da clínica); Assistente › Limites (Assuntos que ela evita, Palavras proibidas, Números que ela não responde, Regras de linguagem); Assistente › Mensagens automáticas (Lembretes de consulta, Retomar conversa parada, Pesquisa de satisfação, Quando perguntar, Link de avaliação no Google, Avisar retorno vencido, Prazo de retorno padrão, Convidar quem sumiu, Convidar depois de, Limite de avisos por dia); Assistente › O que ela faz (Leitura de fotos e PDFs, Agendamento pela assistente, Resumo do paciente, Fila de espera, Reconhecer quem volta, 1ª vez ou retorno no resumo); Assistente › Perguntas frequentes; Assistente › Sua clínica (Nome da clínica, Apresentação, Serviços e consultas, O que vocês não fazem, Profissionais, Endereço, Como chegar); Assistente › Urgência e equipe (O que é urgência, Resposta de urgência, Telefone de urgência, Quando chamar alguém da equipe, WhatsApp que recebe os avisos, Pausa quando a equipe responde); Assistente › Valores, convênios e regras (Preços, Formas de pagamento, Convênios, Regras de agendamento); Conta; Conta › Acessos recentes; Conta › Assistente de gestão (Assistente de gestão, Números autorizados, Pode fazer alterações, Resumo da agenda no WhatsApp, Dias do resumo); Conta › Baixar meus dados; Conta › Contato e responsável técnico (E-mail da conta, Telefone do responsável, Telefone da recepção, Responsável técnico, Registro no conselho, Quem atende no WhatsApp, Sistema de gestão que vocês usam); Conta › Dados do contrato; Conta › Equipe; Conta › O que mudou no painel; Conta › Plano e pagamento; Conta › WhatsApp da clínica; Hoje; Hoje › Ver resultados; Pacientes; Pacientes › Mais › Organizar: duplicados e importação; Pacientes › Mais › Organizar: duplicados e importação › Importações; Pacientes › Mais › Organizar: duplicados e importação › Importar pacientes; Pacientes › Mais › Organizar: duplicados e importação › Possíveis duplicados; Pacientes › Novo paciente. Nunca invente outro caminho; se o assunto não estiver nesta lista, diga para a clínica procurar pelo nome na lupa do painel.'
    -- lugares-ia: fim
    ;
$$;
