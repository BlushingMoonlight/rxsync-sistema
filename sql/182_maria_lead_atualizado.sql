SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/182 · O que a Maria fez com cada lead chega à Central (DEC-341).
-- O que é:
--   1) a tabela maria_lead_eventos: cada lead.atualizado que a Maria manda (conversa_abriu, respondeu, pediu_link,
--      virou_teste, sem_interesse), só a situação, a hora e o código do lead; nada da conversa;
--   2) a chave maria_lead_atualizado da central_config (vazio = desligado, SIM = liga; só por SQL num PR);
--   3) rx_maria_lead_atualizado(chave, corpo): confere a chave da Maria (a mesma x-ml-chave do pessoa.saiu, pelo SHA-256
--      maria_saida_chave_sha256), os campos exatos, o limite, o repetido e o lead, e grava; devolve o código HTTP e o
--      corpo (202, 200 repetido, 400, 401, 403, 404 lead desconhecido, 409, 429, 503 desligado);
--   4) rx_lead_maria_eventos(refs): o que a Maria fez com um lead (os lead.atualizado e o pessoa.saiu recebidos dele);
--   5) o estado do lead (DEC-264, Q-LD-3): a primeira mensagem da Maria (ou a resposta da pessoa, o pedido do link, a
--      conta de teste) leva o lead de "Sem resposta" a "Em conversa"; "sem interesse" encerra como "Não quis"; tudo por
--      uma marca da Maria na leads_marcas (por = 'maria'), que segue as regras das marcas do Jean;
--   6) a rx_lead_item ganha "maria" (a situação mais nova e a hora) e a rx_central_leads (cópia da do sql/124) põe os
--      eventos da Maria na linha do tempo do lead (sem repetir a marca da Maria como "Você marcou").
-- O "saiu" não é um lead.atualizado: continua sendo o pessoa.saiu (sql/134, workflow 46), que além de mostrar na Central
-- para de mandar à Maria; a Central lê os dois.
-- O evento é o lead.atualizado da DEC-264 (Q-LD-2), com o estado em "dados.estado".
-- Quem usa: o workflow 48 (Site - Lead atualizado pela Maria) chama a rx_maria_lead_atualizado; o 04 (Central) chama a
-- rx_central_leads.
-- Pode rodar de novo: sim (IF NOT EXISTS, ON CONFLICT DO NOTHING e CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) a tabela
CREATE TABLE IF NOT EXISTS maria_lead_eventos (
  evento_id   uuid        PRIMARY KEY,
  conteudo    text        NOT NULL,
  ref_externa text        NOT NULL,
  situacao    text        NOT NULL CHECK (situacao IN ('conversa_abriu', 'respondeu', 'pediu_link', 'virou_teste', 'sem_interesse')),
  ocorrido_em timestamptz NOT NULL,
  recebido_em timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE maria_lead_eventos IS 'O que a Maria fez com cada lead (o lead.atualizado, sql/182, DEC-341): a situação e a hora, sem nada da conversa. Saem em 90 dias.';
COMMENT ON COLUMN maria_lead_eventos.evento_id IS 'O evento_id que a Maria mandou (o mesmo em todo reenvio).';
COMMENT ON COLUMN maria_lead_eventos.conteudo IS 'O SHA-256 do corpo recebido, para conferir se o reenvio é o mesmo; o corpo não é guardado.';
COMMENT ON COLUMN maria_lead_eventos.ref_externa IS 'O código do lead que a RXSync mandou à Maria (CLI-NNN, o número do mini teste ou do pedido de demonstração, ou CHAT-NNN).';
COMMENT ON COLUMN maria_lead_eventos.situacao IS 'conversa_abriu (a Maria escreveu primeiro), respondeu (a pessoa respondeu), pediu_link (pediu o link para contratar), virou_teste (criou a conta de teste) ou sem_interesse (disse que não quer).';
COMMENT ON COLUMN maria_lead_eventos.ocorrido_em IS 'Quando aconteceu, na hora da Maria.';
COMMENT ON COLUMN maria_lead_eventos.recebido_em IS 'Quando a RXSync recebeu; a linha sai em 90 dias.';
CREATE INDEX IF NOT EXISTS maria_lead_eventos_ref_ix ON maria_lead_eventos (ref_externa, ocorrido_em);
CREATE INDEX IF NOT EXISTS maria_lead_eventos_recebido_ix ON maria_lead_eventos (recebido_em);

-- ============================================================ 2) a chave de ligar
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('maria_lead_atualizado', '', 'A entrada do lead.atualizado da Maria (workflow 48): vazio = desligada (tudo recebe 503); SIM = liga, depois de a Maria ter o envio pronto (o contrato no PR da DEC-341). Muda por SQL num PR (sql/182, DEC-341)', 2, true)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 3) a entrada
CREATE OR REPLACE FUNCTION rx_maria_lead_atualizado(p_chave text, p_corpo jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_sha text; v_conteudo text; v_antes text; v_ref text; v_sit text; k text; l record;
  v_campos constant text[] := ARRAY['dados', 'evento_id', 'ocorrido_em', 'ref_externa', 'tipo', 'versao'];
  r_campo constant jsonb := '{"erro": "campo"}';
BEGIN
  -- Desligado: a chave de ligar vazia ou sem o SHA-256 da chave da Maria (a Maria tenta de novo depois).
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_saida_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$'
     OR COALESCE((SELECT upper(btrim(valor)) FROM central_config WHERE chave = 'maria_lead_atualizado'), '') <> 'SIM' THEN
    RETURN jsonb_build_object('codigo', 503, 'corpo', '{"erro": "desligado"}'::jsonb);
  END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN
    RETURN jsonb_build_object('codigo', 401, 'corpo', '{"erro": "chave"}'::jsonb);
  END IF;
  IF (SELECT count(*) FROM maria_lead_eventos WHERE recebido_em > now() - interval '1 minute') >= 120 THEN
    RETURN jsonb_build_object('codigo', 429, 'corpo', '{"erro": "limite", "tente_depois_min": 1}'::jsonb);
  END IF;
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 4096 THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "corpo"}');
  END IF;
  FOR k IN SELECT jsonb_object_keys(p_corpo) LOOP
    IF NOT k = ANY (v_campos) THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', k)); END IF;
  END LOOP;
  FOREACH k IN ARRAY v_campos LOOP
    IF NOT p_corpo ? k THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', k)); END IF;
  END LOOP;
  IF jsonb_typeof(p_corpo->'tipo') <> 'string' THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "tipo"}'); END IF;
  IF p_corpo->>'tipo' <> 'lead.atualizado' THEN RETURN jsonb_build_object('codigo', 403, 'corpo', '{"erro": "tipo_nao_permitido"}'::jsonb); END IF;
  IF p_corpo->'versao' <> '1'::jsonb THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "versao"}'); END IF;
  IF jsonb_typeof(p_corpo->'evento_id') <> 'string' OR p_corpo->>'evento_id' !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "evento_id"}');
  END IF;
  IF jsonb_typeof(p_corpo->'ocorrido_em') <> 'string' OR p_corpo->>'ocorrido_em' !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
  END IF;
  BEGIN
    IF (p_corpo->>'ocorrido_em')::timestamptz > now() + interval '10 minutes' THEN
      RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
  END;
  v_ref := btrim(p_corpo->>'ref_externa');
  IF jsonb_typeof(p_corpo->'ref_externa') <> 'string' OR v_ref = '' OR length(v_ref) > 100 THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ref_externa"}');
  END IF;
  v_sit := p_corpo#>>'{dados,estado}';
  IF jsonb_typeof(p_corpo->'dados') <> 'object' OR (SELECT count(*) FROM jsonb_object_keys(p_corpo->'dados')) <> 1
     OR jsonb_typeof(p_corpo->'dados'->'estado') IS DISTINCT FROM 'string'
     OR v_sit NOT IN ('conversa_abriu', 'respondeu', 'pediu_link', 'virou_teste', 'sem_interesse') THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "dados"}');
  END IF;

  -- O repetido: o mesmo conteúdo é ignorado (200); outro conteúdo com o mesmo evento_id é recusado (409).
  v_conteudo := encode(sha256(convert_to(p_corpo::text, 'UTF8')), 'hex');
  PERFORM pg_advisory_xact_lock(hashtext('maria_lead:' || (p_corpo->>'evento_id')));
  SELECT conteudo INTO v_antes FROM maria_lead_eventos WHERE evento_id = (p_corpo->>'evento_id')::uuid;
  IF FOUND THEN
    IF v_antes = v_conteudo THEN
      RETURN jsonb_build_object('codigo', 200, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', true));
    END IF;
    RETURN jsonb_build_object('codigo', 409, 'corpo', '{"erro": "evento_id_repetido"}'::jsonb);
  END IF;

  -- O lead: só um código que a RXSync mandou à Maria e que ainda existe (o mesmo achador do pessoa.saiu).
  -- (revisão: e só um código que a RXSync de fato mandou à Maria, pela maria_saida; o código de outra clínica, de um
  -- pedido ou de um chat que nunca foi à Maria é desconhecido para ela.)
  IF rx_maria_ref_telefone(v_ref) IS NULL OR NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.ref_externa = v_ref) THEN
    RETURN jsonb_build_object('codigo', 404, 'corpo', '{"erro": "lead_desconhecido"}'::jsonb);
  END IF;
  INSERT INTO maria_lead_eventos (evento_id, conteudo, ref_externa, situacao, ocorrido_em)
  VALUES ((p_corpo->>'evento_id')::uuid, v_conteudo, v_ref, v_sit, (p_corpo->>'ocorrido_em')::timestamptz);
  -- O estado do lead (DEC-264, Q-LD-3): a Maria escreveu ou a pessoa respondeu, o lead sai de "Sem resposta" e vai a
  -- "Em conversa"; "sem interesse" encerra como "Não quis". A marca é da Maria (por = 'maria') e segue as regras das
  -- marcas do Jean (vale até a pessoa fazer algo novo pelo site); o que o Jean encerrou e o cliente não mudam.
  SELECT x.lead, x.estado, x.refs INTO l FROM rx_leads() x WHERE EXISTS (SELECT 1 FROM unnest(x.refs) r WHERE substr(r, 3) = v_ref) LIMIT 1;
  -- (revisão) Fora de ordem: o evento mais velho que um já recebido do mesmo lead só entra na linha do tempo; não muda
  -- o estado (um "sem interesse" antigo não encerra um lead que respondeu depois).
  IF FOUND AND NOT EXISTS (SELECT 1 FROM maria_lead_eventos e WHERE e.ref_externa = v_ref AND e.evento_id <> (p_corpo->>'evento_id')::uuid
                              AND e.ocorrido_em > (p_corpo->>'ocorrido_em')::timestamptz) THEN
    IF v_sit = 'sem_interesse' AND l.estado <> 'encerrado' THEN
      INSERT INTO leads_marcas (lead, estado, motivo, por, fontes) VALUES (l.lead, 'encerrado', 'nao_quis', 'maria', l.refs);
    ELSIF v_sit <> 'sem_interesse' AND l.estado = 'sem_resposta' THEN
      INSERT INTO leads_marcas (lead, estado, motivo, por, fontes) VALUES (l.lead, 'conversa', NULL, 'maria', l.refs);
    END IF;
  END IF;
  DELETE FROM maria_lead_eventos WHERE recebido_em < now() - interval '90 days';
  RETURN jsonb_build_object('codigo', 202, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', false));
END $$;
COMMENT ON FUNCTION rx_maria_lead_atualizado(text, jsonb) IS 'A entrada do lead.atualizado da Maria (sql/182, DEC-341): confere a chave, os campos, o limite, o repetido e o lead, e grava a situação e a hora. Devolve o código HTTP e o corpo. O workflow 48 chama.';

-- ============================================================ 4) o que a Maria fez com um lead
-- As refs do lead são as da rx_leads (p-, t-, c- ou h- e o código; sql/126): o código é o que a RXSync mandou à Maria.
CREATE OR REPLACE FUNCTION rx_lead_maria_eventos(p_refs text[]) RETURNS TABLE (quando timestamptz, situacao text) LANGUAGE sql STABLE AS $$
  WITH r AS (SELECT DISTINCT substr(x, 3) AS ref FROM unnest(COALESCE(p_refs, '{}'::text[])) x WHERE length(x) > 2)
  SELECT e.ocorrido_em, e.situacao FROM maria_lead_eventos e JOIN r ON r.ref = e.ref_externa
  UNION ALL
  SELECT s.recebido_em, 'saiu' FROM maria_saiu_recebidos s JOIN r ON r.ref = s.ref_externa WHERE s.achou
