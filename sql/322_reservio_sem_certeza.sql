-- 322 - A tarefa "confirmar" do Reservio (DEC-568).
-- O que é: quando o Reservio não responde na hora em que a assistente marca ou remarca, e a conferência logo em seguida não
--     acha a reserva, ninguém sabe se ela entrou. Abre a tarefa "confirmar" para a equipe: ver no Reservio e responder ao
--     paciente. Até ela ser marcada como feita, o mesmo pedido não vai de novo ao Reservio.
-- Quem usa: o workflow 12 (abre, avisa e fecha quando acha a reserva) e o painel, em Hoje (rx_integracao_pendencias).
--     A rx_integracao_limpar (o 03, todo dia) também fecha a "confirmar" cujo horário passou há mais de 30 dias, e o nome sai 1 dia
--     depois, como nas outras tarefas sem a consulta.
-- Mudada só no trecho (um SQL futuro parte desta versão): a rx_integracao_limpar.
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE integracao_pendencias DROP CONSTRAINT IF EXISTS integracao_pendencias_tipo_check;
ALTER TABLE integracao_pendencias ADD CONSTRAINT integracao_pendencias_tipo_check
  CHECK (tipo IN ('cancelar', 'cancelar_antiga', 'lancar', 'bloquear', 'conferir', 'confirmar'));
COMMENT ON COLUMN integracao_pendencias.tipo IS 'cancelar (a consulta foi cancelada na RXSync) | cancelar_antiga (a consulta foi remarcada: a reserva antiga ficou no Reservio) | lancar (a consulta não entrou no Reservio) | bloquear (horário bloqueado na RXSync) | conferir (o lembrete não saiu: o Reservio não respondeu à conferência; sql/158) | confirmar (o Reservio não respondeu quando a assistente marcou ou remarcou: ver lá e responder ao paciente; sql/322)';

DO $do$
DECLARE v text := pg_get_functiondef('rx_integracao_limpar()'::regprocedure);
        antes text := $a$agendamento_id IS NULL AND tipo IN ('cancelar', 'cancelar_antiga')$a$;
BEGIN
  IF strpos(v, 'sql/322') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/322: a rx_integracao_limpar mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$agendamento_id IS NULL AND tipo IN ('cancelar', 'cancelar_antiga', 'confirmar')   -- sql/322 (DEC-568)
    $a$);
END $do$;
