-- 327 - A linha do aviso de remarcação sai com os dados da clínica e com o paciente excluído (DEC-555).
-- O que é: a remarcacao_avisos (sql/200) guarda, sem o texto, a consulta, os horários e a conversa do aviso. Ela ganha o prazo
--   que faltava: sai na rx_clinica_apagar, com as outras tabelas da clínica, e na rx_paciente_excluir, com a pessoa.
-- Quem usa: o 25 e o 31 (rx_clinica_apagar) e o 24 (rx_paciente_excluir).
-- Pode rodar de novo: sim. Apaga dado: não aqui; só quando uma clínica ou um paciente for apagado. Manda mensagem: não.
-- Mudadas só no trecho (um SQL futuro parte desta versão): rx_clinica_apagar e rx_paciente_excluir (sql/289).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $do$
DECLARE v text := pg_get_functiondef('rx_clinica_apagar(text)'::regprocedure);
        antes text := $a$  DELETE FROM agendamentos          WHERE cliente_id = p_cliente_id;$a$;
BEGIN
  IF strpos(v, 'remarcacao_avisos') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/327: a rx_clinica_apagar mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  -- sql/327 (DEC-555): os avisos de remarcação, antes das consultas deles.
  DELETE FROM remarcacao_avisos     WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos_remarcacao', n);
$a$ || antes);
END $do$;

-- Antes do UPDATE que solta a consulta do paciente: depois dele, não dá mais para saber de quem era o aviso.
DO $do$
DECLARE v text := pg_get_functiondef('rx_paciente_excluir(text,text,text)'::regprocedure);
        antes text := $a$  UPDATE agendamentos SET nome_paciente = 'Paciente excluído'$a$;
BEGIN
  IF strpos(v, 'remarcacao_avisos') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/327: a rx_paciente_excluir mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  -- sql/327 (DEC-555): os avisos de remarcação das consultas dele.
  DELETE FROM remarcacao_avisos WHERE cliente_id = p_cliente_id
    AND agendamento_id IN (SELECT id FROM agendamentos WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id);
$a$ || antes);
END $do$;

COMMENT ON TABLE remarcacao_avisos IS 'Arrastar para remarcar (sql/200, DEC-366): o aviso ao paciente que a equipe pediu ao remarcar, esperando 1 minuto para sair (cancelável pelo "Desfazer"). O texto é apagado quando o aviso termina; a linha sai com os dados da clínica ou com o paciente excluído (sql/327, DEC-555). Quem grava: workflow 24.';
