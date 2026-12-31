-- Teste do sql/076 (S2 da #203): as perguntas frequentes editáveis pelo painel, num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita.
-- Confere: a lista traz só as perguntas da clínica (marcador onb-<clínica>-), sem as vazias, e conta as antigas presas às
-- caixas; salvar troca o texto, apaga a que saiu (vazia e desligada), cria a nova (reaproveitando a linha vazia ou com o
-- próximo marcador; ligada na caixa depois do go-live); recusa id de outra clínica, mais de 20, textos longos, vazios e
-- repetidos, sem mudar nada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/24_faq_painel_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

INSERT INTO cadastro (cliente_id, status, ativo, nome_exibicao, inbox_id) VALUES ('fq-a', 'Ativo', 'SIM', 'Clínica A', '501'), ('fq-b', 'Em teste', 'SIM', 'Clínica B', '');
INSERT INTO faq (categoria, inbox_id, ativo, pergunta, resposta) VALUES
  ('onb-fq-a-1', '501', 'SIM', 'Atende convênio?', 'Sim, Unimed.'),
  ('onb-fq-a-2', '501', 'SIM', 'Tem estacionamento?', 'Sim, na frente.'),
  ('onb-fq-a-3', '501', 'NAO', '', ''),
  ('antiga', '501', 'SIM', 'Pergunta antiga', 'Resposta antiga'),
  ('onb-fq-b-1', '', 'NAO', 'Atende sábado?', 'Não.');

SELECT pg_temp.ok((rx_faq_painel('fq-a') -> 'itens')::jsonb @> '[{"pergunta": "Atende convênio?"}, {"pergunta": "Tem estacionamento?"}]'
  AND json_array_length(rx_faq_painel('fq-a') -> 'itens') = 2, 'a lista traz as 2 perguntas da clínica, sem a vazia');
SELECT pg_temp.ok((rx_faq_painel('fq-a') ->> 'antigas')::int = 1, 'conta 1 pergunta antiga presa à caixa');
SELECT pg_temp.ok(json_array_length(rx_faq_painel('fq-b') -> 'itens') = 1 AND (rx_faq_painel('fq-b') ->> 'antigas')::int = 0, 'outra clínica: só a dela');

-- salvar: muda a 1, tira a 2, cria duas novas
SELECT pg_temp.ok((rx_faq_salvar('fq-a', jsonb_build_array(
    jsonb_build_object('id', (SELECT row_number FROM faq WHERE categoria = 'onb-fq-a-1'), 'pergunta', 'Atende   convênio?', 'resposta', 'Sim, Unimed e Bradesco.'),
    jsonb_build_object('pergunta', 'Faz exame no local?', 'resposta', 'Sim.'),
    jsonb_build_object('pergunta', 'Aceita cartão?', 'resposta', 'Sim, débito e crédito.'))) ->> 'ok')::boolean, 'salva a lista');
SELECT pg_temp.ok((SELECT resposta FROM faq WHERE categoria = 'onb-fq-a-1') = 'Sim, Unimed e Bradesco.' AND (SELECT pergunta FROM faq WHERE categoria = 'onb-fq-a-1') = 'Atende convênio?', 'troca o texto (sem espaços a mais na pergunta)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM faq WHERE pergunta = 'Tem estacionamento?'), 'a que saiu da lista some');
SELECT pg_temp.ok((SELECT count(*) FROM faq WHERE categoria IN ('onb-fq-a-2', 'onb-fq-a-3') AND pergunta IN ('Faz exame no local?', 'Aceita cartão?') AND ativo = 'SIM' AND inbox_id = '501') = 2
  AND NOT EXISTS (SELECT 1 FROM faq WHERE categoria = 'onb-fq-a-4'), 'as novas reaproveitam as linhas vazias, ligadas na caixa (depois do go-live)');
SELECT pg_temp.ok((rx_faq_salvar('fq-a', (SELECT jsonb_agg(jsonb_build_object('id', row_number, 'pergunta', pergunta, 'resposta', resposta)) FROM faq WHERE categoria LIKE 'onb-fq-a-%' AND pergunta <> '')
  || '[{"pergunta": "Tem wi-fi?", "resposta": "Sim."}]'::jsonb) ->> 'ok')::boolean, 'salva com uma a mais');
SELECT pg_temp.ok((SELECT count(*) FROM faq WHERE categoria = 'onb-fq-a-4' AND ativo = 'SIM' AND inbox_id = '501' AND pergunta = 'Tem wi-fi?') = 1, 'sem linha vazia, a nova entra com o próximo marcador');
SELECT pg_temp.ok(json_array_length(rx_faq_painel('fq-a') -> 'itens') = 4, 'a lista agora tem 4');
SELECT pg_temp.ok((SELECT resposta FROM faq WHERE categoria = 'antiga') = 'Resposta antiga', 'a antiga não muda');
-- antes do go-live, a nova entra desligada e sem caixa
SELECT pg_temp.ok((rx_faq_salvar('fq-b', '[{"pergunta": "Atende domingo?", "resposta": "Não."}]'::jsonb) ->> 'ok')::boolean, 'salva a outra clínica');
SELECT pg_temp.ok((SELECT ativo = 'NAO' AND inbox_id = '' FROM faq WHERE pergunta = 'Atende domingo?'), 'antes do go-live: a nova entra desligada (o 10 já usa pelo marcador)');

-- recusas: nada muda
SELECT pg_temp.ok(rx_faq_salvar('fq-b', jsonb_build_array(jsonb_build_object('id', (SELECT row_number FROM faq WHERE categoria = 'onb-fq-a-1'), 'pergunta', 'x', 'resposta', 'y'))) ->> 'mensagem' LIKE '%não é desta clínica%', 'id de outra clínica: recusa');
SELECT pg_temp.ok(rx_faq_salvar('fq-a', (SELECT jsonb_agg(jsonb_build_object('pergunta', 'P' || g, 'resposta', 'R')) FROM generate_series(1, 21) g)) ->> 'mensagem' = 'São até 20 perguntas.', 'mais de 20: recusa');
SELECT pg_temp.ok(rx_faq_salvar('fq-a', jsonb_build_array(jsonb_build_object('pergunta', repeat('a', 201), 'resposta', 'R'))) ->> 'mensagem' LIKE '%200%', 'pergunta longa: recusa');
SELECT pg_temp.ok(rx_faq_salvar('fq-a', jsonb_build_array(jsonb_build_object('pergunta', 'P', 'resposta', repeat('a', 801)))) ->> 'mensagem' LIKE '%800%', 'resposta longa: recusa');
SELECT pg_temp.ok(rx_faq_salvar('fq-a', '[{"pergunta": "P", "resposta": " "}]'::jsonb) ->> 'mensagem' LIKE '%resposta%', 'sem resposta: recusa');
SELECT pg_temp.ok(rx_faq_salvar('fq-a', '[{"pergunta": "Igual", "resposta": "1"}, {"pergunta": "igual ", "resposta": "2"}]'::jsonb) ->> 'mensagem' LIKE '%repetidas%', 'repetidas: recusa');
SELECT pg_temp.ok(json_array_length(rx_faq_painel('fq-a') -> 'itens') = 4, 'depois das recusas, a lista continua com 4');
SELECT pg_temp.ok((rx_faq_salvar('fq-a', '[]'::jsonb) ->> 'ok')::boolean, 'salva a lista vazia');
SELECT pg_temp.ok(json_array_length(rx_faq_painel('fq-a') -> 'itens') = 0
  AND NOT EXISTS (SELECT 1 FROM faq WHERE categoria LIKE 'onb-fq-a-%' AND (pergunta <> '' OR resposta <> '' OR ativo <> 'NAO')), 'lista vazia: todas vazias e desligadas');
SELECT pg_temp.ok(rx_faq_salvar('nao-existe', '[]'::jsonb) ->> 'ok' = 'false', 'clínica que não existe: recusa');

ROLLBACK;
