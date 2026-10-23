-- RXSync: IA da Central (pacote 6), Análise › Métricas, a pausa e o envio das conversas na ficha da Central e o "fora da
--   saúde" nos públicos (DEC-145 a DEC-147; PR 3 da ordem de 22/10/2026).
-- O que é (cada parte com o seu título abaixo):
--   1) ficha da clínica na Central (N-23, DEC-147): a rx_central_tela_cliente (cópia do sql/029) passa a devolver a pausa
--      feita pelo painel (quando e o papel de quem pausou) e os 5 pedidos mais recentes de envio das conversas;
--   2) públicos da prospecção (N-27): a rx_central_prosp_publicos (cópia do sql/055) conta o "fora da saúde" no filtro
--      "Bloqueados" e não o põe de volta, nem um por um nem em lote;
--   3) MRR numa regra só (DEC-146, #82): rx_central_valor_mes, usada pela tela Hoje (e pela foto do dia, que lê a Hoje),
--      pelo Financeiro (cópias do sql/027) e pelas Métricas;
--   4) a IA da Central, o que nunca vai a ela (DEC-145): rx_central_ia_mascarar e rx_central_ia_limpar (CPF, CNPJ, e-mail e
--      telefone completos, senhas, chaves, IP, erros de integração, conversas);
--   5) as tabelas central_ia_pedidos (a pergunta em andamento, 10 minutos) e central_ia_propostas (12 meses) e as chaves
--      assistente_politica (SIM, só por SQL), tela_assistente e tela_metricas (NAO);
--   6) o que a IA lê (rx_central_ia_leituras, rx_central_ia_ler) e o que ela pode propor (rx_central_ia_acoes,
--      rx_central_ia_chaves: a lista das chaves que ela pode propor ligar ou desligar; rx_central_ia_antes,
--      rx_central_ia_propor: o banco calcula o antes e o depois e nunca executa);
--   7) a conversa com a OpenAI que o workflow 06 conduz (rx_central_ia_pegar, rx_central_ia_passo, rx_central_ia_fim): as
--      ferramentas rodam aqui, com a sessão do pedido, e só o resultado limpo volta à IA;
--   8) Análise › Métricas (DEC-146): rx_central_metricas, as 8 métricas;
--   9) a entrada do 04 (rx_central_ia): perguntar, ver, confirmar e descartar propostas, as métricas e o liga/desliga do
--      assistente (nível 2). A proposta confirmada roda pela rx_central, como o botão, e o registro ganha "via: assistente".
-- Quem usa: workflows 04 (rx_central_tela_cliente, rx_central_prosp_publicos, rx_central_ia e as telas) e 06 (rx_central_ia_pegar
--   e rx_central_ia_passo); 05 (rx_central_foto_dia lê a tela Hoje).
-- Pode rodar de novo sem problema: CREATE OR REPLACE, CREATE TABLE IF NOT EXISTS, CREATE INDEX IF NOT EXISTS e INSERT ... ON
--   CONFLICT DO NOTHING.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão; só os trechos marcados "sql/061" mudam):
--   rx_central_tela_cliente (sql/029); rx_central_prosp_publicos (sql/055); rx_central_tela_inicio e rx_central_tela_dinheiro (sql/027).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) ficha da clínica: pausa pelo painel e envio das conversas (N-23, DEC-147)

-- rx_central_tela_cliente copiada do sql/029. Mudança (sql/061): pausa_painel e conversas_envios.
CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  v := jsonb_build_object(
    'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'razao_social', c.razao_social, 'representante', c.representante_nome,
    'email', c.email, 'telefone', c.telefone, 'plano', btrim(c.plano), 'status', btrim(c.status),
    'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
    'valor_mensal', rx_central_valor(c.valor_mensal), 'valor_setup', rx_central_valor(c.valor_setup), 'ciclo', c._ciclo,
    'forma_pagamento', c._forma_pagamento, 'aceite', rx_central_dia(c.data_aceite), 'versao_termos', c.versao_termos,
    'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim), 'onboarding', btrim(c.onboarding_status),
    'onboarding_expira', rx_central_dia(c.onboarding_expira), 'cancelar_em', rx_central_dia(c.cancelar_em),
    'suspenso_em', rx_central_dia(c.suspenso_em), 'aviso_atraso_em', rx_central_dia(c.inadimplencia_aviso),
    'ultimo_pagamento', rx_central_dia(c.asaas_ultimo_pagamento), 'origem', c._origem, 'sistema_gestao', c.sistema_gestao,
    'cidade', btrim(c._cidade) || CASE WHEN btrim(c._uf) <> '' THEN '/' || btrim(c._uf) ELSE '' END,
    'limites', jsonb_build_object('franquia_mensagens', c.franquia_mensagens, 'limitar_franquia', c.limitar_franquia,
                                  'dono_limite_dia', c.dono_limite_dia, 'relac_limite_dia', c.relac_limite_dia),
    'funcoes', jsonb_build_object('documentos', c.func_documentos, 'agendamento', c.func_agendamento, 'briefing', c.func_briefing,
      'lembretes', c.func_lembretes, 'fila', c.func_fila, 'feriados', c.func_feriados, 'reservio', c.func_reservio,
      'regras_linguagem', c.func_regras_linguagem, 'reconhecer', c.func_reconhecer, 'tipo_visita', c.func_tipo_visita,
      'empilhamento', c.func_empilhamento, 'medicos', c.func_medicos, 'preconsulta', c.func_preconsulta,
      'retorno', c.func_retorno, 'reativacao', c.func_reativacao, 'pesquisa', c.pesquisa_ativa,
      'assistente_dono', c.assistente_dono_ativa, 'link_agendamento', c.link_agendamento_ativo),
    'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
    'mensagens_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens WHERE cliente_id = c.cliente_id
                        AND dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date),
    'uso_30d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'recebidas', recebidas, 'enviadas', enviadas) ORDER BY dia), '[]')
                  FROM uso_mensagens WHERE cliente_id = c.cliente_id AND dia > rx_central_hoje() - 30),
    'medicos_ativos', (SELECT count(*) FROM medicos WHERE cliente_id = c.cliente_id AND ativo),
    'whatsapp', (SELECT to_jsonb(w) - 'cliente_id' FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id),
    'integracao', (SELECT jsonb_build_object('plataforma', plataforma, 'ativo', ativo, 'status', status, 'ultima_sync', ultima_sync,
                                             'ultimo_erro', ultimo_erro) FROM integracoes_agenda WHERE cliente_id = c.cliente_id LIMIT 1),
    'chaves_api_ativas', (SELECT count(*) FROM api_chaves WHERE cliente_id = c.cliente_id AND revogada_em IS NULL),
    'avisos_eventos', (SELECT jsonb_build_object('ativo', ativo, 'servidor', substring(url FROM '^https://([^/]+)'), 'atualizado_em', atualizado_em)
                         FROM avisos_destinos WHERE cliente_id = c.cliente_id),
    'ultimos_avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('recebido_em', recebido_em, 'categoria', categoria, 'tipo', tipo) ORDER BY recebido_em DESC), '[]')
                         FROM (SELECT * FROM central_avisos WHERE cliente_id = c.cliente_id ORDER BY recebido_em DESC LIMIT 20) t),
    'pode_reenviar_onboarding', btrim(c.status) = 'Aguardando dados' AND btrim(c.interna) <> 'SIM',
    -- sql/061 (N-23, DEC-147): a pausa feita pelo painel (quando e o papel de quem pausou; nunca o nome nem o e-mail) e os
    -- 5 pedidos mais recentes de envio das conversas ao e-mail do cadastro (situação e quantidade; nunca o arquivo).
    'pausa_painel', CASE WHEN btrim(c.pausa_painel_em) <> '' THEN jsonb_build_object('em', btrim(c.pausa_painel_em),
                      'por', COALESCE((SELECT u.papel FROM painel_usuarios u WHERE u.id::text = btrim(c.pausa_painel_por)), '?')) END,
    'conversas_envios', (SELECT COALESCE(jsonb_agg(jsonb_build_object('pedido_em', e.pedido_em, 'situacao', e.situacao, 'enviado_em', e.enviado_em,
                           'mensagens', e.mensagens, 'erro', e.erro) ORDER BY e.id DESC), '[]')
                           FROM (SELECT * FROM conversas_envios x WHERE x.cliente_id = c.cliente_id ORDER BY x.id DESC LIMIT 5) e));
  -- Aba Clientes (sql/029): a parte completa só com a chave tela_cliente_completa (começa desligada).
  v := v || jsonb_build_object('suspensao_motivo', c.suspensao_motivo);
  IF rx_central_cfg('tela_cliente_completa') = 'SIM' THEN
    v := v || jsonb_build_object('completa', rx_central_ficha_completa(c));
  END IF;
  IF rx_central_cfg('tela_agregados_pacientes') = 'SIM' THEN
    v := v || jsonb_build_object('pacientes', (SELECT count(*) FROM pacientes WHERE cliente_id = c.cliente_id));
  END IF;
  RETURN jsonb_build_object('ok', true, 'cliente', v);
END $$;

-- ============================================================ 2) públicos: "fora da saúde" bloqueado no filtro e no pôr de volta (N-27)

