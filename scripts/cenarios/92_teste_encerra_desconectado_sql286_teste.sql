-- Teste do sql/286 (DEC-502): o teste grátis que encerra com o WhatsApp desconectado. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados. Tudo numa transação desfeita no fim; dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/92_teste_encerra_desconectado_sql286_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.d(n int) RETURNS text LANGUAGE sql AS $$ SELECT (rx_central_hoje() + n)::text $$;
CREATE FUNCTION pg_temp.c(p text) RETURNS cadastro LANGUAGE sql AS $$ SELECT c FROM cadastro c WHERE cliente_id = p $$;
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_teste';
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, data_aceite, data_golive, trial_fim, pausa_conexao_em, pausa_pedido_em, pausa_central_em)
SELECT 'CLI-T286-' || x, lower(x) || '286@clinica.test', 'Clínica ' || x, 'Ativo', a, 'teste', pg_temp.d(-60), pg_temp.d(-50), pg_temp.d(f), cx, pe, ce
  FROM (VALUES ('A', 'NAO', -40, '2026-12-14 10:00', '', ''), ('B', 'SIM', -1, '', '', ''), ('C', 'NAO', 3, '2026-12-14 10:00', '', ''),
               ('P', 'NAO', 3, '', '2026-12-14 10:00', ''), ('J', 'NAO', 3, '2026-12-14 10:00', '', '2026-12-14 10:00')) v(x, a, f, cx, pe, ce);

SELECT pg_temp.ok(rx_parada_pela_conexao(pg_temp.c('CLI-T286-A')) AND NOT rx_parada_pela_conexao(pg_temp.c('CLI-T286-B'))
  AND NOT rx_parada_pela_conexao(pg_temp.c('CLI-T286-P')) AND NOT rx_parada_pela_conexao(pg_temp.c('CLI-T286-J')), 'parada pela conexão: nunca quem está no ar nem a pausa de propósito');
SELECT pg_temp.ok((SELECT array_agg(x->>'cliente_id' ORDER BY 1) @> ARRAY['CLI-T286-A', 'CLI-T286-B', 'CLI-T286-C'] AND NOT array_agg(x->>'cliente_id') && ARRAY['CLI-T286-P', 'CLI-T286-J']
  FROM jsonb_array_elements(rx_central_tela_dinheiro_ind()->'testes') x), 'Financeiro: o teste desconectado aparece; o pausado de propósito, como antes, não');

-- O encerramento grava o dia, por qualquer caminho.
UPDATE cadastro SET status = 'Teste encerrado', ativo = 'NAO' WHERE cliente_id IN ('CLI-T286-A', 'CLI-T286-B');
SELECT pg_temp.ok((pg_temp.c('CLI-T286-A')).teste_encerrado_em = pg_temp.d(0), 'o dia do encerramento');
SELECT pg_temp.ok(rx_teste_ultimo_dia(pg_temp.c('CLI-T286-A')) = rx_central_hoje() - 1, 'com atraso: conta do encerramento');
SELECT pg_temp.ok(rx_teste_ultimo_dia(pg_temp.c('CLI-T286-B')) = rx_central_hoje() - 1 AND (pg_temp.c('CLI-T286-B')).trial_fim = pg_temp.d(-1), 'na data: conta do fim do teste, o mesmo prazo');
SELECT pg_temp.ok(rx_clinica_etapa_codigo(pg_temp.c('CLI-T286-A')) = 'teste', 'a etapa do lead: os 15 dias contam do encerramento');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(rx_central_tela_dinheiro_ind()->'testes') x WHERE x->>'cliente_id' = 'CLI-T286-A'), 'Financeiro: encerrado sai dos testes');
UPDATE cadastro SET status = 'Teste encerrado' WHERE cliente_id = 'CLI-T286-A';
SELECT pg_temp.ok((pg_temp.c('CLI-T286-A')).teste_encerrado_em = pg_temp.d(0), 'gravar de novo não muda o dia');
UPDATE cadastro SET teste_encerrado_em = pg_temp.d(-16) WHERE cliente_id = 'CLI-T286-A';
SELECT pg_temp.ok(rx_clinica_etapa_codigo(pg_temp.c('CLI-T286-A')) = 'perdido', 'passados os 15 dias do encerramento, perdido');
UPDATE cadastro SET teste_encerrado_em = '' WHERE cliente_id = 'CLI-T286-A';
SELECT pg_temp.ok(rx_teste_ultimo_dia(pg_temp.c('CLI-T286-A')) = rx_central_hoje() - 40, 'encerrado antes do sql/286: o fim do teste, como antes');

-- "Estender o teste": a desconectada não volta a atender sozinha; a conectada, sim.
CREATE FUNCTION pg_temp.est(p text) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_central_cliente('teste_estender', jsonb_build_object('cliente_id', p, 'dias', 3, 'motivo', 'Combinado com a clínica',
  'confirmacao', 'CONFIRMAR', 'confirmacao_nome', (SELECT nome_exibicao FROM cadastro WHERE cliente_id = p)), NULL, '10.0.0.1', 'teste') $$;
SELECT pg_temp.ok(pg_temp.est('CLI-T286-A')->>'aviso_equipe' LIKE '%volta quando o WhatsApp da clínica reconectar%', 'estender a desconectada: o aviso certo');
SELECT pg_temp.ok((c).status = 'Ativo' AND (c).ativo = 'NAO' AND (c).teste_encerrado_em = '' AND rx_assistente_pode_voltar(c), 'e a vigia liga ao reconectar') FROM (SELECT pg_temp.c('CLI-T286-A') AS c) x;
SELECT pg_temp.ok(pg_temp.est('CLI-T286-B')->>'aviso_equipe' LIKE '%voltou a atender%' AND (pg_temp.c('CLI-T286-B')).ativo = 'SIM', 'estender a conectada: como antes');
ROLLBACK;
