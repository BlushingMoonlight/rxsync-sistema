-- sql/105: os Termos v9 (DEC-219), que valem nas contratações novas desde já e, para quem já é cliente, 30 dias depois de
-- o Jean ligar a chave termos_v9 na Central (como a termos_v7 e a termos_v8).
-- O que é:
--   1) a chave termos_v9 (começa NAO; ligar é nível 3, digitando "Termos v9", com a senha de novo depois de 12 horas; grava
--      a data uma vez e não tem volta) e o gatilho que grava a data em estado_workflows ('termos', 'v9_ligada_em');
--   2) rx_termos_vigente_v8: a regra de hoje (a do sql/083), sem mudança, com outro nome;
--   3) rx_termos_vigente: a v9 entra nas contratações novas desde já; depois de ligada a termos_v9, vale para todos, com
--      30 dias para quem já é cliente. Conserto (DEC-219, com prova no teste 04_termos_v9_teste.sql): enquanto a chave de
--      uma versão nova não é ligada, a clínica que já contratou nessa versão nova (a v8 desde 01/11 e a v9 desde hoje) não
--      conseguia criar a senha do painel (a versão que a página manda não estava em 'aceitas') e, depois da data de
--      vigência da versão de quem já é cliente, ganhava o aceite tácito de uma versão mais velha que a que aceitou. Agora a
--      lista 'novas' (as versões mais novas que a vigente e que já valem nos contratos) entra em 'aceitas';
--   4) rx_painel_termos copiada do sql/050, com uma mudança: quem aceitou uma versão de 'novas' não fica pendente nem ganha
--      o aceite tácito de uma versão mais velha;
--   5) rx_central_termos_v9: a ação da Central que liga a chave (o workflow 04 manda para ela o "ligar_chave" da
--      termos_v9, como manda o da termos_v8 para a rx_central_extra).
-- Quem usa: workflows 04 (Central), 20 (contratação, aceitas_contrato) e 29 (painel: senha e Termos), pela
--   rx_termos_vigente e pela rx_painel_termos.
-- Pode rodar de novo: ON CONFLICT DO NOTHING, DROP TRIGGER IF EXISTS e CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a chave termos_v9
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('termos_v9', 'NAO', 'Termos de Uso v9 para quem já é cliente: ligue no dia em que mandar o e-mail às clínicas (os 30 dias contam desse dia). Depois de ligada, desligar não volta a versão anterior nem muda a data (sql/105)', 2, false)
ON CONFLICT (chave) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_termos_v9_data() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.chave = 'termos_v9' AND NEW.valor = 'SIM' THEN
    INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v9_ligada_em', jsonb_build_object('em', now())) ON CONFLICT (workflow, chave) DO NOTHING;
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_termos_v9_data() IS 'Gatilho da central_config (sql/105): ao ligar a termos_v9, grava a data da troca uma vez (estado_workflows termos/v9_ligada_em).';
DROP TRIGGER IF EXISTS central_config_termos_v9 ON central_config;
CREATE TRIGGER central_config_termos_v9 AFTER INSERT OR UPDATE OF valor ON central_config
  FOR EACH ROW WHEN (NEW.chave = 'termos_v9') EXECUTE FUNCTION rx_termos_v9_data();

