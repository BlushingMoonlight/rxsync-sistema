-- Dados de teste das demonstrações por link (sql/056, workflow 43) para o banco LOCAL do simulador. Nunca rodar na produção.
-- Chaves ligadas (tela, edições e links; a demo_politica_v17 também, como depois do SQL que a liga).
-- DEM-901 ACDEFGHJKMNPQRTU: ativo, nunca aberto. DEM-902 VWXY3479ACDEFGHJ: desativado. DEM-903 KMNPQRTUVWXY3479: venceu ontem.
-- DEM-904 CDEFGHJKMNPQRTUV: já aberto, com uma visita (sessão "a…a"), eventos, escopo e um "Quero conversar" de 1 hora atrás (último acesso há 2 dias).
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('tela_demonstracoes', 'editar_demonstracoes', 'demo_links', 'demo_politica_v17');
INSERT INTO demonstracoes (id, codigo, clinica, tratamento, medico, especialidade, cidade, cor, anotacao, valida_ate, ativa, desativada_em,
                           primeiro_acesso, ultimo_acesso, visitas, avisou_abriu_em, avisou_conversar_em) VALUES
  (901, 'ACDEFGHJKMNPQRTU', 'Clínica Vida Leve', 'Dra.', 'Helena Prado', 'Endocrinologia', 'Curitiba', 'verde', 'Indicada pelo congresso', rx_central_hoje() + 60, true, NULL, NULL, NULL, 0, NULL, NULL),
  (902, 'VWXY3479ACDEFGHJ', 'Clínica Desativada', 'Dr.', 'Paulo Reis', 'Nutrologia', '', 'azul', '', rx_central_hoje() + 30, false, now(), NULL, NULL, 0, NULL, NULL),
  (903, 'KMNPQRTUVWXY3479', 'Clínica Vencida', 'Dr.', 'Rui Lopes', 'Clínica geral', '', 'vinho', '', rx_central_hoje() - 1, true, NULL, NULL, NULL, 0, NULL, NULL),
  (904, 'CDEFGHJKMNPQRTUV', 'Instituto Bem Estar', 'Dr.', 'Marcos Lima', 'Medicina esportiva', 'Recife', 'petroleo', '', rx_central_hoje() + 10, true, NULL,
   now() - interval '2 days', now() - interval '2 days', 1, now() - interval '2 days', now() - interval '1 hour');
SELECT setval(pg_get_serial_sequence('demonstracoes', 'id'), 1000);
INSERT INTO demonstracao_visitas (id, demonstracao_id, aparelho, sessao, inicio, fim, eventos, tipo_aparelho, navegador, ip_hash) VALUES
  (9001, 904, 'bbbbbbbbbbbbbbbbbbbb', 'aaaaaaaaaaaaaaaaaaaa', now() - interval '2 days', now() - interval '2 days' + interval '7 minutes', 3, 'celular', 'Safari', md5('10.0.0.9:rxsync-demo'));
SELECT setval(pg_get_serial_sequence('demonstracao_visitas', 'id'), 10000);
INSERT INTO demonstracao_eventos (visita_id, quando, pagina, tela, acao, detalhe) VALUES
  (9001, now() - interval '2 days', 'app', 'picadinha', 'abriu-tela', '{}'),
  (9001, now() - interval '2 days' + interval '90 seconds', 'app', 'picadinha', 'saiu-tela', '{"s": 90}'),
  (9001, now() - interval '2 days' + interval '2 minutes', 'app', 'chat-ia', 'pergunta', '{"chat": "ia", "texto": "Como funciona o lembrete?"}');
INSERT INTO demonstracao_escopo (demonstracao_id, item, escolha, nota, aparelho) VALUES
  (904, 1, 'quero', '', 'bbbbbbbbbbbbbbbbbbbb'), (904, 5, 'duvida', 'Funciona no Android?', 'bbbbbbbbbbbbbbbbbbbb');
INSERT INTO demonstracao_envios (demonstracao_id, tipo, quando, aparelho, conteudo) VALUES
  (904, 'conversar', now() - interval '1 hour', 'bbbbbbbbbbbbbbbbbbbb', '{"texto": "Pode me chamar à tarde"}');
