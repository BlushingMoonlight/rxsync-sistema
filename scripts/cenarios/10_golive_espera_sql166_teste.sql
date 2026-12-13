-- Teste do sql/166 (DEC-319, a mensagem que chega antes do go-live espera a clínica ir ao ar), num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: a mensagem do WhatsApp numa caixa sem clínica (ou de clínica em implantação) espera; só a última de cada
-- conversa; responde uma vez só quando a clínica vai ao ar; para depois de 1 hora; não espera o chat de site, a mensagem
-- sem WAID, a clínica pausada ou no ar; no máximo 20 conversas por caixa; nada do paciente guardado.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/10_golive_espera_sql166_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.acao(p_caixa text, p_conv text, p_msg text) RETURNS text LANGUAGE sql AS $$
  SELECT rx_espera_conferir(p_caixa, p_conv, p_msg) ->> 'acao' $$;
DELETE FROM estado_workflows WHERE workflow = '10_espera';

INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, inbox_id, inbox_id_whatsapp, inbox_id_teste, instancia_evolution, token_autoedicao)
VALUES ('CLI-T166A', 'Clínica Nova', 'Essencial', 'Em implantação', 'NAO', '', '', '', 'cli-t166a', 'T166aabcdefghijkmnopqrstuvw'),
       ('CLI-T166B', 'Clínica Pausada', 'Essencial', 'Ativo', 'NAO', '9802', '9802', '', 'cli-t166b', 'T166babcdefghijkmnopqrstuvw'),
       ('CLI-T166C', 'Clínica No Ar', 'Essencial', 'Ativo', 'SIM', '9803', '9803', '', 'cli-t166c', 'T166cabcdefghijkmnopqrstuvw'),
       ('CLI-T166D', 'Clínica Implantação Teste', 'Essencial', 'Em implantação', 'NAO', '9804', '', '9804', 'cli-t166d', 'T166dabcdefghijkmnopqrstuvw');

-- a caixa do WhatsApp da clínica nova ainda não está no cadastro: espera
SELECT pg_temp.ok(rx_espera_guardar('9801', 'c1', 'WAID:M1', ''), 'antes do go-live: a mensagem espera');
SELECT pg_temp.ok(pg_temp.acao('9801', 'c1', 'WAID:M1') = 'esperar', 'sem clínica no ar: segue esperando');
-- só a última de cada conversa
SELECT pg_temp.ok(rx_espera_guardar('9801', 'c1', 'WAID:M2', ''), 'a mensagem seguinte da mesma conversa toma o lugar');
SELECT pg_temp.ok(pg_temp.acao('9801', 'c1', 'WAID:M1') = 'parar', 'a mensagem mais antiga da conversa para');
SELECT pg_temp.ok((SELECT count(*) FROM estado_workflows WHERE workflow = '10_espera' AND chave LIKE '9801|%') = 1, 'uma marca por conversa');
SELECT pg_temp.ok(rx_espera_guardar('9801', 'c2', 'WAID:N1', ''), 'outra conversa na mesma caixa também espera');
-- nada do paciente: só os números
SELECT pg_temp.ok((SELECT bool_and(valor ?& ARRAY['mensagem', 'chegou'] AND (SELECT count(*) FROM jsonb_object_keys(valor)) = 2)
                     FROM estado_workflows WHERE workflow = '10_espera'), 'a marca guarda só o id da mensagem e a hora da chegada');
