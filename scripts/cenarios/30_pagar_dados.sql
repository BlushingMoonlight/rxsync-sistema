-- Dados do cenário do 30 depois do pagar do cadastro progressivo (DEC-283, sql/137): uma conta nova inventada, em teste e
-- no ar, sem plano; o dono escolhe o Gestão mensal com a Implantação completa pelo próprio rx_conta_pagar (a sessão
-- abaixo só vale no banco LOCAL do teste). O teste vai até @DIA+0@.
INSERT INTO cadastro (cliente_id, representante_nome, nome_exibicao, email, telefone, produto, status, ativo, modalidade, plano, token_autoedicao, data_golive, trial_fim, onboarding_status, data_aceite)
VALUES ('CLI-PG-C', 'Irene Inventada', 'Clínica Pagar Cobrança', 'cobranca@clinica-pagar.test', '41999994444', 'RXSync', 'Ativo', 'SIM', 'teste', '',
        'PgCabcdefghijkmnopqrstuvwxyz', '2026-12-01 10:00:00', '@DIA+0@', 'Minimo', '2026-12-01 09:00:00');
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-PG-C', 'cobranca@clinica-pagar.test', 'dono');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
  SELECT rx_central_sha(repeat('c3', 32)), id, cliente_id, now() + interval '8 hours', 'codigo' FROM painel_usuarios WHERE cliente_id = 'CLI-PG-C';
SELECT rx_conta_pagar(repeat('c3', 32), '{"plano": "gestao", "forma": "mensal", "documento": "11.222.333/0001-81", "nome": "Clínica Cobrança Inventada Ltda",
  "cep": "80000-000", "logradouro": "Rua Inventada", "numero": "100", "implantacao": true}');
