SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/303 · Sai o que não é usado na conversa com a Maria (DEC-526). Nada muda para a clínica, para a Maria nem para o Jean.
-- O que sai:
--   1) o tipo mensagem.pedido: as duas chamadas que o punham na fila quando a indicação ganhava o mês (rx_indicacao_pedido_resultado e
--      rx_indicacao_vale_gatilho). O tipo nunca entrou na maria_eventos, e a rx_maria_evento_cliente devolvia vazio sem gravar. Quem avisa a
--      clínica é o e-mail do mês grátis (sql/255, DEC-454), que fica igual, como o resto da indicação;
--   2) o canal "evento" da aviso_saida: o valor no CHECK, o ELSE da rx_emergencia_lote e o trecho da rx_aviso_sair. Ninguém o grava desde o
--      sql/302 (DEC-525). O campo evento da rx_aviso_tipos fica: é ele que diz quem continua com o 02.
-- As funções são as vigentes (sql/148, sql/298 e sql/302), só sem esses trechos.
-- A rx_maria_saida_resultado de 2 argumentos já tinha saído no sql/288.
-- Se a aviso_saida tiver alguma linha com o canal "evento", o CHECK novo recusa e o arquivo inteiro volta atrás.
-- Quem usa: os workflows 01, 02 e 31 e os gatilhos da indicacoes e da central_avisos.
-- Pode rodar de novo: sim. Apaga dado: não. Nenhuma tabela, coluna nem função nova.
-- =====================================================================================================================

