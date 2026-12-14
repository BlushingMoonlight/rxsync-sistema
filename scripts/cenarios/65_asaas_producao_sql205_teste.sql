-- Teste do sql/205 (DEC-388, #66): a troca do Asaas da RXSync do sandbox para a produção.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve; nele o sql/205 já
-- rodou, por isso o teste volta a chave ao sandbox antes). Tudo roda numa transação desfeita no fim; as clínicas e os
-- números do Asaas são inventados (a CLI-904 aqui é de teste).
-- Confere: a chave passa a producao; o pedido pendente do sandbox vira falhou e o feito não muda; a clínica interna e a
-- de teste da cobrança ficam sem os números e sem a foto, a de teste passa a interna e a cobranca_teste_cliente fica
-- vazia; a CLI-904 fica sem os números e sem a foto, com cobranca_inicio = 2027-01-15, as marcas do Pix e o último
-- pagamento; a clínica de verdade com número do sandbox não é tocada e entra na conta do aviso; o aviso e o registro;
-- rodar de novo (já na produção) não apaga os números novos; com a CLI-904 cancelada, nada muda nela; a CLI-914 (o teste
-- encerrado) fica sem os números do sandbox e sem a foto, como a clínica de teste da cobrança (o 30 não a lê), com o
-- resto do cadastro igual e o aviso pelo código, também quando ela já era a clínica de teste da cobrança no sandbox.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/65_asaas_producao_sql205_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.preparar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM central_avisos; DELETE FROM central_pedidos_asaas; DELETE FROM asaas_fotos;
  DELETE FROM central_registro WHERE evento = 'asaas_producao';
  DELETE FROM cadastro WHERE cliente_id IN ('CLI-904', 'CLI-914', 'CLI-T01', 'CLI-T02', 'CLI-R01');
  UPDATE central_config SET valor = 'sandbox' WHERE chave = 'asaas_ambiente';
  UPDATE central_config SET valor = 'CLI-T02' WHERE chave = 'cobranca_teste_cliente';
  INSERT INTO cadastro (cliente_id, nome_exibicao, modalidade, status, ativo, plano, valor_mensal, interna,
                        asaas_cliente_id, asaas_assinatura_id, asaas_taxa_id, asaas_link, asaas_valor, asaas_cobranca_em,
                        asaas_ultimo_pagamento, pagamento_fora_asaas, asaas_sem_avisos, implantacao_paga_em, cobranca_inicio)
  VALUES ('CLI-T01', 'Clínica interna de teste', 'contratado', 'Ativo', 'SIM', 'Essencial', '299', 'SIM',
          'cus_t01', 'sub_t01', 'pay_t01', 'https://sandbox.asaas.com/i/t01', '299', '2026-11-01 10:00:00', '2026-11-10', '', '', '', ''),
         ('CLI-T02', 'Clínica de teste da cobrança', 'contratado', 'Ativo', 'SIM', 'Essencial', '299', '',
          'cus_t02', 'sub_t02', '', '', '299', '2026-11-01 10:00:00', '', '', '', '', ''),
         ('CLI-904', 'Clínica Pix de teste', 'contratado', 'Ativo', 'SIM', 'Essencial', '299', '',
          'cus_904', 'sub_904', '', 'https://sandbox.asaas.com/i/904', '299', '2026-10-14 10:00:00', '2026-11-15', 'SIM', 'SIM', '2026-10-14', '2026-10-15'),
         ('CLI-R01', 'Clínica de verdade', 'contratado', 'Ativo', 'SIM', 'Essencial', '299', '',
          'cus_r01', 'sub_r01', '', '', '299', '2026-11-20 10:00:00', '', '', '', '', '');
  INSERT INTO asaas_fotos (cliente_id, cobrancas) VALUES ('CLI-T01', '[]'), ('CLI-T02', '[]'), ('CLI-904', '[]'), ('CLI-R01', '[]');
  INSERT INTO central_pedidos_asaas (cliente_id, tipo, metodo, caminho, status) VALUES
    ('CLI-R01', 'foto', 'GET', '/payments?customer=cus_r01&limit=20', 'pendente'),
    ('CLI-R01', 'foto', 'GET', '/payments?customer=cus_r01&limit=20', 'feito');
$$;
SELECT pg_temp.preparar();

\i sql/205_asaas_producao.sql
SELECT pg_temp.ok((SELECT valor FROM central_config WHERE chave = 'asaas_ambiente') = 'producao', 'a chave passa a producao');
SELECT pg_temp.ok((SELECT array_agg(status ORDER BY id) FROM central_pedidos_asaas) = ARRAY['falhou', 'feito']
  AND (SELECT resposta FROM central_pedidos_asaas WHERE status = 'falhou') LIKE 'sandbox:%', 'o pedido pendente do sandbox vira falhou; o feito não muda');