-- o go-live (o que o workflow 23 grava)
UPDATE cadastro SET ativo = 'SIM', status = 'Ativo', inbox_id = '9801', inbox_id_whatsapp = '9801', data_golive = to_char(now(), 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T166A';
SELECT pg_temp.ok(rx_espera_conferir('9801', 'c1', 'WAID:M2') @> '{"acao": "responder", "instancia": "cli-t166a"}'
                  AND (rx_espera_conferir('9801', 'c2', 'WAID:N1') ->> 'chegou')::bigint > 0, 'no ar: responde, com a instância e a hora da chegada');
SELECT pg_temp.ok(pg_temp.acao('9801', 'c1', 'WAID:M2') = 'parar' AND pg_temp.acao('9801', 'c2', 'WAID:N1') = 'parar', 'uma vez só: a segunda conferência para');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '10_espera' AND chave LIKE '9801|%'), 'a marca sai depois de responder');
-- clínica no ar, pausada ou em teste encerrado: não espera
SELECT pg_temp.ok(NOT rx_espera_guardar('9801', 'c3', 'WAID:M3', ''), 'clínica no ar: não espera (responde na hora)');
SELECT pg_temp.ok(NOT rx_espera_guardar('9802', 'c1', 'WAID:M1', ''), 'clínica pausada: não espera');
SELECT pg_temp.ok(NOT rx_espera_guardar('9803', 'c1', 'WAID:M1', ''), 'clínica no ar (outra): não espera');
-- clínica em implantação com a caixa já no cadastro (o teste do site): espera
SELECT pg_temp.ok(rx_espera_guardar('9804', 'c1', 'WAID:M1', ''), 'clínica em implantação com a caixa conhecida: espera');
-- chat de site, mensagem sem WAID, dados vazios: não espera
SELECT pg_temp.ok(NOT rx_espera_guardar('9805', 'c1', 'WAID:M1', 'Channel::WebWidget'), 'chat de site: não espera');
SELECT pg_temp.ok(NOT rx_espera_guardar('9805', 'c1', 'cw:123', ''), 'sem o id do WhatsApp: não espera');
SELECT pg_temp.ok(NOT rx_espera_guardar('', 'c1', 'WAID:M1', '') AND NOT rx_espera_guardar('9805', '', 'WAID:M1', '') AND NOT rx_espera_guardar(NULL, NULL, NULL, NULL), 'vazio: não espera');
-- passou 1 hora: para e a marca sai, mesmo que a clínica vá ao ar depois
SELECT pg_temp.ok(rx_espera_guardar('9806', 'c1', 'WAID:V1', ''), 'a mensagem que vai passar de 1 hora espera');
UPDATE estado_workflows SET valor = jsonb_set(valor, '{chegou}', to_jsonb(now() - interval '61 minutes')) WHERE workflow = '10_espera' AND chave = '9806|c1';
INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, inbox_id, inbox_id_whatsapp, instancia_evolution, token_autoedicao)
VALUES ('CLI-T166E', 'Clínica Atrasada', 'Essencial', 'Ativo', 'SIM', '9806', '9806', 'cli-t166e', 'T166eabcdefghijkmnopqrstuvw');
SELECT pg_temp.ok(pg_temp.acao('9806', 'c1', 'WAID:V1') = 'parar', 'chegou há mais de 1 hora: não responde');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '10_espera' AND chave = '9806|c1'), 'passou 1 hora: a marca sai');
-- no máximo 20 conversas esperando na mesma caixa
SELECT rx_espera_guardar('9807', 'k' || g, 'WAID:K' || g, '') FROM generate_series(1, 20) g;
SELECT pg_temp.ok(NOT rx_espera_guardar('9807', 'k21', 'WAID:K21', ''), 'a 21ª conversa da caixa não espera');
SELECT pg_temp.ok(rx_espera_guardar('9807', 'k1', 'WAID:K1b', ''), 'uma conversa que já espera ainda troca pela mensagem nova');
-- as marcas de mais de 2 horas saem
UPDATE estado_workflows SET atualizado_em = now() - interval '3 hours' WHERE workflow = '10_espera' AND chave LIKE '9807|%';
SELECT rx_espera_guardar('9808', 'c1', 'WAID:L1', '');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '10_espera' AND chave LIKE '9807|%'), 'as marcas velhas saem');
ROLLBACK;
