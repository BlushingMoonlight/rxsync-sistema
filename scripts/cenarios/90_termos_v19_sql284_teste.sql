-- Teste do sql/284 (os Termos 2027-01-v19 e a Política v44, DEC-494), num banco LOCAL com tudo aplicado (o banco-modelo dos
-- cenários). Tudo numa transação desfeita no fim; só dados inventados.
-- Confere: a v19 com a data do documento e o que muda; antes da data, a atual é a v18; quem aceitou a v18 fica pendente da
-- v19; a Política vigente é a v44, com a v43 aceita; e o arquivo pode rodar de novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/90_termos_v19_sql284_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

SELECT pg_temp.ok((SELECT publicada_em = '2027-01-04' AND mudancas::text LIKE '%6.5 e 19.3%' AND mudancas::text LIKE '%9.1, 9.2 e 9.4%'
  FROM termos_versoes WHERE versao = '2027-01-v19'), 'a v19 entrou, com a data do documento e o que muda');
SELECT pg_temp.ok((rx_termos_atual('2027-01-03')).versao = '2026-12-v18', 'antes da data: a atual continua a v18');
SELECT pg_temp.ok((rx_termos_atual('2027-01-04')).versao = '2027-01-v19', 'a partir da data: a atual é a v19');
\ir ../../sql/284_termos_v19_e_politica_v44.sql
SELECT pg_temp.ok((SELECT count(*) FROM termos_versoes WHERE versao = '2027-01-v19') = 1, 'pode rodar de novo: a v19 entra uma vez');
SELECT pg_temp.ok(rx_politica_vigente() = '{"versao": "2027-01-v44", "aceitas": ["2026-12-v43", "2027-01-v44"]}'::jsonb, 'a Política vigente é a v44, com a v43 aceita');

INSERT INTO cadastro (cliente_id, email, status, ativo, data_golive, versao_termos)
VALUES ('CLI-T284A', 'a@clinica-t284.test', 'Ativo', 'SIM', '2026-12-01', '2026-12-v18');
SELECT pg_temp.ok(rx_termos_vigente_clinica('CLI-T284A', '2027-01-05')::text LIKE '%2027-01-v19%', 'quem aceitou a v18 vê a v19 como a versão nova');

ROLLBACK;
