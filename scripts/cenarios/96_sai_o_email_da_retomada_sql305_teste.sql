-- Teste do sql/305 (sai o e-mail a quem parou o cadastro no meio, e a Política v45, DEC-528), num banco LOCAL com tudo aplicado (o banco-modelo
-- dos cenários). Tudo numa transação desfeita no fim; só dados inventados.
-- Confere: o que saiu não existe mais e nada no banco ainda cita; a trava para com a chave ligada ou com linha em qualquer das 3 tabelas, sem
-- mudar nada; pode rodar de novo; o que ficou funciona (a etapa e o aviso à Maria, uma vez por conta); o "pare" dito à Maria segue na
-- maria_bloqueados; a Política v45, com a v44 aceita, e nenhum e-mail nem aviso por causa dela.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/96_sai_o_email_da_retomada_sql305_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
-- A trava do arquivo de verdade: o trecho entre "DO $trava$" e "END $trava$;".
\set trava `sed -n '/^DO \$trava\$/,/^END \$trava\$;/p' sql/305_sai_o_email_da_retomada.sql`
CREATE FUNCTION pg_temp.trava(p text) RETURNS text LANGUAGE plpgsql AS $$ BEGIN EXECUTE p; RETURN 'passou'; EXCEPTION WHEN raise_exception THEN RETURN SQLERRM; END $$;
CREATE FUNCTION pg_temp.h(n numeric) RETURNS text LANGUAGE sql AS $$ SELECT to_char((now() - n * interval '1 hour') AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS') $$;
CREATE FUNCTION pg_temp.saidas() RETURNS text LANGUAGE sql AS $$
  SELECT concat_ws(' ', (SELECT count(*) FROM api_envios), (SELECT count(*) FROM relacionamento_envios), (SELECT count(*) FROM emails_saida), (SELECT count(*) FROM avisos_saida),
    (SELECT count(*) FROM central_avisos), (SELECT count(*) FROM conversas_envios), (SELECT count(*) FROM maria_saida), (SELECT count(*) FROM termos_avisos), (SELECT count(*) FROM aviso_saida)) $$;

-- 1) O que saiu.
SELECT pg_temp.ok((SELECT array_agg(proname::text ORDER BY proname) FROM pg_proc WHERE pronamespace = 'public'::regnamespace AND proname LIKE 'rx\_retomada\_%')
  = ARRAY['rx_retomada_etapa', 'rx_retomada_inicio', 'rx_retomada_maria_conectar'], 'ficam só as 3 funções em uso');
SELECT pg_temp.ok(num_nonnulls(to_regclass('public.retomada_envios'), to_regclass('public.retomada_links'), to_regclass('public.retomada_parar')) = 0 AND NOT EXISTS (SELECT 1 FROM central_config WHERE chave IN ('retomada_email', 'retomada_consulta_maria')), 'saíram as 3 tabelas e as duas chaves');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc WHERE pronamespace = 'public'::regnamespace
  AND prosrc ~ 'retomada_(envios|links|parar|email|consulta)|rx_retomada_(lote|parar|decidir|gravar|alerta|email|quando|janela|dia_util|maria_saiu)'), 'nenhuma função cita o que saiu');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'retomada_maria_saiu_gatilho'), 'o gatilho da maria_bloqueados saiu');
SELECT pg_temp.ok((SELECT upper(btrim(valor)) FROM central_config WHERE chave = 'retomada_maria_conectar') = 'SIM', 'o aviso à Maria continua ligado');

-- 2) As leituras do orquestrador sem as retomadas, com o resto.
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, modalidade, onboarding_status, data_aceite, data_golive, numero_whatsapp, aprovacao_conteudo, interna, representante_nome, atualizado_em, dono_whatsapp) VALUES
  ('CLI-T305-L', 'l@clinica-t305.test', '41999996301', 'Lead sem aceite', 'NAO', '', '', '', '', '', '', '', 'Ana Inventada', to_char(now(), 'YYYY-MM-DD'), ''),
  ('CLI-T305-W', 'w@clinica-t305.test', '41999996302', 'Em implantação', 'NAO', 'teste', 'Concluido', pg_temp.h(2), '', '41999996302', 'SIM', '', 'Davi Inventado', '', '41999996399'),
  ('CLI-T305-C', 'c@clinica-t305.test', '123', 'Em teste', 'NAO', 'teste', '', pg_temp.h(3), '', '', '', '', 'Caio Inventado', '', ''),
  ('CLI-T305-I', 'i@clinica-t305.test', '41999996303', 'Em teste', 'NAO', 'teste', '', pg_temp.h(3), '', '', '', 'SIM', '', '', ''),
  ('CLI-T305-A', 'a@clinica-t305.test', '41999996304', 'Ativo', 'SIM', 'teste', 'Concluido', pg_temp.h(3), to_char(now(), 'YYYY-MM-DD'), '41999996304', 'SIM', '', '', '', '');
INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, criado_em, expira_em, fim) VALUES (rx_central_sha('l@clinica-t305.test'), 'CLI-T305-L', 'x', now() - interval '2 hours', now(), '');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto) SELECT x, 'termos', '2026-12-v19', 'cadastro_conta' FROM unnest(ARRAY['CLI-T305-W', 'CLI-T305-C', 'CLI-T305-I', 'CLI-T305-A']) x;
SELECT pg_temp.ok(NOT rx_leitura_clinica('CLI-T305-W') ? 'retomadas' AND rx_leitura_clinica('CLI-T305-W') ?& ARRAY['cadastro', 'uso', 'marcos', 'agenda_integrada', 'avisos'], 'a leitura da clínica, sem as retomadas');
SELECT pg_temp.ok((SELECT NOT x ? 'retomadas' AND x ? 'ultimo_marco' AND x->>'email' = 'l@clinica-t305.test' FROM jsonb_array_elements(rx_leitura_cadastros_parados()) x WHERE x->>'cliente_id' = 'CLI-T305-L'),
  'a leitura dos cadastros parados, sem as retomadas');

