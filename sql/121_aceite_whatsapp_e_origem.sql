-- sql/121: a caixa do WhatsApp nos três formulários do site, a UTM no cadastro e o cadastro parado que sai em 12 meses
-- (DEC-259; o passo 11 do plano da Maria, docs/planos/maria-funcionaria.md do marialuisa-sistema; Política v28).
-- O que é:
--   1) a caixa "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela." (desmarcada,
--      nunca obrigatória) gravada com a hora e o texto exato que a pessoa viu: no cadastro (aceite_whatsapp,
--      aceite_whatsapp_em, aceite_whatsapp_texto, como o aceite_novidades do sql/083), no mini teste e no pedido de
--      demonstração;
--   2) a campanha que trouxe a pessoa ao cadastro (utm_source, utm_medium, utm_campaign; a origem do clique tinha saído
--      com a prospecção, DEC-224) e a página de onde veio o pedido de demonstração (pedidos_demonstracao.origem); o mini
--      teste já guarda a página com os parâmetros (mini_teste.origem);
--   3) rx_mini_teste_criar com o aceite (um parâmetro novo, com padrão: a chamada antiga, de 8, continua valendo até o
--      40 novo ser publicado) e rx_central_pedido_gravar com o aceite e a origem;
--   4) o cadastro parado ("Lead sem aceite") sem contato há 12 meses tem os dados pessoais apagados todo dia, pelo 03
--      (a Política v28; a DEC-247 do marialuisa-sistema, resposta do Jean). APAGA DADO EM PRODUÇÃO: precisa do ok do
--      Jean antes do Merge.
-- Quem usa: workflows 20 (cadastro), 40 (mini teste), 41 (pedido de demonstração) e 03 (limpeza, rx_limpeza_prazos).
-- Pode rodar de novo: ADD COLUMN IF NOT EXISTS, DROP FUNCTION IF EXISTS e CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1 e 2) as colunas
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aceite_whatsapp text NOT NULL DEFAULT '';         -- SIM = marcou a caixa do WhatsApp (DEC-259)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aceite_whatsapp_em text NOT NULL DEFAULT '';      -- quando marcou (AAAA-MM-DD HH:MM:SS, Brasília)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aceite_whatsapp_texto text NOT NULL DEFAULT '';   -- o texto exato que a pessoa viu ao marcar
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS utm_source text NOT NULL DEFAULT '';              -- a campanha que trouxe a pessoa: a fonte (utm_source)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS utm_medium text NOT NULL DEFAULT '';              -- o meio (utm_medium)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS utm_campaign text NOT NULL DEFAULT '';            -- a campanha (utm_campaign; no link da Maria, a frente, DEC-254 do marialuisa-sistema)
COMMENT ON COLUMN cadastro.aceite_whatsapp IS 'SIM = aceitou que a RXSync fale com a pessoa pelo WhatsApp, inclusive pela assistente virtual (a caixa do cadastro, desmarcada, DEC-259, sql/121).';
COMMENT ON COLUMN cadastro.aceite_whatsapp_em IS 'Quando a pessoa marcou ou desmarcou a caixa do WhatsApp (AAAA-MM-DD HH:MM:SS, Brasília); vazio se o pedido nunca trouxe a caixa (sql/121).';
COMMENT ON COLUMN cadastro.aceite_whatsapp_texto IS 'O texto exato da caixa do WhatsApp que a pessoa marcou (o do servidor, nunca o do navegador); NAO quando desmarcou, porque o 20 não grava vazio por cima do que já veio (sql/121).';
COMMENT ON COLUMN cadastro.utm_source IS 'A fonte da campanha que trouxe a pessoa ao cadastro (utm_source do link), até 80 letras (sql/121).';
COMMENT ON COLUMN cadastro.utm_medium IS 'O meio da campanha (utm_medium do link), até 80 letras (sql/121).';
COMMENT ON COLUMN cadastro.utm_campaign IS 'A campanha (utm_campaign do link; no link da Maria, a frente do "bora trabalhar", DEC-254 do marialuisa-sistema), até 80 letras (sql/121).';

ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS aceite_whatsapp boolean NOT NULL DEFAULT false;  -- marcou a caixa do WhatsApp (DEC-259)
ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS aceite_whatsapp_em timestamptz;                  -- quando marcou
ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS aceite_whatsapp_texto text NOT NULL DEFAULT '';  -- o texto exato que a pessoa viu
COMMENT ON COLUMN mini_teste.aceite_whatsapp IS 'Marcou a caixa "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela." (DEC-259, sql/121).';
COMMENT ON COLUMN mini_teste.aceite_whatsapp_em IS 'Quando marcou a caixa do WhatsApp; vazio sem a caixa (sql/121).';
COMMENT ON COLUMN mini_teste.aceite_whatsapp_texto IS 'O texto exato da caixa que a pessoa viu ao marcar (sql/121).';

