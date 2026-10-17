-- Dados dos cenários do link de conexão com prazo (DEC-094, sql/040): duas clínicas no banco LOCAL.
--   CLI-CNX-PRE: ainda conectando o WhatsApp pela primeira vez (sem go-live): o gatilho dá 7 dias ao link.
--   CLI-CNX-VIVO: no ar desde 01/10/2026: o gatilho dá 4 horas ao link; tem também o token do painel.
-- Cada cenário muda o prazo (conexao_link_ate) com um -c quando precisa de um link vencido.
INSERT INTO cadastro (cliente_id, nome_exibicao, email, plano, status, ativo, instancia_evolution, token_conexao, token_autoedicao, data_golive)
VALUES ('CLI-CNX-PRE', 'Clínica Conexão Pré', 'pre@clinica.test', 'Essencial', 'Em implantação', 'NAO', 'cli-cnx-pre',
        'CnxPreabcdefghijkmnopqrstuvw', '', ''),
       ('CLI-CNX-VIVO', 'Clínica Conexão Viva', 'viva@clinica.test', 'Essencial', 'Ativo', 'SIM', 'cli-cnx-vivo',
        'CnxVivoabcdefghijkmnopqrstuv', 'PnlVivoabcdefghijkmnopqrstuv', '2026-10-01 10:00:00');
