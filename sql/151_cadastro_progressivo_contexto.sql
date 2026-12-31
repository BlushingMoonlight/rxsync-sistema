SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/151 · O cadastro progressivo, o resto em contexto e o fim do cadastro antigo (o PR CP-5 do
-- docs/planos/2026-12-05-cadastro-progressivo.md; DEC-281 e DEC-301).
-- O que é:
--   1) rx_painel_primeiro (refeita; a do sql/138): o passo do primeiro acesso deixa de valer só para a conta que nasceu
--      pelo código no e-mail. Quem está no meio do cadastro antigo entra pelo mesmo caminho, no passo em que parou:
--        'clinica' (o D3 "Sobre a clínica"): sem go-live, "Em teste" ou "Aguardando dados" e o onboarding não concluído
--          (o formulário longo do onboarding.html nunca foi mandado); ou a conta nova "Em implantação" sem a aprovação do
--          responsável técnico (as que fizeram o mínimo antes deste SQL; a cláusula 9.2 dos Termos: sem a aprovação, não
--          há go-live);
--        'whatsapp' (o D4 "Conectar o WhatsApp"): sem go-live, "Em implantação" com a aprovação (a conta nova depois do
--          D3, ou quem mandou o formulário do onboarding e parou no conectar.html);
--        vazio: o painel de sempre (no ar, encerrada, "Aceite registrado" esperando o primeiro pagamento, lead).
--   2) rx_painel_primeiro_extra (nova): o que o painel precisa saber além do passo: voltar (o D4 mostra "‹ Sobre a
--      clínica" só quando o D3 pode gravar de novo, ou seja, nunca para quem mandou o formulário do onboarding, para não
--      trocar o que ele já deu por um resumo) e numero (o D3 pede o WhatsApp da clínica só a quem veio do cadastro antigo
--      sem ele: o contratar antigo pedia o celular pessoal, que não é o número que a assistente atende).
--   3) rx_painel_termos (refeita; a do sql/142, só com esta mudança): a resposta do termos_estado leva também o
--      primeiro_voltar e o primeiro_numero.
--   4) rx_conta_minimo (refeita; a do sql/136): vale nos mesmos estados do passo 'clinica' (o cadastro antigo também) e
--      na conta nova "Em implantação" (voltar ao D3 antes do go-live); pede e grava a aprovação do responsável técnico
--      (o nome, o registro no conselho e a declaração, com a data, a hora e a versão do conteúdo, como o 22 gravava no
--      fim do onboarding; Q-CP2-3, DEC-281); grava o WhatsApp da clínica quando ele vem (só o cadastro antigo sem o
--      número) e não troca o número da conta antiga pelo celular pessoal.
--   5) uma vez, agora: a chave interna do painel (token_autoedicao) para quem está no meio do cadastro antigo e ainda não
--      a tem ("Aguardando dados" e "Em implantação" sem go-live, fora a clínica interna), para a entrada só com o código
--      no e-mail achar a clínica. Nada mais muda nessas linhas: o que a clínica já deu (o aceite, o faturamento, o plano,
--      as respostas do onboarding e o número) fica onde está. O dono do painel nasce na primeira entrada
--      (rx_painel_dono, pelo entrar_email), como na conta nova.
-- O que não muda: o 22 (uma aba antiga do onboarding.html ainda aberta continua salvando, sem perder nada) e as funções
-- da Central. O 21 passa a liberar o painel no lugar do link do onboarding, o 20 recusa o contratar antigo e o 23 só
-- faz o go-live da conta nova com a aprovação (os workflows, no mesmo PR).
-- Quem usa: workflows 29 (rx_painel: termos_estado e conta_minimo) e 23 (a condição do go-live).
-- Pode rodar de novo: sim (CREATE OR REPLACE; o passo 5 só preenche a chave vazia).
-- =====================================================================================================================

