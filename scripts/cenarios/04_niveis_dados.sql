-- Cenários dos níveis de confirmação (sql/030, DEC-066). Rode depois de 04_central_dados.sql e 04_clientes_dados.sql.
-- Uma chave da API de teste (id 9001) da CLI-TESTE-GES, para o "revogar" de nível 3, e a edição de chaves da API ligada.
DELETE FROM api_chaves WHERE id = 9001;
INSERT INTO api_chaves (id, cliente_id, prefixo, hash, nome) VALUES (9001, 'CLI-TESTE-GES', 'rx_teste01', 'hash-de-teste-9001', 'Chave de teste');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_chaves_api';