-- 3) Onde parou e o aviso à Maria.
SELECT pg_temp.ok(rx_retomada_etapa('CLI-T305-L') = 'conta' AND rx_retomada_etapa('CLI-T305-C') = 'clinica' AND rx_retomada_etapa('CLI-T305-W') = 'whatsapp'
  AND rx_retomada_etapa('CLI-T305-A') = '' AND rx_retomada_etapa('CLI-T305-I') = '', 'a etapa: a conta, "Sobre a clínica", "Conectar o WhatsApp"; nada no ar nem na interna');
SELECT pg_temp.ok(abs(extract(epoch FROM rx_retomada_inicio('CLI-T305-L') - (now() - interval '2 hours'))) < 2, 'o começo do lead é o último código pedido');
DELETE FROM maria_saida;
UPDATE central_config SET valor = 'onboarding.parado' WHERE chave = 'maria_eventos';
UPDATE central_config SET valor = '' WHERE chave = 'retomada_maria_conectar';
SELECT pg_temp.ok(rx_retomada_maria_conectar() = 0, 'com a chave desligada, nada');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'retomada_maria_conectar';
SELECT rx_retomada_maria_conectar();
SELECT rx_retomada_maria_conectar();
SELECT pg_temp.ok((SELECT array_agg(ref_externa || ' ' || ocorrencia || ' ' || (corpo#>>'{dados,etapa}') || ' ' || (corpo#>>'{pessoa,telefone}')) FROM maria_saida WHERE ref_externa LIKE 'CLI-T305-%')
  = ARRAY['CLI-T305-W conectar conectar_whatsapp 5541999996399'], 'a conta sem WhatsApp vai à fila da Maria uma vez, ao WhatsApp do responsável; as outras, não');

-- 4) O "pare" dito à Maria.
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', 'CLI-T305-C', 'pare');
SELECT pg_temp.ok(rx_maria_bloqueado('CLI-T305-C', ''), 'o "pare" segue valendo, na maria_bloqueados');

-- 5) A Política v45: a versão certa no registro e nenhum e-mail nem aviso por causa dela.
CREATE TEMP TABLE t_saidas AS SELECT pg_temp.saidas() AS s;
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$ SELECT jsonb_build_object('versao', '2026-12-v44', 'aceitas', '["2026-12-v43", "2026-12-v44"]'::jsonb) $$;
\ir ../../sql/305_sai_o_email_da_retomada.sql
SET client_min_messages = notice;
SELECT pg_temp.ok(rx_politica_vigente() = '{"versao": "2026-12-v45", "aceitas": ["2026-12-v44", "2026-12-v45"]}'::jsonb, 'pode rodar de novo; a Política vigente é a v45, com a v44 aceita');
SELECT count(*) FROM rx_termos_avisos_reservar(500, now() + interval '1 day');
SELECT pg_temp.ok((SELECT s FROM t_saidas) = pg_temp.saidas(), 'nenhum e-mail, aviso nem mensagem à Maria por causa do arquivo, nem na rodada dos Termos do dia seguinte');
SELECT pg_temp.ok((SELECT array_agg(p.proname::text ORDER BY p.proname) FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace AND p.prosrc ~ 'rx_politica_vigente') = ARRAY['rx_conta_pedir_ind', 'rx_mini_teste_criar'],
  'a versão da Política só é lida ao criar a conta e no teste ao vivo: nada que mande e-mail por ela');

-- 6) A trava.
SELECT pg_temp.ok(length(:'trava') > 500 AND pg_temp.trava(:'trava') = 'passou', 'sem as chaves e sem a tabela, a trava passa');
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES ('retomada_email', 'SIM', 'teste', 2, true);
SELECT pg_temp.ok(pg_temp.trava(:'trava') LIKE 'sql/305: o e-mail da retomada ou a consulta%', 'com a chave ligada, a trava para');
UPDATE central_config SET valor = ' ' WHERE chave = 'retomada_email';
CREATE TABLE retomada_envios (id bigint); CREATE TABLE retomada_links (id bigint); CREATE TABLE retomada_parar (id bigint);
SELECT pg_temp.ok(pg_temp.trava(:'trava') = 'passou', 'com as tabelas vazias, a trava passa');
INSERT INTO retomada_parar VALUES (1);
SELECT pg_temp.ok(pg_temp.trava(:'trava') LIKE 'sql/305: a retomada_parar tem 1 linha(s)%', 'com linha na retomada_parar, a trava para');
DELETE FROM retomada_parar; INSERT INTO retomada_links VALUES (1);
SELECT pg_temp.ok(pg_temp.trava(:'trava') LIKE 'sql/305: a retomada_links tem 1 linha(s)%', 'com linha na retomada_links, a trava para');
INSERT INTO retomada_envios VALUES (1);
SELECT pg_temp.ok(pg_temp.trava(:'trava') LIKE 'sql/305: a retomada_envios tem 1 linha(s)%', 'com linha na retomada_envios, a trava para');

ROLLBACK;
