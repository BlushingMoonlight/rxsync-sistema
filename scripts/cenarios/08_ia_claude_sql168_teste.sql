-- Teste do sql/168 (DEC-321): a IA das clínicas no Claude, com a OpenAI de reserva, num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim. Só
-- clínicas inventadas.
-- Confere:
--   1) quem responde (rx_ia_escolher): as duas chaves desligadas, tudo na OpenAI; a ia_claude_interna liga a clínica
--      interna e a Central (06), e só elas; a ia_claude_todas liga as clínicas com os Termos v14 valendo (aceite da v14,
--      ou o fim dos 30 dias do aviso da v14) e, desde o sql/178 (DEC-332), também as que ainda estão antes disso; o esforço baixo no 10 e no 13, o
--      médio no 06; origem desconhecida, a OpenAI;
--   2) a reserva: ligar devolve true só na troca (o aviso sai uma vez), e com ela tudo vai à OpenAI, marcado como
--      reserva; desligar devolve true só na troca;
--   3) o aviso de falha: um por dia por assunto; assunto fora da lista, nada;
--   4) o consumo (ia_uso): soma as chamadas do dia, só números; origem fora de 06, 10 e 13, nada; nunca dá erro;
--   5) a Política v34, com a v33 aceita;
--   6) os Termos v14, publicados em 10/12/2026, só com o item da Anthropic, e a mudou_em de hoje; a v13 sem o item;
--   7) o aviso no dia seguinte: no dia em que a v14 entrou, nenhum aviso sai (nem às 10h); no dia seguinte, um aviso
--      por clínica, com o item da Anthropic e, para quem está na v12, também o que a v13 mudou; a rodada seguinte não
--      repete; enviado, nunca de novo; e o sql/168 aplicado de novo, com a v13 já avisada, roda sem erro e não muda nada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/08_ia_claude_sql168_teste.sql
BEGIN;
SET client_min_messages = notice;
-- O ajuste do sql/284 (DEC-501) nasce desligado; este teste confere o envio automático com ele ligado.
UPDATE central_config SET valor = 'SIM' WHERE chave = 'termos_aviso_automatico';

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.hoje() RETURNS date LANGUAGE sql AS $$ SELECT (now() AT TIME ZONE 'America/Sao_Paulo')::date $$;
-- Um dia (hoje + d) às h horas em Brasília.
CREATE FUNCTION pg_temp.em(d int, h int) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT ((now() AT TIME ZONE 'America/Sao_Paulo')::date + d + make_time(h, 0, 0)) AT TIME ZONE 'America/Sao_Paulo' $$;
CREATE FUNCTION pg_temp.cfg(p_chave text, p_valor text) RETURNS void LANGUAGE sql AS $$
  UPDATE central_config SET valor = p_valor WHERE chave = p_chave $$;
CREATE FUNCTION pg_temp.prov(p_cli text, p_origem text) RETURNS text LANGUAGE sql AS $$
  SELECT rx_ia_escolher(p_cli, p_origem)->>'provedor' $$;

