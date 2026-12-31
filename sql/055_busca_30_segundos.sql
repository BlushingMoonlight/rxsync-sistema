-- RXSync: busca de leads (workflow 50) a cada 30 segundos (DEC-124).
-- O que é:
--   1) rx_prosp_busca_proxima (cópia do sql/036) ganha uma trava (pg_advisory_xact_lock): com o 50 a cada 30 segundos, uma
--      rodada atrasada pode encontrar a seguinte; a trava faz as duas agendarem e pegarem a busca uma depois da outra, e nenhuma
--      busca termo × lugar entra duas vezes na fila (o que gastaria créditos do SerpAPI em dobro). A página em andamento já
--      ficava de fora (rodando_desde + FOR UPDATE SKIP LOCKED, sql/036) e o contato repetido já era recusado (índices únicos);
--   2) rx_central_prosp_publicos e rx_central_prosp_motor (cópias do sql/036): a mensagem do "Buscar agora" deixa de citar
--      o intervalo ("traz uma página por rodada"), para não precisar copiar as funções de novo se o intervalo mudar.
-- Quem usa: workflow 50 (rx_prosp_busca_proxima); workflow 04, Central › Prospecção (as duas rx_central_prosp_*).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE FUNCTION; não muda dado.
-- Funções copiadas (só os trechos marcados "sql/055" mudam ou a frase do intervalo; um SQL futuro que mexer nelas parte
--   desta versão): rx_prosp_busca_proxima, rx_central_prosp_publicos e rx_central_prosp_motor (sql/036).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) uma rodada por vez (workflow 50)

-- rx_prosp_busca_proxima copiada do sql/036. Mudança (sql/055): a trava logo depois da chave prosp_busca.
CREATE OR REPLACE FUNCTION rx_prosp_busca_proxima() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE b prosp_buscas; pb prosp_publicos; cfg jsonb; v_lim int; agora timestamptz := rx_prosp_agora(); v_teto_pb int;
BEGIN
  IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN jsonb_build_object('busca_id', NULL); END IF;
  -- sql/055 (DEC-124): uma rodada por vez daqui até o fim da transação. Com o 50 a cada 30 segundos, duas rodadas
  -- não agendam a mesma busca (o NOT EXISTS do rx_prosp_buscas_agendar não trava) nem conferem os créditos juntas.
  PERFORM pg_advisory_xact_lock(hashtext('rx_prosp_busca_proxima'));
  PERFORM rx_prosp_buscas_agendar();
  UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora, rodando_desde = NULL
   WHERE situacao = 'rodando' AND rodando_desde < agora - interval '20 minutes';
  SELECT * INTO b FROM prosp_buscas WHERE situacao IN ('pedida', 'rodando') AND rodando_desde IS NULL ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED;
  IF b.id IS NULL THEN RETURN jsonb_build_object('busca_id', NULL); END IF;
  SELECT * INTO pb FROM prosp_publicos WHERE id = b.publico_id;
  cfg := (SELECT config FROM prosp_versoes WHERE tipo = 'publico' AND objeto_id = pb.id AND versao = b.versao) -> 'busca';
  v_lim := LEAST(b.paginas, (cfg->>'creditos_busca')::int, (rx_prosp_travas()->>'paginas_max')::int);
  IF pb.id IS NULL OR pb.situacao <> 'ativo' OR cfg IS NULL OR b.paginas_feitas >= v_lim THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN b.paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora WHERE id = b.id;
    RETURN jsonb_build_object('busca_id', NULL, 'outra', true);
  END IF;
  v_teto_pb := COALESCE((rx_prosp_config('publico', pb.id)->>'creditos_mes')::int, 0);
  IF rx_prosp_creditos_publico_mes(pb.id) + 1 > v_teto_pb OR rx_prosp_creditos_total_mes() + 1 > rx_prosp_creditos_teto() THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN b.paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora,
      contagens = rx_prosp_mais(contagens, 'sem_creditos') WHERE id = b.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: busca ' || b.id || ' do público ' || pb.id || ' parada: ' ||
      CASE WHEN rx_prosp_creditos_publico_mes(pb.id) + 1 > v_teto_pb THEN 'o público chegou ao limite de créditos do SerpAPI no mês.'
           ELSE 'o teto geral de créditos do SerpAPI no mês foi atingido.' END);
    RETURN jsonb_build_object('busca_id', NULL);
  END IF;
  UPDATE prosp_buscas SET situacao = 'rodando', rodando_desde = agora WHERE id = b.id;
  RETURN jsonb_build_object('busca_id', b.id, 'pagina', b.paginas_feitas + 1,
    'q', btrim(b.termo || CASE WHEN b.lugar <> '' THEN ' em ' || b.lugar ELSE '' END),
    'start', b.paginas_feitas * 20, 'hl', COALESCE(cfg->>'idioma', 'pt-br'), 'gl', COALESCE(cfg->>'pais', 'br'),
    'll', CASE WHEN COALESCE(cfg->>'coordenadas', '') <> '' THEN '@' || (cfg->>'coordenadas') || ',' || (cfg->>'zoom') || 'z' ELSE '' END);
