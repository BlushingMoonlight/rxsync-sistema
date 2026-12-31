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
-- Quem usa: o workflow 23 (a vigia da conexão), o 10 (Guardar na espera), o 29 (assistente_estado) e, pela marca, o 04 (a Central) e o 29 (o painel).
--   rx_espera_guardar (a do sql/166): a clínica parada só pela desconexão também guarda a mensagem nova na espera
--     (DEC-319): a que chega na reconexão, antes de a vigia religar (até 5 minutos), é respondida quando a assistente
--     volta; a do histórico (mais velha que 10 minutos pelo carimbo do WhatsApp) continua sem resposta (DEC-272).
--   rx_central_cliente (a do sql/165): o "Pausar a pedido da clínica" aceita a clínica parada só pela desconexão (grava a
--     pausa a pedido e tira a marca da conexão), para ela não voltar sozinha.
--   rx_painel_pode_retomar (a do sql/165): nunca com a pausa_central_em (só a Central desfaz a pausa da RXSync).
--   rx_painel_pausa (a do sql/165): o "Pausar" aceita a parada só pela desconexão (grava a pausa do painel e tira a marca); a parada só pela desconexão devolve pausa_motivo "desconectado" (nunca "rxsync"),
--     sem "pode_retomar"; o retomar pelo painel responde que ela volta sozinha ao reconectar.
-- Funções copiadas (só os trechos marcados "sql/177" mudam): rx_cadastro_pausa_limpar, rx_painel_pode_retomar,
-- rx_painel_pausa e rx_central_cliente (sql/165) e rx_espera_guardar (sql/166; na reconexão, a mensagem nova toma a vaga
-- da mais antiga quando a caixa já tem 20 na espera).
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
    -- sql/177 (DEC-331): na reconexão, a Evolution reentrega o histórico e cada conversa velha ocupa uma vaga; a mensagem
    -- nova chega depois. Na clínica parada só pela desconexão, a nova toma a vaga da mais antiga da caixa (a velha seria
    -- descartada pelo "Mensagem é nova?" de qualquer jeito, pelo carimbo do WhatsApp).
    IF c.cliente_id IS NULL OR NOT rx_assistente_pode_voltar(c) THEN RETURN false; END IF;
    DELETE FROM estado_workflows WHERE workflow = '10_espera' AND chave = (SELECT chave FROM estado_workflows
      WHERE workflow = '10_espera' AND chave LIKE v_caixa || '|%' ORDER BY atualizado_em, chave LIMIT 1);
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

-- ============================================================ 3c) o painel diz a parada da desconexão (a do sql/165)

CREATE OR REPLACE FUNCTION rx_painel_pausa(p_acao text, u painel_usuarios, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE c cadastro; v_nome text; v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI'); v_quem text;
        v_estado jsonb; v_motivo text; v_pode boolean;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = u.cliente_id ORDER BY row_number LIMIT 1 FOR UPDATE;
  v_nome := rx_painel_nome(u.cliente_id);
  v_quem := CASE WHEN u.papel = 'equipe' THEN 'uma pessoa da equipe' ELSE 'o dono' END;
  -- sql/165: quem pausou, em palavra para o painel: "painel" (o dono ou a equipe), "pedido" (a Central, a pedido da
  -- clínica) ou "rxsync" (qualquer outra parada: suspensão, cobrança, congelamento, encerramento, fim do teste).
  v_pode := rx_painel_pode_retomar(c);
  v_motivo := CASE WHEN upper(btrim(c.ativo)) = 'SIM' THEN NULL
                   WHEN v_pode AND btrim(c.pausa_painel_em) <> '' THEN 'painel'
                   WHEN v_pode THEN 'pedido'
                   -- sql/177 (DEC-331): a parada só pela desconexão do WhatsApp tem motivo próprio; volta sozinha ao reconectar.
                   WHEN rx_assistente_pode_voltar(c) THEN 'desconectado'
                   ELSE 'rxsync' END;
  v_estado := jsonb_build_object('ativo', upper(btrim(c.ativo)) = 'SIM', 'pausada_pelo_painel', v_motivo IS NOT DISTINCT FROM 'painel',
    'pausada_em', CASE v_motivo WHEN 'painel' THEN btrim(c.pausa_painel_em) WHEN 'pedido' THEN btrim(c.pausa_pedido_em) END,
    'pausa_motivo', v_motivo, 'status', btrim(c.status),
    'pode_pausar', (upper(btrim(c.ativo)) = 'SIM' OR v_motivo = 'desconectado') AND btrim(c.status) = 'Ativo',   -- sql/177
    'pode_retomar', v_pode);
  IF p_acao = 'assistente_estado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || v_estado);
  END IF;
  IF btrim(c.status) <> 'Ativo' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      'A assistente ainda não está no ar (ou a conta está ' || lower(COALESCE(NULLIF(btrim(c.status), ''), 'sem situação')) || '): fale com a RXSync respondendo um e-mail nosso.') || v_estado);
  END IF;
  IF p_acao = 'assistente_pausar' THEN
    -- sql/177 (DEC-331): parada só pela desconexão, o painel também pausa (a marca da conexão sai; a reconexão não liga).
    IF upper(btrim(c.ativo)) <> 'SIM' AND v_motivo IS DISTINCT FROM 'desconectado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está pausada.') || v_estado);
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'NAO',
      'pausa_painel_em', v_agora, 'pausa_painel_por', u.id::text, 'pausa_conexao_em', '', 'atualizado_em', v_agora));
    PERFORM rx_painel_registrar('assistente_pausada', '{}', u.id, u.cliente_id, p_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ativo', false, 'pausada_pelo_painel', true, 'pausada_em', v_agora,
        'pausa_motivo', 'painel', 'pode_pausar', false, 'pode_retomar', true,
        'mensagem', 'Assistente pausada. As mensagens dos pacientes continuam chegando para a equipe responder; lembretes e avisos automáticos também param. A mensalidade continua (cláusula 8.4).'),
      'aviso_equipe', '⏸️ Painel: a assistente de ' || v_nome || ' (' || c.cliente_id || ') foi PAUSADA pelo painel (' || v_quem || ').');
  END IF;
  -- assistente_retomar
  IF upper(btrim(c.ativo)) = 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está atendendo.') || v_estado);
  END IF;
  IF v_motivo = 'desconectado' THEN   -- sql/177 (DEC-331)
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      'Desconectado, a assistente parou. Ela volta sozinha quando o WhatsApp da clínica conectar de novo.') || v_estado);
  END IF;
  IF NOT v_pode THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      'A assistente foi parada pela RXSync, não pelo painel nem a pedido da clínica: para ela voltar, fale com a RXSync respondendo um e-mail nosso.') || v_estado);
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'SIM', 'atualizado_em', v_agora));
  PERFORM rx_painel_registrar('assistente_retomada', CASE WHEN v_motivo = 'pedido' THEN '{"pausa":"pedido"}'::jsonb ELSE '{}'::jsonb END, u.id, u.cliente_id, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ativo', true, 'pausada_pelo_painel', false, 'pausa_motivo', NULL,
      'pode_pausar', true, 'pode_retomar', false, 'mensagem', 'A assistente voltou a atender.'),
    'aviso_equipe', '▶️ Painel: a assistente de ' || v_nome || ' (' || c.cliente_id || ') voltou a atender pelo painel (' || v_quem || ')'
      || CASE WHEN v_motivo = 'pedido' THEN '; era a pausa que a Central fez a pedido da clínica.' ELSE '.' END);
