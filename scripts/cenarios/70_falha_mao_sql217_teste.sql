-- Teste do sql/217 (DEC-401): a Central fecha à mão a falha do e-mail de cobrança que não foi ao Asaas ("Já troquei no Asaas").
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as clínicas e as falhas são inventadas.
-- Confere: só a falha aberta do e-mail do 24 tem o fecha_a_mao; a ação pede a sessão e o Confirmar; recusa a outra
-- falha; dá a do e-mail por feita, com a linha no registro, e o 01 a fecha com o "Voltou a funcionar".
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/70_falha_mao_sql217_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_avisos';
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM central_falhas_estado WHERE workflow = '24 - Clientes - Painel da clínica';

SELECT rx_central_falha_registrar('24 - Clientes - Painel da clínica', 'Atualizar e-mail no Asaas', '1', 'sem o endereço do Asaas: Atualizar e-mail no Asaas (CLI-X217)');
SELECT rx_central_falha_registrar('24 - Clientes - Painel da clínica', 'Ler cadastro', '2', 'outro_erro_217');
UPDATE central_falhas_estado SET ultima_em = now() - interval '1 hour', primeira_em = now() - interval '1 hour'
 WHERE workflow = '24 - Clientes - Painel da clínica';
CREATE TEMP TABLE ids AS
  SELECT (SELECT id FROM central_falhas_estado WHERE tipo LIKE '%(CLI-X217)') AS fx, (SELECT id FROM central_falhas_estado WHERE tipo = 'outro_erro_217') AS fo;
INSERT INTO central_avisos (categoria, tipo, texto, falha_id) SELECT 'falhas', 'email_cobranca_asaas', 'teste 217 e-mail', fx FROM ids;
INSERT INTO central_avisos (categoria, tipo, texto, falha_id) SELECT 'falhas', 'falha_nova', 'teste 217 outra', fo FROM ids;
CREATE TEMP TABLE av AS SELECT (SELECT id FROM central_avisos WHERE texto = 'teste 217 e-mail') AS ax, (SELECT id FROM central_avisos WHERE texto = 'teste 217 outra') AS ao;

SELECT pg_temp.ok((SELECT rx_central_falha_fecha_a_mao(e) FROM central_falhas_estado e, ids WHERE e.id = ids.fx), 'a falha do e-mail fecha à mão');
SELECT pg_temp.ok((SELECT NOT rx_central_falha_fecha_a_mao(e) FROM central_falhas_estado e, ids WHERE e.id = ids.fo), 'a outra falha do 24, não');

-- a do e-mail chama o Jean e nasce não lida (sql/298, DEC-520); as outras nascem lidas.
-- a sessão de teste da Central (repeat('1', 64)) vem do 04_central_dados.sql
CREATE FUNCTION pg_temp.x(p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_falhas('falha_feita_mao', repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari') -> 'resposta' $$;
SELECT pg_temp.ok((rx_central_falhas('falha_feita_mao', repeat('9', 64), '{}', '', '') -> 'resposta' ->> 'sair') = 'true', 'sem sessão: sai');
SELECT pg_temp.ok((SELECT (a ->> 'fecha_a_mao') = 'true' FROM jsonb_array_elements(rx_central_extra('avisos_ver', repeat('1', 64), '{"categoria": "falhas"}', '', '') -> 'resposta' -> 'avisos') a
                   WHERE a ->> 'texto' = 'teste 217 e-mail'), 'o avisos_ver: a falha aberta do e-mail tem o botão');
SELECT pg_temp.ok((pg_temp.x(jsonb_build_object('id', (SELECT ax FROM av))) ->> 'nivel') = '2', 'sem o Confirmar: pede o Confirmar');
SELECT pg_temp.ok((pg_temp.x(jsonb_build_object('id', (SELECT ao FROM av), 'confirmacao', 'CONFIRMAR')) ->> 'ok') = 'false', 'a outra falha não fecha à mão');
SELECT pg_temp.ok((pg_temp.x(jsonb_build_object('id', 'x1', 'confirmacao', 'CONFIRMAR')) ->> 'mensagem') = 'Falha não encontrada.', 'id inválido: não encontrada');
SELECT pg_temp.ok((pg_temp.x(jsonb_build_object('id', (SELECT ax FROM av), 'confirmacao', 'CONFIRMAR')) ->> 'ok') = 'true', 'a falha do e-mail: dada por feita');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_registro WHERE evento = 'falha_feita_mao' AND detalhe ->> 'tipo' LIKE '%(CLI-X217)'), 'a linha no registro da Central');

CREATE TEMP TABLE v AS SELECT * FROM rx_central_falhas_vigiar();
SELECT pg_temp.ok((SELECT count(*) FROM v WHERE evento = 'falha_voltou' AND tipo LIKE '%(CLI-X217)') = 1, 'o 01 fecha a falha do e-mail, com o "Voltou a funcionar"');
SELECT pg_temp.ok((SELECT resolvida_em IS NULL FROM central_falhas_estado WHERE tipo = 'outro_erro_217'), 'a outra falha do 24 continua aberta');
SELECT pg_temp.ok((pg_temp.x(jsonb_build_object('id', (SELECT ax FROM av), 'confirmacao', 'CONFIRMAR')) ->> 'mensagem') = 'Esta falha já fechou.', 'de novo: já fechou');
SELECT pg_temp.ok((SELECT (a ->> 'fecha_a_mao') IS DISTINCT FROM 'true' FROM jsonb_array_elements(rx_central_extra('avisos_ver', repeat('1', 64), '{"categoria": "falhas"}', '', '') -> 'resposta' -> 'avisos') a
                   WHERE a ->> 'texto' = 'teste 217 e-mail'), 'o avisos_ver: a fechada não tem mais o botão');
ROLLBACK;
