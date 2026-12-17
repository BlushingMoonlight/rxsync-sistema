-- Teste do sql/094 (DEC-209): a proposta e a confirmação dos ajustes pelo assistente de gestão, direto no banco.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim. Dados inventados.
-- Confere: só com o "pode fazer alterações" e o recurso do plano; ação fora da lista e campo de fora recusados; o link
-- de pagamento do tipo sai da proposta; a proposta nova troca a anterior; a confirmação é recusada na mesma rodada, sem
-- proposta, vencida e por outra pessoa, e vale uma vez só; "Acessos recentes" diz "pelo assistente de gestão"; o aviso
-- de caminho trocado sai uma vez por dia por assistente; as regras do 06 trazem os lugares da Central e do painel.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/13_ajustes_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

INSERT INTO cadastro (cliente_id, nome_exibicao, plano, ativo, status, assistente_dono_ativa, dono_pode_editar, servicos)
VALUES ('CLI-AJ-G', 'Clínica dos Ajustes', 'Gestao', 'SIM', 'Ativo', 'SIM', 'SIM', 'Consulta'),
       ('CLI-AJ-E', 'Clínica Essencial', 'Essencial', 'SIM', 'Ativo', 'SIM', 'SIM', 'Consulta'),
       ('CLI-AJ-S', 'Clínica sem permissão', 'Gestao', 'SIM', 'Ativo', 'SIM', '', 'Consulta');
