-- RXSync: dados pessoais e prazos (#158, #67, #99, #161, #98 e N-12; DEC-131, DEC-134 e DEC-135; pacote 4b do PR 1 de
--   22/10/2026).
-- O que é (cada parte com o seu título abaixo):
--   1) mini teste do site fora do Telegram (W-02): a lista dos testes (clínica, WhatsApp, conversa) passa a ficar só na
--      Central › Funil (rx_central_tela_funil, cópia do sql/027), por 90 dias, como o pedido de demonstração (DEC-061);
--   2) mini teste (40): até 8 chamadas à IA por teste (coluna chamadas_ia, W-01) e a criação e a reserva com trava
--      (rx_mini_teste_criar e rx_mini_teste_reservar, W-06);
--   3) formulário de demonstração (41): o limite de 30 por hora conferido antes do aviso (rx_central_pedido_conferir, W-04);
--   4) registro da demonstração sob medida do antigo cliente (42): IP só resumido (demo_ip_resumo; os antigos também), limites por
--      aparelho e do total (W-03), e o prazo de 90 dias depois do último uso (demo_limpar, que o 03 chama; #99);
--   5) prazos que faltavam, todos no 03: equipe removida e convites vencidos (rx_painel_limpar, N-03), pedidos de reenviar
--      o link (S-09) e pacientes_exclusoes 5 anos depois do fim do contrato (rx_limpeza_prazos, S-07);
--   6) fim do contrato (#67, N-05; DEC-131): o painel abre nos 15 dias só para baixar e sair (rx_painel_so_baixar,
--      rx_painel_aberto e rx_painel, cópias do sql/042 e do sql/051); a Central pede o envio das conversas ao e-mail do
--      cadastro (tabela conversas_envios, rx_central_conversas_enviar, rx_conversas_pegar e rx_conversas_resultado; a ação
--      conversas_enviar entra na rx_central e na rx_central_niveis, cópias do sql/056); o 31 monta e envia;
--   7) Central: um pedido de código por vez (rx_central_preparar, cópia do sql/028; S-04).
-- Quem usa: workflows 03, 04, 29, 31, 40, 41 e 42 (cada um na sua parte).
-- Pode rodar de novo sem problema: CREATE OR REPLACE, ADD COLUMN IF NOT EXISTS e CREATE TABLE IF NOT EXISTS.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão; só os trechos marcados "sql/059" mudam):
--   rx_central_tela_funil (sql/027); demo_gravar_eventos, demo_salvar e demo_ler (sql/025); rx_painel_limpar e rx_painel
--   (sql/051); rx_painel_aberto (sql/042); rx_central e rx_central_niveis (sql/056); rx_central_preparar (sql/028).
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