-- As clínicas inventadas: I (interna), N (na v12, sem aviso), A (aceitou a v14), T (aceitou só a v13), V (aviso da v14
-- vencido ontem), P (aviso da v14 que vence hoje: ainda não vale).
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos, interna) VALUES
  ('CLI-T168-I', 'i@clinica-t168.test', 'Clínica T168 I', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'SIM'),
  ('CLI-T168-N', 'n@clinica-t168.test', 'Clínica T168 N', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO'),
  ('CLI-T168-A', 'a@clinica-t168.test', 'Clínica T168 A', 'Ativo', 'SIM', 'contratado', '2026-12-v14', 'NAO'),
  ('CLI-T168-T', 't@clinica-t168.test', 'Clínica T168 T', 'Ativo', 'SIM', 'contratado', '2026-12-v13', 'NAO'),
  ('CLI-T168-V', 'v@clinica-t168.test', 'Clínica T168 V', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO'),
  ('CLI-T168-P', 'p@clinica-t168.test', 'Clínica T168 P', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO');
INSERT INTO termos_avisos (cliente_id, versao, email, versao_antes, enviado_em, vale_em, resend_id) VALUES
  ('CLI-T168-V', '2026-12-v14', 'v@clinica-t168.test', '2026-12-v12', now() - interval '31 days', pg_temp.hoje() - 1, 'resend-t168-v'),
  ('CLI-T168-P', '2026-12-v14', 'p@clinica-t168.test', '2026-12-v12', now() - interval '30 days', pg_temp.hoje(), 'resend-t168-p');

-- 1) Quem responde.
SELECT pg_temp.ok((SELECT count(*) = 2 FROM central_config WHERE chave IN ('ia_claude_interna', 'ia_claude_todas') AND valor = 'NAO' AND NOT so_por_sql),
  'as duas chaves nascem desligadas e mudam pela Central');
SELECT pg_temp.ok(pg_temp.prov('CLI-T168-I', '10') = 'openai' AND pg_temp.prov('CLI-T168-A', '13') = 'openai' AND pg_temp.prov('', '06') = 'openai',
  'as duas chaves desligadas: tudo na OpenAI');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T168-N', '10') = '{"provedor": "openai", "modelo": "gpt-5.6-luna", "esforco": "none", "reserva": false}'::jsonb,
  'a OpenAI com o modelo e o esforço de hoje');
SELECT pg_temp.cfg('ia_claude_interna', 'SIM');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T168-I', '10') = '{"provedor": "claude", "modelo": "claude-sonnet-5-5", "esforco": "low", "reserva": false}'::jsonb
    AND rx_ia_escolher('CLI-T168-I', '13')->>'esforco' = 'low' AND rx_ia_escolher('', '06')->>'esforco' = 'medium' AND pg_temp.prov('', '06') = 'claude',
  'a ia_claude_interna: a clínica interna (10 e 13, esforço baixo) e a Central (06, esforço médio) no Claude');
SELECT pg_temp.ok(pg_temp.prov('CLI-T168-A', '10') = 'openai' AND pg_temp.prov('CLI-T168-N', '13') = 'openai',
  'a ia_claude_interna não liga as outras clínicas');
SELECT pg_temp.cfg('ia_claude_interna', 'NAO');
SELECT pg_temp.cfg('ia_claude_todas', 'SIM');
SELECT pg_temp.ok(pg_temp.prov('CLI-T168-A', '10') = 'claude' AND pg_temp.prov('CLI-T168-V', '13') = 'claude' AND pg_temp.prov('CLI-T168-I', '10') = 'claude'
    AND pg_temp.prov('', '06') = 'claude', 'a ia_claude_todas: quem aceitou a v14, o aviso vencido, a clínica interna e a Central no Claude');
-- Desde o sql/178 (DEC-332), a ia_claude_todas basta: quem ainda está antes da v14 também vai ao Claude (o teste do
-- sql/178 confere o resto).
SELECT pg_temp.ok(pg_temp.prov('CLI-T168-N', '10') = 'claude' AND pg_temp.prov('CLI-T168-P', '10') = 'claude' AND pg_temp.prov('CLI-T168-T', '10') = 'claude'
    AND pg_temp.prov('CLI-SEM-CADASTRO', '10') = 'claude',
  'a ia_claude_todas liga também quem ainda está antes da v14 (sql/178: sem aviso, no último dia do aviso ou só com a v13 aceita)');
SELECT pg_temp.ok(pg_temp.prov('CLI-T168-A', '99') = 'openai' AND pg_temp.prov('CLI-T168-A', NULL) = 'openai', 'origem desconhecida: a OpenAI');

-- 2) A reserva.
SELECT pg_temp.ok(NOT rx_ia_reserva_ligada(), 'a reserva começa desligada');
-- Uma chamada por comando: a ordem dentro de um AND não é garantida.
SELECT pg_temp.ok(rx_ia_reserva_ligar('credito'), 'ligar a reserva: true na troca');
SELECT pg_temp.ok(NOT rx_ia_reserva_ligar('credito') AND rx_ia_reserva_ligada(), 'ligar de novo: false (o aviso sai uma vez)');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T168-A', '10') = '{"provedor": "openai", "modelo": "gpt-5.6-luna", "esforco": "none", "reserva": true}'::jsonb
    AND (rx_ia_escolher('CLI-T168-N', '10')->>'reserva')::boolean, 'com a reserva, quem iria ao Claude vai à OpenAI, marcado como reserva (desde o sql/178, também quem está antes da v14)');
