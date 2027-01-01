-- Teste do sql/284 (os Termos 2026-12-v19 e a Política v44, DEC-494), num banco LOCAL com tudo aplicado (o banco-modelo dos
-- cenários). Tudo numa transação desfeita no fim; só dados inventados.
-- Confere: a v19 com a data do documento e o que muda; antes da data, a atual é a v18; quem aceitou a v18 fica pendente da
-- v19; a Política vigente é a v44, com a v43 aceita; e o arquivo pode rodar de novo.
-- O aviso automático (DEC-501): desligado, no dia seguinte às 9h nada é reservado nem gravado (nem a clínica sem e-mail
-- válido, nem a reserva antiga que falhou), e sem aviso os 30 dias não contam; ligado, volta a reservar; e o aviso à mão
-- registra o dia e os 30 dias.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/90_termos_v19_sql284_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- As versões que vieram depois (a v20 do sql/330) saem desta cópia: aqui se confere a v19 como a mais nova.
DELETE FROM termos_versoes WHERE rx_termos_num(versao) > 19;
SELECT pg_temp.ok((SELECT publicada_em = '2026-12-24' AND mudancas::text LIKE '%6.5 e 19.3%' AND mudancas::text LIKE '%9.1, 9.2 e 9.4%'
  FROM termos_versoes WHERE versao = '2026-12-v19'), 'a v19 entrou, com a data do documento e o que muda');
SELECT pg_temp.ok((rx_termos_atual('2026-12-23')).versao = '2026-12-v18', 'antes da data: a atual continua a v18');
SELECT pg_temp.ok((rx_termos_atual('2026-12-24')).versao = '2026-12-v19', 'a partir da data: a atual é a v19');
\ir ../../sql/284_termos_v19_e_politica_v44.sql
SELECT pg_temp.ok((SELECT count(*) FROM termos_versoes WHERE versao = '2026-12-v19') = 1, 'pode rodar de novo: a v19 entra uma vez');
SELECT pg_temp.ok(rx_politica_vigente() = '{"versao": "2026-12-v44", "aceitas": ["2026-12-v43", "2026-12-v44"]}'::jsonb, 'a Política vigente é a v44, com a v43 aceita');

INSERT INTO cadastro (cliente_id, email, status, ativo, data_golive, versao_termos)
VALUES ('CLI-T284A', 'a@clinica-t284.test', 'Ativo', 'SIM', '2026-12-01', '2026-12-v18');
SELECT pg_temp.ok(rx_termos_vigente_clinica('CLI-T284A', '2026-12-25')::text LIKE '%2026-12-v19%', 'quem aceitou a v18 vê a v19 como a versão nova');

-- O aviso automático desligado (DEC-501).
SELECT pg_temp.ok((SELECT valor = 'NAO' AND so_por_sql FROM central_config WHERE chave = 'termos_aviso_automatico'), 'o ajuste nasce desligado e só muda por SQL');
INSERT INTO cadastro (cliente_id, email, status, ativo, versao_termos) VALUES
  ('CLI-T284B', 'sem-arroba', 'Ativo', 'SIM', '2026-12-v18'), ('CLI-T284C', 'c@clinica-t284.test', 'Ativo', 'SIM', '2026-12-v18'),
  ('CLI-T284D', 'd@clinica-t284.test', 'Ativo', 'SIM', '2026-12-v18');
INSERT INTO termos_avisos (cliente_id, versao, email, reservado_em, tentativas, ultimo_erro) VALUES
  ('CLI-T284C', '2026-12-v19', 'c@clinica-t284.test', '2026-12-25 08:00-03', 2, 'statusCode 500'),
  ('CLI-T284C', '2026-12-v18', 'c@clinica-t284.test', '2026-12-22 08:00-03', 2, 'statusCode 500');
UPDATE termos_versoes SET mudou_em = '2026-12-24 20:00-03' WHERE versao = '2026-12-v19';
CREATE TEMP TABLE t_antes AS SELECT * FROM termos_avisos;
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, '2026-12-25 09:00-03')), 'desligado: no dia seguinte, às 9h, nada é reservado');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, '2027-01-04 09:00-03')), 'desligado: nem dias depois');
SELECT pg_temp.ok(NOT EXISTS ((TABLE termos_avisos EXCEPT TABLE t_antes) UNION ALL (TABLE t_antes EXCEPT TABLE termos_avisos)), 'desligado: nenhuma linha nova nem mudada na termos_avisos');
SELECT pg_temp.ok((SELECT NOT (r->>'valendo')::boolean AND r->>'clientes_desde' IS NULL AND r->'aceitas' ? '2026-12-v18' FROM rx_termos_vigente_clinica('CLI-T284A', '2027-06-30') r), 'sem aviso, os 30 dias não contam: meses depois, ela segue na v18');
SAVEPOINT sem_linha;
DELETE FROM central_config WHERE chave = 'termos_aviso_automatico';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_termos_avisos_reservar(500, '2026-12-25 09:00-03')), 'sem a linha do ajuste, também nada sai');
ROLLBACK TO sem_linha;
-- O aviso à mão.
SELECT pg_temp.ok(rx_termos_aviso_manual('2026-12-v19', '2026-12-26', ARRAY['CLI-T284D']) = 1, 'o aviso à mão é registrado');
SELECT pg_temp.ok(NOT (rx_termos_vigente_clinica('CLI-T284D', '2027-01-25')->>'valendo')::boolean AND (rx_termos_vigente_clinica('CLI-T284D', '2027-01-26')->>'valendo')::boolean, 'o aviso de 26/12 vale depois de 25/01/2027');
-- Ligado, volta a reservar.
UPDATE central_config SET valor = 'SIM' WHERE chave = 'termos_aviso_automatico';
CREATE TEMP TABLE t_ligado AS SELECT * FROM rx_termos_avisos_reservar(500, '2026-12-25 09:00-03');
SELECT pg_temp.ok((SELECT array_agg(cliente_id ORDER BY cliente_id) FROM t_ligado WHERE cliente_id LIKE 'CLI-T284%') = ARRAY['CLI-T284A', 'CLI-T284B', 'CLI-T284C'], 'ligado: volta a reservar (e a avisar da clínica sem e-mail válido), sem repetir a avisada à mão');

ROLLBACK;
