-- Teste do sql/169 (DEC-322): o aceite dos Termos 2026-12-v13 por WhatsApp, confirmado pelo Jean, num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no
-- fim. Só clínicas inventadas.
-- Confere:
--   1) a gravação: o aceite da v13 em aceites_documentos com a hora do ok (não a de agora), o contexto "WhatsApp,
--      confirmado pelo Jean", sem IP nem navegador, e uma linha no registro da Central;
--   2) não duplica: chamar de novo, ou para quem já aceitou a v13 por outro caminho, não grava outra linha;
--   3) as recusas: a clínica que não existe, o número fora do padrão do sql/157, o número em outro contexto, a hora vazia, a hora no futuro, a hora antes de a Anthropic entrar na v13
--      (9/12/2026, 0h em Brasília) e a hora em texto fora do formato AAAA-MM-DD HH:MM;
--   5) a hora em texto (a da lista do sql/169): lida em Brasília e gravada no fim do minuto (10:30 vira 10:30:59 de
--      Brasília, 13:30:59 em UTC), nunca antes do ok;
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
  PERFORM rx_termos_aceite_whatsapp(p_cli, p_hora, '41900000001');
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
SELECT pg_temp.ok(pg_temp.recusa('CLI-T169-W', TIMESTAMP '2026-12-08 23:59' AT TIME ZONE 'America/Sao_Paulo', 'antes de a Anthropic'),
  'recusa a hora antes de a Anthropic entrar na v13 (8/12 às 23h59 em Brasília)');
CREATE FUNCTION pg_temp.recusa_texto(p_cli text, p_hora text, p_trecho text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  PERFORM rx_termos_aceite_whatsapp_texto(p_cli, p_hora, '41900000001');
  RETURN false;
EXCEPTION WHEN others THEN
  RETURN position(p_trecho IN SQLERRM) > 0;
END $$;
SELECT pg_temp.ok(pg_temp.recusa_texto('CLI-T169-W', '2026-12-09T17:30:00Z', 'formato') AND pg_temp.recusa_texto('CLI-T169-W', '2026-12-09 14:30-03', 'formato')
    AND pg_temp.recusa_texto('CLI-T169-W', '09/12/2026 14:30', 'formato') AND pg_temp.recusa_texto('CLI-T169-W', '', 'formato'),
  'recusa a hora em texto fora do formato AAAA-MM-DD HH:MM (com fuso, com T, no formato brasileiro, vazia)');
CREATE FUNCTION pg_temp.recusa_numero(p_num text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  PERFORM rx_termos_aceite_whatsapp('CLI-T169-W', now() - interval '1 hour', p_num);
  RETURN false;
EXCEPTION WHEN others THEN
  RETURN position('número de onde veio o ok' IN SQLERRM) > 0;
END $$;
SELECT pg_temp.ok(pg_temp.recusa_numero(NULL), 'recusa sem o número');
SELECT pg_temp.ok(pg_temp.recusa_numero(''), 'recusa o número vazio');
SELECT pg_temp.ok(pg_temp.recusa_numero('90000001'), 'recusa o número sem o DDD');
SELECT pg_temp.ok(pg_temp.recusa_numero('01900000001'), 'recusa o DDD com zero');
SELECT pg_temp.ok(pg_temp.recusa_numero('41800000001'), 'recusa 9 dígitos que não começam com 9');
-- A coluna whatsapp continua vazia nos outros contextos (a restrição do sql/139, alargada só para o aceite por WhatsApp).
CREATE FUNCTION pg_temp.recusa_coluna() RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, whatsapp)
  VALUES ('CLI-T169-S', 'termos', '2026-12-v13', 'painel_nova_versao', '', '', '41900000001');
  RETURN false;
EXCEPTION WHEN check_violation THEN RETURN true;
END $$;
SELECT pg_temp.ok(pg_temp.recusa_coluna(), 'o número só entra no aceite por WhatsApp (e no cadastro_conta), nunca em outro contexto');
SELECT pg_temp.ok(pg_temp.aceites('CLI-T169-W') = 0, 'nenhuma recusa gravou nada');

-- 1) A gravação, com a hora verdadeira do ok (uma hora atrás).
CREATE TEMP TABLE t169_hora AS SELECT date_trunc('second', now() - interval '1 hour') AS hora;
SELECT pg_temp.ok((rx_termos_aceite_whatsapp('CLI-T169-W', (SELECT hora FROM t169_hora), '+55 (41) 90000-0001')->>'gravado')::boolean, 'grava o aceite');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM aceites_documentos a, t169_hora h WHERE a.cliente_id = 'CLI-T169-W' AND a.documento = 'termos'
    AND a.versao = '2026-12-v13' AND a.contexto = 'WhatsApp, confirmado pelo Jean' AND a.aceito_em = h.hora AND a.ip = '' AND a.user_agent = ''
    AND a.whatsapp = '41900000001' AND a.nome = '' AND a.email = ''),
  'o aceite tem a versão, o canal "WhatsApp, confirmado pelo Jean", a hora do ok e o número (só dígitos, sem o 55), sem IP nem navegador');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM central_registro WHERE evento = 'termos_aceite_whatsapp' AND detalhe->>'cliente_id' = 'CLI-T169-W'),
  'uma linha no registro da Central');
SELECT pg_temp.ok(rx_termos_aceitou('CLI-T169-W', '2026-12-v13'), 'a clínica conta como quem aceitou a v13');
SELECT pg_temp.ok(pg_temp.recusa('CLI-T169-W', now() + interval '1 day', 'no futuro'), 'a recusa da hora no futuro vale também depois do aceite');

-- 5) A hora em texto: Brasília, no fim do minuto (a T, que aceita assim).
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos, interna)
VALUES ('CLI-T169-T', 't@clinica-t169.test', 'Clínica T169 T', 'Ativo', 'SIM', 'contratado', '2026-12-v12', 'NAO');
-- Uma chamada por comando: a ordem dentro de um AND não é garantida.
SELECT pg_temp.ok((rx_termos_aceite_whatsapp_texto('CLI-T169-T', '2026-12-09 10:30', '4133330000')->>'gravado')::boolean, 'grava o aceite pela hora em texto');
SELECT pg_temp.ok((SELECT aceito_em = TIMESTAMPTZ '2026-12-09 13:30:59+00' FROM aceites_documentos WHERE cliente_id = 'CLI-T169-T' AND versao = '2026-12-v13'),
  '"2026-12-09 10:30" (Brasília) vira 13:30:59 em UTC: o fim do minuto, nunca antes do ok');

-- 2) Não duplica.
SELECT pg_temp.ok(NOT (rx_termos_aceite_whatsapp('CLI-T169-W', now() - interval '5 minutes', '41900000001')->>'gravado')::boolean, 'chamar de novo devolve "não gravado"');
SELECT pg_temp.ok(pg_temp.aceites('CLI-T169-W') = 1, 'e não grava outra linha');
SELECT pg_temp.ok(NOT (rx_termos_aceite_whatsapp('CLI-T169-J', now() - interval '5 minutes', '41900000001')->>'gravado')::boolean, 'quem já aceitou no painel: "não gravado"');
SELECT pg_temp.ok(pg_temp.aceites('CLI-T169-J') = 1, 'e fica com o aceite do painel, só ele');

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
