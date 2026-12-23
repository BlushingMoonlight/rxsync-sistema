SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/276 · A Política v43 no ar e o CRM dos leads ligado com a Maria (DEC-487).
-- O Jean aprovou o texto da Política e a ligação em 23/12/2026.
-- O que é:
--   0) as funções do CRM que o "pare" e os prazos usam, corrigidas antes de ligar: um número por pessoa (o mesmo e-mail com outro número é
--      outra pessoa, e o "pare" de uma não alcança a outra); as anotações saem junto com o pedido; o "pare" limpa o cadastro parado inteiro;
--   1) rx_politica_vigente: a v43 vale, e a v42 continua aceita de quem abriu a página antes da troca;
--   2) crm_maria a SIM: o 42 e o 43 passam a responder, e o "pare" de quem ainda não tem conta apaga na hora, como a v43 promete;
--   3) crm_procurados a SIM: o 42 aceita também quem a Maria procurou.
-- Nada disso escreve a ninguém nem solta a prospecção: quem decide escrever é a Maria, com a pausa e as travas dela. Pela maria_saida
-- vai a ela só o retrato (códigos, datas e o preço combinado) de quem ela já conhece.
-- Entra depois do sql/265 (a v42) e antes do PR da página no rxsync: a página nova só abre quando o banco já grava a v43.
-- Quem usa: o 20 (o criar a conta), o 40 (o teste ao vivo), o 42, o 43, o 46 e o 49. Pode rodar de novo: sim.
-- Quem recriar depois uma das funções do CRM parte da versão daqui.
-- Apaga dado: não ao rodar; daqui em diante, o "pare" apaga os dados de quem pede para sair (sql/274).
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) o CRM como a Política v43 promete, antes de ligar
-- (cópias do sql/273 e do sql/274; o que muda está marcado ou dito no cabeçalho)
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS do_site boolean NOT NULL DEFAULT false;
COMMENT ON COLUMN crm_leads.do_site IS 'Já teve um pedido, um teste ao vivo, um chat ou um cadastro parado (sql/276, DEC-487): quando o último sai no prazo, a linha e as anotações saem junto.';
UPDATE crm_leads SET do_site = true WHERE cardinality(refs) > 0 AND NOT do_site;

