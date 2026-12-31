-- Teste do sql/122 (DEC-260): a saída para a Maria. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados
-- (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; as clínicas, os telefones e os
-- e-mails são inventados, e a chave é de teste.
-- Confere: desligado (maria_eventos vazia), nada entra na fila; ligado, o lead, o aceite, o pedido de demonstração e o
-- mini teste na 5ª mensagem viram um evento cada (um por tipo e código), com o envelope da seção 8.3; a clínica
-- interna não; sem a URL e a chave, o lote não devolve nada; com elas, devolve e reserva; o resultado 202 entrega e
-- apaga o corpo, o 409 vira erro, o 503 reenvia com espera; 7 dias depois, desiste.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/36_maria_saida_sql122_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao;
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave');
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';

-- Desligado.
INSERT INTO cadastro (cliente_id, status, email, telefone, representante_nome) VALUES ('CLI-M01', 'Lead sem aceite', 'm01@exemplo.com.br', '48900000021', 'Pessoa Um');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida), 'desligado: o lead não entra na fila');

-- Ligado.
UPDATE central_config SET valor = 'ficha.iniciada, ficha.concluida,mini_teste.concluido,formulario.enviado' WHERE chave = 'maria_eventos';
INSERT INTO cadastro (cliente_id, status, email, telefone, representante_nome, _nome_fantasia, plano, _ciclo, aceite_whatsapp, aceite_whatsapp_em, utm_campaign)
VALUES ('CLI-M02', 'Lead sem aceite', 'M02@exemplo.com.br', '(48) 90000-0022', 'Pessoa Dois', 'Clínica Dois', 'Essencial', 'mensal', 'SIM', '2026-12-05 10:00:00', 'frente-a');
INSERT INTO cadastro (cliente_id, status, email, telefone, interna) VALUES ('CLI-M03', 'Lead sem aceite', 'm03@exemplo.com.br', '48900000023', 'sim');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM maria_saida WHERE tipo = 'ficha.iniciada'), 'ligado: o lead novo vira ficha.iniciada; o interno não');
SELECT pg_temp.ok((SELECT corpo->'pessoa'->>'telefone' = '5548900000022' AND corpo->'pessoa'->>'email' = 'm02@exemplo.com.br' AND corpo->'empresa'->>'nome' = 'Clínica Dois'
                     AND (corpo->'consentimento'->>'whatsapp')::boolean AND corpo->'consentimento'->>'marcado_em' = '2026-12-05T10:00:00-03:00'
                     AND corpo->'origem'->>'utm_campaign' = 'frente-a' AND corpo->'dados'->>'ciclo' = 'mensal' AND corpo->>'evento_id' = evento_id::text
                     AND corpo->>'versao' = '1' AND corpo->>'ref_externa' = 'CLI-M02' AND NOT corpo ? 'marca'
                   FROM maria_saida WHERE ref_externa = 'CLI-M02'), 'o envelope: telefone com 55, e-mail, empresa, consentimento, campanha, o id igual, sem a marca');
UPDATE cadastro SET status = 'Teste', data_aceite = '2026-12-05 10:05:00' WHERE cliente_id = 'CLI-M02';
UPDATE cadastro SET observacoes = 'x', data_aceite = '2026-12-05 10:05:00' WHERE cliente_id = 'CLI-M02';
SELECT pg_temp.ok((SELECT count(*) = 1 FROM maria_saida WHERE tipo = 'ficha.concluida' AND ref_externa = 'CLI-M02' AND corpo->'dados'->>'status' = 'Teste'), 'o aceite vira ficha.concluida, uma vez só');

INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, sistema_atual) VALUES ('Pessoa Três', 'Clínica Três', 'm04@exemplo.com.br', '48900000024', 'Feegow');
SELECT pg_temp.ok((SELECT corpo->'dados'->>'formulario' = 'demonstracao' AND corpo->'dados'->>'mensagem' LIKE '%Feegow' AND NOT (corpo->'dados' ? 'sistema_atual')
                   FROM maria_saida WHERE tipo = 'formulario.enviado'), 'o pedido de demonstração vira formulario.enviado, só com os campos do plano');

