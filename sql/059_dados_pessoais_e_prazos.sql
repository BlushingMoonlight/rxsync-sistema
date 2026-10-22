-- RXSync: dados pessoais e prazos (#158, #67, #99, #161, #98 e N-12; DEC-131, DEC-134 e DEC-135; pacote 4b do PR 1 de
--   22/10/2026).
-- O que é (cada parte com o seu título abaixo):
--   1) mini teste do site fora do Telegram (W-02): a lista dos testes (clínica, WhatsApp, conversa) passa a ficar só na
--      Central › Funil (rx_central_tela_funil, cópia do sql/027), por 90 dias, como o pedido de demonstração (DEC-061);
--   2) mini teste (40): até 8 chamadas à IA por teste (coluna chamadas_ia, W-01) e a criação e a reserva com trava
--      (rx_mini_teste_criar e rx_mini_teste_reservar, W-06);
--   3) formulário de demonstração (41): o limite de 30 por hora conferido antes do aviso (rx_central_pedido_conferir, W-04);
--   4) registro da demonstração do Dr. André (42): IP só resumido (demo_ip_resumo; os antigos também), limites por
--      aparelho e do total (W-03), e o prazo de 90 dias depois do último uso (demo_limpar, que o 03 chama; #99);
--   5) prazos que faltavam, todos no 03: equipe removida e convites vencidos (rx_painel_limpar, N-03), pedidos de reenviar
--      o link (S-09) e pacientes_exclusoes 5 anos depois do fim do contrato (rx_limpeza_prazos, S-07);
-- Quem usa: workflow 04 (Central), e os outros citados em cada parte.
-- Pode rodar de novo sem problema: CREATE OR REPLACE, ADD COLUMN IF NOT EXISTS e CREATE TABLE IF NOT EXISTS.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão; só os trechos marcados "sql/059" mudam):
--   rx_central_tela_funil (sql/027); demo_gravar_eventos, demo_salvar e demo_ler (sql/025); rx_painel_limpar (sql/051).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) mini teste fora do Telegram (W-02, DEC-134)

-- rx_central_tela_funil copiada do sql/027. Mudança (sql/059): a lista dos mini testes (os 50 mais novos, 90 dias), que
-- antes ia inteira ao Telegram de Vendas. Só a Central vê (tela_funil); o Telegram leva só a especialidade e a origem.
CREATE OR REPLACE FUNCTION rx_central_tela_funil() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT rx_central_funil_dias(30) || jsonb_build_object(
    'pedidos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criado_em', criado_em, 'nome', nome, 'clinica', clinica, 'email', email,
                  'telefone', telefone, 'sistema_atual', sistema_atual, 'plano_interesse', plano_interesse) ORDER BY criado_em DESC), '[]')
                  FROM (SELECT * FROM pedidos_demonstracao ORDER BY criado_em DESC LIMIT 50) t),
    -- sql/059 (DEC-134): os mini testes, no lugar do Telegram.
    'mini_testes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criado_em', criado_em, 'clinica', clinica,
                  'especialidade', COALESCE(config->>'rotulo', especialidade), 'profissionais', profissionais, 'telefone', telefone,
                  'origem', left(COALESCE(origem, ''), 200), 'mensagens', n_msgs, 'agendamento', agendamento, 'conversa', historico)
                  ORDER BY criado_em DESC), '[]')
                  FROM (SELECT * FROM mini_teste WHERE criado_em > now() - interval '90 days' ORDER BY criado_em DESC LIMIT 50) t));
$$;

-- ============================================================ 2) mini teste: teto de chamadas à IA e limites com trava (W-01, W-06, DEC-135)

-- W-01: a mensagem que a OpenAI não respondeu volta para a pessoa ("Devolver mensagem"), mas cada chamada conta aqui.
-- Com 8 chamadas (5 mensagens e 3 novas tentativas), o teste para: o limite de 5 mensagens passa a limitar o gasto.
ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS chamadas_ia int NOT NULL DEFAULT 0;   -- chamadas à OpenAI neste teste (até 8, sql/059)