CREATE OR REPLACE FUNCTION rx_crm_pessoas(p_id bigint DEFAULT NULL)
 RETURNS TABLE (id bigint, l crm_leads, c cadastro, nome text, clinica text, telefone text, email text, origem_texto text, ultimo timestamptz, primeiro timestamptz,
                relacao text, etapa_codigo text, motivo_codigo text, perdido_em timestamptz, temperatura text, teste_fim date, conversou_em timestamptz,
                pessoa_em timestamptz, plano jsonb, valor numeric, apagar_em date)
 LANGUAGE sql STABLE AS $$
  WITH s AS MATERIALIZED (SELECT * FROM rx_leads()),
  -- A que lead do site cada linha pertence, pelos códigos (uma vez só, sem comparar todos com todos).
  sl AS MATERIALIZED (SELECT DISTINCT ON (k.id) k.id, s.lead FROM (SELECT l.id, unnest(l.refs) AS r FROM crm_leads l WHERE p_id IS NULL OR l.id = p_id) k
                        JOIN (SELECT s.lead, s.ultimo, unnest(s.refs) AS r FROM s) s ON s.r = k.r ORDER BY k.id, s.ultimo DESC),
  -- (sql/276) O nome e o contato, só das fontes desta linha: as do mesmo e-mail com outro número são de outra pessoa.
  o AS MATERIALIZED (SELECT l.id, max(f.criado_em) AS ultimo, min(f.criado_em) AS primeiro, (array_agg(f.nome ORDER BY f.criado_em DESC) FILTER (WHERE f.nome IS NOT NULL))[1] AS nome,
                            (array_agg(f.clinica ORDER BY f.criado_em DESC) FILTER (WHERE f.clinica IS NOT NULL))[1] AS clinica, (array_agg(f.telefone ORDER BY f.criado_em DESC) FILTER (WHERE f.telefone IS NOT NULL))[1] AS telefone,
                            (array_agg(f.email ORDER BY f.criado_em DESC) FILTER (WHERE f.email IS NOT NULL))[1] AS email, (array_agg(f.origem ORDER BY f.criado_em DESC) FILTER (WHERE f.origem IS NOT NULL))[1] AS origem
                       FROM crm_leads l JOIN rx_leads_fontes() f ON rx_lead_fref(f.fonte, f.ref) = ANY (l.refs) WHERE p_id IS NULL OR l.id = p_id GROUP BY l.id),
  x AS (
    SELECT l, q.c, (q.c).cliente_id IS NOT NULL AS conta, CASE WHEN (q.c).cliente_id IS NOT NULL THEN rx_clinica_etapa_codigo(q.c) END AS cod,
           o.nome AS s_nome, o.clinica AS s_clinica, o.telefone AS s_telefone, o.email AS s_email, o.origem AS s_origem, o.primeiro AS s_primeiro,
           CASE WHEN s.estado = 'encerrado' THEN s.marca_em END AS s_perda, CASE s.motivo WHEN 'sem_retorno' THEN 'sem_resposta' ELSE s.motivo END AS s_motivo,
           GREATEST(l.pessoa_em, o.ultimo, rx_lead_quando((q.c).data_aceite), m.resp) AS novo,
           GREATEST(l.conversou_em, m.resp, CASE WHEN k.id IS NOT NULL THEN s.marca_em END) AS conversou, m.link,
           -- Quando a conta terminou: o que vier depois disso é novo.
           COALESCE((rx_central_dia((q.c).cancelar_em) + 1)::timestamp AT TIME ZONE 'America/Sao_Paulo', (rx_central_dia((q.c).trial_fim) + 16)::timestamp AT TIME ZONE 'America/Sao_Paulo', l.criado_em) AS fim_conta,
           (SELECT d.plano_interesse FROM pedidos_demonstracao d WHERE 'p-' || d.id = ANY (l.refs) ORDER BY d.criado_em DESC LIMIT 1) AS interesse
      FROM crm_leads l
      LEFT JOIN sl ON sl.id = l.id LEFT JOIN s ON s.lead = sl.lead LEFT JOIN o ON o.id = l.id
      LEFT JOIN LATERAL (SELECT d AS c FROM cadastro d WHERE d.cliente_id = COALESCE(l.cliente_id, (SELECT o.cliente_id FROM crm_leads o WHERE o.id = l.junto_de)) ORDER BY d.row_number LIMIT 1) q ON true
      -- A conversa contada pelo lead.atualizado (o 48, até a Maria passar a usar o crm.atividade) e a marca "Já respondi" do Jean.
      LEFT JOIN LATERAL (SELECT max(e.ocorrido_em) FILTER (WHERE e.situacao IN ('respondeu', 'pediu_link', 'virou_teste')) AS resp, bool_or(e.situacao = 'pediu_link') AS link
                           FROM maria_lead_eventos e WHERE e.ref_externa = ANY (SELECT substr(r, 3) FROM unnest(l.refs) r)) m ON true
      LEFT JOIN leads_marcas k ON k.id = s.marca_id AND k.estado = 'conversa' AND k.por IS DISTINCT FROM 'maria'
     WHERE p_id IS NULL OR l.id = p_id
  ), y AS (
    SELECT x.*, CASE WHEN x.conta THEN COALESCE(rx_relacao(x.c), 'lead') ELSE 'lead' END AS relacao, p.em AS perda_em, p.motivo AS perda_motivo,
           x.conta AND x.cod = 'perdido' AND NOT COALESCE(GREATEST(x.novo, (x.l).reaberto_em) > x.fim_conta, false) AS conta_perdida
      FROM x
      -- O encerrado mais novo (o do CRM ou a marca de antes), só se nada novo da pessoa veio depois.
      LEFT JOIN LATERAL (SELECT v.em, v.motivo FROM (VALUES ((x.l).perdido_em, (x.l).motivo),
                             (x.s_perda, x.s_motivo)) v(em, motivo)
                          WHERE v.em IS NOT NULL AND v.em >= COALESCE(GREATEST(x.novo, (x.l).reaberto_em), '-infinity') ORDER BY v.em DESC LIMIT 1) p ON true
  ), z AS (
    SELECT y.*, CASE WHEN y.relacao = 'cliente' THEN y.cod
                     WHEN y.perda_em IS NOT NULL OR y.conta_perdida THEN 'perdido'
                     WHEN (y.conta AND y.cod = 'fechando') OR (y.l).proposta_em IS NOT NULL THEN 'fechando'
                     WHEN y.conta AND y.cod = 'teste' THEN 'teste'
                     WHEN y.conversou IS NOT NULL THEN 'conversa'
                     WHEN (y.l).veio_sozinha THEN 'chegou' ELSE 'procurado' END AS etapa,
           rx_crm_plano(y.l, y.c, y.interesse) AS plano
      FROM y
  )
  SELECT (z.l).id, z.l, z.c, COALESCE(z.s_nome, CASE WHEN (z.l).junto_de IS NULL THEN NULLIF(btrim((z.c).representante_nome), '') END, (z.l).nome),
         COALESCE(CASE WHEN z.conta THEN NULLIF(rx_central_nome(z.c), (z.c).cliente_id) END, z.s_clinica, (z.l).clinica),
         COALESCE(z.s_telefone, CASE WHEN (z.l).junto_de IS NULL THEN NULLIF(btrim((z.c).telefone), '') END, (z.l).telefone), COALESCE(z.s_email, CASE WHEN (z.l).junto_de IS NULL THEN NULLIF(lower(btrim((z.c).email)), '') END),
         z.s_origem, GREATEST(z.novo, (z.l).contato_em), LEAST(z.s_primeiro, (z.l).primeiro_em), z.relacao, z.etapa,
         CASE WHEN z.etapa = 'perdido' THEN COALESCE(z.perda_motivo, CASE WHEN lower(btrim(COALESCE((z.c).modalidade, ''))) = 'teste' THEN 'teste_encerrado' ELSE 'cancelou' END) END,
         CASE WHEN z.etapa = 'perdido' THEN COALESCE(z.perda_em, z.fim_conta) END,
         CASE WHEN z.etapa = 'perdido' THEN 'frio' WHEN (z.l).veio_sozinha OR z.etapa IN ('teste', 'fechando') OR z.relacao = 'cliente' OR (z.l).pediu_preco OR COALESCE(z.link, false) THEN 'quente'
              WHEN z.conversou IS NOT NULL THEN 'morno' ELSE 'frio' END,
         CASE WHEN z.relacao = 'lead' AND lower(btrim(COALESCE((z.c).modalidade, ''))) = 'teste' THEN rx_central_dia((z.c).trial_fim) END,
         z.conversou, z.novo, z.plano,
         CASE WHEN z.relacao = 'cliente' THEN NULL WHEN z.etapa = 'perdido' OR (z.l).junto_de IS NOT NULL THEN 0 ELSE (z.plano->>'valor')::numeric END,
         CASE WHEN (z.l).da_maria AND NOT z.conta AND cardinality((z.l).refs) = 0 THEN (((z.l).contato_em + interval '6 months') AT TIME ZONE 'America/Sao_Paulo')::date END
    FROM z
