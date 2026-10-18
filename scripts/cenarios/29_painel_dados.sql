-- Dados dos cenários da entrada do painel (DEC-097, sql/042): clínicas no banco LOCAL.
--   CLI-PNL-A: no ar, o dono já criou a senha ("senha-certa-123"); tem uma sessão aberta (abab…), um aparelho lembrado
--     (lembrança atual cdcd…, ainda não confirmada pela página; a anterior c1c1… vale mais 20 horas, só do iPad) e um
--     código de entrada pedido (desafio efef…, código 123456).
--   CLI-PNL-N: no ar, ainda sem senha (entra pelo link antigo); código de criar a senha pedido (desafio fafa…, código 654321).
--   CLI-PNL-B e CLI-PNL-C: o mesmo e-mail no cadastro das duas (recusado, com mensagem).
INSERT INTO cadastro (cliente_id, nome_exibicao, email, plano, status, ativo, token_autoedicao, data_golive)
VALUES ('CLI-PNL-A', 'Clínica Painel A', 'dono@clinica-a.test', 'Essencial', 'Ativo', 'SIM', 'PnlAabcdefghijkmnopqrstuvwxy', '2026-10-01 10:00:00'),
       ('CLI-PNL-N', 'Clínica Painel N', 'novo@clinica-n.test', 'Essencial', 'Ativo', 'SIM', 'PnlNabcdefghijkmnopqrstuvwxy', '2026-10-01 10:00:00'),
       ('CLI-PNL-B', 'Clínica Painel B', 'dup@clinica.test', 'Essencial', 'Ativo', 'SIM', 'PnlBabcdefghijkmnopqrstuvwxy', '2026-10-01 10:00:00'),
       ('CLI-PNL-C', 'Clínica Painel C', 'dup@clinica.test', 'Essencial', 'Ativo', 'SIM', 'PnlCabcdefghijkmnopqrstuvwxy', '2026-10-01 10:00:00');
INSERT INTO painel_usuarios (cliente_id, email, senha_hash, senha_em) VALUES ('CLI-PNL-A', 'dono@clinica-a.test', crypt('senha-certa-123', gen_salt('bf', 4)), now() - interval '5 days');
INSERT INTO painel_usuarios (cliente_id, email) VALUES ('CLI-PNL-N', 'novo@clinica-n.test');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
  SELECT rx_central_sha(repeat('ab', 32)), id, cliente_id, now() + interval '8 hours', 'codigo' FROM painel_usuarios WHERE cliente_id = 'CLI-PNL-A';
INSERT INTO painel_aparelhos (usuario_id, atual_hash, atual_pendente, anterior_hash, anterior_ate, tipo_aparelho, nome, vence_em, ultimo_ip)
  SELECT id, rx_central_sha(repeat('cd', 32)), repeat('cd', 32), rx_central_sha(repeat('c1', 32)), now() + interval '20 hours', 'iPad', 'iPad · Safari', now() + interval '80 days', '10.0.0.1'
    FROM painel_usuarios WHERE cliente_id = 'CLI-PNL-A';
INSERT INTO painel_desafios (hash, finalidade, usuario_id, codigo_hash, expira_em)
  SELECT rx_central_sha(repeat('ef', 24)), 'entrar', id, crypt('123456', gen_salt('bf', 4)), now() + interval '10 minutes' FROM painel_usuarios WHERE cliente_id = 'CLI-PNL-A';
INSERT INTO painel_desafios (hash, finalidade, usuario_id, codigo_hash, expira_em)
  SELECT rx_central_sha(repeat('fa', 24)), 'senha', id, crypt('654321', gen_salt('bf', 4)), now() + interval '10 minutes' FROM painel_usuarios WHERE cliente_id = 'CLI-PNL-N';
