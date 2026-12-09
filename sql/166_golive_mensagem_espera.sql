SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/166 · A mensagem que chega antes do go-live espera a clínica ir ao ar (DEC-319).
-- O que é: o conserto da primeira mensagem perdida. A clínica nova conecta o WhatsApp e manda um "oi" de teste, como o
-- painel pede; o go-live (workflow 23, de 5 em 5 minutos) ainda não aconteceu, a caixa do WhatsApp ainda não está no
-- cadastro, e o workflow 10 parava no "Ler cadastro": a mensagem se perdia, e a clínica achava que a assistente não
-- funciona. Agora a última mensagem de cada conversa espera, até 1 hora, a clínica ir ao ar; quando ela vai, a assistente
-- responde a essa mensagem, uma vez, pelo caminho de sempre do 10 (as mesmas regras: só mensagem nova, a clínica que
-- respondeu cala a assistente, a conversa atribuída, a franquia).
--   rx_espera_guardar(caixa, conversa, mensagem, canal) (nova, volátil): o 10 chama quando a mensagem nova do WhatsApp
--   (o id "WAID:") chega numa caixa sem clínica no ar. Guarda em estado_workflows ('10_espera', "caixa|conversa") o id
--   da mensagem e a hora da chegada; a mensagem seguinte da mesma conversa toma o lugar da anterior (só a última de cada
--   contato). Não espera (devolve false): a caixa de chat de site, a caixa de uma clínica pausada, suspensa ou no ar (só
--   a clínica em implantação, ou a caixa que ainda não é de clínica nenhuma, espera) e mais de 20 conversas esperando na
--   mesma caixa. Nada do paciente (nome, telefone, texto) vai para o banco: só os números da caixa, da conversa e da
--   mensagem e a hora da chegada. (A execução do 10 que espera fica no n8n por até 1 hora, com o corpo do webhook, e sai
--   no fim, como toda execução do 10 que dá certo.)
--   rx_espera_conferir(caixa, conversa, mensagem) (nova, volátil): o 10 chama de 2 em 2 minutos enquanto espera.
--   Devolve {acao}: "responder" (a clínica da caixa foi ao ar; a marca sai, então é uma vez só; vai junto a instância da
--   Evolution e a hora da chegada, para o "Mensagem é nova?" medir a idade pela chegada), "esperar" ou "parar" (chegou
--   mensagem mais nova na conversa, a marca já saiu, ou passou 1 hora da chegada; nesse caso a marca sai).
--   As duas nunca dão erro (devolvem false e "parar").
-- Quem usa: o workflow 10 ("Guardar na espera" e "Conferir o go-live").
-- Pode rodar de novo: sim (CREATE OR REPLACE; nenhuma linha é criada aqui).
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_espera_guardar(p_caixa text, p_conversa text, p_mensagem text, p_canal text DEFAULT '') RETURNS boolean
LANGUAGE plpgsql AS $$
DECLARE v_caixa text := left(btrim(COALESCE(p_caixa, '')), 40); v_conv text := left(btrim(COALESCE(p_conversa, '')), 30);
        v_msg text := left(btrim(COALESCE(p_mensagem, '')), 200); c cadastro;
