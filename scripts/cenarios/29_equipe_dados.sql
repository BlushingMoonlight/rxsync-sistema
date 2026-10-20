-- Dados dos cenários da equipe e da exclusão da conta (sql/051, DEC-114 e DEC-115), por cima do 29_painel_dados.sql.
--   CLI-PNL-A (no ar, Essencial): o dono (sessão abab…) e uma pessoa da equipe com senha (sec@clinica-a.test, sessão
--     5e5e…); um convite em aberto (nova@clinica-a.test, sem senha, código de criar a senha pedido: desafio 7b7b…,
--     código 222222).
--   Exclusão: uma clínica por caso, cada uma com o dono e uma sessão, e um pedido de exclusão em aberto com o link
--     conhecido (só o SHA-256 vai ao banco):
--     CLI-EXC-M mensal no ar (sessão e1e1…, link a1a1…; e um link vencido a6a6…);
--     CLI-EXC-A anual no ar (sessão e2e2…, link a2a2…);
--     CLI-EXC-S contratado sem go-live, aceite há 3 dias, assinatura sub_exc_s no Asaas (sessão e3e3…, link a3a3…);
--     CLI-EXC-T teste grátis no ar, pagamento do teste gerado (sub_exc_t e pay_exc_t) (sessão e4e4…, link a4a4…);
--     CLI-EXC-I clínica interna (sessão e5e5…, link a5a5…).
INSERT INTO painel_usuarios (cliente_id, email, papel, senha_hash, senha_em, convidado_por)
  SELECT 'CLI-PNL-A', 'sec@clinica-a.test', 'equipe', crypt('senha-da-sec-123', gen_salt('bf', 4)), now() - interval '2 days', id FROM painel_usuarios WHERE email = 'dono@clinica-a.test';
INSERT INTO painel_usuarios (cliente_id, email, papel, convidado_por)
  SELECT 'CLI-PNL-A', 'nova@clinica-a.test', 'equipe', id FROM painel_usuarios WHERE email = 'dono@clinica-a.test';
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
  SELECT rx_central_sha(repeat('5e', 32)), id, cliente_id, now() + interval '8 hours', 'codigo' FROM painel_usuarios WHERE email = 'sec@clinica-a.test';
INSERT INTO painel_desafios (hash, finalidade, usuario_id, codigo_hash, expira_em)
  SELECT rx_central_sha(repeat('7b', 24)), 'senha', id, crypt('222222', gen_salt('bf', 4)), now() + interval '10 minutes' FROM painel_usuarios WHERE email = 'nova@clinica-a.test';

INSERT INTO cadastro (cliente_id, nome_exibicao, email, plano, status, ativo, token_autoedicao, data_golive, modalidade, _ciclo, data_aceite, asaas_assinatura_id, asaas_taxa_id, interna)
VALUES ('CLI-EXC-M', 'Clínica Mensal', 'mensal@exc.test', 'Essencial', 'Ativo', 'SIM', 'ExcMabcdefghijkmnopqrstuvwxy', '2026-09-01 10:00:00', 'contratado', 'mensal', '2026-08-25', 'sub_exc_m', '', ''),
       ('CLI-EXC-A', 'Clínica Anual', 'anual@exc.test', 'Gestao', 'Ativo', 'SIM', 'ExcAabcdefghijkmnopqrstuvwxy', '2026-09-01 10:00:00', 'contratado', 'anual', '2026-08-25', 'sub_exc_a', '', ''),
       ('CLI-EXC-S', 'Clínica Sem Go-live', 'semgolive@exc.test', 'Essencial', 'Em implantação', 'NAO', 'ExcSabcdefghijkmnopqrstuvwxy', '', 'contratado', 'mensal',
        to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date - 3, 'YYYY-MM-DD'), 'sub_exc_s', '', ''),
       ('CLI-EXC-T', 'Clínica Teste', 'teste@exc.test', 'Essencial', 'Ativo', 'SIM', 'ExcTabcdefghijkmnopqrstuvwxy', '2026-10-15 10:00:00', 'teste', 'mensal', '2026-10-10', 'sub_exc_t', 'pay_exc_t', ''),
       ('CLI-EXC-I', 'Clínica Interna', 'interna@exc.test', 'Gestao', 'Ativo', 'SIM', 'ExcIabcdefghijkmnopqrstuvwxy', '2026-09-01 10:00:00', 'contratado', 'mensal', '2026-08-25', '', '', 'SIM');
UPDATE cadastro SET trial_fim = '2026-10-22' WHERE cliente_id = 'CLI-EXC-T';
INSERT INTO painel_usuarios (cliente_id, email, papel, senha_hash, senha_em)
  SELECT c, e, 'dono', crypt('senha-certa-123', gen_salt('bf', 4)), now() - interval '5 days'
    FROM (VALUES ('CLI-EXC-M', 'mensal@exc.test'), ('CLI-EXC-A', 'anual@exc.test'), ('CLI-EXC-S', 'semgolive@exc.test'), ('CLI-EXC-T', 'teste@exc.test'), ('CLI-EXC-I', 'interna@exc.test')) v(c, e);
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
  SELECT rx_central_sha(repeat(s, 32)), u.id, u.cliente_id, now() + interval '8 hours', 'codigo'
    FROM (VALUES ('CLI-EXC-M', 'e1'), ('CLI-EXC-A', 'e2'), ('CLI-EXC-S', 'e3'), ('CLI-EXC-T', 'e4'), ('CLI-EXC-I', 'e5')) v(c, s) JOIN painel_usuarios u ON u.cliente_id = v.c;
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, pedido_ip, pedido_nav, expira_em, pedido_em)
  SELECT u.cliente_id, u.id, u.email, rx_central_sha(repeat(l, 32)), '10.0.0.1', 'iPad · Safari', now() + v.vale, now() + v.vale - interval '24 hours'
    FROM (VALUES ('CLI-EXC-M', 'a1', interval '20 hours'), ('CLI-EXC-A', 'a2', interval '20 hours'), ('CLI-EXC-S', 'a3', interval '20 hours'),
                 ('CLI-EXC-T', 'a4', interval '20 hours'), ('CLI-EXC-I', 'a5', interval '20 hours'), ('CLI-EXC-M', 'a6', interval '-1 hour')) v(c, l, vale)
    JOIN painel_usuarios u ON u.cliente_id = v.c;
