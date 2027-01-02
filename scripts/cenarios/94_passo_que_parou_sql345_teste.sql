-- Teste do sql/345 (DEC-582): em que passo do começo a conta nova parou. Num banco LOCAL com instalacao/, sql/historico/ e
-- sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os dados são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/94_passo_que_parou_sql345_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.parou(p text) RETURNS text LANGUAGE sql AS $$ SELECT rx_clinica_parou(c) FROM cadastro c WHERE c.cliente_id = p $$;
-- a pessoa da sessão, no lugar da rx_painel_pessoa de verdade (só dentro desta transação)
CREATE OR REPLACE FUNCTION rx_painel_pessoa(p_sessao text) RETURNS painel_usuarios LANGUAGE sql STABLE AS $$ SELECT u FROM painel_usuarios u WHERE u.email = p_sessao || '@t345.test' $$;
CREATE FUNCTION pg_temp.marcar(p_quem text, p_tela text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_painel_tour('tour_marcar', p_quem, jsonb_build_object('tela', p_tela, 'estado', 'visto')) -> 'resposta' $$;

INSERT INTO cadastro (cliente_id, nome_exibicao, email, telefone, ativo, status, modalidade, data_aceite, interna)
SELECT k, 'Clínica ' || k, lower(k) || '@t345.test', '489000034' || n, '', 'Em implantação', 'teste', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'), i
  FROM (VALUES ('CLI-T345-A', '51', ''), ('CLI-T345-I', '52', 'SIM')) v(k, n, i);
INSERT INTO painel_usuarios (cliente_id, email) VALUES ('CLI-T345-A', 'a@t345.test'), ('CLI-T345-I', 'i@t345.test');

SELECT pg_temp.ok(pg_temp.parou('CLI-T345-A') = 'conta', 'só criou a conta');
UPDATE cadastro SET onboarding_status = 'Concluido' WHERE cliente_id = 'CLI-T345-A';
SELECT pg_temp.ok(pg_temp.parou('CLI-T345-A') = 'cadastro', 'preencheu "Sobre a clínica"');
SELECT pg_temp.ok((pg_temp.marcar('a', 'primeiro/agenda') ->> 'ok')::boolean AND pg_temp.parou('CLI-T345-A') = 'agenda', 'chegou às consultas já marcadas');
UPDATE cadastro SET instancia_evolution = 't345' WHERE cliente_id = 'CLI-T345-A';
SELECT pg_temp.ok(pg_temp.parou('CLI-T345-A') = 'whatsapp', 'pediu o código e ainda não viu');
SELECT pg_temp.marcar('a', 'primeiro/codigo');
SELECT pg_temp.ok(pg_temp.parou('CLI-T345-A') = 'codigo', 'viu o código');
UPDATE cadastro_marcos SET em = '2026-12-01' WHERE cliente_id = 'CLI-T345-A' AND marco = 'codigo';
SELECT pg_temp.marcar('a', 'primeiro/codigo');
SELECT pg_temp.ok((SELECT em FROM cadastro_marcos WHERE cliente_id = 'CLI-T345-A' AND marco = 'codigo') = '2026-12-01', 'o marco fica com a primeira vez');
SELECT pg_temp.ok((SELECT tour = '{}' FROM painel_usuarios WHERE email = 'a@t345.test'), 'o tour da pessoa não muda');
SELECT pg_temp.marcar('a', 'agenda');
SELECT pg_temp.ok((SELECT tour = '{"agenda": "visto"}' FROM painel_usuarios WHERE email = 'a@t345.test'), 'o tour de sempre continua gravando');
SELECT pg_temp.marcar('i', 'primeiro/agenda');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM cadastro_marcos WHERE cliente_id = 'CLI-T345-I'), 'a clínica interna não grava marco');

-- o cartão em Leads
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT p.coluna = 'conta' AND p.selos = '[{"codigo": "parou", "onde": "codigo"}]' FROM rx_crm_pessoas() p WHERE (p.c).cliente_id = 'CLI-T345-A'), 'o cartão da coluna "conta" diz onde parou');

-- foi ao ar: nada mais a dizer, e nenhum marco novo
UPDATE cadastro SET status = 'Ativo', ativo = 'SIM', data_golive = to_char(current_date, 'YYYY-MM-DD'), trial_fim = to_char(current_date + 7, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T345-A';
DELETE FROM cadastro_marcos WHERE cliente_id = 'CLI-T345-A' AND marco = 'agenda';
SELECT pg_temp.marcar('a', 'primeiro/agenda');
SELECT pg_temp.ok(pg_temp.parou('CLI-T345-A') IS NULL AND NOT EXISTS (SELECT 1 FROM cadastro_marcos WHERE cliente_id = 'CLI-T345-A' AND marco = 'agenda'), 'no ar: sem passo parado e sem marco novo');
SELECT pg_temp.ok((SELECT NOT p.selos @> '[{"codigo": "parou"}]' FROM rx_crm_pessoas() p WHERE (p.c).cliente_id = 'CLI-T345-A'), 'no ar: o selo sai');
ROLLBACK;
