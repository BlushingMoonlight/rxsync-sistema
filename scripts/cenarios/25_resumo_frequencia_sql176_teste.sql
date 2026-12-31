-- Teste do sql/176 (DEC-330, a frequência do resumo do teste grátis), num banco LOCAL com instalacao/, sql/historico/ e
-- sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim, com clínicas inventadas
-- (nenhum dado de clínica de verdade; a CLI-914 daqui é inventada, só para conferir o UPDATE do arquivo).
-- Confere: a coluna nasce 'diario' nas clínicas que já existem e nas novas; o arquivo põe a CLI-914 no semanal e não
-- toca a outra; rodar de novo não muda nada; sem a CLI-914, nada quebra; a Central mostra o campo nas configurações e
-- aceita só 'diario' e 'semanal' (vazio grava 'diario'); a rx_teste_jornada diz a frequência e, só no semanal, a semana
-- (do go-live, ou do último resumo se for depois, até ontem) com os números do período; o go-live com a hora é lido.
-- O comportamento do 25 está nos cenários 25_resumo_semanal_*.json e 25_resumo_diario_padrao.json.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/25_resumo_frequencia_sql176_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.c(p_cli text) RETURNS cadastro LANGUAGE sql AS $$
  SELECT * FROM cadastro WHERE cliente_id = p_cli ORDER BY row_number LIMIT 1 $$;

UPDATE estado_workflows SET valor = jsonb_build_object('em', now() - interval '60 days') WHERE workflow = 'teste_gestao' AND chave = 'desde';
DELETE FROM cadastro WHERE cliente_id IN ('CLI-914', 'CLI-RF1');
INSERT INTO cadastro (cliente_id, email, nome_exibicao, representante_nome, status, ativo, modalidade, plano, valor_mensal, valor_setup,
                      data_aceite, data_golive, trial_fim)
VALUES ('CLI-914', 'inventada@clinica.test', 'Clínica Inventada', 'Ana Inventada', 'Ativo', 'SIM', 'teste', 'Essencial', '299', '0',
        to_char(rx_central_hoje() - 21, 'YYYY-MM-DD') || ' 10:00:00', to_char(rx_central_hoje() - 20, 'YYYY-MM-DD') || ' 14:38',
        (rx_central_hoje() + 10)::text),
       ('CLI-RF1', 'outra@clinica.test', 'Outra Inventada', 'Beto Inventado', 'Ativo', 'SIM', 'teste', 'Essencial', '299', '999',
        to_char(rx_central_hoje() - 21, 'YYYY-MM-DD') || ' 10:00:00', to_char(rx_central_hoje() - 20, 'YYYY-MM-DD'),
        (rx_central_hoje() + 10)::text);
INSERT INTO uso_mensagens (cliente_id, dia, recebidas, enviadas)
VALUES ('CLI-914', rx_central_hoje() - 1, 2, 2), ('CLI-914', rx_central_hoje() - 4, 5, 5), ('CLI-914', rx_central_hoje() - 9, 30, 30);

-- 1) o padrão: diário
SELECT pg_temp.ok((pg_temp.c('CLI-914')).resumo_teste_frequencia = 'diario' AND (pg_temp.c('CLI-RF1')).resumo_teste_frequencia = 'diario',
  'a clínica nova nasce no diário');
SELECT pg_temp.ok(rx_teste_jornada(pg_temp.c('CLI-RF1')) ->> 'frequencia' = 'diario'
  AND COALESCE(rx_teste_jornada(pg_temp.c('CLI-RF1')) -> 'semana', 'null'::jsonb) = 'null'::jsonb, 'diário: a jornada diz a frequência e não calcula a semana');

