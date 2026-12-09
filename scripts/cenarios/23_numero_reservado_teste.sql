-- Teste do sql/161 (DEC-314: o número do Jean e o da Maria nunca viram o WhatsApp de uma clínica), num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no
-- fim; só números e clínicas inventados.
-- Confere: rx_numero_reservado (com e sem o 55, com e sem o 9, a lista separada por vírgula, com máscara; sem a linha, nada é
-- reservado); rx_golive_numero_reservado (true e um aviso só por dia, sem o número no texto; número comum, false e sem
-- aviso); o gatilho (não grava o número reservado, sem erro, e recusa ligar uma clínica com ele; o cadastro antigo com o número segue
-- podendo ser atualizado no resto e desligado).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/23_numero_reservado_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.recusa(p_sql text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN false; EXCEPTION WHEN check_violation THEN RETURN true; END $$;

DELETE FROM config_segredos WHERE nome = 'numeros_reservados';
SELECT pg_temp.ok(NOT rx_numero_reservado('5548911112222'), 'sem a linha, nenhum número é reservado');
INSERT INTO config_segredos (nome, valor) VALUES ('numeros_reservados', '5548911112222, 48 3333-4444');
SELECT pg_temp.ok(rx_numero_reservado('5548911112222'), 'com o 55');
SELECT pg_temp.ok(rx_numero_reservado('(48) 91111-2222'), 'sem o 55, com máscara');
SELECT pg_temp.ok(rx_numero_reservado('554811112222'), 'sem o 9');
SELECT pg_temp.ok(rx_numero_reservado('4833334444'), 'o segundo da lista');
SELECT pg_temp.ok(NOT rx_numero_reservado('5548911113333'), 'outro número não é reservado');
SELECT pg_temp.ok(NOT rx_numero_reservado(''), 'vazio não é reservado');
SELECT pg_temp.ok(NOT rx_numero_reservado(NULL), 'nulo não é reservado');

DELETE FROM cadastro WHERE cliente_id IN ('nr-pre', 'nr-velha');
DELETE FROM central_avisos WHERE cliente_id IN ('nr-pre', 'nr-velha');
INSERT INTO cadastro (cliente_id, ativo, status, nome_exibicao, numero_whatsapp)
VALUES ('nr-pre', 'NAO', 'Em implantação', 'Clínica Pré', '5548955556666');

SELECT pg_temp.ok(rx_golive_numero_reservado('nr-pre', '5548911112222'), 'go-live com o número reservado: true');
SELECT pg_temp.ok(rx_golive_numero_reservado('nr-pre', '5548911112222'), 'de novo no ciclo seguinte: true');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE cliente_id = 'nr-pre' AND tipo = 'numero_reservado') = 1, 'um aviso só por dia');
SELECT pg_temp.ok((SELECT bool_and(texto NOT LIKE '%1111%' AND texto NOT LIKE '%2222%') FROM central_avisos WHERE cliente_id = 'nr-pre'), 'o aviso não leva o número');
SELECT pg_temp.ok(NOT rx_golive_numero_reservado('nr-pre', '5548955556666'), 'go-live com o número da clínica: false');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE cliente_id = 'nr-pre') = 1, 'sem aviso novo para o número comum');

UPDATE cadastro SET numero_whatsapp = '5548911112222', nome_exibicao = 'Clínica Pré 2' WHERE cliente_id = 'nr-pre';
SELECT pg_temp.ok((SELECT numero_whatsapp = '5548955556666' AND nome_exibicao = 'Clínica Pré 2' FROM cadastro WHERE cliente_id = 'nr-pre'), 'o número reservado não é gravado (fica o de antes), sem erro e com o resto gravado');
SELECT rx_tabela_atualizar('cadastro', 'cliente_id', '{"cliente_id":"nr-pre","numero_whatsapp":"48911112222","servicos":"Dermatologia"}'::jsonb);
SELECT pg_temp.ok((SELECT numero_whatsapp = '5548955556666' AND servicos = 'Dermatologia' FROM cadastro WHERE cliente_id = 'nr-pre'), 'nem pelo rx_tabela_atualizar (o "Sobre a clínica" e o 22 não caem)');
SELECT pg_temp.ok(pg_temp.recusa($q$SELECT rx_tabela_atualizar('cadastro', 'cliente_id', '{"cliente_id":"nr-pre","numero_whatsapp":"48911112222","ativo":"SIM"}'::jsonb)$q$) IS FALSE, 'ligar junto com o número reservado não dá erro');
SELECT pg_temp.ok((SELECT numero_whatsapp = '5548955556666' AND ativo = 'SIM' FROM cadastro WHERE cliente_id = 'nr-pre'), 'ligar junto com o número reservado liga com o número de antes');
UPDATE cadastro SET ativo = 'NAO' WHERE cliente_id = 'nr-pre';
INSERT INTO cadastro (cliente_id, ativo, numero_whatsapp) VALUES ('nr-nova', 'NAO', '554833334444');
SELECT pg_temp.ok((SELECT numero_whatsapp FROM cadastro WHERE cliente_id = 'nr-nova') = '', 'na clínica nova, o número reservado fica vazio');
UPDATE cadastro SET numero_whatsapp = '5548977778888', ativo = 'SIM', status = 'Ativo' WHERE cliente_id = 'nr-pre';
SELECT pg_temp.ok((SELECT ativo FROM cadastro WHERE cliente_id = 'nr-pre') = 'SIM', 'o número comum vai ao ar');

-- O cadastro antigo que já tinha um número reservado (de antes da trava): não liga, mas o resto muda e ele pode ser desligado.
ALTER TABLE cadastro DISABLE TRIGGER cadastro_numero_reservado;
INSERT INTO cadastro (cliente_id, ativo, status, nome_exibicao, numero_whatsapp) VALUES ('nr-velha', 'NAO', 'Suspenso', 'Clínica Velha', '5548911112222');
ALTER TABLE cadastro ENABLE TRIGGER cadastro_numero_reservado;
SELECT pg_temp.ok(pg_temp.recusa($q$UPDATE cadastro SET ativo = 'SIM' WHERE cliente_id = 'nr-velha'$q$), 'a clínica com o número reservado não liga');
UPDATE cadastro SET nome_exibicao = 'Clínica Velha 2', ativo = 'NAO' WHERE cliente_id = 'nr-velha';
SELECT pg_temp.ok((SELECT nome_exibicao FROM cadastro WHERE cliente_id = 'nr-velha') = 'Clínica Velha 2', 'o resto do cadastro antigo muda');
UPDATE cadastro SET numero_whatsapp = '' WHERE cliente_id = 'nr-velha';
SELECT pg_temp.ok((SELECT numero_whatsapp FROM cadastro WHERE cliente_id = 'nr-velha') = '', 'o número reservado pode ser tirado');

ROLLBACK;