-- rx_central_prosp_publicos copiada do sql/055. Mudanças (sql/061): as três linhas marcadas.
CREATE OR REPLACE FUNCTION rx_central_prosp_publicos(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_id text := btrim(COALESCE(d->>'id', '')); o jsonb; r jsonb; v_pag int; v_filtro text := COALESCE(d->>'filtro', ''); v_busca text := rx_texto_busca(COALESCE(d->>'busca', ''));
  v_valor text := upper(COALESCE(d->>'valor', '')); v_k int := 0; v_ct bigint; pc prosp_publico_contatos; c prosp_contatos; v_txt text; v_num numeric;
BEGIN
  IF p_acao = 'prosp_publicos' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object(
      'publicos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'situacao', p.situacao, 'versao', p.versao, 'atualizado_em', p.atualizado_em,
          'termos', cfg->'busca'->'termos', 'lugares', cfg->'busca'->'lugares', 'fuso', cfg->>'fuso', 'novos_entram', cfg->>'novos_entram',
          'numeros', rx_prosp_publico_numeros(p.id), 'conjuntos', rx_prosp_publico_conjuntos(p.id),
          'creditos', jsonb_build_object('gastos', rx_prosp_creditos_publico_mes(p.id), 'limite', (cfg->>'creditos_mes')::int))
        ORDER BY p.situacao, p.atualizado_em DESC), '[]')
        FROM (SELECT p.*, rx_prosp_config('publico', p.id) AS cfg FROM prosp_publicos p) p),
      'creditos_mes', jsonb_build_object('gastos', rx_prosp_creditos_total_mes(), 'teto', rx_prosp_creditos_teto()),
      'busca_ligada', rx_central_cfg('prosp_busca') = 'SIM', 'fusos', to_jsonb(rx_prosp_fusos()))));

  ELSIF p_acao = 'prosp_publico' THEN
    o := rx_prosp_obj('publico', v_id);
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    v_pag := CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN GREATEST(1, (d->>'pagina')::int) ELSE 1 END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('objeto', o, 'config', rx_prosp_config('publico', v_id), 'travas', rx_prosp_travas(),
      'versoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('versao', versao, 'criada_em', criada_em, 'criada_por', criada_por, 'motivo', motivo) ORDER BY versao DESC), '[]')
                    FROM prosp_versoes WHERE tipo = 'publico' AND objeto_id = v_id),
      'numeros', rx_prosp_publico_numeros(v_id), 'conjuntos', rx_prosp_publico_conjuntos(v_id), 'em_uso', rx_prosp_publico_em_uso(v_id),
      'creditos', jsonb_build_object('gastos', rx_prosp_creditos_publico_mes(v_id), 'limite', (rx_prosp_config('publico', v_id)->>'creditos_mes')::int,
                                     'total_gastos', rx_prosp_creditos_total_mes(), 'teto', rx_prosp_creditos_teto()),
      'buscas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', b.id, 'termo', b.termo, 'lugar', b.lugar, 'paginas', b.paginas, 'paginas_feitas', b.paginas_feitas,
                    'creditos', b.creditos, 'contagens', b.contagens, 'situacao', b.situacao, 'pedida_por', b.pedida_por, 'pedida_em', b.pedida_em, 'feita_em', b.feita_em) ORDER BY b.id DESC), '[]')
                 FROM (SELECT * FROM prosp_buscas b WHERE b.publico_id = v_id ORDER BY b.id DESC LIMIT 20) b),
      'pagina', v_pag,
      'contatos', (SELECT COALESCE(jsonb_agg(x.tela ORDER BY x.ordem1, x.ordem2 DESC, x.id), '[]') FROM (
          SELECT rx_prosp_contato_tela(ct, m) AS tela, ct.id, ct.apagar_em AS ordem1, ct.pontos AS ordem2, rx_prosp_contato_situacao(ct, m.selecionado) AS sit
            FROM prosp_publico_contatos m JOIN prosp_contatos ct ON ct.id = m.contato_id
           WHERE m.publico_id = v_id
             AND (v_busca = '' OR position(v_busca IN rx_texto_busca(ct.nome || ' ' || ct.cidade || ' ' || ct.bairro)) > 0)) x
         WHERE v_filtro = '' OR x.sit = v_filtro OR (v_filtro = 'bloqueado' AND x.sit IN ('nao_contatar', 'cliente', 'demonstracao', 'orgao_publico', 'fora_da_saude'))   -- sql/061 (N-27)
            OR (v_filtro = 'expirando' AND x.ordem1 <= rx_prosp_hoje() + 7 AND x.sit NOT IN ('em_conjunto', 'abordado'))
         LIMIT 50 OFFSET (v_pag - 1) * 50))));

  ELSIF p_acao = 'prosp_publico_salvar' THEN
    r := rx_prosp_salvar('publico', d, p_nav);
    IF NOT (r->>'ok')::boolean THEN RETURN rx_prosp_resp(false, r - 'ok'); END IF;
    PERFORM rx_central_registrar('prosp_salvar', jsonb_build_object('tipo', 'publico', 'id', r->>'id', 'versao', (r->>'versao')::int,
      'campos', (SELECT COALESCE(jsonb_agg(m->>0), '[]') FROM jsonb_array_elements(r->'mudancas') m)), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', r->>'id', 'versao', (r->>'versao')::int, 'mudancas', r->'mudancas', 'mensagem', 'Salvo (versão ' || (r->>'versao') || ').'),
      '✏️ Prospecção: público ' || (r->>'id') || ' salvo (versão ' || (r->>'versao') || ').');

  ELSIF p_acao = 'prosp_publico_renomear' THEN
    v_txt := btrim(COALESCE(d->>'nome', ''));
    IF length(v_txt) NOT BETWEEN 3 AND 80 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nome: de 3 a 80 letras.')); END IF;
    o := rx_prosp_obj('publico', v_id);
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    UPDATE prosp_publicos SET nome = v_txt, atualizado_em = now() WHERE id = v_id;
    PERFORM rx_central_registrar('prosp_publico', jsonb_build_object('acao', 'renomear', 'id', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', o->>'nome', 'depois', v_txt, 'mensagem', 'Nome trocado.'));

  ELSIF p_acao = 'prosp_publico_duplicar' THEN
    v_txt := rx_prosp_duplicar('publico', v_id, NULL, p_nav);
    IF v_txt IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    PERFORM rx_central_registrar('prosp_duplicar', jsonb_build_object('tipo', 'publico', 'de', v_id, 'para', v_txt), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_txt, 'mensagem', 'Cópia criada: ' || v_txt || ' (os contatos selecionados vão junto; nada foi buscado).'));

  ELSIF p_acao = 'prosp_publico_buscar' THEN
    IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A busca está desligada (chave "Busca no Google Maps" em Ajustes).')); END IF;
    r := rx_prosp_publico_pedir_buscas(v_id, p_nav);
    IF r ? 'erro' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', r->>'erro')); END IF;
    PERFORM rx_central_registrar('prosp_buscar', jsonb_build_object('publico', v_id, 'buscas', (r->>'pedidas')::int, 'puladas', (r->>'puladas')::int), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp((r->>'pedidas')::int > 0, r || jsonb_build_object('mensagem', CASE WHEN (r->>'pedidas')::int > 0
      THEN (r->>'pedidas') || ' busca(s) na fila; o workflow 50 traz uma página por rodada e acrescenta os contatos novos.'
           || CASE WHEN (r->>'puladas')::int > 0 THEN ' ' || (r->>'puladas') || ' pulada(s) (feita há menos de "não repetir").' ELSE '' END
      ELSE 'Nada a buscar: os termos e lugares foram buscados há pouco (veja "não repetir").' END));

  ELSIF p_acao IN ('prosp_publico_contato_marcar', 'prosp_publico_contatos_lote') THEN
    IF v_valor NOT IN ('SIM', 'NAO') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Valor inválido (SIM = pôr de volta, NAO = tirar).')); END IF;
    IF rx_prosp_obj('publico', v_id) IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    IF p_acao = 'prosp_publico_contato_marcar' THEN
      v_ct := CASE WHEN COALESCE(d->>'contato_id', '') ~ '^\d{1,18}$' THEN (d->>'contato_id')::bigint END;
      SELECT * INTO pc FROM prosp_publico_contatos WHERE publico_id = v_id AND contato_id = v_ct FOR UPDATE;
      IF pc.contato_id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Contato não está neste público.')); END IF;
      SELECT * INTO c FROM prosp_contatos WHERE id = v_ct;
      IF v_valor = 'SIM' AND (rx_prosp_tel_excluido(c.telefone) IS NOT NULL OR rx_prosp_orgao_publico(c.nome, c.categoria) OR rx_prosp_fora_da_saude(c.nome, c.categoria)) THEN   -- sql/061 (N-27)
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Este contato está bloqueado para sempre (não contatar, cliente, demonstração, órgão público ou fora da saúde).'));
      END IF;
      UPDATE prosp_publico_contatos SET selecionado = (v_valor = 'SIM'), mudou_em = now() WHERE publico_id = v_id AND contato_id = v_ct;
      PERFORM rx_central_registrar('prosp_publico', jsonb_build_object('acao', CASE WHEN v_valor = 'SIM' THEN 'por_de_volta' ELSE 'tirar' END, 'id', v_id, 'contato', v_ct), p_ip, p_nav, p_sessao);
      RETURN rx_prosp_resp(true, jsonb_build_object('antes', CASE WHEN pc.selecionado THEN 'SIM' ELSE 'NAO' END, 'depois', v_valor,
        'situacao', rx_prosp_contato_situacao(c, v_valor = 'SIM')));
    END IF;
    -- Em lote: os contatos da lista (até 500) ou, com "todos", o público inteiro. Pôr de volta pula os bloqueados.
    WITH alvo AS (
      SELECT m.contato_id FROM prosp_publico_contatos m JOIN prosp_contatos ct ON ct.id = m.contato_id
       WHERE m.publico_id = v_id AND m.selecionado <> (v_valor = 'SIM')
         AND (COALESCE((d->>'todos')::boolean, false) OR m.contato_id IN (SELECT x::bigint FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'contatos') = 'array' THEN d->'contatos' ELSE '[]' END) x
                                                                           WHERE x ~ '^\d{1,18}$' LIMIT 500))
         AND (v_valor = 'NAO' OR (rx_prosp_tel_excluido(ct.telefone) IS NULL AND NOT rx_prosp_orgao_publico(ct.nome, ct.categoria)
                               AND NOT rx_prosp_fora_da_saude(ct.nome, ct.categoria)))),   -- sql/061 (N-27)
    feitos AS (UPDATE prosp_publico_contatos m SET selecionado = (v_valor = 'SIM'), mudou_em = now() FROM alvo
                WHERE m.publico_id = v_id AND m.contato_id = alvo.contato_id RETURNING 1)
    SELECT count(*) INTO v_k FROM feitos;
    PERFORM rx_central_registrar('prosp_publico', jsonb_build_object('acao', CASE WHEN v_valor = 'SIM' THEN 'por_de_volta_lote' ELSE 'tirar_lote' END, 'id', v_id, 'quantos', v_k), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('quantos', v_k, 'mensagem', v_k || CASE WHEN v_valor = 'SIM' THEN ' contato(s) postos de volta.' ELSE ' contato(s) tirados.' END),
      CASE WHEN v_valor = 'SIM' AND v_k > 0 THEN '✅ Prospecção: ' || v_k || ' contato(s) postos de volta no público ' || v_id || '.' ELSE '' END);

  ELSIF p_acao = 'prosp_publico_arquivar' THEN
    o := rx_prosp_obj('publico', v_id);
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    IF v_valor = 'NAO' THEN
      UPDATE prosp_publicos SET situacao = 'ativo', atualizado_em = now() WHERE id = v_id;
    ELSE
      IF jsonb_array_length(rx_prosp_publico_conjuntos(v_id)) > 0 THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Um ou mais conjuntos usam este público: tire-o dos conjuntos antes de arquivar.'));
      END IF;
      UPDATE prosp_publicos SET situacao = 'arquivado', atualizado_em = now() WHERE id = v_id;
      UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = rx_prosp_agora(), rodando_desde = NULL
       WHERE publico_id = v_id AND situacao IN ('pedida', 'rodando');
    END IF;
    PERFORM rx_central_registrar('prosp_publico', jsonb_build_object('acao', CASE WHEN v_valor = 'NAO' THEN 'desarquivar' ELSE 'arquivar' END, 'id', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', o->>'situacao', 'depois', CASE WHEN v_valor = 'NAO' THEN 'ativo' ELSE 'arquivado' END,
      'mensagem', CASE WHEN v_valor = 'NAO' THEN 'Público de volta.' ELSE 'Público arquivado: não busca nem entrega. Os contatos seguem o prazo de 90 dias.' END));

  ELSIF p_acao = 'prosp_creditos_teto_salvar' THEN
    v_num := rx_prosp_num(d->'valor');
    IF v_num IS NULL OR v_num < 0 OR v_num > 20000 OR v_num <> trunc(v_num) THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Teto geral: de 0 a 20.000 créditos por mês.')); END IF;
    SELECT valor INTO v_txt FROM prosp_ajustes WHERE chave = 'creditos_mes_total';
    UPDATE prosp_ajustes SET valor = v_num, atualizado_em = now() WHERE chave = 'creditos_mes_total';
    PERFORM rx_central_registrar('prosp_creditos_teto', jsonb_build_object('antes', v_txt, 'depois', v_num), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', v_txt, 'depois', v_num, 'mensagem', 'Teto geral do mês: ' || v_num || ' créditos.'),
      '💳 Prospecção: teto geral de créditos do SerpAPI no mês de ' || COALESCE(v_txt, '?') || ' para ' || v_num || '.');
  END IF;
  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;

