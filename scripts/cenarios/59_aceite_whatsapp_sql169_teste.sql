-- Teste do sql/169 (DEC-322): o aceite dos Termos 2026-12-v13 por WhatsApp, confirmado pelo Jean, num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no
-- fim. Só clínicas inventadas.
-- Confere:
--   1) a gravação: o aceite da v13 em aceites_documentos com a hora do ok (não a de agora), o contexto "WhatsApp,
--      confirmado pelo Jean", sem IP nem navegador, e uma linha no registro da Central;
--   2) não duplica: chamar de novo, ou para quem já aceitou a v13 por outro caminho, não grava outra linha;
--   3) as recusas: a clínica que não existe, a hora vazia, a hora no futuro e a hora antes da publicação da v13;
--   4) o efeito: com a ia_claude_todas ligada, a clínica passa ao Claude logo depois do aceite (antes, a OpenAI); e o 25
--      não manda o aviso de 30 dias da v13 a quem aceitou, mas manda a quem não aceitou.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/59_aceite_whatsapp_sql169_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
-- Um dia (hoje + d) às h horas em Brasília.
CREATE FUNCTION pg_temp.em(d int, h int) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT ((now() AT TIME ZONE 'America/Sao_Paulo')::date + d + make_time(h, 0, 0)) AT TIME ZONE 'America/Sao_Paulo' $$;
-- A chamada que tem de dar erro, com o trecho da mensagem.
CREATE FUNCTION pg_temp.recusa(p_cli text, p_hora timestamptz, p_trecho text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  PERFORM rx_termos_aceite_whatsapp(p_cli, p_hora);
  RETURN false;
EXCEPTION WHEN others THEN
  RETURN position(p_trecho IN SQLERRM) > 0;
END $$;
CREATE FUNCTION pg_temp.aceites(p_cli text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM aceites_documentos WHERE cliente_id = p_cli AND documento = 'termos' AND versao = '2026-12-v13' $$;

-- A v13 mudou anteontem (o aviso de 30 dias já pode sair hoje e amanhã).
UPDATE termos_versoes SET mudou_em = now() - interval '2 days' WHERE versao = '2026-12-v13';
UPDATE central_config SET valor = 'NAO' WHERE chave = 'ia_claude_interna';
UPDATE central_config SET valor = 'SIM' WHERE chave = 'ia_claude_todas';

-- As clínicas inventadas, todas na v12 e sem aviso da v13: W (vai aceitar pelo WhatsApp), J (já aceitou a v13 no
-- painel) e S (não aceita).
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos, interna) VALUES
  ('CLI-T169-W', 'w@clinica-t169.test', 'Clínica T169 W', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO'),
  ('CLI-T169-J', 'j@clinica-t169.test', 'Clínica T169 J', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO'),
  ('CLI-T169-S', 's@clinica-t169.test', 'Clínica T169 S', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
VALUES ('CLI-T169-J', 'termos', '2026-12-v13', 'painel_nova_versao', '203.0.113.9', 'Navegador de teste');

SELECT pg_temp.ok(rx_ia_escolher('CLI-T169-W', '10')->>'provedor' = 'openai', 'antes do aceite, a clínica fica na OpenAI');

-- 3) As recusas (antes de gravar).
SELECT pg_temp.ok(pg_temp.recusa('CLI-T169-NAO-EXISTE', now() - interval '1 hour', 'não existe'), 'recusa a clínica que não existe');
SELECT pg_temp.ok(pg_temp.recusa('CLI-T169-W', NULL, 'falta a hora'), 'recusa a hora vazia');
SELECT pg_temp.ok(pg_temp.recusa('CLI-T169-W', now() + interval '10 minutes', 'no futuro'), 'recusa a hora no futuro');
SELECT pg_temp.ok(pg_temp.recusa('CLI-T169-W', TIMESTAMP '2026-12-06 23:59' AT TIME ZONE 'America/Sao_Paulo', 'antes da publicação'),
  'recusa a hora antes da publicação da v13 (6/12 às 23h59 em Brasília)');
SELECT pg_temp.ok(pg_temp.aceites('CLI-T169-W') = 0, 'nenhuma recusa gravou nada');

-- 1) A gravação, com a hora verdadeira do ok (uma hora atrás).
CREATE TEMP TABLE t169_hora AS SELECT date_trunc('second', now() - interval '1 hour') AS hora;
SELECT pg_temp.ok((rx_termos_aceite_whatsapp('CLI-T169-W', (SELECT hora FROM t169_hora))->>'gravado')::boolean, 'grava o aceite');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM aceites_documentos a, t169_hora h WHERE a.cliente_id = 'CLI-T169-W' AND a.documento = 'termos'
    AND a.versao = '2026-12-v13' AND a.contexto = 'WhatsApp, confirmado pelo Jean' AND a.aceito_em = h.hora AND a.ip = '' AND a.user_agent = ''),
  'o aceite tem a versão, o canal "WhatsApp, confirmado pelo Jean" e a hora do ok, sem IP nem navegador');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM central_registro WHERE evento = 'termos_aceite_whatsapp' AND detalhe->>'cliente_id' = 'CLI-T169-W'),
  'uma linha no registro da Central');
SELECT pg_temp.ok(rx_termos_aceitou('CLI-T169-W', '2026-12-v13'), 'a clínica conta como quem aceitou a v13');
SELECT pg_temp.ok(pg_temp.recusa('CLI-T169-W', now() + interval '1 day', 'no futuro'), 'a recusa da hora no futuro vale também depois do aceite');

-- 2) Não duplica.
SELECT pg_temp.ok(NOT (rx_termos_aceite_whatsapp('CLI-T169-W', now() - interval '5 minutes')->>'gravado')::boolean
    AND pg_temp.aceites('CLI-T169-W') = 1, 'chamar de novo não grava outra linha');
SELECT pg_temp.ok(NOT (rx_termos_aceite_whatsapp('CLI-T169-J', now() - interval '5 minutes')->>'gravado')::boolean
    AND pg_temp.aceites('CLI-T169-J') = 1, 'quem já aceitou no painel fica como está');

-- 4) O efeito.
SELECT pg_temp.ok(rx_ia_escolher('CLI-T169-W', '10')->>'provedor' = 'claude' AND rx_ia_escolher('CLI-T169-W', '13')->>'provedor' = 'claude',
  'com o aceite, a clínica passa ao Claude na hora (10 e 13)');
SELECT pg_temp.ok(rx_ia_escolher('CLI-T169-S', '10')->>'provedor' = 'openai', 'quem não aceitou continua na OpenAI');
CREATE TEMP TABLE t169_rodada AS SELECT * FROM rx_termos_avisos_reservar(500, pg_temp.em(1, 10));
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM t169_rodada WHERE cliente_id IN ('CLI-T169-W', 'CLI-T169-J')),
  'o 25 não manda o aviso de 30 dias da v13 a quem aceitou (pelo WhatsApp ou no painel)');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM t169_rodada WHERE cliente_id = 'CLI-T169-S' AND versao = '2026-12-v13'),
  'e manda a quem não aceitou');

ROLLBACK;
