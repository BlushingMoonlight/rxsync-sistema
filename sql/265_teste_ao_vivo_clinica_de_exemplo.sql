SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/265 · O teste ao vivo da página inicial com uma clínica de exemplo só, e o nome de quem testa (DEC-475).
-- O que é:
--   1) mini_teste.nome: o nome que a pessoa deu na conversa, junto do WhatsApp e do aceite;
--   2) rx_mini_teste_criar com o nome (um parâmetro novo, com padrão: a chamada de 9, do 40 de antes da publicação,
--      continua valendo) e rx_mini_teste_reservar devolvendo o nome, para a assistente usar;
--   3) o lead do teste com o nome na Central (rx_leads_fontes, copiada do sql/229) e no aviso à Maria (rx_maria_evento,
--      copiada do sql/188), sem a clínica de exemplo, quem atende nela nem a especialidade que a pessoa pediu fazendo o
--      papel do paciente;
--   4) mini_teste.aceite_whatsapp_politica: a versão da Política que valia no aceite;
--   5) a rx_central_tela_funil_completo (Análise › Crescimento, copiada do sql/109) com o nome da especialidade e "Não disse",
--      nunca a chave;
--   6) a Política 2026-12-v42 (seções 3, 5, 6 e 9): a v41 continua aceita, para quem abriu a página de criar a conta antes.
-- Quem usa: o 40 (o teste), o 04 (Central › Leads e Análise), o 44 (o aviso à Maria) e o 20 (o criar a conta).
-- Quem recriar a rx_leads_fontes, a rx_maria_evento, a rx_central_tela_funil_completo ou a rx_politica_vigente depois parte
-- daqui.
-- Pode rodar de novo: sim. Apaga dado: não. Os testes já feitos ficam como estão, sem nome.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) o nome
ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS nome text NOT NULL DEFAULT '';  -- o nome de quem testa (DEC-475)
COMMENT ON COLUMN mini_teste.nome IS 'O nome que a pessoa deu na conversa do teste, até 60 letras; vazio nos testes de antes (sql/265, DEC-475).';
ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS aceite_whatsapp_politica text NOT NULL DEFAULT '';  -- a versão da Política no aceite (DEC-475)
COMMENT ON COLUMN mini_teste.aceite_whatsapp_politica IS 'A versão da Política que a página mostrou quando a pessoa marcou a caixa do WhatsApp (só uma das aceitas na rx_politica_vigente); vazia sem a caixa e nos testes de antes (sql/265, DEC-475).';
COMMENT ON COLUMN mini_teste.clinica IS 'O nome da clínica do visitante, nos testes de antes; vazio desde o sql/265: a clínica do teste é a de exemplo, no config (DEC-475).';
COMMENT ON COLUMN mini_teste.especialidade IS 'A especialidade que a pessoa pediu no teste (a chave, como pediatria); nao_disse enquanto não disser (sql/265). Antes, a da clínica do visitante.';

-- ============================================================ 2) as funções do 40
DROP FUNCTION IF EXISTS rx_mini_teste_criar(text, text, text, jsonb, jsonb, jsonb, text, text, jsonb);
-- (cópia do sql/121, com o nome)
CREATE OR REPLACE FUNCTION rx_mini_teste_criar(p_telefone text, p_clinica text, p_especialidade text, p_profissionais jsonb, p_config jsonb, p_agenda jsonb, p_origem text, p_ip text, p_aceite jsonb DEFAULT '{}'::jsonb, p_nome text DEFAULT '')
 RETURNS TABLE(id text, por_telefone integer, por_ip integer, total integer, avisar_teto boolean)
 LANGUAGE plpgsql