END $$;

-- ============================================================ 3d) pausar de propósito a clínica desconectada (a do sql/165)

CREATE OR REPLACE FUNCTION rx_painel_pode_retomar(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT upper(btrim(COALESCE(c.ativo, ''))) <> 'SIM'
     AND btrim(COALESCE(c.status, '')) = 'Ativo'
     AND (btrim(COALESCE(c.pausa_painel_em, '')) <> '' OR btrim(COALESCE(c.pausa_pedido_em, '')) <> '')
     AND btrim(COALESCE(c.pausa_central_em, '')) = ''   -- sql/177 (DEC-331): a pausa de propósito da RXSync só a Central desfaz
     AND COALESCE(rx_central_dia(c.cancelar_em) > rx_central_hoje(), true)
     -- o teste grátis que venceu durante a pausa: o 25 só encerra com a assistente no ar (hoje > trial_fim), então
     -- quem encerra é a RXSync, nunca o painel religando um teste vencido.
     AND NOT (lower(btrim(COALESCE(c.modalidade, ''))) = 'teste'
              AND COALESCE(rx_central_dia(c.trial_fim) < rx_central_hoje(), false));
$$;

CREATE OR REPLACE FUNCTION rx_central_cliente(p_acao text, p_dados jsonb, p_sessao bigint, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); c cadastro; rec jsonb; v_grupo text; v_chave text; k text; r jsonb; linha jsonb := '{}';
  antes jsonb := '{}'; depois jsonb := '{}'; v_id bigint; v_txt text; v_num numeric; v_dia date; v_ped bigint; rg central_registro;
  v_nome text; v_teste boolean; cob jsonb; v_plano text; v_valor text; lib recursos_liberados; v_motivo text := btrim(COALESCE(d ->> 'motivo', ''));
  v_combinado text := btrim(COALESCE(d ->> 'combinado', '')); hoje date := rx_central_hoje(); v_email jsonb; v_tg text;
  agora_txt text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
  v_ate_txt text;   -- sql/040: até quando o link de conexão novo vale
  COBRANCA text[] := ARRAY['plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                           'pagamento_receber_dinheiro', 'teste_estender', 'asaas_foto_atualizar'];
BEGIN
  -- ---------- tela de dados sensíveis (só leitura)
  IF p_acao = 'cliente_sensivel' THEN
    IF rx_central_cfg('tela_cliente_sensivel') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_cliente_sensivel', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
    PERFORM rx_central_registrar('viu_dados_sensiveis', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', rx_central_ficha_sensivel(c)));
  END IF;

  -- ---------- desfazer (só os eventos desta função)
  IF p_acao = 'desfazer' THEN
    IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;
    SELECT * INTO rg FROM central_registro WHERE id = NULLIF(d ->> 'registro_id', '')::bigint FOR UPDATE;
    IF NOT FOUND OR rg.desfeito_em IS NOT NULL OR NOT rg.evento = ANY (rx_central_desfaziveis()) THEN RAISE EXCEPTION 'Nada para desfazer.'; END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = rg.detalhe ->> 'cliente_id' ORDER BY row_number LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
    IF rg.evento = 'recurso_liberado' THEN
      UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = 'desfeito pela Central'
       WHERE id = (rg.detalhe ->> 'liberacao_id')::bigint AND revogado_em IS NULL;
    ELSE
      -- Só desfaz se ninguém mudou esses campos depois (senão, desfaça primeiro a edição mais nova).
      FOR k IN SELECT jsonb_object_keys(rg.detalhe -> 'depois') LOOP
        IF COALESCE(to_jsonb(c) ->> k, '') <> COALESCE(rg.detalhe #>> ARRAY['depois', k], '') THEN
          RAISE EXCEPTION 'O campo "%" mudou de novo depois desta edição. Desfaça primeiro a edição mais nova.', k;
        END IF;
      END LOOP;
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', (rg.detalhe -> 'antes') || jsonb_build_object('cliente_id', c.cliente_id, 'atualizado_em', agora_txt));
    END IF;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    v_id := rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento, 'cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'aviso_equipe', '↩️ Central RXSync: edição desfeita (' || rg.evento || ', ' || rx_central_nome(c) || ', ' || c.cliente_id || ').');
  END IF;

  -- ---------- a partir daqui: toda ação muda algo
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;

  -- Recurso: revogar pelo número da liberação
  IF p_acao = 'recurso_revogar' THEN
    IF rx_central_cfg('liberar_recursos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'liberar_recursos', 'mensagem', 'Edição desligada.'));
    END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = left(v_motivo, 300)
     WHERE id = NULLIF(d ->> 'id', '')::bigint AND revogado_em IS NULL RETURNING * INTO lib;
    IF lib.id IS NULL THEN RAISE EXCEPTION 'Liberação não encontrada ou já revogada.'; END IF;
    SELECT * INTO c FROM cadastro WHERE cliente_id = lib.cliente_id ORDER BY row_number LIMIT 1;
    v_id := rx_central_registrar('recurso_revogado', jsonb_build_object('cliente_id', lib.cliente_id, 'recurso', lib.recurso, 'liberacao_id', lib.id, 'motivo', v_motivo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'aviso_equipe', '🔓 Central RXSync: liberação de "' || lib.recurso || '" revogada para ' || rx_central_nome(c) || ' (' || lib.cliente_id || ').');
  END IF;

  -- Chave da API (Enterprise): limites por minuto e por dia
  IF p_acao = 'chave_api_limites' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'editar_chaves_api', 'mensagem', 'Edição desligada.'));
    END IF;
    IF COALESCE(d ->> 'limite_minuto', '') !~ '^\d{1,3}$' OR (d ->> 'limite_minuto')::int NOT BETWEEN 1 AND 600
       OR COALESCE(d ->> 'limite_dia', '') !~ '^\d{1,6}$' OR (d ->> 'limite_dia')::int NOT BETWEEN 1 AND 100000 THEN
      RAISE EXCEPTION 'Limites: por minuto de 1 a 600, por dia de 1 a 100.000.';
    END IF;
    SELECT jsonb_build_object('cliente_id', cliente_id, 'prefixo', prefixo, 'antes', jsonb_build_object('limite_minuto', limite_minuto, 'limite_dia', limite_dia))
      INTO r FROM api_chaves WHERE id = NULLIF(d ->> 'id', '')::bigint AND revogada_em IS NULL;
    IF r IS NULL THEN RAISE EXCEPTION 'Chave não encontrada ou revogada.'; END IF;
    UPDATE api_chaves SET limite_minuto = (d ->> 'limite_minuto')::int, limite_dia = (d ->> 'limite_dia')::int WHERE id = (d ->> 'id')::bigint;
    v_id := rx_central_registrar('chave_api_limites', r || jsonb_build_object('depois', jsonb_build_object('limite_minuto', (d ->> 'limite_minuto')::int, 'limite_dia', (d ->> 'limite_dia')::int)), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'aviso_equipe', '🔑 Central RXSync: limites da chave ' || (r ->> 'prefixo') || '… mudaram (' || (r ->> 'cliente_id') || ').');
  END IF;

  -- Clínica de teste da cobrança (sandbox)
  -- Clínica de teste da cobrança: nela, plano e cobrança mudam mesmo com as chaves desligadas. Por isso pede CONFIRMAR
  -- e o nome da clínica digitado, e só aceita clínica NOVA de teste: nunca uma que já pagou ou que é cliente de verdade
  -- (Ativo, Pago ou Suspenso com modalidade contratado). Limpar (cliente_id vazio) pede só CONFIRMAR.
  IF p_acao = 'cobranca_teste_definir' THEN
    IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN RAISE EXCEPTION 'Digite CONFIRMAR para confirmar.'; END IF;
    IF COALESCE(d ->> 'cliente_id', '') <> '' THEN
      SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
      IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
      IF btrim(c.interna) = 'SIM' THEN RAISE EXCEPTION 'A clínica interna não tem cobrança (DEC-020): use uma clínica de teste criada pelo contratar.html.'; END IF;
      IF btrim(c.status) = 'Dados apagados' THEN RAISE EXCEPTION 'Os dados desta clínica já foram apagados.'; END IF;
      v_nome := rx_central_nome(c);
      IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
        RAISE EXCEPTION 'Digite o nome da clínica (%) para confirmar.', v_nome;
      END IF;
      IF btrim(COALESCE(c.asaas_ultimo_pagamento, '')) <> '' THEN
        RAISE EXCEPTION 'Esta clínica já teve pagamento confirmado: não pode ser a clínica de teste da cobrança. Crie uma clínica nova pelo contratar.html.';
      END IF;
      IF lower(btrim(c.status)) IN ('ativo', 'pago', 'suspenso') AND lower(btrim(c.modalidade)) = 'contratado' THEN
        RAISE EXCEPTION 'Esta clínica é cliente de verdade (% e contratado): não pode ser a clínica de teste da cobrança. Crie uma clínica nova pelo contratar.html.', btrim(c.status);
      END IF;
    END IF;
    v_txt := rx_central_cfg('cobranca_teste_cliente');
    UPDATE central_config SET valor = COALESCE(d ->> 'cliente_id', ''), atualizado_em = now() WHERE chave = 'cobranca_teste_cliente';
    v_id := rx_central_registrar('cobranca_teste_cliente', jsonb_build_object('cliente_id', COALESCE(d ->> 'cliente_id', ''), 'antes', v_txt), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'aviso_equipe', '🧪 Central RXSync: clínica de teste da cobrança ' || CASE WHEN COALESCE(d ->> 'cliente_id', '') = '' THEN 'desligada.'
        ELSE 'agora é ' || (d ->> 'cliente_id') || ' (' || v_nome || '). Plano e cobrança dela mudam mesmo com as chaves desligadas.' END);
  END IF;

  -- ---------- ações sobre uma clínica
  SELECT * INTO c FROM cadastro WHERE cliente_id = d ->> 'cliente_id' ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'Clínica não encontrada.'; END IF;
  IF btrim(c.status) = 'Dados apagados' THEN RAISE EXCEPTION 'Os dados desta clínica já foram apagados.'; END IF;
  rec := rx_recursos(c); v_nome := rx_central_nome(c);
  v_teste := rx_central_cfg('cobranca_teste_cliente') = c.cliente_id;

  -- Chave de cada ação (as de plano e cobrança também valem para a clínica de teste da cobrança).
  v_chave := CASE
    WHEN p_acao = 'cliente_editar_empresa' THEN 'editar_empresa' WHEN p_acao = 'cliente_editar_assistente' THEN 'editar_assistente'
    WHEN p_acao = 'cliente_editar_configuracoes' THEN 'editar_configuracoes' WHEN p_acao = 'cliente_editar_recursos' THEN 'editar_recursos'
    WHEN p_acao IN ('editar_limites', 'franquia_aviso_registrar') THEN 'editar_limites'
    WHEN p_acao = 'recurso_liberar' THEN 'liberar_recursos'
    WHEN p_acao = 'plano_trocar' THEN 'editar_plano' WHEN p_acao = 'preco_especial' THEN 'editar_preco'
    WHEN p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar', 'pagamento_receber_dinheiro') THEN 'editar_cobranca'
    WHEN p_acao = 'asaas_foto_atualizar' THEN 'tela_cliente_asaas'
    WHEN p_acao = 'teste_estender' THEN 'editar_teste'
    WHEN p_acao IN ('situacao_suspender', 'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer') THEN 'editar_situacao'
    WHEN p_acao IN ('link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar') THEN 'editar_links' END;
  IF v_chave IS NULL THEN RAISE EXCEPTION 'Ação inválida.'; END IF;
  IF rx_central_cfg(v_chave) <> 'SIM' AND NOT (v_teste AND (p_acao = ANY (COBRANCA) OR v_chave = 'editar_situacao')) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_chave, 'mensagem', 'Edição desligada.'));
  END IF;
  IF p_acao = ANY (COBRANCA) AND btrim(c.interna) = 'SIM' THEN RAISE EXCEPTION 'A clínica interna não tem cobrança (DEC-020).'; END IF;

  -- ---------- edições do cadastro por grupo
  IF p_acao IN ('cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes', 'cliente_editar_recursos', 'editar_limites') THEN
    v_grupo := CASE p_acao WHEN 'cliente_editar_empresa' THEN 'empresa' WHEN 'cliente_editar_assistente' THEN 'assistente'
      WHEN 'cliente_editar_configuracoes' THEN 'configuracoes' WHEN 'cliente_editar_recursos' THEN 'recursos' ELSE 'limites' END;
    IF jsonb_typeof(d -> 'campos') IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Nada para salvar.'; END IF;
    FOR k IN SELECT jsonb_object_keys(d -> 'campos') LOOP
      IF NOT k = ANY (rx_central_campos(v_grupo)) THEN RAISE EXCEPTION 'O campo "%" não é editável aqui.', k; END IF;
      r := rx_central_validar(k, d -> 'campos' ->> k, c, rec);
      IF NOT (r ->> 'ok')::boolean THEN RAISE EXCEPTION '%', r ->> 'mensagem'; END IF;
      IF (r ->> 'valor') IS DISTINCT FROM COALESCE(to_jsonb(c) ->> k, '') THEN
        linha := linha || jsonb_build_object(k, r ->> 'valor');
        antes := antes || jsonb_build_object(k, COALESCE(to_jsonb(c) ->> k, ''));
        depois := depois || jsonb_build_object(k, r ->> 'valor');
      END IF;
    END LOOP;
    IF linha = '{}' THEN RAISE EXCEPTION 'Nada mudou.'; END IF;
    -- "Limitar franquia" só nas condições da cláusula 11.4.
    IF linha ->> 'limitar_franquia' = 'SIM' THEN
      v_txt := rx_central_pode_limitar(c);
      IF v_txt IS NOT NULL THEN RAISE EXCEPTION '%', v_txt; END IF;
    END IF;
    IF v_grupo = 'empresa' THEN
      -- Cópia fixa do aceite antes da primeira edição dos dados da empresa (se ainda não houver).
      INSERT INTO aceites_registro (cliente_id, razao_social, cnpj, tipo_pessoa, representante_nome, representante_cpf, email, telefone,
                                    endereco_faturamento, data_aceite, versao_termos, ip_aceite, aceite_dpa, aceite_termos, user_agent,
                                    plano, valor_mensal, valor_setup, ciclo, forma_pagamento)
      VALUES (c.cliente_id, c.razao_social, c.cnpj, c._tipo_pessoa, c.representante_nome, c.representante_cpf, c.email, c.telefone,
              c.endereco_faturamento, c.data_aceite, c.versao_termos, c.ip_aceite, c.aceite_dpa, c._aceite_termos, c._user_agent,
              c.plano, c.valor_mensal, c.valor_setup, c._ciclo, c._forma_pagamento)
      ON CONFLICT (cliente_id) DO NOTHING;
      -- No registro, CPF e CNPJ vão mascarados.
      SELECT jsonb_object_agg(e.key, rx_central_mascara(e.key, e.value #>> '{}')) INTO antes FROM jsonb_each(antes) e;
      SELECT jsonb_object_agg(e.key, rx_central_mascara(e.key, e.value #>> '{}')) INTO depois FROM jsonb_each(depois) e;
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha || jsonb_build_object('cliente_id', c.cliente_id, 'atualizado_em', agora_txt));
    -- E-mail novo também vai para o cliente no Asaas (como o painel faz).
    IF v_grupo = 'empresa' AND linha ? 'email' AND rx_asaas_id_ok(c.asaas_cliente_id) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'atualizar_email', 'POST', '/customers/' || btrim(c.asaas_cliente_id),
                                     jsonb_build_object('email', linha ->> 'email'), '{}', 'e-mail da empresa mudou na Central', p_sessao);
    END IF;
    v_id := rx_central_registrar('edicao_' || v_grupo, jsonb_build_object('cliente_id', c.cliente_id, 'campos', (SELECT jsonb_agg(x) FROM jsonb_object_keys(linha) x),
              'antes', antes, 'depois', depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', antes, 'depois', depois, 'registro_id', v_id,
        'pode_desfazer', v_grupo <> 'empresa', 'pedido_asaas', v_ped),
      'aviso_equipe', '✏️ Central RXSync: ' || v_grupo || ' de ' || v_nome || ' (' || c.cliente_id || ') mudou: '
        || (SELECT string_agg(x, ', ') FROM jsonb_object_keys(linha) x) || '.');
  END IF;

  -- ---------- aviso de limitação da franquia (cláusula 11.4): o Jean confirma que avisou a clínica
  IF p_acao = 'franquia_aviso_registrar' THEN
    v_id := rx_central_registrar('aviso_limitacao_franquia', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Aviso registrado. A limitação pode ser ligada a partir de ' || to_char(hoje + 15, 'DD/MM/YYYY') || ', se a clínica seguir acima da franquia.'),
      'aviso_equipe', '📣 Central RXSync: aviso de limitação da franquia registrado para ' || v_nome || ' (' || c.cliente_id || ').');
  END IF;

  -- ---------- liberar recurso de outro plano (DEC-063; os do Enterprise não entram)
  IF p_acao = 'recurso_liberar' THEN
    v_txt := COALESCE(d ->> 'recurso', '');
    IF NOT v_txt = ANY (rx_recursos_liberaveis()) THEN RAISE EXCEPTION 'Este recurso não pode ser liberado (os do Enterprise só com a troca de plano).'; END IF;
    IF NOT rx_plano_essencial(c.plano) THEN RAISE EXCEPTION 'O plano desta clínica já inclui esse recurso.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF COALESCE(d ->> 'ate', '') <> '' THEN
      v_dia := rx_central_dia(d ->> 'ate');
      IF v_dia IS NULL OR v_dia <= hoje THEN RAISE EXCEPTION 'A data de fim precisa ser depois de hoje.'; END IF;
    END IF;
    IF EXISTS (SELECT 1 FROM recursos_liberados WHERE cliente_id = c.cliente_id AND recurso = v_txt AND revogado_em IS NULL AND (ate IS NULL OR ate >= hoje)) THEN
      RAISE EXCEPTION 'Esse recurso já está liberado para esta clínica.';
    END IF;
    -- Liberação vencida (com data de fim no passado) sai do caminho para a nova entrar.
    UPDATE recursos_liberados SET revogado_em = now(), revogado_motivo = 'venceu' WHERE cliente_id = c.cliente_id AND recurso = v_txt AND revogado_em IS NULL;
    INSERT INTO recursos_liberados (cliente_id, recurso, motivo, ate, sessao_id) VALUES (c.cliente_id, v_txt, left(v_motivo, 300), v_dia, p_sessao) RETURNING * INTO lib;
    v_id := rx_central_registrar('recurso_liberado', jsonb_build_object('cliente_id', c.cliente_id, 'recurso', v_txt, 'ate', v_dia, 'motivo', v_motivo, 'liberacao_id', lib.id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pode_desfazer', true, 'liberacao_id', lib.id,
        'mensagem', 'Liberado. O botão do recurso continua valendo: se estiver desligado, ligue em "Recursos".'),
      'aviso_equipe', '🔓 Central RXSync: "' || v_txt || '" liberado para ' || v_nome || ' (' || c.cliente_id || ')'
        || CASE WHEN v_dia IS NULL THEN ', sem data de fim.' ELSE ' até ' || to_char(v_dia, 'DD/MM/YYYY') || '.' END);
  END IF;

  -- ---------- plano e preço (DEC-064)
  IF p_acao IN ('plano_trocar', 'preco_especial') THEN
    IF btrim(c.status) IN ('Cancelado') THEN RAISE EXCEPTION 'Assinatura encerrada.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF p_acao = 'plano_trocar' THEN
      v_plano := CASE lower(btrim(COALESCE(d ->> 'plano', ''))) WHEN 'essencial' THEN 'Essencial' WHEN 'gestao' THEN 'Gestao' WHEN 'enterprise' THEN 'Enterprise' END;
      IF v_plano IS NULL THEN RAISE EXCEPTION 'Plano inválido (Essencial, Gestao ou Enterprise).'; END IF;
      IF v_plano = btrim(c.plano) THEN RAISE EXCEPTION 'A clínica já está nesse plano.'; END IF;
      IF v_plano = 'Enterprise' THEN
        v_num := rx_central_valor(d ->> 'valor');
        IF v_num <= 0 OR v_num > 100000 THEN RAISE EXCEPTION 'No Enterprise, informe o valor da proposta.'; END IF;
        IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica (proposta aceita).'; END IF;
        v_valor := rx_valor_txt(v_num);
      ELSE
        v_valor := rx_preco_oficial(v_plano, c._ciclo, c._forma_pagamento);
      END IF;
    ELSE
      v_plano := btrim(c.plano);
      v_num := rx_central_valor(d ->> 'valor');
      IF v_num <= 0 OR v_num > 100000 THEN RAISE EXCEPTION 'Valor inválido.'; END IF;
      IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica (obrigatório no preço especial).'; END IF;
      v_valor := rx_valor_txt(v_num);
      IF rx_central_valor(v_valor) = rx_central_valor(c.valor_mensal) THEN RAISE EXCEPTION 'O valor é o mesmo de hoje.'; END IF;
    END IF;
    antes := jsonb_build_object('plano', c.plano, 'valor_mensal', c.valor_mensal);
    depois := jsonb_build_object('plano', v_plano, 'valor_mensal', v_valor);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'plano', v_plano, 'valor_mensal', v_valor, 'atualizado_em', agora_txt));
    -- Com assinatura no Asaas: o 31 atualiza o valor (fila) e grava asaas_valor; sem: vale na primeira cobrança.
    IF rx_asaas_id_ok(c.asaas_assinatura_id) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'atualizar_valor', 'POST', '/subscriptions/' || btrim(c.asaas_assinatura_id),
                 jsonb_build_object('value', rx_central_valor(v_valor), 'updatePendingPayments', true),
                 jsonb_build_object('asaas_valor', rx_central_valor(v_valor)::text), v_motivo, p_sessao);
    END IF;
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, CASE WHEN p_acao = 'plano_trocar' THEN 'troca_plano' ELSE 'preco_especial' END,
            jsonb_build_object('antes', antes, 'depois', depois, 'pedido_asaas', v_ped), left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_id := rx_central_registrar(CASE WHEN p_acao = 'plano_trocar' THEN 'plano_trocado' ELSE 'preco_especial' END,
              jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', depois, 'pedido_asaas', v_ped), p_ip, p_nav, p_sessao);
    v_email := rx_central_email(c, 'Sua assinatura RXSync mudou',
      '<p>Conforme combinado com a nossa equipe, a assinatura de <strong>' || rx_html(v_nome) || '</strong> mudou'
      || CASE WHEN p_acao = 'plano_trocar' THEN ' para o plano <strong>' || CASE v_plano WHEN 'Gestao' THEN 'Gestão Inteligente' ELSE v_plano END || '</strong>' ELSE '' END
      || '. Novo valor: <strong>R$ ' || rx_html(v_valor) || '</strong>' || CASE WHEN v_ped IS NOT NULL THEN ', a partir da próxima cobrança em aberto' ELSE ', na primeira cobrança' END
      || '.</p><p>Este e-mail é o registro da alteração.</p>');
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', antes, 'depois', depois, 'registro_id', v_id, 'pode_desfazer', false, 'pedido_asaas', v_ped),
      'email_clinica', v_email,
      'aviso_equipe', '💳 Central RXSync: ' || CASE WHEN p_acao = 'plano_trocar' THEN 'plano' ELSE 'preço especial' END || ' de ' || v_nome || ' (' || c.cliente_id || '): '
        || btrim(c.plano) || ' R$ ' || c.valor_mensal || ' → ' || v_plano || ' R$ ' || v_valor || '.' || CASE WHEN v_ped IS NOT NULL THEN ' Asaas na fila (pedido ' || v_ped || ').' ELSE '' END);
  END IF;

  -- ---------- cobrança no Asaas (DEC-064): tudo vira pedido na fila
  IF p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar', 'pagamento_receber_dinheiro') AND length(v_motivo) < 5 THEN
    RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).';
  END IF;
  IF p_acao IN ('cobranca_vencimento', 'pagamento_receber_dinheiro') THEN
    -- A cobrança precisa estar na foto do Asaas, desta clínica, em aberto.
    SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x
     WHERE f.cliente_id = c.cliente_id AND x ->> 'id' = COALESCE(d ->> 'cobranca_id', '') LIMIT 1;
    IF cob IS NULL OR NOT rx_asaas_id_ok(cob ->> 'id') THEN RAISE EXCEPTION 'Cobrança não encontrada na foto do Asaas desta clínica. Atualize a foto.'; END IF;
    IF cob ->> 'status' NOT IN ('PENDING', 'OVERDUE') THEN RAISE EXCEPTION 'Esta cobrança não está em aberto (%).', cob ->> 'status'; END IF;
  END IF;

  IF p_acao = 'cobranca_proxima_data' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje OR v_dia > hoje + 60 THEN RAISE EXCEPTION 'Data entre amanhã e 60 dias.'; END IF;
    IF NOT rx_asaas_id_ok(c.asaas_assinatura_id) THEN RAISE EXCEPTION 'A clínica ainda não tem assinatura no Asaas.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'proxima_cobranca', 'POST', '/subscriptions/' || btrim(c.asaas_assinatura_id),
               jsonb_build_object('nextDueDate', v_dia::text), '{}', v_motivo, p_sessao);
    v_tg := 'próxima cobrança para ' || to_char(v_dia, 'DD/MM/YYYY');
  ELSIF p_acao = 'cobranca_vencimento' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje OR v_dia > hoje + 60 THEN RAISE EXCEPTION 'Data entre amanhã e 60 dias.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'mudar_vencimento', 'POST', '/payments/' || (cob ->> 'id'),
               jsonb_build_object('dueDate', v_dia::text), '{}', v_motivo, p_sessao);
    v_tg := 'vencimento da cobrança ' || (cob ->> 'id') || ' para ' || to_char(v_dia, 'DD/MM/YYYY');
  ELSIF p_acao = 'pagamento_receber_dinheiro' THEN
    v_num := COALESCE(NULLIF(rx_central_valor(d ->> 'valor'), 0), rx_central_valor(cob ->> 'valor'));
    v_dia := COALESCE(rx_central_dia(d ->> 'data'), hoje);
    IF v_dia > hoje OR v_dia < hoje - 60 THEN RAISE EXCEPTION 'Data do pagamento: hoje ou até 60 dias atrás.'; END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'receber_dinheiro', 'POST', '/payments/' || (cob ->> 'id') || '/receiveInCash',
               jsonb_build_object('paymentDate', v_dia::text, 'value', v_num, 'notifyCustomer', false), '{}', v_motivo, p_sessao);
    v_tg := 'cobrança ' || (cob ->> 'id') || ' recebida em dinheiro (R$ ' || rx_valor_txt(v_num) || ')';
  ELSIF p_acao = 'implantacao_isentar' THEN
    IF rx_central_valor(c.valor_setup) = 0 THEN RAISE EXCEPTION 'A implantação já está isenta.'; END IF;
    IF length(v_combinado) < 5 THEN RAISE EXCEPTION 'Escreva como foi combinado com a clínica.'; END IF;
    IF rx_asaas_id_ok(c.asaas_taxa_id) THEN
      SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x WHERE f.cliente_id = c.cliente_id AND x ->> 'id' = btrim(c.asaas_taxa_id) LIMIT 1;
      IF cob IS NULL THEN RAISE EXCEPTION 'A taxa já foi criada no Asaas e não está na foto. Atualize a foto e tente de novo.'; END IF;
      IF cob ->> 'status' NOT IN ('PENDING', 'OVERDUE') THEN RAISE EXCEPTION 'A taxa não está em aberto (%): estorno fica fora da Central.', cob ->> 'status'; END IF;
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'cancelar_cobranca', 'DELETE', '/payments/' || btrim(c.asaas_taxa_id), '{}', '{}', v_motivo, p_sessao);
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'valor_setup', '0', 'atualizado_em', agora_txt));
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'isencao_implantacao', jsonb_build_object('antes', c.valor_setup, 'pedido_asaas', v_ped), left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_tg := 'implantação isenta (antes R$ ' || c.valor_setup || ')';
  END IF;
  IF p_acao IN ('cobranca_proxima_data', 'cobranca_vencimento', 'pagamento_receber_dinheiro', 'implantacao_isentar') THEN
    v_id := rx_central_registrar(p_acao, jsonb_build_object('cliente_id', c.cliente_id, 'pedido_asaas', v_ped, 'motivo', v_motivo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pedido_asaas', v_ped,
        'mensagem', CASE WHEN v_ped IS NULL THEN 'Pronto.' ELSE 'Pedido na fila: o Asaas é atualizado em até 15 minutos. Acompanhe em "Pedidos ao Asaas".' END),
      'aviso_equipe', '💳 Central RXSync: ' || v_tg || ' — ' || v_nome || ' (' || c.cliente_id || ').' || CASE WHEN v_ped IS NOT NULL THEN ' Pedido ' || v_ped || ' na fila.' ELSE '' END);
  END IF;

  IF p_acao = 'asaas_foto_atualizar' THEN
    IF NOT rx_asaas_id_ok(c.asaas_cliente_id) THEN RAISE EXCEPTION 'A clínica ainda não tem cadastro no Asaas.'; END IF;
    IF EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = c.cliente_id AND tipo = 'foto' AND status IN ('pendente', 'enviando')) THEN
      RAISE EXCEPTION 'Já há uma atualização da foto na fila.';
    END IF;
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'foto', 'GET', '/payments?customer=' || btrim(c.asaas_cliente_id) || '&limit=20', '{}', '{}', 'atualizar a foto', p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pedido_asaas', v_ped, 'mensagem', 'A foto do Asaas é atualizada em até 15 minutos.'));
  END IF;

  -- ---------- estender o teste (DEC-065): até 30 dias a mais no total, com aviso interno
  IF p_acao = 'teste_estender' THEN
    IF lower(btrim(c.modalidade)) <> 'teste' THEN RAISE EXCEPTION 'A clínica não está em teste.'; END IF;
    IF btrim(c.status) NOT IN ('Ativo', 'Teste encerrado') OR rx_central_dia(c.trial_fim) IS NULL OR btrim(c.data_golive) = '' THEN
      RAISE EXCEPTION 'Só dá para estender um teste que já foi ao ar (com data de fim).';
    END IF;
    IF COALESCE(d ->> 'dias', '') !~ '^\d{1,2}$' OR (d ->> 'dias')::int NOT BETWEEN 1 AND 30 THEN RAISE EXCEPTION 'Dias: de 1 a 30.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF (SELECT COALESCE(sum((detalhe ->> 'dias')::int), 0) FROM combinados_comerciais WHERE cliente_id = c.cliente_id AND tipo = 'extensao_teste')
       + (d ->> 'dias')::int > 30 THEN
      RAISE EXCEPTION 'O teste só pode ganhar até 30 dias a mais no total.';
    END IF;
    v_dia := GREATEST(rx_central_dia(c.trial_fim), hoje - 1) + (d ->> 'dias')::int;
    -- Se a cobrança do fim do teste já foi criada, o vencimento dela vai junto (pela fila; precisa estar na foto).
    IF btrim(c.asaas_cobranca_em) <> '' AND rx_asaas_id_ok(c.asaas_assinatura_id) THEN
      SELECT x INTO cob FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) x
       WHERE f.cliente_id = c.cliente_id AND x ->> 'assinatura' = btrim(c.asaas_assinatura_id) AND x ->> 'status' IN ('PENDING', 'OVERDUE')
       ORDER BY x ->> 'vencimento' LIMIT 1;
      IF cob IS NULL THEN RAISE EXCEPTION 'A cobrança do fim do teste já existe e não está na foto do Asaas. Atualize a foto e tente de novo.'; END IF;
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'mudar_vencimento', 'POST', '/payments/' || (cob ->> 'id'), jsonb_build_object('dueDate', v_dia::text), '{}', v_motivo, p_sessao);
    END IF;
    antes := jsonb_build_object('trial_fim', c.trial_fim, 'status', c.status, 'ativo', c.ativo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'trial_fim', v_dia::text, 'atualizado_em', agora_txt, 'expurgo_aviso', '')
          -- Sem o aviso de fim, o 25 avisa de novo 2 dias antes e o 30 não cobra antes disso (o pedido feito no painel fica).
          || CASE WHEN btrim(c.trial_aviso) !~ '^painel ' THEN jsonb_build_object('trial_aviso', '') ELSE '{}' END
          || CASE WHEN btrim(c.status) = 'Teste encerrado' THEN jsonb_build_object('status', 'Ativo', 'ativo', 'SIM') ELSE '{}' END;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha);
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'extensao_teste', jsonb_build_object('dias', (d ->> 'dias')::int, 'antes', c.trial_fim, 'depois', v_dia, 'pedido_asaas', v_ped),
            left(v_motivo, 300), left(v_combinado, 500), p_sessao);
    v_id := rx_central_registrar('teste_estendido', jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em', 'pedido_asaas', v_ped), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pedido_asaas', v_ped,
        'mensagem', 'Teste até ' || to_char(v_dia, 'DD/MM/YYYY') || '.'),
      'aviso_equipe', '⏳ Central RXSync: teste de ' || v_nome || ' (' || c.cliente_id || ') estendido em ' || (d ->> 'dias') || ' dia(s), até '
        || to_char(v_dia, 'DD/MM/YYYY') || '.' || CASE WHEN btrim(c.status) = 'Teste encerrado' THEN ' A assistente voltou a atender.' ELSE '' END);
  END IF;

  -- ---------- situação (DEC-065)
  IF p_acao IN ('situacao_suspender', 'cancelamento_agendar') AND COALESCE(d ->> 'confirmacao_cliente', '') <> c.cliente_id THEN
    RAISE EXCEPTION 'Para confirmar, digite o código da clínica (%).', c.cliente_id;
  END IF;
  IF p_acao = 'situacao_suspender' THEN
    IF COALESCE(d ->> 'suspensao_motivo', '') NOT IN ('equipe', 'inadimplencia') THEN RAISE EXCEPTION 'Motivo da suspensão: equipe ou inadimplencia.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF btrim(c.status) IN ('Suspenso', 'Cancelado', 'Teste encerrado') THEN RAISE EXCEPTION 'A clínica já está %.', btrim(c.status); END IF;
    antes := jsonb_build_object('status', c.status, 'ativo', c.ativo, 'suspenso_em', c.suspenso_em, 'suspensao_motivo', c.suspensao_motivo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Suspenso', 'ativo', 'NAO', 'suspenso_em', hoje::text,
                                'suspensao_motivo', d ->> 'suspensao_motivo', 'atualizado_em', agora_txt);
    v_tg := '⛔ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') SUSPENSA (' || (d ->> 'suspensao_motivo') || '). A assistente parou de atender.';
  ELSIF p_acao = 'situacao_reativar' THEN
    IF btrim(c.status) <> 'Suspenso' THEN RAISE EXCEPTION 'A clínica não está suspensa.'; END IF;
    antes := jsonb_build_object('status', c.status, 'ativo', c.ativo, 'suspenso_em', c.suspenso_em, 'suspensao_motivo', c.suspensao_motivo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Ativo', 'ativo', 'SIM', 'suspenso_em', '', 'suspensao_motivo', '',
                                'inadimplencia_aviso', '', 'atualizado_em', agora_txt);
    v_tg := '✅ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') reativada. A assistente voltou a atender.';
  ELSIF p_acao = 'situacao_pausar' THEN
    -- Pausa a pedido da clínica (cláusula 8.4): só desliga o atendimento automático; a mensalidade continua.
    -- sql/165 (DEC-317): marca a pausa a pedido (pausa_pedido_em), e a clínica pode retomar pelo painel.
    -- sql/177 (DEC-331): a clínica parada só pela desconexão também é pausada a pedido (a marca da conexão sai, e a
    -- reconexão não a liga mais).
    IF upper(btrim(c.ativo)) <> 'SIM' AND NOT rx_assistente_pode_voltar(c) THEN RAISE EXCEPTION 'A assistente já está parada.'; END IF;
    antes := jsonb_build_object('ativo', c.ativo, 'pausa_pedido_em', c.pausa_pedido_em, 'pausa_conexao_em', c.pausa_conexao_em);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'NAO', 'pausa_pedido_em', left(agora_txt, 16), 'pausa_conexao_em', '', 'atualizado_em', agora_txt);
    v_tg := '⏸️ Central RXSync: assistente de ' || v_nome || ' (' || c.cliente_id || ') PAUSADA a pedido (cláusula 8.4). A clínica pode retomar pelo painel.';
  ELSIF p_acao = 'situacao_retomar' THEN
    IF upper(btrim(c.ativo)) = 'SIM' THEN RAISE EXCEPTION 'A assistente já está atendendo.'; END IF;
    IF btrim(c.status) IN ('Suspenso', 'Teste encerrado', 'Cancelado') THEN RAISE EXCEPTION 'A clínica está %: use "Reativar" (ou estenda o teste).', btrim(c.status); END IF;
    antes := jsonb_build_object('ativo', c.ativo);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'SIM', 'atualizado_em', agora_txt);
    v_tg := '▶️ Central RXSync: assistente de ' || v_nome || ' (' || c.cliente_id || ') voltou a atender.';
  ELSIF p_acao = 'cancelamento_agendar' THEN
    v_dia := rx_central_dia(d ->> 'data');
    IF v_dia IS NULL OR v_dia <= hoje THEN RAISE EXCEPTION 'A data do cancelamento precisa ser depois de hoje.'; END IF;
    IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
    IF btrim(c.status) = 'Cancelado' OR rx_central_dia(c.cancelar_em) IS NOT NULL THEN RAISE EXCEPTION 'Já há cancelamento agendado ou feito.'; END IF;
    antes := jsonb_build_object('cancelar_em', c.cancelar_em);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', v_dia::text, 'atualizado_em', agora_txt);
    v_email := rx_central_email(c, 'Encerramento da assinatura RXSync agendado',
      '<p>O encerramento da assinatura de <strong>' || rx_html(v_nome) || '</strong> foi agendado para <strong>' || to_char(v_dia, 'DD/MM/YYYY') || '</strong>.</p>');
    v_tg := '🗓️ Central RXSync: cancelamento de ' || v_nome || ' (' || c.cliente_id || ') agendado para ' || to_char(v_dia, 'DD/MM/YYYY') || ' (o 31 executa).';
  ELSIF p_acao = 'cancelamento_desfazer' THEN
    v_dia := rx_central_dia(c.cancelar_em);
    IF v_dia IS NULL THEN RAISE EXCEPTION 'Não há cancelamento agendado.'; END IF;
    IF v_dia <= hoje OR btrim(c.status) = 'Cancelado' THEN RAISE EXCEPTION 'O cancelamento já foi processado.'; END IF;
    antes := jsonb_build_object('cancelar_em', c.cancelar_em);
    linha := jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', '', 'atualizado_em', agora_txt);
    v_email := rx_central_email(c, 'Cancelamento desfeito — RXSync',
      '<p>O encerramento da assinatura de <strong>' || rx_html(v_nome) || '</strong> que estava agendado foi desfeito. Tudo continua como antes.</p>');
    v_tg := '↩️ Central RXSync: cancelamento de ' || v_nome || ' (' || c.cliente_id || ') desfeito.';
  END IF;
  IF p_acao IN ('situacao_suspender', 'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer') THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha);
    v_id := rx_central_registrar(p_acao, jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em', 'motivo', v_motivo),
              p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em'),
      'email_clinica', v_email, 'aviso_equipe', v_tg);
  END IF;

  -- ---------- links (DEC-065): o e-mail vai sempre para o e-mail do cadastro; o token nunca volta para a página
  IF p_acao IN ('link_painel_reenviar', 'link_painel_novo') THEN
    IF btrim(c.token_autoedicao) = '' THEN RAISE EXCEPTION 'A clínica ainda não tem painel (ele nasce no go-live).'; END IF;
    -- sql/100 (DEC-212): "Reenviar o endereço do painel" (link_painel_reenviar) explica como entrar; "Encerrar todos os
    -- acessos" (link_painel_novo) troca a chave interna da clínica e tira as sessões e os aparelhos lembrados. A senha
    -- continua a mesma. Os identificadores das ações não mudam (o registro da Central guarda o histórico por eles).
    IF p_acao = 'link_painel_novo' THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'token_autoedicao', rx_token_28(), 'atualizado_em', agora_txt));
      UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
      UPDATE painel_aparelhos a SET desativado_em = now(), motivo_fim = 'central'
        FROM painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = c.cliente_id AND a.desativado_em IS NULL;
    END IF;
    v_email := rx_central_email(c, CASE WHEN p_acao = 'link_painel_novo' THEN 'Acessos ao Painel RXSync encerrados' ELSE 'Como entrar no Painel RXSync' END,
      CASE WHEN p_acao = 'link_painel_novo'
        THEN '<p>A pedido, encerramos todos os acessos abertos ao Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>: quem estava dentro saiu e os aparelhos lembrados não entram mais.</p>'
        ELSE '<p>Para entrar no Painel de Configuração de <strong>' || rx_html(v_nome) || '</strong>:</p>' END
      || '<p><a href="https://rxsync.com.br/painel/">Entrar no painel</a></p>'
      || '<p>Entre com este e-mail e a senha. No primeiro acesso, toque em "Criar senha": um código chega neste e-mail. Esqueceu a senha? Toque em "Esqueci a senha".</p>');
  ELSIF p_acao = 'link_conectar_reenviar' THEN
    IF btrim(c.token_conexao) = '' THEN RAISE EXCEPTION 'A clínica não tem link de conexão (ele nasce no fim do onboarding).'; END IF;
    -- sql/042: depois do go-live, a clínica reconecta pelo painel (Conta › WhatsApp da clínica, botão "Reconectar ou trocar o número").
    IF btrim(c.data_golive) <> '' THEN RAISE EXCEPTION 'Depois do go-live, a clínica reconecta pelo próprio painel (Conta › WhatsApp da clínica, botão "Reconectar ou trocar o número").'; END IF;
    -- sql/040 (DEC-094): token novo a cada envio (o link anterior para); o gatilho rx_conexao_prazo dá o prazo
    -- (7 dias; sql/042: só antes do go-live).
    v_txt := rx_token_28();
    UPDATE cadastro SET token_conexao = v_txt WHERE cliente_id = c.cliente_id
      RETURNING to_char(conexao_link_ate AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI') INTO v_ate_txt;
    v_email := rx_central_email(c, 'Seu link para conectar o WhatsApp — RXSync',
      '<p>Este é o link para conectar o WhatsApp de <strong>' || rx_html(v_nome) || '</strong> à RXSync:</p>'
      || '<p><a href="https://rxsync.com.br/conectar.html?t=' || v_txt || '">Conectar o WhatsApp</a></p>'
      || '<p>O link vale até ' || COALESCE(v_ate_txt, '?') || ' (horário de Brasília) e só mostra o código com o WhatsApp desconectado. '
      || 'Os links anteriores pararam de funcionar. Se precisar de outro, responda este e-mail.</p>');   -- sql/042: antes do go-live não há painel
  END IF;
  IF v_email IS NULL THEN RAISE EXCEPTION 'O e-mail do cadastro é inválido: corrija em "Empresa" antes.'; END IF;
  v_id := rx_central_registrar(CASE p_acao WHEN 'link_painel_novo' THEN 'token_painel_novo' ELSE 'link_reenviado' END,
            jsonb_build_object('cliente_id', c.cliente_id, 'link', CASE WHEN p_acao = 'link_conectar_reenviar' THEN 'conectar' ELSE 'painel' END), p_ip, p_nav, p_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'mensagem', CASE p_acao WHEN 'link_conectar_reenviar' THEN 'Pronto: o link vai para o e-mail do cadastro.' ELSE 'Pronto: o aviso vai para o e-mail do cadastro.' END),
    'email_clinica', v_email,
    'aviso_equipe', '🔗 Central RXSync: ' || CASE p_acao WHEN 'link_painel_novo' THEN 'todos os acessos ao painel encerrados' WHEN 'link_painel_reenviar' THEN 'instruções do painel reenviadas'
      ELSE 'link de conexão reenviado' END || ' — ' || v_nome || ' (' || c.cliente_id || ').');
END $$;

-- ============================================================ 4) no Merge, ninguém liga sozinho

-- As clínicas no ar (Ativo ou Em teste, go-live feito) com a assistente parada hoje ficam paradas, com a marca de
-- "pausada de propósito" da RXSync: a reconexão nunca as liga. O Jean liga uma por uma pela Central.
UPDATE cadastro SET pausa_central_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI')
 WHERE upper(btrim(COALESCE(ativo, ''))) <> 'SIM'
   AND btrim(COALESCE(status, '')) IN ('Ativo', 'Em teste')
   AND btrim(COALESCE(data_golive, '')) <> ''
   AND btrim(COALESCE(pausa_central_em, '')) = '';
