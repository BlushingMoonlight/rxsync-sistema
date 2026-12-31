-- Teste do sql/254 (DEC-452): o limite de 3 avisos da clínica parada há 15 dias ou mais vale depois da entrega e depois dos
-- 30 dias da fila, e a mesma pessoa com o celular com e sem o 9 é um lead só. Num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados. Tudo numa transação desfeita no fim; os dados são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_limite_parado_e_leads_sql254_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM chat_pedidos; DELETE FROM leads_marcas;
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test/'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
UPDATE central_config SET valor = 'onboarding.parado' WHERE chave = 'maria_eventos';

-- ============================================================ 1) o limite de 3
INSERT INTO cadastro (cliente_id, status, telefone, email, data_aceite)
SELECT 'CLI-T254-' || x.k, 'Pago', '4898425' || x.fim, lower(x.k) || '254@exemplo.test', '2026-01-01 10:00'
  FROM (VALUES ('A', '4001'), ('B', '4002'), ('C', '4003'), ('D', '4004'), ('E', '4005')) x(k, fim);
CREATE FUNCTION pg_temp.n(k text) RETURNS bigint LANGUAGE sql AS $$ SELECT count(*) FROM maria_saida WHERE tipo = 'onboarding.parado' AND ref_externa = 'CLI-T254-' || k $$;
-- O 25 grava a data, o 44 manda e a Maria responde com o código; depois passam p_passa dias (as datas da fila recuam).
CREATE FUNCTION pg_temp.vez(k text, p_dia text, p_codigo int, p_passa int DEFAULT 0) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  UPDATE cadastro SET parado_aviso = p_dia WHERE cliente_id = 'CLI-T254-' || k;
  PERFORM rx_maria_saida_resultado(l.evento_id, p_codigo, p_codigo = 202) FROM rx_maria_saida_lote(50) l;
  UPDATE maria_saida SET criado_em = criado_em - make_interval(days => p_passa), fim_em = fim_em - make_interval(days => p_passa);
END $$;

-- A: tudo entregue na hora. O do 3º dia e o do "conectar" não contam.
SELECT rx_maria_evento_cliente('onboarding.parado', 'CLI-T254-A', 'conectar', '{"etapa": "conectar_whatsapp"}');
SELECT pg_temp.vez('A', d, 202) FROM unnest(ARRAY['2026-01-04', '2026-01-16', '2026-01-31', '2026-03-02']) d;
SELECT pg_temp.ok(pg_temp.n('A') = 5, 'o do "conectar", o do 3º dia e os 3 do limite saem');
SELECT pg_temp.ok((SELECT bool_and(estado = 'entregue' AND corpo IS NULL) FROM maria_saida WHERE ref_externa = 'CLI-T254-A' AND ocorrencia <> 'conectar'), 'entregues, sem o corpo');
SELECT pg_temp.vez('A', d, 202) FROM unnest(ARRAY['2026-04-01', '2026-05-01']) d;
SELECT pg_temp.ok(pg_temp.n('A') = 5, 'o 4º e o 5º não saem, mesmo com os outros já entregues');
-- O aceite regravado (a mesma clínica, outro contrato) não zera a conta.
UPDATE cadastro SET data_aceite = '2026-05-02 10:00' WHERE cliente_id = 'CLI-T254-A';
SELECT pg_temp.vez('A', '2026-05-20', 202);
SELECT pg_temp.ok(pg_temp.n('A') = 5, 'a data do aceite nova não zera o limite');

-- B: no tempo real, com 40 dias entre um aviso e outro (a fila apaga a linha de 30 dias).
SELECT pg_temp.vez('B', '2026-01-04', 202, 40);
SELECT pg_temp.vez('B', d, 202, 40) FROM unnest(ARRAY['2026-01-16', '2026-01-31', '2026-03-02', '2026-04-01', '2026-05-01']) d;
SELECT count(*) FROM rx_maria_saida_lote(50);
SELECT pg_temp.ok(pg_temp.n('B') = 3 AND NOT EXISTS (SELECT 1 FROM maria_saida WHERE ref_externa = 'CLI-T254-B' AND ocorrencia IN ('2026-01-04', '2026-04-01', '2026-05-01')),
  'a linha dos 3 fica depois dos 30 dias, e a do 3º dia sai');