$$;
COMMENT ON FUNCTION rx_lead_maria_eventos(text[]) IS 'O que a Maria fez com um lead (sql/182, DEC-341): os lead.atualizado recebidos e o pessoa.saiu (situação saiu), com a hora.';

-- ============================================================ 5) a Central
-- (cópia da versão valendo, do sql/124, com o "maria": a situação mais nova)
CREATE OR REPLACE FUNCTION rx_lead_item(l jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', l->>'lead', 'nome', l->'nome', 'clinica', l->'clinica', 'telefone', l->'telefone', 'email', l->'email',
    'origem', l->'origem', 'fontes', l->'fontes', 'ultimo', l->'ultimo', 'primeiro', l->'primeiro',
    'horas', floor(extract(epoch FROM now() - (l->>'ultimo')::timestamptz) / 3600)::int,
    'aceite_whatsapp', l->'aceite_whatsapp', 'estado', l->'estado', 'motivo', l->'motivo', 'marca_id', l->'marca_id', 'marca_em', l->'marca_em',
    'cliente_id', l->'cliente_id',
    -- sql/182 (DEC-341): a situação mais nova na Maria (nula quando a Maria não mandou nada).
    'maria', (SELECT jsonb_build_object('situacao', e.situacao, 'quando', e.quando)
                FROM rx_lead_maria_eventos(ARRAY(SELECT jsonb_array_elements_text(COALESCE(l->'refs', '[]'::jsonb)))) e
               ORDER BY e.quando DESC LIMIT 1))
