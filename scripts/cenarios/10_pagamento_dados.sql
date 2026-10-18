-- Dados de teste dos cenários de link de pagamento (DEC-091, sql/037): 10_link_pagamento*.json e 24_agenda_pago*.json.
-- SÓ PARA O BANCO LOCAL do scripts/simular_workflow.mjs, nunca para produção (os cenários e o simulador só aceitam banco
-- local). Uso: node scripts/simular_workflow.mjs --preparar   e depois   psql -f scripts/cenarios/10_pagamento_dados.sql
-- Pode rodar de novo: apaga e recria as clínicas de teste 'pag-ess' (Essencial: só o link geral) e 'pag-ges' (Gestão
-- com médicos: link do tipo e médico que recebe no consultório).
SELECT rx_clinica_apagar('pag-ess'), rx_clinica_apagar('pag-ges');
DELETE FROM cadastro WHERE cliente_id IN ('pag-ess', 'pag-ges');
INSERT INTO cadastro (cliente_id, plano, ativo, token_autoedicao, nome_exibicao, fuso_horario, func_pagamento_link, pagamento_link, pagamento_texto) VALUES
  ('pag-ess', 'Essencial', 'SIM', 'PAGESSENCIALPAGESSENCIALPAG1', 'Clínica Pagamento Essencial', 'America/Sao_Paulo', 'SIM', 'https://pague.exemplo.com/geral', 'Aceitamos Pix ou cartão.'),
  ('pag-ges', 'Gestao',    'SIM', 'PAGGESTAOPAGGESTAOPAGGESTAO1', 'Clínica Pagamento Gestão',    'America/Sao_Paulo', 'SIM', 'https://pague.exemplo.com/geral-g', '');
INSERT INTO medicos (id, cliente_id, nome) VALUES (9701, 'pag-ges', 'Dra. Ana'), (9702, 'pag-ges', 'Dr. Bruno');
-- Agenda por médico ligada (DEC-103, sql/047): sem o botão, o modo médicos não liga.
UPDATE cadastro SET func_medicos = 'SIM' WHERE cliente_id = 'pag-ges';
INSERT INTO tipos_consulta (id, cliente_id, medico_id, nome, duracao_min, link_pagamento) VALUES
  (9801, 'pag-ges', 9701, 'Primeira consulta', 30, 'https://pague.exemplo.com/tipo-primeira');
INSERT INTO funcoes_medico (cliente_id, medico_id, funcao, ligado) VALUES ('pag-ges', 9702, 'paga_consultorio', true);
INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome) VALUES
  ('P-PAG01', 'pag-ess', '11977771001', 'Paula Essencial'),
  ('P-PAG02', 'pag-ges', '11977771002', 'Gabi Gestão'),
  ('P-PAG03', 'pag-ges', '11977771003', 'Rita Remarcada');
-- Conversa 9501 (pag-ess): consulta que a IA acabou de marcar.
-- Conversa 9502 (pag-ges): uma com a Dra. Ana (tipo com link) e uma com o Dr. Bruno (recebe no consultório).
-- Conversa 9503 (pag-ges): remarcação: a consulta 9603 estava paga e a IA cancelou; a 9604 é a nova.
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id, conta_id, paciente_id, medico_id, tipo_consulta_id, criado_em) VALUES
  (9601, 'pag-ess', 'Paula Essencial', '11977771001', 'Consulta',          now() + interval '3 days', now() + interval '3 days 30 min', 'confirmado', 'ia', 9501, 1, 'P-PAG01', NULL, NULL, now()),
  (9602, 'pag-ges', 'Gabi Gestão',     '11977771002', 'Primeira consulta', now() + interval '4 days', now() + interval '4 days 30 min', 'confirmado', 'ia', 9502, 1, 'P-PAG02', 9701, 9801, now()),
  (9605, 'pag-ges', 'Gabi Gestão',     '11977771002', 'Consulta',          now() + interval '5 days', now() + interval '5 days 30 min', 'confirmado', 'ia', 9502, 1, 'P-PAG02', 9702, NULL, now()),
  (9603, 'pag-ges', 'Rita Remarcada',  '11977771003', 'Primeira consulta', now() + interval '2 days', now() + interval '2 days 30 min', 'cancelado',  'ia', 9503, 1, 'P-PAG03', 9701, 9801, now() - interval '5 days'),
  (9604, 'pag-ges', 'Rita Remarcada',  '11977771003', 'Primeira consulta', now() + interval '6 days', now() + interval '6 days 30 min', 'confirmado', 'ia', 9503, 1, 'P-PAG03', 9701, 9801, now());
UPDATE agendamentos SET pago_em = now() - interval '1 day', pago_origem = 'painel', alterado_por = 'ia', alterado_em = now() - interval '5 minutes' WHERE id = 9603;
