-- Teste do sql/121 (DEC-259): a caixa do WhatsApp no mini teste e no pedido de demonstração e o cadastro parado que
-- sai em 12 meses. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve).
-- Tudo roda numa transação desfeita no fim; as clínicas, os telefones e os e-mails são inventados.
-- Confere: o mini teste com e sem a caixa (e a chamada antiga, de 8 parâmetros); o pedido com a caixa e a origem; o
-- "Lead sem aceite" parado há 13 meses fica sem os dados pessoais e "Dados apagados"; o de 11 meses, o interno e o
-- cliente que aceitou não mudam.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/35_aceite_whatsapp_sql121_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao;
DELETE FROM cadastro WHERE cliente_id IN ('CLI-P01', 'CLI-P02', 'CLI-P03', 'CLI-P04');

-- O mini teste.
SELECT pg_temp.ok((SELECT id FROM rx_mini_teste_criar('5548900000001', 'Clínica Teste', 'pediatria', '["Dra. Ana"]', '{}', '{}', 'https://rxsync.com.br/?utm_source=teste', '', '{"aceite": "SIM", "texto": "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela."}')) IS NOT NULL, 'mini teste criado com a caixa');
SELECT pg_temp.ok((SELECT aceite_whatsapp AND aceite_whatsapp_em IS NOT NULL AND aceite_whatsapp_texto LIKE 'Aceito que a RXSync%' FROM mini_teste WHERE telefone = '5548900000001'), 'o mini teste guarda a caixa, a hora e o texto');
SELECT pg_temp.ok((SELECT id FROM rx_mini_teste_criar('5548900000002', 'Clínica Teste', 'pediatria', '["Dra. Ana"]', '{}', '{}', '', '')) IS NOT NULL, 'a chamada antiga, de 8 parâmetros, continua valendo');
SELECT pg_temp.ok((SELECT NOT aceite_whatsapp AND aceite_whatsapp_em IS NULL AND aceite_whatsapp_texto = '' FROM mini_teste WHERE telefone = '5548900000002'), 'sem a caixa, nada de aceite');

-- O pedido de demonstração.
SELECT pg_temp.ok(rx_central_pedido_gravar('{"nome": "Pessoa Inventada", "clinica": "Clínica Teste", "email": "pessoa@exemplo.com.br", "telefone": "48900000003", "aceite_whatsapp": "SIM", "aceite_whatsapp_texto": "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela.", "origem": "https://rxsync.com.br/?utm_campaign=x"}'), 'pedido gravado');
SELECT pg_temp.ok((SELECT aceite_whatsapp AND origem LIKE '%utm_campaign=x' FROM pedidos_demonstracao WHERE email = 'pessoa@exemplo.com.br'), 'o pedido guarda a caixa e a origem');
SELECT pg_temp.ok(rx_central_pedido_gravar('{"nome": "Outra", "clinica": "C", "email": "outra@exemplo.com.br", "telefone": "48900000004"}'), 'pedido sem a caixa');
SELECT pg_temp.ok((SELECT NOT aceite_whatsapp AND aceite_whatsapp_texto = '' AND origem = '' FROM pedidos_demonstracao WHERE email = 'outra@exemplo.com.br'), 'sem a caixa, nada de aceite');

-- O cadastro parado.
INSERT INTO cadastro (cliente_id, status, email, telefone, representante_nome, atualizado_em, interna, aceite_whatsapp, aceite_whatsapp_texto, utm_campaign)
VALUES ('CLI-P01', 'Lead sem aceite', 'p01@exemplo.com.br', '5548900000011', 'Pessoa Um', to_char((now() AT TIME ZONE 'America/Sao_Paulo') - interval '13 months', 'YYYY-MM-DD HH24:MI:SS'), '', 'SIM', 'texto', 'frente-x'),
       ('CLI-P02', 'Lead sem aceite', 'p02@exemplo.com.br', '5548900000012', 'Pessoa Dois', to_char((now() AT TIME ZONE 'America/Sao_Paulo') - interval '11 months', 'YYYY-MM-DD HH24:MI:SS'), '', '', '', ''),
       ('CLI-P03', 'Lead sem aceite', 'p03@exemplo.com.br', '5548900000013', 'Pessoa Três', to_char((now() AT TIME ZONE 'America/Sao_Paulo') - interval '13 months', 'YYYY-MM-DD HH24:MI:SS'), 'SIM', '', '', ''),
       ('CLI-P04', 'Ativo', 'p04@exemplo.com.br', '5548900000014', 'Pessoa Quatro', to_char((now() AT TIME ZONE 'America/Sao_Paulo') - interval '13 months', 'YYYY-MM-DD HH24:MI:SS'), '', '', '', '');
INSERT INTO cadastro (cliente_id, status, email, atualizado_em, interna, data_aceite)
VALUES ('CLI-P05', 'Lead sem aceite', 'p05@exemplo.com.br', to_char((now() AT TIME ZONE 'America/Sao_Paulo') - interval '13 months', 'YYYY-MM-DD HH24:MI:SS'), 'sim', ''),
       ('CLI-P06', 'Lead sem aceite', 'p06@exemplo.com.br', to_char((now() AT TIME ZONE 'America/Sao_Paulo') - interval '13 months', 'YYYY-MM-DD HH24:MI:SS'), '', '2025-10-01 10:00:00'),
       ('CLI-P07', 'Lead sem aceite', 'p07@exemplo.com.br', '05/10/2025', '', ''),
       ('CLI-P08', 'Lead sem aceite', 'p08@exemplo.com.br', '', '', '');
SELECT pg_temp.ok(((rx_limpeza_prazos())->>'cadastro_parado_12_meses')::int >= 1, 'a limpeza do 03 conta o cadastro parado');
SELECT pg_temp.ok((SELECT status = 'Dados apagados' AND email = '' AND telefone = '' AND representante_nome = '' AND aceite_whatsapp = '' AND expurgo_em <> '' FROM cadastro WHERE cliente_id = 'CLI-P01'), 'o parado há 13 meses fica sem os dados pessoais');
SELECT pg_temp.ok((SELECT utm_campaign = 'frente-x' FROM cadastro WHERE cliente_id = 'CLI-P01'), 'a campanha (sem dado pessoal) fica, para a conta das frentes');
SELECT pg_temp.ok((SELECT status = 'Lead sem aceite' AND email <> '' FROM cadastro WHERE cliente_id = 'CLI-P02'), 'o de 11 meses não muda');
SELECT pg_temp.ok((SELECT status = 'Lead sem aceite' AND email <> '' FROM cadastro WHERE cliente_id = 'CLI-P03'), 'o interno não muda');
SELECT pg_temp.ok((SELECT status = 'Ativo' AND email <> '' FROM cadastro WHERE cliente_id = 'CLI-P04'), 'o cliente não muda');
SELECT pg_temp.ok((SELECT email <> '' FROM cadastro WHERE cliente_id = 'CLI-P05'), 'o interno em minúsculas também não muda');
SELECT pg_temp.ok((SELECT email <> '' FROM cadastro WHERE cliente_id = 'CLI-P06'), 'o lead com data de aceite não muda (defesa)');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM cadastro WHERE cliente_id IN ('CLI-P07', 'CLI-P08') AND email <> ''), 'sem data de mudança (vazia ou dd/mm/aaaa) não muda');
ROLLBACK;