-- ============================================================ 3) MRR numa regra só (DEC-146, #82)

-- MRR numa regra só (#82): o valor do mês de uma clínica. O anual à vista guarda o total do ano: entra dividido por 12.
CREATE OR REPLACE FUNCTION rx_central_valor_mes(p_valor text, p_forma text) RETURNS numeric LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN lower(btrim(COALESCE(p_forma, ''))) = 'avista' THEN rx_central_valor(p_valor) / 12 ELSE rx_central_valor(p_valor) END;
$$;


-- rx_central_tela_inicio e rx_central_tela_dinheiro copiadas do sql/027. Mudança (sql/061): o valor do mês pela rx_central_valor_mes.
CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.*, rx_central_nome(c) AS nome, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado,
           btrim(c.status) AS st
      FROM cadastro c WHERE COALESCE(btrim(c.status), '') <> 'Dados apagados' AND COALESCE(btrim(c.interna), '') <> 'SIM'
  ), mes AS (
    SELECT cliente_id, sum(recebidas + enviadas)::int AS n FROM uso_mensagens
     WHERE dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date GROUP BY 1
  ), franquia AS (
    SELECT c.cliente_id, c.nome, COALESCE(m.n, 0) AS usadas,
           COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000) AS franquia
      FROM c LEFT JOIN mes m USING (cliente_id) WHERE c.ligado
  )
  SELECT jsonb_build_object(
    'pendencias', jsonb_build_object(
      'whatsapp_fora', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', w.cliente_id, 'nome', c.nome, 'estado', w.estado, 'desde', w.desde) ORDER BY w.desde), '[]')
                          FROM central_whatsapp w JOIN c USING (cliente_id) WHERE w.estado <> 'open' AND c.ligado),
      'suspensos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(suspenso_em))), '[]')
                      FROM c WHERE btrim(suspenso_em) <> '' AND st NOT IN ('Cancelado')),
      'aviso_atraso', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(inadimplencia_aviso))), '[]')
                         FROM c WHERE btrim(inadimplencia_aviso) <> '' AND btrim(suspenso_em) = ''),
      'onboarding_vencido', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'venceu', rx_central_dia(onboarding_expira))), '[]')
                               FROM c WHERE st = 'Aguardando dados' AND rx_central_dia(onboarding_expira) < rx_central_hoje()),
      'franquia_80', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'usadas', usadas, 'franquia', franquia) ORDER BY usadas::numeric / franquia DESC), '[]')
                        FROM franquia WHERE usadas >= franquia * 0.8),
      'falhas_24h', (SELECT count(*) FROM central_falhas WHERE quando > now() - interval '24 hours'),
      'integracoes_com_erro', (SELECT count(*) FROM integracoes_agenda i JOIN c USING (cliente_id) WHERE i.ativo AND COALESCE(i.ultimo_erro, '') <> ''),
      'avisos_eventos_desistidos_7d', (SELECT count(*) FROM avisos_saida WHERE status = 'desistiu' AND criado_em > now() - interval '7 days'),
      'pedidos_demonstracao_7d', (SELECT count(*) FROM pedidos_demonstracao WHERE criado_em > now() - interval '7 days'),
      'cancelamentos_agendados', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'em', rx_central_dia(cancelar_em))), '[]')
                                    FROM c WHERE rx_central_dia(cancelar_em) IS NOT NULL AND st <> 'Cancelado')
    ),
    'numeros', jsonb_build_object(
      'pagantes_no_ar', (SELECT count(*) FROM c WHERE modal = 'contratado' AND ligado),
      'receita_mensal', (SELECT COALESCE(sum(rx_central_valor_mes(valor_mensal, _forma_pagamento)), 0)::numeric(12,2)   -- sql/061: MRR numa regra só
                           FROM c WHERE modal = 'contratado' AND ligado),
      'em_teste', (SELECT count(*) FROM c WHERE modal = 'teste' AND ligado),
      'em_implantacao', (SELECT count(*) FROM c WHERE modal = 'contratado' AND btrim(data_golive) = '' AND st IN ('Pago', 'Aguardando dados', 'Em implantação')),
      'mensagens_hoje', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens WHERE dia = rx_central_hoje()),
      'falhas_hoje', (SELECT count(*) FROM central_falhas WHERE (quando AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()),
      'avisos_hoje', (SELECT count(*) FROM central_avisos WHERE (recebido_em AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()),
      'asaas_ambiente', rx_central_cfg('asaas_ambiente')
    ),
    'funil_30d', rx_central_funil_dias(30),
    'ultimos_avisos', (SELECT COALESCE(jsonb_agg(x ORDER BY x->>'recebido_em' DESC), '[]') FROM (
                         SELECT jsonb_build_object('recebido_em', a.recebido_em, 'categoria', a.categoria, 'tipo', a.tipo, 'cliente_id', a.cliente_id,
                                                   'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = a.cliente_id LIMIT 1)) AS x
                           FROM central_avisos a ORDER BY a.recebido_em DESC LIMIT 10) t)
  );
$$;

CREATE OR REPLACE FUNCTION rx_central_tela_dinheiro() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.*, rx_central_nome(c) AS nome, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado,
           btrim(c.status) AS st, rx_central_valor(c.valor_mensal) AS v,
           rx_central_valor_mes(c.valor_mensal, c._forma_pagamento) AS v_mes   -- sql/061: MRR numa regra só
      FROM cadastro c WHERE COALESCE(btrim(c.status), '') NOT IN ('Dados apagados', 'Cancelado') AND COALESCE(btrim(c.interna), '') <> 'SIM')
  SELECT jsonb_build_object(
    'asaas_ambiente', rx_central_cfg('asaas_ambiente'),
    'pagantes_no_ar', (SELECT count(*) FROM c WHERE modal = 'contratado' AND ligado),
    'receita_mensal', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM c WHERE modal = 'contratado' AND ligado),
    'em_teste', (SELECT count(*) FROM c WHERE modal = 'teste' AND ligado),
    'em_implantacao', (SELECT count(*) FROM c WHERE modal = 'contratado' AND btrim(data_golive) = '' AND st IN ('Pago', 'Aguardando dados', 'Em implantação')),
    'pagantes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'plano', btrim(plano), 'valor_mensal', v,
                   'valor_no_mes', round(v_mes, 2), 'ciclo', _ciclo, 'forma', _forma_pagamento, 'ultimo_pagamento', rx_central_dia(asaas_ultimo_pagamento))
                   ORDER BY v_mes DESC), '[]') FROM c WHERE modal = 'contratado' AND ligado),
    'testes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'plano', btrim(plano), 'fim_teste', rx_central_dia(trial_fim))
                 ORDER BY rx_central_dia(trial_fim)), '[]') FROM c WHERE modal = 'teste' AND ligado),
    'aviso_atraso', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(inadimplencia_aviso))), '[]')
                       FROM c WHERE btrim(inadimplencia_aviso) <> '' AND btrim(suspenso_em) = ''),
    'suspensos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'desde', rx_central_dia(suspenso_em))), '[]')
                    FROM c WHERE btrim(suspenso_em) <> ''),
    'cancelamentos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'em', rx_central_dia(cancelar_em))
                        ORDER BY rx_central_dia(cancelar_em)), '[]') FROM c WHERE rx_central_dia(cancelar_em) IS NOT NULL),
    'receita_12_meses', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'receita_mensal', dados->'receita_mensal', 'pagantes', dados->'pagantes_no_ar') ORDER BY dia), '[]')
                           FROM indicadores_dia WHERE dia > rx_central_hoje() - 365 AND extract(day FROM dia + 1) = 1));