$$;
COMMENT ON FUNCTION rx_crm_pessoas(bigint) IS 'Cada pessoa do CRM com o que vale agora: a relação, a etapa em código (perdido, fechando, teste, conversa, chegou ou procurado; do cliente, a da rx_clinica_etapa_codigo), a temperatura, o plano provável e o valor (sql/273, DEC-485; o contato só das fontes da própria linha, sql/276, DEC-487). A única conta da etapa: a Central, a Maria e a previsão leem daqui.';

CREATE OR REPLACE FUNCTION rx_crm_sem_fonte() RETURNS integer LANGUAGE plpgsql AS $$
DECLARE v_vivas text[]; n int;
BEGIN
  SELECT COALESCE(array_agg(rx_lead_fref(f.fonte, f.ref)), '{}') INTO v_vivas FROM rx_leads_fontes() f;
  UPDATE crm_leads l SET refs = ARRAY(SELECT r FROM unnest(l.refs) r WHERE r = ANY (v_vivas)) WHERE cardinality(l.refs) > 0 AND NOT l.refs <@ v_vivas;
  -- Quem veio pelo site sai com o último pedido, também quando a Maria o registrou: o nome, o número e as anotações.
  DELETE FROM crm_leads l WHERE l.cliente_id IS NULL AND cardinality(l.refs) = 0 AND (NOT l.da_maria OR (l.do_site AND l.origem NOT IN ('escreveu_primeiro', 'procurada', 'indicacao')));
  GET DIAGNOSTICS n = ROW_COUNT;
  -- Quem já falava com a Maria antes de pedir pelo site fica pelos 6 meses dela, sem as anotações do tempo do pedido.
  DELETE FROM crm_atividades a USING crm_leads l WHERE l.id = a.lead_id AND l.cliente_id IS NULL AND l.do_site AND cardinality(l.refs) = 0 AND a.texto IS NOT NULL;
  UPDATE crm_leads l SET do_site = false, acao_nota = NULL, desfazer = NULL WHERE l.cliente_id IS NULL AND l.do_site AND cardinality(l.refs) = 0;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_crm_sem_fonte() IS 'As fontes do site que saíram no prazo delas levam junto o lead e as anotações (Política v43, seção 8; sql/276, DEC-487). Quem usa: rx_crm_sincronizar e rx_crm_limpar.';