-- 2) o arquivo põe a CLI-914 no semanal e não mexe na outra
\ir ../../sql/176_resumo_teste_frequencia.sql
SELECT pg_temp.ok((pg_temp.c('CLI-914')).resumo_teste_frequencia = 'semanal', 'a CLI-914 fica no semanal');
SELECT pg_temp.ok((pg_temp.c('CLI-RF1')).resumo_teste_frequencia = 'diario', 'a outra clínica continua no diário');
UPDATE cadastro SET atualizado_em = 'marca' WHERE cliente_id = 'CLI-914';
\ir ../../sql/176_resumo_teste_frequencia.sql
SELECT pg_temp.ok((pg_temp.c('CLI-914')).atualizado_em = 'marca' AND (pg_temp.c('CLI-914')).resumo_teste_frequencia = 'semanal',
  'rodar de novo não muda nada');

-- 3) a jornada no semanal: sem resumo ainda, a semana começa no go-live (com a hora no data_golive)
SELECT pg_temp.ok(rx_teste_jornada(pg_temp.c('CLI-914')) ->> 'frequencia' = 'semanal', 'semanal: a jornada diz a frequência');
SELECT pg_temp.ok((rx_teste_jornada(pg_temp.c('CLI-914')) #>> '{semana,de}')::date = rx_central_hoje() - 20
  AND (rx_teste_jornada(pg_temp.c('CLI-914')) #>> '{semana,ate}')::date = rx_central_hoje() - 1, 'sem resumo: do go-live até ontem');
SELECT pg_temp.ok((rx_teste_jornada(pg_temp.c('CLI-914')) #>> '{semana,numeros,mensagens}')::int = 37, 'os números do go-live até ontem');
SELECT pg_temp.ok((rx_teste_jornada(pg_temp.c('CLI-914')) #>> '{no_teste,mensagens}')::int = 37, 'o go-live com a hora é lido nos números do teste');

-- 4) com um resumo há 7 dias, a semana começa no dia dele
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('25_jornada', 'CLI-914', jsonb_build_object('resumo', (rx_central_hoje() - 7)::text));
SELECT pg_temp.ok((rx_teste_jornada(pg_temp.c('CLI-914')) #>> '{semana,de}')::date = rx_central_hoje() - 7
  AND (rx_teste_jornada(pg_temp.c('CLI-914')) #>> '{semana,numeros,mensagens}')::int = 7, 'com resumo: do dia do último resumo até ontem');

-- 5) a Central: o campo nas configurações, a lista fechada
SELECT pg_temp.ok('resumo_teste_frequencia' = ANY (rx_central_campos('configuracoes')), 'o campo entra nas configurações da Central');
SELECT pg_temp.ok(rx_central_ficha_completa(pg_temp.c('CLI-914')) #>> '{campos,resumo_teste_frequencia}' = 'semanal', 'a ficha mostra o valor');
SELECT pg_temp.ok(rx_central_validar('resumo_teste_frequencia', ' SEMANAL ', pg_temp.c('CLI-914'), rx_recursos(pg_temp.c('CLI-914'))) ->> 'valor' = 'semanal',
  'semanal aceito (maiúsculas e espaços normalizados)');
SELECT pg_temp.ok(rx_central_validar('resumo_teste_frequencia', '', pg_temp.c('CLI-914'), rx_recursos(pg_temp.c('CLI-914'))) ->> 'valor' = 'diario',
  'vazio grava diario');
SELECT pg_temp.ok((rx_central_validar('resumo_teste_frequencia', 'mensal', pg_temp.c('CLI-914'), rx_recursos(pg_temp.c('CLI-914'))) ->> 'ok')::boolean = false,
  'fora da lista: recusado');
SELECT pg_temp.ok(rx_central_validar('briefing_dias', 'todos', pg_temp.c('CLI-914'), rx_recursos(pg_temp.c('CLI-914'))) ->> 'valor' = 'todos',
  'o resto da validação continua (briefing_dias)');

-- 6) sem a CLI-914 (o banco de teste), o arquivo roda sem erro
DELETE FROM cadastro WHERE cliente_id = 'CLI-914';
\ir ../../sql/176_resumo_teste_frequencia.sql
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = 'CLI-914'), 'sem a CLI-914: nada muda');

ROLLBACK;