SELECT pg_temp.ok((SELECT bool_and(asaas_cliente_id || asaas_assinatura_id || asaas_taxa_id || asaas_link || asaas_valor || asaas_cobranca_em
                                   || asaas_ultimo_pagamento = '' AND interna = 'SIM') FROM cadastro WHERE cliente_id IN ('CLI-T01', 'CLI-T02')),
  'as clínicas de teste ficam sem os números do sandbox e internas');
SELECT pg_temp.ok((SELECT valor FROM central_config WHERE chave = 'cobranca_teste_cliente') = '', 'a cobranca_teste_cliente fica vazia');
SELECT pg_temp.ok((SELECT asaas_cliente_id || asaas_assinatura_id || asaas_link || asaas_valor || asaas_cobranca_em = ''
                     AND cobranca_inicio = '2027-01-15' AND pagamento_fora_asaas = 'SIM' AND asaas_sem_avisos = 'SIM'
                     AND implantacao_paga_em = '2026-10-14' AND asaas_ultimo_pagamento = '2026-11-15' AND interna = ''
                   FROM cadastro WHERE cliente_id = 'CLI-904'),
  'a CLI-904: sem os números, primeira cobrança de produção em 15/01/2027, as marcas do Pix e o último pagamento ficam');
SELECT pg_temp.ok((SELECT array_agg(cliente_id ORDER BY cliente_id) FROM asaas_fotos) = ARRAY['CLI-R01'], 'só a foto da clínica de verdade fica');
SELECT pg_temp.ok((SELECT asaas_cliente_id = 'cus_r01' AND asaas_assinatura_id = 'sub_r01' FROM cadastro WHERE cliente_id = 'CLI-R01'),
  'a clínica de verdade com número do sandbox não é tocada');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE categoria = 'financeiro' AND tipo = 'asaas_producao'
                    AND texto LIKE '%2 clínica(s) de teste%' AND texto LIKE '%15/01/2027%' AND texto LIKE '%1 pedido(s) do sandbox%'
                    AND texto LIKE '%1 clínica(s) de verdade%' AND texto NOT LIKE '%Clínica de verdade%') = 1,
  'o aviso em Financeiro com o resumo e a conta, sem nome');
SELECT pg_temp.ok((SELECT count(*) FROM central_registro WHERE evento = 'asaas_producao') = 2, 'o registro: a CLI-904 e o resumo');

-- rodar de novo, já na produção, com números novos: nada muda
UPDATE cadastro SET asaas_cliente_id = 'cus_prod904', asaas_assinatura_id = 'sub_prod904' WHERE cliente_id = 'CLI-904';
UPDATE cadastro SET asaas_cliente_id = 'cus_prodt01' WHERE cliente_id = 'CLI-T01';
\i sql/205_asaas_producao.sql
SELECT pg_temp.ok((SELECT asaas_cliente_id FROM cadastro WHERE cliente_id = 'CLI-904') = 'cus_prod904'
  AND (SELECT asaas_cliente_id FROM cadastro WHERE cliente_id = 'CLI-T01') = 'cus_prodt01'
  AND (SELECT count(*) FROM central_avisos) = 1 AND (SELECT count(*) FROM central_registro WHERE evento = 'asaas_producao') = 2,
  'rodar de novo na produção não apaga os números novos nem repete o aviso');

-- a CLI-904 cancelada: nada muda nela
SELECT pg_temp.preparar();
UPDATE cadastro SET status = 'Cancelado', ativo = 'NAO' WHERE cliente_id = 'CLI-904';
\i sql/205_asaas_producao.sql
SELECT pg_temp.ok((SELECT asaas_cliente_id = 'cus_904' AND cobranca_inicio = '2026-10-15' FROM cadastro WHERE cliente_id = 'CLI-904'),
  'com a CLI-904 cancelada, nada muda nela');
SELECT pg_temp.ok((SELECT texto FROM central_avisos WHERE tipo = 'asaas_producao') LIKE '%2 clínica(s) de verdade%',
  'ela entra na conta das clínicas com número do sandbox');

-- a CLI-914 (o teste encerrado, com os números do sandbox): limpa e como a clínica de teste da cobrança; nada mais muda
CREATE FUNCTION pg_temp.cli914() RETURNS void LANGUAGE sql AS $$
  INSERT INTO cadastro (cliente_id, nome_exibicao, email, modalidade, status, ativo, plano, valor_mensal, interna, trial_fim,
                        asaas_cliente_id, asaas_assinatura_id, asaas_taxa_id, asaas_taxa_em, asaas_link, asaas_valor,
                        asaas_cobranca_em, asaas_ultimo_pagamento, pagamento_fora_asaas, asaas_sem_avisos, implantacao_paga_em, cobranca_inicio)
  VALUES ('CLI-914', 'Clínica Teste Encerrado', 'cli-914@clinica.test', 'teste', 'Teste encerrado', 'NAO', 'Essencial', '299', '',
          to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date - 5, 'YYYY-MM-DD'),
          'cus_914', 'sub_914', 'pay_914', '2026-12-01 10:00:00', 'https://sandbox.asaas.com/i/914', '299',
          '2026-12-01 10:00:00', '', '', '', '', '');
  INSERT INTO asaas_fotos (cliente_id, cobrancas) VALUES ('CLI-914', '[]');
