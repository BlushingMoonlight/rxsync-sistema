-- Dados inventados dos cenários das perguntas antes de agendar com o Reservio (DEC-375, sql/202). Roda depois do
-- 12_reservio_dados.sql. Nas duas clínicas (rsv-cli, com o Reservio, e rsv-sem, sem): a chave "Perguntas antes de
-- agendar" ligada (a chave própria do Reservio fica como o cenário pedir), um médico com um tipo de consulta e quatro
-- perguntas: uma geral obrigatória, uma do serviço s40 do Reservio, uma do serviço s30 e uma do tipo de consulta.
UPDATE cadastro SET func_preconsulta = 'SIM' WHERE cliente_id IN ('rsv-cli', 'rsv-sem');
INSERT INTO medicos (id, cliente_id, nome) VALUES (9801, 'rsv-cli', 'Dra. Inventada'), (9802, 'rsv-sem', 'Dr. Inventado');
INSERT INTO tipos_consulta (id, cliente_id, medico_id, nome, duracao_min) VALUES (9801, 'rsv-cli', 9801, 'Retorno inventado', 30), (9802, 'rsv-sem', 9802, 'Retorno inventado', 30);
INSERT INTO perguntas_preconsulta (id, cliente_id, tipo_consulta_id, reservio_servico_id, texto, obrigatoria, ordem) VALUES
  (9811, 'rsv-cli', NULL, NULL, 'Pergunta geral inventada?', true, 1),
  (9812, 'rsv-cli', NULL, 's40', 'Pergunta do serviço presencial inventada?', false, 2),
  (9813, 'rsv-cli', NULL, 's30', 'Pergunta do serviço online inventada?', false, 3),
  (9814, 'rsv-cli', 9801, NULL, 'Pergunta do tipo inventada?', false, 4),
  (9821, 'rsv-sem', NULL, NULL, 'Pergunta geral inventada?', true, 1),
  (9822, 'rsv-sem', NULL, 's40', 'Pergunta do serviço presencial inventada?', false, 2),
  (9824, 'rsv-sem', 9802, NULL, 'Pergunta do tipo inventada?', false, 4);
