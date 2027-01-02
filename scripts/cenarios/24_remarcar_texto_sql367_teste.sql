-- Teste do sql/367 (DEC-615), num banco LOCAL (o banco-modelo dos cenários). O rodar_testes.mjs roda numa cópia descartável.
-- O aviso de remarcação: o texto aprovado, e cada parte que pode faltar (o nome do paciente, o da clínica, o médico) sem espaço nem vírgula sobrando.
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.igual(p_veio text, p_certo text, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p_veio IS DISTINCT FROM p_certo THEN RAISE EXCEPTION 'ERRO: %: veio "%"', p_o_que, p_veio; END IF; RAISE NOTICE 'ok: %', p_o_que; END $$;
INSERT INTO cadastro (cliente_id, plano, ativo, fuso_horario, nome_exibicao) VALUES
  ('rm', 'Essencial', 'SIM', 'America/Sao_Paulo', 'Clínica Exemplo'), ('rm-sem', 'Essencial', 'SIM', 'America/Sao_Paulo', ''), ('rm-marca', 'Essencial', 'SIM', 'America/Sao_Paulo', 'Vila Modelo');
INSERT INTO medicos (id, cliente_id, nome) VALUES (94001, 'rm', 'Dra. Ana Lima');
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id, medico_id) VALUES
  (94001, 'rm', 'ANA Inventada', '11900000001', 'Consulta', '2035-01-09 09:00-03', '2035-01-09 09:30-03', 'confirmado', 'manual', 601, 94001),
  (94002, 'rm', '  ', '11900000002', 'Consulta', '2035-01-09 10:00-03', '2035-01-09 10:30-03', 'confirmado', 'manual', 602, NULL),
  (94003, 'rm-sem', 'Bia Inventada', '11900000003', 'Consulta', '2035-01-09 09:00-03', '2035-01-09 09:30-03', 'confirmado', 'manual', 603, NULL),
  (94004, 'rm-marca', 'Caio Inventado', '11900000004', 'Consulta', '2035-01-09 09:00-03', '2035-01-09 09:30-03', 'confirmado', 'manual', 604, NULL);
SELECT pg_temp.igual(rx_remarcacao_aviso_previa('rm', 94001, '2035-01-11 13:30-03') ->> 'texto',
  'Oi, Ana! Aqui é da Clínica Exemplo. A sua consulta de terça, 09/01, às 9h, mudou para quinta, 11/01, às 13h30, com a Dra. Ana Lima. Se não puder, é só responder por aqui que eu vejo outro horário.', 'o texto aprovado, na prévia');
SELECT pg_temp.igual(rx_remarcacao_aviso_previa('rm', 94002, '2035-01-11 08:15-03') ->> 'texto',
  'Oi! Aqui é da Clínica Exemplo. A sua consulta de terça, 09/01, às 10h, mudou para quinta, 11/01, às 8h15. Se não puder, é só responder por aqui que eu vejo outro horário.', 'paciente sem nome e consulta sem médico');
SELECT pg_temp.igual(rx_remarcacao_aviso_previa('rm-sem', 94003, '2035-01-11 14:00-03') ->> 'texto',
  'Oi, Bia! Aqui é da nossa clínica. A sua consulta de terça, 09/01, às 9h, mudou para quinta, 11/01, às 14h. Se não puder, é só responder por aqui que eu vejo outro horário.', 'clínica sem nome');
SELECT pg_temp.igual(left(rx_remarcacao_aviso_previa('rm-marca', 94004, '2035-01-11 14:00-03') ->> 'texto', 36), 'Oi, Caio! Aqui é da Vila Modelo. A s', 'nome de marca, com "da"');
-- Na hora de sair, o mesmo texto da prévia.
UPDATE agendamentos SET inicio = '2035-01-11 13:30-03', fim = '2035-01-11 14:00-03' WHERE id = 94001;
SELECT pg_temp.igual(rx_remarcacao_aviso_agendar('rm', 94001) ->> 'agendado', 'true', 'remarcada: entra na fila');
UPDATE remarcacao_avisos SET sair_em = now() WHERE cliente_id = 'rm';
SELECT pg_temp.igual(rx_remarcacao_aviso_pegar('rm', (SELECT max(id) FROM remarcacao_avisos WHERE cliente_id = 'rm')) ->> 'texto',
  'Oi, Ana! Aqui é da Clínica Exemplo. A sua consulta de terça, 09/01, às 9h, mudou para quinta, 11/01, às 13h30, com a Dra. Ana Lima. Se não puder, é só responder por aqui que eu vejo outro horário.', 'o que sai é o que a prévia mostrou');
