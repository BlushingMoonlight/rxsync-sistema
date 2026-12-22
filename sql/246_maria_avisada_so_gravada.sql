SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/246 · "Maria: avisada" só com o evento gravado por ela (DEC-438).
-- O que é: em 21/12/2026 a Maria recusou todos os eventos por horas (erro 500), e a Central mostrou "Maria: avisada" na
--   hora em que o evento entrou na fila. Agora:
--   1) a linha do tempo do lead (rx_central_leads, a do sql/234, só o trecho marcado "sql/246") diz "Maria: avisada" na hora
--      em que ela confirmou; antes disso, "Maria: não recebeu (na fila)" ou "(tentando de novo, ...)"; e, quando a fila
--      desiste, "(não avisada, ...)";
--   2) entregue é só o 200 ou o 202 com o recebido = true na resposta dela (o 44 manda; rx_maria_saida_resultado de 3);
--   3) a espera cresce de 1 minuto até 1 hora (antes, até 24 horas: com a Maria de volta, o lead esperava 17 horas), e de 6
--      em 6 horas depois do 3º dia; o teto é de 7 dias ou 100 tentativas. O 401 e o 403 (a chave ou o tipo do lado dela)
--      também tentam de novo: antes, o lead se perdia na primeira;
--   4) na 5ª falha seguida (cerca de 15 minutos), ou na 1ª com 401 ou 403, o 44 avisa uma vez ("atrasado"), e avisa de
--      novo quando desiste;
--   5) o evento que perdeu a razão de ser enquanto esperava não vai mais (o estado "venceu").
-- Quem usa: workflow 44 (o lote e o resultado) e workflow 04 (Leads).
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: adianta a próxima tentativa do que já está pendente.
-- =====================================================================================================================
SET client_min_messages = warning;

ALTER TABLE maria_saida DROP CONSTRAINT IF EXISTS maria_saida_estado_ck;
ALTER TABLE maria_saida ADD CONSTRAINT maria_saida_estado_ck CHECK (estado IN ('pendente', 'entregue', 'erro', 'desistiu', 'saiu', 'venceu'));
COMMENT ON COLUMN maria_saida.estado IS 'pendente, entregue (200 ou 202 com o recebido dela), erro (400 ou 409: não adianta tentar de novo), desistiu (7 dias ou 100 tentativas), saiu (a pessoa pediu à Maria para parar antes da entrega, sql/134) ou venceu (perdeu a razão de ser enquanto esperava, sql/246).';
COMMENT ON COLUMN maria_saida.proxima_em IS 'Quando o 44 tenta de novo (espera dobrada: 1, 2, 4, 8 minutos... até 1 hora; depois do 3º dia, 6 horas; sql/246).';

-- ============================================================ 1) o que a linha do tempo do lead mostra
-- O tipo maria_nao_recebeu mostra o "codigo" entre parênteses na Central: por isso o estado vai nele, em palavras.
CREATE OR REPLACE FUNCTION rx_maria_saida_linha(s maria_saida) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('quando', COALESCE(s.fim_em, s.criado_em),
    'tipo', CASE WHEN s.estado = 'entregue' THEN 'maria_avisada' ELSE 'maria_nao_recebeu' END,
    'codigo', CASE s.estado WHEN 'entregue' THEN NULL
      WHEN 'pendente' THEN CASE WHEN s.tentativas = 0 THEN 'na fila' ELSE 'tentando de novo, ' || s.tentativas || CASE WHEN s.tentativas = 1 THEN ' tentativa' ELSE ' tentativas' END || ', código ' || COALESCE(s.ultimo_codigo, 0) END
      WHEN 'saiu' THEN 'a pessoa pediu para parar'
      WHEN 'venceu' THEN 'não precisou mais'
      ELSE 'não avisada, código ' || COALESCE(s.ultimo_codigo, 0) END)
$$;
COMMENT ON FUNCTION rx_maria_saida_linha(maria_saida) IS 'A linha do tempo do lead: "avisada" só com o evento gravado pela Maria; senão, o estado da fila em palavras (sql/246, DEC-438).';