$$;

-- ============================================================ 4) IA da Central: o que nunca vai à IA (DEC-145)

-- Máscara de um texto: e-mail vira "a•••@dominio" e qualquer sequência de 8 ou mais dígitos (telefone, CPF, CNPJ, com ou
-- sem pontos, traços, barras, parênteses e espaços) vira "[número oculto]". Datas e horas (AAAA-MM-DD, HH:MM) ficam.
CREATE OR REPLACE FUNCTION rx_central_ia_mascarar(p text) RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE v text := COALESCE(p, ''); m text;
BEGIN
  v := regexp_replace(v, '([A-Za-z0-9])[A-Za-z0-9._%+-]*@([A-Za-z0-9.-]+\.[A-Za-z]{2,})', '\1•••@\2', 'g');
  FOR m IN SELECT DISTINCT x[1] FROM regexp_matches(v, '(\+?\(?\d[\d .()/-]*\d)', 'g') x LOOP
    IF length(regexp_replace(m, '\D', '', 'g')) >= 8
       AND m !~ '^\d{4}-\d{2}-\d{2}( \d{1,2})?$' AND m !~ '^\d{2}/\d{2}/\d{4}( \d{1,2})?$' THEN
      v := replace(v, m, '[número oculto]');
    END IF;
  END LOOP;
  RETURN v;
END $$;

-- Limpeza de qualquer resultado antes de ir à IA (leituras, propostas e o antes/depois): tira as chaves do "nunca" (CPF,
-- CNPJ, senhas, tokens, chaves, segredos, IP, sessões, e textos livres que podem trazer dado de paciente: erros de
-- integração, respostas de fornecedores, conversas e históricos) e mascara e-mails e números em todo texto que sobra.
CREATE OR REPLACE FUNCTION rx_central_ia_fora(p_chave text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT lower(p_chave) ~ '(^|_)(cpf|cnpj|senha|senhas|token|segredo|secret|hash|lembranca|sessao|sessoes|ip|ips)(_|$)'
      OR lower(p_chave) ~ '^(chave_api|api_key|chaves|chave_integracao|ultimo_erro|erro|erros|resposta|respostas|conversa|conversas|historico|mensagens_texto|texto_mensagem|detalhe|navegador|user_agent|codigo|desafio|link|url|anotacao|anotacoes|agendamento)$';
$$;
CREATE OR REPLACE FUNCTION rx_central_ia_limpar(p jsonb) RETURNS jsonb LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE r jsonb; k text; v jsonb;
BEGIN
  IF p IS NULL THEN RETURN NULL; END IF;
  CASE jsonb_typeof(p)
    WHEN 'object' THEN
      r := '{}';
      FOR k, v IN SELECT * FROM jsonb_each(p) LOOP
        IF NOT rx_central_ia_fora(k) THEN r := r || jsonb_build_object(k, rx_central_ia_limpar(v)); END IF;
      END LOOP;
      RETURN r;
    WHEN 'array' THEN
      RETURN COALESCE((SELECT jsonb_agg(rx_central_ia_limpar(e) ORDER BY i) FROM jsonb_array_elements(p) WITH ORDINALITY t(e, i)), '[]');
    WHEN 'string' THEN
      RETURN to_jsonb(rx_central_ia_mascarar(p #>> '{}'));
    ELSE RETURN p;
  END CASE;
END $$;

-- ============================================================ 5) IA da Central: tabelas (DEC-145)

-- Pergunta em andamento: a conversa com a OpenAI (o pedido, as ferramentas e os resultados, já limpos). Apagada quando a
-- resposta volta à Central, ou em 10 minutos. A resposta da IA nunca é guardada.
CREATE TABLE IF NOT EXISTS central_ia_pedidos (
  id             bigserial   PRIMARY KEY,                    -- número do pedido (o 04 passa só ele ao 06)
  sessao_id      bigint      NOT NULL,                       -- sessão da Central que perguntou (as ferramentas usam esta, nunca uma vinda da IA)
  registro_id    bigint,                                     -- linha "assistente_pergunta" do central_registro
  criado_em      timestamptz NOT NULL DEFAULT now(),         -- quando
  rodada         int         NOT NULL DEFAULT 1,             -- quantas vezes a OpenAI foi chamada (até 4)
  mensagens      jsonb       NOT NULL DEFAULT '[]',          -- a conversa (sistema, pergunta, chamadas e resultados das ferramentas)
  tokens_entrada int         NOT NULL DEFAULT 0,             -- consumo somado das rodadas
  tokens_saida   int         NOT NULL DEFAULT 0,             -- consumo somado das rodadas
  propostas      bigint[]    NOT NULL DEFAULT '{}'           -- propostas criadas nesta pergunta
);
COMMENT ON TABLE central_ia_pedidos IS 'IA da Central (DEC-145): pergunta em andamento; apagada quando a resposta volta, ou em 10 minutos. Sem a resposta.';

-- Proposta de mudança feita pela IA. Só roda pelo 04 depois do "Confirmar" na tela (proposta_confirmar), com o nível e as
-- chaves da ação (DEC-085). "dados" fica só no banco: o que volta à IA e à tela é o antes e o depois limpos. 12 meses.
CREATE TABLE IF NOT EXISTS central_ia_propostas (
  id            bigserial   PRIMARY KEY,                     -- número da proposta
  sessao_id     bigint      NOT NULL,                        -- sessão que pediu (só ela confirma)
  registro_id   bigint,                                      -- pergunta que gerou a proposta
  acao          text        NOT NULL,                        -- ação da Central (lista de rx_central_ia_acoes)
  dados         jsonb       NOT NULL DEFAULT '{}',           -- o pedido da ação, como a tela mandaria
  resumo        text        NOT NULL DEFAULT '',             -- uma frase da IA (até 300 letras, mascarada)
  antes         jsonb       NOT NULL DEFAULT '{}',           -- calculado pelo banco, já limpo
  depois        jsonb       NOT NULL DEFAULT '{}',           -- calculado pelo banco, já limpo
  nivel         int         NOT NULL DEFAULT 1,              -- nível de confirmação da ação (DEC-066)
  nome_nivel3   text        NOT NULL DEFAULT '',             -- no nível 3, o nome a digitar (clínica, campanha…)
  criada_em     timestamptz NOT NULL DEFAULT now(),          -- quando
  vence_em      timestamptz NOT NULL DEFAULT now() + interval '30 minutes', -- depois disso, não roda mais
  situacao      text        NOT NULL DEFAULT 'aberta'        -- aberta, confirmada, descartada ou vencida
                CHECK (situacao IN ('aberta', 'confirmada', 'descartada', 'vencida')),
  decidida_em   timestamptz                                  -- quando foi confirmada ou descartada
);
CREATE INDEX IF NOT EXISTS central_ia_propostas_dia ON central_ia_propostas (criada_em);
COMMENT ON TABLE central_ia_propostas IS 'IA da Central (DEC-145): propostas de mudança; só rodam depois do Confirmar na tela. 12 meses.';

-- Chaves: a Política v18 está no ar (assistente_politica, só por SQL); a tela da IA e a de Métricas começam desligadas.
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('assistente_politica', 'SIM', 'IA da Central: a Política v18 (que declara o envio de dados de clientes à OpenAI) está no ar (DEC-144, DEC-145)', 4, true),
  ('tela_assistente', 'NAO', 'IA da Central: o assistente ao lado da Central (ligar = nível 2; só com a Política v18, DEC-145)', 4, false),
  ('tela_metricas', 'NAO', 'Análise › Métricas (DEC-146)', 4, false)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 6) IA da Central: o que ela lê e o que ela pode propor (DEC-145)

-- Leituras: as telas da Central menos o que fica fora (segurança: sessões, aparelhos, registro e histórico do painel;
-- números e conversas da prospecção; chaves da API; dados protegidos; agregados de pacientes; o que já é IA).
CREATE OR REPLACE FUNCTION rx_central_ia_leituras() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'funil_completo', 'metricas',
    'prosp_inicio', 'prosp_objeto', 'prosp_leads', 'prosp_relatorio', 'prosp_buscas', 'prosp_regras', 'prosp_publicos', 'prosp_publico',
    'dem_lista'];
