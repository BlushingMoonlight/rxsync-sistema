SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/293 · A chave do Asaas de cada clínica é conferida uma vez por semana (DEC-515).
-- O que é: o Asaas desativa a chave parada há 3 meses e a apaga aos 6. O 32 só usa a chave quando há link a criar ou a
--   desativar: a da clínica que cobra pouco parava sem ninguém saber.
--   1) integracoes_pagamento: quando a chave foi conferida, a última tentativa e desde quando o Asaas a recusa;
--   2) rx_pagamento_asaas_rotina: a rotina de 15 minutos que já existe pede também uma leitura leve, de UMA clínica por rodada, a que
--      está há 7 dias sem conferência (1 dia, com a chave recusada); sem resposta do Asaas, essa clínica só tenta de novo no dia seguinte;
--   3) rx_pagamento_asaas_chave: grava o resultado. Na recusa, na mesma transação e uma vez só (até a chave voltar a valer ou a clínica
--      conectar outra), guarda o aviso da Central e, só à clínica no ar e com o link de pagamento ligado, o e-mail na emails_saida (o 31 pega em até 15
--      minutos e manda pelo 33). A resposta de uma chave trocada no meio da rodada não conta.
-- Nada sai por causa deste arquivo; o primeiro e-mail só existe se o Asaas recusar uma chave.
-- Quem usa: o workflow 32 ("Ler rotina" e "Gravar rotina").
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
ALTER TABLE integracoes_pagamento ADD COLUMN IF NOT EXISTS conferida_em timestamptz;
ALTER TABLE integracoes_pagamento ADD COLUMN IF NOT EXISTS conferir_tentada_em timestamptz;
ALTER TABLE integracoes_pagamento ADD COLUMN IF NOT EXISTS recusada_em timestamptz;
COMMENT ON COLUMN integracoes_pagamento.conferida_em IS 'A última vez que o Asaas respondeu se a chave vale, na rotina do 32 (sql/293, DEC-515). Vazio: conta da conexão.';
COMMENT ON COLUMN integracoes_pagamento.conferir_tentada_em IS 'A última leitura semanal pedida; sem resposta do Asaas, a próxima é no dia seguinte (sql/293, DEC-515).';
COMMENT ON COLUMN integracoes_pagamento.recusada_em IS 'Desde quando o Asaas recusa a chave; preenchido, a clínica e a Central já foram avisadas. Vazio: a chave vale (sql/293, DEC-515).';
COMMENT ON COLUMN emails_saida.tipo IS 'atraso, suspensao, reativacao, cancelamento, cobranca, pagamento, contrato, assinatura ou chave_asaas (sql/293, gravado pelo banco).';

