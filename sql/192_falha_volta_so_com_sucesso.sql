SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/192 · A falha só "Voltou a funcionar" depois de 3 rodadas com sucesso seguidas do mesmo workflow, nunca por silêncio (DEC-349).
-- O que é: a decisão do Jean de 11/12/2026 ("tem de funcionar direito"): o sql/189 dava a falha por resolvida depois de
--   6 horas sem repetir, e um workflow diário que falha todo dia mandava "Voltou a funcionar" toda manhã sem ter voltado.
--   Agora é o padrão dos monitores de rotina (Sentry Crons, com o recovery threshold; Healthchecks.io): o próprio workflow
--   avisa como rodou (os nós "Conferir erros da rodada" e "Registrar rodada com sucesso", o último ramo de cada gatilho), e
--   só 3 rodadas com sucesso seguidas, sem falha no meio, fecham a falha (como a Maria). Aqui:
--     1) central_falhas_estado.sucessos, sucesso_em e sucesso_execucao: as rodadas com sucesso seguidas desde a última
--        falha, a última delas e o número da execução dela (cada execução conta uma vez só);
--     2) rx_central_rodada_ok(workflow, execução, teve_erro, nós que rodaram): sem erro, soma 1 só nas falhas abertas do
--        workflow cujo nó (a coluna no) rodou nesta execução; com o erro de um nó que "continua se falhar", a sequência
--        delas volta a zero (não é sucesso de verdade). Sem falha aberta, não faz nada;
--     3) rx_central_falha_registrar (substitui a do sql/189): a falha que se repete volta a sequência a zero;
--     4) rx_central_falhas_vigiar (substitui a do sql/189): de hora em hora, fecha só a que teve 3 sucessos seguidos
--        depois da última falha ("Voltou a funcionar", uma vez); a que continua avisa a cada 6 horas só se se repetiu
--        depois do último aviso; a que não roda mais fica aberta, sem aviso nenhum (nem lembrete sem fim);
--     5) rx_central_limpar (substitui a do sql/109): a falha fechada há mais de 90 dias sai, como as vezes e os avisos;
--     6) rx_central_extra (substitui a do sql/189): o estado da falha no avisos_ver passa a "aberta", "voltou" (3 sucessos
--        seguidos) ou "fechada" (as que o sql/189 fechou por silêncio, sem os sucessos).
--   O sucesso não vem da API de execuções do n8n: os workflows não guardam as execuções com sucesso
--   (saveDataSuccessExecution "none", DEC-056 e DEC-145) e o n8n não tem credencial da própria API.
-- Quem usa: o workflow 01 (registrar e vigiar) e os workflows com o nó "Registrar rodada com sucesso" (rx_central_rodada_ok).
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================

-- ============================================================ 1) as rodadas com sucesso seguidas
ALTER TABLE central_falhas_estado ADD COLUMN IF NOT EXISTS sucessos int NOT NULL DEFAULT 0;
ALTER TABLE central_falhas_estado ADD COLUMN IF NOT EXISTS sucesso_em timestamptz;
ALTER TABLE central_falhas_estado ADD COLUMN IF NOT EXISTS sucesso_execucao text;
COMMENT ON COLUMN central_falhas_estado.sucessos IS 'Rodadas com sucesso seguidas do mesmo workflow desde a última falha (rx_central_rodada_ok); volta a zero quando ela se repete ou quando um nó que "continua se falhar" falha; 3, o 01 fecha a falha (DEC-349, sql/192).';
COMMENT ON COLUMN central_falhas_estado.sucesso_em IS 'A última rodada com sucesso contada (DEC-349, sql/192).';
COMMENT ON COLUMN central_falhas_estado.sucesso_execucao IS 'O número da execução do n8n da última rodada contada: a mesma execução não conta duas vezes (DEC-349, sql/192).';
COMMENT ON COLUMN central_falhas_estado.resolvida_em IS 'Quando voltou a funcionar: o 01 viu 3 rodadas com sucesso seguidas depois da última falha (DEC-349, sql/192; até o sql/189, 6 horas sem repetir); vazio = aberta.';
COMMENT ON TABLE central_falhas_estado IS 'Uma linha por falha de workflow (workflow e tipo), aberta até o mesmo workflow rodar 3 vezes seguidas com sucesso depois dela (DEC-346 e DEC-349; sql/189 e sql/192). Sem a mensagem de erro.';

