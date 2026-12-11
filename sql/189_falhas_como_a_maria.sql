SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/189 · A falha avisa como a da Maria: uma vez, a cada 6 horas se continua, e "Voltou a funcionar" (DEC-346).
-- O que é: a decisão do Jean de 11/12/2026, 17h29 (padronizar do jeito simples; a Q-151 do marialuisa-sistema), pelo
--   molde da Maria (DEC-162 e DEC-402 de lá, o sql/001 e o sql/038 dela). Aqui:
--     1) central_falhas_estado: uma linha por falha (workflow e tipo do erro) enquanto ela está aberta, com as vezes, o
--        último aviso e quando se deu por resolvida. A central_falhas segue como o registro de cada vez (a Saúde do
--        sistema e o Hoje contam por ela, sem mudança);
--     2) rx_central_falha_registrar: o 01 grava a vez (a mesma linha da rx_central_falha_gravar) e diz se a falha é
--        nova; só a nova vai ao 02 (a Central e o e-mail);
--     3) rx_central_falhas_vigiar: o 01, de hora em hora, dá por resolvida a que não se repete há 6 horas ("Voltou a
--        funcionar") e avisa de novo a que se repetiu depois do último aviso, feito há 6 horas ou mais ("A falha
--        continua", com as vezes). A do próprio 02 fecha e continua em silêncio (DEC-402 da Maria);
--     4) central_avisos.falha_id e a rx_central_aviso_gravar com 5 argumentos: o aviso sabe de que falha é;
--     5) rx_central_extra (a do sql/142): o avisos_ver devolve o estado ("aberta" ou "resolvida") e as vezes da falha.
-- Os limites têm 5 minutos de folga (5 h 55 min), porque a rodada de hora em hora pode começar um pouco antes da hora.
-- O limite, escrito: num workflow que roda uma vez por dia, "não se repete há 6 horas" pode ser só porque ele não rodou.
-- Quem usa: o workflow 01 (registrar e vigiar), o 02 (gravar o aviso com a falha) e o 04 (avisos_ver, a Central).
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================

-- ============================================================ 1) uma linha por falha
CREATE TABLE IF NOT EXISTS central_falhas_estado (
  id            bigserial   PRIMARY KEY,                   -- número da falha (vai no aviso da Central, central_avisos.falha_id)
  workflow      text        NOT NULL DEFAULT '',           -- nome do workflow que falhou
  tipo          text        NOT NULL DEFAULT 'erro',       -- só o tipo do erro (ex.: NodeApiError · HTTP 409), nunca a mensagem (DEC-056)
  no            text        NOT NULL DEFAULT '',           -- o nó da primeira vez
  primeira_em   timestamptz NOT NULL DEFAULT now(),        -- quando abriu (o aviso de falha nova)
  ultima_em     timestamptz NOT NULL DEFAULT now(),        -- a última vez que se repetiu
  vezes         int         NOT NULL DEFAULT 1,            -- quantas vezes desde que abriu
  avisada_em    timestamptz,                               -- o último "A falha continua" (vazio = só o da primeira vez)
  resolvida_em  timestamptz                                -- quando se deu por resolvida sozinha (6 horas sem repetir); vazio = aberta
);
CREATE UNIQUE INDEX IF NOT EXISTS central_falhas_estado_aberta ON central_falhas_estado (workflow, tipo) WHERE resolvida_em IS NULL;
COMMENT ON TABLE central_falhas_estado IS 'Uma linha por falha de workflow (workflow e tipo), aberta até 6 horas sem repetir (DEC-346, sql/189). Sem a mensagem de erro.';
COMMENT ON COLUMN central_falhas_estado.id IS 'Número da falha; o aviso da Central guarda em central_avisos.falha_id.';
COMMENT ON COLUMN central_falhas_estado.workflow IS 'Nome do workflow que falhou.';
COMMENT ON COLUMN central_falhas_estado.tipo IS 'Só o tipo do erro, com o código HTTP quando há (N-60); nunca a mensagem.';
COMMENT ON COLUMN central_falhas_estado.no IS 'O nó da primeira vez.';
COMMENT ON COLUMN central_falhas_estado.primeira_em IS 'Quando a falha abriu.';
COMMENT ON COLUMN central_falhas_estado.ultima_em IS 'A última vez que ela se repetiu.';
COMMENT ON COLUMN central_falhas_estado.vezes IS 'Quantas vezes desde que abriu.';
COMMENT ON COLUMN central_falhas_estado.avisada_em IS 'O último aviso "A falha continua" (vazio = só o da primeira vez, em primeira_em).';
COMMENT ON COLUMN central_falhas_estado.resolvida_em IS 'Quando se deu por resolvida sozinha (6 horas sem repetir); vazio = aberta.';

