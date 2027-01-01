-- Teste do sql/330 (os Termos 2026-12-v20 e a Política v48, DEC-561), num banco LOCAL com tudo aplicado (o banco-modelo dos
-- cenários). Tudo numa transação desfeita no fim; só dados inventados.
-- Confere: a v20 com a data e o que muda; antes da data, a atual é a v19; a Política v48, com a v47 aceita; o arquivo roda de
-- novo; nenhum aviso sai sozinho; quem foi avisado da v19 não passa à v20 sozinho, e o aviso à mão da v20 conta os 30 dias dela.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/99_termos_v20_sql330_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

DELETE FROM termos_versoes WHERE rx_termos_num(versao) > 20;
SELECT pg_temp.ok((SELECT publicada_em = '2026-12-31' AND jsonb_array_length(mudancas) = 4 AND mudancas::text LIKE '%8.4%' AND mudancas::text LIKE '%13.1%'
  AND mudancas::text LIKE '%5.6%' AND mudancas::text LIKE '%6.5%' FROM termos_versoes WHERE versao = '2026-12-v20'), 'a v20 entrou, com a data do documento e o que muda');
SELECT pg_temp.ok((rx_termos_atual('2026-12-30')).versao = '2026-12-v19', 'antes da data: a atual continua a v19');
SELECT pg_temp.ok((rx_termos_atual('2026-12-31')).versao = '2026-12-v20', 'a partir da data: a atual é a v20');
\ir ../../sql/330_termos_v20_e_politica_v48.sql
SELECT pg_temp.ok((SELECT count(*) FROM termos_versoes WHERE versao = '2026-12-v20') = 1, 'pode rodar de novo: a v20 entra uma vez');
SELECT pg_temp.ok(rx_politica_vigente()->>'versao' = '2026-12-v48' AND (rx_politica_vigente()->'aceitas') ? '2026-12-v47', 'a Política vigente é a v48, com a v47 aceita');

INSERT INTO cadastro (cliente_id, email, status, ativo, versao_termos) VALUES ('CLI-T330A', 'a@clinica-t330.test', 'Ativo', 'SIM', '2026-12-v17');
INSERT INTO termos_avisos (cliente_id, versao, email, versao_antes, enviado_em, vale_em, origem)
VALUES ('CLI-T330A', '2026-12-v19', 'a@clinica-t330.test', '2026-12-v17', '2026-12-31 12:00-03', '2027-01-30', 'manual');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, '2027-01-04 09:00-03')), 'nenhum e-mail sai sozinho');
SELECT pg_temp.ok((SELECT r->>'versao' = '2026-12-v20' AND NOT (r->>'valendo')::boolean AND r->>'clientes_desde' IS NULL AND r->'aceitas' ? '2026-12-v17'
  FROM rx_termos_vigente_clinica('CLI-T330A', '2027-06-30') r), 'avisada só da v19: a v20 fica pendente, sem data, e a clínica segue na que aceitou');
SELECT pg_temp.ok(rx_termos_aviso_manual('2026-12-v20', '2027-01-01', ARRAY['CLI-T330A']) = 1, 'o aviso à mão da v20 é registrado');
SELECT pg_temp.ok(NOT (rx_termos_vigente_clinica('CLI-T330A', '2027-01-31')->>'valendo')::boolean AND (rx_termos_vigente_clinica('CLI-T330A', '2027-02-01')->>'valendo')::boolean, 'o aviso de 01/01 vale depois de 31/01/2027');
ROLLBACK;
