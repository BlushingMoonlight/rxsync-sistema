-- Teste do sql/140 (a Política v31, DEC-288). Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o
-- banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os dados são inventados.
-- Confere: a vigente é a v31; a v30 continua aceita (quem abriu a página de criar a conta antes da troca); a v29 e a
-- versão desconhecida viram a vigente.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/50_politica_sql140_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.pedir(p_email text, p_tel text, p_politica text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta('conta_pedir', jsonb_build_object('nome', 'Pessoa Inventada', 'email', p_email, 'whatsapp', p_tel, 'aceite', true,
    'versao_termos', '2026-12-v12', 'versao_politica', p_politica), '9.9.14.' || right(p_tel, 1), 'iPhone · Safari');
$$;
CREATE FUNCTION pg_temp.politica(p_email text) RETURNS text LANGUAGE sql AS $$
  SELECT aceite->>'versao_politica' FROM conta_codigos WHERE email_hash = rx_central_sha(p_email) ORDER BY id DESC LIMIT 1;
$$;

SELECT pg_temp.ok(rx_politica_vigente()->>'versao' = '2026-12-v31', 'a Política vigente é a v31');
SELECT pg_temp.ok(rx_politica_vigente()->'aceitas' = '["2026-12-v30", "2026-12-v31"]'::jsonb, 'aceitas: a v30 e a v31');
SELECT pg_temp.pedir('p31@clinica-t140.test', '41999994101', '2026-12-v31');
SELECT pg_temp.pedir('p30@clinica-t140.test', '41999994102', '2026-12-v30');
SELECT pg_temp.pedir('p29@clinica-t140.test', '41999994103', '2026-12-v29');
SELECT pg_temp.pedir('pxx@clinica-t140.test', '41999994104', 'v-qualquer');
SELECT pg_temp.ok(pg_temp.politica('p31@clinica-t140.test') = '2026-12-v31' AND pg_temp.politica('p30@clinica-t140.test') = '2026-12-v30',
  'a v31 e a v30 que a página mandou ficam gravadas');
SELECT pg_temp.ok(pg_temp.politica('p29@clinica-t140.test') = '2026-12-v31' AND pg_temp.politica('pxx@clinica-t140.test') = '2026-12-v31',
  'a v29 e a versão desconhecida viram a v31');
ROLLBACK;
