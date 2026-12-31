-- Dados do "Lembrar este aparelho" da Central (sql/048, DEC-109) para o banco LOCAL do simulador. Nunca rodar na produção.
-- Rode depois do 04_central_dados.sql. Três aparelhos lembrados, usados do IP 10.0.0.1 num iPad com Safari:
--   lembrança atual 'b'×64 (válida; a anterior 'c'×64 com a nova 'd'×64 ainda não usada: folga de rede);
--   lembrança atual 'e'×64 com a anterior 'f'×64 já sem folga (a nova foi usada: a anterior é cópia);
--   lembrança atual '9'×64 parada há 31 dias (vencida).
INSERT INTO central_lembrancas (atual_hash, atual_pendente, anterior_hash, anterior_ate, tipo_aparelho, nome, vence_em, ultimo_ip, ultimo_nav, senha_em) VALUES
  (rx_central_sha(repeat('b', 64)), NULL, NULL, NULL, 'iPad', 'iPad · Safari', now() + interval '80 days', '10.0.0.1', 'iPad · Safari', now() - interval '1 hour'),
  (rx_central_sha(repeat('d', 64)), repeat('d', 64), rx_central_sha(repeat('c', 64)), now() + interval '20 hours', 'iPad', 'iPad · Safari', now() + interval '80 days', '10.0.0.1', 'iPad · Safari', now() - interval '1 hour'),
  (rx_central_sha(repeat('e', 64)), NULL, rx_central_sha(repeat('f', 64)), now(), 'iPad', 'iPad · Safari', now() + interval '80 days', '10.0.0.1', 'iPad · Safari', now() - interval '1 hour');
INSERT INTO central_lembrancas (atual_hash, tipo_aparelho, nome, vence_em, ultimo_uso_em, ultimo_ip, ultimo_nav)
VALUES (rx_central_sha(repeat('9', 64)), 'iPad', 'iPad · Safari', now() + interval '50 days', now() - interval '31 days', '10.0.0.1', 'iPad · Safari');