AS $$
DECLARE v_tel int; v_ip int; v_total int; v_id uuid; v_teto boolean := false; v_hash text := md5(COALESCE(p_ip, '') || ':rxsync');
  v_aceite boolean := COALESCE(p_aceite->>'aceite', '') = 'SIM';
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_mini_teste_criar'));
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  SELECT count(*) FILTER (WHERE m.telefone = p_telefone), count(*) FILTER (WHERE m.ip_hash = v_hash AND COALESCE(p_ip, '') <> ''), count(*)
    INTO v_tel, v_ip, v_total FROM mini_teste m WHERE m.criado_em > now() - interval '24 hours';
  IF v_tel < 3 AND v_ip < 8 AND v_total < 300 THEN
    INSERT INTO mini_teste (telefone, clinica, especialidade, profissionais, config, agenda, origem, ip_hash,
                            aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto, nome, aceite_whatsapp_politica)   -- sql/265: o nome e a versão da Política
    VALUES (p_telefone, p_clinica, p_especialidade, p_profissionais, p_config, p_agenda, p_origem, v_hash,
            v_aceite, CASE WHEN v_aceite THEN now() END, CASE WHEN v_aceite THEN left(COALESCE(p_aceite->>'texto', ''), 300) ELSE '' END,
            left(btrim(COALESCE(p_nome, '')), 60),
            CASE WHEN v_aceite AND rx_politica_vigente()->'aceitas' ? (p_aceite->>'politica') THEN p_aceite->>'politica' ELSE '' END)
    RETURNING mini_teste.id INTO v_id;
  ELSIF v_total >= 300 THEN
    -- Teto de 300 testes em 24 horas: o primeiro pedido recusado do dia (horário de Brasília) manda o aviso interno (sql/024).
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('mini_teste_teto', (now() AT TIME ZONE 'America/Sao_Paulo')::date)
    ON CONFLICT DO NOTHING RETURNING true INTO v_teto;
  END IF;
  RETURN QUERY SELECT v_id::text, v_tel, v_ip, v_total, COALESCE(v_teto, false);
END $$;
COMMENT ON FUNCTION rx_mini_teste_criar(text, text, text, jsonb, jsonb, jsonb, text, text, jsonb, text) IS 'Workflow 40: cria o teste ao vivo com os limites (3 por WhatsApp, 8 por IP, 300 por dia), a caixa do WhatsApp (p_aceite: {aceite: SIM, texto, politica}) e o nome de quem testa; sql/059, sql/110, sql/121 (DEC-259), sql/265 (DEC-475).';

-- (cópia do sql/059, com o nome)
CREATE OR REPLACE FUNCTION rx_mini_teste_reservar(p_id uuid) RETURNS TABLE (sessao json, n_antes int, viva boolean, sem_chamadas boolean)
LANGUAGE sql AS $$
  WITH reserva AS (
    UPDATE mini_teste SET n_msgs = n_msgs + 1, chamadas_ia = chamadas_ia + 1, atualizado_em = now()
     WHERE mini_teste.id = p_id AND n_msgs < 5 AND chamadas_ia < 8 AND criado_em > now() - interval '6 hours'
       AND (n_msgs = 0 OR atualizado_em < now() - interval '2 seconds')
    RETURNING mini_teste.id::text, n_msgs, clinica, especialidade, profissionais, config, agenda, historico, agendamento, telefone, nome)
  SELECT (SELECT row_to_json(reserva) FROM reserva),
         (SELECT m.n_msgs FROM mini_teste m WHERE m.id = p_id),
         (SELECT m.criado_em > now() - interval '6 hours' FROM mini_teste m WHERE m.id = p_id),
         (SELECT m.chamadas_ia >= 8 FROM mini_teste m WHERE m.id = p_id);
$$;

