SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/162 · O go-live que não acontece com o WhatsApp conectado deixa de ser calado (DEC-315).
-- O que é: o conserto de um caso real de 08/12/2026. Uma clínica nova criou a conta, salvou "Sobre a clínica",
-- conectou o WhatsApp e mandou um "oi" de teste, como o painel pede; a assistente não respondeu, e a clínica ficou "Em
-- implantação", com o ativo NAO e sem caixa. O go-live é do workflow 23, de 5 em 5 minutos: ele só liga a clínica quando
-- acha a caixa (a inbox) do Chatwoot daquela instância. Sem a caixa (o Chatwoot recusou, ou a caixa não foi criada),
-- o 23 tentava de novo para sempre, sem avisar ninguém, e o painel já tinha dito "A assistente está no ar".
--   rx_golive_parado(cliente, motivo, conectado) (nova, volátil): o 23 chama no ciclo do go-live quando não deu para
--   ligar a clínica. Com o WhatsApp ainda não conectado (o normal: a clínica ainda não leu o código), apaga a marca e
--   não avisa. Com o WhatsApp conectado, guarda em estado_workflows ('23_golive', a clínica) desde quando e o motivo
--   (só o tipo: "caixa_nao_encontrada" ou "chatwoot_recusou", nunca o nome das caixas, que são de outras clínicas) e,
--   passados 15 minutos, grava um aviso em Alertas da Central (tipo "golive_parado"), um por dia por clínica. O número
--   reservado (DEC-314) já tem o aviso dele e não repete aqui. Devolve true quando avisou.
--   O gatilho cadastro_golive_limpar (novo, AFTER UPDATE OF data_golive): com o go-live feito, a marca sai.
-- Quem usa: o workflow 23 ("Guardar o go-live parado") e o 24 (a leitura do painel: "_golive", para dizer à clínica
-- que a assistente ainda não está no ar e o que falta).
-- Pode rodar de novo: sim (CREATE OR REPLACE e DROP TRIGGER IF EXISTS; nenhuma linha é criada aqui).
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_golive_parado(p_cliente text, p_motivo text, p_conectado boolean) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_cli text := left(btrim(COALESCE(p_cliente, '')), 40); v_mot text := btrim(COALESCE(p_motivo, '')); v_desde timestamptz;
        v_nome text;
BEGIN
  IF v_cli = '' THEN RETURN false; END IF;
  -- Ainda não conectado: a clínica está no passo dela (o painel diz "Falta conectar o WhatsApp"); nada a avisar.
  IF NOT COALESCE(p_conectado, false) OR v_mot = 'numero_reservado' THEN
    DELETE FROM estado_workflows WHERE workflow = '23_golive' AND chave = v_cli;
    RETURN false;
  END IF;
  IF v_mot NOT IN ('caixa_nao_encontrada', 'chatwoot_recusou') THEN v_mot := 'outro'; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor, atualizado_em)
  VALUES ('23_golive', v_cli, jsonb_build_object('desde', now(), 'motivo', v_mot), now())
  ON CONFLICT (workflow, chave) DO UPDATE
    SET valor = jsonb_build_object('desde', COALESCE(estado_workflows.valor->>'desde', EXCLUDED.valor->>'desde'), 'motivo', v_mot),
        atualizado_em = now()
  RETURNING (valor->>'desde')::timestamptz INTO v_desde;
  IF v_desde > now() - interval '15 minutes' THEN RETURN false; END IF;
  IF EXISTS (SELECT 1 FROM central_avisos a WHERE a.cliente_id = v_cli AND a.tipo = 'golive_parado'
                AND a.recebido_em > now() - interval '1 day') THEN
    RETURN false;
  END IF;
  SELECT COALESCE(NULLIF(btrim(c.nome_exibicao), ''), c.cliente_id) INTO v_nome FROM cadastro c WHERE c.cliente_id = v_cli ORDER BY c.row_number LIMIT 1;
  PERFORM rx_central_aviso_gravar('clientes', 'golive_parado', v_cli,
    'A clínica ' || COALESCE(v_nome, v_cli) || ' (' || v_cli || ') está com o WhatsApp conectado desde '
    || to_char(v_desde AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') || ' e ainda não foi ao ar: '
    || CASE v_mot WHEN 'caixa_nao_encontrada' THEN 'o workflow 23 não acha a caixa do Chatwoot desta instância'
                  WHEN 'chatwoot_recusou' THEN 'o Chatwoot recusou a lista de caixas (confira o token do Chatwoot)'
                  ELSE 'o motivo não veio' END
    || '. Até isso ser resolvido, a assistente não responde ninguém; o painel da clínica diz que ela ainda não está no ar (DEC-315).');
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_golive_parado(text, text, boolean) IS 'O go-live parado com o WhatsApp conectado (sql/162, DEC-315): o 23 chama quando não deu para ligar a clínica; guarda desde quando e o tipo do motivo em estado_workflows (23_golive) e, depois de 15 minutos, avisa em Alertas da Central, um por dia por clínica. Sem o WhatsApp conectado, apaga a marca.';

CREATE OR REPLACE FUNCTION rx_cadastro_golive_limpar() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF btrim(COALESCE(NEW.data_golive, '')) <> '' THEN
    DELETE FROM estado_workflows WHERE workflow = '23_golive' AND chave = NEW.cliente_id;
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_cadastro_golive_limpar() IS 'Gatilho do cadastro (sql/162, DEC-315): com o go-live feito, a marca do go-live parado (estado_workflows, 23_golive) sai.';
DROP TRIGGER IF EXISTS cadastro_golive_limpar ON cadastro;
CREATE TRIGGER cadastro_golive_limpar AFTER UPDATE OF data_golive ON cadastro
  FOR EACH ROW EXECUTE FUNCTION rx_cadastro_golive_limpar();