-- W-06: cria o teste conferindo os limites (3 por WhatsApp, 8 por IP e 300 no total em 24 horas) com uma trava, para dois
-- pedidos ao mesmo tempo não passarem juntos. Mesmo resultado do nó antigo "Criar teste" (id, por_telefone, por_ip,
-- total, avisar_teto) e a mesma limpeza de 90 dias.
CREATE OR REPLACE FUNCTION rx_mini_teste_criar(p_telefone text, p_clinica text, p_especialidade text, p_profissionais jsonb,
  p_config jsonb, p_agenda jsonb, p_origem text, p_ip text)
RETURNS TABLE (id text, por_telefone int, por_ip int, total int, avisar_teto boolean) LANGUAGE plpgsql AS $$
DECLARE v_tel int; v_ip int; v_total int; v_id uuid; v_teto boolean := false; v_hash text := md5(COALESCE(p_ip, '') || ':rxsync');
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_mini_teste_criar'));
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  SELECT count(*) FILTER (WHERE m.telefone = p_telefone), count(*) FILTER (WHERE m.ip_hash = v_hash AND COALESCE(p_ip, '') <> ''), count(*)
    INTO v_tel, v_ip, v_total FROM mini_teste m WHERE m.criado_em > now() - interval '24 hours';
  IF v_tel < 3 AND v_ip < 8 AND v_total < 300 THEN
    INSERT INTO mini_teste (telefone, clinica, especialidade, profissionais, config, agenda, origem, ip_hash)
    VALUES (p_telefone, p_clinica, p_especialidade, p_profissionais, p_config, p_agenda, p_origem, v_hash) RETURNING mini_teste.id INTO v_id;
  ELSIF v_total >= 300 THEN
    -- Teto de 300 testes em 24 horas: o primeiro pedido recusado do dia (horário de Brasília) avisa no Telegram (sql/024).
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('mini_teste_teto', (now() AT TIME ZONE 'America/Sao_Paulo')::date)
    ON CONFLICT DO NOTHING RETURNING true INTO v_teto;
  END IF;
  RETURN QUERY SELECT v_id::text, v_tel, v_ip, v_total, COALESCE(v_teto, false);
END $$;

-- Reserva uma mensagem do teste (antes, no nó "Reservar mensagem"): até 5 mensagens, 6 horas de vida, uma de cada vez
-- (2 segundos) e, desde o sql/059, até 8 chamadas à IA. Devolve a sessão (ou NULL) e o porquê.
CREATE OR REPLACE FUNCTION rx_mini_teste_reservar(p_id uuid) RETURNS TABLE (sessao json, n_antes int, viva boolean, sem_chamadas boolean)
LANGUAGE sql AS $$
  WITH reserva AS (
    UPDATE mini_teste SET n_msgs = n_msgs + 1, chamadas_ia = chamadas_ia + 1, atualizado_em = now()
     WHERE mini_teste.id = p_id AND n_msgs < 5 AND chamadas_ia < 8 AND criado_em > now() - interval '6 hours'
       AND (n_msgs = 0 OR atualizado_em < now() - interval '2 seconds')
    RETURNING mini_teste.id::text, n_msgs, clinica, especialidade, profissionais, config, agenda, historico, agendamento, telefone)
  SELECT (SELECT row_to_json(reserva) FROM reserva),
         (SELECT m.n_msgs FROM mini_teste m WHERE m.id = p_id),
         (SELECT m.criado_em > now() - interval '6 hours' FROM mini_teste m WHERE m.id = p_id),
         (SELECT m.chamadas_ia >= 8 FROM mini_teste m WHERE m.id = p_id);
$$;

-- ============================================================ 3) formulário de demonstração: aviso só dentro do limite (W-04, DEC-135)

