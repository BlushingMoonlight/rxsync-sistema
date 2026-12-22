-- Teste do sql/252 (DEC-450): o aviso de clínica parada não se perde quando a primeira entrega falha, e a indicação
-- reconhece o mesmo celular com ou sem o 9. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados. Tudo numa
-- transação desfeita no fim; os dados são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_parado_e_indicacao_sql252_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM maria_saida; DELETE FROM mini_teste;
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test/'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
UPDATE central_config SET valor = 'onboarding.parado' WHERE chave = 'maria_eventos';

-- ============================================================ 1) o aviso de clínica parada
INSERT INTO cadastro (cliente_id, status, telefone, email, data_aceite)
SELECT 'CLI-T252-' || x.k, x.status, '4898425' || x.fim, lower(x.k) || '252@exemplo.test', '2026-01-10 10:00'
  FROM (VALUES ('TE', 'Em teste', '2001'), ('AG', 'Aguardando dados', '2002'), ('IM', 'Em implantação', '2003'), ('PG', 'Pago', '2004'),
               ('AR', 'Em teste', '2005'), ('SA', 'Em teste', '2006'), ('CO', 'Em implantação', '2007'), ('CP', 'Em implantação', '2008'),
               ('NA', 'Em implantação', '2009'), ('IN', 'Em teste', '2010')) x(k, status, fim);
-- O 25 grava o parado_aviso (o gatilho cria o aviso); o do "conectar" vem da retomada.
UPDATE cadastro SET parado_aviso = '2026-01-13' WHERE cliente_id LIKE 'CLI-T252-%' AND cliente_id NOT IN ('CLI-T252-CO', 'CLI-T252-CP');
SELECT rx_maria_evento_cliente('onboarding.parado', c, 'conectar', '{"etapa": "conectar_whatsapp"}') FROM unnest(ARRAY['CLI-T252-CO', 'CLI-T252-CP']) c;
SELECT pg_temp.ok((SELECT count(*) = 10 FROM maria_saida WHERE tipo = 'onboarding.parado'), 'o aviso nasce nas quatro situações e no "conectar"');
CREATE FUNCTION pg_temp.st(k text) RETURNS text LANGUAGE sql AS $$ SELECT estado FROM maria_saida WHERE tipo = 'onboarding.parado' AND ref_externa = 'CLI-T252-' || k $$;

-- A que conecta antes mesmo da primeira tentativa não recebe.
UPDATE cadastro SET status = 'Ativo', data_golive = '2026-01-13' WHERE cliente_id = 'CLI-T252-NA';
CREATE TEMP TABLE t_1 AS SELECT * FROM rx_maria_saida_lote(50);
SELECT pg_temp.ok((SELECT count(*) = 9 FROM t_1), 'a primeira tentativa leva as que ainda estão paradas');
-- A primeira entrega falha para todas (a Maria com erro 500).
SELECT rx_maria_saida_resultado(evento_id, 500, false) FROM t_1;
-- Enquanto a fila espera: uma vai ao ar (a data do go-live, mesmo com a situação ainda antiga), uma sai, uma conecta, uma
-- do "conectar" muda de passo e uma vira interna.
UPDATE cadastro SET data_golive = '2026-01-13' WHERE cliente_id = 'CLI-T252-AR';
UPDATE cadastro SET status = 'Teste encerrado' WHERE cliente_id = 'CLI-T252-SA';
UPDATE cadastro SET status = 'Pago' WHERE cliente_id = 'CLI-T252-CP';
UPDATE cadastro SET interna = 'SIM' WHERE cliente_id = 'CLI-T252-IN';
UPDATE maria_saida SET proxima_em = now() WHERE estado = 'pendente';
CREATE TEMP TABLE t_2 AS SELECT * FROM rx_maria_saida_lote(50);
SELECT pg_temp.ok(pg_temp.st('TE') = 'pendente' AND EXISTS (SELECT 1 FROM t_2 WHERE corpo->>'ref_externa' = 'CLI-T252-TE'), 'em teste: tenta de novo');
SELECT pg_temp.ok(pg_temp.st('AG') = 'pendente' AND EXISTS (SELECT 1 FROM t_2 WHERE corpo->>'ref_externa' = 'CLI-T252-AG'), 'aguardando dados: tenta de novo');
SELECT pg_temp.ok(pg_temp.st('PG') = 'pendente' AND EXISTS (SELECT 1 FROM t_2 WHERE corpo->>'ref_externa' = 'CLI-T252-PG'), 'paga: tenta de novo');
SELECT pg_temp.ok(pg_temp.st('IM') = 'pendente' AND pg_temp.st('CO') = 'pendente', 'em implantação: tenta de novo, como já era');
SELECT pg_temp.ok(pg_temp.st('NA') = 'venceu', 'quem conectou antes da primeira tentativa não recebe');
SELECT pg_temp.ok(pg_temp.st('AR') = 'venceu', 'quem foi ao ar enquanto esperava não recebe');
SELECT pg_temp.ok(pg_temp.st('SA') = 'venceu' AND pg_temp.st('IN') = 'venceu', 'quem saiu, ou virou interna, também não');
SELECT pg_temp.ok(pg_temp.st('CP') = 'venceu', 'o do "conectar" só vale em "Em implantação", como nasce');
SELECT pg_temp.ok((SELECT count(*) = 5 FROM t_2) AND NOT EXISTS (SELECT 1 FROM maria_saida WHERE estado = 'venceu' AND corpo IS NOT NULL), 'só as cinco vão, e o vencido fica sem o corpo');