-- ============================================================ 2) o workflow avisa como rodou, nó por nó
-- A falha é do caminho dela: só conta a rodada em que o nó que falhou (central_falhas_estado.no) rodou de novo, sem erro.
-- Assim o outro gatilho do mesmo workflow (o 05, o 23, o 31), outra ação do mesmo webhook (o 24, o 10) ou o caminho de
-- sub-workflow nunca fecham a falha de um caminho que segue quebrado. A falha no gatilho (no vazio) não fecha por aqui.
CREATE OR REPLACE FUNCTION rx_central_rodada_ok(p_workflow text, p_execucao text, p_erro boolean, p_nos jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE v_wf text := left(COALESCE(p_workflow, ''), 120); v_ex text := left(COALESCE(p_execucao, ''), 40); n int;
        v_nos text[] := ARRAY(SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(p_nos) = 'array' THEN p_nos ELSE '[]' END) x);
BEGIN
  IF COALESCE(p_erro, true) THEN
    -- Um nó que "continua se falhar" falhou nesta rodada: ela não é sucesso, e a sequência das falhas deste caminho zera.
    UPDATE central_falhas_estado SET sucessos = 0
     WHERE resolvida_em IS NULL AND workflow = v_wf AND no <> '' AND no = ANY (v_nos) AND sucessos > 0;
    RETURN 0;
  END IF;
  UPDATE central_falhas_estado SET sucessos = sucessos + 1, sucesso_em = now(), sucesso_execucao = NULLIF(v_ex, '')
   WHERE resolvida_em IS NULL AND workflow = v_wf AND no <> '' AND no = ANY (v_nos) AND ultima_em < now()
     AND (v_ex = '' OR sucesso_execucao IS DISTINCT FROM v_ex);
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_central_rodada_ok(text, text, boolean, jsonb) IS 'O nó "Registrar rodada com sucesso" (depois do "Conferir erros da rodada", o último ramo de cada gatilho): soma 1 só nas falhas abertas do workflow cujo nó rodou nesta execução, uma vez por execução; com erro de um nó que "continua se falhar", a sequência delas zera (DEC-349, sql/192).';

-- ============================================================ 3) a falha que se repete volta a sequência a zero
CREATE OR REPLACE FUNCTION rx_central_falha_registrar(p_workflow text, p_no text, p_execucao text, p_tipo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_wf text := left(COALESCE(p_workflow, ''), 120); v_tipo text := left(COALESCE(NULLIF(trim(p_tipo), ''), 'erro'), 80);
        v_id bigint; v_nova boolean;
BEGIN
  INSERT INTO central_falhas (workflow, no, execucao_id) VALUES (v_wf, left(COALESCE(p_no, ''), 120), left(COALESCE(p_execucao, ''), 40));
  INSERT INTO central_falhas_estado (workflow, tipo, no) VALUES (v_wf, v_tipo, left(COALESCE(p_no, ''), 120))
  ON CONFLICT (workflow, tipo) WHERE resolvida_em IS NULL
  DO UPDATE SET vezes = central_falhas_estado.vezes + 1, ultima_em = now(), sucessos = 0
  RETURNING id, (xmax = 0) INTO v_id, v_nova;
  -- Outra falha do mesmo workflow (outro tipo) também quebra a sequência das abertas dele.
  UPDATE central_falhas_estado SET sucessos = 0 WHERE resolvida_em IS NULL AND workflow = v_wf AND id <> v_id AND sucessos > 0;
  RETURN jsonb_build_object('id', v_id, 'nova', v_nova);
END $$;
COMMENT ON FUNCTION rx_central_falha_registrar(text, text, text, text) IS 'Workflow 01: grava a vez em central_falhas e a falha em central_falhas_estado; diz se ela abriu agora (nova), para avisar uma vez só (DEC-346, sql/189); a repetida volta a zero as rodadas com sucesso seguidas (DEC-349, sql/192).';

-- ============================================================ 4) o 01, de hora em hora
CREATE OR REPLACE FUNCTION rx_central_falhas_vigiar() RETURNS TABLE (evento text, falha_id bigint, workflow text, tipo text, vezes int)
LANGUAGE plpgsql AS $$
DECLARE f record;
BEGIN
  -- Voltou a funcionar: o mesmo workflow rodou 3 vezes seguidas com sucesso depois da última vez que falhou. Nunca por silêncio.
  FOR f IN UPDATE central_falhas_estado e SET resolvida_em = now()
           WHERE e.resolvida_em IS NULL AND e.sucessos >= 3 AND e.sucesso_em > e.ultima_em
           RETURNING e.id, e.workflow, e.tipo, e.vezes LOOP
    IF f.workflow NOT LIKE '02 - %' THEN
      evento := 'falha_voltou'; falha_id := f.id; workflow := f.workflow; tipo := f.tipo; vezes := f.vezes; RETURN NEXT;
    END IF;
  END LOOP;
  -- A que se repetiu depois do último aviso, feito há 6 horas ou mais, continua. Sem repetir, nada (nem lembrete).
  FOR f IN UPDATE central_falhas_estado e SET avisada_em = now()
           WHERE e.resolvida_em IS NULL AND e.ultima_em > COALESCE(e.avisada_em, e.primeira_em)
             AND COALESCE(e.avisada_em, e.primeira_em) <= now() - interval '5 hours 55 minutes'
           RETURNING e.id, e.workflow, e.tipo, e.vezes LOOP
    IF f.workflow NOT LIKE '02 - %' THEN
      evento := 'falha_continua'; falha_id := f.id; workflow := f.workflow; tipo := f.tipo; vezes := f.vezes; RETURN NEXT;
    END IF;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_central_falhas_vigiar() IS 'Workflow 01, de hora em hora: a falha que voltou a funcionar (3 rodadas com sucesso seguidas depois da última falha, DEC-349, sql/192) e a que continua (a cada 6 horas, só se se repetiu); a que não roda mais fica aberta, sem aviso; a do 02 fecha e continua em silêncio (DEC-346).';

