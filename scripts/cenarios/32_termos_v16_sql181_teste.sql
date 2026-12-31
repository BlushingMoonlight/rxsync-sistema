-- Teste do sql/181 (os Termos 2026-12-v16, DEC-339), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o
-- banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: a v16 está na termos_versoes com a data do documento e o que muda; antes da data, a versão atual continua a
-- v15; a partir dela, a atual é a v16, e a clínica que aceitou a v15 fica pendente da v16.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/32_termos_v16_sql181_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

SELECT pg_temp.ok((SELECT publicada_em = '2026-12-11' AND mudancas::text LIKE '%responsável técnico%' AND mudancas::text LIKE '%Sobre a clínica%'
  FROM termos_versoes WHERE versao = '2026-12-v16'), 'a v16 entrou, com a data do documento e o que muda');
SELECT pg_temp.ok((rx_termos_atual('2026-12-10')).versao = '2026-12-v15', 'antes da data: a atual continua a v15');
SELECT pg_temp.ok((rx_termos_atual('2026-12-11')).versao = '2026-12-v16', 'a partir da data: a atual é a v16');
\ir ../../sql/181_termos_v16.sql
SELECT pg_temp.ok((SELECT count(*) FROM termos_versoes WHERE versao = '2026-12-v16') = 1, 'pode rodar de novo: a v16 entra uma vez');

INSERT INTO cadastro (cliente_id, email, status, ativo, data_golive, versao_termos)
VALUES ('CLI-T181A', 'a@clinica-t181.test', 'Ativo', 'SIM', '2026-12-01', '2026-12-v15');
SELECT pg_temp.ok(rx_termos_vigente_clinica('CLI-T181A', '2026-12-12')::text LIKE '%2026-12-v16%', 'quem aceitou a v15 vê a v16 como a versão nova');

ROLLBACK;