-- ============================================================ 1) o passo do primeiro acesso
CREATE OR REPLACE FUNCTION rx_painel_primeiro(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN c.cliente_id IS NULL OR btrim(COALESCE(c.data_golive, '')) <> '' THEN ''
    WHEN btrim(COALESCE(c.status, '')) IN ('Em teste', 'Aguardando dados') AND btrim(COALESCE(c.onboarding_status, '')) <> 'Concluido' THEN 'clinica'
    WHEN btrim(COALESCE(c.status, '')) = 'Em implantação' AND btrim(COALESCE(c.aprovacao_conteudo, '')) <> 'SIM'
         AND EXISTS (SELECT 1 FROM aceites_documentos a WHERE a.cliente_id = c.cliente_id AND a.contexto = 'cadastro_conta') THEN 'clinica'
    WHEN btrim(COALESCE(c.status, '')) = 'Em implantação' THEN 'whatsapp'
    ELSE '' END
  FROM (SELECT 1) x LEFT JOIN cadastro c ON c.cliente_id = p_cliente;
$$;
COMMENT ON FUNCTION rx_painel_primeiro(text) IS 'O passo do primeiro acesso (sql/138, DEC-285; sql/151, DEC-301: também quem está no meio do cadastro antigo): clinica (o D3, sem o onboarding concluído, ou a conta nova sem a aprovação do responsável técnico), whatsapp (o D4, "Em implantação") ou vazio (o painel de sempre). Só sem go-live. Quem usa: rx_painel_termos e rx_conta_minimo.';

-- ============================================================ 2) o que o painel precisa saber além do passo
CREATE OR REPLACE FUNCTION rx_painel_primeiro_extra(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    -- O D3 grava de novo só na conta nova (antes do go-live) ou antes de o onboarding ter sido mandado.
    'primeiro_voltar', COALESCE(btrim(c.onboarding_status) <> 'Concluido' OR EXISTS (SELECT 1 FROM aceites_documentos a WHERE a.cliente_id = c.cliente_id AND a.contexto = 'cadastro_conta'), false),
    -- O WhatsApp da clínica: o cadastro antigo sem o número (o contratar antigo pedia o celular pessoal).
    'primeiro_numero', COALESCE(btrim(c.numero_whatsapp) = '' AND NOT EXISTS (SELECT 1 FROM aceites_documentos a WHERE a.cliente_id = c.cliente_id AND a.contexto = 'cadastro_conta'), false))
  FROM (SELECT 1) x LEFT JOIN cadastro c ON c.cliente_id = p_cliente;
$$;
COMMENT ON FUNCTION rx_painel_primeiro_extra(text) IS 'O primeiro acesso, além do passo (sql/151, DEC-301): primeiro_voltar (o D4 mostra "‹ Sobre a clínica" só quando o D3 pode gravar de novo) e primeiro_numero (o D3 pede o WhatsApp da clínica ao cadastro antigo que não o tem). Quem usa: rx_painel_termos.';

-- ============================================================ 3) o termos_estado com o primeiro acesso
-- rx_painel_termos copiada do sql/142. Mudança (sql/151, DEC-301): o v_prim leva também a rx_painel_primeiro_extra.
CREATE OR REPLACE FUNCTION rx_painel_termos(p_cliente text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE v jsonb; v_versao text; v_prim jsonb;
BEGIN
  IF COALESCE(p_cliente, '') = '' THEN RETURN NULL; END IF;
  v := rx_termos_vigente_clinica(p_cliente); v_versao := v->>'versao';
  v_prim := jsonb_build_object('primeiro_acesso', rx_painel_primeiro(p_cliente)) || rx_painel_primeiro_extra(p_cliente);
  IF rx_termos_aceitou(p_cliente, v_versao) THEN
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao) || v_prim;
  END IF;
  IF (v->>'clientes_desde') IS NOT NULL AND (now() AT TIME ZONE 'America/Sao_Paulo')::date > (v->>'clientes_desde')::date THEN
    INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
    VALUES (p_cliente, 'termos', v_versao, 'uso_apos_vigencia', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 300));
    PERFORM rx_painel_registrar('termos_aceite_tacito', jsonb_build_object('versao', v_versao), NULL, p_cliente, left(COALESCE(p_ip, ''), 80), p_nav);
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao, 'tacito', true) || v_prim;
  END IF;
  RETURN jsonb_build_object('pendente', true, 'versao', v_versao, 'link', 'https://rxsync.com.br/termos/' || v_versao || '.html',
    'clientes_desde_texto', v->>'clientes_desde_texto') || v_prim;
