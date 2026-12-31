-- Teste do sql/220 (DEC-404): os avisos da Central, o que pede ação fica e o que é registro vira Histórico. O registro
-- nasce lido, o repetido não lido vira um só com as vezes, o par fecha o aberto, o avisos_ver separa "Avisos" (não lidos)
-- de "Histórico" (lidos) e a limpeza não apaga nada. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o
-- banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; as clínicas e os textos são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_avisos_sql220_teste.sql
BEGIN;
SET client_min_messages = warning;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.nl() RETURNS int LANGUAGE sql AS $$ SELECT count(*)::int FROM central_avisos WHERE lido_em IS NULL $$;
DELETE FROM central_avisos;

-- A junção dos repetidos e os pares valem para o que pede ação. Desde o sql/298 (DEC-520), quase tudo daqui nasce lido: neste teste
-- (transação desfeita), tudo o que não é da lista de registro do sql/220 volta a pedir ação, para provar o mecanismo.
CREATE OR REPLACE FUNCTION rx_aviso_pede_acao(p_tipo text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(p_tipo, '') NOT IN ('pagamento_confirmado', 'whatsapp_voltou', 'reativado_apos_atraso', 'falha_voltou') $$;
SELECT pg_temp.ok(rx_aviso_rota('email_recebido') = 'guardar' AND rx_aviso_rota('whatsapp_caiu') = 'agora', 'a regra de hoje é a rota (sql/298)');

-- 2) o registro nasce lido
SELECT rx_central_aviso_gravar('financeiro', 'pagamento_confirmado', 'CLI-901', 'Pagamento confirmado (inventado)', '');
SELECT pg_temp.ok(pg_temp.nl() = 0, 'o registro nasce lido e não conta');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos) = 1, 'o registro fica guardado (Histórico)');

-- 3) os repetidos viram um só
SELECT rx_central_aviso_gravar('alertas', 'lembrete_nao_saiu', 'CLI-901', 'Lembrete não saiu (inventado 1)', '');
SELECT rx_central_aviso_gravar('alertas', 'lembrete_nao_saiu', 'CLI-901', 'Lembrete não saiu (inventado 2)', '');
SELECT rx_central_aviso_gravar('alertas', 'lembrete_nao_saiu', 'CLI-901', 'Lembrete não saiu (inventado 3)', '');
SELECT pg_temp.ok(pg_temp.nl() = 1, 'três repetidos da mesma clínica: um não lido');
SELECT pg_temp.ok((SELECT vezes FROM central_avisos WHERE lido_em IS NULL) = 3, 'o não lido diz 3 vezes');
SELECT pg_temp.ok((SELECT texto FROM central_avisos WHERE lido_em IS NULL) LIKE '%inventado 3%', 'com o texto mais novo');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'lembrete_nao_saiu') = 3, 'os antigos ficam no Histórico (nada apagado)');
SELECT rx_central_aviso_gravar('alertas', 'lembrete_nao_saiu', 'CLI-902', 'Lembrete não saiu (outra clínica)', '');
SELECT pg_temp.ok(pg_temp.nl() = 2, 'outra clínica é outro aviso');
SELECT rx_central_aviso_gravar('vendas', 'pedido_demonstracao', '', 'Pedido inventado A', '');
SELECT rx_central_aviso_gravar('vendas', 'pedido_demonstracao', '', 'Pedido inventado B', '');
SELECT pg_temp.ok(pg_temp.nl() = 4, 'sem clínica e com textos diferentes, cada um é um aviso');
SELECT rx_central_aviso_gravar('vendas', 'pedido_demonstracao', '', 'Pedido inventado B', '');
SELECT pg_temp.ok(pg_temp.nl() = 4 AND (SELECT vezes FROM central_avisos WHERE lido_em IS NULL AND texto = 'Pedido inventado B') = 2, 'sem clínica e com o mesmo texto, junta');
UPDATE central_avisos SET lido_em = now() WHERE tipo = 'lembrete_nao_saiu' AND cliente_id = 'CLI-902';
SELECT rx_central_aviso_gravar('alertas', 'lembrete_nao_saiu', 'CLI-902', 'Lembrete não saiu (depois de lido)', '');
SELECT pg_temp.ok((SELECT vezes FROM central_avisos WHERE lido_em IS NULL AND cliente_id = 'CLI-902') = 1, 'depois de lido, o aviso novo começa de 1');

