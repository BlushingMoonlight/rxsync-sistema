SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/217 · O botão da Central que fecha à mão a falha do e-mail de cobrança que não foi ao Asaas (DEC-401; DEC-391,
--   sql/208; DEC-397, sql/214).
-- O que é: sem o endereço do Asaas no banco, o salvar do painel (workflow 24) grava o cadastro, mas a troca do e-mail de
--   cobrança não vai ao Asaas, e a falha "sem o endereço do Asaas: Atualizar e-mail no Asaas (CLI-…)" fica aberta na Central, pedindo a troca à mão
--   no Asaas. Até aqui ela só fechava quando o próximo salvar daquela clínica mandava o e-mail ao Asaas. Agora, quem fez a
--   troca à mão no Asaas fecha a falha em Avisos › Falhas, na linha dela, com "Já troquei no Asaas" (com Confirmar):
--   1) rx_central_falha_fecha_a_mao(falha): a regra de qual falha fecha à mão (só a aberta do workflow 24 com o tipo
--      "Atualizar e-mail no Asaas (CLI-…)"; as outras continuam fechando só pelas rodadas com sucesso, DEC-349);
--   2) rx_central_falhas(acao, sessão, dados, ip, aparelho): a ação falha_feita_mao (o id do aviso), com a sessão e o
--      Confirmar (nível 2); chama a rx_central_falha_feita (sql/214), grava no registro da Central e o 01 fecha a falha
--      na hora seguinte, com o "Voltou a funcionar" de sempre;
--   3) rx_central_extra: cópia da do sql/192, com o fecha_a_mao em cada aviso do avisos_ver (o trecho marcado).
-- Quem usa: o workflow 04 (Central) e a Central › Avisos › Falhas.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) qual falha fecha à mão
CREATE OR REPLACE FUNCTION rx_central_falha_fecha_a_mao(f central_falhas_estado) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT f.resolvida_em IS NULL AND f.workflow LIKE '24 - %' AND f.tipo LIKE 'sem o endereço do Asaas: Atualizar e-mail no Asaas (CLI-%)'
$$;
COMMENT ON FUNCTION rx_central_falha_fecha_a_mao(central_falhas_estado) IS 'A falha que a Central fecha à mão ("Já troquei no Asaas"): só a aberta do e-mail de cobrança que não foi ao Asaas, do workflow 24, uma por clínica (DEC-401, sql/217; DEC-391, sql/208). As outras fecham só pelas rodadas com sucesso (DEC-349).';

-- ============================================================ 2) a ação da Central
CREATE OR REPLACE FUNCTION rx_central_falhas(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; r jsonb; f central_falhas_estado; n int;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF p_acao IS DISTINCT FROM 'falha_feita_mao' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  r := rx_central_conferir_nivel('falha_feita_mao', d, 2);
  IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
  SELECT e.* INTO f FROM central_avisos a JOIN central_falhas_estado e ON e.id = a.falha_id
   WHERE a.id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
  IF f.id IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Falha não encontrada.'));
  END IF;
  IF f.resolvida_em IS NOT NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta falha já fechou.'));
  END IF;
  IF NOT rx_central_falha_fecha_a_mao(f) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta falha fecha sozinha quando o workflow volta a funcionar.'));
  END IF;
  n := rx_central_falha_feita(f.workflow, f.tipo);
  IF n = 0 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A falha se repetiu agora. Tente de novo em um minuto.'));
  END IF;
  PERFORM rx_central_registrar('falha_feita_mao', jsonb_build_object('falha_id', f.id, 'workflow', f.workflow, 'tipo', f.tipo), left(COALESCE(p_ip, ''), 80), rx_central_nav(p_nav), v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
    'mensagem', 'Falha dada por feita. Ela fecha na próxima hora, com o aviso "Voltou a funcionar".'));
END $$;
COMMENT ON FUNCTION rx_central_falhas(text, text, jsonb, text, text) IS 'Central › Avisos › Falhas, "Já troquei no Asaas" (falha_feita_mao, nível 2): dá por feita a falha aberta do e-mail de cobrança que não foi ao Asaas (rx_central_falha_feita, sql/214), com a linha no registro; o 01 a fecha na hora seguinte (DEC-401, sql/217). Quem usa: workflow 04.';

-- ============================================================ 3) o avisos_ver com o fecha_a_mao
-- rx_central_extra copiada do sql/192. Mudança (sql/217, DEC-401): o fecha_a_mao em cada aviso (o trecho marcado).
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
                   'vezes', (SELECT f.vezes FROM central_falhas_estado f WHERE f.id = x.falha_id),
                   -- sql/217 (DEC-401): a falha aberta do e-mail de cobrança que não foi ao Asaas fecha à mão ("Já troquei no Asaas").
                   'fecha_a_mao', (SELECT rx_central_falha_fecha_a_mao(f) FROM central_falhas_estado f WHERE f.id = x.falha_id)) ORDER BY x.recebido_em DESC), '[]')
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

COMMENT ON FUNCTION rx_central_extra(text, text, jsonb, text, text) IS 'Ações novas da Central (sql/082, #225): avisos com texto (DEC-179), app autenticador (DEC-180) e notificações no aparelho (DEC-181); a chave termos_v8 saiu no sql/142 (DEC-290); o estado da falha no avisos_ver, sql/189 (DEC-346); aberta, voltou ou fechada, sql/192 (DEC-349); a falha que fecha à mão (fecha_a_mao), sql/217 (DEC-401). Quem usa: workflow 04.';

SELECT rx_leitura_liberar();
