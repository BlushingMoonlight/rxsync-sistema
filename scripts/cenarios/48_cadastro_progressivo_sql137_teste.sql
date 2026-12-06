-- Teste do sql/137 (o pagar do cadastro progressivo, DEC-283). Num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os dados são inventados.
-- Confere: o dígito verificador do CPF e do CNPJ; só o dono, pela sessão; só a conta em teste sem plano, depois do
-- go-live e até 15 dias depois do fim do teste; o pedido repetido em 15 minutos; o valor da tabela precos; e que o
-- caminho de hoje fica igual: o contrato do contratar de hoje (com o faturamento no aceite), a clínica em teste com plano
-- e as clínicas no meio do cadastro antigo (o onboarding do 21 e do 22, o conectar) não mudam em nada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/48_cadastro_progressivo_sql137_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.linha(p text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT to_jsonb(c) - 'row_number' FROM cadastro c WHERE cliente_id = p;
$$;
CREATE FUNCTION pg_temp.dados(p_doc text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('plano', 'gestao', 'forma', 'parcelado', 'documento', p_doc, 'nome', 'Clínica Inventada Ltda',
    'cep', '80000-000', 'logradouro', 'Rua Inventada', 'numero', '100', 'cidade', 'Curitiba', 'uf', 'pr');
$$;
CREATE FUNCTION pg_temp.sessao(p_cliente text, p_papel text, p_token text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES (p_cliente, lower(p_cliente) || '-' || p_papel || '@clinica-t138.test', p_papel);
  INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
    SELECT rx_central_sha(p_token), id, cliente_id, now() + interval '8 hours', 'codigo' FROM painel_usuarios
     WHERE cliente_id = p_cliente AND papel = p_papel;
$$;

-- 1) O dígito verificador.
SELECT pg_temp.ok(rx_cpf_cnpj_ok('529.982.247-25') AND rx_cpf_cnpj_ok('11222333000181'), 'o CPF e o CNPJ certos passam, com ou sem máscara');
SELECT pg_temp.ok(NOT rx_cpf_cnpj_ok('52998224726') AND NOT rx_cpf_cnpj_ok('11222333000182') AND NOT rx_cpf_cnpj_ok('11111111111')
  AND NOT rx_cpf_cnpj_ok('123') AND NOT rx_cpf_cnpj_ok(NULL), 'o dígito errado, os números repetidos, o tamanho errado e o vazio não passam');

-- As clínicas: N (conta nova, no ar, sem plano), C (contrato do contratar de hoje, aceite com o faturamento, ainda sem
-- pagar), T (teste do contratar de hoje, com plano), O (contrato do cadastro antigo no onboarding: Pago, Aguardando dados),
-- I (contrato antigo em implantação, no conectar), V (conta nova cujo teste acabou há mais de 15 dias).
INSERT INTO cadastro (cliente_id, email, status, ativo, modalidade, plano, valor_mensal, cnpj, razao_social, endereco_faturamento, token_autoedicao,
                      data_golive, trial_fim, onboarding_status, data_aceite, _aceite_termos)
VALUES ('CLI-T138-N', 'n@clinica-t138.test', 'Ativo', 'SIM', 'teste', '', '', '', '', '', 'T138Nabcdefghijkmnopqrstuvw', '2026-12-01 10:00:00',
        to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date + 3, 'YYYY-MM-DD'), 'Minimo', '2026-12-01 09:00:00', ''),
       ('CLI-T138-C', 'c@clinica-t138.test', 'Aceite registrado', 'NAO', 'contratado', 'Gestao', '599', '11222333000181', 'Contrato Inventado Ltda',
        'Rua Inventada, 1, CEP 80000-000', 'T138Cabcdefghijkmnopqrstuvw', '', '', '', '2026-12-05 10:00:00', 'SIM'),
       ('CLI-T138-T', 't@clinica-t138.test', 'Ativo', 'SIM', 'teste', 'Essencial', '299', '11222333000181', 'Teste Inventado Ltda',
        'Rua Inventada, 2, CEP 80000-000', 'T138Tabcdefghijkmnopqrstuvw', '2026-12-01 10:00:00',
        to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date + 3, 'YYYY-MM-DD'), 'Concluido', '2026-11-30 10:00:00', 'SIM'),
       ('CLI-T138-O', 'o@clinica-t138.test', 'Aguardando dados', 'NAO', 'contratado', 'Essencial', '299', '11222333000181', 'Onboarding Inventado Ltda',
        'Rua Inventada, 3, CEP 80000-000', 'T138Oabcdefghijkmnopqrstuvw', '', '', 'Enviado', '2026-11-20 10:00:00', 'SIM'),
       ('CLI-T138-I', 'i@clinica-t138.test', 'Em implantação', 'NAO', 'contratado', 'Essencial', '299', '11222333000181', 'Conectar Inventado Ltda',
        'Rua Inventada, 4, CEP 80000-000', 'T138Iabcdefghijkmnopqrstuvw', '', '', 'Concluido', '2026-11-20 10:00:00', 'SIM'),
       ('CLI-T138-V', 'v@clinica-t138.test', 'Teste encerrado', 'NAO', 'teste', '', '', '', '', '', 'T138Vabcdefghijkmnopqrstuvw', '2026-10-01 10:00:00',
        to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date - 16, 'YYYY-MM-DD'), 'Minimo', '2026-10-01 09:00:00', '');
