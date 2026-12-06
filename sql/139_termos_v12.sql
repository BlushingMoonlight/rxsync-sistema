-- sql/139: os Termos v12 (DEC-286, a resposta do Jean à Q-CP3-10), que descrevem o contratar do cadastro progressivo
-- (a conta pelo código no e-mail, sem CPF nem CNPJ, com o aceite único; um teste por WhatsApp; o painel também só com um
-- código no e-mail). Valem nas contratações novas desde já e, para quem já é cliente, 30 dias depois de o Jean ligar a
-- chave termos_v12 na Central (como a termos_v11, sql/132).
-- O que é:
--   1) a chave termos_v12 (começa NAO; ligar é nível 3, digitando "Termos v12", com a senha de novo depois de 12 horas;
--      grava a data uma vez e não tem volta) e o gatilho que grava a data em estado_workflows ('termos', 'v12_ligada_em');
--      a descrição da termos_v11 passa a dizer que ela não precisa ser ligada;
--   2) rx_termos_vigente_v11: a regra de hoje (a do sql/132), sem mudança, com outro nome;
--   3) rx_termos_vigente: a v12 entra nas contratações novas desde já e na lista 'novas'; depois de ligada a termos_v12, a
--      v12 vale para todos, com 30 dias para quem já é cliente, em qualquer versão que valia antes (a v11 não precisa
--      ser ligada antes);
--   4) rx_central_termos_v12: a ação da Central que liga a chave (o workflow 04 manda para ela o "ligar_chave" da
--      termos_v12, como manda o da termos_v11 para a rx_central_termos_v11).
-- Quem usa: workflows 04 (Central), 20 (contratação e criar a conta, aceitas_contrato, pela rx_conta_pedir) e 29 (painel:
--   senha e Termos), pela rx_termos_vigente e pela rx_painel_termos (que não muda).
-- Pode rodar de novo: ON CONFLICT DO NOTHING, DROP TRIGGER IF EXISTS e CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a chave termos_v12
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('termos_v12', 'NAO', 'Termos de Uso v12 para quem já é cliente: ligue no dia em que mandar o e-mail às clínicas (os 30 dias contam desse dia). Vale para quem está em qualquer versão anterior; a termos_v11 não precisa ser ligada antes. Depois de ligada, desligar não volta a versão anterior nem muda a data (sql/139)', 2, false)
ON CONFLICT (chave) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_termos_v12_data() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.chave = 'termos_v12' AND NEW.valor = 'SIM' THEN
    INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v12_ligada_em', jsonb_build_object('em', now())) ON CONFLICT (workflow, chave) DO NOTHING;
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_termos_v12_data() IS 'Gatilho da central_config (sql/139): ao ligar a termos_v12, grava a data da troca uma vez (estado_workflows termos/v12_ligada_em).';
DROP TRIGGER IF EXISTS central_config_termos_v12 ON central_config;
CREATE TRIGGER central_config_termos_v12 AFTER INSERT OR UPDATE OF valor ON central_config
  FOR EACH ROW WHEN (NEW.chave = 'termos_v12') EXECUTE FUNCTION rx_termos_v12_data();

UPDATE central_config SET descricao = 'Termos de Uso v11: não precisa ser ligada; use a termos_v12, que vale para quem está em qualquer versão anterior (DEC-286, sql/139)'
 WHERE chave = 'termos_v11';

-- ============================================================ 2) a regra de hoje, com outro nome
-- rx_termos_vigente_v11: o corpo da rx_termos_vigente do sql/132, sem mudança.
CREATE OR REPLACE FUNCTION rx_termos_vigente_v11() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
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
COMMENT ON FUNCTION rx_termos_vigente_v11() IS 'A regra dos Termos até a v11 (o corpo da rx_termos_vigente do sql/132, sem mudança; sql/139): a rx_termos_vigente parte dela enquanto a chave termos_v12 não for ligada.';

-- ============================================================ 3) a v12
CREATE OR REPLACE FUNCTION rx_termos_vigente() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; r jsonb; v_novas jsonb; v_antes jsonb;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
BEGIN
  r := rx_termos_vigente_v11();
  -- As versões mais novas que a vigente que já valem nos contratos novos: as da regra até a v11 e a v12.
  v_novas := COALESCE(r->'novas', '[]'::jsonb);
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v12_ligada_em';
  IF v_em IS NULL THEN
    RETURN r || jsonb_build_object('aceitas', (r->'aceitas') || '["2026-12-v12"]'::jsonb,
      'aceitas_contrato', (r->'aceitas_contrato') || '["2026-12-v12"]'::jsonb, 'novas', v_novas || '["2026-12-v12"]'::jsonb);
  END IF;
  -- Ligada: a v12 vale para todos; nos 30 dias, quem já é cliente pode estar em qualquer versão que valia antes da troca.
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  SELECT COALESCE(jsonb_agg(DISTINCT x), '[]'::jsonb) INTO v_antes FROM jsonb_array_elements_text((r->'aceitas') || v_novas) x;
  RETURN jsonb_build_object('versao', '2026-12-v12',
    'aceitas', CASE WHEN v_hoje < v_desde THEN v_antes || '["2026-12-v12"]'::jsonb ELSE '["2026-12-v12"]'::jsonb END,
    'aceitas_contrato', '["2026-12-v12"]'::jsonb, 'recusadas_contrato', '["2026-10-v6", "2026-10-v7", "2026-11-v8", "2026-11-v9", "2026-12-v10", "2026-12-v11"]'::jsonb,
    'novas', '[]'::jsonb,
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente() IS 'Termos vigentes (sql/139): a regra até a v11 (rx_termos_vigente_v11) até a chave termos_v12 ser ligada, com a v12 nas contratações novas desde já; depois de ligada, a v12 para todos, com 30 dias para quem já é cliente. "novas": as versões mais novas que a vigente que já valem nos contratos; quem aceitou uma delas não fica pendente.';

-- ============================================================ 4) a ação da Central
-- Como a termos_v11 (sql/132): ligar é nível 3 ("Termos v12") e, com a última senha de mais de 12 horas, pede a senha
-- de novo; desligar é um toque e não volta a versão anterior nem muda a data.
CREATE OR REPLACE FUNCTION rx_central_termos_v12(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav); r jsonb;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF p_acao <> 'ligar_chave' OR d->>'chave' IS DISTINCT FROM 'termos_v12' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
  IF d->>'valor' = 'SIM' AND rx_central_cfg('termos_v12') <> 'SIM' THEN
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Toque em Confirmar para seguir.'));
    END IF;
    IF rx_texto_busca(COALESCE(d->>'confirmacao_nome', '')) <> rx_texto_busca('Termos v12') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v12).'));
    END IF;
    IF NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true, 'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
  END IF;
  r := jsonb_build_object('antes', rx_central_cfg('termos_v12'), 'depois', d->>'valor');
  UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'termos_v12';
  PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'termos_v12') || r, v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'termos_v12') || r, 'aviso_equipe', '🎚️ Central RXSync: chave "termos_v12" de ' || (r->>'antes') || ' para ' || (r->>'depois') || '.');
END $$;
COMMENT ON FUNCTION rx_central_termos_v12(text, text, jsonb, text, text) IS 'A chave termos_v12 na Central (sql/139, DEC-286): nível 3 ("Termos v12") para ligar, com a senha de novo depois de 12 horas. Quem usa: workflow 04 (o "ligar_chave" da termos_v12).';