END $function$;
COMMENT ON FUNCTION rx_painel_termos(text, text, text) IS 'A faixa "Termos atualizados" do painel (sql/142, DEC-290): pela regra da clínica (rx_termos_vigente_clinica); grava o aceite tácito depois do vale_em do aviso dela; com o primeiro acesso (sql/138; sql/151, DEC-301: o primeiro_voltar e o primeiro_numero). Quem usa: rx_painel (termos_estado, workflow 29).';

-- ============================================================ 4) o mínimo, com a aprovação do responsável técnico
-- rx_conta_minimo copiada do sql/136. Mudanças (sql/151, DEC-301): os estados pela rx_painel_primeiro (o cadastro antigo
-- também); a aprovação do responsável técnico (cláusula 9.2 dos Termos); o WhatsApp da clínica do cadastro antigo.
CREATE OR REPLACE FUNCTION rx_conta_minimo(p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); u painel_usuarios; c cadastro; v_cli text; v_linha jsonb; v_status text; v_nova boolean;
  v_nome text := left(btrim(regexp_replace(COALESCE(d->>'nome', ''), '\s+', ' ', 'g')), 80);
  v_atende text := left(btrim(COALESCE(d->>'o_que_atende', '')), 3000);
  v_end text := left(btrim(COALESCE(d->>'endereco', '')), 300);
  v_htxt text := left(btrim(COALESCE(d->>'horario_texto', '')), 600);
  v_rt text := left(btrim(regexp_replace(COALESCE(d->>'resp_tecnico_nome', ''), '\s+', ' ', 'g')), 120);
  v_rtc text := left(btrim(regexp_replace(COALESCE(d->>'resp_tecnico_conselho', ''), '\s+', ' ', 'g')), 60);
  v_zap text := regexp_replace(COALESCE(d->>'whatsapp', ''), '\D', '', 'g');
  v_dias text[] := ARRAY['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sab'];
  v_nomes text[] := ARRAY['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];
  v_faixas jsonb := '[]'; f jsonb; i int; v_fim text; v_dia_txt text; v_txt text := ''; v_ab text; v_fe text; v_quando text;
BEGIN
  v_cli := rx_painel_sessao_cliente(p_sessao);
  IF v_cli IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
  u := rx_painel_pessoa(p_sessao);
  IF u.id IS NULL OR u.papel <> 'dono' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
  END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = v_cli ORDER BY row_number LIMIT 1 FOR UPDATE;
  v_status := btrim(COALESCE(c.status, ''));
  v_nova := EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = v_cli AND contexto = 'cadastro_conta');
  IF btrim(COALESCE(c.data_golive, '')) <> '' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está no ar: estes dados mudam no painel, na tela da Assistente.'));
  END IF;
  -- O passo 'clinica' (a conta nova ou o cadastro antigo antes do onboarding) ou a conta nova já "Em implantação" (voltou
  -- ao D3 antes do go-live). Quem mandou o formulário do onboarding não passa por aqui: o que ele deu fica como está.
  IF NOT (rx_painel_primeiro(v_cli) = 'clinica' OR (v_status = 'Em implantação' AND v_nova)) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os dados da clínica desta conta mudam no painel, na tela da Assistente.'));
  END IF;
  IF length(v_nome) < 2 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'nome', 'mensagem', 'Escreva o nome da clínica.')); END IF;
  IF length(v_atende) < 3 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'o_que_atende', 'mensagem', 'Conte o que a clínica atende (as especialidades ou os serviços).')); END IF;
  -- O WhatsApp da clínica: só o cadastro antigo sem o número manda (o painel pede pelo primeiro_numero).
  IF (rx_painel_primeiro_extra(v_cli)->>'primeiro_numero')::boolean THEN
    IF v_zap ~ '^55\d{10,11}$' THEN v_zap := substr(v_zap, 3); END IF;
    IF v_zap !~ '^\d{10,11}$' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'whatsapp', 'mensagem', 'Escreva o WhatsApp da clínica com o DDD.'));
    END IF;
  ELSE
    v_zap := '';
  END IF;
  -- Os horários: as faixas válidas de cada dia, sem sobreposição (a mesma regra do 22).
  IF jsonb_typeof(d->'horarios') = 'object' THEN
    FOR i IN 1..7 LOOP
      v_fim := ''; v_dia_txt := '';
      FOR f IN SELECT x FROM jsonb_array_elements(CASE jsonb_typeof(d->'horarios'->v_dias[i]) WHEN 'array' THEN d->'horarios'->v_dias[i]
                                                       WHEN 'object' THEN jsonb_build_array(d->'horarios'->v_dias[i]) ELSE '[]'::jsonb END) x
                ORDER BY x->>'abre' LOOP
        v_ab := btrim(COALESCE(f->>'abre', '')); v_fe := btrim(COALESCE(f->>'fecha', ''));
        CONTINUE WHEN v_ab !~ '^([01]\d|2[0-3]):[0-5]\d$' OR v_fe !~ '^([01]\d|2[0-3]):[0-5]\d$' OR v_fe <= v_ab OR (v_fim <> '' AND v_ab < v_fim);
        v_faixas := v_faixas || jsonb_build_object('dia', i - 1, 'abre', v_ab, 'fecha', v_fe);
        v_dia_txt := v_dia_txt || CASE WHEN v_dia_txt = '' THEN '' ELSE ' e ' END || v_ab || ' às ' || v_fe;
        v_fim := v_fe;
      END LOOP;
      IF v_dia_txt <> '' THEN v_txt := v_txt || CASE WHEN v_txt = '' THEN '' ELSE chr(10) END || v_nomes[i] || ': ' || v_dia_txt; END IF;
    END LOOP;
  END IF;
  IF jsonb_array_length(v_faixas) = 0 AND length(v_htxt) < 3 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'horarios', 'mensagem', 'Diga os horários de atendimento de pelo menos um dia.'));
  END IF;
  -- A aprovação do responsável técnico (cláusula 9.2 dos Termos; Q-CP2-3): o nome, o registro no conselho e a declaração.
  IF length(v_rt) < 3 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'resp_tecnico_nome', 'mensagem', 'Escreva o nome do responsável técnico.')); END IF;
  IF length(v_rtc) < 3 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'resp_tecnico_conselho', 'mensagem', 'Escreva o registro no conselho (o conselho, a UF e o número).')); END IF;
  IF COALESCE(d->>'declaracao_rt', '') NOT IN ('true', 'SIM') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'campo', 'declaracao_rt', 'mensagem', 'Para continuar, o responsável técnico precisa aprovar o conteúdo.'));
  END IF;
  -- A grade sempre recomeça do que veio agora (só o texto deixa a grade vazia, para não ficar a de antes).
  DELETE FROM grade_horarios WHERE cliente_id = v_cli;
  IF jsonb_array_length(v_faixas) > 0 THEN
    INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim)
    SELECT v_cli, (x->>'dia')::int, (x->>'abre')::time, (x->>'fecha')::time FROM jsonb_array_elements(v_faixas) x;
  END IF;
  -- A data no formato que o 22 grava (dd/mm/aaaa, hh:mm:ss, Brasília) e a versão do conteúdo aprovado.
  v_quando := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY, HH24:MI:SS');
  v_linha := jsonb_build_object('cliente_id', v_cli, 'nome_exibicao', v_nome, 'servicos', v_atende,
      'horario_funcionamento', COALESCE(NULLIF(v_htxt, ''), v_txt), 'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'),
      'resp_tecnico_nome', v_rt, 'resp_tecnico_conselho', v_rtc, 'aprovacao_conteudo', 'SIM', 'data_aprovacao', v_quando,
      'aprovacao_registro', 'Declaração do responsável técnico no painel (Sobre a clínica): ' || v_rt || ' (' || v_rtc || '), em ' || v_quando
        || ', versão do conteúdo ' || left(md5(v_nome || chr(10) || v_atende || chr(10) || v_end || chr(10) || COALESCE(NULLIF(v_htxt, ''), v_txt)), 8) || '.')
    || CASE WHEN v_end <> '' THEN jsonb_build_object('endereco_atendimento', v_end) ELSE '{}' END
    || CASE WHEN btrim(COALESCE(c._nome_fantasia, '')) = '' THEN jsonb_build_object('_nome_fantasia', v_nome) ELSE '{}' END
    || CASE WHEN v_zap <> '' THEN jsonb_build_object('numero_whatsapp', v_zap)
            -- A conta nova: o WhatsApp do criar a conta é o da clínica (Q-CP1-3). O cadastro antigo não usa o telefone,
            -- que era o celular pessoal de quem contratou.
            WHEN v_nova AND btrim(COALESCE(c.numero_whatsapp, '')) = '' AND regexp_replace(COALESCE(c.telefone, ''), '\D', '', 'g') <> ''
            THEN jsonb_build_object('numero_whatsapp', regexp_replace(c.telefone, '\D', '', 'g')) ELSE '{}' END;
  -- Na primeira vez, o que o 22 faz no fim do onboarding: a instância e o token da conexão (se ainda não tem), o onboarding
  -- concluído e "Em implantação" (o 23 faz o go-live quando o WhatsApp conectar).
  IF v_status <> 'Em implantação' THEN
    v_linha := v_linha || jsonb_build_object('token_onboarding', '', 'onboarding_status', 'Concluido', 'status', 'Em implantação')
      || CASE WHEN btrim(COALESCE(c.instancia_evolution, '')) = '' THEN jsonb_build_object('instancia_evolution', lower(regexp_replace(v_cli, '[^A-Za-z0-9]', '-', 'g'))) ELSE '{}' END
      || CASE WHEN btrim(COALESCE(c.token_conexao, '')) = '' THEN jsonb_build_object('token_conexao', rx_token_28()) ELSE '{}' END;
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', v_linha);
  PERFORM rx_painel_registrar('acao', jsonb_build_object('acao', 'conta_minimo', 'via', 'sessao', 'papel', 'dono', 'antigo', NOT v_nova), u.id, v_cli, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'proximo', 'conectar', 'faixas', jsonb_array_length(v_faixas)));
END $$;
COMMENT ON FUNCTION rx_conta_minimo(text, jsonb, text, text) IS 'O mínimo do cadastro progressivo (workflow 29, conta_minimo, só o dono; sql/136, DEC-280; sql/151, DEC-301: também o cadastro antigo antes do onboarding, com a aprovação do responsável técnico e o WhatsApp da clínica do cadastro antigo): grava no lugar das respostas do onboarding, e a conta passa a "Em implantação".';

-- ============================================================ 5) a chave do painel para quem está no meio do cadastro antigo
-- Sem a chave, a entrada só com o código no e-mail (entrar_email) não acha a clínica. Só preenche a vazia; nada mais muda.
UPDATE cadastro SET token_autoedicao = rx_token_28()
 WHERE btrim(COALESCE(token_autoedicao, '')) = '' AND btrim(COALESCE(data_golive, '')) = ''
   AND btrim(COALESCE(status, '')) IN ('Aguardando dados', 'Em implantação') AND btrim(COALESCE(interna, '')) <> 'SIM';