-- O 41 confere o limite (30 pedidos por hora) ANTES de avisar. Dentro do limite: "📋 Novo pedido" e depois grava (a
-- ordem da DEC-055 continua: gravar nunca impede o aviso). Fora do limite: "não foi guardado", no máximo uma vez por hora
-- (marca em estado_workflows, '41', 'pedido_nao_gravado'). Banco fora: a conferência falha e o 41 avisa do mesmo jeito.
CREATE OR REPLACE FUNCTION rx_central_pedido_conferir() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ultimo timestamptz;
BEGIN
  IF (SELECT count(*) FROM pedidos_demonstracao WHERE criado_em > now() - interval '1 hour') < 30 THEN
    RETURN jsonb_build_object('dentro', true, 'avisar', true);
  END IF;
  SELECT atualizado_em INTO v_ultimo FROM estado_workflows WHERE workflow = '41' AND chave = 'pedido_nao_gravado' FOR UPDATE;
  IF v_ultimo IS NOT NULL AND v_ultimo > now() - interval '1 hour' THEN RETURN jsonb_build_object('dentro', false, 'avisar', false); END IF;
  INSERT INTO estado_workflows (workflow, chave, valor, atualizado_em) VALUES ('41', 'pedido_nao_gravado', '{}'::jsonb, now())
  ON CONFLICT (workflow, chave) DO UPDATE SET atualizado_em = now();
  RETURN jsonb_build_object('dentro', false, 'avisar', true);
END $$;

