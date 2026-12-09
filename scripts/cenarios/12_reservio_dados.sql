-- Dados de teste dos cenários do Reservio com os serviços do Reservio (DEC-173, sql/078): 12_rsv_*.json, 10_rsv_*.json e
-- 24_rsv_*.json. SÓ PARA O BANCO LOCAL do scripts/simular_workflow.mjs, nunca para produção (os cenários e o simulador só
-- aceitam banco local). Uso: pelo scripts/rodar_cenarios.mjs, que troca os marcadores @DIA…@ pelas datas (com psql -f direto, as datas não existem)
-- Pode rodar de novo. A clínica 'rsv-cli' tem o Reservio ligado ao negócio 'b1', com dois profissionais (r1 = Dra. Ana Lima,
-- r2 = Dr. Bruno Melo) e quatro serviços marcados para a assistente: s30 (online, 30 min), s40 (primeira consulta
-- presencial, 40 min), s45 (retorno presencial, 45 min) e s55 (convênio CarePlus, 55 min). A grade da RXSync é de 30 em 30
-- minutos, de propósito: os horários livres do Reservio (9h10, 9h40...) não caem nela. 'rsv-sem' é uma clínica sem o
-- Reservio, e 'RX-TESTE-INTERNA' a clínica de teste interna. As sessões do painel: 'ab' x 32 (rsv-cli), 'cd' x 32
-- (rsv-sem), 'ef' x 32 (RX-TESTE-INTERNA). Os horários dos cenários são na semana da âncora (@DIA+0@, uma segunda sem feriado na semana; ver rodar_cenarios.mjs): a terça é @DIA+1@.
SELECT rx_clinica_apagar(c) FROM unnest(ARRAY['rsv-cli', 'rsv-sem', 'RX-TESTE-INTERNA']) c;
DELETE FROM cadastro WHERE cliente_id IN ('rsv-cli', 'rsv-sem', 'RX-TESTE-INTERNA');
INSERT INTO cadastro (cliente_id, plano, ativo, token_autoedicao, nome_exibicao, fuso_horario, func_reservio, func_agendamento, whatsapp_alerta, instancia_evolution, interna) VALUES
  ('rsv-cli', 'Gestao', 'SIM', 'RSVCLIRSVCLIRSVCLIRSVCLIRSV1', 'Clínica Reservio', 'America/Sao_Paulo', 'SIM', 'SIM', '48999990000', 'rsv-instancia', ''),
  ('rsv-sem', 'Gestao', 'SIM', 'RSVSEMRSVSEMRSVSEMRSVSEMRSV1', 'Clínica Sem Reservio', 'America/Sao_Paulo', 'NAO', 'SIM', '', '', ''),
  ('RX-TESTE-INTERNA', 'Gestao', 'SIM', 'RXTESTEINTERNARXTESTEINTER1', 'Clínica de teste', 'America/Sao_Paulo', 'SIM', 'SIM', '', '', 'SIM');
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim) SELECT 'rsv-cli', d, '08:00', '18:00' FROM generate_series(1, 5) d;
INSERT INTO integracoes_agenda (cliente_id, plataforma, ativo, token_cripto, business_id, business_nome, aviso_numero, aviso_instancia, opcoes, servicos_ia, fuso, status, ordem, conectado_em, ultima_sync, cursor_em, leitura_completa, importar_horarios, horarios_em)
VALUES ('rsv-cli', 'reservio', true, pgp_sym_encrypt('tok', (SELECT valor FROM config_segredos WHERE nome = 'chave_integracao')), 'b1', 'Consultório Reservio', '5548999990000', 'rsv-instancia',
  '{"servicos": [{"id": "s30", "nome": "Consulta online", "duracao_min": 30}, {"id": "s40", "nome": "Primeira consulta presencial", "duracao_min": 40},
                 {"id": "s45", "nome": "Retorno presencial", "duracao_min": 45}, {"id": "s55", "nome": "Consulta CarePlus", "duracao_min": 55},
                 {"id": "s90", "nome": "Procedimento", "duracao_min": 90}],
    "recursos": [{"id": "r1", "nome": "Dra. Ana Lima"}, {"id": "r2", "nome": "Dr. Bruno Melo"}]}'::jsonb,
  '[{"id": "s30", "quando_usar": "consulta online, particular", "convenio": false}, {"id": "s40", "quando_usar": "primeira vez, presencial, particular", "convenio": false},
    {"id": "s45", "quando_usar": "retorno presencial de quem já consultou", "convenio": false}, {"id": "s55", "quando_usar": "pacientes CarePlus", "convenio": true}]'::jsonb,
  'America/Sao_Paulo', 'ok', '-updatedAt', now() - interval '1 day', now() - interval '2 minutes', now() - interval '2 minutes', true, false, now());
INSERT INTO painel_usuarios (cliente_id, email, senha_hash) VALUES ('rsv-cli', 'rsv@clinica.test', 'x'), ('rsv-sem', 'sem@clinica.test', 'x'), ('RX-TESTE-INTERNA', 'teste@clinica.test', 'x');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em)
  SELECT rx_central_sha(repeat(CASE cliente_id WHEN 'rsv-cli' THEN 'ab' WHEN 'rsv-sem' THEN 'cd' ELSE 'ef' END, 32)), id, cliente_id, now() + interval '8 hours'
  FROM painel_usuarios WHERE cliente_id IN ('rsv-cli', 'rsv-sem', 'RX-TESTE-INTERNA');
-- Consultas de rsv-cli: 9901 já está no Reservio (reserva bk-old, Dra. Ana, terça 9h às 9h40, do WhatsApp 48988887777);
-- 9902 é um bloqueio da Dra. Ana que o Reservio não sabe (terça 10h às 11h).
INSERT INTO agendamentos (id, cliente_id, nome_paciente, telefone_paciente, servico, inicio, fim, status, criado_por, conversa_id, conta_id, criado_em,
                          externo_plataforma, externo_id, externo_servico_id, externo_recurso_id, externo_recurso_nome, externo_inicio, externo_fim) VALUES
  (9901, 'rsv-cli', 'Carla Souza', '5548988887777', 'Primeira consulta presencial', '@DIA+1@T12:00:00Z', '@DIA+1@T12:40:00Z', 'confirmado', 'ia', 9801, 1, now() - interval '1 hour',
   'reservio', 'bk-old', 's40', 'r1', 'Dra. Ana Lima', '@DIA+1@T12:00:00Z', '@DIA+1@T12:40:00Z'),
  (9902, 'rsv-cli', 'Bloqueio', '', 'BLOQUEIO', '@DIA+1@T13:00:00Z', '@DIA+1@T14:00:00Z', 'confirmado', 'manual', NULL, NULL, now() - interval '1 hour',
   NULL, NULL, NULL, 'r1', NULL, NULL, NULL);
-- DEC-313 (sql/160): o horário (evento) da reserva bk-old já lido, como depois da primeira conferência.
UPDATE agendamentos SET externo_evento_id = 'ev-bk-old' WHERE id = 9901;
SELECT 1;
