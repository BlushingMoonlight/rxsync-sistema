-- RXSync: correções da auditoria de 23/10/2026 (#189) no PR B da #191.
-- O que é (cada parte com o seu título abaixo):
--   1) link de pagamento pela equipe (#139, item 2): a rx_pagamento_equipe_soltar solta a reserva do envio quando o
--      pedido para antes do WhatsApp (o Asaas não criou o link, o paciente não tem contato ou conversa na caixa da clínica).
--      Antes, a reserva ficava presa 2 minutos e o "Enviar link agora" respondia "já está sendo enviado".
--   2) prazos (N-35): a rx_limpeza_prazos (cópia do sql/059) passa a apagar também o mini teste do site com mais de 90 dias,
--      todo dia. Antes, isso só acontecia quando alguém criava um teste novo (rx_mini_teste_criar);
--   3) Asaas da RXSync (#66, preparo): a rx_asaas_api devolve o endereço da API conforme a central_config.asaas_ambiente
--      (sandbox ou producao). Continua no sandbox: a troca é a tarefa J-03 do Jean (chave de produção junto).
-- Quem usa: workflow 24 (Soltar reserva (equipe)); workflow 03 (rx_limpeza_prazos, todo dia às 3h13); workflows 24, 25, 30
--   e 31 (rx_asaas_api, nas leituras que alimentam os nós do Asaas da RXSync).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE FUNCTION; não muda dado na hora (o mini teste velho sai na
--   limpeza do dia seguinte).
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão; só os trechos marcados "sql/062" mudam):
--   rx_limpeza_prazos (sql/059).
-- Revert: os workflows de antes deste PR não chamam nada daqui; com este arquivo aplicado, eles continuam funcionando.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ========== 1) Soltar a reserva do link de pagamento (#139, item 2) ==========
-- Só solta a reserva que ESTE pedido fez: o 24 só chama quando a rx_pagamento_equipe devolveu ok (reservou) e o envio
-- parou antes do WhatsApp. Consulta já enviada não muda. Devolve true se soltou.
CREATE OR REPLACE FUNCTION rx_pagamento_equipe_soltar(p_cliente text, p_agendamento bigint) RETURNS boolean
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE agendamentos SET pagamento_link_reservado_em = NULL
  WHERE cliente_id = p_cliente AND id = p_agendamento AND pagamento_link_enviado_em IS NULL
    AND pagamento_link_reservado_em IS NOT NULL;
  RETURN FOUND;
END $$;
COMMENT ON FUNCTION rx_pagamento_equipe_soltar(text, bigint) IS 'Solta a reserva do envio do link de pagamento quando o pedido da equipe parou antes do WhatsApp (#139, item 2; sql/062). Quem usa: workflow 24.';

-- ========== 2) Prazos: o mini teste de 90 dias sai todo dia (N-35) ==========
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int;
BEGIN
  DELETE FROM pacientes_exclusoes x
   WHERE x.excluido_em < now() - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = x.cliente_id
                      AND (btrim(COALESCE(c.status, '')) <> 'Dados apagados' OR COALESCE(rx_data_segura(c.expurgo_em), v_hoje) > v_hoje - interval '5 years'));
  GET DIAGNOSTICS n = ROW_COUNT;
  -- Os pedidos de envio das conversas (#67, sql/059): 12 meses, como o registro da Central.
  DELETE FROM conversas_envios WHERE pedido_em < now() - interval '12 months';
  -- sql/062 (N-35): o mini teste do site (telefone e conversa do visitante) sai 90 dias depois, todo dia, como diz a
  -- Política; antes, só saía quando alguém criava um teste novo.
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  GET DIAGNOSTICS v_mini = ROW_COUNT;
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'demo', demo_limpar());
END $$;

-- ========== 3) Asaas da RXSync: o endereço num lugar só (#66, preparo) ==========
-- Lida pelos workflows 24, 25, 30 e 31. Sem a chave (ou com outro valor), é o sandbox: só 'producao' leva à produção.
CREATE OR REPLACE FUNCTION rx_asaas_api() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN COALESCE(rx_central_cfg('asaas_ambiente'), '') = 'producao' THEN 'https://api.asaas.com/v3'
              ELSE 'https://api-sandbox.asaas.com/v3' END;
$$;
COMMENT ON FUNCTION rx_asaas_api() IS 'Endereço da API do Asaas da RXSync conforme central_config.asaas_ambiente (sandbox ou producao; #66, sql/062). Quem usa: workflows 24, 25, 30 e 31.';