CREATE OR REPLACE FUNCTION rx_crm_contas(p_no_site text[]) RETURNS void LANGUAGE plpgsql AS $$
DECLARE c record; v_dono bigint;
BEGIN
  FOR c IN SELECT x.*, rx_lead_chave(x.telefone, x.email) AS chave FROM cadastro x
            WHERE btrim(COALESCE(x.data_aceite, '')) <> '' AND btrim(COALESCE(x.status, '')) NOT IN ('Lead sem aceite', 'Dados apagados') AND rx_clinica_nos_totais(x.cliente_id)
              AND NOT EXISTS (SELECT 1 FROM crm_leads l WHERE l.cliente_id = x.cliente_id) ORDER BY x.row_number LOOP
    SELECT l.id INTO v_dono FROM crm_leads l WHERE l.cliente_id IS NULL AND (l.chave = c.chave OR 'c-' || c.cliente_id = ANY (l.refs)) ORDER BY (l.chave = c.chave) DESC, l.id LIMIT 1;
    IF v_dono IS NOT NULL THEN UPDATE crm_leads l SET cliente_id = c.cliente_id, junto_de = NULL WHERE l.id = v_dono; CONTINUE; END IF;
    CONTINUE WHEN c.chave = ANY (p_no_site);
    INSERT INTO crm_leads (chave, cliente_id, origem, base_legal, veio_sozinha, so_jean, dono, contato_em, primeiro_em)
    VALUES (CASE WHEN c.chave IS NULL OR EXISTS (SELECT 1 FROM crm_leads l WHERE l.chave = c.chave) THEN 'c' || c.cliente_id ELSE c.chave END, c.cliente_id,
            CASE WHEN EXISTS (SELECT 1 FROM indicacoes i WHERE i.indicado = c.cliente_id) THEN 'indicacao' ELSE 'cadastro' END, 'contrato', true,
            rx_maria_bloqueado(c.cliente_id, c.telefone), CASE WHEN rx_maria_bloqueado(c.cliente_id, c.telefone) THEN 'jean' ELSE 'maria' END,
            COALESCE(rx_lead_quando(c.data_aceite), now()), COALESCE(rx_lead_quando(c.data_aceite), now()));
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_crm_contas(text[]) IS 'Põe no CRM as clínicas com conta que ainda não têm linha, menos as dos números dados (sql/276, DEC-487). Quem usa: rx_crm_sincronizar.';