-- 4) o que tem par fecha sozinho
SELECT rx_central_aviso_gravar('alertas', 'whatsapp_caiu', 'CLI-903', 'WhatsApp desconectado (inventado)', '');
SELECT rx_central_aviso_gravar('alertas', 'pagamento_atrasado', 'CLI-903', 'Atraso (inventado)', '');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE lido_em IS NULL AND cliente_id = 'CLI-903') = 2, 'os dois abertos');
SELECT rx_central_aviso_gravar('alertas', 'whatsapp_voltou', 'CLI-903', 'WhatsApp reconectado (inventado)', '');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_avisos WHERE lido_em IS NULL AND tipo = 'whatsapp_caiu' AND cliente_id = 'CLI-903'), 'o reconectado fecha o desconectado');
SELECT rx_central_aviso_gravar('financeiro', 'reativado_apos_atraso', 'CLI-903', 'Pagou o atraso (inventado)', '');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_avisos WHERE lido_em IS NULL AND cliente_id = 'CLI-903'), 'o "pagou o atraso" fecha o atraso');
INSERT INTO central_falhas_estado (workflow, tipo) VALUES ('99 - Teste - Inventado', 'ErroInventado') ;
SELECT rx_central_aviso_gravar('falhas', 'falha_nova', '', 'Falha nova (inventada)', (SELECT max(id)::text FROM central_falhas_estado));
SELECT rx_central_aviso_gravar('falhas', 'falha_continua', '', 'A falha continua (inventada)', (SELECT max(id)::text FROM central_falhas_estado));
SELECT pg_temp.ok((SELECT falha_id FROM central_avisos WHERE tipo = 'falha_nova') = (SELECT max(id) FROM central_falhas_estado), 'o aviso grava a falha no mesmo passo');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE lido_em IS NULL AND falha_id IS NOT NULL) = 2, 'a nova e a que continua, abertas');
SELECT rx_central_aviso_gravar('falhas', 'falha_voltou', '', 'Voltou a funcionar (inventado)', (SELECT max(id)::text FROM central_falhas_estado));
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_avisos WHERE lido_em IS NULL AND falha_id IS NOT NULL), 'o "voltou a funcionar" fecha os avisos da falha');
SELECT rx_central_aviso_gravar('falhas', 'falha_nova', '', 'Número de falha que não existe', '999999999');
SELECT pg_temp.ok((SELECT falha_id FROM central_avisos WHERE texto = 'Número de falha que não existe') IS NULL, 'falha que não existe fica vazia');
SELECT rx_central_aviso_gravar('falhas', 'falha_nova', '', 'Número de falha com letra', 'abc');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_avisos WHERE texto = 'Número de falha com letra' AND falha_id IS NULL), 'número com letra não quebra');

-- 6) a Central: Avisos e Histórico
-- a sessão de teste da Central (repeat('1', 64)) vem do 04_central_dados.sql, lido no começo
CREATE FUNCTION pg_temp.ver(p jsonb) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_central_extra('avisos_ver', repeat('1', 64), p, '', '') -> 'resposta' $$;
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_avisos';
SELECT pg_temp.ok((SELECT count(*) FROM jsonb_array_elements(pg_temp.ver('{}') -> 'avisos') a WHERE (a ->> 'lido') = 'true') = 0, 'Avisos: só os não lidos');
SELECT pg_temp.ok(jsonb_array_length(pg_temp.ver('{}') -> 'avisos') = pg_temp.nl(), 'Avisos: todos os não lidos');
SELECT pg_temp.ok((SELECT count(*) FROM jsonb_array_elements(pg_temp.ver('{"historico": true}') -> 'avisos') a WHERE (a ->> 'lido') = 'false') = 0, 'Histórico: só os lidos');
SELECT pg_temp.ok(jsonb_array_length(pg_temp.ver('{"historico": true}') -> 'avisos') = (SELECT count(*) FROM central_avisos WHERE lido_em IS NOT NULL), 'Histórico: todos os lidos');
SELECT pg_temp.ok((SELECT (a ->> 'vezes')::int FROM jsonb_array_elements(pg_temp.ver('{}') -> 'avisos') a WHERE a ->> 'texto' = 'Pedido inventado B') = 2, 'Avisos: as vezes do aviso');
SELECT pg_temp.ok((pg_temp.ver('{}') ->> 'total_nao_lidos')::int = pg_temp.nl(), 'o número de não lidos');

-- 7) a limpeza de hoje (o trecho 7 do sql/220, de novo, sobre avisos antigos gravados sem o gatilho)
ALTER TABLE central_avisos DISABLE TRIGGER central_avisos_chegou;
DELETE FROM central_avisos;
INSERT INTO central_avisos (categoria, tipo, cliente_id, texto, recebido_em) VALUES
  ('financeiro', 'pagamento_confirmado', 'CLI-904', 'registro antigo', now() - interval '3 days'),
  ('alertas', 'lembrete_nao_saiu', 'CLI-904', 'repetido 1', now() - interval '3 days'),
  ('alertas', 'lembrete_nao_saiu', 'CLI-904', 'repetido 2', now() - interval '2 days'),
  ('alertas', 'lembrete_nao_saiu', 'CLI-904', 'repetido 3', now() - interval '1 day'),
  ('alertas', 'whatsapp_caiu', 'CLI-905', 'caiu', now() - interval '2 days'),
  ('alertas', 'whatsapp_voltou', 'CLI-905', 'voltou', now() - interval '1 day'),
  ('alertas', 'whatsapp_caiu', 'CLI-906', 'caiu e não voltou', now() - interval '1 day'),
  ('suporte', 'email_recebido', '', 'e-mail X', now() - interval '1 day'),
  ('suporte', 'email_recebido', '', 'e-mail Y', now() - interval '1 day');
ALTER TABLE central_avisos ENABLE TRIGGER central_avisos_chegou;
SELECT pg_temp.ok(pg_temp.nl() = 9, 'antes da limpeza: 9 não lidos');
\i sql/220_avisos_que_pedem_acao.sql
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos) = 9, 'a limpeza não apaga nada');
SELECT pg_temp.ok(pg_temp.nl() = 4, 'depois: o repetido (um), o WhatsApp que não voltou e os dois e-mails');
SELECT pg_temp.ok((SELECT vezes FROM central_avisos WHERE lido_em IS NULL AND tipo = 'lembrete_nao_saiu') = 3 AND (SELECT texto FROM central_avisos WHERE lido_em IS NULL AND tipo = 'lembrete_nao_saiu') = 'repetido 3', 'o mais novo dos repetidos fica, com 3 vezes');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_avisos WHERE lido_em IS NULL AND cliente_id = 'CLI-906'), 'o WhatsApp que não voltou continua aberto');
\i sql/220_avisos_que_pedem_acao.sql
SELECT pg_temp.ok(pg_temp.nl() = 4 AND (SELECT vezes FROM central_avisos WHERE lido_em IS NULL AND tipo = 'lembrete_nao_saiu') = 3, 'rodar de novo não muda nada');
ROLLBACK;
