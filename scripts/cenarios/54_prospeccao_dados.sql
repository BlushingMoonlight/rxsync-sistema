-- Dados de teste da prospecção (sql/031: workflows 04 e 54) para o banco LOCAL do simulador. Nunca rodar na produção.
-- Rode depois de 04_central_dados.sql (sessão 1111…) e 04_clientes_dados.sql (clínicas). Liga no banco LOCAL as chaves
-- da prospecção (na produção começam desligadas) e cria:
--   duas clínicas com WhatsApp na mesma Evolution: CLI-TESTE-ESS (instância "cliteste1") e CLI-TESTE-GES (instância
--   "prospec-02", nome que a prospecção precisa pular);
--   o número prospec-01 (conectado, com token e segredo de teste) e o prospec-05 (aguardando o QR);
--   o público PB-0901 (a busca: dentista em Curitiba; sql/036) e a campanha CMP-0901 (rascunho) com o conjunto CJ-0901
--   (ativo, usa o prospec-01 e o público PB-0901) e o anúncio AN-0901;
--   pedidos ao 54: 9001 (QR do prospec-01, novo), 9002 (vencido), 9003 (já pego), 9004 (criar o prospec-05, com segredo).
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('tela_prospeccao', 'editar_prospeccao', 'editar_numeros_prospeccao');
UPDATE cadastro SET instancia_evolution = 'cliteste1' WHERE cliente_id = 'CLI-TESTE-ESS';
UPDATE cadastro SET instancia_evolution = 'prospec-02' WHERE cliente_id = 'CLI-TESTE-GES';
INSERT INTO prosp_numeros (id, instancia, nome, situacao, aquecimento_inicio, ligado) VALUES
  (1, 'prospec-01', 'Prospecção 1', 'conectado', (now() AT TIME ZONE 'America/Sao_Paulo')::date - 10, true),
  (5, 'prospec-05', 'Prospecção 5', 'aguardando_qr', NULL, false);
INSERT INTO prosp_numeros_segredos (numero_id, token, webhook_segredo_hash) VALUES (1, 'tokenteste01abcdef', rx_central_sha('segredo-teste'));
INSERT INTO prosp_campanhas (id, nome, situacao) VALUES ('CMP-0901', 'Odonto Teste', 'rascunho');
INSERT INTO prosp_versoes (tipo, objeto_id, versao, config) VALUES ('campanha', 'CMP-0901', 1,
  (rx_prosp_validar('campanha', '{"marca": "RXSync", "produto": "Assistente virtual que atende pacientes no WhatsApp e marca consultas."}')->'config'));
INSERT INTO prosp_publicos (id, nome) VALUES ('PB-0901', 'Dentistas Curitiba');
INSERT INTO prosp_versoes (tipo, objeto_id, versao, config) VALUES ('publico', 'PB-0901', 1,
  (rx_prosp_validar('publico', '{"busca": {"termos": ["dentista"], "lugares": ["Curitiba"]}}')->'config'));
INSERT INTO prosp_conjuntos (id, campanha_id, nome, situacao, numero_id) VALUES ('CJ-0901', 'CMP-0901', 'Curitiba teste', 'ativo', 1);
INSERT INTO prosp_versoes (tipo, objeto_id, versao, config) VALUES ('conjunto', 'CJ-0901', 1,
  (rx_prosp_validar('conjunto', '{"publicos": ["PB-0901"]}')->'config'));
INSERT INTO prosp_anuncios (id, conjunto_id, nome, situacao) VALUES ('AN-0901', 'CJ-0901', 'A · Teste', 'rascunho');
INSERT INTO prosp_versoes (tipo, objeto_id, versao, config) VALUES ('anuncio', 'AN-0901', 1,
  (rx_prosp_validar('anuncio', '{"abordagem": "Oi! Aqui é a assistente virtual da {marca}. Vi a {nome} no Google Maps. Posso te contar como funciona?"}', '{"marca": "RXSync"}')->'config'));
INSERT INTO prosp_numeros_pedidos (id, numero_id, acao, criado_em, pego_em, segredo) VALUES
  (9001, 1, 'qr', now() - interval '30 seconds', NULL, NULL),
  (9002, 1, 'qr', now() - interval '5 minutes', NULL, NULL),
  (9003, 1, 'qr', now() - interval '30 seconds', now() - interval '20 seconds', NULL),
  (9004, 5, 'criar', now() - interval '30 seconds', NULL, repeat('ab', 24));
-- Os ids fixos acima não avançam os contadores: avança aqui (senão o próximo número criado tentaria o id 1).
SELECT setval('prosp_numeros_id_seq', 5), setval('prosp_numeros_pedidos_id_seq', 9004);