CREATE OR REPLACE FUNCTION rx_crm_sincronizar() RETURNS void LANGUAGE plpgsql AS $$
DECLARE g record; k crm_leads; v_dono bigint; v_bloq timestamptz; v_chaves text[];
BEGIN
  IF NOT rx_crm_ligado() THEN RETURN; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_crm'));
  SELECT COALESCE(array_agg(DISTINCT x.k), '{}') INTO v_chaves FROM (SELECT rx_lead_chave(f.telefone, f.email) AS k FROM rx_leads_fontes() f) x WHERE x.k IS NOT NULL;
  -- (a) as clínicas com conta, menos as que vieram pelo site com o número da conta: essas entram no passo b, com a porta por onde vieram
  PERFORM rx_crm_contas(v_chaves);
  -- (b) quem veio pelo site, um número por pessoa. O mesmo e-mail com outro número é outra pessoa (a secretária, ou quem pôs o e-mail de
  -- alguém): entra "junto de" quem já está, para a clínica contar uma vez, e nunca responde por ela.
  FOR g IN WITH f AS (SELECT y.*, rx_lead_fref(y.fonte, y.ref) AS fref, rx_lead_chave(y.telefone, y.email) AS chave FROM rx_leads_fontes() y),
                p AS (SELECT f.lead, f.chave, array_agg(DISTINCT f.fref) AS refs, max(f.criado_em) AS ultimo, min(f.criado_em) AS primeiro, (array_agg(f.telefone ORDER BY f.criado_em DESC) FILTER (WHERE f.telefone IS NOT NULL))[1] AS telefone,
                             (array_agg(f.fonte ORDER BY f.criado_em))[1] AS porta FROM f GROUP BY f.lead, f.chave)
           SELECT p.*, x.refs AS do_email, x.motivo, x.marca_em, x.cliente_id,
                  EXISTS (SELECT 1 FROM cadastro d WHERE d.cliente_id = x.cliente_id AND rx_lead_chave(d.telefone, d.email) = p.chave) AS e_a_conta
             FROM p JOIN rx_leads() x ON x.lead = p.lead
            -- só quem é novo, mudou ou pediu para sair: o resto já está certo
            WHERE NOT EXISTS (SELECT 1 FROM crm_leads l WHERE l.refs = p.refs AND l.veio_sozinha AND l.do_site AND (x.cliente_id IS NULL OR l.cliente_id IS NOT NULL OR l.junto_de IS NOT NULL))
               OR EXISTS (SELECT 1 FROM maria_bloqueados b WHERE b.tipo = 'ref' AND b.valor = ANY (SELECT substr(r, 3) FROM unnest(p.refs) r))
            ORDER BY p.primeiro, p.lead, p.chave LOOP
    -- Pediu para não chamar: não entra. Se voltou a escrever pelo site depois disso, entra, e só o Jean fala com ela.
    SELECT max(b.desde) INTO v_bloq FROM maria_bloqueados b
     WHERE (b.tipo = 'ref' AND b.valor = ANY (SELECT substr(r, 3) FROM unnest(g.refs) r))
        OR (b.tipo = 'telefone' AND b.valor = ANY (SELECT rx_maria_telefone_sha(f) FROM unnest(rx_maria_telefone_formas(g.telefone)) f));
    IF (g.motivo = 'parou' AND g.marca_em >= g.ultimo) OR v_bloq >= g.ultimo THEN
      DELETE FROM crm_leads l WHERE l.refs && g.refs AND l.cliente_id IS NULL AND (l.chave = g.chave OR l.refs <@ g.refs);
      IF FOUND THEN INSERT INTO crm_saidas AS s (dia, motivo, n) VALUES (rx_central_hoje(), 'parou', 1) ON CONFLICT (dia, motivo) DO UPDATE SET n = s.n + 1; END IF;
      UPDATE crm_leads l SET refs = ARRAY(SELECT r FROM unnest(l.refs) r WHERE NOT r = ANY (g.refs)) WHERE l.refs && g.refs;
      CONTINUE;
    END IF;
    -- A linha desta pessoa: a do número dela; ou a que já tinha as fontes dela, se não for a linha de outro número que está no site.
    SELECT * INTO k FROM crm_leads l WHERE l.chave = g.chave OR (l.refs && g.refs AND NOT l.chave = ANY (v_chaves)) OR (g.e_a_conta AND l.cliente_id = g.cliente_id AND cardinality(l.refs) = 0)
     ORDER BY (l.chave = g.chave) DESC, (l.refs && g.refs) DESC, l.id LIMIT 1;
    -- Quem já está com a mesma conta ou o mesmo e-mail: a clínica conta uma vez.
    SELECT COALESCE(l.junto_de, l.id) INTO v_dono FROM crm_leads l WHERE l.id IS DISTINCT FROM k.id AND (l.cliente_id = g.cliente_id OR l.refs && g.do_email) ORDER BY (l.cliente_id = g.cliente_id) DESC NULLS LAST, l.id LIMIT 1;
    IF v_dono = k.id THEN v_dono := NULL; END IF;
    UPDATE crm_leads l SET refs = ARRAY(SELECT r FROM unnest(l.refs) r WHERE NOT r = ANY (g.refs)) WHERE l.id IS DISTINCT FROM k.id AND l.refs && g.refs;
    IF k.id IS NULL THEN
      INSERT INTO crm_leads (chave, refs, do_site, cliente_id, origem, base_legal, veio_sozinha, junto_de, so_jean, dono, contato_em, primeiro_em)
      VALUES (g.chave, g.refs, true, CASE WHEN g.e_a_conta AND NOT EXISTS (SELECT 1 FROM crm_leads l WHERE l.cliente_id = g.cliente_id) THEN g.cliente_id END,
              CASE g.porta WHEN 'pedido' THEN 'demonstracao' WHEN 'teste' THEN 'teste_ao_vivo' WHEN 'chat' THEN 'chat' ELSE 'cadastro' END, 'pedido_do_titular', true, v_dono,
              v_bloq IS NOT NULL, CASE WHEN v_bloq IS NOT NULL THEN 'jean' ELSE 'maria' END, g.ultimo, g.primeiro);
    ELSE
      UPDATE crm_leads l SET refs = g.refs, do_site = true, veio_sozinha = true, so_jean = l.so_jean OR v_bloq IS NOT NULL, dono = CASE WHEN v_bloq IS NOT NULL THEN 'jean' ELSE l.dono END,
             cliente_id = CASE WHEN l.cliente_id IS NULL AND g.e_a_conta AND NOT EXISTS (SELECT 1 FROM crm_leads o WHERE o.cliente_id = g.cliente_id) THEN g.cliente_id ELSE l.cliente_id END,
             junto_de = CASE WHEN l.cliente_id IS NULL AND g.cliente_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM crm_leads o WHERE o.junto_de = l.id) THEN COALESCE(l.junto_de, v_dono) ELSE l.junto_de END
       WHERE l.id = k.id;
    END IF;
  END LOOP;
  PERFORM rx_crm_contas('{}');   -- nenhuma conta fica de fora
  -- quem tem conta e pediu para a Maria parar: segue no CRM, só com o Jean
  UPDATE crm_leads l SET so_jean = true, dono = 'jean' WHERE l.cliente_id IS NOT NULL AND NOT l.so_jean
     AND EXISTS (SELECT 1 FROM maria_bloqueados b WHERE b.tipo = 'ref' AND (b.valor = l.cliente_id OR b.valor = ANY (SELECT substr(x, 3) FROM unnest(l.refs) x)));
  -- (c) as fontes que já saíram pelo prazo delas, e a conta apagada, interna ou de teste
  DELETE FROM crm_leads l WHERE l.cliente_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM cadastro x WHERE x.cliente_id = l.cliente_id AND btrim(COALESCE(x.status, '')) <> 'Dados apagados' AND rx_clinica_nos_totais(x));
  PERFORM rx_crm_sem_fonte();
  PERFORM rx_crm_publicar(NULL);
  PERFORM rx_crm_avisar_maria();