-- ============================================================ 1) a indicação sem o pedido à Maria
CREATE OR REPLACE FUNCTION rx_indicacao_pedido_resultado(p central_pedidos_asaas, p_ok boolean, p_resumo text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE i indicacoes; v_status text := upper(split_part(COALESCE(p_resumo, ''), ' ', 2)); v_apagada boolean := COALESCE(p_resumo, '') ~ ' apagada$';
        a cadastro; b cadastro; v_aviso text := ''; v_alvo jsonb;
BEGIN
  SELECT * INTO i FROM indicacoes WHERE id = CASE WHEN COALESCE(p.efeito->>'indicacao_id', '') ~ '^\d{1,18}$' THEN (p.efeito->>'indicacao_id')::bigint END FOR UPDATE;
  IF NOT FOUND THEN RETURN ''; END IF;
  SELECT * INTO a FROM cadastro WHERE cliente_id = i.quem_indicou ORDER BY row_number LIMIT 1;
  SELECT * INTO b FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
  IF p.tipo = 'desconto_primeira' THEN
    IF p_ok THEN
      UPDATE indicacoes SET desconto_valor = round(COALESCE(rx_indicacao_num(p.efeito->>'valor_cheio'), 0) - COALESCE(rx_indicacao_num(p.corpo->>'value'), 0), 2),
             valor_primeira = rx_indicacao_num(p.corpo->>'value')
       WHERE id = i.id AND pago_em IS NULL;
    ELSIF i.estado = 'em_teste' AND i.pago_em IS NULL THEN
      -- R-2: o Asaas recusou; a cobrança segue cheia e a indicação vai para conferir (nunca "Não valeu" sozinha).
      UPDATE indicacoes SET estado = 'conferir', motivo = 'desconto_recusado', conferir_desde = now(), valor_primeira = NULL,
             detalhe = detalhe || jsonb_build_object('resposta', left(COALESCE(p_resumo, ''), 300))
       WHERE id = i.id;
      v_aviso := '⚠️ Indicação: o Asaas recusou os 15% na primeira mensalidade de ' || COALESCE(rx_central_nome(b), i.indicado) || ' (' || i.indicado
        || '). A cobrança segue cheia; veja em Financeiro › "Ver as indicações".';
    END IF;
  ELSIF p.tipo = 'indicacao_conferir' THEN
    IF i.estado <> 'pagou' THEN RETURN ''; END IF;
    IF NOT p_ok THEN
      UPDATE indicacoes SET detalhe = detalhe || jsonb_build_object('get_falhou_desde', COALESCE(detalhe->>'get_falhou_desde', now()::text)) WHERE id = i.id;
    ELSIF v_apagada OR v_status LIKE 'REFUND%' OR v_status LIKE 'CHARGEBACK%' OR v_status IN ('REFUNDED', 'AWAITING_CHARGEBACK_REVERSAL') THEN
      UPDATE indicacoes SET estado = 'nao_valeu', motivo = 'estorno', detalhe = detalhe || jsonb_build_object('resposta', left(p_resumo, 300)) WHERE id = i.id;
    ELSIF v_status IN ('RECEIVED', 'CONFIRMED', 'RECEIVED_IN_CASH') THEN
      UPDATE indicacoes SET estado = 'mes_ganho', mes_ganho_em = now(), detalhe = detalhe - 'get_falhou_desde' WHERE id = i.id;
      v_aviso := '🎁 Indicação: ' || COALESCE(rx_central_nome(a), i.quem_indicou) || ' (' || i.quem_indicou || ') ganhou 1 mês grátis: '
        || COALESCE(rx_central_nome(b), i.indicado) || ' pagou e passaram os 7 dias.';
    ELSE
      UPDATE indicacoes SET estado = 'conferir', motivo = 'pagamento_nao_confirmado', conferir_desde = now(),
             detalhe = detalhe || jsonb_build_object('resposta', left(p_resumo, 300)) WHERE id = i.id;
      v_aviso := '🔎 Indicação para conferir: o pagamento de ' || COALESCE(rx_central_nome(b), i.indicado) || ' (' || i.indicado || ') está '
        || COALESCE(NULLIF(v_status, ''), 'sem estado') || ' no Asaas. Veja em Financeiro › "Ver as indicações".';
    END IF;
  ELSIF p.tipo = 'indicacao_mes_conferir' THEN
    IF i.estado <> 'usando' THEN RETURN ''; END IF;
    IF p_ok AND NOT v_apagada AND v_status = 'PENDING' THEN
      -- Ainda pendente: o DELETE (R-3: GET logo antes).
      IF NOT rx_indicacao_pedido(i.id, i.quem_indicou, 'indicacao_mes', 'DELETE', i.cobranca_alvo) THEN
        UPDATE indicacoes SET estado = 'mes_ganho', cobranca_alvo = '' WHERE id = i.id;
      END IF;
    ELSIF p_ok THEN
      -- Já paga ou mudou: pula esta e pega a seguinte na próxima rodada.
      UPDATE indicacoes SET estado = 'mes_ganho', puladas = array_append(puladas, cobranca_alvo), cobranca_alvo = '' WHERE id = i.id;
    ELSE
      UPDATE indicacoes SET estado = 'mes_ganho', cobranca_alvo = '' WHERE id = i.id;
    END IF;
  ELSIF p.tipo = 'indicacao_mes' THEN
    IF i.estado <> 'usando' THEN RETURN ''; END IF;
    v_alvo := i.detalhe->'alvo';
    IF p_ok THEN
      UPDATE indicacoes SET estado = 'mes_usado', mes_usado_em = now(), cobranca_removida = cobranca_alvo, cobranca_alvo = '',
             vencimento_removido = CASE WHEN COALESCE(v_alvo->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN (v_alvo->>'vencimento')::date END
       WHERE id = i.id;
      v_aviso := '💳 Indicação: o mês grátis de ' || COALESCE(rx_central_nome(a), i.quem_indicou) || ' (' || i.quem_indicou || ') foi usado: a cobrança de '
        || COALESCE(to_char((v_alvo->>'vencimento')::date, 'DD/MM/YYYY'), '?') || ' saiu do Asaas.';
    ELSE
      -- A cobrança recusada fica entre as puladas: depois do "Vale", a rodada escolhe a seguinte, sem tentar a mesma todo dia.
      UPDATE indicacoes SET estado = 'conferir', motivo = 'remover_recusado', conferir_desde = now(),
             puladas = CASE WHEN cobranca_alvo <> '' AND NOT (cobranca_alvo = ANY (puladas)) THEN array_append(puladas, cobranca_alvo) ELSE puladas END,
             cobranca_alvo = '',
             detalhe = detalhe || jsonb_build_object('resposta', left(COALESCE(p_resumo, ''), 300)) WHERE id = i.id;
      v_aviso := '⚠️ Indicação: o Asaas recusou tirar a cobrança do mês grátis de ' || COALESCE(rx_central_nome(a), i.quem_indicou) || ' (' || i.quem_indicou
        || '). O mês continua ganho; veja em Financeiro › "Ver as indicações".';
    END IF;
  END IF;
  RETURN v_aviso;
END $$;

CREATE OR REPLACE FUNCTION rx_indicacao_vale_gatilho() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.estado = 'em_teste' AND NEW.detalhe ? 'cobranca' THEN
    PERFORM rx_indicacao_pedir_desconto(NEW.id);
  ELSIF NEW.estado = 'pagou' AND NEW.motivo IN ('pagamento_nao_confirmado', 'asaas_sem_resposta') THEN
    UPDATE indicacoes SET estado = 'mes_ganho', mes_ganho_em = now(), detalhe = detalhe - 'get_falhou_desde' WHERE id = NEW.id;
  ELSIF NEW.estado = 'mes_ganho' AND NEW.motivo IN ('pix_combinado', 'anual_a_vista') THEN
    UPDATE indicacoes SET estado = 'mes_usado', mes_usado_em = now() WHERE id = NEW.id;
  END IF;
  RETURN NULL;
END $$;

-- ============================================================ 2) a aviso_saida sem o canal "evento"
ALTER TABLE aviso_saida DROP CONSTRAINT IF EXISTS aviso_saida_canal_ck;
ALTER TABLE aviso_saida ADD CONSTRAINT aviso_saida_canal_ck CHECK (canal IN ('maria', 'email', 'hoje'));
COMMENT ON COLUMN aviso_saida.canal IS 'maria (o evento aviso.negocio), email ou hoje (o que o 02 avisa no aparelho e no e-mail).';

CREATE OR REPLACE FUNCTION rx_aviso_sair() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t record; c cadastro; v_canal text; v_chave text; v_evento uuid; v_clinica text := ''; v_nome text := '';
BEGIN
  SELECT * INTO t FROM rx_aviso_tipos() x WHERE x.tipo = rx_aviso_tipo_base(NEW.tipo);
  IF NOT FOUND OR t.rota NOT IN ('agora', 'emergencia') OR t.aviso = '-' THEN RETURN NULL; END IF;
  SELECT * INTO c FROM cadastro k WHERE NEW.cliente_id <> '' AND k.cliente_id = NEW.cliente_id LIMIT 1;
  IF FOUND THEN
    -- A clínica de teste nossa fica só na Central.
    IF upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
    v_clinica := c.cliente_id; v_nome := left(rx_central_nome(c), 120);
  END IF;
  IF t.rota = 'emergencia' THEN
    v_canal := 'email';
    v_chave := 'emergencia:' || t.aviso || CASE WHEN t.aviso = 'cada' THEN ':' || NEW.tipo || ':' || NEW.id ELSE '' END;
  ELSE
    -- sql/302 (DEC-525): o que tem evento próprio (o WhatsApp que caiu e o pedido de saída) não conta com a Maria para chamar o Jean.
    IF rx_aviso_pela_maria() AND t.evento = '' THEN
      v_canal := CASE WHEN t.aviso <> '' THEN 'maria' ELSE 'email' END;
    ELSIF COALESCE(current_setting('rx.aviso_do_02', true), '') = '1' THEN
      RETURN NULL;   -- desligada, ou com evento próprio: o 02 cuida do aparelho e do e-mail, como sempre
    ELSE
      v_canal := 'email';   -- o SQL que grava direto não passa pelo 02: sem isto, ele não tocava em lugar nenhum
    END IF;
    v_chave := rx_aviso_chave(NEW.tipo, NEW.cliente_id, NEW.texto, NEW.falha_id);
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('aviso_saida:' || v_chave));
  -- O que se resolveu antes de sair não conta: o que volta depois é outro caso.
  IF EXISTS (SELECT 1 FROM aviso_saida s WHERE s.chave = v_chave AND s.criado_em > now() - interval '24 hours'
                AND s.situacao <> 'fechado' AND NOT (s.canal = 'hoje' AND s.situacao <> 'mandado')) THEN RETURN NULL; END IF;
  -- A mesma queda da Maria já foi contada pelo contato que não chegou a ela.
  IF NEW.tipo = 'aviso_maria' AND EXISTS (SELECT 1 FROM aviso_saida s WHERE s.tipo = 'contato_sem_maria' AND s.criado_em > now() - interval '24 hours') THEN RETURN NULL; END IF;
  IF v_canal = 'maria' THEN
    v_evento := gen_random_uuid();
    -- O contrato: o envelope de sempre, com o aviso nos dados. O ref_externa é o código da clínica ou, sem ela, o aviso.
    INSERT INTO maria_saida (evento_id, tipo, ref_externa, ocorrencia, corpo) VALUES (v_evento, 'aviso.negocio', COALESCE(NULLIF(v_clinica, ''), t.aviso), NEW.id::text,
      jsonb_build_object('versao', 1, 'evento_id', v_evento, 'tipo', 'aviso.negocio',
        'ocorrido_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00',
        'ref_externa', COALESCE(NULLIF(v_clinica, ''), t.aviso),
        'dados', jsonb_build_object('aviso', t.aviso, 'clinica', v_clinica, 'clinica_nome', v_nome,
          -- a conversa da urgência vai junto, porque a Maria também separa os avisos pelo que decidir (só o número)
          'decidir', t.decidir || COALESCE(' Conversa ' || substring(v_chave FROM ':conversa ([A-Za-z0-9_-]+)$') || '.', ''))));
  END IF;
  INSERT INTO aviso_saida (aviso_id, tipo, clinica, chave, canal, situacao, evento_id)
  VALUES (NEW.id, NEW.tipo, v_clinica, v_chave, v_canal, CASE WHEN v_canal = 'email' THEN 'mandar' ELSE 'esperando' END, v_evento);
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  -- O aviso continua na Central, não lido; a saída nunca derruba quem grava.
  RAISE WARNING 'rx_aviso_sair(%): %', NEW.tipo, SQLSTATE;
  RETURN NULL;
