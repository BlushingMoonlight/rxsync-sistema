SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/261 · Os e-mails de dinheiro e de contrato só contam como enviados com a prova do Resend (DEC-462).
-- O que é:
--   1) a tabela emails_saida: um e-mail por chave (o tipo, a clínica e o dia, ou a cobrança). O conteúdo fica nela só até o
--      e-mail sair ou deixar de poder sair; depois, sobra a prova (o quê, quando e o id do Resend), sem dado pessoal;
--   2) rx_email_reservar: guarda o e-mail e o entrega ao 33 para mandar. A mesma chave nunca manda dois: o que já saiu
--      responde "saiu", e o que está saindo agora não sai em paralelo;
--   3) rx_email_gravar: só com o id do Resend o e-mail conta como enviado. No aviso de atraso (Cláusula 11.7), é aqui, e só
--      aqui, que nasce a data do aviso (inadimplencia_aviso), da qual o 31 conta os 5 dias da suspensão; o cobranca.atrasada
--      da Maria vai na mesma transação, como antes;
--   4) rx_emails_retomar: a cada 15 minutos, o que tentar de novo e o que contar à equipe. As tentativas param 23 horas
--      depois da primeira (a chave de idempotência do Resend vale 24 horas) ou quando o e-mail deixou de fazer sentido (a
--      clínica pagou, a situação mudou);
--   5) rx_emails_avisados: o aviso à equipe só conta como dado depois de sair (como no sql/257).
-- A tabela nasce vazia: nenhum e-mail sai por causa deste arquivo.
-- Quem usa: o workflow 33 (reservar e gravar), chamado pelo 24, 25, 30 e 31, e o 31 (retomar e avisados).
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE).
-- =====================================================================================================================

-- ============================================================ 1) a tabela
-- rx_leitura: chave não é segredo (é o nome único do e-mail)
CREATE TABLE IF NOT EXISTS emails_saida (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  chave text NOT NULL UNIQUE,
  tipo text NOT NULL,
  cliente_id text NOT NULL,
  para text NOT NULL DEFAULT '',
  assunto text NOT NULL DEFAULT '',
  html text NOT NULL DEFAULT '',
  contexto jsonb NOT NULL DEFAULT '{}'::jsonb,
  criado_em timestamptz NOT NULL DEFAULT now(),
  primeira_em timestamptz,
  reservado_em timestamptz,
  tentativas integer NOT NULL DEFAULT 0,
  ultimo_erro text NOT NULL DEFAULT '',
  enviado_em timestamptz,
  resend_id text NOT NULL DEFAULT '',
  encerrado_em timestamptz,
  encerrado_motivo text NOT NULL DEFAULT '',
  aviso_pendente text NOT NULL DEFAULT '',
  aviso_reservado_em timestamptz
);
CREATE INDEX IF NOT EXISTS emails_saida_abertos_idx ON emails_saida (criado_em) WHERE enviado_em IS NULL AND encerrado_em IS NULL;
CREATE INDEX IF NOT EXISTS emails_saida_avisos_idx ON emails_saida (id) WHERE aviso_pendente <> '';
COMMENT ON TABLE emails_saida IS 'Os e-mails de dinheiro e de contrato à clínica (sql/261, DEC-462): um por chave. O endereço e o texto ficam só até ele sair ou ser encerrado; depois, sobra a prova do envio.';
COMMENT ON COLUMN emails_saida.id IS 'O número do e-mail.';
COMMENT ON COLUMN emails_saida.chave IS 'O que torna o e-mail único (o tipo, a clínica e o dia, ou a cobrança). É também a chave de idempotência do Resend.';
COMMENT ON COLUMN emails_saida.tipo IS 'atraso, suspensao, reativacao, cancelamento, cobranca, pagamento, contrato ou assinatura.';
COMMENT ON COLUMN emails_saida.cliente_id IS 'A clínica (CLI-…).';
COMMENT ON COLUMN emails_saida.para IS 'O endereço; vazio depois que o e-mail sai ou é encerrado.';
COMMENT ON COLUMN emails_saida.assunto IS 'O assunto.';
COMMENT ON COLUMN emails_saida.html IS 'O corpo; vazio depois que o e-mail sai ou é encerrado.';
COMMENT ON COLUMN emails_saida.contexto IS 'status (a situação em que o e-mail faz sentido) e, no atraso, vencimento, link_maria e pago_antes (o último pagamento que o cadastro já tinha quando o aviso foi pedido).';
COMMENT ON COLUMN emails_saida.criado_em IS 'Quando o e-mail foi pedido.';
COMMENT ON COLUMN emails_saida.primeira_em IS 'A primeira tentativa; 23 horas depois, ninguém tenta mais (a chave do Resend vale 24 horas).';
COMMENT ON COLUMN emails_saida.reservado_em IS 'Quem pegou o envio por último; outro só pega 10 minutos depois.';
COMMENT ON COLUMN emails_saida.tentativas IS 'Quantas vezes o envio foi tentado.';
COMMENT ON COLUMN emails_saida.ultimo_erro IS 'O motivo da última falha (até 300 letras).';
COMMENT ON COLUMN emails_saida.enviado_em IS 'Quando o Resend aceitou o envio.';
COMMENT ON COLUMN emails_saida.resend_id IS 'O id do envio no Resend (a prova).';
COMMENT ON COLUMN emails_saida.encerrado_em IS 'Quando o e-mail deixou de poder sair.';
COMMENT ON COLUMN emails_saida.encerrado_motivo IS 'nao_confirmado (23 horas sem o id do Resend) ou nao_vale (a clínica pagou ou a situação mudou).';
COMMENT ON COLUMN emails_saida.aviso_pendente IS 'O que falta contar à equipe: falhou (a segunda tentativa também falhou), saiu (saiu numa nova tentativa) ou nao_confirmado. Vazio: nada.';
COMMENT ON COLUMN emails_saida.aviso_reservado_em IS 'A rodada do 31 que pegou o aviso por último; outra só pega 30 minutos depois.';