END $$;
COMMENT ON FUNCTION rx_crm_sincronizar() IS 'Deixa o CRM igual aos fatos: quem chegou, quem criou conta, quem saiu pelo prazo, e o retrato de cada um (sql/273, DEC-485); um número por pessoa, e o mesmo e-mail só a põe junto da outra (sql/276, DEC-487). Quem usa: o 04 ao abrir Leads ou o Financeiro, a rodada do 44, o 42, o 43 e o 46. Com as chaves desligadas, não faz nada.';

CREATE OR REPLACE FUNCTION rx_crm_limpar() RETURNS integer LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  -- 6 meses depois do último contato: quem só a Maria conhece. Quem veio pelo site sai com a fonte dele (rx_crm_sincronizar).
  UPDATE crm_leads SET da_maria = false, telefone = NULL, nome = NULL, clinica = NULL, cidade = NULL, especialidade = NULL
   WHERE da_maria AND contato_em < now() - interval '6 months';
  -- O que a Maria contou de quem veio pelo site: 90 dias (Política, seção 8). A situação que resultou fica no lead.
  DELETE FROM crm_atividades a USING crm_leads l WHERE l.id = a.lead_id AND l.veio_sozinha AND a.quem <> 'jean' AND a.recebido_em < now() - interval '90 days';
  DELETE FROM crm_recebidos WHERE recebido_em < now() - interval '90 days';
  DELETE FROM crm_etapas_resultado WHERE mes < rx_central_hoje() - interval '13 months';
  DELETE FROM receita_movimentos m WHERE m.dia < rx_central_hoje() - interval '25 months' AND EXISTS (SELECT 1 FROM receita_movimentos o WHERE o.cliente_id = m.cliente_id AND o.id > m.id);
  -- Vale também com as chaves desligadas: o que já foi guardado sai no prazo.
  DELETE FROM crm_leads l WHERE l.cliente_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM cadastro x WHERE x.cliente_id = l.cliente_id AND btrim(COALESCE(x.status, '')) <> 'Dados apagados');
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n + rx_crm_sem_fonte();
END $$;
COMMENT ON FUNCTION rx_crm_limpar() IS 'Os prazos do CRM, todo dia pelo 03 (sql/273, DEC-485; sql/276, DEC-487): 6 meses do último contato para quem só a Maria conhece, 90 dias para o que ela contou de quem veio pelo site, e o resto, com as anotações, junto com o pedido.';