ALTER TABLE central_avisos ADD COLUMN IF NOT EXISTS falha_id bigint;
COMMENT ON COLUMN central_avisos.falha_id IS 'A falha deste aviso (central_falhas_estado.id), nos avisos de Falhas do 01; vazio nos outros (sql/189).';

-- ============================================================ 2) o 01 grava a vez e diz se a falha é nova
CREATE OR REPLACE FUNCTION rx_central_falha_registrar(p_workflow text, p_no text, p_execucao text, p_tipo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_wf text := left(COALESCE(p_workflow, ''), 120); v_tipo text := left(COALESCE(NULLIF(trim(p_tipo), ''), 'erro'), 80);
        v_id bigint; v_nova boolean;
BEGIN
  INSERT INTO central_falhas (workflow, no, execucao_id) VALUES (v_wf, left(COALESCE(p_no, ''), 120), left(COALESCE(p_execucao, ''), 40));
  INSERT INTO central_falhas_estado (workflow, tipo, no) VALUES (v_wf, v_tipo, left(COALESCE(p_no, ''), 120))
  ON CONFLICT (workflow, tipo) WHERE resolvida_em IS NULL
  DO UPDATE SET vezes = central_falhas_estado.vezes + 1, ultima_em = now()
  RETURNING id, (xmax = 0) INTO v_id, v_nova;
  RETURN jsonb_build_object('id', v_id, 'nova', v_nova);
END $$;
COMMENT ON FUNCTION rx_central_falha_registrar(text, text, text, text) IS 'Workflow 01: grava a vez em central_falhas e a falha em central_falhas_estado; diz se ela abriu agora (nova), para avisar uma vez só (DEC-346, sql/189).';

-- ============================================================ 3) o 01, de hora em hora
CREATE OR REPLACE FUNCTION rx_central_falhas_vigiar() RETURNS TABLE (evento text, falha_id bigint, workflow text, tipo text, vezes int)
LANGUAGE plpgsql AS $$
DECLARE f record;
BEGIN
  -- A que não se repete há 6 horas voltou a funcionar.
  FOR f IN UPDATE central_falhas_estado e SET resolvida_em = now()
           WHERE e.resolvida_em IS NULL AND e.ultima_em <= now() - interval '5 hours 55 minutes'
           RETURNING e.id, e.workflow, e.tipo, e.vezes LOOP
    IF f.workflow NOT LIKE '02 - %' THEN
      evento := 'falha_voltou'; falha_id := f.id; workflow := f.workflow; tipo := f.tipo; vezes := f.vezes; RETURN NEXT;
    END IF;
  END LOOP;
  -- A que se repetiu depois do último aviso, feito há 6 horas ou mais, continua.
  FOR f IN UPDATE central_falhas_estado e SET avisada_em = now()
           WHERE e.resolvida_em IS NULL AND e.ultima_em > COALESCE(e.avisada_em, e.primeira_em)
             AND COALESCE(e.avisada_em, e.primeira_em) <= now() - interval '5 hours 55 minutes'
           RETURNING e.id, e.workflow, e.tipo, e.vezes LOOP
    IF f.workflow NOT LIKE '02 - %' THEN
      evento := 'falha_continua'; falha_id := f.id; workflow := f.workflow; tipo := f.tipo; vezes := f.vezes; RETURN NEXT;
    END IF;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_central_falhas_vigiar() IS 'Workflow 01, de hora em hora: a falha que voltou a funcionar (6 horas sem repetir) e a que continua (a cada 6 horas); a do 02 fecha em silêncio (DEC-346, sql/189).';