END $$;

CREATE OR REPLACE FUNCTION rx_emergencia_lote() RETURNS TABLE (ids bigint[], lote text, assunto text, html text) LANGUAGE plpgsql AS $$
DECLARE s record; m maria_saida; v_linhas text; v_n int; v_um text;
BEGIN
  DELETE FROM aviso_saida a WHERE a.criado_em < now() - interval '90 days';
  -- a) o que espera a Maria: ela confirmou; ou recusou, ou passaram 10 minutos.
  FOR s IN SELECT * FROM aviso_saida a WHERE a.situacao = 'esperando' AND a.canal <> 'hoje' FOR UPDATE SKIP LOCKED LOOP
    SELECT * INTO m FROM maria_saida q WHERE q.evento_id = s.evento_id FOR UPDATE;
    IF m.estado = 'entregue' THEN
      UPDATE aviso_saida a SET situacao = 'avisado', fim_em = now() WHERE a.id = s.id;
    ELSIF COALESCE(m.estado, '') NOT IN ('erro', 'desistiu') AND s.criado_em > now() - interval '10 minutes' THEN
      CONTINUE;
    ELSIF NOT EXISTS (SELECT 1 FROM central_avisos v WHERE v.tipo = s.tipo AND v.lido_em IS NULL AND v.recebido_em >= s.criado_em - interval '1 minute'
                         AND (s.clinica = '' OR v.cliente_id = s.clinica)) THEN
      -- Lido pelo Jean, ou o par fechou (o WhatsApp voltou): não há mais o que avisar.
      UPDATE aviso_saida a SET situacao = 'fechado', fim_em = now() WHERE a.id = s.id;
    ELSIF s.canal = 'maria' AND m.estado = 'pendente' AND m.enviando_em > now() - interval '5 minutes' THEN
      CONTINUE;   -- está saindo agora: a resposta dela decide
    ELSE
      UPDATE aviso_saida a SET situacao = 'mandar' WHERE a.id = s.id;
    END IF;
    -- Resolvido por aqui, o evento parado na fila não chega horas depois.
    IF s.canal = 'maria' THEN
      UPDATE maria_saida q SET estado = 'venceu', corpo = NULL, fim_em = now() WHERE q.evento_id = s.evento_id AND q.estado = 'pendente';
    END IF;
  END LOOP;
  -- b) o contato novo que não chegou à Maria em 10 minutos (DEC-261: lead novo nunca fica sem resposta). Um por pessoa.
  IF rx_maria_recebe() THEN
    INSERT INTO aviso_saida (tipo, chave, canal, situacao)
    SELECT DISTINCT 'contato_sem_maria', 'contato:' || q.ref_externa, 'email', 'mandar' FROM maria_saida q
     WHERE q.tipo IN ('ficha.iniciada', 'ficha.concluida', 'formulario.enviado', 'mini_teste.concluido') AND q.estado IN ('pendente', 'erro', 'desistiu')
       AND q.criado_em BETWEEN now() - interval '2 days' AND now() - interval '10 minutes'
       AND NOT EXISTS (SELECT 1 FROM aviso_saida a WHERE a.chave = 'contato:' || q.ref_externa);
  END IF;
  -- c) um e-mail só com tudo o que está para sair.
  UPDATE aviso_saida a SET situacao = 'desistiu', fim_em = now() WHERE a.situacao = 'mandar' AND a.tentativas > 0 AND a.criado_em < now() - interval '24 hours';
  WITH pega AS (
    UPDATE aviso_saida a SET tentativas = a.tentativas + 1, proxima_em = now() + interval '10 minutes'
     WHERE a.id IN (SELECT x.id FROM aviso_saida x WHERE x.situacao = 'mandar' AND x.proxima_em <= now() ORDER BY x.id LIMIT 50 FOR UPDATE SKIP LOCKED)
    RETURNING a.*),
  linhas AS (
    SELECT p.id, COALESCE(t.titulo, 'Um contato novo não chegou à Maria') AS titulo,
           COALESCE(t.decidir || COALESCE(' Conversa ' || substring(p.chave FROM ':conversa ([A-Za-z0-9_-]+)$') || '.', ''), 'Fale você com a pessoa: o nome e o WhatsApp estão na Central, em Leads.') AS decidir,
           (SELECT rx_central_nome(k) FROM cadastro k WHERE p.clinica <> '' AND k.cliente_id = p.clinica LIMIT 1) AS nome, p.clinica
      FROM pega p LEFT JOIN rx_aviso_tipos() t ON t.tipo = rx_aviso_tipo_base(p.tipo)),
  juntas AS (
    SELECT min(l.id) AS ordem, count(*) AS vezes, l.titulo, l.decidir, l.nome, l.clinica FROM linhas l GROUP BY l.titulo, l.decidir, l.nome, l.clinica)
  SELECT (SELECT array_agg(l.id ORDER BY l.id) FROM linhas l), count(*)::int, min(j.titulo),
         string_agg('<p style="margin:0 0 16px"><strong>' || rx_html(j.titulo) || CASE WHEN j.vezes > 1 THEN ' (' || j.vezes || ')' ELSE '' END || '</strong>'
           || CASE WHEN j.nome IS NOT NULL THEN '<br>' || rx_html(j.nome) || ' (' || rx_html(j.clinica) || ')' ELSE '' END
           || '<br>' || rx_html(j.decidir) || '</p>', '' ORDER BY j.ordem)
    INTO ids, v_n, v_um, v_linhas FROM juntas j;
  IF ids IS NULL THEN RETURN; END IF;
  assunto := CASE WHEN v_n = 1 THEN v_um ELSE 'RXSync: ' || v_n || ' avisos' END;
  html := rx_email_moldura(v_linhas || '<p style="margin:0 0 16px">Este e-mail só leva o que não pôde ir pelo WhatsApp.</p>'
    || '<p style="margin:0"><a href="https://rxsync.com.br/central/#avisos" style="color:#0A5148">Abrir os avisos na Central</a></p>');
  lote := md5(array_to_string(ids, ',') || html);
  RETURN NEXT;
END $$;