-- ============================================================ 2) o e-mail ainda faz sentido?
CREATE OR REPLACE FUNCTION rx_email_vale(m emails_saida, p_saiu boolean DEFAULT false) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT m.tipo IN ('pagamento', 'assinatura') OR COALESCE((
    SELECT (COALESCE(m.contexto->>'status', '') = '' OR btrim(COALESCE(c.status, '')) = m.contexto->>'status')
       AND (m.tipo NOT IN ('atraso', 'cobranca') OR btrim(COALESCE(c.asaas_ultimo_pagamento, '')) !~ '^\d{4}-\d{2}-\d{2}'
            OR left(btrim(c.asaas_ultimo_pagamento), 10) < to_char(m.criado_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD')
            -- O aviso que já saiu (p_saiu), com duas cobranças vencidas e uma paga no mesmo dia, antes dele: o pagamento que já estava
            -- no cadastro quando o e-mail foi pedido é o da outra cobrança, e o aviso vale.
            OR (p_saiu AND m.tipo = 'atraso' AND btrim(c.asaas_ultimo_pagamento) = m.contexto->>'pago_antes')
            OR (m.tipo = 'cobranca' AND left(btrim(c.asaas_ultimo_pagamento), 10) = to_char(m.criado_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD')))
       AND (m.tipo <> 'atraso' OR (upper(btrim(COALESCE(c.ativo, ''))) = 'SIM' AND btrim(COALESCE(c.suspenso_em, '')) = ''
            AND btrim(COALESCE(c.inadimplencia_aviso, '')) = '' AND upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) <> 'SIM'))
      FROM cadastro c WHERE c.cliente_id = m.cliente_id ORDER BY c.row_number LIMIT 1), false);
$$;
COMMENT ON FUNCTION rx_email_vale(emails_saida, boolean) IS 'O e-mail que não saiu ainda faz sentido (sql/261, DEC-462)? Não, se a situação da clínica mudou ou se ela pagou depois (o atraso, no mesmo dia; a cobrança, num dia seguinte). A confirmação de pagamento e a resposta a um pedido do painel valem sempre. Com p_saiu (o aviso de atraso que já saiu), o pagamento que já existia quando ele foi pedido não o anula: é o de outra cobrança.';

-- ============================================================ 3) guardar e reservar
CREATE OR REPLACE FUNCTION rx_email_reservar(p jsonb, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (enviar boolean, id bigint, chave text, para text, assunto text, html text, saiu boolean, guardado boolean, motivo text) LANGUAGE plpgsql AS $$
#variable_conflict use_column
DECLARE m emails_saida; v_chave text := left(btrim(COALESCE(p->>'chave', '')), 200); v_ok constant text := '^[^\s@]+@[^\s@]+\.[^\s@]+$';
BEGIN
  enviar := false; saiu := false; guardado := false; motivo := ''; chave := v_chave; para := ''; assunto := ''; html := '';
  IF v_chave !~ '^[A-Za-z0-9._-]{8,200}$' THEN RAISE EXCEPTION 'rx_email_reservar: chave inválida'; END IF;
  -- Com o texto, é um pedido novo; só com a chave, é uma nova tentativa do que já está guardado.
  IF COALESCE(p->>'html', '') <> '' THEN
    IF COALESCE(p->>'tipo', '') NOT IN ('atraso', 'suspensao', 'reativacao', 'cancelamento', 'cobranca', 'pagamento', 'contrato', 'assinatura')
       OR btrim(COALESCE(p->>'cliente_id', '')) = '' OR btrim(COALESCE(p->>'assunto', '')) = '' THEN RAISE EXCEPTION 'rx_email_reservar: pedido incompleto'; END IF;
    INSERT INTO emails_saida (chave, tipo, cliente_id, para, assunto, html, contexto, criado_em)
    VALUES (v_chave, p->>'tipo', btrim(p->>'cliente_id'), btrim(COALESCE(p->>'para', '')), left(p->>'assunto', 300), p->>'html',
            CASE WHEN jsonb_typeof(p->'contexto') = 'object' THEN p->'contexto' ELSE '{}'::jsonb END
              || CASE WHEN p->>'tipo' = 'atraso' THEN jsonb_build_object('pago_antes', COALESCE((SELECT btrim(c.asaas_ultimo_pagamento) FROM cadastro c
                   WHERE c.cliente_id = btrim(p->>'cliente_id') ORDER BY c.row_number LIMIT 1), '')) ELSE '{}'::jsonb END, p_agora)
    ON CONFLICT (chave) DO NOTHING;
  END IF;
  SELECT x.* INTO m FROM emails_saida x WHERE x.chave = v_chave FOR UPDATE;
  IF NOT FOUND THEN motivo := 'e-mail não encontrado'; RETURN NEXT; RETURN; END IF;
  id := m.id; guardado := true;
  IF m.enviado_em IS NOT NULL THEN saiu := true; motivo := 'já tinha saído'; RETURN NEXT; RETURN; END IF;
  IF m.encerrado_em IS NOT NULL THEN guardado := false; motivo := 'encerrado'; RETURN NEXT; RETURN; END IF;
  IF m.reservado_em > p_agora - interval '10 minutes' THEN motivo := 'saindo agora em outra execução'; RETURN NEXT; RETURN; END IF;
  -- Passadas 23 horas, ou sem fazer mais sentido: quem encerra é a rx_emails_retomar.
  IF COALESCE(m.primeira_em, m.criado_em) <= p_agora - interval '23 hours' OR (m.tentativas > 0 AND NOT rx_email_vale(m)) THEN
    guardado := false; motivo := 'fora do prazo'; RETURN NEXT; RETURN;
  END IF;
  -- O endereço errado nunca foi ao Resend: corrigido no cadastro, vale o novo.
  IF m.para !~ v_ok THEN SELECT btrim(COALESCE(c.email, '')) INTO m.para FROM cadastro c WHERE c.cliente_id = m.cliente_id ORDER BY c.row_number LIMIT 1; END IF;
  IF COALESCE(m.para, '') !~ v_ok THEN
    motivo := 'sem e-mail válido no cadastro';
    UPDATE emails_saida x SET reservado_em = p_agora, tentativas = x.tentativas + 1, ultimo_erro = 'sem e-mail válido no cadastro',
           aviso_pendente = CASE WHEN x.tentativas = 1 THEN 'falhou' ELSE x.aviso_pendente END WHERE x.id = m.id;
    RETURN NEXT; RETURN;
  END IF;
  UPDATE emails_saida x SET para = m.para, primeira_em = COALESCE(x.primeira_em, p_agora), reservado_em = p_agora, tentativas = x.tentativas + 1 WHERE x.id = m.id;
  enviar := true; para := m.para; assunto := m.assunto; html := m.html;
  RETURN NEXT;
END $$;
COMMENT ON FUNCTION rx_email_reservar(jsonb, timestamptz) IS 'O 33 ("Reservar e-mail", sql/261, DEC-462): guarda o e-mail pela chave e o entrega para mandar. A mesma chave não manda dois; só com a chave, tenta de novo o que está guardado, com o mesmo texto.';

-- ============================================================ 4) o resultado do envio (e a data do aviso de atraso)
CREATE OR REPLACE FUNCTION rx_email_gravar(p_id bigint, p_resend_id text, p_erro text, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (saiu boolean, guardado boolean, motivo text) LANGUAGE plpgsql AS $$
#variable_conflict use_column
DECLARE m emails_saida; v_id text := left(btrim(COALESCE(p_resend_id, '')), 120); v_hoje date := (p_agora AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
  SELECT x.* INTO m FROM emails_saida x WHERE x.id = p_id FOR UPDATE;
  saiu := false; guardado := false; motivo := '';
  IF NOT FOUND THEN motivo := 'e-mail não encontrado'; RETURN NEXT; RETURN; END IF;
  guardado := true;
  IF m.enviado_em IS NOT NULL THEN saiu := true; RETURN NEXT; RETURN; END IF;
  IF v_id = '' THEN
    motivo := left(COALESCE(NULLIF(btrim(p_erro), ''), 'o Resend não devolveu o id do envio'), 300);
    UPDATE emails_saida x SET ultimo_erro = motivo, aviso_pendente = CASE WHEN x.tentativas = 2 THEN 'falhou' ELSE x.aviso_pendente END WHERE x.id = m.id;
    RETURN NEXT; RETURN;
  END IF;
  -- O aviso de atraso saiu: a contagem dos 5 dias (Cláusula 11.7) começa agora, e a Maria fica sabendo na mesma transação
  -- (só com o tipo ligado na maria_eventos e com o link oficial da mensalidade; DEC-279, DEC-455). Antes de gravar o envio.
  IF m.tipo = 'atraso' AND rx_email_vale(m, true) THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', m.cliente_id, 'inadimplencia_aviso', to_char(v_hoje, 'YYYY-MM-DD')));
    IF COALESCE(m.contexto->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN
      PERFORM rx_maria_cobranca_atrasada(m.cliente_id, v_hoje - (m.contexto->>'vencimento')::date, COALESCE(m.contexto->>'link_maria', ''));
    END IF;
  END IF;
  UPDATE emails_saida x SET enviado_em = p_agora, resend_id = v_id, ultimo_erro = '', para = '', html = '', encerrado_em = NULL, encerrado_motivo = '',
         aviso_pendente = CASE WHEN x.tentativas > 1 THEN 'saiu' ELSE '' END, aviso_reservado_em = NULL WHERE x.id = m.id;
  saiu := true; RETURN NEXT;
END $$;
COMMENT ON FUNCTION rx_email_gravar(bigint, text, text, timestamptz) IS 'O 33 ("Gravar envio", sql/261, DEC-462): só com o id do Resend o e-mail conta como enviado; sem ele, guarda o motivo e o 31 tenta de novo. No aviso de atraso, é o único lugar que grava a data do aviso (inadimplencia_aviso), da qual conta a suspensão.';

-- ============================================================ 5) tentar de novo e contar à equipe
CREATE OR REPLACE FUNCTION rx_emails_retomar(p_limite integer DEFAULT 20, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (id bigint, chave text, aviso text, aviso_equipe text) LANGUAGE plpgsql AS $$
#variable_conflict use_column
DECLARE m emails_saida; v_max int := GREATEST(COALESCE(p_limite, 20), 0);
BEGIN
  IF NOT pg_try_advisory_xact_lock(hashtext('rx_emails_retomar')) THEN RETURN; END IF;
  -- O que não pode mais sair se encerra, e o endereço e o texto somem.
  FOR m IN SELECT x.* FROM emails_saida x WHERE x.enviado_em IS NULL AND x.encerrado_em IS NULL
             AND (x.reservado_em IS NULL OR x.reservado_em <= p_agora - interval '10 minutes') ORDER BY x.id FOR UPDATE LOOP
    IF NOT rx_email_vale(m) THEN
      UPDATE emails_saida x SET encerrado_em = p_agora, encerrado_motivo = 'nao_vale', para = '', html = '', aviso_pendente = '' WHERE x.id = m.id;
    ELSIF COALESCE(m.primeira_em, m.criado_em) <= p_agora - interval '23 hours' THEN
      UPDATE emails_saida x SET encerrado_em = p_agora, encerrado_motivo = 'nao_confirmado', para = '', html = '',
             aviso_pendente = 'nao_confirmado', aviso_reservado_em = NULL WHERE x.id = m.id;
    END IF;
  END LOOP;
  -- As novas tentativas: o 33 manda o mesmo texto, com a mesma chave.
  FOR m IN SELECT x.* FROM emails_saida x WHERE x.enviado_em IS NULL AND x.encerrado_em IS NULL
             AND (x.reservado_em IS NULL OR x.reservado_em <= p_agora - interval '10 minutes') ORDER BY x.tentativas, x.id LIMIT v_max LOOP
    id := m.id; chave := m.chave; aviso := ''; aviso_equipe := ''; RETURN NEXT;
  END LOOP;
  -- Os avisos à equipe, seguros por 30 minutos: só contam como dados na rx_emails_avisados.
  FOR m IN UPDATE emails_saida x SET aviso_reservado_em = p_agora WHERE x.id IN (SELECT y.id FROM emails_saida y WHERE y.aviso_pendente <> ''
             AND (y.aviso_reservado_em IS NULL OR y.aviso_reservado_em <= p_agora - interval '30 minutes') ORDER BY y.id LIMIT v_max) RETURNING x.* LOOP
    id := m.id; chave := m.chave; aviso := m.aviso_pendente;
    aviso_equipe := 'O e-mail "' || m.assunto || '" de '
      || COALESCE((SELECT rx_central_nome(c) FROM cadastro c WHERE c.cliente_id = m.cliente_id ORDER BY c.row_number LIMIT 1), '?') || ' (' || m.cliente_id || ') ' || CASE m.aviso_pendente
        WHEN 'saiu' THEN 'saiu agora, numa nova tentativa.' || CASE WHEN m.tipo = 'atraso' THEN ' Os 5 dias até a suspensão contam de hoje.' ELSE '' END
        WHEN 'falhou' THEN 'continua sem sair (' || m.ultimo_erro || '). Tento de novo sozinha a cada 15 minutos, até completar 23 horas.'
          || CASE WHEN m.tipo = 'atraso' THEN ' Enquanto ele não sair, a clínica não é suspensa.' ELSE '' END
        ELSE 'ficou 23 horas sem a confirmação do Resend' || CASE WHEN m.ultimo_erro <> '' THEN ' (' || m.ultimo_erro || ')' ELSE '' END || ' e não será tentado de novo. '
          || CASE WHEN m.tipo = 'atraso' THEN 'A clínica não é suspensa sem o aviso: o 31 manda um aviso novo na próxima rodada do dia. Confira o e-mail do cadastro.'
                  ELSE 'Confira no Resend se ele saiu; se não, mande à mão.' END END;
    RETURN NEXT;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_emails_retomar(integer, timestamptz) IS 'O 31, a cada 15 minutos ("Pegar e-mails que não saíram", sql/261, DEC-462): encerra o que não pode mais sair, devolve as chaves a tentar de novo e os avisos à equipe (aviso preenchido).';

CREATE OR REPLACE FUNCTION rx_emails_avisados(p jsonb) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE n integer;
BEGIN
  UPDATE emails_saida x SET aviso_pendente = '', aviso_reservado_em = NULL
    FROM jsonb_to_recordset(COALESCE(p, '[]')) AS a(id bigint, aviso text)
   WHERE x.id = a.id AND a.aviso <> '' AND x.aviso_pendente = a.aviso;   -- o aviso que mudou no meio (falhou → saiu) continua pendente
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_emails_avisados(jsonb) IS 'O 31 ("Confirmar avisos dos e-mails", sql/261, DEC-462): os avisos à equipe que saíram ([{id, aviso}]) contam como dados.';

SELECT rx_leitura_liberar();