$$;

-- Ações que a IA pode propor: as edições com nível da Central (rx_central_niveis) e o liga/desliga de chaves, menos as de
-- fora: segurança e acessos (links do painel), dados protegidos, chaves e destinos da API, números da prospecção,
-- exportar, a clínica de teste da cobrança, o que já é IA e o link de "ver como o médico vê".
CREATE OR REPLACE FUNCTION rx_central_ia_acoes() RETURNS text[] LANGUAGE sql STABLE AS $$
  SELECT ARRAY(SELECT k FROM jsonb_object_keys(rx_central_niveis()->'acoes') k
                WHERE k <> ALL (ARRAY['cliente_editar_empresa', 'chave_api_criar', 'chave_api_revogar', 'chave_api_limites',
                  'aviso_destino_definir', 'aviso_destino_desligar', 'cobranca_teste_definir', 'link_painel_reenviar', 'link_painel_novo',
                  'link_conectar_reenviar', 'prosp_exportar', 'prosp_simular', 'prosp_sugerir', 'dem_ver'])
                  AND k NOT LIKE 'prosp\_numero\_%'
                ORDER BY k) || ARRAY['ligar_chave'];
$$;

-- As chaves que a IA pode propor ligar ou desligar (lista do que PODE, não do que não pode): as telas comuns, as edições
-- cujas ações ela pode propor e as da prospecção e da demonstração. Ficam fora (#186: segurança, dados protegidos,
-- pacientes e a clínica de teste da cobrança) tela_cliente_sensivel, tela_cliente_completa, tela_cliente_asaas,
-- tela_registro, tela_sessoes, tela_chaves_api, tela_agregados_pacientes, painel_link_antigo, chatwoot_webhook_modo,
-- asaas_ambiente, cobranca_teste_cliente, as do próprio assistente, prosp_ia, as "só por SQL" e toda chave nova até
-- entrar aqui num SQL.
CREATE OR REPLACE FUNCTION rx_central_ia_chaves() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['tela_inicio', 'tela_clientes', 'tela_dinheiro', 'tela_uso', 'tela_sistema', 'tela_sistema_github', 'tela_avisos',
    'tela_funil', 'tela_funil_completo', 'tela_metricas', 'tela_prospeccao', 'tela_demonstracoes',
    'editar_assistente', 'editar_configuracoes', 'editar_recursos', 'editar_limites', 'editar_onboarding', 'editar_plano',
    'editar_preco', 'editar_cobranca', 'editar_teste', 'editar_situacao', 'editar_prospeccao', 'editar_demonstracoes',
    'liberar_recursos', 'prosp_busca', 'prosp_disparo', 'demo_links'];
$$;