$$;
SELECT pg_temp.preparar();
SELECT pg_temp.cli914();
\i sql/205_asaas_producao.sql
SELECT pg_temp.ok((SELECT asaas_cliente_id || asaas_assinatura_id || asaas_taxa_id || asaas_taxa_em || asaas_link || asaas_cobranca_em = ''
                     AND status = 'Teste encerrado' AND modalidade = 'teste' AND ativo = 'NAO' AND plano = 'Essencial'
                     AND interna = '' AND asaas_valor = '299' AND cobranca_inicio = ''
                   FROM cadastro WHERE cliente_id = 'CLI-914'),
  'a CLI-914 fica sem o cliente, a assinatura, a taxa, o link e a marca da cobrança do sandbox; o resto do cadastro não muda');
SELECT pg_temp.ok(rx_central_cfg('cobranca_teste_cliente') = 'CLI-914' AND NOT EXISTS (SELECT 1 FROM asaas_fotos WHERE cliente_id = 'CLI-914'),
  'a CLI-914 passa a ser a clínica de teste da cobrança, sem a foto do Asaas');
SELECT pg_temp.ok((SELECT bool_and(interna = 'SIM' AND asaas_cliente_id = '') FROM cadastro WHERE cliente_id IN ('CLI-T01', 'CLI-T02')),
  'a clínica de teste da cobrança de antes segue limpa e interna');
-- a consulta do "Ler cadastros" do 30 (sql/084): na produção, a clínica de teste da cobrança não é lida, logo não é cobrada
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = 'CLI-914' AND COALESCE(btrim(status), '') <> 'Dados apagados'
    AND (COALESCE(btrim(asaas_cobranca_em), '') <> '' OR lower(btrim(modalidade)) IN ('contratado', 'teste')) AND COALESCE(btrim(interna), '') <> 'SIM'
    AND NOT (rx_asaas_api() = 'https://api.asaas.com/v3' AND cliente_id = COALESCE(rx_central_cfg('cobranca_teste_cliente'), ''))),
  'o 30 não lê a CLI-914 na produção: nenhuma cobrança nem mensagem a ela');
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE tipo = 'asaas_producao' AND texto LIKE '%A CLI-914 (teste encerrado) foi limpa%'
                    AND texto LIKE '%1 clínica(s) de verdade%' AND texto NOT LIKE '%Teste Encerrado%') = 1,
  'o aviso diz que a CLI-914 foi limpa, pelo código, e ela não entra na conta das clínicas com número do sandbox');
SELECT pg_temp.ok((SELECT count(*) FROM central_registro WHERE evento = 'asaas_producao' AND detalhe ->> 'cliente_id' = 'CLI-914') = 1,
  'o registro da CLI-914');
-- ela já era a clínica de teste da cobrança no sandbox: não passa a interna
SELECT pg_temp.preparar();
SELECT pg_temp.cli914();
UPDATE central_config SET valor = 'CLI-914' WHERE chave = 'cobranca_teste_cliente';
\i sql/205_asaas_producao.sql
SELECT pg_temp.ok((SELECT interna = '' AND asaas_cliente_id = '' AND status = 'Teste encerrado' FROM cadastro WHERE cliente_id = 'CLI-914')
  AND rx_central_cfg('cobranca_teste_cliente') = 'CLI-914',
  'já como a clínica de teste da cobrança no sandbox, a CLI-914 não passa a interna e segue como ela');
DELETE FROM cadastro WHERE cliente_id = 'CLI-914';

-- sem nada a limpar (o banco de teste): só a chave, sem aviso
DELETE FROM central_avisos; DELETE FROM central_pedidos_asaas; DELETE FROM asaas_fotos;
DELETE FROM cadastro WHERE cliente_id IN ('CLI-904', 'CLI-T01', 'CLI-T02', 'CLI-R01');
UPDATE central_config SET valor = 'sandbox' WHERE chave = 'asaas_ambiente';
UPDATE central_config SET valor = '' WHERE chave = 'cobranca_teste_cliente';
\i sql/205_asaas_producao.sql
SELECT pg_temp.ok((SELECT valor FROM central_config WHERE chave = 'asaas_ambiente') = 'producao' AND NOT EXISTS (SELECT 1 FROM central_avisos),
  'sem nada a limpar: só a chave, sem aviso');
ROLLBACK;