DROP FUNCTION IF EXISTS rx_crm_esquecer(bigint, text, text);
CREATE OR REPLACE FUNCTION rx_crm_esquecer(p_id bigint, p_motivo text, p_por text, p_ref text DEFAULT NULL, p_telefone text DEFAULT NULL) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE p record; v_id uuid := gen_random_uuid(); v_tel text; v_chave text; v_refs text[]; v_codigos text[]; v_sha text; v_set text;
BEGIN
  SELECT * INTO p FROM rx_crm_pessoas(p_id);
  IF NOT FOUND THEN RETURN false; END IF;
  -- Quem pediu é um número (com ou sem o 9). Só saem e são bloqueadas as fontes dele e a que a Maria citou; o mesmo e-mail não prova nada.
  v_tel := COALESCE(NULLIF(btrim(COALESCE(p_telefone, '')), ''), p.telefone);
  v_chave := rx_lead_chave(v_tel, NULL);
  SELECT COALESCE(array_agg(r), '{}') INTO v_refs FROM unnest((p.l).refs) r
   WHERE substr(r, 3) = p_ref OR EXISTS (SELECT 1 FROM rx_leads_fontes() f WHERE rx_lead_fref(f.fonte, f.ref) = r
           AND CASE WHEN v_chave IS NOT NULL THEN rx_lead_chave(f.telefone, NULL) = v_chave ELSE rx_lead_chave(f.telefone, NULL) IS NULL AND f.email = p.email END);
  SELECT COALESCE(array_agg(DISTINCT x), '{}') INTO v_codigos FROM (SELECT substr(r, 3) FROM unnest(v_refs) r
    UNION ALL SELECT d.cliente_id FROM cadastro d WHERE d.cliente_id = (p.l).cliente_id AND (d.cliente_id = p_ref OR rx_lead_chave(d.telefone, NULL) = v_chave)) t(x) WHERE x IS NOT NULL;
  -- O Jean marcou: a Maria precisa saber, e apagar do lado dela. O aviso entra na fila antes do bloqueio, só com os códigos.
  IF p_por = 'jean' AND rx_central_cfg('crm_maria') = 'SIM' THEN
    INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (v_id, 'crm.saiu', (p.l).codigo,
      jsonb_build_object('versao', 1, 'evento_id', v_id, 'tipo', 'crm.saiu', 'ocorrido_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00',
                         'ref_externa', (p.l).codigo, 'dados', jsonb_build_object('motivo', p_motivo, 'refs', to_jsonb(v_codigos)))) ON CONFLICT DO NOTHING;
  END IF;
  -- O que ainda ia à Maria sobre a pessoa sai da fila; o bloqueio fica para sempre, só com códigos que não deixam ler o número.
  UPDATE maria_saida s SET estado = 'saiu', corpo = NULL, fim_em = now() WHERE s.estado = 'pendente' AND s.tipo <> 'crm.saiu'
     AND (s.ref_externa = (p.l).codigo OR s.ref_externa = ANY (v_codigos) OR rx_maria_telefone_sha(s.corpo #>> '{pessoa,telefone}') = ANY (SELECT rx_maria_telefone_sha(f) FROM unnest(rx_maria_telefone_formas(v_tel)) f));
  INSERT INTO maria_bloqueados (tipo, valor, motivo) SELECT 'ref', x, p_motivo FROM unnest(v_codigos || (p.l).codigo) x ON CONFLICT (tipo, valor) DO NOTHING;
  v_sha := rx_maria_telefone_sha(v_tel);
  IF v_sha IS NOT NULL THEN INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('telefone', v_sha, p_motivo) ON CONFLICT (tipo, valor) DO NOTHING; END IF;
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
  DELETE FROM maria_lead_eventos WHERE ref_externa = ANY (v_codigos);
  -- Leva as atividades e as anotações junto. As fontes de outro número que estavam nesta linha ficam soltas, e a rodada dá a elas o lead delas.
  DELETE FROM crm_leads WHERE id = p_id;
  INSERT INTO crm_saidas AS s (dia, motivo, n) VALUES (rx_central_hoje(), 'parou', 1) ON CONFLICT (dia, motivo) DO UPDATE SET n = s.n + 1;
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_crm_esquecer(bigint, text, text, text, text) IS 'A pessoa pediu para parar ou ser esquecida (sql/274, DEC-486; sql/276, DEC-487): apaga o lead, as atividades e o que ela deixou no site, só do número de quem pediu (com e sem o 9), bloqueia pelo código que não deixa ler o número e conta 1 em Perdidos. Quem tem conta segue as regras do contrato. Quem usa: o 46 e a Central ("Pediu para não chamar"). Não tem volta.';

CREATE OR REPLACE FUNCTION rx_crm_saiu_pela_maria(p_ref text, p_telefone text, p_motivo text) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE v_id bigint; n int := 0;
BEGIN
  IF rx_central_cfg('crm_maria') <> 'SIM' THEN RETURN 0; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_crm'));
  FOR v_id IN SELECT l.id FROM crm_leads l WHERE l.codigo = p_ref OR l.cliente_id = p_ref OR p_ref = ANY (SELECT substr(r, 3) FROM unnest(l.refs) r)
                OR l.chave = rx_lead_chave(p_telefone, NULL) LOOP
    IF rx_crm_esquecer(v_id, p_motivo, 'maria', p_ref, p_telefone) THEN n := n + 1; END IF;
  END LOOP;
  IF n > 0 THEN PERFORM rx_crm_sincronizar(); END IF;   -- quem dividia a linha volta já com a dela
  RETURN n;
END $$;

CREATE OR REPLACE FUNCTION rx_maria_ref_telefone(p_ref text) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE v text;
BEGIN
  SELECT c.telefone INTO v FROM cadastro c WHERE c.cliente_id = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  SELECT h.telefone INTO v FROM chat_pedidos h WHERE h.codigo = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  IF p_ref ~ '^\d{1,18}$' THEN
    SELECT d.telefone INTO v FROM pedidos_demonstracao d WHERE d.id::text = p_ref;
    IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  END IF;
  -- sql/274 (DEC-486): o código do CRM. (sql/276) O número com que a Maria registrou a pessoa vem antes do das fontes.
  IF p_ref ~ '^LEAD-\d{6,18}$' THEN
    SELECT COALESCE((p.l).telefone, p.telefone) INTO v FROM rx_crm_pessoas((SELECT l.id FROM crm_leads l WHERE l.codigo = p_ref)) p WHERE (p.l).codigo = p_ref;
    IF FOUND THEN RETURN COALESCE(v, ''); END IF;
    RETURN NULL;
  END IF;
  SELECT m.telefone INTO v FROM mini_teste m WHERE m.id::text = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  RETURN NULL;
END $$;

-- ============================================================ 2) a Política v43
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v43', 'aceitas', '["2026-12-v42", "2026-12-v43"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; as versões, cada uma no SQL dela: a v41 no sql/230, a v42 no sql/265, a v43 no sql/276, DEC-487, os contatos que a RXSync procura): a versão e as que as páginas ainda podem mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';

-- ============================================================ 3) ligar
UPDATE central_config SET valor = 'SIM', atualizado_em = now() WHERE chave IN ('crm_maria', 'crm_procurados') AND valor IS DISTINCT FROM 'SIM';

SELECT rx_leitura_liberar();