-- Lê uma tela para a IA, com as mesmas chaves da tela e já limpa. A sessão vem do pedido (nunca da IA).
CREATE OR REPLACE FUNCTION rx_central_ia_ler(p_sessao bigint, p_tela text, p_args jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE a jsonb := COALESCE(p_args, '{}'); v_chave text; r jsonb;
BEGIN
  IF NOT (COALESCE(p_tela, '') = ANY (rx_central_ia_leituras())) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta tela fica fora do assistente.');
  END IF;
  IF p_tela LIKE 'prosp\_%' THEN
    r := rx_central_prosp(p_tela, a, p_sessao, '', 'assistente') -> 'resposta';
  ELSIF p_tela = 'dem_lista' THEN
    r := rx_central_demonstracoes(p_tela, a, p_sessao, '', 'assistente') -> 'resposta';
  ELSE
    v_chave := CASE p_tela WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
      WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
      WHEN 'funil' THEN 'tela_funil' WHEN 'funil_completo' THEN 'tela_funil_completo' WHEN 'metricas' THEN 'tela_metricas' END;
    IF rx_central_cfg(v_chave) <> 'SIM' THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta tela está desligada nos Ajustes da Central (' || v_chave || ').');
    END IF;
    r := CASE p_tela
      WHEN 'inicio' THEN rx_central_tela_inicio() WHEN 'clientes' THEN rx_central_tela_clientes()
      WHEN 'cliente' THEN rx_central_tela_cliente(COALESCE(a->>'cliente_id', ''))
      WHEN 'dinheiro' THEN rx_central_tela_dinheiro() WHEN 'uso' THEN rx_central_tela_uso() WHEN 'sistema' THEN rx_central_tela_sistema()
      WHEN 'avisos' THEN rx_central_tela_avisos(a) WHEN 'funil' THEN rx_central_tela_funil()
      WHEN 'funil_completo' THEN rx_central_tela_funil_completo() WHEN 'metricas' THEN rx_central_metricas() END;
  END IF;
  RETURN rx_central_ia_limpar(COALESCE(r, jsonb_build_object('ok', false, 'mensagem', 'Nada encontrado.')));
END $$;

-- O "antes" de uma ação, calculado pelo banco: a clínica (nome, situação, plano) e os valores de hoje dos campos que a ação
-- muda; a chave e o valor de hoje; o registro que um "desfazer" desfaria. Sempre passado pela limpeza depois.
CREATE OR REPLACE FUNCTION rx_central_ia_antes(p_acao text, d jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; r jsonb := '{}'; v_cad jsonb;
BEGIN
  IF p_acao = 'ligar_chave' THEN
    RETURN jsonb_build_object('chave', d->>'chave', 'valor', (SELECT valor FROM central_config WHERE chave = d->>'chave'));
  END IF;
  IF p_acao = 'desfazer' THEN
    RETURN (SELECT jsonb_build_object('registro', id, 'evento', evento, 'quando', quando) FROM central_registro
             WHERE id = CASE WHEN COALESCE(d->>'registro_id', '') ~ '^\d{1,18}$' THEN (d->>'registro_id')::bigint END);
  END IF;
  IF COALESCE(d->>'cliente_id', '') <> '' THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = d->>'cliente_id' ORDER BY row_number LIMIT 1;
    IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('erro_clinica', 'Clínica não encontrada.'); END IF;
    v_cad := to_jsonb(c);
    r := jsonb_build_object('clinica', rx_central_nome(c), 'situacao', btrim(c.status), 'plano', btrim(c.plano), 'ativo', upper(btrim(c.ativo)) = 'SIM',
      'cancelar_em', NULLIF(btrim(c.cancelar_em), ''));
    IF jsonb_typeof(d->'campos') = 'object' THEN
      r := r || jsonb_build_object('campos', (SELECT COALESCE(jsonb_object_agg(k, v_cad->k), '{}') FROM jsonb_object_keys(d->'campos') k));
    END IF;
    IF p_acao IN ('recurso_liberar', 'recurso_revogar') THEN r := r || jsonb_build_object('recursos', rx_recursos(c)); END IF;
  ELSIF COALESCE(d->>'id', '') <> '' THEN
    r := jsonb_build_object('id', d->>'id');
  END IF;
  RETURN r;
END $$;

-- A IA propõe; o banco confere a ação, calcula o antes e o depois, guarda e devolve só o que é limpo. Nunca executa.
-- Limites: 30 propostas por dia e 5 por pergunta.
CREATE OR REPLACE FUNCTION rx_central_ia_propor(p_pedido bigint, p_acao text, p_dados jsonb, p_resumo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p central_ia_pedidos; d jsonb := COALESCE(p_dados, '{}'); v_nivel int; v_nome text; v_antes jsonb; v_depois jsonb; v_id bigint; c cadastro;
BEGIN
  SELECT * INTO p FROM central_ia_pedidos WHERE id = p_pedido FOR UPDATE;
  IF p.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Pedido vencido.'); END IF;
  IF jsonb_typeof(d) <> 'object' OR NOT (COALESCE(p_acao, '') = ANY (rx_central_ia_acoes())) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta ação fica fora do assistente: o Jean faz pela tela.');
  END IF;
  -- Só as chaves da lista do que pode (rx_central_ia_chaves) e, mesmo nela, nunca uma "só por SQL".
  IF p_acao = 'ligar_chave' AND (NOT (COALESCE(d->>'chave', '') = ANY (rx_central_ia_chaves()))
     OR NOT EXISTS (SELECT 1 FROM central_config WHERE chave = d->>'chave' AND NOT so_por_sql)) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta chave fica fora do assistente.');
  END IF;
  -- Nada do "nunca" entra numa proposta (nem um CPF ou uma senha que a IA inventasse), e nada mascarado vira dado gravado
  -- (o que a IA viu mascarado não é o valor de verdade).
  IF EXISTS (SELECT 1 FROM jsonb_object_keys(d) k WHERE rx_central_ia_fora(k))
     OR (jsonb_typeof(d->'campos') = 'object' AND EXISTS (SELECT 1 FROM jsonb_object_keys(d->'campos') k WHERE rx_central_ia_fora(k))) THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'A proposta mexe num dado que fica fora do assistente: o Jean faz pela tela.');
  END IF;
  IF d::text ~ '•••|\[número oculto\]' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'A proposta tem um dado mascarado: peça ao Jean para preencher na tela.');
  END IF;
  IF cardinality(p.propostas) >= 5 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Limite de 5 propostas por pergunta.'); END IF;
  IF (SELECT count(*) FROM central_ia_propostas WHERE (criada_em AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()) >= 30 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Limite de 30 propostas por dia.');
  END IF;
  d := d - 'confirmacao' - 'confirmacao_nome' - 'confirmacao_cliente';
  FOR v_nome IN SELECT k FROM jsonb_object_keys(d) k WHERE k LIKE '\_%' LOOP d := d - v_nome; END LOOP;
  v_antes := rx_central_ia_antes(p_acao, d);
  IF v_antes ? 'erro_clinica' THEN RETURN jsonb_build_object('ok', false, 'mensagem', v_antes->>'erro_clinica'); END IF;
  v_nivel := CASE WHEN p_acao = 'ligar_chave' THEN CASE WHEN upper(COALESCE(d->>'valor', '')) <> 'SIM' THEN 1
                                                    WHEN d->>'chave' = 'prosp_disparo' THEN 3
                                                    WHEN d->>'chave' IN ('prosp_busca', 'demo_links') THEN 2 ELSE 1 END
                  ELSE rx_central_nivel(p_acao, d) END;
  v_nivel := COALESCE(v_nivel, 1);
  v_nome := '';
  IF v_nivel = 3 THEN
    IF p_acao LIKE 'prosp\_%' OR (p_acao = 'ligar_chave' AND d->>'chave' = 'prosp_disparo') THEN
      v_nome := COALESCE(CASE WHEN p_acao = 'ligar_chave' THEN 'Disparo de prospecção' ELSE rx_prosp_nome_nivel3(p_acao, d) END, '');
    ELSIF p_acao = 'dem_apagar' THEN
      SELECT clinica INTO v_nome FROM demonstracoes WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
    ELSE
      SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1;
      v_nome := COALESCE(rx_central_nome(c), '');
    END IF;
  END IF;
  v_depois := CASE WHEN jsonb_typeof(d->'campos') = 'object' THEN jsonb_build_object('campos', d->'campos') || (d - 'campos') ELSE d END;
  INSERT INTO central_ia_propostas (sessao_id, registro_id, acao, dados, resumo, antes, depois, nivel, nome_nivel3)
  VALUES (p.sessao_id, p.registro_id, p_acao, d, left(rx_central_ia_mascarar(COALESCE(p_resumo, '')), 300),
          rx_central_ia_limpar(v_antes), rx_central_ia_limpar(v_depois), v_nivel, COALESCE(v_nome, ''))
  RETURNING id INTO v_id;
  UPDATE central_ia_pedidos SET propostas = propostas || v_id WHERE id = p.id;
  RETURN jsonb_build_object('ok', true, 'proposta_id', v_id, 'nivel', v_nivel, 'antes', rx_central_ia_limpar(v_antes), 'depois', rx_central_ia_limpar(v_depois),
    'mensagem', 'Proposta guardada. Ela só roda depois que o Jean tocar em Confirmar na tela' || CASE WHEN v_nivel = 3 THEN ' e digitar o nome.' ELSE '.' END);
END $$;

-- ============================================================ 7) IA da Central: a conversa com a OpenAI (workflow 06)

-- Mesmo modelo do 10 e do 13 (#186, seção 3).
CREATE OR REPLACE FUNCTION rx_central_ia_modelo() RETURNS text LANGUAGE sql IMMUTABLE AS $$ SELECT 'gpt-5.6-luna'; $$;

CREATE OR REPLACE FUNCTION rx_central_ia_prompt() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'Você é o assistente da Central RXSync, a ferramenta interna em que o Jean (dono da RXSync) administra as clínicas clientes. '
    || 'Hoje é ' || to_char(rx_central_hoje(), 'DD/MM/YYYY') || ' (horário de Brasília).' || E'\n\n'
    || 'Regras fixas:' || E'\n'
    || '- Responda em português do Brasil, curto e direto, em tópicos quando ajudar.' || E'\n'
    || '- Use só o que as ferramentas devolverem e diga de que tela veio cada número. Se não souber, diga que não sabe.' || E'\n'
    || '- Para mudar qualquer coisa, use a ferramenta "propor". Nada muda sem o Jean tocar em Confirmar na tela; nunca diga que já mudou.' || E'\n'
    || '- Nunca peça, mostre nem tente descobrir CPF, CNPJ, senhas, chaves, tokens, dados de pacientes, o texto das conversas da prospecção ou do teste ao vivo do site. '
    || 'Os e-mails e números aparecem mascarados de propósito: não tente adivinhar o valor completo.' || E'\n'
    || '- Segurança (senha, sair, aparelhos, acessos), números de WhatsApp da prospecção, chaves da API e exportar ficam fora: diga ao Jean para usar a tela.' || E'\n'
    || '- Você não dá orientação clínica, diagnóstico nem prescrição.';
$$;

CREATE OR REPLACE FUNCTION rx_central_ia_ferramentas() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_array(
    jsonb_build_object('type', 'function', 'function', jsonb_build_object('name', 'ler',
      'description', 'Lê uma tela da Central (os dados já vêm sem CPF, CNPJ, senhas, chaves e dados de pacientes, com e-mails e números mascarados).',
      'parameters', jsonb_build_object('type', 'object', 'properties', jsonb_build_object(
        'tela', jsonb_build_object('type', 'string', 'enum', to_jsonb(rx_central_ia_leituras())),
        'cliente_id', jsonb_build_object('type', 'string', 'description', 'Para a tela "cliente": o código da clínica (CLI-...), da lista "clientes".'),
        'id', jsonb_build_object('type', 'string', 'description', 'Para prosp_objeto, prosp_publico, prosp_relatorio: o id do objeto.'),
        'filtro', jsonb_build_object('type', 'string'), 'pagina', jsonb_build_object('type', 'integer')),
        'required', jsonb_build_array('tela')))),
    jsonb_build_object('type', 'function', 'function', jsonb_build_object('name', 'propor',
      'description', 'Propõe uma mudança ao Jean. Não executa: o banco calcula o antes e o depois, e a mudança só roda depois do Confirmar na tela.',
      'parameters', jsonb_build_object('type', 'object', 'properties', jsonb_build_object(
        'acao', jsonb_build_object('type', 'string', 'enum', to_jsonb(rx_central_ia_acoes())),
        'dados', jsonb_build_object('type', 'object', 'description', 'O pedido da ação, como a tela mandaria (ex.: {"cliente_id": "CLI-...", "campos": {...}}). Para ligar_chave: {"chave": ..., "valor": "SIM" ou "NAO"}, só com uma destas chaves: '
          || array_to_string(rx_central_ia_chaves(), ', ') || '.'),
        'resumo', jsonb_build_object('type', 'string', 'description', 'Uma frase que explica a mudança.')),
        'required', jsonb_build_array('acao', 'dados', 'resumo')))));
$$;

-- O corpo do pedido à OpenAI desta rodada (o 06 só manda). Na 4ª rodada, a IA precisa responder sem ferramentas.
CREATE OR REPLACE FUNCTION rx_central_ia_pegar(p_id bigint) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('model', rx_central_ia_modelo(), 'reasoning_effort', 'none', 'max_completion_tokens', 1500,
           'messages', mensagens, 'tools', rx_central_ia_ferramentas(), 'tool_choice', CASE WHEN rodada >= 4 THEN 'none' ELSE 'auto' END)
    FROM central_ia_pedidos WHERE id = p_id AND criado_em > now() - interval '10 minutes';
$$;

-- Fim de uma pergunta: soma o consumo no registro (sem a resposta), apaga o pedido e devolve o que vai à página.
CREATE OR REPLACE FUNCTION rx_central_ia_fim(p central_ia_pedidos, p_ok boolean, p_texto text, p_tipo_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  UPDATE central_registro SET detalhe = detalhe || jsonb_build_object('tokens_entrada', p.tokens_entrada, 'tokens_saida', p.tokens_saida,
      'rodadas', p.rodada, 'propostas', cardinality(p.propostas), 'situacao', CASE WHEN p_ok THEN 'respondida' ELSE 'falhou' END)
      || CASE WHEN p_ok THEN '{}'::jsonb ELSE jsonb_build_object('erro_tipo', left(COALESCE(p_tipo_erro, ''), 60)) END
   WHERE id = p.registro_id;
  DELETE FROM central_ia_pedidos WHERE id = p.id;
  IF NOT p_ok THEN
    RETURN jsonb_build_object('fim', true, 'ok', false, 'erro_tipo', left(COALESCE(p_tipo_erro, 'desconhecido'), 60),
      'mensagem', 'O assistente não respondeu agora. Tente de novo em instantes.');
  END IF;
  RETURN jsonb_build_object('fim', true, 'ok', true, 'texto', left(rx_central_ia_mascarar(COALESCE(p_texto, '')), 4000),
    'tokens_entrada', p.tokens_entrada, 'tokens_saida', p.tokens_saida,
    'propostas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', x.id, 'acao', x.acao, 'resumo', x.resumo, 'nivel', x.nivel, 'antes', x.antes,
                     'depois', x.depois, 'nome_nivel3', x.nome_nivel3, 'vence_em', x.vence_em) ORDER BY x.id), '[]')
                    FROM central_ia_propostas x WHERE x.id = ANY (p.propostas)));
