-- sql/311: o 400 e o 409 da Maria só encerram o aviso com o "erro" do contrato dela no corpo (DEC-535; ADR 0026).
-- O que é: um 400 ou um 409 sem o corpo do contrato pode vir do meio do caminho (o proxy, o próprio n8n na publicação), e o aviso se perdia sem
--   a Maria o ter visto. O p_recebido passa a dizer três coisas: true, a Maria disse que recebeu; false, disse o erro; vazio, a resposta não é dela.
-- Quem usa: o 44 (Gravar o resultado). O 44 de antes manda sempre true ou false, e com ele tudo segue como era até a versão nova subir.
-- Função refeita da versão do banco: a do sql/246 com o enviando_em do sql/287.
-- Pode rodar de novo: sim. Apaga dado: não. Não liga nem manda nada.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_maria_saida_resultado(p_evento uuid, p_codigo integer, p_recebido boolean) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_estado text; v_t integer; v_criado timestamptz; v_cod integer := COALESCE(p_codigo, 0);
BEGIN
  SELECT s.tentativas + 1, s.criado_em INTO v_t, v_criado FROM maria_saida s WHERE s.evento_id = p_evento AND s.estado = 'pendente' FOR UPDATE;
  IF NOT FOUND THEN RETURN 'ignorado'; END IF;
  v_estado := CASE WHEN v_cod IN (200, 202) AND COALESCE(p_recebido, false) THEN 'entregue'
                   WHEN v_cod IN (400, 409) AND p_recebido IS NOT NULL THEN 'erro'
                   WHEN v_criado < now() - interval '7 days' OR v_t >= 100 THEN 'desistiu'
                   ELSE 'pendente' END;
  UPDATE maria_saida s SET enviando_em = NULL, tentativas = v_t, ultimo_codigo = v_cod, estado = v_estado,
         corpo = CASE WHEN v_estado = 'pendente' THEN s.corpo END,
         fim_em = CASE WHEN v_estado = 'pendente' THEN NULL ELSE now() END,
         proxima_em = CASE WHEN v_estado <> 'pendente' THEN s.proxima_em
                           WHEN v_criado < now() - interval '3 days' THEN now() + interval '6 hours'
                           ELSE now() + LEAST(interval '1 minute' * power(2, LEAST(v_t - 1, 6)), interval '1 hour') END
   WHERE s.evento_id = p_evento;
  -- sql/125 (DEC-266, Q-CM-4): a Maria recebeu o pedido do chat: a dúvida e o nome saem do pedido na hora.
  IF v_estado = 'entregue' THEN
    UPDATE chat_pedidos h SET entregue_em = now(), duvida = NULL, nome = NULL
      FROM maria_saida s WHERE s.evento_id = p_evento AND s.tipo = 'chat.iniciado' AND h.codigo = s.ref_externa;
  END IF;
  RETURN CASE WHEN v_estado <> 'pendente' THEN v_estado
              WHEN v_t = 5 OR (v_t = 1 AND v_cod IN (401, 403)) THEN 'atrasado' ELSE 'reenviar' END;
END $$;
COMMENT ON FUNCTION rx_maria_saida_resultado(uuid, integer, boolean) IS 'O 44: entregue só com 200 ou 202 e o recebido = true da Maria; 400 e 409 = erro, só com o erro do contrato no corpo (p_recebido = false; vazio: a resposta não é dela); o resto tenta de novo, até 7 dias ou 100 tentativas; "atrasado" uma vez, para o aviso (sql/311, DEC-535).';