-- ============================================================ 2) a indicação: o mesmo celular com ou sem o 9
INSERT INTO cadastro (cliente_id, status, telefone, numero_whatsapp, dono_whatsapp, email)
VALUES ('CLI-T252-Q', 'Ativo', '(48) 98425-3001', '554884253002', '', 'q252@exemplo.test'),
       ('CLI-T252-1', 'Em teste', '4884253001', '', '', 'i1@exemplo.test'),        -- o da conta, sem o 9
       ('CLI-T252-2', 'Em teste', '', '', '48984253002', 'i2@exemplo.test'),       -- o da assistente de quem indicou, com o 9
       ('CLI-T252-3', 'Em teste', '48984253001', '', '', 'i3@exemplo.test'),       -- igual, na mesma forma
       ('CLI-T252-4', 'Em teste', '47984253001', '4784253002', '', 'i4@exemplo.test'),  -- outro DDD, o mesmo final
       ('CLI-T252-5', 'Em teste', '48984253009', '', '', 'i5@exemplo.test'),       -- outro número
       ('CLI-T252-6', 'Em teste', '', '', '', 'i6@exemplo.test'),                  -- sem telefone
       ('CLI-T252-7', 'Em teste', '84253001', '', '', 'i7@exemplo.test');          -- sem o DDD: não compara
CREATE FUNCTION pg_temp.zap(n text) RETURNS boolean LANGUAGE sql AS $$
  SELECT (rx_indicacao_bate(a, b)->>'whatsapp')::boolean FROM cadastro a, cadastro b WHERE a.cliente_id = 'CLI-T252-Q' AND b.cliente_id = 'CLI-T252-' || n $$;
SELECT pg_temp.ok(pg_temp.zap('1'), 'o mesmo celular sem o 9 bate');
SELECT pg_temp.ok(pg_temp.zap('2'), 'o da assistente gravado sem o 9 bate com o do dono com o 9');
SELECT pg_temp.ok(pg_temp.zap('3'), 'o mesmo número na mesma forma bate, como já era');
SELECT pg_temp.ok(NOT pg_temp.zap('4'), 'DDD diferente com o mesmo final não bate');
SELECT pg_temp.ok(NOT pg_temp.zap('5') AND NOT pg_temp.zap('6') AND NOT pg_temp.zap('7'), 'outro número, nenhum número ou sem o DDD: não bate');
SELECT pg_temp.ok((SELECT NOT (rx_indicacao_bate(a, a)->>'whatsapp')::boolean FROM cadastro a WHERE a.cliente_id = 'CLI-T252-6'), 'dois sem telefone não batem');

-- O caminho inteiro: a indicação suspeita vai para conferir; a de outro DDD segue em teste.
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado) VALUES ('CLI-T252-Q', 'CLI-T252-1', 'T25201', 'em_teste'), ('CLI-T252-Q', 'CLI-T252-4', 'T25204', 'em_teste');
SELECT rx_indicacao_para_conferir(i.id, rx_indicacao_bate(a, b), 'ao criar a conta')
  FROM indicacoes i JOIN cadastro a ON a.cliente_id = i.quem_indicou JOIN cadastro b ON b.cliente_id = i.indicado WHERE i.quem_indicou = 'CLI-T252-Q';
SELECT pg_temp.ok((SELECT estado = 'conferir' AND motivo = 'mesmo_whatsapp' FROM indicacoes WHERE indicado = 'CLI-T252-1'), 'o mesmo celular sem o 9 vai para conferir');
SELECT pg_temp.ok((SELECT estado = 'em_teste' FROM indicacoes WHERE indicado = 'CLI-T252-4'), 'o de outro DDD segue em teste');
ROLLBACK;