-- ============================================================ 2) a regra de hoje, com outro nome
-- rx_termos_vigente_v8: o corpo da rx_termos_vigente do sql/083, sem mudança.
CREATE OR REPLACE FUNCTION rx_termos_vigente_v8() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; r jsonb;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
BEGIN
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v8_ligada_em';
  IF v_em IS NULL THEN
    r := rx_termos_vigente_v7();
    RETURN r || jsonb_build_object('aceitas_contrato', (r->'aceitas_contrato') || '["2026-11-v8"]'::jsonb);
  END IF;
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  RETURN jsonb_build_object('versao', '2026-11-v8',
    'aceitas', CASE WHEN v_hoje < v_desde THEN jsonb_build_array('2026-10-v7', '2026-11-v8') ELSE jsonb_build_array('2026-11-v8') END,
    'aceitas_contrato', jsonb_build_array('2026-11-v8'), 'recusadas_contrato', jsonb_build_array('2026-10-v6', '2026-10-v7'),
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente_v8() IS 'A regra dos Termos até a v8 (o corpo da rx_termos_vigente do sql/083, sem mudança; sql/105): a rx_termos_vigente parte dela enquanto a chave termos_v9 não for ligada.';

-- ============================================================ 3) a v9
CREATE OR REPLACE FUNCTION rx_termos_vigente() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; r jsonb; v_novas jsonb; v_antes jsonb;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
BEGIN
  r := rx_termos_vigente_v8();
  -- As versões mais novas que a vigente que já valem nos contratos novos: a v8 (se a termos_v8 não foi ligada) e a v9.
  v_novas := CASE WHEN r->>'versao' = '2026-11-v8' THEN '[]'::jsonb ELSE '["2026-11-v8"]'::jsonb END;
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v9_ligada_em';
  IF v_em IS NULL THEN
    v_novas := v_novas || '["2026-11-v9"]'::jsonb;
    RETURN r || jsonb_build_object('aceitas', (r->'aceitas') || v_novas, 'aceitas_contrato', (r->'aceitas_contrato') || '["2026-11-v9"]'::jsonb, 'novas', v_novas);
  END IF;
  -- Ligada: a v9 vale para todos; nos 30 dias, quem já é cliente pode estar em qualquer versão que valia antes da troca.
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  SELECT COALESCE(jsonb_agg(DISTINCT x), '[]'::jsonb) INTO v_antes FROM jsonb_array_elements_text((r->'aceitas') || v_novas) x;
  RETURN jsonb_build_object('versao', '2026-11-v9',
    'aceitas', CASE WHEN v_hoje < v_desde THEN v_antes || '["2026-11-v9"]'::jsonb ELSE '["2026-11-v9"]'::jsonb END,
    'aceitas_contrato', '["2026-11-v9"]'::jsonb, 'recusadas_contrato', '["2026-10-v6", "2026-10-v7", "2026-11-v8"]'::jsonb,
    'novas', '[]'::jsonb,
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente() IS 'Termos vigentes (sql/105): a regra até a v8 (rx_termos_vigente_v8) até a chave termos_v9 ser ligada, com a v9 nas contratações novas desde já; depois de ligada, a v9 para todos, com 30 dias para quem já é cliente. "novas": as versões mais novas que a vigente que já valem nos contratos; quem aceitou uma delas não fica pendente.';

-- ============================================================ 4) rx_painel_termos
-- Copiada do sql/050. Mudança (sql/105): quem aceitou (ou contratou em) uma versão de 'novas' não fica pendente nem ganha o
-- aceite tácito de uma versão mais velha.
CREATE OR REPLACE FUNCTION rx_painel_termos(p_cliente text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb := rx_termos_vigente(); v_versao text := v->>'versao';
        v_validas text[] := ARRAY[v->>'versao'] || ARRAY(SELECT jsonb_array_elements_text(COALESCE(v->'novas', '[]'::jsonb)));
BEGIN
  IF COALESCE(p_cliente, '') = '' THEN RETURN NULL; END IF;
  IF EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = p_cliente AND documento = 'termos' AND versao = ANY (v_validas))
     OR EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(COALESCE(versao_termos, '')) = ANY (v_validas)) THEN
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao);
  END IF;
  IF (now() AT TIME ZONE 'America/Sao_Paulo')::date >= (v->>'clientes_desde')::date THEN
    INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
    VALUES (p_cliente, 'termos', v_versao, 'uso_apos_vigencia', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 300));
    PERFORM rx_painel_registrar('termos_aceite_tacito', jsonb_build_object('versao', v_versao), NULL, p_cliente, left(COALESCE(p_ip, ''), 80), p_nav);
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao, 'tacito', true);
  END IF;
  RETURN jsonb_build_object('pendente', true, 'versao', v_versao, 'link', 'https://rxsync.com.br/termos/' || v_versao || '.html',
    'clientes_desde_texto', v->>'clientes_desde_texto');
END $$;
COMMENT ON FUNCTION rx_painel_termos(text, text, text) IS 'Os Termos do dono no painel (sql/050; sql/105: quem aceitou uma versão mais nova que a vigente não fica pendente nem ganha o aceite tácito de uma mais velha). Quem usa: rx_painel (termos_estado).';

-- ============================================================ 5) a ação da Central
-- Como a termos_v8 na rx_central_extra (sql/083): ligar é nível 3 ("Termos v9") e, com a última senha de mais de 12 horas,
-- pede a senha de novo; desligar é um toque e não volta a versão anterior nem muda a data.
CREATE OR REPLACE FUNCTION rx_central_termos_v9(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav); r jsonb;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF p_acao <> 'ligar_chave' OR d->>'chave' IS DISTINCT FROM 'termos_v9' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
  IF d->>'valor' = 'SIM' AND rx_central_cfg('termos_v9') <> 'SIM' THEN
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Toque em Confirmar para seguir.'));
    END IF;
    IF rx_texto_busca(COALESCE(d->>'confirmacao_nome', '')) <> rx_texto_busca('Termos v9') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v9).'));
    END IF;
    IF NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true, 'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
  END IF;
  r := jsonb_build_object('antes', rx_central_cfg('termos_v9'), 'depois', d->>'valor');
  UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'termos_v9';
  PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'termos_v9') || r, v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'termos_v9') || r, 'telegram', '🎚️ Central RXSync: chave "termos_v9" de ' || (r->>'antes') || ' para ' || (r->>'depois') || '.');
END $$;
COMMENT ON FUNCTION rx_central_termos_v9(text, text, jsonb, text, text) IS 'A chave termos_v9 na Central (sql/105, DEC-219): nível 3 ("Termos v9") para ligar, com a senha de novo depois de 12 horas. Quem usa: workflow 04 (o "ligar_chave" da termos_v9).';