-- ============================================================ 4) registro da demonstração do Dr. André (#99, W-03; DEC-134 e DEC-135)

-- Resumo do IP (#99): só a parte que diz a rede e a região (IPv4: os dois primeiros blocos; IPv6: os dois primeiros
-- grupos), nunca o endereço de uma pessoa. Sem IP, fica vazio.
CREATE OR REPLACE FUNCTION demo_ip_resumo(p_ip text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN x ~ '^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$' THEN split_part(x, '.', 1) || '.' || split_part(x, '.', 2) || '.x.x'
    WHEN x ~ '^[0-9a-fA-F:]+$' AND x LIKE '%:%' THEN lower(split_part(x, ':', 1) || ':' || split_part(x, ':', 2)) || '::x'
    ELSE '' END
  FROM (SELECT btrim(split_part(COALESCE(p_ip, ''), ',', 1)) AS x) t;
$$;

-- Os IPs já guardados viram resumo (uma vez; rodar de novo não muda nada, porque o resumo não casa com o formato do IP).
UPDATE demo_eventos SET ip = demo_ip_resumo(ip) WHERE ip <> '' AND ip NOT LIKE '%x';
UPDATE demo_escopo SET ip = demo_ip_resumo(ip) WHERE ip <> '' AND ip NOT LIKE '%x';
UPDATE demo_respostas SET ip = demo_ip_resumo(ip) WHERE ip <> '' AND ip NOT LIKE '%x';
UPDATE demo_dispositivos SET primeiro_ip = demo_ip_resumo(primeiro_ip), ultimo_ip = demo_ip_resumo(ultimo_ip)
 WHERE (primeiro_ip <> '' AND primeiro_ip NOT LIKE '%x') OR (ultimo_ip <> '' AND ultimo_ip NOT LIKE '%x');

-- demo_gravar_eventos, demo_salvar e demo_ler copiadas do sql/025. Mudanças (sql/059): o resumo do IP e os limites
-- marcados (W-03). As três continuam sem dar erro: qualquer problema volta como ok = false (o site trata, PR 2).
CREATE OR REPLACE FUNCTION demo_gravar_eventos(p_lote jsonb, p_ip text, p_navegador text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_agora     timestamp := now() AT TIME ZONE 'America/Sao_Paulo';
  v_usuario   text;
  v_aparelho  text;
  v_sessao    text;
  v_ip        text := demo_ip_resumo(p_ip);   -- sql/059 (#99): só o resumo do IP
  v_navegador text := demo_texto(p_navegador, 300);
  v_gravados  integer := 0;
BEGIN
  IF p_lote IS NULL OR jsonb_typeof(p_lote) <> 'object' OR jsonb_typeof(p_lote->'eventos') <> 'array' THEN
    RETURN json_build_object('ok', false, 'motivo', 'formato');
  END IF;
  v_usuario  := demo_usuario(p_lote->>'usuario');
  v_aparelho := demo_codigo(p_lote->>'aparelho');
  v_sessao   := demo_codigo(p_lote->>'sessao');
  IF v_aparelho = '' THEN RETURN json_build_object('ok', false, 'motivo', 'aparelho'); END IF;
  IF (SELECT count(*) FROM demo_eventos WHERE recebido_em > v_agora - interval '1 day') >= 100000 THEN
    RETURN json_build_object('ok', false, 'motivo', 'limite');
  END IF;
  -- sql/059 (W-03): limites por aparelho (5 mil eventos por dia), de aparelhos novos (200 por dia) e do tamanho total
  -- (500 mil eventos guardados). Quem enche um limite não tira o lugar dos outros aparelhos.
  IF (SELECT count(*) FROM demo_eventos WHERE aparelho = v_aparelho AND recebido_em > v_agora - interval '1 day') >= 5000 THEN
    RETURN json_build_object('ok', false, 'motivo', 'limite_aparelho');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM demo_dispositivos WHERE aparelho = v_aparelho)
     AND (SELECT count(*) FROM demo_dispositivos WHERE primeira_vez > v_agora - interval '1 day') >= 200 THEN
    RETURN json_build_object('ok', false, 'motivo', 'limite_aparelhos');
  END IF;
  IF (SELECT count(*) FROM (SELECT 1 FROM demo_eventos LIMIT 500000) x) >= 500000 THEN
    RETURN json_build_object('ok', false, 'motivo', 'cheio');
  END IF;

  INSERT INTO demo_eventos (quando, usuario, aparelho, sessao, ip, navegador, pagina, tela, acao, detalhe)
  SELECT
    CASE WHEN e.t BETWEEN extract(epoch FROM now() - interval '2 days') * 1000 AND extract(epoch FROM now() + interval '5 minutes') * 1000
         THEN to_timestamp(e.t / 1000.0) AT TIME ZONE 'America/Sao_Paulo' ELSE v_agora END,
    v_usuario, v_aparelho, v_sessao, v_ip, v_navegador,
    demo_texto(e.ev->>'pagina', 40), demo_texto(e.ev->>'tela', 120), demo_texto(e.ev->>'acao', 60),
    CASE WHEN jsonb_typeof(e.ev->'detalhe') = 'object' AND length((e.ev->'detalhe')::text) <= 2000 THEN e.ev->'detalhe'
         WHEN jsonb_typeof(e.ev->'detalhe') = 'string' THEN jsonb_build_object('texto', left(e.ev->>'detalhe', 2000))
         WHEN e.ev ? 'detalhe' THEN jsonb_build_object('cortado', left((e.ev->'detalhe')::text, 2000))
         ELSE '{}'::jsonb END
  FROM (
    SELECT x.ev, CASE WHEN jsonb_typeof(x.ev->'t') = 'number' THEN (x.ev->>'t')::numeric ELSE NULL END AS t
    FROM jsonb_array_elements(p_lote->'eventos') WITH ORDINALITY AS x(ev, n)
    WHERE x.n <= 50 AND jsonb_typeof(x.ev) = 'object'
  ) e;
  GET DIAGNOSTICS v_gravados = ROW_COUNT;

  INSERT INTO demo_dispositivos (aparelho, usuario, navegador, primeiro_ip, ultimo_ip, primeira_vez, ultima_vez, eventos)
  VALUES (v_aparelho, v_usuario, v_navegador, v_ip, v_ip, v_agora, v_agora, v_gravados)
  ON CONFLICT (aparelho) DO UPDATE SET usuario = EXCLUDED.usuario, navegador = EXCLUDED.navegador, ultimo_ip = EXCLUDED.ultimo_ip,
    ultima_vez = EXCLUDED.ultima_vez, eventos = demo_dispositivos.eventos + EXCLUDED.eventos;

  RETURN json_build_object('ok', true, 'gravados', v_gravados);
EXCEPTION WHEN OTHERS THEN
  RETURN json_build_object('ok', false, 'motivo', 'interno');
END;
$$;

CREATE OR REPLACE FUNCTION demo_salvar(p_dados jsonb, p_ip text, p_navegador text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_agora     timestamp := now() AT TIME ZONE 'America/Sao_Paulo';
  v_tipo      text;
  v_ip        text := demo_ip_resumo(p_ip);   -- sql/059 (#99): só o resumo do IP
  v_navegador text := demo_texto(p_navegador, 300);
  v_id        bigint;
BEGIN
  IF p_dados IS NULL OR jsonb_typeof(p_dados) <> 'object' OR length(p_dados::text) > 100000 THEN
    RETURN json_build_object('ok', false, 'motivo', 'formato');
  END IF;
  v_tipo := p_dados->>'tipo';
  IF (SELECT count(*) FROM demo_escopo WHERE quando > v_agora - interval '1 day')
   + (SELECT count(*) FROM demo_respostas WHERE quando > v_agora - interval '1 day') >= 500 THEN
    RETURN json_build_object('ok', false, 'motivo', 'limite');
  END IF;
  -- sql/059 (W-03): no máximo 50 envios por aparelho por dia.
  IF (SELECT count(*) FROM demo_escopo WHERE aparelho = demo_codigo(p_dados->>'aparelho') AND quando > v_agora - interval '1 day')
   + (SELECT count(*) FROM demo_respostas WHERE aparelho = demo_codigo(p_dados->>'aparelho') AND quando > v_agora - interval '1 day') >= 50 THEN
    RETURN json_build_object('ok', false, 'motivo', 'limite_aparelho');
  END IF;
  IF v_tipo = 'escopo' THEN
    INSERT INTO demo_escopo (quando, usuario, aparelho, sessao, ip, navegador, versao_escopo, marcacoes, anotacoes, desligados, total)
    VALUES (v_agora, demo_usuario(p_dados->>'usuario'), demo_codigo(p_dados->>'aparelho'), demo_codigo(p_dados->>'sessao'), v_ip, v_navegador,
      demo_texto(p_dados->>'versao', 10),
      CASE WHEN jsonb_typeof(p_dados->'marcacoes') = 'object' THEN p_dados->'marcacoes' ELSE '{}'::jsonb END,
      CASE WHEN jsonb_typeof(p_dados->'anotacoes') = 'object' THEN p_dados->'anotacoes' ELSE '{}'::jsonb END,
      CASE WHEN jsonb_typeof(p_dados->'desligados') = 'array' THEN p_dados->'desligados' ELSE '[]'::jsonb END,
      CASE WHEN jsonb_typeof(p_dados->'total') = 'object' THEN p_dados->'total' ELSE '{}'::jsonb END)
    RETURNING id INTO v_id;
  ELSIF v_tipo = 'questionario' THEN
    INSERT INTO demo_respostas (quando, usuario, aparelho, sessao, ip, navegador, respostas)
    VALUES (v_agora, demo_usuario(p_dados->>'usuario'), demo_codigo(p_dados->>'aparelho'), demo_codigo(p_dados->>'sessao'), v_ip, v_navegador,
      CASE WHEN jsonb_typeof(p_dados->'respostas') = 'object' THEN p_dados->'respostas' ELSE '{}'::jsonb END)
    RETURNING id INTO v_id;
  ELSE
    RETURN json_build_object('ok', false, 'motivo', 'tipo');
  END IF;
  RETURN json_build_object('ok', true, 'tipo', v_tipo, 'id', v_id, 'quando', to_char(v_agora, 'DD/MM/YYYY HH24:MI'));
EXCEPTION WHEN OTHERS THEN
  RETURN json_build_object('ok', false, 'motivo', 'interno');
END;
$$;

CREATE OR REPLACE FUNCTION demo_ler(p_chave text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE
  v_chave text;
BEGIN
  SELECT valor INTO v_chave FROM demo_config WHERE chave = 'chave_leitura';
  IF v_chave IS NULL OR COALESCE(p_chave, '') = '' OR p_chave <> v_chave THEN RETURN NULL; END IF;
  RETURN jsonb_build_object(
    'agora', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'),
    'dispositivos', COALESCE((SELECT jsonb_agg(jsonb_build_object('aparelho', d.aparelho, 'usuario', d.usuario, 'navegador', d.navegador,
        'primeiro_ip', d.primeiro_ip, 'ultimo_ip', d.ultimo_ip, 'primeira_vez', to_char(d.primeira_vez, 'YYYY-MM-DD HH24:MI:SS'),
        'ultima_vez', to_char(d.ultima_vez, 'YYYY-MM-DD HH24:MI:SS'), 'eventos', d.eventos) ORDER BY d.ultima_vez DESC) FROM (SELECT * FROM demo_dispositivos ORDER BY ultima_vez DESC LIMIT 500) d), '[]'::jsonb),
    'eventos', COALESCE((SELECT jsonb_agg(jsonb_build_array(e.id, to_char(e.quando, 'YYYY-MM-DD HH24:MI:SS'), e.usuario, e.aparelho, e.sessao,
        e.ip, e.pagina, e.tela, e.acao, e.detalhe) ORDER BY e.quando, e.id)
      FROM (SELECT * FROM demo_eventos ORDER BY quando DESC, id DESC LIMIT 20000) e), '[]'::jsonb),   -- sql/059 (W-03): 20 mil (antes, 50 mil)
    'escopo', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', s.id, 'quando', to_char(s.quando, 'YYYY-MM-DD HH24:MI:SS'), 'usuario', s.usuario,
        'aparelho', s.aparelho, 'sessao', s.sessao, 'ip', s.ip, 'versao', s.versao_escopo, 'marcacoes', s.marcacoes, 'anotacoes', s.anotacoes,
        'desligados', s.desligados, 'total', s.total) ORDER BY s.id) FROM (SELECT * FROM demo_escopo ORDER BY id DESC LIMIT 300) s), '[]'::jsonb),
    'respostas', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', r.id, 'quando', to_char(r.quando, 'YYYY-MM-DD HH24:MI:SS'), 'usuario', r.usuario,
        'aparelho', r.aparelho, 'sessao', r.sessao, 'ip', r.ip, 'respostas', r.respostas) ORDER BY r.id) FROM (SELECT * FROM demo_respostas ORDER BY id DESC LIMIT 300) r), '[]'::jsonb),
    'colunas_eventos', jsonb_build_array('id', 'quando', 'usuario', 'aparelho', 'sessao', 'ip', 'pagina', 'tela', 'acao', 'detalhe')
  );
