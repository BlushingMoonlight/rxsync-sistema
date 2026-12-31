-- Teste do sql/072 (S12 da #203): os feriados com uma chave só (o func_feriados do cadastro), num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita.
-- Confere: quem tinha o feriados_config.ativo desligado e o func_feriados ligado fica com o func_feriados desligado (o
-- efeito não muda); quem tinha os dois ligados, ou o botão já desligado, não muda; rodar de novo não muda nada; a
-- feriado_nome acha o feriado mesmo com o feriados_config.ativo desligado (quem decide é o func_feriados, conferido por
-- quem chama).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/24_feriados_uma_chave_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/10_pagamento_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

-- pag-ess: config desligado e botão ligado (as duas chaves diferentes); pag-ges: os dois ligados
UPDATE cadastro SET func_feriados = 'SIM' WHERE cliente_id IN ('pag-ess', 'pag-ges');
INSERT INTO feriados_config (cliente_id, ativo, uf) VALUES ('pag-ess', false, 'SC'), ('pag-ges', true, 'SC')
ON CONFLICT (cliente_id) DO UPDATE SET ativo = EXCLUDED.ativo, uf = EXCLUDED.uf;

-- A tabela das conferências saiu no sql/290 (DEC-513): volta só aqui, porque o sql/072 grava nela.
CREATE TABLE IF NOT EXISTS conferencias_sql (id bigserial PRIMARY KEY, arquivo text NOT NULL, etapa text NOT NULL, dados jsonb NOT NULL DEFAULT '{}', em timestamptz NOT NULL DEFAULT now());
\i sql/072_feriados_uma_chave.sql
SET client_min_messages = notice;

SELECT pg_temp.ok((SELECT func_feriados FROM cadastro WHERE cliente_id = 'pag-ess') = '', 'config desligado: o botão desliga (o efeito não muda)');
SELECT pg_temp.ok((SELECT func_feriados FROM cadastro WHERE cliente_id = 'pag-ges') = 'SIM', 'os dois ligados: continua ligado');
SELECT pg_temp.ok((SELECT dados->>'clinicas' FROM conferencias_sql WHERE arquivo = '072' AND etapa = 'antes' ORDER BY id DESC LIMIT 1) LIKE '%pag-ess%',
  'a conferência guarda quem mudou');
SELECT pg_temp.ok((SELECT (dados->>'clinicas_com_config_desligado_e_botao_ligado')::int FROM conferencias_sql WHERE arquivo = '072' AND etapa = 'depois' ORDER BY id DESC LIMIT 1) = 0,
  'depois: ninguém com as duas chaves diferentes');

-- rodar de novo não muda nada
\i sql/072_feriados_uma_chave.sql
SET client_min_messages = notice;
SELECT pg_temp.ok((SELECT func_feriados FROM cadastro WHERE cliente_id = 'pag-ges') = 'SIM', 'de novo: os dois ligados continuam');

-- a feriado_nome não olha mais o feriados_config.ativo
SELECT pg_temp.ok(feriado_nome('pag-ess', '2026-12-25') IS NOT NULL, 'Natal com o config desligado: a feriado_nome acha (quem decide é o func_feriados)');
SELECT pg_temp.ok(feriado_nome(NULL, '2026-12-25') IS NOT NULL, 'sem clínica: acha o feriado nacional');
UPDATE feriados_config SET atende_em = '{2026-12-25}' WHERE cliente_id = 'pag-ess';
SELECT pg_temp.ok(feriado_nome('pag-ess', '2026-12-25') IS NULL, 'o dia marcado "Atendo" continua de fora');

ROLLBACK;
