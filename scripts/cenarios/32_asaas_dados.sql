-- Dados de teste dos cenários 32_*.json e 10_link_pagamento_asaas.json (Asaas da clínica, DEC-092, sql/038). SÓ PARA O
-- BANCO LOCAL do scripts/simular_workflow.mjs, nunca para produção. Roda DEPOIS do 10_pagamento_dados.sql.
-- Nenhuma chave verdadeira: a "chave" abaixo só tem o formato de uma chave de testes do Asaas, e o simulador nunca sai
-- para a internet (as respostas do Asaas vêm do campo "http" de cada cenário).
-- Uso: psql -f scripts/cenarios/10_pagamento_dados.sql -f scripts/cenarios/32_asaas_dados.sql
--   pag-ess (Essencial): valor padrão R$ 350,00, Asaas ainda NÃO conectado (cenário de conectar).
--   pag-ges (Gestão, modo médicos): Asaas conectado (código público PUBLICOGESTAOPUBLICOGESTAO12), tipo 9801 a R$ 400,00,
--     link aberto da consulta 9602 (lnk_dados) e da 9603, que foi cancelada (lnk_cancelada); consulta 9606 amanhã, marcada
--     pela equipe, sem link (a rotina cria antes do lembrete).
INSERT INTO config_segredos (nome, valor) SELECT 'chave_integracao', 'segredo-local-dos-cenarios'
WHERE NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'chave_integracao');
UPDATE cadastro SET pagamento_valor_padrao = '350.00', email = 'clinica.essencial@exemplo.com' WHERE cliente_id = 'pag-ess';
UPDATE cadastro SET pagamento_no_lembrete = 'SIM', email = 'clinica.gestao@exemplo.com' WHERE cliente_id = 'pag-ges';
UPDATE tipos_consulta SET valor = 400 WHERE id = 9801;
DELETE FROM pagamentos_consulta WHERE cliente_id IN ('pag-ess', 'pag-ges');
DELETE FROM integracoes_pagamento WHERE cliente_id IN ('pag-ess', 'pag-ges');
SELECT rx_pagamento_asaas_conectar('pag-ges', '$aact_hmlg_SOMENTEFORMATODECENARIOxxxxxxxx', 'Clínica Gestão (sandbox)', 'wh_dados',
  'PUBLICOGESTAOPUBLICOGESTAO12', 'TOKENGESTAOCENARIOSTOKENGESTAOCENARIOS1234', '2026-10-v4', '127.0.0.1', 'cenario');
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, paciente_id, medico_id, tipo_consulta_id) VALUES
  (9606, 'pag-ges', 'Gabi Gestão', '11977771002', 'Primeira consulta', now() + interval '1 day', now() + interval '1 day 30 min', 'confirmado', 'manual', 'P-PAG02', 9701, 9801);
INSERT INTO pagamentos_consulta (cliente_id, agendamento_id, link_id, url, valor) VALUES
  ('pag-ges', 9602, 'lnk_dados', 'https://sandbox.asaas.com/c/dados', 400),
  ('pag-ges', 9603, 'lnk_cancelada', 'https://sandbox.asaas.com/c/cancelada', 400);
