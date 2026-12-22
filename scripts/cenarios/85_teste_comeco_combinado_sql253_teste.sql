-- Teste do sql/253 (DEC-451): o teste grátis que conta a partir de um dia combinado. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados, rodado da raiz do repositório (o \i). Tudo numa transação desfeita no fim; dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/85_teste_comeco_combinado_sql253_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.dia(n int) RETURNS text LANGUAGE sql AS $$ SELECT (rx_central_hoje() + n)::text $$;
CREATE FUNCTION pg_temp.est(p_cli text, p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN RETURN rx_central_cliente('teste_estender', jsonb_build_object('cliente_id', p_cli, 'motivo', 'Recesso combinado', 'confirmacao', 'CONFIRMAR',
    'confirmacao_nome', (SELECT nome_exibicao FROM cadastro WHERE cliente_id = p_cli)) || p, NULL, '10.0.0.1', 'teste');
EXCEPTION WHEN raise_exception THEN RETURN jsonb_build_object('erro', SQLERRM); END $$;
CREATE FUNCTION pg_temp.fim(p_cli text) RETURNS text LANGUAGE sql AS $$ SELECT trial_fim FROM cadastro WHERE cliente_id = p_cli $$;
\i sql/253_teste_conta_da_volta.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_teste';
INSERT INTO cadastro (cliente_id, email, telefone, nome_exibicao, representante_nome, status, ativo, modalidade, plano, onboarding_status, data_aceite, data_golive, trial_fim, instancia_evolution)
VALUES ('CLI-T253-A', 'a253@clinica.test', '48984125301', 'Clínica Recesso', 'Ana', 'Em implantação', 'NAO', 'teste', '', 'Concluido', to_char(now() - interval '2 hours', 'YYYY-MM-DD HH24:MI:SS'), '', '', 'cli-t253-a'),
       ('CLI-T253-B', 'b253@clinica.test', '48984125302', 'Clínica Comum', 'Bia', 'Em implantação', 'NAO', 'teste', '', 'Concluido', to_char(now() - interval '2 hours', 'YYYY-MM-DD HH24:MI:SS'), '', '', 'cli-t253-b'),
       ('CLI-T253-C', 'c253@clinica.test', '', 'Clínica No Ar', 'Caio', 'Ativo', 'SIM', 'teste', '', 'Concluido', pg_temp.dia(-3), pg_temp.dia(-1), pg_temp.dia(6), 'cli-t253-c');

SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', jsonb_build_object('conta_de', pg_temp.dia(0))) ->> 'erro' LIKE 'O dia em que%', 'hoje é recusado');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', jsonb_build_object('conta_de', pg_temp.dia(31))) ->> 'erro' LIKE 'O dia em que%', 'mais de 30 dias é recusado');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', '{"conta_de": "31/02/2027"}') ->> 'erro' LIKE 'O dia em que%', 'data errada é recusada');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-A', '{"dias": "5"}') ->> 'erro' LIKE 'Só dá para estender%', 'sem o dia combinado, antes do go-live, é recusado como antes');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-A') = '', 'as recusas não gravam nada');
SELECT pg_temp.ok((pg_temp.est('CLI-T253-A', jsonb_build_object('conta_de', pg_temp.dia(20))) #>> '{resposta,ok}') = 'true' AND pg_temp.fim('CLI-T253-A') = pg_temp.dia(27), 'marca: o teste vai até o dia combinado + 7');
SELECT pg_temp.ok((pg_temp.est('CLI-T253-A', jsonb_build_object('conta_de', pg_temp.dia(12))) #>> '{resposta,ok}') = 'true' AND pg_temp.fim('CLI-T253-A') = pg_temp.dia(19), 'marcar de novo troca o dia, também para antes');
SELECT pg_temp.ok((SELECT count(*) FROM combinados_comerciais WHERE cliente_id = 'CLI-T253-A' AND tipo = 'inicio_teste') = 2, 'cada marcação fica em Combinados');
SELECT pg_temp.ok((SELECT rx_teste_espera_inicio(c) FROM cadastro c WHERE cliente_id = 'CLI-T253-A') AND NOT (SELECT bool_or(rx_teste_espera_inicio(c)) FROM cadastro c WHERE cliente_id IN ('CLI-T253-B', 'CLI-T253-C')), 'só a marcada espera o começo');

-- A retomada (e-mail e Maria): só a clínica comum recebe.
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('retomada_email', 'retomada_consulta_maria', 'retomada_maria_conectar');
UPDATE central_config SET valor = 'onboarding.parado' WHERE chave = 'maria_eventos';
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.test'), ('maria_eventos_chave', repeat('x', 40)) ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
DELETE FROM estado_workflows WHERE workflow = '47_retomada';
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('47_retomada', 'ligada', jsonb_build_object('em', now() - interval '3 hours'));
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto) SELECT x, 'termos', '2026-12-v11', 'cadastro_conta' FROM unnest(ARRAY['CLI-T253-A', 'CLI-T253-B']) x;
CREATE TEMP TABLE lote AS SELECT * FROM rx_retomada_lote(30);
SELECT pg_temp.ok((SELECT array_agg(cliente_id) FROM lote WHERE cliente_id LIKE 'CLI-T253-%') = ARRAY['CLI-T253-B'], 'o e-mail "Falta conectar" vai só à comum');
SELECT pg_temp.ok((SELECT array_agg(ref_externa) FROM maria_saida WHERE ref_externa LIKE 'CLI-T253-%' AND tipo = 'onboarding.parado') = ARRAY['CLI-T253-B'], 'a Maria só é avisada da comum');

-- Foi ao ar com a janela aberta: o mesmo dia vira os dias que faltam; o limite de 30 e a extensão de sempre continuam.
SELECT pg_temp.ok(pg_temp.est('CLI-T253-C', jsonb_build_object('conta_de', pg_temp.dia(12))) #>> '{resposta,ok}' = 'true' AND pg_temp.fim('CLI-T253-C') = pg_temp.dia(19), 'depois do go-live, o dia combinado vira extensão');
SELECT pg_temp.ok((SELECT detalhe ->> 'dias' FROM combinados_comerciais WHERE cliente_id = 'CLI-T253-C') = '13', 'contada nos 30 dias');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-C', jsonb_build_object('conta_de', pg_temp.dia(5))) ->> 'erro' LIKE 'O teste já vai até%', 'a extensão nunca encurta o teste');
SELECT pg_temp.ok(pg_temp.est('CLI-T253-C', '{"dias": "2"}') #>> '{resposta,ok}' = 'true' AND pg_temp.fim('CLI-T253-C') = pg_temp.dia(21), 'estender por dias segue igual');
SELECT pg_temp.ok(pg_temp.fim('CLI-T253-B') = '', 'a clínica comum não muda');
ROLLBACK;
