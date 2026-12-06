-- Dados dos cenários do cadastro progressivo (DEC-280, sql/136): clínicas e pessoas inventadas, no banco LOCAL.
--   CLI-CT-L: lead que pediu o código (Lead sem aceite); o código 123456 vale mais 10 minutos.
--   CLI-CT-T: clínica em teste com o WhatsApp 41 99999-0404 (a regra de um teste por WhatsApp).
--   CLI-CT-A: clínica no ar com o e-mail ativo@clinica-conta.test (o e-mail que já tem conta).
--   CLI-CT-M: conta nova (Em teste, sem plano), antes do mínimo; o cenário do 29 abre a sessão do dono ("_sessao").
INSERT INTO cadastro (cliente_id, representante_nome, email, telefone, produto, status, ativo, modalidade, plano, token_autoedicao, data_golive, onboarding_status, data_aceite)
VALUES ('CLI-CT-L', 'Bruno Inventado', 'lead@clinica-conta.test', '41999990303', 'RXSync', 'Lead sem aceite', 'NAO', '', '', '', '', '', ''),
       ('CLI-CT-T', 'Carla Inventada', 'teste@clinica-conta.test', '41999990404', 'RXSync', 'Em teste', 'NAO', 'teste', '', 'CtTabcdefghijkmnopqrstuvwxyz', '', 'Minimo', '2026-12-01 10:00:00'),
       ('CLI-CT-A', 'Davi Inventado', 'ativo@clinica-conta.test', '41999990606', 'RXSync', 'Ativo', 'SIM', 'contratado', 'Essencial', 'CtAabcdefghijkmnopqrstuvwxyz', '2026-10-01 10:00:00', 'Concluido', '2026-09-20 10:00:00'),
       ('CLI-CT-M', 'Elisa Inventada', 'minimo@clinica-conta.test', '41999990505', 'RXSync', 'Em teste', 'NAO', 'teste', '', 'CtMabcdefghijkmnopqrstuvwxyz', '', 'Minimo',
        to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'));
INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, aceite, expira_em, ip)
VALUES (rx_central_sha('lead@clinica-conta.test'), 'CLI-CT-L', crypt('123456', gen_salt('bf', 4)),
        jsonb_build_object('versao_termos', '2026-12-v11', 'versao_politica', 'v29', 'data_aceite', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'),
                           'ip', '200.100.50.25', 'user_agent', 'Mozilla/5.0 (iPhone) Safari/604.1'),
        now() + interval '10 minutes', '200.100.50.25');
UPDATE central_acesso SET usuario = 'jean@exemplo.test' WHERE id = 1;
-- O dono da conta nova, sem senha (a conta nasce só com o e-mail e o código, DEC-270).
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-CT-M', 'minimo@clinica-conta.test', 'dono');
-- A marca de que a CLI-CT-M nasceu pelo caminho novo (o aceite gravado pelo conta_confirmar): só ela passa no mínimo.
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
VALUES ('CLI-CT-M', 'termos', '2026-12-v11', 'cadastro_conta', '200.100.50.25', 'Mozilla/5.0 (iPhone) Safari/604.1', now());
