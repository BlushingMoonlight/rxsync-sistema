-- Teste do sql/174 (DEC-328, a importação da agenda pelo arquivo .ics), num banco LOCAL com instalacao/, sql/historico/
-- e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim. Nomes e telefones
-- inventados.
-- Confere: o sistema 'ics' é aceito; do .ics, a linha sem telefone entra sem paciente ligado e com o lembrete desligado
-- sempre (mesmo com os lembretes escolhidos), e a com telefone continua como na DEC-093; da planilha, desde o sql/175
-- (DEC-329), também entra; sem telefone, "já existe" é o mesmo código ou o mesmo início e o mesmo nome, e a repetida no lote
-- também; a contagem sem_telefone na prévia, na importação e na lista; o desfazer leva as consultas sem telefone.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/24_agenda_ics_sql174_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/10_pagamento_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.d(n int, h text) RETURNS text LANGUAGE sql AS $$
  SELECT to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date + n, 'YYYY-MM-DD') || ' ' || h $$;
CREATE FUNCTION pg_temp.linhas() RETURNS jsonb LANGUAGE sql AS $$ SELECT jsonb_build_array(
  jsonb_build_object('linha', '2', 'inicio', pg_temp.d(20, '09:00'), 'fim', pg_temp.d(20, '09:30'), 'nome', 'Ana Exemplo', 'telefone', '11900000101', 'codigo', 'ana@exemplo.ics'),
  jsonb_build_object('linha', '3', 'inicio', pg_temp.d(20, '10:00'), 'fim', pg_temp.d(20, '10:50'), 'nome', 'Carla Exemplo', 'telefone', '', 'codigo', 'serie@exemplo.ics|1'),
  jsonb_build_object('linha', '4', 'inicio', pg_temp.d(27, '10:00'), 'fim', pg_temp.d(27, '10:50'), 'nome', 'Carla Exemplo', 'telefone', '', 'codigo', 'serie@exemplo.ics|2'),
  jsonb_build_object('linha', '5', 'inicio', pg_temp.d(21, '11:00'), 'nome', 'Sem Codigo', 'telefone', ''),
  jsonb_build_object('linha', '6', 'inicio', pg_temp.d(21, '11:00'), 'nome', 'sem codigo', 'telefone', ''),
  jsonb_build_object('linha', '7', 'inicio', pg_temp.d(-30, '15:00'), 'fim', pg_temp.d(-30, '16:00'), 'nome', 'Dani Exemplo', 'telefone', '', 'codigo', 'dani@exemplo.ics', 'cancelada', true),
  jsonb_build_object('linha', '8', 'inicio', pg_temp.d(22, '08:00'), 'nome', 'Telefone Ruim', 'telefone', '1234')) $$;

-- 1) a planilha: desde o sql/175 (DEC-329), aceita a linha sem telefone como o .ics; o telefone ruim continua fora
SELECT pg_temp.ok((r ->> 'novas')::int = 5 AND (r ->> 'erros')::int = 1 AND (r ->> 'sem_telefone')::int = 4, 'planilha (sql/175): as sem telefone entram, a ruim fica fora')
FROM (SELECT rx_agenda_importar('pag-ess', pg_temp.linhas(), false, NULL, true, 'outro') AS r) x;
SELECT pg_temp.ok(NOT (rx_agenda_importar('pag-ess', '[]', false, NULL, false, 'google') ->> 'ok')::boolean, 'sistema desconhecido é recusado');

-- 2) a prévia do .ics
SELECT pg_temp.ok((r ->> 'ok')::boolean AND (r ->> 'novas')::int = 5 AND (r ->> 'repetidas')::int = 1 AND (r ->> 'erros')::int = 1
  AND (r ->> 'sem_telefone')::int = 4 AND (r ->> 'pacientes_lembrete')::int = 1 AND (r ->> 'canceladas')::int = 1
  AND r -> 'lista_erros' @> '[{"linha": "8", "motivo": "telefone sem DDD"}]', '.ics: 5 novas (4 sem telefone), a repetida no lote pelo início e pelo nome, o telefone ruim recusado, 1 paciente com lembrete')
FROM (SELECT rx_agenda_importar('pag-ess', pg_temp.linhas(), false, NULL, true, 'ics') AS r) x;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM importacoes_agenda WHERE cliente_id = 'pag-ess'), 'a prévia não grava nada');

