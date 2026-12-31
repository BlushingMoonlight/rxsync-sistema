-- Teste do sql/260 (DEC-463): quem é cliente e a etapa em código fixo, na consulta de estado da Maria. Num banco LOCAL com
-- tudo aplicado (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim. Só dados inventados.
-- Confere:
--   1) cada caso da clínica: a relação, o código e a etapa por extenso, que continua igual;
--   2) quem não conta (a interna, a de teste da cobrança) nunca é cliente e segue sem resposta;
--   3) o lead sem conta: chegou, conversa (só quando a pessoa respondeu, ou o Jean marcou) e perdido; e o lead com conta;
--   4) os códigos são só os do contrato, nas duas relações, e a resposta continua abaixo de 1 KB.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/49_relacao_e_etapa_sql260_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.d(p integer) RETURNS text LANGUAGE sql AS $$ SELECT to_char(rx_central_hoje() + p, 'YYYY-MM-DD') $$;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM maria_bloqueados; DELETE FROM maria_lead_eventos; DELETE FROM pedidos_demonstracao; DELETE FROM mini_teste; DELETE FROM leads_marcas;

-- 1) a tabela dos casos: os campos do cadastro e o que se espera
CREATE TEMP TABLE t_caso (n serial, nome text, campos jsonb, relacao text, codigo text, etapa text);
INSERT INTO t_caso (nome, campos, relacao, codigo, etapa) VALUES
 ('no ar, mensalidade paga',               '{"asaas_ultimo_pagamento": "2026-12-01"}', 'cliente', 'em_dia', 'No ar'),
 ('no ar, nunca pagou',                    '{"asaas_assinatura_id": "sub_1", "asaas_link": "https://www.asaas.com/i/x"}', 'lead', 'fechando', 'No ar'),
 ('só a taxa de implantação paga',         '{"implantacao_paga_em": "2026-12-01", "asaas_taxa_id": "pay_1"}', 'lead', 'fechando', 'No ar'),
 ('Pix combinado fora do Asaas',           '{"pagamento_fora_asaas": "SIM"}', 'cliente', 'em_dia', 'No ar'),
 ('Pix combinado com aviso de atraso velho', '{"pagamento_fora_asaas": "SIM", "inadimplencia_aviso": "@-3"}', 'cliente', 'em_dia', 'No ar'),
 ('em atraso, já pagou antes',             '{"asaas_ultimo_pagamento": "2026-11-01", "inadimplencia_aviso": "@-3"}', 'cliente', 'atrasada', 'No ar'),
 ('em atraso na primeira cobrança',        '{"asaas_assinatura_id": "sub_1", "inadimplencia_aviso": "@-3"}', 'lead', 'fechando', 'No ar'),
 ('suspensa, já pagou antes',              '{"status": "Suspenso", "ativo": "NAO", "suspenso_em": "@-2", "asaas_ultimo_pagamento": "2026-11-01"}', 'cliente', 'suspensa', 'Suspensa'),
 ('suspensa, nunca pagou',                 '{"status": "Suspenso", "ativo": "NAO", "suspenso_em": "@-2"}', 'lead', 'fechando', 'Suspensa'),
 ('congelada',                             '{"status": "Congelado", "ativo": "NAO", "asaas_ultimo_pagamento": "2026-11-01"}', 'cliente', 'congelada', 'Congelada'),
 ('pausada pelo painel',                   '{"ativo": "NAO", "pausa_painel_em": "2026-12-20 10:00", "asaas_ultimo_pagamento": "2026-12-01"}', 'cliente', 'pausada', 'No ar'),
 ('pausada a pedido',                      '{"ativo": "NAO", "pausa_pedido_em": "2026-12-20 10:00", "asaas_ultimo_pagamento": "2026-12-01"}', 'cliente', 'pausada', 'No ar'),
 ('parada sem ser pausa (o WhatsApp caiu)', '{"ativo": "NAO", "asaas_ultimo_pagamento": "2026-12-01"}', 'cliente', 'em_dia', 'No ar'),
 ('saída marcada para depois',             '{"cancelar_em": "@+10", "asaas_ultimo_pagamento": "2026-12-01"}', 'cliente', 'saindo', 'No ar'),
 ('saída marcada, nunca pagou',            '{"cancelar_em": "@+10"}', 'lead', 'perdido', 'No ar'),
 ('o contrato termina hoje',               '{"cancelar_em": "@+0", "asaas_ultimo_pagamento": "2026-12-01"}', 'lead', 'perdido', 'No ar'),
 ('cancelada, já pagou',                   '{"status": "Cancelado", "ativo": "NAO", "asaas_ultimo_pagamento": "2026-12-01"}', 'lead', 'perdido', 'Cancelada'),
 ('em exclusão',                           '{"status": "Excluir agora", "ativo": "NAO", "asaas_ultimo_pagamento": "2026-12-01"}', 'lead', 'perdido', 'Cancelada'),
 ('dados apagados',                        '{"status": "Dados apagados", "ativo": "NAO"}', 'lead', 'perdido', 'Dados apagados'),
 ('em implantação, já pagou',              '{"status": "Em implantação", "data_golive": "", "asaas_ultimo_pagamento": "2026-12-01"}', 'cliente', 'em_dia', 'Em implantação'),
 ('contratou e não pagou',                 '{"status": "Em implantação", "data_golive": ""}', 'lead', 'fechando', 'Em implantação'),
 ('teste no ar',                           '{"modalidade": "teste", "trial_fim": "@+4"}', 'lead', 'teste', 'Em teste'),
 ('teste em configuração',                 '{"modalidade": "teste", "status": "Em implantação", "data_golive": ""}', 'lead', 'teste', 'Em teste'),
 ('teste que escolheu o plano',            '{"modalidade": "teste", "trial_fim": "@+4", "trial_aviso": "painel 2026-12-22T10:00:00Z"}', 'lead', 'fechando', 'Em teste'),
 ('teste só com o aviso do fim',           '{"modalidade": "teste", "trial_fim": "@+2", "trial_aviso": "2026-12-22"}', 'lead', 'teste', 'Em teste'),
 ('teste com a cobrança criada',           '{"modalidade": "teste", "trial_fim": "@+1", "asaas_assinatura_id": "sub_1"}', 'lead', 'fechando', 'Em teste'),
 ('teste que acabou de pagar',             '{"modalidade": "teste", "status": "Pago", "trial_fim": "@+4", "asaas_ultimo_pagamento": "2026-12-22"}', 'cliente', 'em_dia', 'Em teste'),
 ('teste encerrado há 15 dias',            '{"modalidade": "teste", "status": "Teste encerrado", "ativo": "NAO", "trial_fim": "@-15"}', 'lead', 'teste', 'Teste encerrado'),
 ('teste encerrado há 16 dias',            '{"modalidade": "teste", "status": "Teste encerrado", "ativo": "NAO", "trial_fim": "@-16", "teste_encerrado_em": "@-15", "asaas_assinatura_id": "sub_1"}', 'lead', 'perdido', 'Teste encerrado'),
 ('teste encerrado sem a data',            '{"modalidade": "teste", "status": "Teste encerrado", "ativo": "NAO"}', 'lead', 'perdido', 'Teste encerrado'),
 ('cadastro sem o aceite',                 '{"status": "Lead sem aceite", "ativo": "NAO", "data_golive": ""}', 'lead', 'chegou', 'Aguardando dados'),
 ('data de saída que não se entende',      '{"cancelar_em": "a combinar", "asaas_ultimo_pagamento": "2026-12-01"}', 'cliente', 'em_dia', 'No ar');
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, data_golive, telefone)
SELECT 'CLI-T260-' || n, 'Ativo', 'SIM', 'contratado', 'Gestao', pg_temp.d(-30), '4890000260' || lpad(n::text, 2, '0') FROM t_caso;
DO $$ DECLARE t record; k text; v text; BEGIN
  FOR t IN SELECT * FROM t_caso LOOP
    FOR k, v IN SELECT * FROM jsonb_each_text(t.campos) LOOP
      EXECUTE format('UPDATE cadastro SET %I = $1 WHERE cliente_id = $2', k) USING CASE WHEN v ~ '^@' THEN pg_temp.d(substr(v, 2)::int) ELSE v END, 'CLI-T260-' || t.n;
    END LOOP;
  END LOOP;