EXCEPTION WHEN OTHERS THEN
  RETURN NULL;
END;
$$;

-- Prazo (#99): o registro de cada aparelho (eventos, escopos e questionários) é apagado 90 dias depois do último uso dele;
-- o que não tem aparelho, 90 dias depois de gravado. Roda no 03, todo dia.
CREATE OR REPLACE FUNCTION demo_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_corte timestamp := (now() AT TIME ZONE 'America/Sao_Paulo') - interval '90 days'; v_ap text[]; e int; s int; r int; d int;
BEGIN
  SELECT COALESCE(array_agg(aparelho), '{}') INTO v_ap FROM demo_dispositivos WHERE ultima_vez < v_corte;
  DELETE FROM demo_eventos WHERE aparelho = ANY (v_ap) OR (quando < v_corte AND NOT EXISTS (SELECT 1 FROM demo_dispositivos x WHERE x.aparelho = demo_eventos.aparelho));
  GET DIAGNOSTICS e = ROW_COUNT;
  DELETE FROM demo_escopo WHERE aparelho = ANY (v_ap) OR (quando < v_corte AND NOT EXISTS (SELECT 1 FROM demo_dispositivos x WHERE x.aparelho = demo_escopo.aparelho));
  GET DIAGNOSTICS s = ROW_COUNT;
  DELETE FROM demo_respostas WHERE aparelho = ANY (v_ap) OR (quando < v_corte AND NOT EXISTS (SELECT 1 FROM demo_dispositivos x WHERE x.aparelho = demo_respostas.aparelho));
  GET DIAGNOSTICS r = ROW_COUNT;
  DELETE FROM demo_dispositivos WHERE aparelho = ANY (v_ap);
  GET DIAGNOSTICS d = ROW_COUNT;
  RETURN jsonb_build_object('eventos', e, 'escopos', s, 'respostas', r, 'aparelhos', d);
END $$;

-- ============================================================ 5) prazos que faltavam (N-03, S-07, S-09, #99; DEC-134)

-- rx_painel_limpar copiada do sql/051. Mudanças (sql/059): a equipe removida, os convites vencidos e os pedidos de
-- reenviar o link (os trechos marcados). Continua rodando no 03 (todo dia) e a cada pedido de código.
CREATE OR REPLACE FUNCTION rx_painel_limpar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM painel_usuarios u WHERE NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = u.cliente_id AND btrim(c.status) <> 'Dados apagados');
  DELETE FROM painel_desafios z WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = z.usuario_id);
  DELETE FROM painel_sessoes s WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = s.usuario_id);
  DELETE FROM painel_aparelhos a WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = a.usuario_id);
  DELETE FROM painel_registro WHERE quando < now() - interval '12 months';
  DELETE FROM painel_desafios WHERE expira_em < now() - interval '1 day';
  DELETE FROM painel_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '2 hours')) < now() - interval '30 days';
  DELETE FROM painel_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  -- sql/051: pedidos de exclusão da conta (DEC-114)
  DELETE FROM conta_exclusoes WHERE confirmado_em IS NULL AND pedido_em < now() - interval '12 months';
  DELETE FROM conta_exclusoes e WHERE e.confirmado_em IS NOT NULL
     AND COALESCE(e.fim_contrato, (e.confirmado_em AT TIME ZONE 'America/Sao_Paulo')::date) < (now() AT TIME ZONE 'America/Sao_Paulo')::date - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = e.cliente_id AND btrim(COALESCE(c.status, '')) NOT IN ('Cancelado', 'Dados apagados', 'Teste encerrado'));
  -- sql/059 (N-03, DEC-134): quem saiu da equipe, 30 dias depois da remoção; o convite vencido (7 dias sem senha), 7 dias
  -- depois de vencer. Com as sessões, lembranças e desafios da pessoa. O painel_registro guarda só o número dela.
  DELETE FROM painel_usuarios WHERE papel = 'equipe' AND desativado_em IS NOT NULL AND desativado_em < now() - interval '30 days';
  DELETE FROM painel_usuarios WHERE papel = 'equipe' AND desativado_em IS NULL AND senha_hash IS NULL AND criado_em < now() - interval '14 days';
  DELETE FROM painel_desafios z WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = z.usuario_id);
  DELETE FROM painel_sessoes s WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = s.usuario_id);
  DELETE FROM painel_aparelhos a WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = a.usuario_id);
  -- sql/059 (S-09): os pedidos de "reenviar o link" (IP e clínica) saem com 2 dias todo dia, não só quando chega outro.
  DELETE FROM painel_reenvios WHERE quando < now() - interval '2 days';
$$;


-- Os outros prazos do 03 que não tinham rotina (sql/059): pedidos de exclusão do titular (pacientes_exclusoes, S-07), 5
-- anos depois do fim do contrato, como a conta_exclusoes (DEC-114): a clínica com os dados apagados (25 e 31) e a data do
-- apagamento (expurgo_em) há mais de 5 anos; se a clínica voltar (sql/053), a prova fica. E o registro da demonstração
-- do Dr. André (demo_limpar, #99). Devolve o que apagou (sem dado pessoal) para o 03.
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int;
BEGIN
  DELETE FROM pacientes_exclusoes x
   WHERE x.excluido_em < now() - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = x.cliente_id
                      AND (btrim(COALESCE(c.status, '')) <> 'Dados apagados' OR COALESCE(rx_data_segura(c.expurgo_em), v_hoje) > v_hoje - interval '5 years'));
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'demo', demo_limpar());
END $$;
