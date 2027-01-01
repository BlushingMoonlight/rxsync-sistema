-- Teste do sql/327 (DEC-555), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários
-- serve). O rodar_testes.mjs roda numa cópia descartável. Dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d rx_t327 -f scripts/cenarios/24_remarcar_aviso_sql327_teste.sql
--   excluir o paciente apaga os avisos de remarcação dele, e só os dele;
--   apagar os dados da clínica apaga os dela, e os de outra clínica ficam.
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.conf(p_ok boolean, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p_ok, false) THEN RAISE EXCEPTION 'ERRO: %', p_o_que; END IF; END $$;

INSERT INTO cadastro (cliente_id, plano, ativo) VALUES ('t327a', 'Gestão', 'SIM'), ('t327b', 'Gestão', 'SIM');
INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome) VALUES
  ('P-T327-1', 't327a', '11977770001', 'Paciente Um'), ('P-T327-2', 't327a', '11977770002', 'Paciente Dois');
INSERT INTO agendamentos (id, cliente_id, paciente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status) VALUES
  (932701, 't327a', 'P-T327-1', 'Paciente Um',   '11977770001', 'Consulta', now() - interval '9 days', now() - interval '9 days' + interval '30 minutes', 'confirmado'),
  (932702, 't327a', 'P-T327-2', 'Paciente Dois', '11977770002', 'Consulta', now() - interval '8 days', now() - interval '8 days' + interval '30 minutes', 'confirmado'),
  (932703, 't327b', NULL,       'Paciente Três', '11977770003', 'Consulta', now() - interval '7 days', now() - interval '7 days' + interval '30 minutes', 'confirmado');
INSERT INTO remarcacao_avisos (cliente_id, agendamento_id, de_inicio, para_inicio, texto, status, conversa_id)
  SELECT cliente_id, id, inicio - interval '1 day', inicio, '', 'enviada', id FROM agendamentos WHERE id BETWEEN 932701 AND 932703;

SELECT pg_temp.conf((rx_paciente_excluir('t327a', 'P-T327-1') ->> 'ok')::boolean, 'o paciente é excluído');
SELECT pg_temp.conf((SELECT array_agg(agendamento_id ORDER BY agendamento_id) = ARRAY[932702, 932703]::bigint[] FROM remarcacao_avisos WHERE agendamento_id BETWEEN 932701 AND 932703),
  'excluir o paciente apaga os avisos dele, e só os dele');
SELECT pg_temp.conf((rx_clinica_apagar('t327a') ->> 'avisos_remarcacao')::int = 1, 'apagar a clínica conta 1 aviso de remarcação');
SELECT pg_temp.conf((SELECT array_agg(agendamento_id) = ARRAY[932703]::bigint[] FROM remarcacao_avisos WHERE agendamento_id BETWEEN 932701 AND 932703),
  'os avisos da clínica saem, e os de outra clínica ficam');
DO $$ BEGIN RAISE NOTICE 'sql/327: 4 conferências ok'; END $$;