-- As sessões (só valem neste banco de teste): N a1, C c1, T b1, O d1, I f1, V a2; a equipe da N, e1.
SELECT pg_temp.sessao('CLI-T138-' || x, 'dono', repeat(t, 32))
  FROM (VALUES ('N', 'a1'), ('C', 'c1'), ('T', 'b1'), ('O', 'd1'), ('I', 'f1'), ('V', 'a2')) v(x, t);
SELECT pg_temp.sessao('CLI-T138-N', 'equipe', repeat('e1', 32));
CREATE TEMP TABLE antes AS SELECT cliente_id, pg_temp.linha(cliente_id) AS l FROM cadastro WHERE cliente_id LIKE 'CLI-T138-%';

-- 2) O caminho de hoje fica igual: o contrato do contratar de hoje, o teste com plano e o cadastro antigo recusam e não mudam.
SELECT pg_temp.ok(NOT (rx_conta_pagar(repeat(t, 32), pg_temp.dados('52998224725'))->>'ok')::boolean, 'a clínica ' || x || ' do caminho de hoje recebe a recusa')
  FROM (VALUES ('C', 'c1'), ('T', 'b1'), ('O', 'd1'), ('I', 'f1')) v(x, t);
SELECT pg_temp.ok((SELECT bool_and(pg_temp.linha(a.cliente_id) = a.l) FROM antes a WHERE a.cliente_id IN ('CLI-T138-C', 'CLI-T138-T', 'CLI-T138-O', 'CLI-T138-I')),
  'nada muda no contrato do contratar de hoje, no teste com plano, no onboarding nem no conectar');

-- 3) Só o dono, pela sessão; a sessão inventada não passa.
SELECT pg_temp.ok(rx_conta_pagar(repeat('e1', 32), pg_temp.dados('11222333000181'))->>'mensagem' LIKE 'Só o dono da conta pode fazer isso.%', 'a equipe recebe a recusa');
SELECT pg_temp.ok((rx_conta_pagar(repeat('f9', 32), pg_temp.dados('11222333000181'))->>'entrar')::boolean, 'a sessão que não existe manda entrar de novo');
SELECT pg_temp.ok(pg_temp.linha('CLI-T138-N') = (SELECT l FROM antes WHERE cliente_id = 'CLI-T138-N'), 'e nada é gravado na conta nova');

-- 4) O teste que acabou há mais de 15 dias (os dados já vão ser apagados) não gera cobrança.
SELECT pg_temp.ok(NOT (rx_conta_pagar(repeat('a2', 32), pg_temp.dados('11222333000181'))->>'ok')::boolean, 'o teste acabado há mais de 15 dias recebe a recusa');