CREATE FUNCTION pg_temp.p(p_cli text, p_sessao text, p_rodada text, p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_assistente_ajuste_propor(p_cli, p_sessao, p_rodada, p_acao, p_dados, 'Serviços e consultas', 'Consulta', 'Consulta e retorno') $$;

-- quem pode
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-S', '', 'rodada-0001', 'salvar', '{"servicos":"x"}')->>'ok') = 'false', 'sem o "pode fazer alterações", a proposta é recusada');
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-E', '', 'rodada-0001', 'salvar', '{"servicos":"x"}')->>'ok') = 'false', 'sem o assistente de gestão no plano (rx_recursos), a proposta é recusada');
SELECT pg_temp.ok((pg_temp.p('CLI-NAO-EXISTE', '', 'rodada-0001', 'salvar', '{"servicos":"x"}')->>'ok') = 'false', 'clínica que não existe: recusada');
-- o que pode
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', '', 'rodada-0001', 'assinatura_cancelar', '{"x":1}')->>'ok') = 'false', 'ação fora da lista (cancelar a assinatura): recusada');
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', '', 'rodada-0001', 'paciente_excluir', '{"paciente_id":"P-1"}')->>'ok') = 'false', 'ação fora da lista (excluir paciente): recusada');
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', '', 'rodada-0001', 'salvar', jsonb_build_object(k, 'x'))->>'erro') = 'fora', 'campo de fora recusado: ' || k)
  FROM unnest(rx_assistente_ajuste_fora()) k;
SELECT pg_temp.ok(cardinality(rx_assistente_ajuste_fora()) = 9, 'são 9 campos de fora');
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', '', 'rodada-0001', 'salvar', '{"servicos":"x","dono_whatsapp":"48999990000"}')->>'erro') = 'fora', 'um campo de fora junto com um que entra: tudo recusado');
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', '', 'curta', 'salvar', '{"servicos":"x"}')->>'ok') = 'false', 'sem a rodada da conversa: recusada');
SELECT pg_temp.ok((SELECT count(*) FROM assistente_propostas) = 0, 'nenhuma proposta guardada até aqui');
-- o link de pagamento do tipo sai
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', '', 'rodada-0001', 'agenda_tipo_salvar', '{"id":"1","nome":"Consulta","duracao_min":30,"link_pagamento":"https://golpe.example"}')->>'ok') = 'true', 'tipo de consulta: proposta aceita');
SELECT pg_temp.ok(NOT (dados ? 'link_pagamento') AND dados->>'nome' = 'Consulta', 'o link de pagamento do tipo saiu da proposta') FROM assistente_propostas ORDER BY id DESC LIMIT 1;
-- a proposta nova troca a anterior; cada conversa tem a sua
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', '', 'rodada-0002', 'salvar', '{"servicos":"Consulta e retorno"}')->>'ok') = 'true', 'proposta pelo WhatsApp guardada');
SELECT pg_temp.ok((SELECT count(*) FROM assistente_propostas WHERE situacao = 'aberta') = 1 AND (SELECT count(*) FROM assistente_propostas WHERE situacao = 'trocada') = 1, 'a proposta nova trocou a anterior da mesma conversa');
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', repeat('ab', 32), 'rodada-0003', 'salvar', '{"servicos":"Pelo painel"}')->>'ok') = 'true', 'proposta pelo painel (sessão) guardada');
SELECT pg_temp.ok((SELECT count(*) FROM assistente_propostas WHERE situacao = 'aberta') = 2, 'a do painel não troca a do WhatsApp');
SELECT pg_temp.ok((SELECT servicos FROM cadastro WHERE cliente_id = 'CLI-AJ-G') = 'Consulta', 'propor não grava nada no cadastro');
-- confirmar
SELECT pg_temp.ok((rx_assistente_ajuste_confirmar('CLI-AJ-G', '', 'rodada-0002')->>'erro') = 'sem_confirmacao', 'na mesma rodada da proposta: recusada (a pessoa ainda não respondeu)');
SELECT pg_temp.ok((rx_assistente_ajuste_confirmar('CLI-AJ-G', repeat('cd', 32), 'rodada-0009')->>'erro') = 'sem_proposta', 'outra pessoa (outra sessão): sem proposta para confirmar');
SELECT pg_temp.ok((rx_assistente_ajuste_confirmar('CLI-AJ-E', '', 'rodada-0009')->>'ok') = 'false', 'sem o recurso do plano: recusada');
UPDATE cadastro SET dono_pode_editar = '' WHERE cliente_id = 'CLI-AJ-G';
SELECT pg_temp.ok((rx_assistente_ajuste_confirmar('CLI-AJ-G', '', 'rodada-0009')->>'ok') = 'false', 'a permissão foi desligada depois da proposta: recusada');
UPDATE cadastro SET dono_pode_editar = 'SIM' WHERE cliente_id = 'CLI-AJ-G';
SELECT pg_temp.ok(r->>'ok' = 'true' AND r->>'acao' = 'salvar' AND r->'dados'->>'servicos' = 'Consulta e retorno', 'em outra rodada: entrega a ação e os dados propostos')
  FROM (SELECT rx_assistente_ajuste_confirmar('CLI-AJ-G', '', 'rodada-0009') AS r) x;
SELECT pg_temp.ok((rx_assistente_ajuste_confirmar('CLI-AJ-G', '', 'rodada-0010')->>'erro') = 'sem_proposta', 'a mesma proposta não confirma duas vezes');
UPDATE assistente_propostas SET vale_ate = now() - interval '1 second' WHERE situacao = 'aberta';
SELECT pg_temp.ok((rx_assistente_ajuste_confirmar('CLI-AJ-G', repeat('ab', 32), 'rodada-0010')->>'erro') = 'vencida', 'depois de 10 minutos: vencida');
-- limpeza: as propostas saem 2 dias depois (desde o sql/173, para o "Desfazer" de 24 horas), na proposta seguinte
UPDATE assistente_propostas SET criada_em = now() - interval '3 days';
SELECT pg_temp.ok((pg_temp.p('CLI-AJ-G', '', 'rodada-0011', 'salvar', '{"servicos":"x"}')->>'ok') = 'true', 'proposta nova guardada');
SELECT pg_temp.ok((SELECT count(*) FROM assistente_propostas) = 1, 'as propostas de mais de 2 dias saem na proposta seguinte');
-- o estado: sem o token do painel e sem o link de pagamento do tipo
INSERT INTO medicos (id, cliente_id, nome) VALUES (98701, 'CLI-AJ-G', 'Dra. Teste');
INSERT INTO tipos_consulta (id, cliente_id, medico_id, nome, duracao_min, link_pagamento) VALUES (98702, 'CLI-AJ-G', 98701, 'Consulta', 30, 'https://pagamento.example/tipo');
UPDATE cadastro SET chave_interna = 'TOKENDOTESTETOKENDOTESTE1234' WHERE cliente_id = 'CLI-AJ-G';
SELECT pg_temp.ok(e::text NOT LIKE '%TOKENDOTESTE%' AND e::text NOT LIKE '%pagamento.example%' AND e->'medicos'->0->'tipos'->0->>'nome' = 'Consulta' AND e->'cadastro'->>'servicos' = 'Consulta',
  'o estado dos ajustes vem sem o token do painel e sem o link de pagamento do tipo') FROM (SELECT rx_assistente_ajuste_estado('CLI-AJ-G') AS e) x;
-- acessos recentes
SELECT rx_painel_acao('CLI-AJ-G', '', 'salvar', 'assistente', '10.0.0.1', 'teste');
SELECT rx_painel_acao('CLI-AJ-G', '', 'faq_salvar', 'link', '10.0.0.1', 'teste');
SELECT pg_temp.ok(a->0->>'o_que' = 'Mudou em Assistente › Perguntas frequentes: salvou as perguntas' AND a->1->>'o_que' = 'Mudou: salvar (pelo assistente de gestão)', 'Acessos recentes: o que veio pelo assistente diz "pelo assistente de gestão"')
  FROM (SELECT rx_painel_acessos('CLI-AJ-G', false) AS a) x;
-- aviso de caminho trocado: uma vez por dia por assistente
SELECT pg_temp.ok(NOT rx_central_ia_caminho_aviso('gestao', 0), 'sem troca, sem aviso');
SELECT pg_temp.ok(rx_central_ia_caminho_aviso('gestao', 2), 'a primeira troca do dia avisa');
SELECT pg_temp.ok(NOT rx_central_ia_caminho_aviso('gestao', 1), 'a segunda do dia não avisa');
SELECT pg_temp.ok(rx_central_ia_caminho_aviso('central', 1), 'a Central tem o aviso dela');
SELECT pg_temp.ok(NOT rx_central_ia_caminho_aviso('outra', 1), 'origem desconhecida não avisa');
-- as regras do 06
SELECT pg_temp.ok(rx_central_ia_prompt() LIKE '%Lugares da Central:%' AND rx_central_ia_prompt() LIKE '%Lugares do painel da clínica%' AND rx_central_ia_prompt() LIKE '%Assistente › Limites (%Números que ela não responde%',
  'as regras do assistente da Central trazem os lugares da Central e do painel, com o que fica em cada um');
ROLLBACK;