-- (cópia da versão valendo, do sql/234; o trecho marcado "sql/246")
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
    -- sql/234 (DEC-425): uma linha por clínica (a ligada a dois leads, um pelo telefone e outro pelo e-mail, vinha duas vezes):
    -- fica a de atividade mais nova, e a contagem e a lista saem da mesma conta.
    WITH x AS MATERIALIZED (SELECT DISTINCT ON (COALESCE(f.cliente_id, f.lead)) f.* FROM rx_leads_funil() f
                             ORDER BY COALESCE(f.cliente_id, f.lead), f.ultimo DESC, f.lead)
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
          -- sql/246 (DEC-438): "avisada" só com o evento gravado por ela; antes disso, o que falta, em palavras.
          SELECT COALESCE(s.fim_em, s.criado_em), rx_maria_saida_linha(s) FROM rx_leads_fontes() f
            JOIN maria_saida s ON s.tipo = f.maria_tipo AND s.ref_externa = f.ref WHERE f.lead = v_lead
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

-- ============================================================ 2) o lote (cópia da versão valendo, do sql/135; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_maria_saida_lote(p_limite integer DEFAULT 20)
RETURNS TABLE (evento_id uuid, tipo text, url text, chave text, corpo jsonb) LANGUAGE plpgsql AS $$
DECLARE v_url text; v_chave text; r record;
BEGIN
  FOR r IN SELECT t.id FROM mini_teste t
            WHERE t.n_msgs BETWEEN 1 AND 4 AND t.criado_em < now() - interval '6 hours' AND t.criado_em > now() - interval '12 hours'
              AND NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.tipo = 'mini_teste.concluido' AND s.ref_externa = t.id::text)
  LOOP
    PERFORM rx_maria_evento('mini_teste.concluido', r.id::text);
  END LOOP;
  -- sql/135 (DEC-279): a clínica que parou de usar, uma vez por dia (só faz algo com o cliente.parou na maria_eventos).
  PERFORM rx_maria_parados();
  -- sql/246 (DEC-438): o que já tentou e perdeu a razão de ser não vai mais: o cadastro parado de quem concluiu, a
  -- implantação parada de quem saiu dela e a queda do WhatsApp que já voltou.
  UPDATE maria_saida s SET estado = 'venceu', corpo = NULL, fim_em = now()
   WHERE s.estado = 'pendente' AND s.tentativas > 0
     AND ((s.tipo = 'ficha.iniciada' AND EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = s.ref_externa AND btrim(COALESCE(c.data_aceite, '')) <> ''))
       OR (s.tipo = 'onboarding.parado' AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = s.ref_externa AND btrim(COALESCE(c.status, '')) = 'Em implantação'))
       OR (s.tipo = 'whatsapp.caiu' AND EXISTS (SELECT 1 FROM maria_saida v WHERE v.tipo = 'whatsapp.voltou' AND v.ref_externa = s.ref_externa AND v.criado_em > s.criado_em)));
  DELETE FROM maria_saida s WHERE s.estado <> 'pendente' AND s.fim_em < now() - interval '30 days';
  SELECT valor INTO v_url FROM config_segredos WHERE nome = 'maria_url';
  SELECT valor INTO v_chave FROM config_segredos WHERE nome = 'maria_eventos_chave';
  IF COALESCE(btrim(v_url), '') !~ '^https://' OR length(COALESCE(v_chave, '')) < 32 THEN
    -- Desligado: o que passou de 7 dias desiste aqui, sem aviso (nada foi tentado). Com a chave, o vencido vai a uma
    -- última tentativa, e o rx_maria_saida_resultado decide a desistência, que o 44 avisa.
    UPDATE maria_saida s SET estado = 'desistiu', corpo = NULL, fim_em = now()
     WHERE s.estado = 'pendente' AND s.criado_em < now() - interval '7 days';
    RETURN;
  END IF;
  RETURN QUERY
  WITH escolhidos AS (
    SELECT s.evento_id FROM maria_saida s
     WHERE s.estado = 'pendente' AND s.proxima_em <= now()
     ORDER BY s.criado_em LIMIT GREATEST(1, LEAST(COALESCE(p_limite, 20), 100))
     FOR UPDATE SKIP LOCKED)
  UPDATE maria_saida s SET proxima_em = now() + interval '5 minutes'
    FROM escolhidos e WHERE s.evento_id = e.evento_id
  RETURNING s.evento_id, s.tipo, rtrim(btrim(v_url), '/') || '/webhook/api/v1/eventos', v_chave, s.corpo;
