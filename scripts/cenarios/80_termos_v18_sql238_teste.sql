-- Teste do sql/238 (os Termos 2026-12-v18, DEC-428), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o
-- banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: a v18 está na termos_versoes com a data do documento e o que muda; antes da data, a versão atual continua a
-- v17; a partir dela, a atual é a v18, e a clínica que aceitou a v17 fica pendente da v18.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/80_termos_v18_sql238_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

SELECT pg_temp.ok((SELECT publicada_em = '2026-12-21' AND mudancas::text LIKE '%item 8%' AND mudancas::text LIKE '%item 7%'
  FROM termos_versoes WHERE versao = '2026-12-v18'), 'a v18 entrou, com a data do documento e o que muda');
SELECT pg_temp.ok((rx_termos_atual('2026-12-20')).versao = '2026-12-v17', 'antes da data: a atual continua a v17');
SELECT pg_temp.ok((rx_termos_atual('2026-12-21')).versao = '2026-12-v18', 'a partir da data: a atual é a v18');
\ir ../../sql/238_termos_v18.sql
SELECT pg_temp.ok((SELECT count(*) FROM termos_versoes WHERE versao = '2026-12-v18') = 1, 'pode rodar de novo: a v18 entra uma vez');

INSERT INTO cadastro (cliente_id, email, status, ativo, data_golive, versao_termos)
VALUES ('CLI-T238A', 'a@clinica-t238.test', 'Ativo', 'SIM', '2026-12-01', '2026-12-v17');
SELECT pg_temp.ok(rx_termos_vigente_clinica('CLI-T238A', '2026-12-22')::text LIKE '%2026-12-v18%', 'quem aceitou a v17 vê a v18 como a versão nova');

ROLLBACK;
