-- Teste do sql/081 (#225, itens 18, 21 e 23): o painel pronto no fim do onboarding, os médicos e tipos das listas e o
-- tour do painel. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve).
-- Tudo roda numa transação desfeita no fim.
-- Confere: a clínica nova sem token ganha o token e o dono (antes, "Criar a senha" não mandava e-mail); com a Agenda por
-- médico liberada (Gestão), cria os médicos e os tipos uma vez só (rodar de novo não repete); no Essencial, não cria; o
-- tour lê, marca, recomeça e recusa tela inválida; sem sessão, pede para entrar.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/22_onboarding_painel_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/29_painel_dados.sql
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

INSERT INTO cadastro (cliente_id, nome_exibicao, email, plano, status, ativo, token_autoedicao)
VALUES ('CLI-ONB-G', 'Clínica Onboarding G', 'g@onboarding.test', 'Gestão Inteligente', 'Em implantação', 'NAO', ''),
       ('CLI-ONB-E', 'Clínica Onboarding E', 'e@onboarding.test', 'Essencial', 'Em implantação', 'NAO', '');
CREATE TEMP TABLE r AS SELECT rx_onboarding_preparar('CLI-ONB-G',
  '{"tipos": [{"nome": "Primeira consulta", "duracao_min": 60, "valor": 350}, {"nome": "Retorno", "duracao_min": 30, "valor": null}],
    "profissionais": ["Dra. Ana", "Dr. Beto"]}'::jsonb) AS x;
SELECT pg_temp.ok((SELECT x->>'painel' FROM r) = 'true', 'o dono do painel foi criado');
SELECT pg_temp.ok((SELECT token_autoedicao ~ '^[A-Za-z0-9]{28}$' FROM cadastro WHERE cliente_id = 'CLI-ONB-G'), 'o token do painel nasceu no onboarding');
SELECT pg_temp.ok((SELECT count(*) FROM painel_usuarios WHERE cliente_id = 'CLI-ONB-G' AND papel = 'dono') = 1, 'um dono só');
SELECT pg_temp.ok((SELECT count(*) FROM medicos WHERE cliente_id = 'CLI-ONB-G') = 2, 'Gestão: os 2 médicos de "Quem atende"');
SELECT pg_temp.ok((SELECT count(*) FROM tipos_consulta WHERE cliente_id = 'CLI-ONB-G') = 4, 'Gestão: os 2 tipos para cada médico');
SELECT pg_temp.ok((SELECT valor FROM tipos_consulta WHERE cliente_id = 'CLI-ONB-G' AND nome = 'Primeira consulta' LIMIT 1) = 350, 'o valor do tipo');
SELECT pg_temp.ok((SELECT func_medicos FROM cadastro WHERE cliente_id = 'CLI-ONB-G') = 'SIM', 'a Agenda por médico fica ligada');
SELECT rx_onboarding_preparar('CLI-ONB-G', '{"tipos": [{"nome": "Primeira consulta", "duracao_min": 60}], "profissionais": ["Dra. Ana"]}');
SELECT pg_temp.ok((SELECT count(*) FROM tipos_consulta WHERE cliente_id = 'CLI-ONB-G') = 4 AND (SELECT count(*) FROM medicos WHERE cliente_id = 'CLI-ONB-G') = 2, 'rodar de novo não repete');
SELECT rx_onboarding_preparar('CLI-ONB-E', '{"tipos": [{"nome": "Consulta", "duracao_min": 40, "valor": 200}]}');
SELECT pg_temp.ok((SELECT count(*) FROM medicos WHERE cliente_id = 'CLI-ONB-E') = 0, 'Essencial: nenhum médico criado');
SELECT pg_temp.ok((SELECT token_autoedicao <> '' FROM cadastro WHERE cliente_id = 'CLI-ONB-E'), 'Essencial: o painel também fica pronto');
-- o tour
SELECT pg_temp.ok((rx_painel_tour('tour_ler', repeat('ab', 32), '{}') -> 'resposta' ->> 'tour') = '{}', 'tour: começa vazio');
SELECT pg_temp.ok((rx_painel_tour('tour_marcar', repeat('ab', 32), '{"tela": "hoje", "estado": "visto"}') -> 'resposta' -> 'tour' ->> 'hoje') = 'visto', 'tour: marca uma tela');
SELECT pg_temp.ok((rx_painel_tour('tour_marcar', repeat('ab', 32), '{"tela": "<x>", "estado": "visto"}') -> 'resposta' ->> 'ok') = 'false', 'tour: tela inválida é recusada');
SELECT pg_temp.ok((rx_painel_tour('tour_marcar', repeat('ab', 32), '{"tela": "*", "estado": "rever"}') -> 'resposta' ->> 'tour') = '{}', 'tour: "Rever o tour" recomeça');
SELECT pg_temp.ok((rx_painel_tour('tour_ler', repeat('00', 32), '{}') -> 'resposta' ->> 'sair') = 'true', 'tour: sem sessão, pede para entrar');
ROLLBACK;
