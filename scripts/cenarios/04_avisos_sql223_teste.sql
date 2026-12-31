-- Teste do sql/223 (DEC-406): no aviso "E-mail recebido", só o mesmo e-mail junta em "N vezes" (o mesmo remetente e o
-- mesmo assunto ou a mesma mensagem, pelas marcas do workflow 41); e-mails diferentes da mesma clínica são avisos
-- separados; o aviso sem as marcas nunca junta; os outros tipos seguem o sql/220. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os
-- domínios e as marcas são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_avisos_sql223_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.nl() RETURNS int LANGUAGE sql AS $$ SELECT count(*)::int FROM central_avisos WHERE lido_em IS NULL AND tipo = 'email_recebido' $$;
CREATE FUNCTION pg_temp.em(p_de text, p_assunto text, p_msg text) RETURNS bigint LANGUAGE sql AS $$
  SELECT rx_central_aviso_gravar('suporte', 'email_recebido', '', '📧 Chegou e-mail de alguém @' || p_de || '. Leia no Resend (Emails › Received). (assunto #' || p_assunto || ', mensagem #' || p_msg || ')', '') $$;
DELETE FROM central_avisos;
-- A junção dos repetidos e os pares valem para o que pede ação. Desde o sql/298 (DEC-520), quase tudo daqui nasce lido: neste teste
-- (transação desfeita), tudo o que não é da lista de registro do sql/220 volta a pedir ação, para provar o mecanismo.
CREATE OR REPLACE FUNCTION rx_aviso_pede_acao(p_tipo text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(p_tipo, '') NOT IN ('pagamento_confirmado', 'whatsapp_voltou', 'reativado_apos_atraso', 'falha_voltou') $$;

-- 1) as marcas
SELECT pg_temp.ok((SELECT assunto = 'aaaa0001' AND mensagem = 'bbbb0001' AND resto LIKE '%@clinica-x.com.br%' FROM rx_aviso_email_marcas('📧 Chegou e-mail de alguém @clinica-x.com.br. Leia no Resend (Emails › Received). (assunto #aaaa0001, mensagem #bbbb0001)')), 'lê o remetente e as duas marcas');
SELECT pg_temp.ok((SELECT assunto IS NULL AND mensagem = 'bbbb0001' FROM rx_aviso_email_marcas('x (assunto #-, mensagem #bbbb0001)')), 'o assunto vazio fica nulo');
SELECT pg_temp.ok((SELECT resto IS NULL FROM rx_aviso_email_marcas('📧 Chegou e-mail de alguém @clinica-x.com.br. Leia no Resend (Emails › Received).')), 'o texto antigo, sem marcas, fica sem marcas');

-- 2) e-mails diferentes da mesma clínica: avisos separados
SELECT pg_temp.em('clinica-x.com.br', 'aaaa0001', 'bbbb0001');
SELECT pg_temp.em('clinica-x.com.br', 'aaaa0002', 'bbbb0002');
SELECT pg_temp.ok(pg_temp.nl() = 2, 'dois e-mails diferentes da mesma clínica: dois avisos');

-- 3) o mesmo e-mail repetido junta: o mesmo assunto, ou a mesma mensagem
SELECT pg_temp.em('clinica-x.com.br', 'aaaa0001', 'bbbb0009');
SELECT pg_temp.ok(pg_temp.nl() = 2 AND (SELECT vezes FROM central_avisos WHERE lido_em IS NULL AND texto LIKE '%bbbb0009%') = 2, 'o mesmo assunto junta: 2 vezes');
SELECT pg_temp.em('clinica-x.com.br', 'aaaa0009', 'bbbb0002');
SELECT pg_temp.ok(pg_temp.nl() = 2 AND (SELECT vezes FROM central_avisos WHERE lido_em IS NULL AND texto LIKE '%aaaa0009%') = 2, 'a mesma mensagem junta: 2 vezes');
SELECT pg_temp.em('clinica-x.com.br', 'aaaa0001', 'bbbb0001');
SELECT pg_temp.ok(pg_temp.nl() = 2 AND (SELECT vezes FROM central_avisos WHERE lido_em IS NULL AND texto LIKE '%aaaa0001, mensagem #bbbb0001%') = 3, 'o terceiro do mesmo assunto: 3 vezes');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'email_recebido') = 5, 'nada apagado: os antigos ficam no Histórico');

-- 4) outro remetente com o mesmo assunto é outro e-mail
SELECT pg_temp.em('clinica-y.com.br', 'aaaa0001', 'bbbb0001');
SELECT pg_temp.ok(pg_temp.nl() = 3, 'outra clínica, mesmo assunto: outro aviso');

-- 5) assunto e mensagem vazios ("-") não juntam pelo vazio
SELECT pg_temp.em('clinica-z.com.br', '-', '-');
SELECT pg_temp.em('clinica-z.com.br', '-', '-');
SELECT pg_temp.ok(pg_temp.nl() = 5, 'sem assunto e sem mensagem: cada um é um aviso');

-- 6) o texto antigo, sem as marcas, nunca junta
SELECT rx_central_aviso_gravar('suporte', 'email_recebido', '', '📧 Chegou e-mail de alguém @clinica-w.com.br. Leia no Resend (Emails › Received).', '');
SELECT rx_central_aviso_gravar('suporte', 'email_recebido', '', '📧 Chegou e-mail de alguém @clinica-w.com.br. Leia no Resend (Emails › Received).', '');
SELECT pg_temp.ok(pg_temp.nl() = 7, 'o texto antigo: cada e-mail é um aviso');

-- 7) os outros tipos seguem o sql/220
SELECT rx_central_aviso_gravar('alertas', 'lembrete_nao_saiu', 'CLI-901', 'Lembrete não saiu (inventado 1)', '');
SELECT rx_central_aviso_gravar('alertas', 'lembrete_nao_saiu', 'CLI-901', 'Lembrete não saiu (inventado 2)', '');
SELECT pg_temp.ok((SELECT vezes FROM central_avisos WHERE lido_em IS NULL AND tipo = 'lembrete_nao_saiu') = 2, 'o repetido de outro tipo da mesma clínica junta, como antes');
ROLLBACK;