SELECT pg_temp.ok(rx_ia_reserva_desligar(), 'desligar a reserva: true na troca');
SELECT pg_temp.ok(NOT rx_ia_reserva_desligar() AND NOT rx_ia_reserva_ligada() AND pg_temp.prov('CLI-T168-A', '10') = 'claude',
  'desligar de novo: false, e o Claude volta');

-- 3) O aviso de falha.
SELECT pg_temp.ok(rx_ia_falha_avisar('erro'), 'o primeiro aviso de falha do dia sai');
SELECT pg_temp.ok(NOT rx_ia_falha_avisar('erro'), 'o segundo do mesmo assunto, não');
SELECT pg_temp.ok(rx_ia_falha_avisar('recusa') AND NOT rx_ia_falha_avisar('outro'), 'outro assunto da lista sai; fora da lista, nada');

-- 4) O consumo.
SELECT pg_temp.ok(rx_ia_uso_registrar('{"origem": "10", "provedor": "claude", "modelo": "claude-sonnet-5-5", "ok": true, "entrada": 900, "saida": 80, "cache_leitura": 12000, "cache_escrita": 0}')
    AND rx_ia_uso_registrar('{"origem": "10", "provedor": "claude", "modelo": "claude-sonnet-5-5", "ok": true, "entrada": 300, "saida": 40, "cache_leitura": 0, "cache_escrita": 11800}')
    AND rx_ia_uso_registrar('{"origem": "10", "provedor": "claude", "modelo": "claude-sonnet-5-5", "ok": false}')
    AND NOT rx_ia_uso_registrar('{"origem": "42", "provedor": "claude", "modelo": "x", "ok": true}')
    AND NOT rx_ia_uso_registrar('{"origem": "10", "provedor": "claude", "modelo": "x", "ok": true, "entrada": "muito"}'),
  'o consumo: grava as chamadas, recusa a origem de fora e não dá erro com número inválido');
SELECT pg_temp.ok((SELECT chamadas = 2 AND falhas = 1 AND entrada = 1200 AND saida = 120 AND cache_leitura = 12000 AND cache_escrita = 11800
                     FROM ia_uso WHERE dia = rx_central_hoje() AND origem = '10' AND provedor = 'claude' AND modelo = 'claude-sonnet-5-5'),
  'o consumo do dia soma as chamadas');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM information_schema.columns WHERE table_name = 'ia_uso' AND data_type IN ('text', 'jsonb', 'character varying')
                     AND column_name NOT IN ('origem', 'provedor', 'modelo')), 'a ia_uso guarda só números (e a origem, o provedor e o modelo)');

-- 5) A Política v34.
SELECT pg_temp.ok(rx_politica_vigente()->>'versao' >= '2026-12-v34', 'a Política vigente é a v34 ou mais nova (a v35 no sql/172, a v36 no sql/173)');

-- 6) Os Termos v14 com a Anthropic; a v13 sem.
SELECT pg_temp.ok((SELECT publicada_em = DATE '2026-12-10' AND jsonb_array_length(mudancas) = 1
                          AND mudancas->0->>'titulo' = 'A Anthropic como suboperadora (Anexo II, item 9):'
                          AND nota = 'Nada muda no seu plano, no valor nem na cobrança.'
                     FROM termos_versoes WHERE versao = '2026-12-v14'),
  'a v14, publicada em 10/12/2026, só com o item da Anthropic (o banco-modelo já aplicou o sql/168 duas vezes)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM termos_versoes v, jsonb_array_elements(v.mudancas) m
                               WHERE v.versao = '2026-12-v13' AND m->>'titulo' LIKE 'A Anthropic%'), 'a v13 avisada não muda');
