SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/145 · O chat do site só cai com a fila de verdade parada, e a queda avisa o Jean (DEC-293, proposta aprovada pelo
-- Jean em 07/12/2026; substitui em parte a DEC-266 no "um pedido parado há 10 minutos").
-- O que é:
--   1) rx_chat_estado() (refeita; a do sql/125): as três primeiras condições não mudam (o chat.iniciado na maria_eventos,
--      a maria_url em https e a maria_eventos_chave com 32 caracteres ou mais na config_segredos). A quarta deixa de ser
--      "nenhum chat.iniciado pendente há mais de 10 minutos", que derrubava o chat para todo mundo por um pedido só (e o
--      44 tenta de novo um 5xx por até 7 dias). Agora, olhando só os chat.iniciado pendentes criados nas últimas 2 horas
--      (os mais velhos não contam), o chat cai se houver 2 ou mais com mais de 10 minutos, ou 1 com mais de 30 minutos.
--      A resposta continua com a chave maria (o 45 e a rx_chat_pedido_gravar só leem ela; o 45 devolve ao site só o
--      maria) e ganha, só para o servidor, o motivo: no_ar, desligado (o chat.iniciado fora da lista), sem_maria (a URL ou
--      a chave faltando) ou fila_parada (a quarta condição; com ela, esperando e minutos: quantos pedidos pendentes há na
--      janela de 2 horas e há quantos minutos espera o mais antigo deles);
--   2) rx_chat_queda_aviso() (nova, volátil): o 44 chama a cada minuto. Devolve uma linha (esperando, minutos) só quando o
--      chat está fora pela fila parada e o último aviso foi há 1 hora ou mais; grava a hora do aviso em estado_workflows
--      ('44_chat_queda', 'ultimo', {avisado_em}). Desligado de propósito (desligado ou sem_maria), nada volta e nada é
--      gravado. Se a linha sumir, o próximo aviso a recria. Nenhum dado pessoal: só os números.
-- Quem usa: o workflow 45 (o estado e a rota, pela rx_chat_estado; a rx_chat_pedido_gravar do sql/143 chama esta) e o 44
-- (o alarme, pela rx_chat_queda_aviso).
-- Pode rodar de novo: sim (CREATE OR REPLACE; nenhuma linha é criada aqui).
-- =====================================================================================================================

-- ============================================================ 1) a Maria está atendendo?
CREATE OR REPLACE FUNCTION rx_chat_estado() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (
    SELECT
      EXISTS (SELECT 1 FROM central_config WHERE chave = 'maria_eventos'
               AND 'chat.iniciado' = ANY (string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ','))) AS ligado,
      EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_url' AND btrim(COALESCE(valor, '')) ~ '^https://')
      AND EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_eventos_chave' AND length(COALESCE(valor, '')) >= 32) AS maria
  ), f AS (
    -- Só os pendentes das últimas 2 horas (DEC-293): o mais velho que isso não derruba o chat.
    SELECT count(*)::int AS esperando,
           count(*) FILTER (WHERE s.criado_em < now() - interval '10 minutes')::int AS n10,
           count(*) FILTER (WHERE s.criado_em < now() - interval '30 minutes')::int AS n30,
           COALESCE(floor(extract(epoch FROM now() - min(s.criado_em)) / 60), 0)::int AS minutos
      FROM maria_saida s
     WHERE s.tipo = 'chat.iniciado' AND s.estado = 'pendente' AND s.criado_em > now() - interval '2 hours'
  )
  SELECT CASE
           WHEN NOT c.ligado THEN jsonb_build_object('maria', false, 'motivo', 'desligado')
           WHEN NOT c.maria THEN jsonb_build_object('maria', false, 'motivo', 'sem_maria')
           WHEN f.n10 >= 2 OR f.n30 >= 1 THEN jsonb_build_object('maria', false, 'motivo', 'fila_parada',
                                                                  'esperando', f.esperando, 'minutos', f.minutos)
           ELSE jsonb_build_object('maria', true, 'motivo', 'no_ar')
         END
    FROM c, f
$$;
COMMENT ON FUNCTION rx_chat_estado() IS 'O 45, ao abrir a janela, e a rx_chat_pedido_gravar: {maria: true} se o chat.iniciado está ligado, a Maria configurada e a fila andando; senão, o formulário de contato. A fila parada (DEC-293, sql/145): entre os chat.iniciado pendentes das últimas 2 horas, 2 ou mais com mais de 10 minutos ou 1 com mais de 30. O motivo (no_ar, desligado, sem_maria, fila_parada, com esperando e minutos) é só do servidor: o 45 devolve ao site só o maria.';

-- ============================================================ 2) o alarme da queda, uma vez por hora
CREATE OR REPLACE FUNCTION rx_chat_queda_aviso() RETURNS TABLE (esperando int, minutos int) LANGUAGE plpgsql VOLATILE AS $$
DECLARE
  v jsonb := rx_chat_estado();
BEGIN
  -- Só a fila parada avisa; desligado de propósito (o chat.iniciado fora da lista, a URL ou a chave faltando), nada.
  IF v->>'motivo' IS DISTINCT FROM 'fila_parada' THEN RETURN; END IF;
  -- Um aviso por hora: grava a hora do aviso só se o último foi há 1 hora ou mais (ou nunca); se a linha sumir, recria.
  INSERT INTO estado_workflows AS e (workflow, chave, valor) VALUES ('44_chat_queda', 'ultimo', jsonb_build_object('avisado_em', now()))
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now()
   WHERE NOT (e.valor ? 'avisado_em') OR (e.valor->>'avisado_em')::timestamptz <= now() - interval '1 hour';
  IF FOUND THEN
    esperando := (v->>'esperando')::int;
    minutos := (v->>'minutos')::int;
    RETURN NEXT;
  END IF;
END $$;
COMMENT ON FUNCTION rx_chat_queda_aviso() IS 'O 44, a cada minuto (DEC-293, sql/145): uma linha (quantos chat.iniciado pendentes nas últimas 2 horas e há quantos minutos espera o mais antigo) quando o chat do site está fora pela fila parada e o último aviso foi há 1 hora ou mais; grava a hora em estado_workflows (44_chat_queda). Sem dado pessoal.';
