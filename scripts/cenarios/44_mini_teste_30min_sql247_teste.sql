-- Teste do sql/247 (DEC-440): o mini teste avisa a Maria 30 minutos depois da última mensagem, uma vez, e não avisa quem já
-- criou a conta. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados. Tudo numa transação desfeita no fim;
-- as pessoas e os telefones são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_mini_teste_30min_sql247_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM maria_saida; DELETE FROM mini_teste;
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test/'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
CREATE FUNCTION pg_temp.teste(p_tel text, p_msgs int, p_comecou int, p_ultima int) RETURNS uuid LANGUAGE sql AS $$
  INSERT INTO mini_teste (telefone, clinica, especialidade, n_msgs, criado_em, atualizado_em)
  VALUES (p_tel, 'Clínica Inventada', 'cardiologia', p_msgs, now() - p_comecou * interval '1 minute', now() - p_ultima * interval '1 minute') RETURNING id $$;
CREATE FUNCTION pg_temp.n(p uuid) RETURNS int LANGUAGE sql AS $$ SELECT count(*)::int FROM maria_saida WHERE tipo = 'mini_teste.concluido' AND ref_externa = p::text $$;
CREATE FUNCTION pg_temp.conta(p_cli text, p_tel text, p_zap text, p_status text, p_interna text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO cadastro (cliente_id, status, telefone, numero_whatsapp, data_aceite, interna, email)
  VALUES (p_cli, p_status, p_tel, p_zap, '2026-12-20 10:00', p_interna, lower(p_cli) || '@exemplo.test') $$;
SELECT pg_temp.conta('CLI-T247-A', '(48) 98412-4703', '', 'Em implantação', ''), pg_temp.conta('CLI-T247-B', '', '5548984124704', 'Em teste', ''),
       pg_temp.conta('CLI-T247-C', '48984124705', '', 'Cancelado', ''), pg_temp.conta('CLI-T247-I', '48984124706', '', 'Em teste', 'SIM');
DELETE FROM maria_saida;

CREATE TEMP TABLE t AS SELECT
  pg_temp.teste('5548984124701', 2, 90, 31) AS parou,        -- a última mensagem há 31 minutos
  pg_temp.teste('5548984124702', 2, 90, 29) AS ainda,        -- começou há 90 minutos, a última há 29: ainda pode voltar
  pg_temp.teste('5548984124707', 0, 90, 90) AS vazio,        -- nenhuma mensagem
  pg_temp.teste('5548984124708', 3, 800, 700) AS velho,      -- de ontem: fora da janela de 12 horas
  pg_temp.teste('5548984124703', 2, 90, 40) AS com_conta,    -- a conta, pelo telefone da clínica (com máscara)
  pg_temp.teste('554884124704', 2, 90, 40) AS com_conta_zap, -- a conta, pelo WhatsApp da assistente, sem o 9 a mais
  pg_temp.teste('5548984124705', 2, 90, 40) AS cancelou,     -- cancelou: volta a ser lead
  pg_temp.teste('5548984124706', 2, 90, 40) AS interna;      -- a clínica interna não conta como conta
SELECT count(*) FROM rx_maria_saida_lote(50);
SELECT pg_temp.ok(pg_temp.n(parou) = 1, '31 minutos depois da última mensagem, avisa') FROM t;
SELECT pg_temp.ok(pg_temp.n(ainda) = 0, 'a 29 minutos da última, ainda não, mesmo começado há 90') FROM t;
SELECT pg_temp.ok(pg_temp.n(vazio) = 0, 'sem nenhuma mensagem, nunca') FROM t;
SELECT pg_temp.ok(pg_temp.n(velho) = 0, 'o teste de mais de 12 horas não entra') FROM t;
SELECT pg_temp.ok(pg_temp.n(com_conta) = 0 AND pg_temp.n(com_conta_zap) = 0, 'quem já criou a conta não é avisado') FROM t;
SELECT pg_temp.ok(pg_temp.n(cancelou) = 1 AND pg_temp.n(interna) = 1, 'a cancelada e a interna não contam como conta') FROM t;

-- Uma vez só: outra rodada, e a pessoa que volta e chega à 5ª.
SELECT count(*) FROM rx_maria_saida_lote(50);
UPDATE mini_teste SET n_msgs = 5, atualizado_em = now() FROM t WHERE id = t.parou;
SELECT pg_temp.ok(pg_temp.n(parou) = 1, 'voltou e usou as 5: não avisa de novo') FROM t;
UPDATE maria_saida SET estado = 'entregue', corpo = NULL, fim_em = now();
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_maria_saida_lote(50)), 'entregue, não volta');

-- A 5ª mensagem, na hora; com a conta, não.
UPDATE mini_teste SET n_msgs = 5, atualizado_em = now() FROM t WHERE id = t.ainda;
SELECT pg_temp.ok(pg_temp.n(ainda) = 1, 'usou as 5: na hora') FROM t;
UPDATE mini_teste SET n_msgs = 5, atualizado_em = now() FROM t WHERE id = t.com_conta;
SELECT pg_temp.ok(pg_temp.n(com_conta) = 0, 'usou as 5 e já tem conta: não avisa') FROM t;

-- Criou a conta enquanto o aviso esperava.
SELECT pg_temp.conta('CLI-T247-D', '48984124702', '', 'Em implantação', '');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_maria_saida_lote(50) x WHERE x.tipo = 'mini_teste.concluido'), 'criou a conta na espera: o aviso não vai');
SELECT pg_temp.ok((SELECT s.estado = 'venceu' AND s.corpo IS NULL FROM maria_saida s, t WHERE s.ref_externa = t.ainda::text), 'e fica como venceu, sem o corpo');
SELECT pg_temp.ok(NOT rx_maria_tem_conta(NULL) AND NOT rx_maria_tem_conta(''), 'sem telefone, não há conta');
ROLLBACK;