-- Copiada do sql/053. Mudança: a clínica da vez vai também com "conferir" (os trechos marcados).
CREATE OR REPLACE FUNCTION rx_pagamento_asaas_rotina() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE i record; v_saida jsonb := '[]'::jsonb; v_des jsonb; v_ger jsonb; r record; d jsonb; c record; v_conferir text;
BEGIN
  -- sql/293: a clínica da vez, a que está há mais tempo sem tentativa.
  UPDATE integracoes_pagamento x SET conferir_tentada_em = now() WHERE x.cliente_id = (
    SELECT y.cliente_id FROM integracoes_pagamento y
     WHERE y.ativo AND COALESCE(y.conferida_em, y.conectado_em) <= now() - CASE WHEN y.recusada_em IS NULL THEN interval '7 days' ELSE interval '1 day' END
       AND (y.conferir_tentada_em IS NULL OR y.conferir_tentada_em <= now() - interval '1 day')
     ORDER BY y.conferir_tentada_em NULLS FIRST, y.cliente_id LIMIT 1 FOR UPDATE SKIP LOCKED)
  RETURNING x.cliente_id INTO v_conferir;
  FOR i IN SELECT * FROM integracoes_pagamento WHERE ativo LOOP
    SELECT COALESCE(jsonb_agg(jsonb_build_object('pc_id', x.id, 'link_id', x.link_id)), '[]'::jsonb) INTO v_des FROM (
      SELECT p.id, p.link_id FROM pagamentos_consulta p LEFT JOIN agendamentos g ON g.cliente_id = p.cliente_id AND g.id = p.agendamento_id
      WHERE p.cliente_id = i.cliente_id AND p.situacao = 'aberto'
        AND (g.id IS NULL OR g.status <> 'confirmado' OR g.pago_em IS NOT NULL OR g.inicio <= now())
      ORDER BY p.id LIMIT 30) x;
    v_ger := '[]'::jsonb;
    FOR r IN SELECT g.id, g.inicio FROM agendamentos g
             WHERE g.cliente_id = i.cliente_id AND g.status = 'confirmado' AND g.pago_em IS NULL AND COALESCE(g.servico, '') <> 'BLOQUEIO'
               AND g.inicio > now() AND g.inicio < now() + interval '75 hours'
               AND NOT EXISTS (SELECT 1 FROM pagamentos_consulta p WHERE p.cliente_id = g.cliente_id AND p.agendamento_id = g.id AND p.situacao = 'aberto')
             ORDER BY g.inicio LIMIT 20 LOOP
      d := rx_pagamento_dados(i.cliente_id, r.id, true);
      -- sql/053 (F-07): só entra quem conseguir a reserva da consulta.
      IF d ->> 'modo' = 'asaas' AND d ->> 'link' IS NULL AND rx_pagamento_reservar(i.cliente_id, r.id) THEN
        v_ger := v_ger || jsonb_build_object('id', r.id, 'inicio', r.inicio, 'valor', (d ->> 'valor')::numeric);
      END IF;
    END LOOP;
    -- sql/293: entra também só para conferir a chave.
    IF jsonb_array_length(v_des) > 0 OR jsonb_array_length(v_ger) > 0 OR i.cliente_id = v_conferir THEN
      SELECT x.nome_exibicao, x.fuso_horario INTO c FROM cadastro x WHERE x.cliente_id = i.cliente_id ORDER BY x.row_number LIMIT 1;
      v_saida := v_saida || jsonb_build_object('cliente_id', i.cliente_id, 'desativar', v_des, 'gerar', v_ger,
        'conferir', COALESCE(i.cliente_id = v_conferir, false), 'conectado_em', i.conectado_em,
        'nome_exibicao', COALESCE(c.nome_exibicao, ''), 'fuso', COALESCE(NULLIF(btrim(c.fuso_horario), ''), 'America/Sao_Paulo'),
        'chave', pgp_sym_decrypt(i.chave_cripto, (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')));
    END IF;
  END LOOP;
  RETURN v_saida;
END $$;
COMMENT ON FUNCTION rx_pagamento_asaas_rotina() IS 'O 32, a cada 15 minutos ("Ler rotina"): por clínica com o Asaas ligado, os links a desativar e a criar (sql/038, sql/053) e, em uma clínica por rodada, a leitura semanal que confere a chave (conferir; sql/293, DEC-515).';

CREATE OR REPLACE FUNCTION rx_pagamento_asaas_chave(p_cliente text, p_resultado text, p_conectado timestamptz, p_agora timestamptz DEFAULT now()) RETURNS text LANGUAGE plpgsql AS $$
DECLARE i integracoes_pagamento; c cadastro; v_nome text; v_email boolean;
BEGIN
  IF COALESCE(p_resultado, '') NOT IN ('ok', 'recusada') THEN RETURN ''; END IF;   -- sem resposta: nada se sabe da chave
  SELECT x.* INTO i FROM integracoes_pagamento x WHERE x.cliente_id = p_cliente FOR UPDATE;
  -- Desconectou, ou trocou a chave, no meio da rodada: a resposta é da chave antiga e não vale para a nova.
  IF NOT FOUND OR i.conectado_em IS DISTINCT FROM p_conectado THEN RETURN ''; END IF;
  IF p_resultado = 'ok' THEN
    UPDATE integracoes_pagamento x SET conferida_em = p_agora, recusada_em = NULL, atualizado_em = p_agora,
           status = CASE WHEN i.recusada_em IS NULL THEN x.status ELSE 'ok' END,
           ultimo_erro = CASE WHEN i.recusada_em IS NULL THEN x.ultimo_erro END WHERE x.cliente_id = p_cliente;
    IF i.recusada_em IS NOT NULL THEN
      UPDATE central_avisos SET lido_em = p_agora WHERE lido_em IS NULL AND tipo = 'chave_asaas_recusada' AND cliente_id = p_cliente;
    END IF;
    RETURN 'ok';
  END IF;
  UPDATE integracoes_pagamento x SET conferida_em = p_agora, recusada_em = COALESCE(x.recusada_em, p_agora), atualizado_em = p_agora, status = 'erro',
         ultimo_erro = 'O Asaas recusou a chave desta conta. Reative a chave no Asaas ou desconecte e conecte com uma chave nova.' WHERE x.cliente_id = p_cliente;
  IF i.recusada_em IS NOT NULL THEN RETURN 'recusada'; END IF;   -- já avisadas
  SELECT x.* INTO c FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN 'recusada'; END IF;
  v_nome := rx_central_nome(c);
  -- O e-mail fica guardado na mesma transação; o 31 ("Pegar e-mails que não saíram") o manda pelo 33, com a prova do envio.
  -- Só à clínica no ar e com o link de pagamento ligado; nos outros casos, só a Central.
  v_email := upper(btrim(COALESCE(c.ativo, ''))) = 'SIM' AND upper(btrim(COALESCE(c.func_pagamento_link, ''))) = 'SIM';
  IF v_email THEN
  INSERT INTO emails_saida (chave, tipo, cliente_id, para, assunto, html, criado_em)
  VALUES ('chave-asaas-' || p_cliente || '-' || to_char(p_agora AT TIME ZONE 'America/Sao_Paulo', 'YYYYMMDDHH24MISS'), 'chave_asaas', p_cliente,
    btrim(COALESCE(c.email, '')), 'O Asaas recusou a chave da clínica: o link de pagamento parou',
    rx_email_moldura('<p style="font-size:18px;color:#15191C;margin:0 0 20px"><strong>' || rx_html(COALESCE(NULLIF(split_part(btrim(COALESCE(c.representante_nome, '')), ' ', 1), ''), 'Olá'))
      || ', o Asaas deixou de aceitar a chave que ' || rx_html(v_nome) || ' conectou à RXSync.</strong></p>'
      || '<p>Enquanto isso, os pacientes não recebem o link de pagamento das consultas pelo Asaas. O resto do atendimento segue normal.</p>'
      || '<p>Isso acontece quando a chave é desativada, apagada ou vence por falta de uso. Para voltar:</p>'
      || '<p>1. No site do Asaas, na área de integrações, veja a chave. Se ela só estiver desativada, reative: a RXSync volta a usá-la sozinha.</p>'
      || '<p>2. Se ela não existir mais, crie outra. No painel da RXSync, abra Agenda › Ajustes da agenda › Receber dos pacientes, desconecte o Asaas e conecte de novo com a chave nova.</p>'
      || '<p style="margin-top:28px"><a href="https://rxsync.com.br/painel/" style="color:#0A5148;font-weight:600">Abrir o painel</a></p>'
      || '<p style="margin-top:28px">Se precisar de ajuda, responda este e-mail. Nunca mande a chave por e-mail.</p>'
      || '<p style="color:#4A545A;font-size:13px;margin-top:32px;border-top:1px solid #E3E7E8;padding-top:16px">RXSync Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78</p>'), p_agora)
  ON CONFLICT (chave) DO NOTHING;
  END IF;
  PERFORM rx_central_aviso_gravar('alertas', 'chave_asaas_recusada', p_cliente,
    '🔑 O Asaas recusou a chave de uma clínica' || E'\n\n' || v_nome || ' (' || p_cliente || ')' || E'\n'
    || 'Os pacientes dela não recebem o link de pagamento pelo Asaas até a chave voltar a valer. ' || CASE WHEN v_email THEN 'A clínica recebe um e-mail com os passos' ELSE 'A clínica não recebe e-mail, porque está parada ou com o link de pagamento desligado' END
    || ', e este aviso não se repete.', '');
  RETURN 'avisada';
END $$;
COMMENT ON FUNCTION rx_pagamento_asaas_chave(text, text, timestamptz, timestamptz) IS 'O 32 ("Gravar rotina", sql/293, DEC-515): ok ou recusada (o Asaas respondeu 401). A primeira recusa guarda o aviso da Central e, à clínica no ar com o link ligado, o e-mail (emails_saida); a de uma chave já trocada (p_conectado diferente) não conta; as seguintes não repetem; a chave que volta a valer limpa a marca e o aviso aberto.';
SELECT rx_leitura_liberar();