ALTER TABLE pedidos_demonstracao ADD COLUMN IF NOT EXISTS aceite_whatsapp boolean NOT NULL DEFAULT false;  -- marcou a caixa do WhatsApp (DEC-259)
ALTER TABLE pedidos_demonstracao ADD COLUMN IF NOT EXISTS aceite_whatsapp_em timestamptz;                  -- quando marcou
ALTER TABLE pedidos_demonstracao ADD COLUMN IF NOT EXISTS aceite_whatsapp_texto text NOT NULL DEFAULT '';  -- o texto exato que a pessoa viu
ALTER TABLE pedidos_demonstracao ADD COLUMN IF NOT EXISTS origem text NOT NULL DEFAULT '';                 -- a página de onde veio, com os parâmetros (utm)
COMMENT ON COLUMN pedidos_demonstracao.aceite_whatsapp IS 'Marcou a caixa "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela." (DEC-259, sql/121).';
COMMENT ON COLUMN pedidos_demonstracao.aceite_whatsapp_em IS 'Quando marcou a caixa do WhatsApp; vazio sem a caixa (sql/121).';
COMMENT ON COLUMN pedidos_demonstracao.aceite_whatsapp_texto IS 'O texto exato da caixa que a pessoa viu ao marcar (sql/121).';
COMMENT ON COLUMN pedidos_demonstracao.origem IS 'A página de onde veio o pedido, com os parâmetros da campanha (utm), até 300 letras (sql/121).';

-- ============================================================ 3) as funções do 40 e do 41
-- O 40 novo manda o aceite num nono parâmetro; com o padrão, a chamada de 8 (o 40 de antes da publicação) continua
-- valendo. A de 8 sai, para as duas não ficarem ambíguas.
DROP FUNCTION IF EXISTS rx_mini_teste_criar(text, text, text, jsonb, jsonb, jsonb, text, text);
CREATE OR REPLACE FUNCTION rx_mini_teste_criar(p_telefone text, p_clinica text, p_especialidade text, p_profissionais jsonb, p_config jsonb, p_agenda jsonb, p_origem text, p_ip text, p_aceite jsonb DEFAULT '{}'::jsonb)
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
                            aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto)
    VALUES (p_telefone, p_clinica, p_especialidade, p_profissionais, p_config, p_agenda, p_origem, v_hash,
            v_aceite, CASE WHEN v_aceite THEN now() END, CASE WHEN v_aceite THEN left(COALESCE(p_aceite->>'texto', ''), 300) ELSE '' END)
    RETURNING mini_teste.id INTO v_id;
  ELSIF v_total >= 300 THEN
    -- Teto de 300 testes em 24 horas: o primeiro pedido recusado do dia (horário de Brasília) manda o aviso interno (sql/024).
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('mini_teste_teto', (now() AT TIME ZONE 'America/Sao_Paulo')::date)
    ON CONFLICT DO NOTHING RETURNING true INTO v_teto;
  END IF;
  RETURN QUERY SELECT v_id::text, v_tel, v_ip, v_total, COALESCE(v_teto, false);
END $$;
COMMENT ON FUNCTION rx_mini_teste_criar(text, text, text, jsonb, jsonb, jsonb, text, text, jsonb) IS 'Workflow 40: cria o mini teste com os limites (3 por WhatsApp, 8 por IP, 300 por dia) e a caixa do WhatsApp (p_aceite: {aceite: SIM, texto}); sql/059, sql/110, sql/121 (DEC-259).';

