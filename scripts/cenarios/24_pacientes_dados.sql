-- Dados de teste dos cenários 24_paciente_*.json (aba Pacientes, sql/026). SÓ PARA O BANCO LOCAL do
-- scripts/simular_workflow.mjs, nunca para produção (os cenários e o simulador só aceitam banco local).
-- Uso: node scripts/simular_workflow.mjs --preparar   e depois   psql -f scripts/cenarios/24_pacientes_dados.sql
-- Pode rodar de novo: apaga e recria as duas clínicas de teste ('pac-ges', Gestão, e 'pac-ess', Essencial).
SELECT rx_clinica_apagar('pac-ges'), rx_clinica_apagar('pac-ess');
DELETE FROM cadastro WHERE cliente_id IN ('pac-ges', 'pac-ess');
INSERT INTO cadastro (cliente_id, plano, ativo, token_autoedicao, nome_exibicao) VALUES
  ('pac-ges', 'Gestao',    'SIM', 'PACGESTAOPACGESTAOPACGESTAO1', 'Clínica Teste Gestão'),
  ('pac-ess', 'Essencial', 'SIM', 'PACESSENCIALPACESSENCIALPAC1', 'Clínica Teste Essencial');
INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome, criado_em) VALUES
  ('P-TST01', 'pac-ges', '5511988880001', 'Maria José',   now() - interval '3 days'),  -- conversou (consulta com conversa)
  ('P-TST02', 'pac-ges', '11988880001',   'Maria Jose',   now() - interval '2 days'),  -- duplicada da P-TST01 (sem acento)
  ('P-TST03', 'pac-ges', '11977770002',   'João Souza',   now() - interval '2 days'),  -- outro telefone
  ('P-TST04', 'pac-ges', '11966660003',   'Ana Lima',     now() - interval '1 day'),   -- só consulta passada: pode excluir
  ('P-TST05', 'pac-ges', '11955550004',   'Futuro Teste', now() - interval '1 day'),   -- consulta futura: excluir recusa
  ('P-TST09', 'pac-ess', '11944440009',   'Paciente Essencial', now());
INSERT INTO agendamentos (cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id, paciente_id) VALUES
  ('pac-ges', 'Maria José',   '11988880001', 'Consulta', now() - interval '30 days', now() - interval '30 days' + interval '30 min', 'confirmado', 'ia',     9101, 'P-TST01'),
  ('pac-ges', 'Maria Jose',   '11988880001', 'Consulta', now() + interval '3 days',  now() + interval '3 days 30 min',             'confirmado', 'manual', NULL, 'P-TST02'),
  ('pac-ges', 'Ana Lima',     '11966660003', 'Consulta', now() - interval '10 days', now() - interval '10 days' + interval '30 min', 'confirmado', 'manual', NULL, 'P-TST04'),
  ('pac-ges', 'Futuro Teste', '11955550004', 'Consulta', now() + interval '5 days',  now() + interval '5 days 30 min',             'confirmado', 'manual', NULL, 'P-TST05');
UPDATE pacientes SET conversou_em = now() - interval '30 days' WHERE paciente_id IN ('P-TST01', 'P-TST02');
