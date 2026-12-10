SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/177 · Conectou, responde: o WhatsApp conectado é a assistente funcionando (DEC-331).
-- O que é: o pedido do Jean de 10/12/2026. A clínica no ar (Ativo ou Em teste, com o go-live feito) que desconecta o
-- WhatsApp para de ser atendida; quando reconecta, a assistente volta sozinha, sem "Retomar a assistente" nem outro
-- botão. A parada de propósito continua: a da Central ("Pausar a pedido da clínica"), a do Jean, a do painel, a
-- suspensão, a cobrança, o congelamento, o cancelamento e o fim do teste nunca são desfeitas pela reconexão.
--   cadastro.pausa_conexao_em (nova): quando a assistente parou porque o WhatsApp desconectou; vazio = não foi a
--     desconexão. É a ÚNICA marca que a reconexão desfaz.
--   cadastro.pausa_central_em (nova): a assistente pausada de propósito pela RXSync (a Central ou o Jean); só a Central
--     retoma (Clientes › a clínica › Ações › "Retomar o atendimento"). No Merge, toda clínica no ar com a assistente
--     parada ganha esta marca (o item 4): nenhuma passa a responder sozinha, o Jean liga uma por uma.
--   rx_assistente_conexao(cliente, conectado) (nova, volátil): a regra única. Desconectado: a clínica no ar com a
--     assistente atendendo para (ativo NAO) com a marca da conexão. Conectado: a clínica com a marca da conexão, e só
--     ela, volta (ativo SIM), se nada de propósito a parou depois (rx_assistente_pode_voltar). Devolve 'parou',
--     'voltou' ou 'igual'. Nunca dá erro com a clínica que não existe ('igual').
--   rx_assistente_conexao_lote(estados, geral) (nova): o 23 ("Gravar estado da conexão", a vigia de 5 em 5 minutos)
--     chama com o estado de cada clínica vigiada. Conectado = a checagem de agora aberta (falhas 0). Desconectado = a
--     queda confirmada (a marca "avisado" do 23: 10 minutos fora ou o aparelho desfeito, a mesma regra do aviso da DEC-257), com o estado real
--     do WhatsApp (close ou connecting) e sem o problema geral do nosso lado (metade ou mais fora, DEC-223): uma falha
--     da Evolution nunca cala as clínicas.
--   rx_cadastro_pausa_limpar (a do sql/165): também limpa a pausa_conexao_em e a pausa_central_em quando a assistente
--     volta a atender, por qualquer caminho.
-- Quem usa: o workflow 23 (a vigia da conexão), o 10 (Guardar na espera) e, pela marca, o 04 (a Central) e o 29 (o painel).
--   rx_espera_guardar (a do sql/166): a clínica parada só pela desconexão também guarda a mensagem nova na espera
--     (DEC-319): a que chega na reconexão, antes de a vigia religar (até 5 minutos), é respondida quando a assistente
--     volta; a do histórico (mais velha que 10 minutos pelo carimbo do WhatsApp) continua sem resposta (DEC-272).
-- Funções copiadas (só os trechos marcados "sql/177" mudam): rx_cadastro_pausa_limpar (sql/165) e rx_espera_guardar
-- (sql/166).
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS, CREATE OR REPLACE; a marca do item 4 só vai para quem não a tem).
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) as duas marcas

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pausa_conexao_em text NOT NULL DEFAULT '';   -- quando a assistente parou porque o WhatsApp desconectou (AAAA-MM-DD HH:MM, São Paulo); vazio = não foi a desconexão
COMMENT ON COLUMN cadastro.pausa_conexao_em IS 'Quando a assistente parou porque o WhatsApp desconectou (a vigia do 23; AAAA-MM-DD HH:MM, São Paulo). Vazio = não foi a desconexão. A única parada que a reconexão desfaz (sql/177, DEC-331).';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pausa_central_em text NOT NULL DEFAULT '';   -- quando a RXSync (a Central ou o Jean) pausou a assistente de propósito (AAAA-MM-DD HH:MM, São Paulo); vazio = não é uma pausa da RXSync
COMMENT ON COLUMN cadastro.pausa_central_em IS 'Quando a RXSync (a Central ou o Jean) pausou a assistente de propósito; no Merge do sql/177, a marca das clínicas no ar que estavam conectadas com a assistente parada. Só a Central retoma ("Retomar o atendimento"). Vazio = não é uma pausa da RXSync (sql/177, DEC-331).';

