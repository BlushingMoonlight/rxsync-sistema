-- Teste do sql/196 (DEC-352, as clínicas com o teste aberto voltam ao WhatsApp), num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: o inbox_id volta à caixa do WhatsApp só onde inbox_id = inbox_id_teste e a caixa do WhatsApp está guardada;
-- sem a caixa do WhatsApp (nunca conectou) e quem já está no WhatsApp ficam iguais; o ativo não muda; rodar de novo não
-- muda nada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/23_teste_volta_ao_whatsapp_sql196_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.linha(p_cli text) RETURNS text LANGUAGE sql AS $$
  SELECT inbox_id || '|' || ativo FROM cadastro WHERE cliente_id = p_cli ORDER BY row_number LIMIT 1 $$;

INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, data_golive, inbox_id, inbox_id_whatsapp, inbox_id_teste, instancia_evolution, token_autoedicao)
VALUES ('CLI-T195A', 'Clínica No Teste', 'Essencial', 'Ativo', 'SIM', '2026-12-01', '9952', '9951', '9952', 'cli-t195a', 'T195aabcdefghijkmnopqrstuvw'),
       ('CLI-T195B', 'Clínica Nunca Conectou', 'Essencial', 'Em implantação', 'SIM', '', '9962', '', '9962', 'cli-t195b', 'T195babcdefghijkmnopqrstuvw'),
       ('CLI-T195C', 'Clínica No WhatsApp', 'Essencial', 'Ativo', 'NAO', '2026-12-01', '9971', '9971', '9972', 'cli-t195c', 'T195cabcdefghijkmnopqrstuvw'),
       ('CLI-T195D', 'Clínica Antes do Ar', 'Essencial', 'Em implantação', 'SIM', '', '9992', '9991', '9992', 'cli-t195d', 'T195dabcdefghijkmnopqrstuvw');

\i sql/196_teste_aberto_volta_ao_whatsapp.sql
SELECT pg_temp.ok(pg_temp.linha('CLI-T195A') = '9951|SIM', 'o teste aberto volta à caixa do WhatsApp, o ativo igual');
SELECT pg_temp.ok(pg_temp.linha('CLI-T195B') = '9962|SIM', 'sem a caixa do WhatsApp (nunca conectou): fica como está');
SELECT pg_temp.ok(pg_temp.linha('CLI-T195C') = '9971|NAO', 'já no WhatsApp: igual, e o ativo NAO não muda');
SELECT pg_temp.ok(pg_temp.linha('CLI-T195D') = '9992|SIM', 'antes do go-live: fica como está (a regra da rx_teste_aberto)');
SELECT pg_temp.ok((SELECT inbox_id_teste FROM cadastro WHERE cliente_id = 'CLI-T195A') = '9952', 'a caixa do teste continua guardada (o link do teste segue valendo)');
\i sql/196_teste_aberto_volta_ao_whatsapp.sql
SELECT pg_temp.ok(pg_temp.linha('CLI-T195A') = '9951|SIM' AND pg_temp.linha('CLI-T195B') = '9962|SIM', 'rodar de novo não muda nada');
ROLLBACK;
