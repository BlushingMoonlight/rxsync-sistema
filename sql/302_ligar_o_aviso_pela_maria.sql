SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/302 · Liga o aviso ao Jean pela Maria: a chave aviso_negocio passa a SIM (DEC-525).
-- O que é:
--   1) o sql/298 (DEC-520) criou a chave desligada, até a Maria aceitar o evento aviso.negocio. Ela aceita (contrato 1.7.0, a DEC-626 dela). Daqui
--      em diante, o aviso "agora" vai a ela, que chama no WhatsApp, e não toca mais o aparelho nem manda o e-mail do 02;
--   2) dois tipos ficam fora: whatsapp_caiu e pedido_cancelamento, que têm evento próprio. Neles a Maria fala com a clínica e nem sempre chama o Jean,
--      e o "recebido" dela não prova que ele soube. Continuam no aparelho e, em Alertas e Falhas, no e-mail do 02, como com a chave desligada. O evento
--      próprio (whatsapp.caiu, cliente.cancelamento) segue à Maria sem mudança. A clínica de teste nossa não chama por eles.
--      Para isso, rx_aviso_sair e rx_aviso_do_02 são as do sql/298, só com os trechos marcados "sql/302".
-- O que não faz: nenhum aviso sai por causa deste arquivo. O gatilho central_avisos_sair só olha o aviso que nasce depois; o que já está aberto na
--   Central continua lá, sem ir à Maria. O e-mail de emergência que já estava na fila sai como antes.
-- Sem a maria_url ou a maria_eventos_chave na config_segredos, a chave vale como desligada (rx_aviso_pela_maria): só um aviso (WARNING) aqui.
-- Quem usa: os workflows 02 e 44 e os SQL que gravam aviso direto (pelo gatilho).
-- Para voltar atrás: um SQL novo com o valor NAO. Pode rodar de novo: sim. Apaga dado: não. Nenhuma tabela, coluna nem função nova.
-- =====================================================================================================================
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
  -- O que se resolveu antes de sair não conta: a segunda queda do WhatsApp no dia é outra queda. No evento próprio, quem não repete
  -- é a Maria: aqui só se confere se ele chegou.
  IF EXISTS (SELECT 1 FROM aviso_saida s WHERE s.chave = v_chave AND s.criado_em > now() - interval '24 hours'
                AND s.situacao <> 'fechado' AND NOT (v_canal = 'evento' AND s.situacao = 'avisado')
                AND NOT (s.canal = 'hoje' AND s.situacao <> 'mandado')) THEN RETURN NULL; END IF;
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
COMMENT ON FUNCTION rx_aviso_sair() IS 'Depois de gravar cada aviso da Central (sql/298, DEC-520): o "agora" vai à Maria (com a chave aviso_negocio), menos o que tem evento próprio, que fica com o 02 (sql/302, DEC-525); a "emergencia" vai à fila do e-mail do 01, uma vez em 24 horas.';

CREATE OR REPLACE FUNCTION rx_aviso_do_02(p_categoria text, p_tipo text, p_cliente text, p_texto text, p_falha text)
RETURNS TABLE (id bigint, rota text, aparelho boolean, email boolean) LANGUAGE plpgsql AS $$
DECLARE v_hoje boolean; v_falha bigint; v_chave text;
BEGIN
  IF p_categoria = 'painel_chamado' THEN RETURN QUERY SELECT NULL::bigint, 'guardar'::text, true, false; RETURN; END IF;
  PERFORM set_config('rx.aviso_do_02', '1', true);
  id := rx_central_aviso_gravar(p_categoria, p_tipo, p_cliente, p_texto, p_falha);
  PERFORM set_config('rx.aviso_do_02', '', true);
  rota := rx_aviso_rota(p_tipo);
  -- sql/302 (DEC-525): com a chave ligada, o que tem evento próprio continua por aqui; a clínica de teste nossa, não.
  v_hoje := rota = 'agora' AND (NOT rx_aviso_pela_maria()
    OR EXISTS (SELECT 1 FROM rx_aviso_tipos() t WHERE t.tipo = rx_aviso_tipo_base(p_tipo) AND t.evento <> '')
       AND NOT EXISTS (SELECT 1 FROM cadastro k WHERE COALESCE(p_cliente, '') <> '' AND k.cliente_id = p_cliente AND upper(btrim(COALESCE(k.interna, ''))) = 'SIM'));
  -- O mesmo aviso chama uma vez só em 24 horas, também a falha que fecha e reabre (a rx_aviso_chave). O WhatsApp que caiu e a saída confirmada
  -- ficam fora: cada queda é outra, e eles seguem como sempre. Conta o que saiu (o e-mail confirmado ou, sem e-mail, o sinal no aparelho) ou o que está saindo agora: se o
  -- primeiro envio não saiu, a próxima chama de novo. O aviso continua não lido na Central.
  IF v_hoje AND (SELECT t.evento = '' FROM rx_aviso_tipos() t WHERE t.tipo = rx_aviso_tipo_base(p_tipo)) THEN
    SELECT a.falha_id INTO v_falha FROM central_avisos a WHERE a.id = rx_aviso_do_02.id;
    v_chave := rx_aviso_chave(p_tipo, COALESCE(p_cliente, ''), p_texto, v_falha);
    PERFORM pg_advisory_xact_lock(hashtext('aviso_saida:' || v_chave));
    IF EXISTS (SELECT 1 FROM aviso_saida s WHERE s.chave = v_chave AND s.criado_em > now() - interval '24 hours'
                  AND (s.situacao IN ('mandado', 'avisado') OR s.canal = 'hoje' AND s.situacao = 'esperando' AND s.criado_em > now() - interval '2 minutes')) THEN
      v_hoje := false;
    ELSE
      INSERT INTO aviso_saida (aviso_id, tipo, clinica, chave, canal, situacao) VALUES (rx_aviso_do_02.id, p_tipo, COALESCE(p_cliente, ''), v_chave, 'hoje', 'esperando');
    END IF;
  END IF;
  aparelho := v_hoje OR p_tipo IN ('aviso_teste', 'pedido_chat_equipe');
  email := v_hoje AND p_categoria IN ('alertas', 'falhas');
  RETURN NEXT;
END $$;
COMMENT ON FUNCTION rx_aviso_do_02(text, text, text, text, text) IS 'O workflow 02: grava o aviso (rx_central_aviso_gravar) e diz se toca o aparelho e se manda o e-mail, pela rx_aviso_rota (sql/298, DEC-520). O WhatsApp que caiu e o pedido de saída, também com a chave aviso_negocio ligada (sql/302, DEC-525).';
COMMENT ON COLUMN aviso_saida.canal IS 'maria (o evento aviso.negocio), email ou hoje (o que o 02 avisa no aparelho e no e-mail). O evento (o próprio, que ela já recebe) saiu de uso no sql/302 (DEC-525).';

UPDATE central_config SET valor = 'SIM' WHERE chave = 'aviso_negocio' AND valor IS DISTINCT FROM 'SIM';

DO $$
BEGIN
  IF NOT rx_aviso_pela_maria() THEN
    RAISE WARNING 'sql/302: a chave está ligada, mas falta o endereço ou a chave da Maria na config_segredos; o aviso segue no aparelho e no e-mail (DEC-525).';
  END IF;
END $$;