END $$;

-- ============================================================ 3) o resultado de cada envio
CREATE OR REPLACE FUNCTION rx_maria_saida_resultado(p_evento uuid, p_codigo integer, p_recebido boolean) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_estado text; v_t integer; v_criado timestamptz; v_cod integer := COALESCE(p_codigo, 0);
BEGIN
  SELECT s.tentativas + 1, s.criado_em INTO v_t, v_criado FROM maria_saida s WHERE s.evento_id = p_evento AND s.estado = 'pendente' FOR UPDATE;
  IF NOT FOUND THEN RETURN 'ignorado'; END IF;
  v_estado := CASE WHEN v_cod IN (200, 202) AND COALESCE(p_recebido, false) THEN 'entregue'
                   WHEN v_cod IN (400, 409) THEN 'erro'
                   WHEN v_criado < now() - interval '7 days' OR v_t >= 100 THEN 'desistiu'
                   ELSE 'pendente' END;
  UPDATE maria_saida s SET tentativas = v_t, ultimo_codigo = v_cod, estado = v_estado,
         corpo = CASE WHEN v_estado = 'pendente' THEN s.corpo END,
         fim_em = CASE WHEN v_estado = 'pendente' THEN NULL ELSE now() END,
         proxima_em = CASE WHEN v_estado <> 'pendente' THEN s.proxima_em
                           WHEN v_criado < now() - interval '3 days' THEN now() + interval '6 hours'
                           ELSE now() + LEAST(interval '1 minute' * power(2, LEAST(v_t - 1, 6)), interval '1 hour') END
   WHERE s.evento_id = p_evento;
  -- sql/125 (DEC-266, Q-CM-4): a Maria recebeu o pedido do chat: a dúvida e o nome saem do pedido na hora.
  IF v_estado = 'entregue' THEN
    UPDATE chat_pedidos h SET entregue_em = now(), duvida = NULL, nome = NULL
      FROM maria_saida s WHERE s.evento_id = p_evento AND s.tipo = 'chat.iniciado' AND h.codigo = s.ref_externa;
  END IF;
  RETURN CASE WHEN v_estado <> 'pendente' THEN v_estado
              WHEN v_t = 5 OR (v_t = 1 AND v_cod IN (401, 403)) THEN 'atrasado' ELSE 'reenviar' END;
END $$;
COMMENT ON FUNCTION rx_maria_saida_resultado(uuid, integer, boolean) IS 'O 44: entregue só com 200 ou 202 e o recebido = true da Maria; 400 e 409 = erro; o resto tenta de novo, até 7 dias ou 100 tentativas; "atrasado" uma vez, para o aviso (sql/246, DEC-438).';
-- A de 2 argumentos (o 44 de antes, enquanto a versão nova dele não é publicada, e os testes antigos): a mesma conta.
CREATE OR REPLACE FUNCTION rx_maria_saida_resultado(p_evento uuid, p_codigo integer) RETURNS text LANGUAGE sql AS $$
  SELECT rx_maria_saida_resultado(p_evento, p_codigo, p_codigo IN (200, 202))
$$;

-- ============================================================ 4) o que já está pendente volta a tentar em 1 hora, no máximo
UPDATE maria_saida SET proxima_em = now() + interval '1 hour' WHERE estado = 'pendente' AND proxima_em > now() + interval '1 hour';