-- ============================================================ 2) o gatilho limpa as marcas novas (a do sql/165)

CREATE OR REPLACE FUNCTION rx_cadastro_pausa_limpar() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF upper(btrim(COALESCE(NEW.ativo, ''))) = 'SIM' AND upper(btrim(COALESCE(OLD.ativo, ''))) <> 'SIM' THEN
    NEW.pausa_painel_em := ''; NEW.pausa_painel_por := '';
    NEW.pausa_pedido_em := '';   -- sql/165
    NEW.pausa_conexao_em := ''; NEW.pausa_central_em := '';   -- sql/177
  END IF;
  RETURN NEW;
END $$;

-- ============================================================ 3) a regra única

CREATE OR REPLACE FUNCTION rx_assistente_pode_voltar(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  -- Só a parada da desconexão volta sozinha: nenhuma outra marca de pausa, a clínica no ar (Ativo ou Em teste, com o
  -- go-live feito), sem o contrato encerrado e sem o teste grátis vencido.
  SELECT upper(btrim(COALESCE(c.ativo, ''))) <> 'SIM'
     AND btrim(COALESCE(c.pausa_conexao_em, '')) <> ''
     AND btrim(COALESCE(c.pausa_central_em, '')) = ''
     AND btrim(COALESCE(c.pausa_pedido_em, '')) = ''
     AND btrim(COALESCE(c.pausa_painel_em, '')) = ''
     AND btrim(COALESCE(c.status, '')) IN ('Ativo', 'Em teste')
     AND btrim(COALESCE(c.data_golive, '')) <> ''
     AND COALESCE(rx_central_dia(c.cancelar_em) > rx_central_hoje(), true)
     AND NOT (lower(btrim(COALESCE(c.modalidade, ''))) = 'teste'
              AND COALESCE(rx_central_dia(c.trial_fim) < rx_central_hoje(), false));
$$;
COMMENT ON FUNCTION rx_assistente_pode_voltar(cadastro) IS 'Se a reconexão do WhatsApp religa a assistente (sql/177, DEC-331): só a parada da desconexão (pausa_conexao_em), sem marca de pausa da RXSync, a pedido ou do painel, com a clínica no ar (Ativo ou Em teste, go-live feito), sem o contrato encerrado e sem o teste vencido.';

CREATE OR REPLACE FUNCTION rx_assistente_conexao(p_cliente text, p_conectado boolean) RETURNS text LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI');
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL OR p_conectado IS NULL THEN RETURN 'igual'; END IF;
  IF NOT p_conectado THEN
    IF upper(btrim(COALESCE(c.ativo, ''))) = 'SIM' AND btrim(COALESCE(c.status, '')) IN ('Ativo', 'Em teste')
       AND btrim(COALESCE(c.data_golive, '')) <> '' THEN
      UPDATE cadastro SET ativo = 'NAO', pausa_conexao_em = v_agora WHERE cliente_id = c.cliente_id;
      RETURN 'parou';
    END IF;
    RETURN 'igual';
  END IF;
  IF rx_assistente_pode_voltar(c) THEN
    UPDATE cadastro SET ativo = 'SIM' WHERE cliente_id = c.cliente_id;   -- o gatilho limpa a pausa_conexao_em
    RETURN 'voltou';
  END IF;
  RETURN 'igual';
END $$;
COMMENT ON FUNCTION rx_assistente_conexao(text, boolean) IS 'Conectou, responde (sql/177, DEC-331): desconectado, a clínica no ar com a assistente atendendo para (ativo NAO, pausa_conexao_em); conectado, só a parada da desconexão volta (rx_assistente_pode_voltar). Devolve parou, voltou ou igual. Quem usa: rx_assistente_conexao_lote (o 23).';

CREATE OR REPLACE FUNCTION rx_assistente_conexao_lote(p_estados jsonb, p_geral boolean DEFAULT false) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r record; v_res text; v_parou int := 0; v_voltou int := 0;
BEGIN
  FOR r IN SELECT key AS cli, value AS s FROM jsonb_each(COALESCE(p_estados, '{}'::jsonb)) LOOP
    IF COALESCE((r.s ->> 'falhas')::int, 0) = 0 THEN
      v_res := rx_assistente_conexao(r.cli, true);
    ELSIF NOT COALESCE(p_geral, false)
          AND COALESCE(r.s ->> 'estado', '') IN ('close', 'connecting')
          AND COALESCE((r.s ->> 'avisado')::boolean, false) THEN   -- a queda confirmada do 23 (DEC-257)
      v_res := rx_assistente_conexao(r.cli, false);
    ELSE
      v_res := 'igual';
    END IF;
    IF v_res = 'parou' THEN v_parou := v_parou + 1; ELSIF v_res = 'voltou' THEN v_voltou := v_voltou + 1; END IF;
  END LOOP;
  RETURN jsonb_build_object('parou', v_parou, 'voltou', v_voltou);
END $$;
COMMENT ON FUNCTION rx_assistente_conexao_lote(jsonb, boolean) IS 'A vigia do 23 (Gravar estado da conexão) aplica a regra a cada clínica vigiada (sql/177, DEC-331): aberta agora, volta; a queda confirmada com o estado real do WhatsApp (close ou connecting), sem o problema geral do nosso lado, para. Devolve as contagens.';

-- ============================================================ 3b) a mensagem da reconexão espera (a do sql/166)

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
  -- sql/177 (DEC-331): a clínica parada só pela desconexão também espera: na reconexão, a mensagem nova que chega antes
  -- de a vigia do 23 religar a assistente (até 5 minutos) é respondida quando ela volta, e não se perde.
  IF c.cliente_id IS NOT NULL AND (c.ativo IS NOT DISTINCT FROM 'SIM'
     OR (btrim(COALESCE(c.status, '')) <> 'Em implantação' AND NOT rx_assistente_pode_voltar(c))) THEN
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
COMMENT ON FUNCTION rx_espera_guardar(text, text, text, text) IS 'A mensagem do WhatsApp que chega antes do go-live espera a clínica ir ao ar (sql/166, DEC-319; sql/177, DEC-331: também a clínica parada só pela desconexão, até a vigia religar): guarda em estado_workflows (10_espera, caixa|conversa) só o id da última mensagem da conversa e a hora da chegada. Não espera: chat de site, caixa de clínica pausada, suspensa ou no ar, mais de 20 conversas na caixa. Nunca dá erro. Quem usa: workflow 10 (Guardar na espera).';

-- ============================================================ 4) no Merge, ninguém liga sozinho

-- As clínicas no ar (Ativo ou Em teste, go-live feito) com a assistente parada hoje ficam paradas, com a marca de
-- "pausada de propósito" da RXSync: a reconexão nunca as liga. O Jean liga uma por uma pela Central.
UPDATE cadastro SET pausa_central_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI')
 WHERE upper(btrim(COALESCE(ativo, ''))) <> 'SIM'
   AND btrim(COALESCE(status, '')) IN ('Ativo', 'Em teste')
   AND btrim(COALESCE(data_golive, '')) <> ''
   AND btrim(COALESCE(pausa_central_em, '')) = '';