-- ============================================================ 4) o aviso com a falha
CREATE OR REPLACE FUNCTION rx_central_aviso_gravar(p_categoria text, p_tipo text, p_cliente text, p_texto text, p_falha text) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v_id bigint := rx_central_aviso_gravar(p_categoria, p_tipo, p_cliente, p_texto);
BEGIN
  IF COALESCE(p_falha, '') ~ '^\d{1,18}$' THEN
    UPDATE central_avisos SET falha_id = p_falha::bigint WHERE id = v_id AND EXISTS (SELECT 1 FROM central_falhas_estado f WHERE f.id = p_falha::bigint);
  END IF;
  RETURN v_id;
END $$;
COMMENT ON FUNCTION rx_central_aviso_gravar(text, text, text, text, text) IS 'Grava um aviso na Central (a de 4 argumentos) e, nos de Falhas, o número da falha (DEC-346, sql/189). Quem usa: workflow 02.';

-- ============================================================ 5) a Central: o estado da falha em Avisos › Falhas
CREATE OR REPLACE FUNCTION public.rx_central_extra(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        a central_acesso; r jsonb; seg bytea; v_b32 text; v_cods text[] := '{}'; v_c text; i int; n int; ep text := COALESCE(d->>'endpoint', '');
        v_cats text[] := ARRAY['vendas', 'clientes', 'financeiro', 'alertas', 'suporte', 'painel', 'sistema', 'entradas', 'falhas'];   -- sql/114 (DEC-229): sem o assunto avx
BEGIN
  -- O aparelho pergunta o que há de novo (o service worker, sem sessão): só com a chave da inscrição; só números.
  IF p_acao = 'push_resumo' THEN
    IF NOT EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep AND chave_hash = rx_central_sha(COALESCE(d->>'chave', ''))) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL AND recebido_em > now() - interval '7 days'),
      'por_assunto', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos
                       WHERE lido_em IS NULL AND recebido_em > now() - interval '1 day' GROUP BY 1) t)));
  END IF;
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  -- ---- a central de avisos (DEC-179)
  IF p_acao = 'avisos_ver' THEN
    IF rx_central_cfg('tela_avisos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_avisos', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', x.id, 'recebido_em', x.recebido_em, 'categoria', x.categoria, 'tipo', x.tipo,
                   'cliente_id', x.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = x.cliente_id LIMIT 1),
                   'texto', x.texto, 'lido', x.lido_em IS NOT NULL,
                   -- sql/189 (DEC-346): o estado da falha em palavra na tela ("aberta" ou "resolvida"); vazio nos outros avisos.
                   'estado', (SELECT CASE WHEN f.resolvida_em IS NULL THEN 'aberta' ELSE 'resolvida' END FROM central_falhas_estado f WHERE f.id = x.falha_id),
                   'vezes', (SELECT f.vezes FROM central_falhas_estado f WHERE f.id = x.falha_id)) ORDER BY x.recebido_em DESC), '[]')
                 FROM (SELECT * FROM central_avisos
                        WHERE (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria')
                          AND (COALESCE((d->>'nao_lidos')::boolean, false) IS FALSE OR lido_em IS NULL)
                          AND (COALESCE(d->>'busca', '') = '' OR rx_texto_busca(texto || ' ' || tipo) LIKE '%' || rx_texto_busca(d->>'busca') || '%')
                        ORDER BY recebido_em DESC LIMIT 300) x),
      'nao_lidos', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos WHERE lido_em IS NULL GROUP BY 1) t),
      'total_nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL)));
  ELSIF p_acao = 'avisos_lidos' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL
       AND (jsonb_typeof(d->'ids') IS DISTINCT FROM 'array' OR id IN (SELECT x::bigint FROM jsonb_array_elements_text(d->'ids') x WHERE x ~ '^\d{1,18}$'))
       AND (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria');
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'marcados', n));
  ELSIF p_acao = 'aviso_apagar' THEN
    DELETE FROM central_avisos WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', n = 1, 'mensagem', CASE WHEN n = 1 THEN 'Aviso apagado.' ELSE 'Aviso não encontrado.' END));
  ELSIF p_acao = 'avisos_apagar_lidos' THEN
    r := rx_central_conferir_nivel('avisos_apagar_lidos', d, 2);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    DELETE FROM central_avisos WHERE lido_em IS NOT NULL;
    GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM rx_central_registrar('avisos_apagados', jsonb_build_object('quantos', n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'apagados', n, 'mensagem', n || CASE WHEN n = 1 THEN ' aviso apagado.' ELSE ' avisos apagados.' END));
  ELSIF p_acao = 'aviso_teste' THEN
    -- "Mandar alerta de teste": o 04 manda ao 02 como um alerta de verdade (Central, notificação e e-mail dos urgentes).
    PERFORM rx_central_registrar('aviso_teste', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Alerta de teste enviado. Ele chega em Avisos, como notificação e por e-mail.'),
      'aviso_categoria', 'alertas', 'aviso_equipe', '🧪 Alerta de teste da Central (pedido em ' || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') || '). Pode apagar.');

  -- ---- o app autenticador saiu (DEC-186): o código de entrada vai para o e-mail de cadastro.
  ELSIF p_acao IN ('totp_estado', 'totp_iniciar', 'totp_codigos_novos', 'totp_ativar') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'ativo', false,
      'mensagem', 'A Central não usa mais app autenticador: o código de entrada chega no e-mail de cadastro.'));
  ELSE
    -- ---- notificações no aparelho (DEC-181)
    IF p_acao = 'push_chave' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', rx_central_cfg('push_vapid_publica') <> '', 'publica', rx_central_cfg('push_vapid_publica'),
        'inscrito', EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep), 'assuntos', (SELECT to_jsonb(assuntos) FROM central_push WHERE endpoint = ep),
        'mensagem', CASE WHEN rx_central_cfg('push_vapid_publica') = '' THEN 'As notificações ficam prontas em até 1 hora (o servidor prepara a chave). Tente de novo depois.' END));
    ELSIF p_acao = 'push_inscrever' THEN
      IF NOT rx_push_endpoint_ok(ep) OR COALESCE(d->>'chave', '') !~ '^[A-Za-z0-9_-]{32,64}$' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este aparelho não aceita notificações daqui.'));
      END IF;
      INSERT INTO central_push (endpoint, chave_hash, aparelho, assuntos, sessao_id)
      VALUES (ep, rx_central_sha(d->>'chave'), v_nav,
              ARRAY(SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'assuntos') = 'array' THEN d->'assuntos' ELSE '[]' END) x WHERE x = ANY (v_cats)), v_sessao)
      ON CONFLICT (endpoint) DO UPDATE SET chave_hash = EXCLUDED.chave_hash, aparelho = EXCLUDED.aparelho, assuntos = EXCLUDED.assuntos, sessao_id = EXCLUDED.sessao_id, falhas = 0;
      PERFORM rx_central_registrar('notificacoes_ligadas', jsonb_build_object('aparelho', v_nav), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações ligadas neste aparelho.'));
    ELSIF p_acao = 'push_sair' THEN
      DELETE FROM central_push WHERE endpoint = ep;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações desligadas neste aparelho.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
END $function$;
COMMENT ON FUNCTION rx_central_extra(text, text, jsonb, text, text) IS 'Ações novas da Central (sql/082, #225): avisos com texto (DEC-179), app autenticador (DEC-180) e notificações no aparelho (DEC-181); a chave termos_v8 saiu no sql/142 (DEC-290); o estado da falha no avisos_ver, sql/189 (DEC-346). Quem usa: workflow 04.';
