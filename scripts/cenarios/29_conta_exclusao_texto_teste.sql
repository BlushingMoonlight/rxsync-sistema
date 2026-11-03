-- Teste do sql/091 (pente fino da camada 4, T-03): o texto do "Cancelar e excluir a conta" de quem ainda não foi ao ar
-- não diz mais que a taxa de implantação não é devida antes do go-live (os Termos v8, cláusula 11.1, cobram a
-- Implantação completa junto com a primeira mensalidade). Num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os dados são de teste.
-- Confere: depois de 7 dias do aceite, o texto fala só que a equipe conversa sobre o que foi pago; até 7 dias, continua a
-- devolução integral da cláusula 4.8; nenhum caso fala em "taxa de implantação" nem cita a cláusula 11.1.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/29_conta_exclusao_texto_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

INSERT INTO cadastro (cliente_id, nome_exibicao, email, plano, valor_mensal, valor_setup, implantacao_completa, ativo, status, modalidade, _ciclo, data_aceite)
VALUES ('CLI-EXC-VELHO', 'Clínica Antiga', 'velho@clinica.test', 'Essencial', '299', '999', 'SIM', 'NAO', 'Aguardando dados', 'contratado', 'mensal',
        to_char((now() AT TIME ZONE 'America/Sao_Paulo') - interval '20 days', 'YYYY-MM-DD HH24:MI:SS')),
       ('CLI-EXC-NOVO', 'Clínica Nova', 'novo@clinica.test', 'Essencial', '299', '999', 'SIM', 'NAO', 'Pago', 'contratado', 'mensal',
        to_char((now() AT TIME ZONE 'America/Sao_Paulo') - interval '2 days', 'YYYY-MM-DD HH24:MI:SS'));

SELECT pg_temp.ok(rx_conta_exclusao_caso('CLI-EXC-VELHO') ->> 'caso' = 'sem_golive', 'aceite de 20 dias, sem go-live: o caso é "sem go-live"');
SELECT pg_temp.ok(rx_conta_exclusao_caso('CLI-EXC-VELHO') ->> 'texto' NOT LIKE '%taxa de implantação%'
  AND rx_conta_exclusao_caso('CLI-EXC-VELHO') ->> 'texto' NOT LIKE '%11.1%',
  'depois de 7 dias: o texto não fala da taxa de implantação nem da cláusula 11.1 (os Termos v8 cobram a Implantação completa antes do go-live)');
SELECT pg_temp.ok(rx_conta_exclusao_caso('CLI-EXC-VELHO') ->> 'texto' LIKE '%Sobre o que já foi pago, a nossa equipe fala com você.%'
  AND rx_conta_exclusao_caso('CLI-EXC-VELHO') ->> 'texto' LIKE '%Os dados são apagados 15 dias depois.%', 'depois de 7 dias: o resto do texto continua igual');
SELECT pg_temp.ok(rx_conta_exclusao_caso('CLI-EXC-NOVO') ->> 'texto' LIKE '%devolvido integralmente em até 10 dias (cláusula 4.8)%'
  AND (rx_conta_exclusao_caso('CLI-EXC-NOVO') ->> 'arrependimento')::boolean, 'até 7 dias do aceite: a devolução integral (cláusula 4.8) continua');
ROLLBACK;