END $$;
DELETE FROM maria_saida;
INSERT INTO maria_saida (tipo, ref_externa) SELECT 'cliente.golive', 'CLI-T260-' || n FROM t_caso;
CREATE TEMP TABLE t_r AS SELECT t.*, rx_maria_estado('clinica', 'CLI-T260-' || n) AS r FROM t_caso t;
SELECT pg_temp.ok(r->>'relacao' = relacao AND r->>'etapa_codigo' = codigo AND r->>'etapa' = etapa,
                  format('%s: %s, %s (veio %s, %s, %s)', nome, relacao, codigo, r->>'relacao', r->>'etapa_codigo', r->>'etapa')) FROM t_r ORDER BY n;
-- a saída pedida pelo painel, sem a data gravada ainda, e a que foi desfeita
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, expira_em, confirmado_em, caso) VALUES ('CLI-T260-1', 1, 'a@exemplo.test', 't260-a', now() + interval '1 day', now(), 'mensal');
SELECT pg_temp.ok(rx_maria_estado('clinica', 'CLI-T260-1')->>'etapa_codigo' = 'saindo', 'a saída confirmada pelo painel');
UPDATE conta_exclusoes SET anulado_em = now() WHERE link_hash = 't260-a';
SELECT pg_temp.ok(rx_maria_estado('clinica', 'CLI-T260-1')->>'etapa_codigo' = 'em_dia', 'a saída desfeita');

