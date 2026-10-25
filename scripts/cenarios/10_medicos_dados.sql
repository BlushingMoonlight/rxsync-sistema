-- Dados de teste dos cenários da agenda por médico: 10_ler_medicos.json, 10_empilhamento_medicos.json,
-- 10_tipos_consulta.json e 13_editar_so_tipo.json. SÓ PARA O BANCO LOCAL do scripts/simular_workflow.mjs, nunca para
-- produção (os cenários e o simulador só aceitam banco local).
-- Uso: node scripts/simular_workflow.mjs --preparar   e depois   psql -f scripts/cenarios/10_medicos_dados.sql
-- Pode rodar de novo: apaga e recria as clínicas de teste 'mm' (Gestão no modo médicos, dois médicos; a Dra. Ana tem
-- dois tipos de consulta) e 'um' (Gestão no modo médicos, um médico só).
SELECT rx_clinica_apagar('mm'), rx_clinica_apagar('um');
DELETE FROM cadastro WHERE cliente_id IN ('mm', 'um');
INSERT INTO cadastro (cliente_id, plano, ativo, nome_exibicao, fuso_horario, func_medicos, func_empilhamento, dono_pode_editar) VALUES
  ('mm', 'Gestao', 'SIM', 'Clínica Dois Médicos', 'America/Sao_Paulo', 'SIM', 'SIM', 'SIM'),
  ('um', 'Gestao', 'SIM', 'Clínica Um Médico',    'America/Sao_Paulo', 'SIM', '',    'SIM');
INSERT INTO medicos (id, cliente_id, nome) VALUES (201, 'mm', 'Dra. Ana'), (202, 'mm', 'Dr. Bruno'), (301, 'um', 'Dr. Único');
INSERT INTO tipos_consulta (id, cliente_id, medico_id, nome, duracao_min) VALUES
  (501, 'mm', 201, 'Primeira consulta', 60),
  (502, 'mm', 201, 'Retorno', 20);
INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome, criado_em) VALUES
  ('P-MMMM1', 'mm', '5511987650000', 'Paciente Um',   now() - interval '2 days'),
  ('P-MMMM2', 'mm', '5511987650000', 'Paciente Dois', now() - interval '1 day'),
  ('P-AAAA1', 'um', '5511987654321', 'Paciente A',    now() - interval '2 days'),
  ('P-BBBB2', 'um', '5511987654321', 'Paciente B',    now() - interval '1 day');
-- Consulta 9002 (13_editar_so_tipo): da Dra. Ana, sem tipo; o assistente do dono troca só o tipo.
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, paciente_id, medico_id) VALUES
  (9002, 'mm', 'Paciente Retorno', '11911110002', 'Primeira consulta', '2026-11-10 11:00-03', '2026-11-10 11:30-03', 'confirmado', 'manual', NULL, 201);