CREATE OR REPLACE FUNCTION rx_central_pedido_gravar(p jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_aceite boolean := COALESCE(p->>'aceite_whatsapp', '') = 'SIM';
BEGIN
  IF (SELECT count(*) FROM pedidos_demonstracao WHERE criado_em > now() - interval '1 hour') >= 30 THEN RETURN false; END IF;
  INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, sistema_atual, plano_interesse,
                                    aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto, origem)
  VALUES (left(COALESCE(p->>'nome', ''), 120), left(COALESCE(p->>'clinica', ''), 120), left(lower(COALESCE(p->>'email', '')), 160),
          left(regexp_replace(COALESCE(p->>'telefone', ''), '\D', '', 'g'), 20), left(COALESCE(p->>'sistema_atual', ''), 60),
          left(COALESCE(p->>'plano_interesse', ''), 60),
          v_aceite, CASE WHEN v_aceite THEN now() END, CASE WHEN v_aceite THEN left(COALESCE(p->>'aceite_whatsapp_texto', ''), 300) ELSE '' END,
          left(COALESCE(p->>'origem', ''), 300));
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_central_pedido_gravar(jsonb) IS 'Workflow 41: guarda o pedido de demonstração (180 dias, no máximo 30 por hora), com a caixa do WhatsApp e a página de origem (sql/027, sql/121, DEC-259).';

-- ============================================================ 4) o cadastro parado há 12 meses
-- O "Lead sem aceite" (parou antes do aceite) sem mudança há 12 meses: os dados pessoais saem (os mesmos campos da
-- rotina dos 5 anos, rx_cadastro_campos_pessoais, mais a caixa do WhatsApp) e a linha fica "Dados apagados", com a data.
-- Só quem não aceitou os Termos (data_aceite vazia): não há prova de aceite a guardar. A linha sem data de mudança
-- (vazia ou fora de AAAA-MM-DD) fica, por segurança; o aviso ao aplicar diz quantas são.
CREATE OR REPLACE FUNCTION rx_cadastro_parado_doze_meses() RETURNS int LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_set text; n int;
BEGIN
  SELECT string_agg(format('%I = %L', k, ''), ', ') INTO v_set
    FROM unnest(rx_cadastro_campos_pessoais() || ARRAY['aceite_whatsapp', 'aceite_whatsapp_em', 'aceite_whatsapp_texto']) k;
  EXECUTE 'UPDATE cadastro c SET ' || v_set || ', status = ''Dados apagados'', expurgo_em = $2'
       || ' WHERE btrim(COALESCE(c.status, '''')) = ''Lead sem aceite'' AND upper(btrim(COALESCE(c.interna, ''''))) <> ''SIM'' AND btrim(COALESCE(c.data_aceite, '''')) = '''''
       || ' AND rx_data_segura(left(btrim(COALESCE(c.atualizado_em, '''')), 10)) <= $1 - interval ''12 months'''
    USING v_hoje, to_char(v_hoje, 'YYYY-MM-DD');
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_cadastro_parado_doze_meses() IS 'O cadastro parado ("Lead sem aceite", sem data de aceite, fora as internas) sem mudança há 12 meses: apaga os dados pessoais e marca "Dados apagados" (Política v28, DEC-259, sql/121). Chamada todo dia pela rx_limpeza_prazos (03).';

CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int; v_cad int; v_cham int; v_parado int;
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
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'cadastro_parado_12_meses', v_parado, 'chamados', v_cham);
END $$;
COMMENT ON FUNCTION rx_limpeza_prazos() IS 'Prazos do sistema que o workflow 03 apaga todo dia: exclusões do titular (5 anos), pedidos de envio das conversas (12 meses), mini teste (90 dias), cadastro 5 anos depois do fim, cadastro parado há 12 meses (sql/121) e chamados de "Precisam de você" (30 dias). sql/059, 062, 065, 067, 107 e 121.';

-- ============================================================ 5) o que o primeiro 03 vai apagar
-- Para o ok do Jean: quantos "Lead sem aceite" saem no primeiro 03 e quantos ficam por não terem data de mudança.
DO $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_sai int; v_sem int;
BEGIN
  SELECT count(*) FILTER (WHERE rx_data_segura(left(btrim(COALESCE(atualizado_em, '')), 10)) <= v_hoje - interval '12 months'),
         count(*) FILTER (WHERE rx_data_segura(left(btrim(COALESCE(atualizado_em, '')), 10)) IS NULL)
    INTO v_sai, v_sem
    FROM cadastro
   WHERE btrim(COALESCE(status, '')) = 'Lead sem aceite' AND upper(btrim(COALESCE(interna, ''))) <> 'SIM'
     AND btrim(COALESCE(data_aceite, '')) = '';
  RAISE NOTICE 'sql/121: % lead(s) sem aceite parados há 12 meses saem no próximo 03; % sem data de mudança ficam', v_sai, v_sem;
END $$;