-- ============================================================ 5) a limpeza diária (o 03)
CREATE OR REPLACE FUNCTION rx_central_limpar()
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE r jsonb := '{}'; n int;
BEGIN
  DELETE FROM central_registro WHERE quando < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('registro', n);
  DELETE FROM central_avisos WHERE recebido_em < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos', n);
  DELETE FROM central_falhas WHERE quando < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('falhas', n);
  -- sql/192 (DEC-349): a falha fechada (voltou a funcionar ou fechada) sai 90 dias depois de fechar; a aberta fica.
  DELETE FROM central_falhas_estado WHERE resolvida_em < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('falhas_fechadas', n);
  DELETE FROM pedidos_demonstracao WHERE criado_em < now() - interval '180 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_demonstracao', n);
  DELETE FROM indicadores_dia WHERE dia < rx_central_hoje() - interval '25 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('indicadores', n);
  DELETE FROM central_desafios WHERE expira_em < now() - interval '1 day';
  -- Aba Clientes (sql/029): pedidos ao Asaas 12 meses; foto e liberações de clínica com os dados apagados (DEC-038).
  DELETE FROM central_pedidos_asaas WHERE criado_em < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_asaas', n);
  DELETE FROM asaas_fotos f USING cadastro c WHERE c.cliente_id = f.cliente_id AND btrim(c.status) = 'Dados apagados';
  DELETE FROM recursos_liberados l USING cadastro c WHERE c.cliente_id = l.cliente_id AND btrim(c.status) = 'Dados apagados';
  -- Sessões: a linha sai 30 dias depois do fim (a entrada e a saída continuam no registro, 12 meses).
  DELETE FROM central_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '30 minutes')) < now() - interval '30 days';
  -- sql/041: aparelhos com Face ID (sem uso desde o sql/048) 30 dias depois de desativados; 
  DELETE FROM central_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  -- sql/048: aparelhos lembrados 30 dias depois de vencer ou de serem esquecidos.
  DELETE FROM central_lembrancas WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  RETURN r;
END $$;
COMMENT ON FUNCTION rx_central_limpar() IS 'Workflow 03: apaga o que passou do prazo nas tabelas da Central (registro 12 meses; avisos, vezes das falhas e falhas fechadas 90 dias; pedidos de demonstração 180 dias; indicadores 25 meses; sessões e aparelhos 30 dias). A falha fechada, sql/192 (DEC-349).';

-- ============================================================ 6) a Central: aberta, voltou ou fechada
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
                   -- sql/189 (DEC-346) e sql/192 (DEC-349): o estado da falha em palavra na tela: "aberta", "voltou" (3 rodadas com
                   -- sucesso seguidas) ou "fechada" (a que o sql/189 fechou por 6 horas sem repetir); vazio nos outros avisos.
                   'estado', (SELECT CASE WHEN f.resolvida_em IS NULL THEN 'aberta' WHEN f.sucessos >= 3 THEN 'voltou' ELSE 'fechada' END FROM central_falhas_estado f WHERE f.id = x.falha_id),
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
COMMENT ON FUNCTION rx_central_extra(text, text, jsonb, text, text) IS 'Ações novas da Central (sql/082, #225): avisos com texto (DEC-179), app autenticador (DEC-180) e notificações no aparelho (DEC-181); a chave termos_v8 saiu no sql/142 (DEC-290); o estado da falha no avisos_ver, sql/189 (DEC-346); aberta, voltou ou fechada, sql/192 (DEC-349). Quem usa: workflow 04.';