$$;
COMMENT ON FUNCTION rx_lead_item(jsonb) IS 'Um lead (uma linha da rx_leads em jsonb) no formato da Central, com a situação mais nova na Maria (sql/124; o "maria" desde o sql/182).';

-- (cópia da versão valendo, do sql/124, com os eventos da Maria na linha do tempo)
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
COMMENT ON FUNCTION rx_central_leads(text, text, jsonb, text, text) IS 'A seção Leads da Central (sql/124, DEC-264): leads (a lista de uma visão e as contagens), lead (um lead, com as fontes e a linha do tempo, com o que a Maria fez desde o sql/182), lead_marcar ("Já respondi", sem confirmação), lead_encerrar (com o motivo) e o desfazer das duas. O workflow 04 manda para cá.';

-- ============================================================ 6) a limpeza de todo dia (workflow 03)
-- Copiada do sql/167. Mudança (marcada "sql/182"): os eventos da Maria com mais de 90 dias saem todo dia.
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int; v_cad int; v_cham int; v_parado int; v_marcas int; v_chat int; v_chat_txt int;
        v_integ jsonb;   -- sql/167
        v_maria int;     -- sql/182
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
  -- sql/125 (DEC-266, Q-CM-4): o pedido do chat da Maria. A dúvida e o nome saem quando a Maria recebe (a
  -- rx_maria_saida_resultado já limpa na hora; aqui é a segunda chance) ou, na reserva, 30 dias depois; a linha inteira
  -- (o telefone com a prova da caixa) sai em 6 meses.
  UPDATE chat_pedidos SET duvida = NULL, nome = NULL
   WHERE (duvida IS NOT NULL OR nome IS NOT NULL) AND (entregue_em IS NOT NULL OR criado_em < now() - interval '30 days');
  GET DIAGNOSTICS v_chat_txt = ROW_COUNT;
  DELETE FROM chat_pedidos WHERE criado_em < now() - interval '6 months';
  GET DIAGNOSTICS v_chat = ROW_COUNT;
  -- sql/124 (DEC-264): as marcas dos leads, depois do mini teste e do cadastro parado (o lead que saiu leva as marcas).
  v_marcas := rx_leads_marcas_limpar();
  -- sql/138 (DEC-285): o pedido do código de criar a conta sai 90 dias depois de criado (a rx_conta_pedir também limpa,
  -- mas só quando chega um pedido novo).
  PERFORM rx_conta_limpar();
  -- sql/167 (DEC-320): o que a integração de agenda guarda, de todas as clínicas (antes, só o 12 limpava, e só nas
  -- clínicas com a integração ativa).
  v_integ := rx_integracao_limpar();
  -- sql/182 (DEC-341): o que a Maria fez com cada lead fica 90 dias, todo dia, mesmo sem evento novo.
  DELETE FROM maria_lead_eventos WHERE recebido_em < now() - interval '90 days';
  GET DIAGNOSTICS v_maria = ROW_COUNT;
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'cadastro_parado_12_meses', v_parado, 'chamados', v_cham,
                            'leads_marcas', v_marcas, 'chat_textos', v_chat_txt, 'chat_pedidos', v_chat, 'integracao_agenda', v_integ, 'maria_lead_eventos', v_maria);
END $$;
COMMENT ON FUNCTION rx_limpeza_prazos() IS 'Prazos do sistema que o workflow 03 apaga todo dia: exclusões do titular (5 anos), pedidos de envio das conversas (12 meses), mini teste (90 dias), cadastro 5 anos depois do fim, cadastro parado há 12 meses (sql/121), chamados de "Precisam de você" (30 dias) as marcas dos leads (12 meses ou sem o lead, sql/124) e o pedido do chat da Maria (a dúvida e o nome quando entregues ou em 30 dias, a linha em 6 meses, sql/125), o pedido do código de criar a conta (90 dias, sql/138) e o que a integração de agenda guarda (rx_integracao_limpar, sql/167). e o que a Maria fez com cada lead (90 dias, sql/182). sql/059, 062, 065, 067, 107, 121, 124, 125, 138, 167 e 182.';
