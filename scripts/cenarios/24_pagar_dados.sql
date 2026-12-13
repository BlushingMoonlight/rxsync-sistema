-- Dados dos cenários do pagar do cadastro progressivo (DEC-283, sql/137): clínicas e pessoas inventadas, no banco LOCAL.
--   CLI-PG-N: conta nova (DEC-280), em teste e no ar, sem plano e sem os dados da cobrança; o teste vai até @DIA+0@.
--   CLI-PG-S: conta nova, em teste, ainda sem ir ao ar (sem trial_fim).
--   CLI-PG-V: clínica em teste do contratar de hoje (o plano e o faturamento vieram no aceite), no ar.
INSERT INTO cadastro (cliente_id, representante_nome, nome_exibicao, email, telefone, produto, status, ativo, modalidade, plano, valor_mensal, valor_setup,
                      _ciclo, _forma_pagamento, cnpj, razao_social, endereco_faturamento, _cep, token_autoedicao, data_golive, trial_fim, onboarding_status, data_aceite)
VALUES ('CLI-PG-N', 'Fernanda Inventada', 'Clínica Pagar Nova', 'nova@clinica-pagar.test', '41999991111', 'RXSync', 'Ativo', 'SIM', 'teste', '', '', '',
        '', '', '', '', '', '', 'PgNabcdefghijkmnopqrstuvwxyz', '2026-12-01 10:00:00', '@DIA+0@', 'Minimo', '2026-12-01 09:00:00'),
       ('CLI-PG-S', 'Gustavo Inventado', 'Clínica Pagar Cedo', 'cedo@clinica-pagar.test', '41999992222', 'RXSync', 'Em implantação', 'NAO', 'teste', '', '', '',
        '', '', '', '', '', '', 'PgSabcdefghijkmnopqrstuvwxyz', '', '', 'Minimo', '2026-12-01 09:00:00'),
       ('CLI-PG-V', 'Helena Inventada', 'Clínica Pagar Antiga', 'antiga@clinica-pagar.test', '41999993333', 'RXSync', 'Ativo', 'SIM', 'teste', 'Essencial', '299', '0',
        'mensal', 'mensal', '11222333000181', 'Clínica Antiga Inventada Ltda', 'Rua Inventada, 10, Curitiba/PR, CEP 80000-000', '80000000',
        'PgVabcdefghijkmnopqrstuvwxyz', '2026-12-01 10:00:00', '@DIA+0@', 'Concluido', '2026-11-28 09:00:00');
