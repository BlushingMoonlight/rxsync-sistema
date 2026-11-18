-- Teste do sql/103 (DEC-215, a D-R1 da retomada do pente fino de 18/11/2026), num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: no plano anual à vista, o "Reativar" aceita o vencimento sugerido (o que a clínica tinha mais os dias
-- congelados), mesmo depois dos 90 dias, e recusa depois dele; no plano mensal, continua até 90 dias.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_reativar_anual_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql
\i scripts/cenarios/04_clientes_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('editar_situacao', 'editar_empresa');
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.hoje(p int DEFAULT 0) RETURNS text LANGUAGE sql AS $$ SELECT ((now() AT TIME ZONE 'America/Sao_Paulo')::date + p)::text $$;
CREATE FUNCTION pg_temp.reativar(p_venc text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_clinicas('cliente_descongelar', repeat('1', 64), jsonb_build_object('cliente_id', 'CLI-TESTE-ESS', 'confirmacao', 'CONFIRMAR',
    'confirmacao_nome', 'Clínica Teste Essencial', 'vencimento', p_venc), '10.0.0.1', 'iPad · Safari') -> 'resposta' $$;

-- congelada há 10 dias; o próximo vencimento era daqui a 200 dias (assinatura anual): o sugerido é daqui a 210 dias
UPDATE cadastro SET status = 'Congelado', ativo = 'NAO', congelado_em = pg_temp.hoje(-10), congelado_ate = pg_temp.hoje(80),
       congelado_status_antes = 'Ativo', congelado_proximo_venc = pg_temp.hoje(200), _ciclo = 'anual', _forma_pagamento = 'avista'
 WHERE cliente_id = 'CLI-TESTE-ESS';
SELECT pg_temp.ok((rx_central_tela_cliente('CLI-TESTE-ESS') #>> '{cliente,congelado,sugerido}') = pg_temp.hoje(210), 'a ficha sugere o vencimento antigo mais os dias congelados');
SELECT pg_temp.ok((pg_temp.reativar(pg_temp.hoje(211)) ->> 'ok') = 'false', 'anual à vista: depois do sugerido, recusa');
SELECT pg_temp.ok((pg_temp.reativar(pg_temp.hoje(210)) ->> 'ok') = 'true', 'anual à vista: o sugerido (210 dias) é aceito');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'assinatura_recriar'
                           AND corpo ->> 'cycle' = 'YEARLY' AND corpo ->> 'nextDueDate' = pg_temp.hoje(210)), 'anual à vista: a assinatura nova é anual, no sugerido');

-- plano mensal: continua até 90 dias
UPDATE cadastro SET status = 'Congelado', ativo = 'NAO', congelado_em = pg_temp.hoje(-10), congelado_proximo_venc = pg_temp.hoje(200),
       _ciclo = 'mensal', _forma_pagamento = 'mensal' WHERE cliente_id = 'CLI-TESTE-ESS';
SELECT pg_temp.ok((pg_temp.reativar(pg_temp.hoje(91)) ->> 'ok') = 'false', 'mensal: depois de 90 dias, recusa');
SELECT pg_temp.ok((pg_temp.reativar(pg_temp.hoje(90)) ->> 'ok') = 'true', 'mensal: até 90 dias, aceita');
ROLLBACK;