-- 3) a gravação, com os lembretes escolhidos
CREATE TEMP TABLE g AS SELECT rx_agenda_importar('pag-ess', pg_temp.linhas(), true, NULL, true, 'ics') AS r;
SELECT pg_temp.ok((r ->> 'novas')::int = 5 AND (r ->> 'sem_telefone')::int = 4, 'gravou 5, 4 sem telefone') FROM g;
SELECT pg_temp.ok(sistema = 'ics' AND sem_telefone = 4 AND novas = 5 AND lembretes, 'a importação guarda o sistema ics e as sem telefone') FROM importacoes_agenda WHERE id = (SELECT (r ->> 'importacao_id')::bigint FROM g);
SELECT pg_temp.ok(count(*) = 4 AND bool_and(lembrete_desligado) AND bool_and(paciente_id IS NULL) AND bool_and(telefone_paciente = ''),
  'sem telefone: sem paciente e com o lembrete desligado, mesmo com os lembretes escolhidos')
FROM agendamentos WHERE cliente_id = 'pag-ess' AND importacao_agenda_id IS NOT NULL AND telefone_paciente = '';
SELECT pg_temp.ok(NOT lembrete_desligado AND paciente_id IS NOT NULL AND externo_plataforma = 'importacao' AND externo_id = 'ana@exemplo.ics',
  'com telefone: paciente ligado, lembrete ligado e o código do evento guardado')
FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Ana Exemplo';
SELECT pg_temp.ok(status = 'cancelado' AND vaga_tratada, 'a cancelada passada entra como histórico') FROM agendamentos WHERE cliente_id = 'pag-ess' AND nome_paciente = 'Dani Exemplo';
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pacientes WHERE cliente_id = 'pag-ess' AND (telefone = '' OR nome IN ('Carla Exemplo', 'Dani Exemplo', 'Sem Codigo'))), 'nenhum paciente sem telefone é criado');
SELECT pg_temp.ok((SELECT (rx_agenda_importacoes('pag-ess') -> 0 ->> 'sem_telefone')::int) = 4 AND (SELECT rx_agenda_importacoes('pag-ess') -> 0 ->> 'sistema') = 'ics', 'a lista das importações mostra o .ics e as sem telefone');

-- 4) o mesmo arquivo de novo: nada duplica (pelo código, ou pelo início e pelo nome quando não há código)
SELECT pg_temp.ok((r ->> 'novas')::int = 0 AND (r ->> 'existentes')::int = 5, 'reimportar: as 5 já existem') FROM (SELECT rx_agenda_importar('pag-ess', pg_temp.linhas(), false, NULL, true, 'ics') AS r) x;
-- um paciente com o mesmo nome e telefone não é ligado à consulta sem telefone
INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome) VALUES ('P-ICS01', 'pag-ess', '11900000199', 'Eva Exemplo');
SELECT pg_temp.ok((rx_agenda_importar('pag-ess', jsonb_build_array(jsonb_build_object('linha', '2', 'inicio', pg_temp.d(23, '09:00'), 'nome', 'Eva Exemplo', 'telefone', '', 'codigo', 'eva@exemplo.ics')), true, NULL, false, 'ics') ->> 'sem_telefone')::int = 1, 'outra importação: 1 sem telefone');
SELECT pg_temp.ok(paciente_id IS NULL AND lembrete_desligado, 'sem telefone, o nome igual ao de um paciente não liga (pode ser outra pessoa)') FROM agendamentos WHERE cliente_id = 'pag-ess' AND externo_id = 'eva@exemplo.ics';

-- 5) o desfazer leva as consultas sem telefone
SELECT pg_temp.ok((rx_agenda_importacao_desfazer('pag-ess', (SELECT (r ->> 'importacao_id')::bigint FROM g)) ->> 'removidas')::int = 5, 'desfazer: as 5 saem');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM agendamentos WHERE cliente_id = 'pag-ess' AND importacao_agenda_id = (SELECT (r ->> 'importacao_id')::bigint FROM g)), 'desfazer: nada da importação fica');

DO $$ BEGIN RAISE NOTICE 'sql/174: conferências ok'; END $$;
ROLLBACK;