SELECT pg_temp.ok((SELECT bool_and(corpo IS NULL) FROM maria_saida WHERE ref_externa = 'CLI-T254-B'), 'a linha que fica não tem dado pessoal');
UPDATE cadastro SET status = 'Dados apagados' WHERE cliente_id = 'CLI-T254-B';
SELECT count(*) FROM rx_maria_saida_lote(50);
SELECT pg_temp.ok(pg_temp.n('B') = 0, 'com os dados da clínica apagados, a linha sai também');

-- C: o que a Maria recusou não chegou à clínica e não conta; o que ainda espera, conta.
SELECT pg_temp.vez('C', '2026-01-16', 400);
SELECT pg_temp.vez('C', d, 202) FROM unnest(ARRAY['2026-01-31', '2026-03-02']) d;
SELECT pg_temp.vez('C', '2026-04-01', 500);
SELECT pg_temp.vez('C', '2026-05-01', 202);
SELECT pg_temp.ok(pg_temp.n('C') = 4 AND NOT EXISTS (SELECT 1 FROM maria_saida WHERE ref_externa = 'CLI-T254-C' AND ocorrencia = '2026-05-01'), 'o recusado não conta, e o que espera conta');

-- D: os avisos entregues antes do Merge (sem os dias gravados): o SQL, rodado de novo, preenche pela data do aviso.
INSERT INTO maria_saida (tipo, ref_externa, ocorrencia, estado, fim_em)
SELECT 'onboarding.parado', 'CLI-T254-D', d, 'entregue', now() FROM unnest(ARRAY['conectar', '2026-01-04', '2026-01-16', '2026-01-31', '2026-03-02']) d;
\i sql/254_limite_do_parado_e_lead_sem_o_nove.sql
SELECT pg_temp.ok((SELECT array_agg(dias_parado ORDER BY ocorrencia) FROM maria_saida WHERE ref_externa = 'CLI-T254-D') = ARRAY[3, 15, 30, 60, NULL], 'os já entregues ganham os dias, menos o do "conectar"');
SELECT pg_temp.vez('D', '2026-04-01', 202);
SELECT pg_temp.ok(pg_temp.n('D') = 5, 'e contam no limite');
SELECT pg_temp.vez('E', '2026-01-16', 202);
SELECT pg_temp.ok(pg_temp.n('E') = 1, 'uma clínica não conta na outra');

-- ============================================================ 2) o mesmo celular com e sem o 9 é um lead só
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES
  ('Pessoa Um', 'Clínica Um', 'um254@exemplo.test', '(48) 98425-5001', now() - interval '3 hours'),
  ('Pessoa Dois', 'Clínica Dois', 'dois254@exemplo.test', '4784255001', now() - interval '3 hours'),   -- outro DDD, o mesmo final
  ('Fixo', 'Clínica Fixo', 'fixo254@exemplo.test', '4832225001', now() - interval '3 hours');
INSERT INTO mini_teste (telefone, clinica, especialidade, criado_em) VALUES ('554884255001', 'Clínica Um', 'pediatria', now() - interval '2 hours');
SELECT pg_temp.ok((SELECT count(*) = 3 FROM rx_leads()), 'três pessoas, três leads');
SELECT pg_temp.ok((SELECT fontes @> ARRAY['pedido', 'teste'] FROM rx_leads() WHERE nome = 'Pessoa Um'), 'o pedido com o 9 e o teste sem o 9 são o mesmo lead');
SELECT pg_temp.ok((SELECT fontes = ARRAY['pedido'] FROM rx_leads() WHERE nome = 'Pessoa Dois'), 'outro DDD com o mesmo final é outra pessoa');
SELECT pg_temp.ok(rx_lead_chave('48984255001', NULL) = 't5548984255001' AND rx_lead_chave('4832225001', NULL) = 't554832225001', 'a chave do celular com o 9 e a do fixo não mudam');
SELECT pg_temp.ok(rx_lead_resolver('w-4884255001') = rx_lead_resolver('w-5548984255001') AND rx_lead_resolver('w-4884255001') IS NOT NULL, 'o link pelo WhatsApp abre o mesmo lead nas duas formas');
-- A clínica criada com o número sem o 9 encerra o lead como cliente.
INSERT INTO cadastro (cliente_id, status, telefone, email, data_aceite, modalidade) VALUES ('CLI-T254-L', 'Em teste', '4884255001', 'outra254@exemplo.test', '2026-01-10 10:00', 'teste');
SELECT pg_temp.ok((SELECT motivo = 'cliente' AND cliente_id = 'CLI-T254-L' FROM rx_leads() WHERE nome = 'Pessoa Um'), 'a conta criada sem o 9 liga ao lead');
ROLLBACK;
