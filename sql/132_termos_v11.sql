-- sql/132: os Termos v11 (DEC-276), a versão única da DEC-262 (o que o plano da Maria chamava de v11 e v12, mais a saída
-- da retomada da DEC-272), que valem nas contratações novas desde já e, para quem já é cliente, 30 dias depois de o
-- Jean ligar a chave termos_v11 na Central (como a termos_v10, sql/115).
-- O que é:
--   1) a chave termos_v11 (começa NAO; ligar é nível 3, digitando "Termos v11", com a senha de novo depois de 12 horas;
--      grava a data uma vez e não tem volta) e o gatilho que grava a data em estado_workflows ('termos', 'v11_ligada_em');
--      a descrição da termos_v10 passa a dizer que ela não precisa ser ligada;
--   2) rx_termos_vigente_v10: a regra de hoje (a do sql/115), sem mudança, com outro nome;
--   3) rx_termos_vigente: a v11 entra nas contratações novas desde já e na lista 'novas'; depois de ligada a termos_v11, a
--      v11 vale para todos, com 30 dias para quem já é cliente, em qualquer versão que valia antes (a v10 não precisa
--      ser ligada antes);
--   4) rx_central_termos_v11: a ação da Central que liga a chave (o workflow 04 manda para ela o "ligar_chave" da
--      termos_v11, como manda o da termos_v10 para a rx_central_termos_v10).
-- Quem usa: workflows 04 (Central), 20 (contratação, aceitas_contrato) e 29 (painel: senha e Termos), pela
--   rx_termos_vigente e pela rx_painel_termos (que não muda).
-- Pode rodar de novo: ON CONFLICT DO NOTHING, DROP TRIGGER IF EXISTS e CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a chave termos_v11
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('termos_v11', 'NAO', 'Termos de Uso v11 para quem já é cliente: ligue no dia em que mandar o e-mail às clínicas (os 30 dias contam desse dia). Vale para quem está em qualquer versão anterior; a termos_v10 não precisa ser ligada antes. Depois de ligada, desligar não volta a versão anterior nem muda a data (sql/132)', 2, false)
ON CONFLICT (chave) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_termos_v11_data() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.chave = 'termos_v11' AND NEW.valor = 'SIM' THEN
    INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v11_ligada_em', jsonb_build_object('em', now())) ON CONFLICT (workflow, chave) DO NOTHING;
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_termos_v11_data() IS 'Gatilho da central_config (sql/132): ao ligar a termos_v11, grava a data da troca uma vez (estado_workflows termos/v11_ligada_em).';
DROP TRIGGER IF EXISTS central_config_termos_v11 ON central_config;
CREATE TRIGGER central_config_termos_v11 AFTER INSERT OR UPDATE OF valor ON central_config
  FOR EACH ROW WHEN (NEW.chave = 'termos_v11') EXECUTE FUNCTION rx_termos_v11_data();

UPDATE central_config SET descricao = 'Termos de Uso v10: não precisa ser ligada; use a termos_v11, que vale para quem está em qualquer versão anterior (DEC-276, sql/132)'
 WHERE chave = 'termos_v10';