INSERT INTO mini_teste (telefone, clinica, especialidade) VALUES ('5548900000025', 'Clínica Quatro', 'pediatria');
UPDATE mini_teste SET n_msgs = 4 WHERE telefone = '5548900000025';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida WHERE tipo = 'mini_teste.concluido'), 'o mini teste na 4ª mensagem ainda não conta');
UPDATE mini_teste SET n_msgs = 5 WHERE telefone = '5548900000025';
SELECT pg_temp.ok((SELECT count(*) = 1 FROM maria_saida WHERE tipo = 'mini_teste.concluido' AND corpo->'dados'->>'especialidade' = 'pediatria'), 'na 5ª mensagem, mini_teste.concluido');
INSERT INTO mini_teste (telefone, clinica, especialidade, n_msgs, criado_em, atualizado_em) VALUES ('5548900000026', 'Clínica Cinco', 'cardiologia', 2, now() - interval '40 minutes', now() - interval '31 minutes');

-- O lote, sem e com a chave.
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_maria_saida_lote(20)), 'sem a URL e a chave, o lote não devolve nada');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM maria_saida WHERE tipo = 'mini_teste.concluido'), 'o mini teste parado há 30 minutos entra na fila (sql/247)');
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test/'), ('maria_eventos_chave', repeat('k', 40));
CREATE TEMP TABLE lote AS SELECT * FROM rx_maria_saida_lote(20);
SELECT pg_temp.ok((SELECT count(*) = 5 AND bool_and(url = 'https://maria.exemplo.test/webhook/api/v1/eventos') FROM lote), 'com a chave, o lote devolve os 5, com o endereço dos eventos');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_maria_saida_lote(20)), 'os devolvidos ficam reservados');

-- O resultado.
SELECT pg_temp.ok(rx_maria_saida_resultado((SELECT evento_id FROM lote WHERE tipo = 'ficha.iniciada'), 202, true) = 'entregue', '202 = entregue');
SELECT pg_temp.ok((SELECT corpo IS NULL AND fim_em IS NOT NULL FROM maria_saida WHERE tipo = 'ficha.iniciada'), 'entregue: o corpo sai');
SELECT pg_temp.ok(rx_maria_saida_resultado((SELECT evento_id FROM lote WHERE tipo = 'ficha.concluida'), 409, false) = 'erro', '409 = erro, sem tentar de novo');
SELECT pg_temp.ok(rx_maria_saida_resultado((SELECT evento_id FROM lote WHERE tipo = 'formulario.enviado'), 503, false) = 'reenviar', '503 = reenviar');
SELECT pg_temp.ok((SELECT corpo IS NOT NULL AND tentativas = 1 AND proxima_em > now() AND proxima_em <= now() + interval '2 minutes' FROM maria_saida WHERE tipo = 'formulario.enviado'), 'reenviar: o corpo fica e a próxima é em 1 minuto');
UPDATE maria_saida SET criado_em = now() - interval '8 days' WHERE tipo = 'formulario.enviado';
SELECT pg_temp.ok(rx_maria_saida_resultado((SELECT evento_id FROM lote WHERE tipo = 'formulario.enviado'), 0, false) = 'desistiu', 'sem resposta depois de 7 dias = desistiu');
SELECT pg_temp.ok(rx_maria_saida_resultado((SELECT evento_id FROM lote WHERE tipo = 'formulario.enviado'), 202, true) = 'ignorado', 'o que já terminou não muda');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida WHERE estado <> 'pendente' AND corpo IS NOT NULL), 'nada terminado guarda o corpo');
-- Com a chave, o vencido vai a uma última tentativa (o 44 avisa a desistência); sem a chave, desiste no lote, sem tentar.
UPDATE maria_saida SET criado_em = now() - interval '7 days 1 minute', proxima_em = now() - interval '1 minute' WHERE tipo = 'mini_teste.concluido';
SELECT pg_temp.ok((SELECT count(*) = 2 FROM rx_maria_saida_lote(20)), 'com a chave, o vencido volta no lote para a última tentativa');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM maria_saida WHERE tipo = 'mini_teste.concluido' AND estado = 'pendente'), 'e continua pendente até o resultado');
SELECT pg_temp.ok(rx_maria_saida_resultado((SELECT evento_id FROM maria_saida WHERE tipo = 'mini_teste.concluido' LIMIT 1), 503, false) = 'desistiu', 'o resultado decide a desistência (e o 44 avisa)');
DELETE FROM config_segredos WHERE nome = 'maria_eventos_chave';
UPDATE maria_saida SET proxima_em = now() - interval '1 minute' WHERE tipo = 'mini_teste.concluido' AND estado = 'pendente';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_maria_saida_lote(20)), 'sem a chave, o lote não devolve nada');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida WHERE estado = 'pendente' AND criado_em < now() - interval '7 days'), 'sem a chave, o vencido desiste no lote');
ROLLBACK;