-- ============================================================ 4) registro da demonstração sob medida do antigo cliente (#99, W-03; DEC-134 e DEC-135)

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
-- sob medida do antigo cliente (demo_limpar, #99). Devolve o que apagou (sem dado pessoal) para o 03.
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int;
BEGIN
  DELETE FROM pacientes_exclusoes x
   WHERE x.excluido_em < now() - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = x.cliente_id
                      AND (btrim(COALESCE(c.status, '')) <> 'Dados apagados' OR COALESCE(rx_data_segura(c.expurgo_em), v_hoje) > v_hoje - interval '5 years'));
  GET DIAGNOSTICS n = ROW_COUNT;
  -- Os pedidos de envio das conversas (#67, parte 6 abaixo): 12 meses, como o registro da Central.
  DELETE FROM conversas_envios WHERE pedido_em < now() - interval '12 months';
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'demo', demo_limpar());
END $$;

-- ============================================================ 6) fim do contrato: o painel só para baixar e as conversas por e-mail (#67, N-05; DEC-131)

-- N-05: nos 15 dias entre o fim do contrato (31) ou do teste (25) e o apagamento dos dados, o dono ainda entra no painel
-- (e-mail e senha), mas só para o "Baixar meus dados" e o "Sair". O 31 continua apagando o token interno do painel, e por
-- isso os workflows 12, 13, 23, 24 e 32 recusam tudo (rx_painel_token devolve NULL); o 29 (rx_painel) só deixa entrar,
-- criar a senha (sem trocar o token nem pedir os Termos), baixar os dados e sair.
CREATE OR REPLACE FUNCTION rx_painel_so_baixar(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(COALESCE(status, '')) IN ('Cancelado', 'Teste encerrado')
                   AND btrim(COALESCE(token_autoedicao, '')) = '');
$$;

-- Painel aberto (cópia do sql/042): com o token, como antes, ou no fim do contrato, só para baixar (sql/059).
CREATE OR REPLACE FUNCTION rx_painel_aberto(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(token_autoedicao) <> '') OR rx_painel_so_baixar(p_cliente);
$$;

-- rx_painel copiada do sql/051. Mudanças (sql/059, N-05): "so_baixar" nas respostas de entrada; no fim do contrato, a
-- senha não pede os Termos nem troca o token, os Termos não aparecem e, das ações da conta, só o dados_exportar vale.
CREATE OR REPLACE FUNCTION rx_painel(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); r jsonb; u painel_usuarios; ap painel_aparelhos; s painel_sessoes; v_sessao text; v_lembr text;
        v_tipo text := split_part(COALESCE(p_nav, ''), ' · ', 1); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_equipe boolean;
BEGIN
  IF p_acao = 'entrar_codigo' THEN
    r := rx_painel_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint;
    v_sessao := rx_painel_abrir_sessao(u.id, 'codigo', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
      'email_aviso', rx_painel_email(u.email, 'Novo acesso ao painel — ' || rx_painel_nome(u.cliente_id),
        '<p>Houve uma entrada no painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> com e-mail, senha e código, em ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho'))
        || ' (IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?')) || ').</p><p>Se não foi você, troque a senha em "Esqueci a senha" no painel e responda este e-mail.</p>'));

  ELSIF p_acao = 'senha_nova' THEN
    IF length(COALESCE(d->>'senha', '')) < 10 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 10 caracteres.'));
    END IF;
    -- Termos: aceitos na primeira senha (e por quem ainda não aceitou). Conferido antes de gastar o código.
    -- sql/050: vale a versão vigente ou a anterior que a página ainda mostra (rx_termos_vigente()->'aceitas'); grava a que veio.
    SELECT p.* INTO u FROM painel_desafios z JOIN painel_usuarios p ON p.id = z.usuario_id WHERE z.hash = rx_central_sha(COALESCE(d->>'desafio', '')) AND z.finalidade = 'senha';
    -- sql/051: a pessoa da equipe, na primeira senha, marca que leu os Termos (fica no painel_registro, não em
    -- aceites_documentos: quem contrata é a clínica, pelo dono).
    -- sql/059 (N-05): no fim do contrato (só baixar e sair), a senha não pede os Termos.
    IF u.id IS NOT NULL AND NOT rx_painel_so_baixar(u.cliente_id) AND ((u.papel = 'equipe' AND u.senha_hash IS NULL) OR (u.papel <> 'equipe' AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao IN (SELECT jsonb_array_elements_text(rx_termos_vigente()->'aceitas')))))
       AND (COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR NOT (rx_termos_vigente()->'aceitas') ? COALESCE(d->>'versao_termos', '')) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'termos', true, 'mensagem', 'Para criar a senha, marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente()->>'versao') || ').'));
    END IF;
    r := rx_painel_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint FOR UPDATE;
    v_primeira := u.senha_hash IS NULL;
    v_equipe := u.papel = 'equipe';   -- sql/051
    UPDATE painel_usuarios SET senha_hash = crypt(d->>'senha', gen_salt('bf', 10)), senha_em = now() WHERE id = u.id;
    -- sql/050: grava a versão que a pessoa aceitou na tela (a vigente ou a anterior), se ainda não estiver gravada.
    IF v_equipe AND v_primeira THEN
      PERFORM rx_painel_registrar('termos_ciente', jsonb_build_object('versao', d->>'versao_termos'), u.id, u.cliente_id, v_ip, p_nav);   -- sql/051
    ELSIF NOT v_equipe AND COALESCE((d->>'aceite_termos')::boolean, false) AND (rx_termos_vigente()->'aceitas') ? COALESCE(d->>'versao_termos', '')
       AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (u.cliente_id, 'termos', d->>'versao_termos', 'painel_senha', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
    END IF;
    -- A senha nova encerra as outras sessões e lembranças da pessoa; a primeira senha troca o token do painel (o link
    -- antigo para na hora; os workflows 10, 13 e 26 leem o token novo do banco).
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND encerrada_em IS NULL;
    UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND desativado_em IS NULL;
    IF v_primeira AND NOT v_equipe AND NOT rx_painel_so_baixar(u.cliente_id) THEN   -- sql/051: só a primeira senha do dono troca o token; sql/059: nunca no fim do contrato
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', u.cliente_id, 'token_autoedicao', rx_token_28()));
    END IF;
    PERFORM rx_painel_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', u.id, u.cliente_id, v_ip, p_nav);
    v_sessao := rx_painel_abrir_sessao(u.id, 'senha_nova', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'primeira', v_primeira, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
      'email_aviso', rx_painel_email(u.email, CASE WHEN v_primeira THEN 'Senha do painel criada — ' ELSE 'Senha do painel trocada — ' END || rx_painel_nome(u.cliente_id),
        '<p>A senha do painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> foi ' || CASE WHEN v_primeira THEN 'criada' ELSE 'trocada' END
        || '. A partir de agora, entre em <a href="https://rxsync.com.br/autoedicao.html">rxsync.com.br/autoedicao.html</a> com este e-mail e a senha'
        || CASE WHEN v_primeira AND v_equipe THEN '' WHEN v_primeira THEN '; o link antigo do painel deixou de funcionar' ELSE '; os outros aparelhos saíram do painel' END || '.</p>'
        || '<p>Se não foi você, responda este e-mail.</p>'),
      'telegram', CASE WHEN v_primeira AND v_equipe THEN '👥 Painel: uma pessoa da equipe de ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.'
                       WHEN v_primeira THEN '🔐 Painel: ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha; o link antigo parou.' END);

  ELSIF p_acao = 'retomar' THEN
    -- Aparelho lembrado. Folga de rede: enquanto a lembrança nova nunca foi usada, a anterior vale por 24 horas, do mesmo
    -- tipo de aparelho, e devolve a MESMA nova. Fora disso, a anterior é cópia: desativa e avisa.
    r := rx_painel_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF COALESCE(d->>'lembranca', '') !~ '^[0-9a-f]{64}$' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true)); END IF;
    SELECT * INTO ap FROM painel_aparelhos WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
    IF FOUND THEN
      v_lembr := rx_central_sorteio(32);
      UPDATE painel_aparelhos SET anterior_hash = atual_hash, anterior_ate = now() + interval '24 hours', atual_hash = rx_central_sha(v_lembr), atual_pendente = v_lembr
       WHERE id = ap.id;
    ELSE
      SELECT * INTO ap FROM painel_aparelhos WHERE anterior_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
      IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre com o e-mail e a senha.')); END IF;
      IF ap.atual_pendente IS NULL OR ap.anterior_ate <= now() OR ap.tipo_aparelho <> v_tipo THEN
        UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'copia' WHERE id = ap.id;
        SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
        PERFORM rx_painel_registrar('aparelho_copia', jsonb_build_object('aparelho', ap.id), u.id, u.cliente_id, v_ip, p_nav);
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Por segurança, entre de novo com o e-mail e a senha.'),
          'email_aviso', rx_painel_email(u.email, 'Acesso bloqueado num aparelho — ' || rx_painel_nome(u.cliente_id),
            '<p>Um aparelho tentou entrar no painel com uma lembrança antiga (' || rx_html(COALESCE(NULLIF(p_nav, ''), '?')) || ', IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?'))
            || '). Por segurança, o "Lembrar este aparelho" foi desligado nele: entre de novo com o e-mail e a senha.</p><p>Se não foi você, troque a senha em "Esqueci a senha".</p>'));
      END IF;
      v_lembr := ap.atual_pendente;   -- a mesma nova (a página não recebeu a resposta anterior)
    END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
    IF u.desativado_em IS NOT NULL OR u.senha_hash IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'O painel desta conta está fechado.'));
    END IF;
    IF ap.vence_em <= now() OR ap.ultimo_uso_em <= now() - interval '30 days' OR rx_painel_conta_presa(u.id) THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'vencido' WHERE id = ap.id;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre de novo com o e-mail e a senha (o aparelho lembrado venceu).'));
    END IF;
    UPDATE painel_aparelhos SET ultimo_uso_em = now(), ultimo_ip = v_ip WHERE id = ap.id;
    v_sessao := rx_painel_abrir_sessao(u.id, 'lembranca', ap.id, v_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)));   -- sql/059

  ELSIF p_acao = 'lembranca_usada' THEN
    -- A página guardou a lembrança nova: daí em diante a anterior não vale mais (fim da folga).
    UPDATE painel_aparelhos SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  -- sql/050: Termos novos para quem já é cliente (DEC-107, DEC-113). Só com a sessão do painel.
  ELSIF p_acao = 'termos_estado' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);   -- aqui, o cliente da sessão
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    -- sql/059 (N-05, DEC-131): contrato ou teste encerrado: o painel só baixa os dados e sai (nada de Termos).
    IF rx_painel_so_baixar(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'so_baixar', true, 'papel', u.papel,
        'mensagem', 'O contrato terminou. Até os dados serem apagados (15 dias depois do fim), o painel só baixa a agenda e os pacientes, em Conta › Baixar meus dados.'));
    END IF;
    -- sql/051: a equipe não aceita os Termos pela clínica (nem o aceite tácito): para ela, nada pendente. O papel vai
    -- junto, para o painel esconder o que é só do dono.
    IF u.papel = 'equipe' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'versao', rx_termos_vigente()->>'versao', 'papel', 'equipe'));
    END IF;
    r := rx_painel_termos(v_sessao, v_ip, p_nav);
    IF r IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    RETURN jsonb_build_object('resposta', r || jsonb_build_object('ok', true, 'papel', 'dono'));

  ELSIF p_acao = 'termos_aceitar' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);   -- aqui, o cliente da sessão
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF rx_painel_so_baixar(v_sessao) THEN   -- sql/059
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    IF u.papel = 'equipe' THEN   -- sql/051: só o dono aceita os Termos pela clínica
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta aceita os Termos pela clínica.'));
    END IF;
    IF COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR COALESCE(d->>'versao_termos', '') <> (rx_termos_vigente()->>'versao') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente()->>'versao') || ').'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = v_sessao AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (v_sessao, 'termos', d->>'versao_termos', 'painel_nova_versao', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
      PERFORM rx_painel_registrar('termos_aceitos', jsonb_build_object('versao', d->>'versao_termos'), u.id, v_sessao, v_ip, p_nav);   -- sql/051: a pessoa
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'versao', d->>'versao_termos'));

  -- sql/051: só com a sessão do dono: equipe (DEC-115), pedido de exclusão da conta (DEC-114) e "Baixar meus dados".
  ELSIF p_acao IN ('equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar') THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF u.id IS NULL OR (u.papel <> 'dono' AND rx_painel_acao_nivel(p_acao) <> 'todos') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
    END IF;
    -- sql/059 (N-05): no fim do contrato, só o "Baixar meus dados".
    IF rx_painel_so_baixar(v_sessao) AND p_acao <> 'dados_exportar' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    IF p_acao = 'equipe_listar' THEN RETURN jsonb_build_object('resposta', rx_painel_equipe_listar(u)); END IF;
    IF p_acao = 'equipe_convidar' THEN RETURN rx_painel_equipe_convidar(u, d->>'email', v_ip, p_nav); END IF;
    IF p_acao = 'equipe_remover' THEN
      RETURN rx_painel_equipe_remover(u, CASE WHEN COALESCE(d->>'pessoa', '') ~ '^\d{1,18}$' THEN (d->>'pessoa')::bigint END, v_ip, p_nav);
    END IF;
    IF p_acao = 'conta_exclusao_pedir' THEN RETURN rx_conta_exclusao_pedir(u, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', rx_painel_dados_exportar(u, d->>'parte', CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN (d->>'pagina')::int ELSE 0 END, v_ip, p_nav));

  -- sql/051: o link de exclusão da conta (sem sessão; vem do e-mail). Link que não existe conta como tentativa errada do IP.
  ELSIF p_acao IN ('conta_exclusao_ver', 'conta_exclusao_confirmar') THEN
    r := rx_painel_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF (rx_conta_exclusao_achar(d->>'link')).id IS NULL THEN
      PERFORM rx_painel_errou('exclusao_link', NULL, v_ip, p_nav);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale. Peça outro no painel: Conta › Plano e pagamento.'));
    END IF;
    IF p_acao = 'conta_exclusao_ver' THEN RETURN rx_conta_exclusao_ver(d->>'link'); END IF;
    RETURN rx_conta_exclusao_confirmar(d->>'link', v_ip, p_nav, COALESCE(d->>'_ua', p_nav));

  ELSIF p_acao = 'sair' THEN
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE token_hash = rx_central_sha(COALESCE(p_sessao, '')) AND encerrada_em IS NULL RETURNING * INTO s;
    IF COALESCE((d->>'esquecer')::boolean, false) AND COALESCE(d->>'lembranca', '') <> '' THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'sair' WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL;
    END IF;
    IF s.id IS NOT NULL THEN PERFORM rx_painel_registrar('saida', '{}', s.usuario_id, s.cliente_id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'));
END $$;


-- #67 (DEC-131): pedidos de envio do histórico das conversas (Chatwoot) ao e-mail do cadastro da clínica. O Jean pede na
-- Central (ficha da clínica, nível 2); o 31 monta o arquivo (CSV, uma linha por mensagem) e manda pelo Resend direto para
-- o e-mail do cadastro: o arquivo não passa pela Central nem pelo Telegram. Vale para contrato ativo, encerrado ou teste
-- encerrado, enquanto as caixas existem (até os dados serem apagados).
CREATE TABLE IF NOT EXISTS conversas_envios (
  id          bigserial   PRIMARY KEY,                    -- número do pedido
  cliente_id  text        NOT NULL,                       -- a clínica
  pedido_em   timestamptz NOT NULL DEFAULT now(),         -- quando o Jean pediu na Central
  situacao    text        NOT NULL DEFAULT 'na_fila'      -- na_fila, montando, enviado ou falhou
              CHECK (situacao IN ('na_fila', 'montando', 'enviado', 'falhou')),
  montando_em timestamptz,                                -- quando o 31 pegou o pedido
  enviado_em  timestamptz,                                -- quando o e-mail saiu
  mensagens   int,                                        -- quantas mensagens foram no arquivo
  erro        text        NOT NULL DEFAULT ''             -- motivo da falha (sem dado pessoal)
);
CREATE INDEX IF NOT EXISTS conversas_envios_cliente ON conversas_envios (cliente_id, pedido_em);
COMMENT ON TABLE conversas_envios IS 'Pedidos de envio do histórico das conversas ao e-mail do cadastro (#67, DEC-131): só a situação; o arquivo nunca fica no banco. 12 meses.';

-- Pedido da Central (ação conversas_enviar, nível 2): confere a clínica, o e-mail e as caixas; um pedido aberto por vez.
CREATE OR REPLACE FUNCTION rx_central_conversas_enviar(d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_id bigint;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  IF btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os dados desta clínica já foram apagados: não há conversas para enviar.'));
  END IF;
  IF btrim(COALESCE(c.email, '')) !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O cadastro não tem um e-mail válido.'));
  END IF;
  IF COALESCE(NULLIF(btrim(c.inbox_id_whatsapp), ''), NULLIF(btrim(c.inbox_id), ''), NULLIF(btrim(c.inbox_id_teste), '')) IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não tem caixa de conversas no Chatwoot.'));
  END IF;
  IF EXISTS (SELECT 1 FROM conversas_envios WHERE cliente_id = c.cliente_id AND situacao IN ('na_fila', 'montando')) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já há um envio na fila para esta clínica.'));
  END IF;
  INSERT INTO conversas_envios (cliente_id) VALUES (c.cliente_id) RETURNING id INTO v_id;
  PERFORM rx_central_registrar('conversas_enviar', jsonb_build_object('cliente_id', c.cliente_id, 'pedido', v_id), p_ip, p_nav, p_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pedido', v_id,
      'mensagem', 'Pedido na fila: em até 15 minutos o arquivo das conversas vai para o e-mail do cadastro (' || rx_painel_mascarar(c.email) || '). Ele não passa pela Central.'),
    'telegram', '💬 Central: envio das conversas de ' || rx_central_nome(c) || ' (' || c.cliente_id || ') pedido. O arquivo vai só para o e-mail do cadastro.');
END $$;

-- 31 (a cada 15 minutos): pega um pedido por vez. Pedido "montando" há mais de 1 hora (o 31 caiu no meio) volta para a
-- fila uma vez; na segunda, falha. Devolve a clínica, o e-mail e as caixas (só para o 31; nada disso fica no pedido).
CREATE OR REPLACE FUNCTION rx_conversas_pegar() RETURNS TABLE (pedido bigint, cliente_id text, email text, nome text, caixas text[])
LANGUAGE plpgsql AS $$
DECLARE e conversas_envios; c cadastro;
BEGIN
  UPDATE conversas_envios SET situacao = CASE WHEN erro = 'demorou' THEN 'falhou' ELSE 'na_fila' END, erro = 'demorou'
   WHERE situacao = 'montando' AND montando_em < now() - interval '1 hour';
  SELECT * INTO e FROM conversas_envios WHERE situacao = 'na_fila' ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED;
  IF e.id IS NULL THEN RETURN; END IF;
  SELECT * INTO c FROM cadastro x WHERE x.cliente_id = e.cliente_id ORDER BY x.row_number LIMIT 1;
  IF c.cliente_id IS NULL OR btrim(COALESCE(c.status, '')) = 'Dados apagados' THEN
    UPDATE conversas_envios SET situacao = 'falhou', erro = 'dados apagados' WHERE id = e.id;
    RETURN;
  END IF;
  UPDATE conversas_envios SET situacao = 'montando', montando_em = now() WHERE id = e.id;
  RETURN QUERY SELECT e.id, c.cliente_id, btrim(c.email), rx_central_nome(c),
    ARRAY(SELECT DISTINCT x FROM unnest(ARRAY[btrim(c.inbox_id_whatsapp), btrim(c.inbox_id), btrim(c.inbox_id_teste)]) x WHERE x ~ '^\d{1,10}$');
END $$;

-- 31: resultado do envio. Devolve o texto do Telegram (só a clínica e a contagem).
CREATE OR REPLACE FUNCTION rx_conversas_resultado(p_pedido bigint, p_ok boolean, p_mensagens int, p_erro text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE e conversas_envios; v_nome text;
BEGIN
  UPDATE conversas_envios SET situacao = CASE WHEN p_ok THEN 'enviado' ELSE 'falhou' END, enviado_em = CASE WHEN p_ok THEN now() END,
         mensagens = p_mensagens, erro = left(COALESCE(p_erro, ''), 200)
   WHERE id = p_pedido AND situacao = 'montando' RETURNING * INTO e;
  IF e.id IS NULL THEN RETURN ''; END IF;
  SELECT rx_central_nome(c) INTO v_nome FROM cadastro c WHERE c.cliente_id = e.cliente_id ORDER BY c.row_number LIMIT 1;
  RETURN CASE WHEN p_ok THEN '💬 Conversas de ' || COALESCE(v_nome, e.cliente_id) || ' (' || e.cliente_id || ') enviadas ao e-mail do cadastro: '
                         || COALESCE(p_mensagens, 0) || ' mensagem(ns).'
              ELSE '⚠️ O envio das conversas de ' || COALESCE(v_nome, e.cliente_id) || ' (' || e.cliente_id || ') falhou: '
                   || left(COALESCE(p_erro, '?'), 200) || '. Peça de novo na Central.' END;
END $$;

-- rx_central_niveis e rx_central copiadas do sql/056. Mudança (sql/059): a ação conversas_enviar (nível 2).
CREATE OR REPLACE FUNCTION rx_central_niveis() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'acoes', '{
      "cliente_editar_assistente": 1, "cliente_editar_configuracoes": 1, "cliente_editar_recursos": 1, "editar_limites": 1,
      "franquia_aviso_registrar": 1, "chave_api_limites": 1, "asaas_foto_atualizar": 1,
      "situacao_pausar": 2, "situacao_retomar": 2, "situacao_reativar": 2, "cancelamento_desfazer": 2,
      "link_painel_reenviar": 2, "link_conectar_reenviar": 2, "reenviar_onboarding": 2, "recurso_liberar": 2, "recurso_revogar": 2,
      "cliente_editar_empresa": 2, "chave_api_criar": 2, "aviso_destino_definir": 2, "aviso_destino_desligar": 2, "desfazer": 2,
      "plano_trocar": 3, "situacao_suspender": 3, "cancelamento_agendar": 3, "preco_especial": 3, "cobranca_proxima_data": 3,
      "cobranca_vencimento": 3, "implantacao_isentar": 3, "pagamento_receber_dinheiro": 3, "teste_estender": 3,
      "link_painel_novo": 3, "chave_api_revogar": 3, "cobranca_teste_definir": 3,
      "prosp_campanha_salvar": 1, "prosp_conjunto_salvar": 1, "prosp_anuncio_salvar": 1, "prosp_duplicar": 1, "prosp_regra_salvar": 1,
      "prosp_regra_ligar": 1, "prosp_anotar": 1, "prosp_custos_salvar": 1, "prosp_relatorio_salvar": 1, "prosp_numero_situacao": 1,
      "prosp_lead_aprovar": 1, "prosp_lead_marcar": 1, "prosp_lead_assumir": 1, "prosp_ligar": 2, "prosp_apagar_rascunho": 2,
      "prosp_numero_criar": 2, "prosp_numero_qr": 2, "prosp_numero_desconectar": 2, "prosp_numero_webhook": 2, "prosp_numero_teto": 2,
      "prosp_buscar_agora": 2, "prosp_leads_aprovar_todos": 2, "prosp_lead_nao_contatar": 2, "prosp_lead_devolver": 2, "prosp_exportar": 2,
      "prosp_encerrar": 3, "prosp_numero_apagar": 3,
      "prosp_publico_salvar": 1, "prosp_publico_renomear": 1, "prosp_publico_duplicar": 1, "prosp_publico_contato_marcar": 1,
      "prosp_publico_buscar": 2, "prosp_publico_contatos_lote": 2, "prosp_publico_arquivar": 2, "prosp_creditos_teto_salvar": 2,
      "prosp_simular": 1,
      "prosp_sugerir": 2,
      "dem_criar": 1, "dem_desativar": 1, "dem_reativar": 1, "dem_ver": 1, "dem_editar": 2, "dem_apagar": 3,
      "conversas_enviar": 2
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave",
      "prosp_ligar": "desligar/pausar = um toque (nível 1); ligar campanha = nível 3 (nome da campanha); ligar conjunto, anúncio ou número = nível 2",
      "prosp_salvar": "salvar uma camada ativa sobe para o nível 2; trocar o número de um conjunto = nível 3 (nome do conjunto)",
      "prosp_regra_ligar": "desligar uma regra sua = nível 2",
      "prosp_encerrar": "nível 3: o nome da campanha, do conjunto ou do anúncio",
      "prosp_numero_apagar": "nível 3: o nome da instância (prospec-…)",
      "prosp_publico_salvar": "nível 2 quando um conjunto ativo usa o público",
      "prosp_publico_contato_marcar": "tirar = um toque; pôr de volta = nível 2 quando um conjunto ativo usa o público",
      "prosp_conjunto_publicos": "pôr um público num conjunto ativo = nível 3 (nome do conjunto)",
      "ligar_chave": "prosp_busca e prosp_ia: ligar = nível 2; prosp_disparo: ligar = nível 3 (\"Disparo de prospecção\") e só com a Política v10 e o balanceamento; desligar = um toque",
      "nivel_3_senha": "nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas (DEC-095)",
      "prosp_sugerir": "nível 2; só com a chave prosp_politica_sugestoes (só por SQL, DEC-098)",
      "dem_apagar": "nível 3: o nome da clínica do link (apaga o link e todo o uso dele)",
      "conversas_enviar": "nível 2: o arquivo das conversas vai só para o e-mail do cadastro da clínica (DEC-131)",
      "ligar_chave_demo": "demo_links: ligar = nível 2 e só com a Política v17 publicada (chave demo_politica_v17, só por SQL, DEC-125); desligar = um toque"
    }'::jsonb);
$$;


CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_nivel int;
  v_lembr text;   -- sql/048: lembrança do aparelho (DEC-109), no lugar do Face ID
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    -- sql/048 (DEC-109): sem Face ID. A página diz só se a Central já tem senha; a lembrança do aparelho vai pelo retomar.
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL));

  -- sql/048 (DEC-109): aparelho lembrado. A lembrança muda a cada uso; a página guarda a nova e avisa (lembranca_usada).
  ELSIF p_acao = 'retomar' THEN
    RETURN rx_central_retomar(d, v_ip, v_nav);
  ELSIF p_acao = 'lembranca_usada' THEN
    UPDATE central_lembrancas SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: lembra o aparelho, sem perguntar
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'telegram', s->>'telegram');

  ELSIF p_acao = 'senha_nova' THEN
    -- A senha é conferida antes do código: senha curta não gasta tentativa.
    IF length(COALESCE(d->>'senha', '')) < 12 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 12 caracteres.'));
    END IF;
    r := rx_central_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    v_primeira := a.senha_hash IS NULL;
    UPDATE central_acesso SET senha_hash = crypt(d->>'senha', gen_salt('bf', 12)), senha_trocada_em = now(), atualizado_em = now() WHERE id = 1;
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE encerrada_em IS NULL;
    UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;   -- códigos de entrada pendentes também caem
    PERFORM rx_central_aparelhos_desativar('senha_nova');   -- sql/048: os aparelhos lembrados também saem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: este aparelho fica lembrado
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'telegram', s->>'telegram');
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    -- sql/048: "Sair" esquece também este aparelho (a página manda a lembrança dele).
    IF COALESCE((d->>'esquecer')::boolean, false) AND COALESCE(d->>'lembranca', '') <> '' THEN
      UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'sair' WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL;
    END IF;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_aparelhos_desativar('sair_todos');   -- sql/048: os aparelhos lembrados também saem
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  -- sql/048 (DEC-109): esquecer um aparelho lembrado (Segurança) e digitar a senha de novo (nível 3).
  ELSIF p_acao = 'aparelho_esquecer' THEN
    UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'esquecido'
     WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END AND desativado_em IS NULL;
    PERFORM rx_central_registrar('aparelho_esquecido', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true),
      'telegram', '📱 Central RXSync: um aparelho lembrado foi esquecido (Segurança), em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'senha_reconfirmar' THEN
    r := rx_central_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF a.senha_hash IS NULL OR crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    UPDATE central_sessoes SET senha_em = now() WHERE id = v_sessao;
    UPDATE central_lembrancas SET senha_em = now() WHERE id = (SELECT lembranca_id FROM central_sessoes WHERE id = v_sessao);   -- sql/048
    PERFORM rx_central_registrar('senha_reconfirmada', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'config' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'chaves', (SELECT jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'descricao', descricao, 'fase', fase, 'so_por_sql', so_por_sql) ORDER BY fase, chave) FROM central_config),
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao),
      'niveis', rx_central_niveis(),
      'prosp_motor', rx_prosp_motor()));   -- sql/035: sinal de vida do 52 e do 53 nos Ajustes

  ELSIF p_acao = 'ligar_chave' THEN
    -- Num toque (DEC-066, substitui o CONFIRMAR da DEC-062): registro, aviso no Telegram e "Desfazer" na página (que é
    -- mudar de novo). Chave "só por SQL" continua recusada (DEC-057).
    SELECT * INTO k FROM central_config WHERE chave = d->>'chave' FOR UPDATE;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave desconhecida.'));
    END IF;
    IF k.so_por_sql THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta chave só muda por SQL num pull request (DEC-057).'));
    END IF;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    -- Prospecção (DEC-078, DEC-072): desligar é um toque; ligar a busca e a IA é nível 2; ligar o disparo é nível 3 (digitar
    -- "Disparo de prospecção") e só depois da Política v10 publicada e do teste de balanceamento (chaves só por SQL).
    -- sql/056 (DEC-125): ligar os links de demonstração é nível 2 e só depois da Política v17 publicada (chave só por SQL).
    IF k.chave = 'demo_links' AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_demo_links', d, 2);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF rx_central_cfg('demo_politica_v17') <> 'SIM' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'Os links de demonstração só ligam depois da Política de Privacidade v17 publicada (DEC-125).'));
      END IF;
    END IF;
    IF k.chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_' || k.chave, d, CASE WHEN k.chave = 'prosp_disparo' THEN 3 ELSE 2 END);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF k.chave = 'prosp_disparo' AND NOT rx_central_senha_recente(v_sessao) THEN   -- sql/041 (DEC-095)
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
          'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
      IF k.chave = 'prosp_disparo' AND (rx_central_cfg('prosp_politica_v10') <> 'SIM' OR rx_central_cfg('prosp_balanceamento') <> 'SIM') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'O disparo só liga depois da Política de Privacidade v10 publicada e do teste de balanceamento (DEC-072).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  -- Níveis de confirmação (DEC-066, sql/030): conferidos aqui, antes de qualquer edição. Passou: o pedido segue para as
  -- funções de sempre (rx_central_cliente e rx_central_editar, sem mudança), com o "CONFIRMAR" e o código da clínica que
  -- elas esperam.
  v_nivel := rx_central_nivel(p_acao, d);
  -- sql/035 (DEC-085): ação sem nível só passa se for uma leitura da lista fixa; edição sem nível é recusada (antes seguia
  -- como nível 1). Ação desconhecida também para aqui.
  IF v_nivel IS NULL AND NOT (p_acao = ANY (rx_central_leituras())) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sem_nivel', true,
      'mensagem', 'Ação inválida ou sem nível de confirmação: recusada.'));
  END IF;
  IF v_nivel IS NOT NULL THEN
    r := rx_central_conferir_nivel(p_acao, d, v_nivel);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    -- sql/041 (DEC-095): nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas.
    IF v_nivel = 3 AND NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
        'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
  END IF;

  -- sql/041 (DEC-096): ver o prompt inteiro, o prompt que uma resposta usou e "Testar conversa".
  IF p_acao IN ('prosp_prompt_ver', 'prosp_prompt_texto', 'prosp_simular') THEN
    RETURN rx_central_prosp_prompt(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/043 (DEC-098): Revisar conversas (leitura) e Sugerir melhorias (nível 2, já conferido acima).
  IF p_acao IN ('prosp_conversas', 'prosp_sugerir') THEN
    RETURN rx_central_prosp_conversas(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/059 (#67, DEC-131): enviar o histórico das conversas ao e-mail do cadastro (nível 2, já conferido acima).
  IF p_acao = 'conversas_enviar' THEN
    RETURN rx_central_conversas_enviar(d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/056 (DEC-125): Marketing › Demonstrações (as leituras e as edições; o nível já foi conferido acima).
  IF p_acao IN ('dem_lista', 'dem_link', 'dem_visita', 'dem_criar', 'dem_editar', 'dem_desativar', 'dem_reativar', 'dem_ver', 'dem_apagar') THEN
    RETURN rx_central_demonstracoes(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- Prospecção (sql/031, DEC-069 a DEC-079): telas e edições de Marketing › Prospecção. A chave de cada parte e as regras
  -- ficam na rx_central_prosp; o nível já foi conferido acima.
  IF p_acao IN ('prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
                'prosp_relatorio', 'prosp_buscas', 'prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar',
                'prosp_duplicar', 'prosp_regra_salvar', 'prosp_regra_ligar', 'prosp_anotar', 'prosp_custos_salvar',
                'prosp_relatorio_salvar', 'prosp_numero_situacao', 'prosp_lead_aprovar', 'prosp_lead_marcar', 'prosp_lead_assumir',
                'prosp_ligar', 'prosp_apagar_rascunho', 'prosp_numero_criar', 'prosp_numero_qr', 'prosp_numero_desconectar',
                'prosp_numero_webhook', 'prosp_numero_teto', 'prosp_buscar_agora', 'prosp_leads_aprovar_todos',
                'prosp_lead_nao_contatar', 'prosp_lead_devolver', 'prosp_exportar', 'prosp_encerrar', 'prosp_numero_apagar',
                'prosp_publicos', 'prosp_publico', 'prosp_publico_salvar', 'prosp_publico_renomear', 'prosp_publico_duplicar', 'prosp_publico_buscar', 'prosp_publico_contato_marcar', 'prosp_publico_contatos_lote', 'prosp_publico_arquivar', 'prosp_creditos_teto_salvar') THEN   -- sql/036: públicos
    BEGIN
      RETURN rx_central_prosp(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Aba Clientes (sql/029): ações novas e os limites (com as regras da cláusula 11.4). O desfazer das edições novas
  -- fica aqui; o das antigas continua na rx_central_editar.
  IF p_acao IN ('cliente_sensivel', 'cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes',
                'cliente_editar_recursos', 'editar_limites', 'franquia_aviso_registrar', 'recurso_liberar', 'recurso_revogar',
                'plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                'pagamento_receber_dinheiro', 'asaas_foto_atualizar', 'teste_estender', 'cobranca_teste_definir', 'situacao_suspender',
                'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer',
                'link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar', 'chave_api_limites')
     OR (p_acao = 'desfazer' AND EXISTS (SELECT 1 FROM central_registro rg WHERE rg.id = NULLIF(d->>'registro_id', '')::bigint
                                          AND rg.evento = ANY (rx_central_desfaziveis()))) THEN
    BEGIN
      RETURN rx_central_cliente(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Edições (fase 3)
  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'chave_api_revogar', 'aviso_destino_definir',
                'aviso_destino_desligar', 'desfazer') THEN
    BEGIN
      RETURN rx_central_editar(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Telas (leitura)
  v_tela := CASE p_acao WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
    WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
    WHEN 'funil' THEN 'tela_funil' WHEN 'sessoes' THEN 'tela_sessoes' WHEN 'funil_completo' THEN 'tela_funil_completo'
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes' END;
  IF v_tela IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF rx_central_cfg(v_tela) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_tela, 'mensagem', 'Esta tela está desligada.'));
  END IF;
  r := CASE p_acao
    WHEN 'inicio' THEN rx_central_tela_inicio()
    WHEN 'clientes' THEN rx_central_tela_clientes()
    WHEN 'cliente' THEN rx_central_tela_cliente(d->>'cliente_id')
    WHEN 'dinheiro' THEN rx_central_tela_dinheiro()
    WHEN 'uso' THEN rx_central_tela_uso()
    WHEN 'sistema' THEN rx_central_tela_sistema()
    WHEN 'avisos' THEN rx_central_tela_avisos(d)
    WHEN 'funil' THEN rx_central_tela_funil()
    WHEN 'sessoes' THEN rx_central_tela_sessoes(v_sessao)
    WHEN 'funil_completo' THEN rx_central_tela_funil_completo()
    WHEN 'registro' THEN rx_central_tela_registro()
    WHEN 'chaves_api' THEN rx_central_tela_chaves_api()
    WHEN 'agregados' THEN rx_central_tela_agregados() END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;


-- ============================================================ 7) menores da #158 (S-04; os outros são nos workflows 02, 04 e 05)

-- rx_central_preparar copiada do sql/028. Mudança (sql/059): a linha da Central travada no começo (S-04).
CREATE OR REPLACE FUNCTION rx_central_preparar(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  a central_acesso; d jsonb := COALESCE(p_dados, '{}'); r jsonb; c jsonb; v_msg text;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80);
  v_email text := lower(btrim(COALESCE(d->>'email', '')));
BEGIN
  -- sql/059 (S-04): um pedido de código por vez (entrar, criar ou trocar a senha). Dois pedidos ao mesmo tempo passavam
  -- os dois pelo limite e deixavam dois códigos valendo; agora o segundo espera o primeiro e vê o limite dele.
  SELECT * INTO a FROM central_acesso WHERE id = 1 FOR UPDATE;
  r := rx_central_resposta_bloqueio(v_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;

  IF p_acao = 'entrar' THEN
    IF a.senha_hash IS NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'criar_senha', true,
        'mensagem', 'A Central ainda não tem senha. Toque em "Criar senha".'));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN RETURN rx_central_errou('email', v_ip, v_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    c := rx_central_novo_codigo('entrar', v_ip, v_nav);
    RETURN jsonb_build_object('desafio', c->>'desafio',
      'codigo_telegram', '🔐 Central RXSync: código de entrada ' || (c->>'codigo') || ' (vale 10 minutos).' || E'\n'
        || 'Pedido de ' || COALESCE(NULLIF(v_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(v_ip, ''), '?')
        || E'\n\n' || 'Não passe este código a ninguém. Se não foi você, alguém sabe a sua senha: troque-a em "Esqueci a senha".');

  ELSIF p_acao = 'senha_pedir' THEN
    v_msg := rx_central_senha_limite();
    IF v_msg IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN
      -- Conta como tentativa errada, mas responde igual ao e-mail certo (com um desafio que não vale nada).
      r := rx_central_errou('email', v_ip, v_nav);
      IF r ? 'telegram' THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', rx_central_msg_codigo('senha')));
    END IF;
    c := rx_central_novo_codigo('senha', v_ip, v_nav);
    RETURN jsonb_build_object('desafio', c->>'desafio',
      'codigo_telegram', '🔐 Central RXSync: código para ' || CASE WHEN a.senha_hash IS NULL THEN 'criar' ELSE 'trocar' END
        || ' a senha: ' || (c->>'codigo') || ' (vale 10 minutos).' || E'\n'
        || 'Pedido de ' || COALESCE(NULLIF(v_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(v_ip, ''), '?')
        || E'\n\n' || 'Não passe este código a ninguém. Se não foi você, ignore: sem o código a senha não muda.');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