-- ============================================================ 3) o lead com o nome
-- (cópia do sql/229; os trechos marcados "sql/265")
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
    -- sql/265 (DEC-475): o nome de quem testa; a especialidade é a que a pessoa pediu no teste ("nao_disse" não aparece).
    SELECT 'teste', m.id::text, m.criado_em, NULLIF(btrim(m.nome), ''), NULLIF(btrim(m.clinica), ''), NULLIF(btrim(m.telefone), ''), NULL, rx_lead_origem(m.origem),
           COALESCE(m.aceite_whatsapp, false),
           jsonb_build_object('especialidade', COALESCE(m.config->>'rotulo', NULLIF(m.especialidade, 'nao_disse')), 'mensagens', m.n_msgs,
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
COMMENT ON FUNCTION rx_leads_fontes() IS 'Cada pedido de demonstração, teste ao vivo, cadastro parado antes do aceite e pedido do chat da Maria (com a base legal no detalhe, sql/143), com o lead (md5 da pessoa) a que pertence (sql/124, sql/125 e sql/143); a origem em palavras, com a fonte e o meio do cadastro e do chat, desde o sql/229 (DEC-417); o nome de quem fez o teste desde o sql/265 (DEC-475).';

-- (cópia do sql/188; o trecho marcado "sql/265")
CREATE OR REPLACE FUNCTION rx_maria_evento(p_tipo text, p_ref text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_ligados text[]; v_corpo jsonb; v_id uuid := gen_random_uuid(); c record; m record; d record; h record; v_agora text;
  v_texto_versao constant text := '2026-12-v1';
  -- DEC-291: a versão da frase "Vamos continuar pelo WhatsApp." do chat (o pedido do titular, sem caixa).
  v_texto_chat constant text := 'pedido-chat-2026-12-v1';
BEGIN
  SELECT string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',') INTO v_ligados FROM central_config WHERE chave = 'maria_eventos';
  -- DEC-261: o lead novo (o cadastro começado, o pedido de demonstração e o teste ao vivo) vai à Maria sempre que a URL e
  -- a chave dela estiverem na config_segredos, sem depender da maria_eventos; os outros tipos seguem a lista.
  IF p_tipo IN ('ficha.iniciada', 'formulario.enviado', 'mini_teste.concluido') THEN
    -- A mesma regra da rx_maria_saida_lote (sql/122): a URL em https e a chave com pelo menos 32 letras.
    IF NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_url' AND btrim(COALESCE(valor, '')) ~ '^https://')
       OR NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_eventos_chave' AND length(COALESCE(valor, '')) >= 32) THEN
      IF v_ligados IS NULL OR NOT (p_tipo = ANY (v_ligados)) THEN RETURN NULL; END IF;
    END IF;
  ELSIF v_ligados IS NULL OR NOT (p_tipo = ANY (v_ligados)) THEN
    RETURN NULL;
  END IF;
  v_agora := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00';
  IF p_tipo IN ('ficha.iniciada', 'ficha.concluida') THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = p_ref;
    IF NOT FOUND OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(c.representante_nome, '')), ''), 'telefone', NULLIF(rx_maria_telefone(c.telefone), ''),
                                   'email', NULLIF(lower(btrim(COALESCE(c.email, ''))), '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(NULLIF(c._nome_fantasia, ''), NULLIF(c.razao_social, ''), '')), '')),
      'origem', jsonb_build_object('canal', 'ficha', 'pagina', '/contratar.html', 'referrer', NULLIF(regexp_replace(btrim(COALESCE(c._origem, '')), '[?#].*$', ''), ''),
                                   'utm_source', NULLIF(c.utm_source, ''), 'utm_medium', NULLIF(c.utm_medium, ''), 'utm_campaign', NULLIF(c.utm_campaign, '')),
      'consentimento', jsonb_build_object('whatsapp', COALESCE(c.aceite_whatsapp, '') = 'SIM', 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN COALESCE(c.aceite_whatsapp, '') = 'SIM' AND COALESCE(c.aceite_whatsapp_em, '') <> ''
                                                             THEN replace(c.aceite_whatsapp_em, ' ', 'T') || '-03:00' END),
      'dados', CASE WHEN p_tipo = 'ficha.iniciada' THEN jsonb_build_object('plano', c.plano, 'ciclo', NULLIF(c._ciclo, ''))
                    ELSE jsonb_build_object('plano', c.plano, 'status', c.status) END);
  ELSIF p_tipo = 'mini_teste.concluido' THEN
    SELECT * INTO m FROM mini_teste WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(m.nome), ''), 'telefone', NULLIF(rx_maria_telefone(m.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(m.clinica), '')),
      'origem', jsonb_build_object('canal', 'mini_teste', 'pagina', NULLIF(left(COALESCE(m.origem, ''), 300), ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', m.aceite_whatsapp, 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN m.aceite_whatsapp THEN to_char(m.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      -- sql/265 (DEC-475): na clínica de exemplo, a especialidade é a que a pessoa pediu fazendo o papel do paciente, e quem
      -- atende é inventado: não vão, para a Maria não tomar um nem outro como sendo da clínica dela. O teste de antes, sim.
      'dados', CASE WHEN m.config ? 'areas' THEN jsonb_build_object('especialidade', NULL, 'profissionais', '[]'::jsonb)
                    ELSE jsonb_build_object('especialidade', m.especialidade, 'profissionais', m.profissionais) END);
  ELSIF p_tipo = 'formulario.enviado' THEN
    SELECT * INTO d FROM pedidos_demonstracao WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(d.nome), ''), 'telefone', NULLIF(rx_maria_telefone(d.telefone), ''), 'email', NULLIF(d.email, '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(d.clinica), '')),
      'origem', jsonb_build_object('canal', 'demonstracao', 'pagina', NULLIF(d.origem, ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', d.aceite_whatsapp, 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN d.aceite_whatsapp THEN to_char(d.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      'dados', jsonb_build_object('formulario', 'demonstracao', 'assunto', NULLIF(d.plano_interesse, ''), 'cidade', NULL, 'uf', NULL,
                                  'mensagem', CASE WHEN COALESCE(d.sistema_atual, '') <> '' THEN 'Sistema de agenda ou de gestão: ' || d.sistema_atual END));
  ELSIF p_tipo = 'chat.iniciado' THEN
    -- sql/125 (DEC-266): o pedido do chat; segue a lista maria_eventos.
    SELECT * INTO h FROM chat_pedidos WHERE codigo = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    IF h.base_legal = 'pedido_do_titular' THEN
      -- sql/143 (DEC-291): sem a caixa. A pessoa pediu a resposta (LGPD art. 7º, V): pode responder pelo WhatsApp
      -- (whatsapp: true), só para responder ao pedido; o texto_versao é o da frase e marcado_em, a hora do pedido.
      v_corpo := jsonb_build_object('consentimento', jsonb_build_object('whatsapp', true, 'base_legal', 'pedido_do_titular',
        'texto_versao', v_texto_chat,
        'marcado_em', to_char(h.criado_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00'));
    ELSIF h.aceite_whatsapp THEN
      -- Os pedidos de antes do sql/143, com a caixa: como eram.
      v_corpo := jsonb_build_object('consentimento', jsonb_build_object('whatsapp', true, 'texto_versao', v_texto_versao,
        'marcado_em', to_char(h.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00'));
    ELSE
      RETURN NULL;
    END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(h.nome, '')), ''), 'telefone', NULLIF(rx_maria_telefone(h.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULL),
      -- sql/188 (DEC-344): o pedido que veio do "Fale com o suporte" sai com o canal "suporte": a Maria atende como suporte.
      'origem', jsonb_build_object('canal', COALESCE(h.origem, 'chat'), 'pagina', h.pagina, 'referrer', 'direto',
                                   'utm_source', h.utm_source, 'utm_medium', h.utm_medium, 'utm_campaign', h.utm_campaign),
      'dados', jsonb_build_object('duvida', h.duvida)) || v_corpo;
  ELSE
    RETURN NULL;
  END IF;
  v_corpo := jsonb_build_object('versao', 1, 'evento_id', v_id, 'tipo', p_tipo, 'ocorrido_em', v_agora, 'ref_externa', p_ref) || v_corpo;
  INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (v_id, p_tipo, p_ref, v_corpo)
  ON CONFLICT (tipo, ref_externa, ocorrencia) DO NOTHING;  -- sql/135: o índice único inclui a ocorrência ('' nos tipos de lead)
  RETURN CASE WHEN FOUND THEN v_id END;
EXCEPTION WHEN OTHERS THEN
  -- O aviso à Maria nunca derruba o cadastro, o teste nem o pedido: falhou, fica só o aviso no registro do Postgres.
  RAISE WARNING 'rx_maria_evento(%): %', p_tipo, SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_evento(text, text) IS 'Grava na maria_saida o evento do tipo para o código: o lead novo (ficha.iniciada, formulario.enviado, mini_teste.concluido) sempre que a URL e a chave da Maria existirem (DEC-261); os outros tipos, se estiverem ligados na maria_eventos; o chat.iniciado com a base legal do pedido do titular (sql/143, DEC-291) e o canal "suporte" quando veio do ?suporte=1 (sql/188, DEC-344); um por tipo e código; nunca dá erro (sql/122, sql/123, sql/125, sql/135, sql/143 e sql/188); o teste ao vivo com o nome da pessoa e sem a clínica de exemplo (sql/265, DEC-475).';

-- ============================================================ 4) Análise › Crescimento: o nome da especialidade
-- (cópia do sql/109; o trecho marcado "sql/265")
CREATE OR REPLACE FUNCTION rx_central_tela_funil_completo()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  WITH c AS (SELECT c.*, rx_central_nome(c) AS nome FROM cadastro c WHERE COALESCE(btrim(c.interna), '') <> 'SIM')
  SELECT jsonb_build_object(
    'funil_90d', rx_central_funil_dias(90),
    'mini_teste_por_origem_90d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'testes', n, 'com_consulta', a) ORDER BY n DESC), '[]') FROM (
       SELECT COALESCE(NULLIF(left(regexp_replace(COALESCE(origem, ''), '^https?://', ''), 60), ''), '(sem origem)') AS o,
              count(*) AS n, count(*) FILTER (WHERE agendamento IS NOT NULL) AS a
         FROM mini_teste WHERE criado_em > now() - interval '90 days' GROUP BY 1 ORDER BY 2 DESC LIMIT 20) t),
    'mini_teste_por_especialidade_90d', (SELECT COALESCE(jsonb_object_agg(e, n), '{}') FROM (   -- sql/265: o nome da especialidade, nunca a chave
       SELECT COALESCE(NULLIF(config->>'rotulo', ''), CASE WHEN especialidade IN ('', 'nao_disse') THEN 'Não disse' ELSE especialidade END) AS e,
              count(*) AS n FROM mini_teste WHERE criado_em > now() - interval '90 days' GROUP BY 1) t),
    'cadastros_por_origem', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'cadastros', n) ORDER BY n DESC), '[]') FROM (
       SELECT COALESCE(NULLIF(left(btrim(COALESCE(_origem, '')), 60), ''), '(sem origem)') AS o, count(*) AS n FROM c GROUP BY 1) t),   -- sql/109 (DEC-224): a origem como veio, sem agrupar
    'testes_que_viraram_contrato', (SELECT count(*) FROM c WHERE lower(btrim(modalidade)) = 'contratado' AND btrim(trial_fim) <> ''),
    'testes_encerrados_sem_contrato', (SELECT count(*) FROM c WHERE lower(btrim(modalidade)) = 'teste' AND btrim(status) IN ('Teste encerrado', 'Dados apagados')),
    'dias_ate_go_live_media', (SELECT round(avg(rx_central_dia(data_golive) - rx_central_dia(data_aceite)), 1) FROM c
                                WHERE rx_central_dia(data_golive) IS NOT NULL AND rx_central_dia(data_aceite) IS NOT NULL),
    'cadastros_parados', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'status', btrim(status),
                            'aceite', rx_central_dia(data_aceite), 'dias', rx_central_hoje() - rx_central_dia(data_aceite)) ORDER BY rx_central_dia(data_aceite)), '[]')
                            FROM c WHERE btrim(data_golive) = '' AND btrim(status) IN ('Pago', 'Aguardando dados', 'Em implantação', 'Aceite registrado')
                              AND rx_central_dia(data_aceite) < rx_central_hoje() - 14),
    'onboarding_vencido', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'venceu', rx_central_dia(onboarding_expira))), '[]')
                             FROM c WHERE btrim(status) = 'Aguardando dados' AND rx_central_dia(onboarding_expira) < rx_central_hoje()));
$$;

-- ============================================================ 5) a Política v42
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v42', 'aceitas', '["2026-12-v41", "2026-12-v42"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303; v34 no sql/168, DEC-321, a Anthropic na IA das clínicas; v35 no sql/172, DEC-325, o domínio de onde a pessoa veio; v36 no sql/173, DEC-326, o assistente de gestão no painel em todos os planos; v37 no sql/183, DEC-341, o andamento do contato da Maria com o lead, 90 dias; v38 no sql/187, DEC-288, o Chatwoot fora do site; v39 no sql/210, DEC-394, o Google Ads fora do site; v40 no sql/219, DEC-403, o nome do plano "Gestão"; v41 no sql/230, DEC-418, a pergunta de como a pessoa conheceu a RXSync; v42 no sql/265, DEC-475, o teste ao vivo com a clínica de exemplo): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';

SELECT rx_leitura_liberar();
