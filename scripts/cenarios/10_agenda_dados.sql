-- Dados dos cenários do pacote 3 (sql/054, DEC-122 e DEC-123): a IA da agenda só mexe na consulta da própria pessoa e segue
-- as regras da grade; tentativas do lembrete (11); falha interna do Reservio (12).
-- Datas fixas (2030 no futuro, 2020 no passado) para os cenários não dependerem da hora em que rodam.
-- Clínicas: ag (antecedência 2 h, limite de 9999 dias, intervalo de 30 min, duração padrão de 40 min, feriados desligado)
-- e ag10 (a mesma, com limite de 10 dias).
INSERT INTO cadastro (cliente_id, plano, ativo, fuso_horario, antecedencia_minima_h, janela_agendamento_dias, buffer_min,
                      duracao_padrao_min, func_feriados) VALUES
  ('ag', 'Gestão', 'SIM', 'America/Sao_Paulo', '2', '9999', '30', '40', 'NAO'),
  ('ag10', 'Gestão', 'SIM', 'America/Sao_Paulo', '2', '10', '30', '40', 'NAO');
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim)
  SELECT c, d, '07:00', '20:00' FROM unnest(ARRAY['ag', 'ag10']) c, generate_series(0, 6) d;
-- 9701: a Bia (conversa 5002, WhatsApp 11 98765-4321), 15/01/2030 às 10:00. 9702: a Bia, consulta que já passou.
-- 9703: o filho dela, na mesma conversa, com outro número, 20/01/2030 às 15:00.
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id) VALUES
  (9701, 'ag', 'Bia Teste', '5511987654321', 'Consulta', '2030-01-15 10:00-03', '2030-01-15 10:30-03', 'confirmado', 'ia', 5002),
  (9702, 'ag', 'Bia Teste', '5511987654321', 'Consulta', '2020-01-15 10:00-03', '2020-01-15 10:30-03', 'confirmado', 'ia', 5002),
  (9703, 'ag', 'Caio Teste', '5511911112222', 'Retorno', '2030-01-20 15:00-03', '2030-01-20 15:30-03', 'confirmado', 'manual', 5002);
INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome) VALUES ('P-AG01', 'ag', '5511987654321', 'Bia Teste');
-- Fila de espera do Caio com uma vaga oferecida (a oferta que não sai, no 11).
INSERT INTO fila_espera (id, cliente_id, conversa_id, nome, telefone, status, vaga_inicio, vaga_fim, oferecida_em, expira_em) VALUES
  (9711, 'ag', 5003, 'Caio Teste', '5511911112222', 'oferecida', '2030-01-16 09:00-03', '2030-01-16 09:30-03', now(), now() + interval '1 hour');
INSERT INTO integracoes_agenda (cliente_id, plataforma, status) VALUES ('ag', 'reservio', 'ok');
