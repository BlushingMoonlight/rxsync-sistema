-- 318 - A mensagem na fila da API não sai para o paciente excluído (DEC-548).
-- O que é: a rx_paciente_excluir apagava o texto e o telefone do pedido de mensagem da API (workflow 28), mas o deixava "na
--   fila" e com a conversa: no minuto seguinte, o 28 mandava uma mensagem vazia na conversa de quem foi excluído. Agora o
--   pedido que esperava vira "recusada" e a conversa sai do registro.
-- Quem usa: o 24 (Pacientes › excluir) e o 26 (API).
-- Pode rodar de novo: sim. Apaga dado: não.
-- Mudada só no trecho, para somar com o sql/327, que muda outro trecho da mesma função, em qualquer ordem (um SQL futuro parte
-- da versão que está no banco).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $do$
DECLARE v text := pg_get_functiondef('rx_paciente_excluir(text,text,text)'::regprocedure);
        antes text := $a$  UPDATE api_envios SET paciente_id = NULL, telefone = '', texto = '' WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;$a$;
BEGIN
  IF strpos(v, 'sql/318') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/318: a rx_paciente_excluir mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  -- sql/318 (DEC-548): o pedido que ainda esperava na fila não sai mais, e a conversa também sai do registro.
  UPDATE api_envios SET status = 'recusada', motivo = 'paciente excluído'
   WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id AND status = 'na_fila';
  UPDATE api_envios SET paciente_id = NULL, telefone = '', texto = '', conversa_id = NULL WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;$a$);
END $do$;