END $$;

-- ============================================================ 2) mensagem do "Buscar agora" sem o intervalo

-- rx_central_prosp_publicos copiada do sql/036. Mudança (sql/055): só a frase "a cada 5 minutos" → "por rodada".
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
         WHERE v_filtro = '' OR x.sit = v_filtro OR (v_filtro = 'bloqueado' AND x.sit IN ('nao_contatar', 'cliente', 'demonstracao', 'orgao_publico'))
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
      IF v_valor = 'SIM' AND (rx_prosp_tel_excluido(c.telefone) IS NOT NULL OR rx_prosp_orgao_publico(c.nome, c.categoria)) THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Este contato está bloqueado para sempre (não contatar, cliente, demonstração ou órgão público).'));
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
         AND (v_valor = 'NAO' OR (rx_prosp_tel_excluido(ct.telefone) IS NULL AND NOT rx_prosp_orgao_publico(ct.nome, ct.categoria)))),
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

-- rx_central_prosp_motor copiada do sql/036. Mudança (sql/055): só a frase "a cada 5 minutos" → "por rodada".
CREATE OR REPLACE FUNCTION rx_central_prosp_motor(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  l prosp_leads; o jsonb; v_pag int; v_txt text; v_k int := 0; v_pulei int := 0; cfg jsonb; t text; lg text; v_csv text; v_filtro text;
  v_cmp text := COALESCE(d->>'campanha_id', ''); v_cj text := COALESCE(d->>'conjunto_id', ''); v_an text := COALESCE(d->>'anuncio_id', '');
  v_sit text := COALESCE(d->>'situacao', ''); v_busca text := rx_texto_busca(COALESCE(d->>'busca', '')); v_pb text := COALESCE(d->>'publico_id', ''); r jsonb; v_pbs jsonb;
BEGIN
  IF p_acao = 'prosp_leads' THEN
    v_pag := CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN GREATEST(1, (d->>'pagina')::int) ELSE 1 END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('pagina', v_pag,
      'total', (SELECT count(*) FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb)
                  AND (v_sit = '' OR x.situacao = v_sit) AND (v_busca = '' OR position(v_busca IN rx_texto_busca(x.nome || ' ' || x.cidade || ' ' || x.bairro || ' ' || x.id)) > 0)),
      'por_situacao', (SELECT COALESCE(jsonb_object_agg(situacao, q), '{}') FROM (SELECT x.situacao, count(*) AS q FROM prosp_leads x
                        WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb) GROUP BY 1) s),
      'leads', (SELECT COALESCE(jsonb_agg(rx_prosp_lead_tela(x) ORDER BY x.ultimo_contato_em DESC NULLS LAST, x.pontos DESC, x.id), '[]') FROM (
                  SELECT * FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb)
                     AND (v_sit = '' OR x.situacao = v_sit) AND (v_busca = '' OR position(v_busca IN rx_texto_busca(x.nome || ' ' || x.cidade || ' ' || x.bairro || ' ' || x.id)) > 0)
                   ORDER BY x.ultimo_contato_em DESC NULLS LAST, x.pontos DESC, x.id LIMIT 50 OFFSET (v_pag - 1) * 50) x))));

  ELSIF p_acao = 'prosp_lead' THEN
    SELECT * INTO l FROM prosp_leads WHERE id = COALESCE(d->>'id', '');
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (pode ter saído no prazo de guarda).')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('lead', rx_prosp_lead_tela(l),
      'mensagens', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'direcao', m.direcao, 'autor', m.autor, 'texto', m.texto, 'tipo', m.tipo, 'situacao', m.situacao,
                      'erro', m.erro, 'criada_em', m.criada_em, 'entregue_em', m.entregue_em, 'lida_em', m.lida_em, 'prompt_id', m.prompt_id) ORDER BY m.id), '[]')
                    FROM prosp_mensagens m WHERE m.lead_id = l.id AND m.situacao <> 'interna'))));

  ELSIF p_acao = 'prosp_buscas' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object(
      'buscas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', b.id, 'publico_id', b.publico_id, 'conjunto_id', b.conjunto_id, 'versao', b.versao, 'termo', b.termo, 'lugar', b.lugar,
                   'paginas', b.paginas, 'paginas_feitas', b.paginas_feitas, 'creditos', b.creditos, 'contagens', b.contagens, 'situacao', b.situacao,
                   'pedida_por', b.pedida_por, 'pedida_em', b.pedida_em, 'feita_em', b.feita_em) ORDER BY b.id DESC), '[]')
                 FROM (SELECT * FROM prosp_buscas b WHERE (v_pb = '' OR b.publico_id = v_pb) ORDER BY b.id DESC LIMIT 50) b),
      -- sql/036: créditos por público (no mês) e o teto geral do mês.
      'creditos_mes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('publico_id', p.id, 'gastos', rx_prosp_creditos_publico_mes(p.id),
                         'limite', (rx_prosp_config('publico', p.id)->>'creditos_mes')::int) ORDER BY p.id), '[]') FROM prosp_publicos p WHERE p.situacao = 'ativo'),
      'creditos_total', jsonb_build_object('gastos', rx_prosp_creditos_total_mes(), 'teto', rx_prosp_creditos_teto()),
      'busca_ligada', rx_central_cfg('prosp_busca') = 'SIM')));

  ELSIF p_acao = 'prosp_buscar_agora' THEN
    -- sql/036: busca do público (publico_id) ou de todos os públicos do conjunto (conjunto_id).
    IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A busca está desligada (chave "prosp_busca" em Configurações).')); END IF;
    IF v_pb <> '' THEN v_pbs := jsonb_build_array(v_pb);
    ELSE
      o := rx_prosp_obj('conjunto', v_cj);
      IF o IS NULL OR o->>'situacao' = 'encerrado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Conjunto não encontrado ou encerrado.')); END IF;
      v_pbs := COALESCE(rx_prosp_config('conjunto', v_cj)->'publicos', '[]');
    END IF;
    FOR t IN SELECT jsonb_array_elements_text(v_pbs) LOOP
      r := rx_prosp_publico_pedir_buscas(t, p_nav);
      v_k := v_k + COALESCE((r->>'pedidas')::int, 0); v_pulei := v_pulei + COALESCE((r->>'puladas')::int, 0);
    END LOOP;
    PERFORM rx_central_registrar('prosp_buscar', jsonb_build_object('conjunto', v_cj, 'publico', v_pb, 'buscas', v_k, 'puladas', v_pulei), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(v_k > 0, jsonb_build_object('pedidas', v_k, 'puladas', v_pulei, 'mensagem', CASE WHEN v_k > 0
      THEN v_k || ' busca(s) na fila; o workflow 50 traz uma página por rodada.' || CASE WHEN v_pulei > 0 THEN ' ' || v_pulei || ' pulada(s) (feita há menos de "não repetir").' ELSE '' END
      WHEN jsonb_array_length(v_pbs) = 0 THEN 'O conjunto não tem público: a busca agora fica em Prospecção › Públicos.'
      ELSE 'Nada a buscar: os termos e lugares foram buscados há pouco (veja "não repetir").' END));

  ELSIF p_acao = 'prosp_lead_aprovar' THEN
    UPDATE prosp_leads SET situacao = CASE WHEN upper(COALESCE(d->>'valor', 'SIM')) = 'NAO' THEN 'descartado' ELSE 'na_fila' END,
      motivo = CASE WHEN upper(COALESCE(d->>'valor', 'SIM')) = 'NAO' THEN 'descartado na Central' ELSE motivo END
    WHERE id = COALESCE(d->>'id', '') AND situacao = 'para_aprovar' RETURNING * INTO l;
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não está esperando aprovação.')); END IF;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'aprovar', 'id', l.id, 'depois', l.situacao), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('situacao', l.situacao));

  ELSIF p_acao = 'prosp_leads_aprovar_todos' THEN
    IF rx_prosp_obj('conjunto', v_cj) IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Conjunto não encontrado.')); END IF;
    WITH x AS (UPDATE prosp_leads SET situacao = 'na_fila' WHERE conjunto_id = v_cj AND situacao = 'para_aprovar' RETURNING 1) SELECT count(*) INTO v_k FROM x;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'aprovar_todos', 'conjunto', v_cj, 'quantos', v_k), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('aprovados', v_k, 'mensagem', v_k || ' lead(s) foram para a fila.'));

  ELSIF p_acao = 'prosp_lead_marcar' THEN
    IF v_sit NOT IN ('positivo', 'recusou', 'cadastrou', 'com_voce') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Situação: positivo, recusou, cadastrou ou com você.')); END IF;
    UPDATE prosp_leads SET situacao = v_sit, ia_pendente_desde = NULL,
      positiva_em = CASE WHEN v_sit IN ('positivo', 'cadastrou') THEN COALESCE(positiva_em, rx_prosp_agora()) ELSE positiva_em END,
      recusou_em = CASE WHEN v_sit = 'recusou' THEN COALESCE(recusou_em, rx_prosp_agora()) ELSE recusou_em END,
      cadastrou_em = CASE WHEN v_sit = 'cadastrou' THEN COALESCE(cadastrou_em, rx_prosp_agora()) ELSE cadastrou_em END,
      proximo_envio_em = CASE WHEN v_sit IN ('recusou', 'cadastrou', 'com_voce') THEN NULL ELSE proximo_envio_em END
    WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu', 'cliente') RETURNING * INTO l;
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (ou já saiu ou é cliente).')); END IF;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'marcar', 'id', l.id, 'depois', v_sit), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('situacao', l.situacao));

  ELSIF p_acao = 'prosp_lead_nao_contatar' THEN
    SELECT * INTO l FROM prosp_leads WHERE id = COALESCE(d->>'id', '');
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado.')); END IF;
    l := rx_prosp_sair(l.id, 'marcado_na_central');
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'nao_contatar', 'id', l.id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Não contatar, para sempre e em todas as campanhas.'), '🚫 Prospecção: lead ' || l.id || ' marcado para não contatar.');

  ELSIF p_acao IN ('prosp_lead_assumir', 'prosp_lead_devolver') THEN
    IF p_acao = 'prosp_lead_assumir' THEN
      UPDATE prosp_leads SET assumido_em = rx_prosp_agora(), ia_pendente_desde = NULL, proximo_envio_em = NULL,
        situacao = CASE WHEN situacao IN ('enviado', 'respondeu', 'positivo') THEN 'com_voce' ELSE situacao END
      WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu') RETURNING * INTO l;
    ELSE
      UPDATE prosp_leads SET assumido_em = NULL,
        situacao = CASE WHEN situacao = 'com_voce' THEN CASE WHEN positiva_em IS NOT NULL THEN 'positivo' WHEN respondeu_em IS NOT NULL THEN 'respondeu' ELSE 'enviado' END ELSE situacao END
      WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu') RETURNING * INTO l;
    END IF;
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (ou já saiu).')); END IF;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', CASE WHEN p_acao = 'prosp_lead_assumir' THEN 'assumir' ELSE 'devolver' END, 'id', l.id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('situacao', l.situacao, 'mensagem', CASE WHEN p_acao = 'prosp_lead_assumir'
      THEN 'A conversa é sua: a IA e os follow-ups pararam. Responda pelo celular do número.' ELSE 'A IA volta a responder na próxima mensagem do contato.' END));

  ELSIF p_acao = 'prosp_exportar' THEN
    v_filtro := CASE WHEN v_cj <> '' THEN v_cj WHEN v_cmp <> '' THEN v_cmp ELSE 'todos' END;
    SELECT 'codigo;nome;cidade;bairro;nicho;nota;avaliacoes;categoria;pontos;situacao;campanha;conjunto;anuncio;enviada;respondeu;positiva;cadastrou;pagou' || E'\n'
           || COALESCE(string_agg(array_to_string(ARRAY[ rx_prosp_csv(x.id), rx_prosp_csv(x.nome), rx_prosp_csv(x.cidade), rx_prosp_csv(x.bairro), rx_prosp_csv(x.nicho),
                rx_prosp_csv(replace(x.nota::text, '.', ',')), COALESCE(x.avaliacoes::text, ''), rx_prosp_csv(x.categoria), x.pontos::text, x.situacao, x.campanha_id, x.conjunto_id, COALESCE(x.anuncio_id, ''),
                COALESCE(to_char(x.enviada_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''), COALESCE(to_char(x.respondeu_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''),
                COALESCE(to_char(x.positiva_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''), COALESCE(to_char(x.cadastrou_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''),
                COALESCE(to_char(x.pagou_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), '')]::text[], ';', ''), E'\n' ORDER BY x.id), '')
      INTO v_csv FROM (SELECT * FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_sit = '' OR x.situacao = v_sit)
                        ORDER BY x.id LIMIT 5000) x;
    PERFORM rx_central_registrar('prosp_exportar', jsonb_build_object('filtro', v_filtro, 'situacao', v_sit), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('arquivo', 'leads-' || v_filtro || '.csv', 'csv', v_csv));

  ELSIF p_acao = 'prosp_relatorio' THEN
    o := rx_prosp_relatorio(d);
    IF o ? 'erro' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', o->>'erro')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', o));
  END IF;
  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;
