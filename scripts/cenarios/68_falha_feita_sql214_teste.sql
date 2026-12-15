-- Teste do sql/214 (DEC-397): a falha dada por feita (rx_central_falha_feita, sql/208) não volta a zero antes de fechar.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; os nomes das falhas são inventados.
-- Confere: a falha do e-mail feita fecha no 01 mesmo depois de outra falha do 24 zerar a sequência (e de uma rodada do 24
-- com erro no mesmo nó), com o estado "voltou"; a mesma falha que se repete depois de feita continua aberta; a outra
-- falha do 24, sem os 3 sucessos, continua aberta.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/68_falha_feita_sql214_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM central_falhas_estado WHERE workflow = '24 - Clientes - Painel da clínica';

SELECT rx_central_falha_registrar('24 - Clientes - Painel da clínica', 'Atualizar e-mail no Asaas CLI-X214', '1', 'email_asaas_CLI-X214');
SELECT rx_central_falha_registrar('24 - Clientes - Painel da clínica', 'Atualizar e-mail no Asaas CLI-Y214', '2', 'email_asaas_CLI-Y214');
-- as duas falharam há uma hora (no teste, tudo roda no mesmo instante)
UPDATE central_falhas_estado SET ultima_em = now() - interval '1 hour', primeira_em = now() - interval '1 hour'
 WHERE workflow = '24 - Clientes - Painel da clínica';

-- o e-mail da X chegou ao Asaas; a Y, não
SELECT pg_temp.ok(rx_central_falha_feita('24 - Clientes - Painel da clínica', 'email_asaas_CLI-X214') = 1, 'a falha da X dada por feita');
-- na hora do meio: outra falha do 24 (zera a sequência das abertas) e uma rodada com erro no nó da X
SELECT rx_central_falha_registrar('24 - Clientes - Painel da clínica', 'Ler cadastro', '3', 'outro_erro_214');
SELECT rx_central_rodada_ok('24 - Clientes - Painel da clínica', '4', true, '["Atualizar e-mail no Asaas CLI-X214"]');
SELECT pg_temp.ok((SELECT sucessos = 0 AND feita_em IS NOT NULL FROM central_falhas_estado WHERE tipo = 'email_asaas_CLI-X214'),
  'a sequência da X voltou a zero, mas o feita_em ficou');

CREATE TEMP TABLE v AS SELECT * FROM rx_central_falhas_vigiar();
SELECT pg_temp.ok((SELECT count(*) FROM v WHERE evento = 'falha_voltou' AND tipo = 'email_asaas_CLI-X214') = 1, 'o 01 fecha a falha da X, com o "Voltou a funcionar"');
SELECT pg_temp.ok((SELECT resolvida_em IS NOT NULL AND sucessos >= 3 FROM central_falhas_estado WHERE tipo = 'email_asaas_CLI-X214'), 'a X fecha com o estado "voltou"');
SELECT pg_temp.ok((SELECT resolvida_em IS NULL FROM central_falhas_estado WHERE tipo = 'email_asaas_CLI-Y214'), 'a Y continua aberta');
SELECT pg_temp.ok((SELECT resolvida_em IS NULL FROM central_falhas_estado WHERE tipo = 'outro_erro_214'), 'a outra falha do 24 continua aberta');

-- a mesma falha que se repete depois de dada por feita continua aberta
UPDATE central_falhas_estado SET ultima_em = now() - interval '1 hour' WHERE tipo = 'email_asaas_CLI-Y214';
SELECT rx_central_falha_feita('24 - Clientes - Painel da clínica', 'email_asaas_CLI-Y214');
UPDATE central_falhas_estado SET feita_em = now() - interval '30 minutes' WHERE tipo = 'email_asaas_CLI-Y214';
SELECT rx_central_falha_registrar('24 - Clientes - Painel da clínica', 'Atualizar e-mail no Asaas CLI-Y214', '5', 'email_asaas_CLI-Y214');
SELECT * FROM rx_central_falhas_vigiar();
SELECT pg_temp.ok((SELECT resolvida_em IS NULL FROM central_falhas_estado WHERE tipo = 'email_asaas_CLI-Y214'), 'a falha que se repete depois de feita continua aberta');
ROLLBACK;