END $$;

-- Uma rodada: lê a resposta da OpenAI (só a mensagem e o consumo, que o 06 separou). Com chamadas de ferramenta, roda cada
-- uma aqui (com a sessão do pedido), junta os resultados limpos e devolve o próximo pedido; com texto, termina.
CREATE OR REPLACE FUNCTION rx_central_ia_passo(p_id bigint, p_resposta jsonb, p_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p central_ia_pedidos; m jsonb := p_resposta -> 'message'; t jsonb; v_args jsonb; v_res jsonb; v_txt text; n int := 0;
BEGIN
  SELECT * INTO p FROM central_ia_pedidos WHERE id = p_id FOR UPDATE;
  IF p.id IS NULL OR p.criado_em < now() - interval '10 minutes' THEN
    RETURN jsonb_build_object('fim', true, 'ok', false, 'vencido', true, 'mensagem', 'A pergunta venceu. Tente de novo.');
  END IF;
  UPDATE central_ia_pedidos SET tokens_entrada = tokens_entrada + COALESCE((p_resposta #>> '{usage,prompt_tokens}')::int, 0),
         tokens_saida = tokens_saida + COALESCE((p_resposta #>> '{usage,completion_tokens}')::int, 0)
   WHERE id = p.id RETURNING * INTO p;
  IF COALESCE(p_erro, '') <> '' OR jsonb_typeof(m) <> 'object' THEN
    RETURN rx_central_ia_fim(p, false, NULL, COALESCE(NULLIF(p_erro, ''), 'openai sem resposta'));
  END IF;
  IF jsonb_typeof(m->'tool_calls') = 'array' AND jsonb_array_length(m->'tool_calls') > 0 AND p.rodada < 4 THEN
    p.mensagens := p.mensagens || jsonb_build_array(jsonb_build_object('role', 'assistant', 'content', COALESCE(m->>'content', ''), 'tool_calls',
      (SELECT jsonb_agg(x) FROM (SELECT x FROM jsonb_array_elements(m->'tool_calls') x LIMIT 6) s)));
    FOR t IN SELECT x FROM jsonb_array_elements(m->'tool_calls') x LIMIT 6 LOOP
      n := n + 1;
      BEGIN v_args := (t #>> '{function,arguments}')::jsonb; EXCEPTION WHEN others THEN v_args := '{}'; END;
      IF jsonb_typeof(v_args) <> 'object' THEN v_args := '{}'; END IF;
      v_res := CASE t #>> '{function,name}'
        WHEN 'ler' THEN rx_central_ia_ler(p.sessao_id, v_args->>'tela', v_args - 'tela')
        WHEN 'propor' THEN rx_central_ia_propor(p.id, v_args->>'acao', CASE WHEN jsonb_typeof(v_args->'dados') = 'object' THEN v_args->'dados' ELSE '{}' END, v_args->>'resumo')
        ELSE jsonb_build_object('ok', false, 'mensagem', 'Ferramenta desconhecida.') END;
      v_txt := v_res::text;
      IF length(v_txt) > 12000 THEN v_txt := left(v_txt, 12000) || ' … (resultado cortado: peça uma tela mais específica)'; END IF;
      p.mensagens := p.mensagens || jsonb_build_array(jsonb_build_object('role', 'tool', 'tool_call_id', COALESCE(t->>'id', 'x' || n), 'content', v_txt));
    END LOOP;
    UPDATE central_ia_pedidos SET mensagens = p.mensagens, rodada = rodada + 1 WHERE id = p.id;
    RETURN jsonb_build_object('fim', false, 'pedido', rx_central_ia_pegar(p.id));
  END IF;
  IF btrim(COALESCE(m->>'content', '')) = '' THEN RETURN rx_central_ia_fim(p, false, NULL, 'openai resposta vazia'); END IF;
  RETURN rx_central_ia_fim(p, true, m->>'content', NULL);
END $$;

-- ============================================================ 8) Análise › Métricas (DEC-146)

-- As 8 métricas (decisão do Jean de 23/10/2026). Sem a clínica interna.
CREATE OR REPLACE FUNCTION rx_central_metricas() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT c.*, lower(btrim(c.modalidade)) AS modal, upper(btrim(c.ativo)) = 'SIM' AS ligado, btrim(c.status) AS st,
           rx_central_valor_mes(c.valor_mensal, c._forma_pagamento) AS v_mes,
           CASE WHEN lower(btrim(c._forma_pagamento)) = 'avista' THEN 'anual_a_vista' WHEN lower(btrim(c._ciclo)) = 'anual' THEN 'anual_parcelado' ELSE 'mensal' END AS tipo
      FROM cadastro c WHERE COALESCE(btrim(c.interna), '') <> 'SIM'),
  pag AS (SELECT * FROM c WHERE modal = 'contratado' AND ligado AND st NOT IN ('Dados apagados', 'Cancelado')),
  mes AS (SELECT date_trunc('month', rx_central_hoje())::date AS ini),
  tok AS (
    SELECT COALESCE((SELECT sum(tokens_entrada) FROM prosp_mensagens, mes WHERE criada_em >= mes.ini), 0) AS p_in,
           COALESCE((SELECT sum(tokens_saida) FROM prosp_mensagens, mes WHERE criada_em >= mes.ini), 0) AS p_out,
           COALESCE((SELECT sum((detalhe->>'tokens_entrada')::int) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini), 0) AS c_in,
           COALESCE((SELECT sum((detalhe->>'tokens_saida')::int) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini), 0) AS c_out,
           COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_entrada'), 0) AS pr_in,
           COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_saida'), 0) AS pr_out)
  SELECT jsonb_build_object(
    'mrr', jsonb_build_object('total', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag),
      'mensal', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'mensal'),
      'anual_parcelado', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'anual_parcelado'),
      'anual_a_vista_mes', (SELECT COALESCE(sum(v_mes), 0)::numeric(12,2) FROM pag WHERE tipo = 'anual_a_vista'),
      'regra', 'Clínicas contratadas e no ar; o anual à vista entra dividido por 12.'),
    'pagantes_no_ar', (SELECT count(*) FROM pag),
    'ticket_medio', (SELECT CASE WHEN count(*) > 0 THEN round(sum(v_mes) / count(*), 2) END FROM pag),
    'cancelamentos_mes', (SELECT jsonb_build_object('clinicas', count(*), 'receita_perdida', COALESCE(sum(v_mes), 0)::numeric(12,2),
                            'regra', 'Clínicas contratadas com o cancelamento neste mês (o valor é o que ainda está no cadastro).')
                            FROM c, mes WHERE modal = 'contratado' AND rx_central_dia(cancelar_em) >= mes.ini AND rx_central_dia(cancelar_em) <= rx_central_hoje()),
    'conversao_teste_90d', (SELECT jsonb_build_object('testes', count(*), 'viraram_contrato', count(*) FILTER (WHERE modal = 'contratado'),
                              'percentual', CASE WHEN count(*) > 0 THEN round(100.0 * count(*) FILTER (WHERE modal = 'contratado') / count(*), 1) END,
                              'regra', 'Testes grátis começados nos últimos 90 dias e quantos viraram contrato.')
                              FROM c WHERE btrim(trial_fim) <> '' AND rx_central_dia(data_aceite) > rx_central_hoje() - 90),
    'dias_ate_go_live_90d', (SELECT round(avg(rx_central_dia(data_golive) - rx_central_dia(data_aceite)), 1) FROM c
                               WHERE rx_central_dia(data_golive) > rx_central_hoje() - 90 AND rx_central_dia(data_aceite) IS NOT NULL),
    'custo_ia_mes', (SELECT jsonb_build_object('nome', 'Custo de IA (Central e prospecção)',
                       'central', jsonb_build_object('tokens_entrada', c_in, 'tokens_saida', c_out, 'reais', round((c_in / 1000.0) * pr_in + (c_out / 1000.0) * pr_out, 2)),
                       'prospeccao', jsonb_build_object('tokens_entrada', p_in, 'tokens_saida', p_out, 'reais', round((p_in / 1000.0) * pr_in + (p_out / 1000.0) * pr_out, 2)),
                       'total_reais', round(((c_in + p_in) / 1000.0) * pr_in + ((c_out + p_out) / 1000.0) * pr_out, 2),
                       'preco_preenchido', pr_in > 0 AND pr_out > 0,
                       'aviso', 'O atendimento das clínicas não entra: o banco só conta as mensagens, não os tokens.',
                       'mensagens_atendimento_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens, mes WHERE dia >= mes.ini))
                       FROM tok),
    'uso_ia_central_mes', (SELECT jsonb_build_object(
                             'perguntas', (SELECT count(*) FROM central_registro, mes WHERE evento = 'assistente_pergunta' AND quando >= mes.ini),
                             'propostas', (SELECT count(*) FROM central_ia_propostas, mes WHERE criada_em >= mes.ini),
                             'confirmadas', (SELECT count(*) FROM central_ia_propostas, mes WHERE criada_em >= mes.ini AND situacao = 'confirmada'))));
$$;

-- ============================================================ 9) IA da Central: as ações que o 04 manda para cá (DEC-145)

-- Limites: 100 perguntas por dia e 10 por minuto (contadas no central_registro).
CREATE OR REPLACE FUNCTION rx_central_ia_limite() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN (SELECT count(*) FROM central_registro WHERE evento = 'assistente_pergunta' AND (quando AT TIME ZONE 'America/Sao_Paulo')::date = rx_central_hoje()) >= 100
      THEN 'Limite de 100 perguntas por dia: o assistente volta amanhã.'
    WHEN (SELECT count(*) FROM central_registro WHERE evento = 'assistente_pergunta' AND quando > now() - interval '1 minute') >= 10
      THEN 'Muitas perguntas seguidas: espere um minuto.'
  END;
$$;

-- Entrada das ações da IA e das Métricas (o 04 manda para cá em vez da rx_central): assistente_perguntar, proposta_ver,
-- proposta_confirmar, proposta_descartar, metricas e o liga/desliga da chave tela_assistente (nível 2).
CREATE OR REPLACE FUNCTION rx_central_ia(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        v_txt text; v_reg bigint; v_id bigint; pr central_ia_propostas; v_hist jsonb := '[]'; h jsonb; r jsonb; v_max bigint; k central_config;
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  -- Prazos (como o 03 faria): pedidos de mais de 10 minutos e propostas de mais de 12 meses saem; as abertas vencidas fecham.
  DELETE FROM central_ia_pedidos WHERE criado_em < now() - interval '10 minutes';
  DELETE FROM central_ia_propostas WHERE criada_em < now() - interval '12 months';
  UPDATE central_ia_propostas SET situacao = 'vencida' WHERE situacao = 'aberta' AND vence_em < now();

  IF p_acao = 'metricas' THEN
    IF rx_central_cfg('tela_metricas') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_metricas', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', rx_central_metricas()));
  END IF;

  -- Ligar o assistente é nível 2 e só com a Política v18 no ar; desligar é um toque (DEC-145).
  IF p_acao = 'ligar_chave' THEN
    SELECT * INTO k FROM central_config WHERE chave = 'tela_assistente' FOR UPDATE;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    IF d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_tela_assistente', d, 2);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF rx_central_cfg('assistente_politica') <> 'SIM' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O assistente só liga com a Política v18 no ar (DEC-145).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'tela_assistente';
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'tela_assistente', 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'tela_assistente', 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "tela_assistente" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  IF rx_central_cfg('assistente_politica') <> 'SIM' OR rx_central_cfg('tela_assistente') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_assistente', 'mensagem', 'O assistente está desligado.'));
  END IF;

  IF p_acao = 'assistente_perguntar' THEN
    v_txt := btrim(COALESCE(d->>'texto', ''));
    IF v_txt = '' OR length(v_txt) > 500 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva a pergunta (até 500 letras).'));
    END IF;
    v_txt := rx_central_ia_mascarar(v_txt);   -- o que o Jean digitar com CPF, telefone ou e-mail também sai mascarado
    r := NULL;
    IF rx_central_ia_limite() IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'limite', true, 'mensagem', rx_central_ia_limite()));
    END IF;
    -- Até 6 falas anteriores desta conversa (a página manda; cada uma com até 1.000 letras, mascaradas).
    IF jsonb_typeof(d->'historico') = 'array' THEN
      FOR h IN SELECT x FROM jsonb_array_elements(d->'historico') WITH ORDINALITY t(x, i) ORDER BY i DESC LIMIT 6 LOOP
        IF h->>'papel' IN ('jean', 'assistente') AND btrim(COALESCE(h->>'texto', '')) <> '' THEN
          v_hist := jsonb_build_array(jsonb_build_object('role', CASE WHEN h->>'papel' = 'jean' THEN 'user' ELSE 'assistant' END,
            'content', left(rx_central_ia_mascarar(h->>'texto'), 1000))) || v_hist;
        END IF;
      END LOOP;
    END IF;
    v_reg := rx_central_registrar('assistente_pergunta', jsonb_build_object('texto', left(v_txt, 500), 'via', 'assistente'), v_ip, v_nav, v_sessao);
    INSERT INTO central_ia_pedidos (sessao_id, registro_id, mensagens)
    VALUES (v_sessao, v_reg, jsonb_build_array(jsonb_build_object('role', 'system', 'content', rx_central_ia_prompt())) || v_hist
                             || jsonb_build_array(jsonb_build_object('role', 'user', 'content', v_txt)))
    RETURNING id INTO v_id;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true), 'pedido_assistente', v_id);
  END IF;

  -- Propostas: só da mesma sessão que perguntou.
  SELECT * INTO pr FROM central_ia_propostas
   WHERE id = CASE WHEN COALESCE(d->>'proposta_id', '') ~ '^\d{1,18}$' THEN (d->>'proposta_id')::bigint END AND sessao_id = v_sessao;
  IF pr.id IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Proposta não encontrada.'));
  END IF;
  IF p_acao = 'proposta_ver' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'proposta', jsonb_build_object('id', pr.id, 'acao', pr.acao, 'resumo', pr.resumo,
      'antes', pr.antes, 'depois', pr.depois, 'nivel', pr.nivel, 'nome_nivel3', pr.nome_nivel3, 'situacao', pr.situacao, 'vence_em', pr.vence_em)));
  END IF;
  IF pr.situacao <> 'aberta' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta proposta já foi ' || pr.situacao || '.'));
  END IF;
  IF p_acao = 'proposta_descartar' THEN
    UPDATE central_ia_propostas SET situacao = 'descartada', decidida_em = now() WHERE id = pr.id;
    PERFORM rx_central_registrar('assistente_proposta', jsonb_build_object('proposta', pr.id, 'acao', pr.acao, 'situacao', 'descartada', 'via', 'assistente'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Proposta descartada.'));
  END IF;
  IF p_acao = 'proposta_confirmar' THEN
    -- Roda pela rx_central, como o botão: o mesmo nível (a página manda o Confirmar e, no nível 3, o nome), as mesmas chaves.
    SELECT COALESCE(max(id), 0) INTO v_max FROM central_registro;
    r := rx_central(pr.acao, p_sessao, pr.dados || jsonb_strip_nulls(jsonb_build_object('confirmacao', d->>'confirmacao', 'confirmacao_nome', d->>'confirmacao_nome')), p_ip, p_nav);
    IF COALESCE((r #>> '{resposta,ok}')::boolean, false) THEN
      UPDATE central_ia_propostas SET situacao = 'confirmada', decidida_em = now() WHERE id = pr.id;
      UPDATE central_registro SET detalhe = detalhe || jsonb_build_object('via', 'assistente', 'proposta', pr.id) WHERE id > v_max AND sessao_id = v_sessao;
      PERFORM rx_central_registrar('assistente_proposta', jsonb_build_object('proposta', pr.id, 'acao', pr.acao, 'situacao', 'confirmada', 'via', 'assistente'), v_ip, v_nav, v_sessao);
    END IF;
    RETURN r;
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
