-- Teste do sql/318 (DEC-548): o paciente excluído não recebe a mensagem da API que ainda esperava na fila.
-- Num banco LOCAL com tudo aplicado (o banco-modelo dos cenários). Tudo numa transação desfeita no fim. Só dados inventados.
-- Uso, na raiz do repositório: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/28_excluido_sai_da_fila_sql318_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome) VALUES ('P-EXC01', 'exc-t', '11900009951', 'Ana Exemplo'), ('P-FIC01', 'exc-t', '11900009952', 'Caio Exemplo');
INSERT INTO api_envios (id, cliente_id, paciente_id, telefone, texto, status, conversa_id) VALUES
  (9951, 'exc-t', 'P-EXC01', '11900009951', 'Seu exame chegou.', 'na_fila', 77),
  (9952, 'exc-t', 'P-EXC01', '11900009951', '', 'enviada', 77),
  (9953, 'exc-t', 'P-FIC01', '11900009952', 'Seu exame chegou.', 'na_fila', 78);
SELECT pg_temp.ok((rx_paciente_excluir('exc-t', 'P-EXC01', 'painel') ->> 'ok')::boolean, 'o paciente sai');
SELECT pg_temp.ok((SELECT status = 'recusada' AND motivo = 'paciente excluído' AND texto = '' AND telefone = '' FROM api_envios WHERE id = 9951), 'a mensagem que esperava na fila não sai mais');
SELECT pg_temp.ok((SELECT status = 'enviada' FROM api_envios WHERE id = 9952), 'a que já saiu fica como enviada');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM api_envios WHERE id IN (9951, 9952) AND (conversa_id IS NOT NULL OR paciente_id IS NOT NULL)), 'sem a conversa nem o código dele no registro');
SELECT pg_temp.ok((SELECT status = 'na_fila' AND texto <> '' FROM api_envios WHERE id = 9953), 'a mensagem do outro paciente segue na fila');
ROLLBACK;