SELECT pg_temp.ok((SELECT (mudou_em AT TIME ZONE 'America/Sao_Paulo')::date = pg_temp.hoje() FROM termos_versoes WHERE versao = '2026-12-v14'),
  'a mudou_em da v14 é a de hoje');

-- 7) O aviso no dia seguinte. Só as clínicas deste teste: as outras saem da conta (as do banco-modelo não importam aqui).
DELETE FROM termos_avisos WHERE cliente_id LIKE 'CLI-T168-%';
UPDATE cadastro SET status = 'Cancelado' WHERE cliente_id NOT LIKE 'CLI-T168-%';
-- As versões que vieram depois (a v15 do sql/173) saem desta cópia: aqui se confere o dia em que a v14 entrou.
DELETE FROM termos_versoes WHERE versao > '2026-12-v14' AND versao LIKE '2026-12-v1_';
SELECT pg_temp.ok((rx_termos_atual()).versao = '2026-12-v14', 'a v14 é a versão mais nova');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, pg_temp.em(0, 10))), 'no dia em que a v14 entrou, nenhum aviso sai (10h)');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, pg_temp.em(0, 19))), 'no dia em que a v14 entrou, nenhum aviso sai (19h)');
CREATE TEMP TABLE t168_rodada AS SELECT * FROM rx_termos_avisos_reservar(500, pg_temp.em(1, 10));
SELECT pg_temp.ok((SELECT count(*) = 4 AND count(DISTINCT cliente_id) = 4 AND bool_and(versao = '2026-12-v14') FROM t168_rodada)
    AND NOT EXISTS (SELECT 1 FROM t168_rodada WHERE cliente_id IN ('CLI-T168-I', 'CLI-T168-A')),
  'no dia seguinte, um aviso por clínica que ainda não aceitou a v14 (sem a interna e sem quem já aceitou)');
SELECT pg_temp.ok((SELECT bool_and(html LIKE '%A Anthropic como suboperadora%') FROM t168_rodada), 'o e-mail leva o item da Anthropic');
SELECT pg_temp.ok((SELECT bool_and(html LIKE '%programa de indicação%') FROM t168_rodada WHERE cliente_id = 'CLI-T168-N')
    AND (SELECT html NOT LIKE '%programa de indicação%' FROM t168_rodada WHERE cliente_id = 'CLI-T168-T'),
  'quem está na v12 lê também o que a v13 mudou; quem aceitou a v13, só a v14');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, pg_temp.em(1, 10) + interval '5 minutes')), 'a rodada seguinte não repete o aviso');
SELECT rx_termos_aviso_gravar(cliente_id, versao, vale_em::date, 'resend-t168-' || cliente_id, '', pg_temp.em(1, 10)) FROM t168_rodada;
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, pg_temp.em(1, 11))) AND (SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, pg_temp.em(3, 10))),
  'enviado, o aviso nunca sai de novo (nem uma hora depois, nem dias depois)');
SELECT pg_temp.ok((SELECT count(*) = 4 FROM termos_avisos WHERE cliente_id LIKE 'CLI-T168-%' AND versao = '2026-12-v14' AND enviado_em IS NOT NULL),
  'um aviso só por clínica');
-- O sql/168 aplicado de novo com a v13 já avisada (como em produção em 10/12/2026): roda sem erro e não muda as versões.
INSERT INTO termos_avisos (cliente_id, versao, email, versao_antes, enviado_em, vale_em, resend_id)
VALUES ('CLI-T168-N', '2026-12-v13', 'n@clinica-t168.test', '2026-12-v12', now(), pg_temp.hoje() + 30, 'resend-t168-n13');
CREATE TEMP TABLE t168_versoes AS SELECT versao, mudancas, mudou_em FROM termos_versoes;
\set QUIET 1
\o /dev/null
\i sql/168_ia_claude.sql
\o
\set QUIET 0
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM termos_versoes v FULL JOIN t168_versoes a USING (versao)
                               WHERE v.mudancas IS DISTINCT FROM a.mudancas OR v.mudou_em IS DISTINCT FROM a.mudou_em),
  'o sql/168 de novo, com a v13 já avisada: sem erro e sem mudar nenhuma versão');
ROLLBACK;
