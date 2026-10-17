-- Dados do Face ID da Central (sql/041, DEC-095) para o banco LOCAL do simulador. Nunca rodar na produção.
-- Rode depois do 04_central_dados.sql. Um aparelho com Face ID (passkey de teste, só a chave pública; a privada só
-- existiu no gerador dos cenários), usado do IP 10.0.0.1 num iPad com Safari, e três desafios prontos:
--   desafio-retomar-teste-0001 (entrar, vale 2 minutos), desafio-retomar-teste-0002 (entrar, venceu) e desafio-ativar-teste-0001 (ativar, da sessão 1111…).
INSERT INTO central_aparelhos (credencial_id, chave_publica, contador, nome, vence_em, ultimo_ip, ultimo_nav, senha_em)
VALUES ('cred-teste-faceid-0001', 'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAExdpRouRy6wTbcYi2shgr/JOqFskjAGFBNgIlHdwqp+UcEHiw4iwKErJGzUHnrcM97AqFeUnVV82ZsOovSAiwhQ==', 0, 'iPad · Safari', now() + interval '80 days', '10.0.0.1', 'iPad · Safari', now() - interval '1 hour');
INSERT INTO central_desafios (hash, finalidade, sessao_id, expira_em) VALUES
  (rx_central_sha('desafio-retomar-teste-0001'), 'retomar', NULL, now() + interval '2 minutes'),
  (rx_central_sha('desafio-retomar-teste-0002'), 'retomar', NULL, now() - interval '1 minute'),
  (rx_central_sha('desafio-ativar-teste-0001'), 'faceid_novo', (SELECT id FROM central_sessoes WHERE token_hash = rx_central_sha(repeat('1', 64))), now() + interval '2 minutes');