-- 5) Os campos: cada um diz o que falta.
SELECT pg_temp.ok(rx_conta_pagar(repeat('a1', 32), pg_temp.dados('11222333000181') || '{"plano": "enterprise"}')->>'campo' = 'plano', 'o plano fora da lista');
SELECT pg_temp.ok(rx_conta_pagar(repeat('a1', 32), pg_temp.dados('11222333000181') || '{"forma": "semestral"}')->>'campo' = 'forma', 'o ciclo fora da lista');
SELECT pg_temp.ok(rx_conta_pagar(repeat('a1', 32), pg_temp.dados('5299822472'))->>'campo' = 'documento', 'o documento com 10 dígitos');
SELECT pg_temp.ok(rx_conta_pagar(repeat('a1', 32), pg_temp.dados('11222333000181') || '{"nome": " "}')->>'mensagem' = 'Escreva a razão social.', 'a razão social vazia no CNPJ');
SELECT pg_temp.ok(rx_conta_pagar(repeat('a1', 32), pg_temp.dados('52998224725') || '{"nome": ""}')->>'mensagem' = 'Escreva o nome de quem paga.', 'o nome vazio no CPF');
SELECT pg_temp.ok(rx_conta_pagar(repeat('a1', 32), pg_temp.dados('11222333000181') || '{"cep": "8000"}')->>'campo' = 'cep', 'o CEP curto');
SELECT pg_temp.ok(rx_conta_pagar(repeat('a1', 32), pg_temp.dados('11222333000181') || '{"logradouro": ""}')->>'campo' = 'logradouro', 'a rua vazia');
SELECT pg_temp.ok(rx_conta_pagar(repeat('a1', 32), pg_temp.dados('11222333000181') || '{"numero": ""}')->>'campo' = 'numero', 'o número vazio');
SELECT pg_temp.ok(pg_temp.linha('CLI-T138-N') = (SELECT l FROM antes WHERE cliente_id = 'CLI-T138-N'), 'nenhuma recusa grava nada');

-- 6) O certo: o valor vem da tabela precos (o da página não conta), só dígitos, e o pedido ao 30 vale.
UPDATE precos SET valor = '549,90' WHERE plano = 'gestao' AND forma = 'parcelado';
SELECT pg_temp.ok((rx_conta_pagar(repeat('a1', 32), pg_temp.dados('11.222.333/0001-81') || '{"valor": "1"}')->>'ok')::boolean, 'a conta nova escolhe o plano');
SELECT pg_temp.ok((SELECT plano = 'Gestao' AND valor_mensal = '549,90' AND valor_setup = '0' AND implantacao_completa = '' AND _ciclo = 'anual'
  AND _forma_pagamento = 'parcelado' AND cnpj = '11222333000181' AND _cep = '80000000' AND _uf = 'PR' AND status = 'Ativo' AND modalidade = 'teste'
  FROM cadastro WHERE cliente_id = 'CLI-T138-N'), 'grava o plano, o valor da tabela precos, o ciclo, o CNPJ e o CEP só com dígitos; o status e a modalidade ficam');
SELECT pg_temp.ok(rx_cobrar_agora_pode('CLI-T138-N'), 'o /cobrar-agora do 30 passa a valer (como no "pagar o teste")');

-- 7) O segundo toque não grava de novo: o pedido de há pouco ainda vale, e a conta já tem plano.
SELECT pg_temp.ok(NOT (rx_conta_pagar(repeat('a1', 32), pg_temp.dados('11222333000181'))->>'ok')::boolean, 'o segundo pedido recebe a recusa');

-- 8) A ação nova é só do dono no painel.
SELECT pg_temp.ok(rx_painel_acao_nivel('assinatura_escolher_plano') = 'dono', 'assinatura_escolher_plano é do dono');
ROLLBACK;