-- 2) quem não conta
UPDATE cadastro SET interna = 'SIM' WHERE cliente_id = 'CLI-T260-1';
SELECT pg_temp.ok((SELECT rx_clinica_ja_pagou(c) AND rx_relacao(c) IS NULL FROM cadastro c WHERE cliente_id = 'CLI-T260-1') AND rx_maria_estado('clinica', 'CLI-T260-1') IS NULL,
                  'a interna não é cliente, mesmo com pagamento, e segue sem resposta');
UPDATE central_config SET valor = 'CLI-T260-4' WHERE chave = 'cobranca_teste_cliente';
SELECT pg_temp.ok((SELECT rx_relacao(c) IS NULL FROM cadastro c WHERE cliente_id = 'CLI-T260-4'), 'a de teste da cobrança também não');
UPDATE central_config SET valor = '' WHERE chave = 'cobranca_teste_cliente';

-- 3) o lead: A só chegou; B a Maria escreveu; C respondeu; D sem interesse; E é o dono da clínica que paga; F o da que está em teste
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em)
SELECT 'Pessoa Inventada ' || x, 'Clínica ' || x, lower(x) || '260@exemplo.test', '4890000270' || i, now() - interval '3 hours' FROM unnest(ARRAY['A', 'B', 'C', 'D', 'E', 'F']) WITH ORDINALITY t(x, i);
UPDATE cadastro SET telefone = '48900002705', data_aceite = pg_temp.d(-40) WHERE cliente_id = 'CLI-T260-6';
UPDATE cadastro SET telefone = '48900002706', data_aceite = pg_temp.d(-3) WHERE cliente_id = (SELECT 'CLI-T260-' || n FROM t_caso WHERE nome = 'teste no ar');
CREATE FUNCTION pg_temp.ref(p text) RETURNS text LANGUAGE sql AS $$ SELECT id::text FROM pedidos_demonstracao WHERE nome = 'Pessoa Inventada ' || p $$;
CREATE FUNCTION pg_temp.ev(p text, p_sit text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO maria_lead_eventos (evento_id, conteudo, ref_externa, situacao, ocorrido_em) VALUES (gen_random_uuid(), 'x', pg_temp.ref(p), p_sit, now()) $$;
CREATE FUNCTION pg_temp.marca(p text, p_estado text, p_motivo text, p_por text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO leads_marcas (lead, estado, motivo, por, fontes) SELECT x.lead, p_estado, p_motivo, p_por, x.refs FROM rx_leads() x WHERE 'p-' || pg_temp.ref(p) = ANY (x.refs) $$;
CREATE FUNCTION pg_temp.l(p text) RETURNS text LANGUAGE sql AS $$ SELECT (r->>'relacao') || ' ' || (r->>'etapa_codigo') || ' ' || (r->>'etapa') FROM rx_maria_estado('lead', pg_temp.ref(p)) r $$;
INSERT INTO maria_saida (tipo, ref_externa) SELECT 'formulario.enviado', id::text FROM pedidos_demonstracao;
SELECT pg_temp.ev('B', 'conversa_abriu'), pg_temp.marca('B', 'conversa', NULL, 'maria'), pg_temp.ev('C', 'respondeu'), pg_temp.marca('C', 'conversa', NULL, 'maria'),
       pg_temp.ev('D', 'sem_interesse'), pg_temp.marca('D', 'encerrado', 'nao_quis', 'maria');
SELECT pg_temp.ok(pg_temp.l('A') = 'lead chegou sem_resposta', 'o lead que chegou');
SELECT pg_temp.ok(pg_temp.l('B') = 'lead chegou conversa', 'só a Maria escreveu: chegou (a etapa por extenso segue "conversa")');
SELECT pg_temp.ok(pg_temp.l('C') = 'lead conversa conversa', 'a pessoa respondeu: conversa');
SELECT pg_temp.ok(pg_temp.l('D') = 'lead perdido encerrado', 'sem interesse: perdido');
SELECT pg_temp.ok(pg_temp.l('E') = 'cliente atrasada contratou', 'o lead com a clínica que já pagou: cliente');
SELECT pg_temp.ok(pg_temp.l('F') = 'lead teste teste', 'o lead com a clínica em teste: lead');
SELECT pg_temp.marca('A', 'conversa', NULL, 'jean');
SELECT pg_temp.ok(pg_temp.l('A') = 'lead conversa conversa', 'o Jean marcou a conversa');

-- 4) os códigos e o tamanho
SELECT pg_temp.ok((SELECT bool_and(CASE r->>'relacao' WHEN 'cliente' THEN r->>'etapa_codigo' IN ('em_dia', 'atrasada', 'suspensa', 'pausada', 'congelada', 'saindo')
                                                     ELSE r->>'etapa_codigo' IN ('chegou', 'conversa', 'teste', 'fechando', 'perdido') END AND octet_length(r::text) < 900) FROM t_r),
                  'só os códigos do contrato, e a resposta bem abaixo de 1 KB');
ROLLBACK;
