-- Dados de teste da Central (workflow 04) para o banco LOCAL do simulador. Nunca rodar na produção.
-- Entrada da DEC-062 (sql/028): usuário jean@rxsync.com.br, senha senha-de-teste-123; limpa sessões, desafios e registro.
-- Desafios prontos (o código de verdade só iria para o Telegram):
--   a1a1… (entrar, código 123456), a2a2… (entrar, vencido), a3a3… (entrar, já com 4 erros, código 123456),
--   b1b1… (senha, código 654321). Sessão pronta: 1111… (64 vezes "1").
DELETE FROM central_sessoes; DELETE FROM central_desafios; DELETE FROM central_registro;
UPDATE central_acesso SET usuario = 'jean@rxsync.com.br', senha_hash = crypt('senha-de-teste-123', gen_salt('bf', 4)), senha_trocada_em = now() WHERE id = 1;
INSERT INTO central_desafios (hash, finalidade, codigo_hash, expira_em, tentativas) VALUES
  (rx_central_sha(repeat('a1', 24)), 'entrar', crypt('123456', gen_salt('bf', 4)), now() + interval '10 minutes', 0),
  (rx_central_sha(repeat('a2', 24)), 'entrar', crypt('123456', gen_salt('bf', 4)), now() - interval '1 minute', 0),
  (rx_central_sha(repeat('a3', 24)), 'entrar', crypt('123456', gen_salt('bf', 4)), now() + interval '10 minutes', 4),
  (rx_central_sha(repeat('b1', 24)), 'senha', crypt('654321', gen_salt('bf', 4)), now() + interval '10 minutes', 0);
-- senha_em (sql/041): a senha foi digitada agora; o nível 3 só pede a senha de novo depois de 12 horas (DEC-095).
INSERT INTO central_sessoes (token_hash, expira_em, ip, navegador, como, senha_em)
VALUES (rx_central_sha(repeat('1', 64)), now() + interval '8 hours', '10.0.0.1', 'iPad · Safari', 'telegram', now());
UPDATE central_config SET valor = 'NAO' WHERE chave IN ('tela_registro', 'tela_agregados_pacientes');
