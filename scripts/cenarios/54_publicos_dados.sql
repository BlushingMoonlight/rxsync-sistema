-- Dados de teste dos PÚBLICOS da prospecção (sql/036, DEC-088) para o banco LOCAL do simulador. Nunca rodar na produção.
-- Rode depois de 04_central_dados.sql, 04_clientes_dados.sql, 54_prospeccao_dados.sql e 50_motor_dados.sql (relógio em
-- 14/10/2026). Cria:
--   o público PB-0902 "Dentistas Batel" (dentista em Batel e Água Verde), que nenhum conjunto usa;
--   contatos (telefones de mentira, 41 98888-20NN):
--     9101 Sorriso Batel (70 pontos): selecionado no PB-0901 e no PB-0902;
--     9102 Clínica Tirada (65): tirado à mão no PB-0901;
--     9103 Expira Logo: no PB-0902, prazo em 17/10 (3 dias);
--     9104 Vencido: no PB-0902, prazo em 13/10 (já passou: a limpeza apaga);
--     9106 Pediu para Sair: tirado no PB-0901 e no "não contatar".
INSERT INTO prosp_publicos (id, nome) VALUES ('PB-0902', 'Dentistas Batel');
INSERT INTO prosp_versoes (tipo, objeto_id, versao, config) VALUES ('publico', 'PB-0902', 1,
  (rx_prosp_validar('publico', '{"busca": {"termos": ["dentista"], "lugares": ["Batel", "Água Verde"]}}')->'config'));
INSERT INTO prosp_contatos (id, place_id, nome, telefone, cidade, bairro, uf, nicho, nota, avaliacoes, categoria, pontos, encontrado_em, apagar_em) VALUES
  (9101, 'PC1', 'Sorriso Batel', '5541988882001', 'Curitiba', 'Batel', 'PR', 'dentista', 4.6, 80, 'Dentista', 70, '2026-10-01 09:00-03', '2026-12-30'),
  (9102, 'PC2', 'Clínica Tirada', '5541988882002', 'Curitiba', 'Centro', 'PR', 'dentista', 4.4, 40, 'Dentista', 65, '2026-10-01 09:00-03', '2026-12-30'),
  (9103, 'PC3', 'Expira Logo', '5541988882003', 'Curitiba', 'Batel', 'PR', 'dentista', 4.2, 20, 'Dentista', 50, '2026-07-19 09:00-03', '2026-10-17'),
  (9104, 'PC4', 'Vencido', '5541988882004', 'Curitiba', 'Batel', 'PR', 'dentista', 4.2, 20, 'Dentista', 50, '2026-07-15 09:00-03', '2026-10-13'),
  (9106, 'PC6', 'Pediu para Sair', '5541988882006', 'Curitiba', 'Centro', 'PR', 'dentista', 4.8, 90, 'Dentista', 60, '2026-10-01 09:00-03', '2026-12-30');
INSERT INTO prosp_publico_contatos (publico_id, contato_id, selecionado, entrou_em) VALUES
  ('PB-0901', 9101, true, '2026-10-01 09:00-03'), ('PB-0902', 9101, true, '2026-10-02 09:00-03'),
  ('PB-0901', 9102, false, '2026-10-01 09:00-03'),
  ('PB-0902', 9103, true, '2026-07-19 09:00-03'), ('PB-0902', 9104, true, '2026-07-15 09:00-03'),
  ('PB-0901', 9106, false, '2026-10-01 09:00-03');
INSERT INTO prosp_nao_contatar (resumo, origem) VALUES (rx_prosp_tel_resumo('5541988882006'), 'pediu_na_conversa');
SELECT setval('prosp_contatos_id_seq', 9200);
