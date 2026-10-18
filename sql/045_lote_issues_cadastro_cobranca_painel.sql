-- RXSync: lote de Issues de 18/10/2026 (#72, #71 e #102).
-- O que é:
--   1) rx_cadastro_novo (#72): o código da clínica nova (CLI-NNN) passa a ser escolhido no banco, com a trava
--      pg_advisory_xact_lock: dois cadastros ao mesmo tempo esperam um pelo outro e recebem códigos diferentes. O INSERT
--      nunca sobrescreve (ON CONFLICT DO NOTHING). Se outro pedido com o mesmo e-mail acabou de criar a linha, devolve a
--      linha que já existe, sem gravar nada;
--   2) rx_cobrar_agora_pode (#71): o /cobrar-agora (workflow 30) só antecipa a cobrança de uma clínica que aceitou há
--      até 15 minutos (aceite da contratação) ou que pediu para pagar o teste pelo painel há até 15 minutos;
--   3) rx_painel_acao (#102): cada ação do painel (workflows 24, 12, 23 e 32) entra no painel_registro (sql/042, guardado
--      12 meses e limpo todo dia pelo workflow 03), com a clínica, a pessoa (quando entrou com e-mail e senha), por onde
--      veio (sessão, link antigo, assistente do dono ou API), o IP e o navegador. Só o nome da ação: nada do que foi
--      visto ou digitado, nenhum dado de paciente.
-- Quem usa: workflow 20 (rx_cadastro_novo), workflow 30 (rx_cobrar_agora_pode), workflows 24, 12, 23 e 32 (rx_painel_acao).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE FUNCTION; não cria tabela nem muda dado.
SET client_min_messages = warning;

-- 1) Clínica nova pelo cadastro do site (lead ou aceite sem linha anterior). Devolve {cliente_id, criado}.
CREATE OR REPLACE FUNCTION rx_cadastro_novo(p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_email text; v_id text; n int; nomes text; valores text;
BEGIN
  IF p_dados IS NULL OR jsonb_typeof(p_dados) <> 'object' THEN RAISE EXCEPTION 'rx_cadastro_novo: dados vazios'; END IF;
  -- Uma clínica nova por vez (a trava solta sozinha no fim da transação).
  PERFORM pg_advisory_xact_lock(hashtext('rx_cadastro_novo'));
  v_email := lower(btrim(rx_texto(p_dados -> 'email')));
  IF v_email <> '' THEN
    SELECT cliente_id INTO v_id FROM cadastro WHERE lower(btrim(email)) = v_email ORDER BY row_number LIMIT 1;
    IF FOUND THEN RETURN jsonb_build_object('cliente_id', v_id, 'criado', false); END IF;
  END IF;
  SELECT COALESCE(max((substring(cliente_id FROM 'CLI-(\d+)'))::int), 0) + 1 INTO n FROM cadastro WHERE cliente_id ~ 'CLI-\d+';
  v_id := 'CLI-' || lpad(n::text, 3, '0');
  SELECT string_agg(format('%I', e.k), ', '), string_agg(format('%L', rx_texto(e.v)), ', ')
    INTO nomes, valores
    FROM jsonb_each(p_dados - 'cliente_id' - 'row_number') e(k, v)
   WHERE e.k IN (SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'cadastro');
  EXECUTE format('INSERT INTO cadastro (cliente_id%s) VALUES (%L%s) ON CONFLICT (cliente_id) DO NOTHING',
                 CASE WHEN nomes IS NULL THEN '' ELSE ', ' || nomes END, v_id, CASE WHEN valores IS NULL THEN '' ELSE ', ' || valores END);
  GET DIAGNOSTICS n = ROW_COUNT;
  IF n = 0 THEN RAISE EXCEPTION 'rx_cadastro_novo: o código % já existe', v_id; END IF;
  RETURN jsonb_build_object('cliente_id', v_id, 'criado', true);
END $$;

-- 2) /cobrar-agora: a clínica aceitou a contratação há até 15 minutos (data_aceite, "dd/mm/aaaa, hh:mm:ss" no horário de
--    Brasília, com o aceite dos termos) ou pediu para pagar o teste pelo painel há até 15 minutos (trial_aviso
--    "painel <data ISO>", gravado pelo workflow 24 logo antes de chamar o 30). Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_cobrar_agora_pode(p_cliente text) RETURNS boolean LANGUAGE plpgsql STABLE AS $$
DECLARE c record; v_aceite timestamptz; v_painel timestamptz;
BEGIN
  IF COALESCE(btrim(p_cliente), '') = '' THEN RETURN false; END IF;
  SELECT x.data_aceite, x._aceite_termos, x.trial_aviso INTO c FROM cadastro x WHERE x.cliente_id = btrim(p_cliente) ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN false; END IF;
  IF upper(btrim(COALESCE(c._aceite_termos, ''))) = 'SIM' AND COALESCE(c.data_aceite, '') ~ '^\d{1,2}/\d{1,2}/\d{4},?\s+\d{1,2}:\d{2}' THEN
    v_aceite := (to_timestamp(regexp_replace(c.data_aceite, '^(\d{1,2})/(\d{1,2})/(\d{4}),?\s+(\d{1,2}):(\d{2}).*$', '\3-\2-\1 \4:\5'),
                              'YYYY-MM-DD HH24:MI')::timestamp) AT TIME ZONE 'America/Sao_Paulo';
    IF v_aceite BETWEEN now() - interval '15 minutes' AND now() + interval '1 minute' THEN RETURN true; END IF;
  END IF;
  IF COALESCE(c.trial_aviso, '') ~ '^painel \d{4}-\d{2}-\d{2}T\d{2}:\d{2}' THEN
    v_painel := substring(c.trial_aviso FROM 8)::timestamptz;
    IF v_painel BETWEEN now() - interval '15 minutes' AND now() + interval '1 minute' THEN RETURN true; END IF;
  END IF;
  RETURN false;
EXCEPTION WHEN others THEN
  RETURN false;
END $$;

-- 3) Ação do painel no registro (12 meses). p_acao vem da lista fechada de cada workflow; p_via: sessao, link,
--    assistente ou api. A pessoa sai da sessão (quando há); com o link antigo, fica só a clínica. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_painel_acao(p_cliente text, p_sessao text, p_acao text, p_via text, p_ip text, p_nav text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_usuario bigint;
BEGIN
  IF COALESCE(btrim(p_cliente), '') = '' OR COALESCE(p_acao, '') !~ '^[a-z_]{1,40}$' THEN RETURN; END IF;
  IF COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN
    SELECT s.usuario_id INTO v_usuario FROM painel_sessoes s WHERE s.token_hash = rx_central_sha(p_sessao) AND s.cliente_id = btrim(p_cliente);
  END IF;
  PERFORM rx_painel_registrar('acao',
    jsonb_build_object('acao', p_acao, 'via', CASE WHEN p_via IN ('sessao', 'link', 'assistente', 'api') THEN p_via ELSE 'link' END),
    v_usuario, btrim(p_cliente), p_ip, p_nav);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_painel_acao: %', SQLERRM;
END $$;