BEGIN
  IF v_caixa = '' OR v_conv = '' OR v_msg !~ '^WAID:.+' OR COALESCE(p_canal, '') = 'Channel::WebWidget' THEN RETURN false; END IF;
  DELETE FROM estado_workflows WHERE workflow = '10_espera' AND atualizado_em < now() - interval '2 hours';
  -- A caixa já é de uma clínica? Só a em implantação espera; a no ar não precisa, e a pausada ou suspensa fica calada.
  SELECT * INTO c FROM cadastro
   WHERE inbox_id = v_caixa OR inbox_id_whatsapp = v_caixa OR inbox_id_teste = v_caixa
   ORDER BY COALESCE(ativo = 'SIM', false) DESC, row_number LIMIT 1;
  IF c.cliente_id IS NOT NULL AND (c.ativo IS NOT DISTINCT FROM 'SIM' OR btrim(COALESCE(c.status, '')) <> 'Em implantação') THEN
    RETURN false;
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_espera_guardar|' || v_caixa));
  IF NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '10_espera' AND chave = v_caixa || '|' || v_conv)
     AND (SELECT count(*) FROM estado_workflows WHERE workflow = '10_espera' AND chave LIKE v_caixa || '|%') >= 20 THEN
    RETURN false;
  END IF;
  INSERT INTO estado_workflows (workflow, chave, valor, atualizado_em)
  VALUES ('10_espera', v_caixa || '|' || v_conv, jsonb_build_object('mensagem', v_msg, 'chegou', now()), now())
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
  RETURN true;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_espera_guardar: %', SQLERRM;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_espera_guardar(text, text, text, text) IS 'A mensagem do WhatsApp que chega antes do go-live espera a clínica ir ao ar (sql/166, DEC-319): guarda em estado_workflows (10_espera, caixa|conversa) só o id da última mensagem da conversa e a hora da chegada. Não espera: chat de site, caixa de clínica pausada, suspensa ou no ar, mais de 20 conversas na caixa. Nunca dá erro. Quem usa: workflow 10 (Guardar na espera).';

CREATE OR REPLACE FUNCTION rx_espera_conferir(p_caixa text, p_conversa text, p_mensagem text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v_caixa text := left(btrim(COALESCE(p_caixa, '')), 40); v_conv text := left(btrim(COALESCE(p_conversa, '')), 30);
        v_msg text := left(btrim(COALESCE(p_mensagem, '')), 200); v jsonb; v_chegou timestamptz; v_inst text;
BEGIN
  SELECT valor INTO v FROM estado_workflows WHERE workflow = '10_espera' AND chave = v_caixa || '|' || v_conv FOR UPDATE;
  IF v IS NULL OR v->>'mensagem' IS DISTINCT FROM v_msg THEN
    RETURN jsonb_build_object('acao', 'parar', 'motivo', 'outra_mensagem');   -- a mais nova da conversa responde, ou já respondeu
  END IF;
  v_chegou := (v->>'chegou')::timestamptz;
  SELECT btrim(COALESCE(c.instancia_evolution, '')) INTO v_inst
    FROM cadastro c WHERE c.inbox_id = v_caixa AND c.ativo = 'SIM' ORDER BY c.row_number LIMIT 1;
  IF v_inst IS NOT NULL AND v_chegou > now() - interval '1 hour' THEN
    DELETE FROM estado_workflows WHERE workflow = '10_espera' AND chave = v_caixa || '|' || v_conv;
    RETURN jsonb_build_object('acao', 'responder', 'instancia', v_inst, 'chegou', floor(extract(epoch FROM v_chegou))::bigint);
  END IF;
  IF v_chegou <= now() - interval '1 hour' THEN
    DELETE FROM estado_workflows WHERE workflow = '10_espera' AND chave = v_caixa || '|' || v_conv;
    RETURN jsonb_build_object('acao', 'parar', 'motivo', 'passou_1_hora');
  END IF;
  RETURN jsonb_build_object('acao', 'esperar');
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_espera_conferir: %', SQLERRM;
  RETURN jsonb_build_object('acao', 'parar', 'motivo', 'erro');
END $$;
COMMENT ON FUNCTION rx_espera_conferir(text, text, text) IS 'A mensagem que espera o go-live (sql/166, DEC-319): responder (a clínica da caixa foi ao ar até 1 hora depois da chegada; a marca sai, uma vez só; com a instância e a hora da chegada), esperar ou parar (mensagem mais nova na conversa, marca já usada, passou 1 hora). Nunca dá erro. Quem usa: workflow 10 (Conferir o go-live).';