-- ============================================================ 2) a regra de hoje, com outro nome
-- rx_termos_vigente_v10: o corpo da rx_termos_vigente do sql/115, sem mudança.
CREATE OR REPLACE FUNCTION rx_termos_vigente_v10() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; r jsonb; v_novas jsonb; v_antes jsonb;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
BEGIN
  r := rx_termos_vigente_v9();
  -- As versões mais novas que a vigente que já valem nos contratos novos: as da regra até a v9 e a v10.
  v_novas := COALESCE(r->'novas', '[]'::jsonb);
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v10_ligada_em';
  IF v_em IS NULL THEN
    RETURN r || jsonb_build_object('aceitas', (r->'aceitas') || '["2026-12-v10"]'::jsonb,
      'aceitas_contrato', (r->'aceitas_contrato') || '["2026-12-v10"]'::jsonb, 'novas', v_novas || '["2026-12-v10"]'::jsonb);
  END IF;
  -- Ligada: a v10 vale para todos; nos 30 dias, quem já é cliente pode estar em qualquer versão que valia antes da troca.
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  SELECT COALESCE(jsonb_agg(DISTINCT x), '[]'::jsonb) INTO v_antes FROM jsonb_array_elements_text((r->'aceitas') || v_novas) x;
  RETURN jsonb_build_object('versao', '2026-12-v10',
    'aceitas', CASE WHEN v_hoje < v_desde THEN v_antes || '["2026-12-v10"]'::jsonb ELSE '["2026-12-v10"]'::jsonb END,
    'aceitas_contrato', '["2026-12-v10"]'::jsonb, 'recusadas_contrato', '["2026-10-v6", "2026-10-v7", "2026-11-v8", "2026-11-v9"]'::jsonb,
    'novas', '[]'::jsonb,
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente_v10() IS 'A regra dos Termos até a v10 (o corpo da rx_termos_vigente do sql/115, sem mudança; sql/132): a rx_termos_vigente parte dela enquanto a chave termos_v11 não for ligada.';

-- ============================================================ 3) a v11
CREATE OR REPLACE FUNCTION rx_termos_vigente() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; r jsonb; v_novas jsonb; v_antes jsonb;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
BEGIN
  r := rx_termos_vigente_v10();
  -- As versões mais novas que a vigente que já valem nos contratos novos: as da regra até a v10 e a v11.
  v_novas := COALESCE(r->'novas', '[]'::jsonb);
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v11_ligada_em';
  IF v_em IS NULL THEN
    RETURN r || jsonb_build_object('aceitas', (r->'aceitas') || '["2026-12-v11"]'::jsonb,
      'aceitas_contrato', (r->'aceitas_contrato') || '["2026-12-v11"]'::jsonb, 'novas', v_novas || '["2026-12-v11"]'::jsonb);
  END IF;
  -- Ligada: a v11 vale para todos; nos 30 dias, quem já é cliente pode estar em qualquer versão que valia antes da troca.
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  SELECT COALESCE(jsonb_agg(DISTINCT x), '[]'::jsonb) INTO v_antes FROM jsonb_array_elements_text((r->'aceitas') || v_novas) x;
  RETURN jsonb_build_object('versao', '2026-12-v11',
    'aceitas', CASE WHEN v_hoje < v_desde THEN v_antes || '["2026-12-v11"]'::jsonb ELSE '["2026-12-v11"]'::jsonb END,
    'aceitas_contrato', '["2026-12-v11"]'::jsonb, 'recusadas_contrato', '["2026-10-v6", "2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10"]'::jsonb,
    'novas', '[]'::jsonb,
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente() IS 'Termos vigentes (sql/132): a regra até a v10 (rx_termos_vigente_v10) até a chave termos_v11 ser ligada, com a v11 nas contratações novas desde já; depois de ligada, a v11 para todos, com 30 dias para quem já é cliente. "novas": as versões mais novas que a vigente que já valem nos contratos; quem aceitou uma delas não fica pendente.';

-- ============================================================ 4) a ação da Central
-- Como a termos_v10 (sql/115): ligar é nível 3 ("Termos v11") e, com a última senha de mais de 12 horas, pede a senha
-- de novo; desligar é um toque e não volta a versão anterior nem muda a data.
CREATE OR REPLACE FUNCTION rx_central_termos_v11(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav); r jsonb;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF p_acao <> 'ligar_chave' OR d->>'chave' IS DISTINCT FROM 'termos_v11' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
  IF d->>'valor' = 'SIM' AND rx_central_cfg('termos_v11') <> 'SIM' THEN
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Toque em Confirmar para seguir.'));
    END IF;
    IF rx_texto_busca(COALESCE(d->>'confirmacao_nome', '')) <> rx_texto_busca('Termos v11') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v11).'));
    END IF;
    IF NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true, 'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
  END IF;
  r := jsonb_build_object('antes', rx_central_cfg('termos_v11'), 'depois', d->>'valor');
  UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'termos_v11';
  PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'termos_v11') || r, v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'termos_v11') || r, 'aviso_equipe', '🎚️ Central RXSync: chave "termos_v11" de ' || (r->>'antes') || ' para ' || (r->>'depois') || '.');
END $$;
COMMENT ON FUNCTION rx_central_termos_v11(text, text, jsonb, text, text) IS 'A chave termos_v11 na Central (sql/132, DEC-276): nível 3 ("Termos v11") para ligar, com a senha de novo depois de 12 horas. Quem usa: workflow 04 (o "ligar_chave" da termos_v11).';
