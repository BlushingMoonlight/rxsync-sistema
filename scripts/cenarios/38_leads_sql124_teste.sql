-- Teste do sql/124 (DEC-264 e DEC-267): os leads da Central e o teto de e-mails de lead ao Jean. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita
-- no fim; as pessoas, as clínicas, os telefones e os e-mails são inventados.
-- Confere: a mesma pessoa (o telefone) junta o pedido e o teste ao vivo num lead só; o mesmo e-mail com outro telefone
-- também; o cadastro parado entra e o interno não; "Já respondi" passa a Em conversa e o Desfazer volta; algo novo da
-- pessoa depois da marca volta a Sem resposta; "pediu para parar" não volta; o cadastro que aceitou os Termos encerra
-- como cliente; o e-mail do Jean leva à fonte (p-, t-, c-); o Hoje conta os sem resposta e os de 24 horas; o Crescimento
-- não traz mais as listas; a origem sai sem o gclid; o teto de e-mails; a limpeza das marcas.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/38_leads_sql124_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
\i scripts/cenarios/04_central_dados.sql
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_leads(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari')->'resposta' $$;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM config_segredos WHERE nome IN ('maria_url', 'maria_eventos_chave');
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas;
UPDATE cadastro SET status = 'Teste antigo' WHERE btrim(COALESCE(status, '')) = 'Lead sem aceite';

-- A pessoa A pede a demonstração e faz o teste ao vivo com o mesmo telefone (com e sem o 55).
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, origem, criado_em)
  VALUES ('Pessoa A', 'Clínica A', 'a@exemplo.com.br', '(48) 90000-0101', 'https://rxsync.com.br/?utm_campaign=verao&gclid=XYZ', now() - interval '30 hours');
INSERT INTO mini_teste (telefone, clinica, especialidade, criado_em) VALUES ('5548900000101', 'Clínica A', 'pediatria', now() - interval '29 hours');
-- A pessoa B: o pedido e um cadastro parado com outro telefone e o mesmo e-mail.
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa B', 'Clínica B', 'b@exemplo.com.br', '48900000201', now() - interval '2 hours');
INSERT INTO cadastro (cliente_id, status, email, telefone, representante_nome, atualizado_em)
  VALUES ('CLI-LD1', 'Lead sem aceite', 'B@exemplo.com.br', '48900000202', 'Pessoa B', to_char(now() AT TIME ZONE 'America/Sao_Paulo' - interval '1 hour', 'YYYY-MM-DD HH24:MI:SS'));
-- O cadastro interno não entra.
INSERT INTO cadastro (cliente_id, status, email, telefone, interna) VALUES ('CLI-LD2', 'Lead sem aceite', 'i@exemplo.com.br', '48900000301', 'SIM');

SELECT pg_temp.ok((SELECT count(*) FROM rx_leads()) = 2, 'dois leads: a pessoa A (pedido e teste) e a pessoa B (pedido e cadastro, pelo e-mail); o interno fica de fora');
SELECT pg_temp.ok((SELECT fontes @> ARRAY['pedido', 'teste'] FROM rx_leads() WHERE nome = 'Pessoa A'), 'a pessoa A junta o pedido e o teste ao vivo');
SELECT pg_temp.ok((SELECT fontes @> ARRAY['pedido', 'cadastro'] FROM rx_leads() WHERE nome = 'Pessoa B'), 'a pessoa B junta o pedido e o cadastro parado pelo e-mail');
SELECT pg_temp.ok((SELECT origem = 'Google, anúncio, campanha verao (página inicial)' FROM rx_leads() WHERE nome = 'Pessoa A'), 'a origem sai com a campanha e sem o gclid ("página inicial" no lugar de "/", sql/171; o gclid vira "Google, anúncio" desde o sql/229)');
SELECT pg_temp.ok(rx_lead_origem('https://rxsync.com.br/') = 'direto (página inicial)', 'sql/171: a página inicial sem campanha aparece como "página inicial", não "/"');
SELECT pg_temp.ok(rx_lead_origem('https://rxsync.com.br/precos.html?gclid=x') = 'Google, anúncio (/precos.html)', 'sql/171: as outras páginas seguem com o caminho, sem o gclid');
SELECT pg_temp.ok(rx_lead_origem('?x=1&utm_campaign=verao') = 'campanha verao', 'sql/171: sem página (o cadastro parado), só a campanha, como antes');
SELECT pg_temp.ok(rx_lead_origem('https://rxsync.com.br/?utm_campaign=verao&ref=google.com') = 'Google, campanha verao (página inicial)', 'sql/172: o domínio de onde a pessoa veio aparece no fim');
SELECT pg_temp.ok(rx_lead_origem('/precos.html?ref=google.com/busca?q=x') = 'direto (/precos.html)', 'sql/172: endereço completo no lugar do domínio não aparece');
SELECT pg_temp.ok(rx_lead_dominio('WWW.Instagram.com') = 'instagram.com' AND rx_lead_dominio('https://google.com/') IS NULL AND rx_lead_dominio('') IS NULL, 'sql/172: só o domínio limpo');
SELECT pg_temp.ok(rx_lead_origem(NULL) IS NULL AND rx_lead_origem('') IS NULL, 'sql/171: sem origem continua vazio');

-- A lista e as contagens.
SELECT pg_temp.ok((pg_temp.c('leads', '{}')->'dados'->'contagem'->>'sem_resposta')::int = 2, 'dois sem resposta');
SELECT pg_temp.ok((pg_temp.c('leads', '{}')->'dados'->'contagem'->>'sem_resposta_24h')::int = 1, 'um com mais de 24 horas');
SELECT pg_temp.ok(pg_temp.c('leads', '{}')->'dados'->'leads'->0->>'nome' = 'Pessoa A', 'em Sem resposta, o mais antigo primeiro');
SELECT pg_temp.ok((rx_central_tela_inicio()->'pendencias'->>'leads_sem_resposta')::int = 2 AND (rx_central_tela_inicio()->'pendencias'->>'leads_24h')::int = 1, 'o Hoje conta os leads sem resposta e os de 24 horas');
SELECT pg_temp.ok(NOT (rx_central_tela_funil() ? 'pedidos') AND NOT (rx_central_tela_funil() ? 'mini_testes') AND rx_central_tela_funil() ? 'totais', 'o Crescimento fica só com os números');

SELECT pg_temp.ok((rx_central_tela_funil()->'leads'->>'total')::int = 2 AND (rx_central_tela_funil()->'leads'->>'respondidos_24h')::int = 0, 'a medição dos leads em Crescimento');
-- O e-mail do Jean leva à fonte.
SELECT pg_temp.ok(pg_temp.c('lead', jsonb_build_object('id', 'c-CLI-LD1'))->'dados'->>'nome' = 'Pessoa B', 'c-<código> abre o lead do cadastro');
SELECT pg_temp.ok(pg_temp.c('lead', jsonb_build_object('id', 'p-' || (SELECT id FROM pedidos_demonstracao WHERE nome = 'Pessoa A')))->'dados'->>'nome' = 'Pessoa A', 'p-<pedido> abre o lead do pedido');
SELECT pg_temp.ok(pg_temp.c('lead', '{"id": "w-48900000101"}')->'dados'->>'nome' = 'Pessoa A', 'w-<WhatsApp> abre o lead do pedido e do teste ao vivo');
SELECT pg_temp.ok(jsonb_array_length(pg_temp.c('lead', jsonb_build_object('id', 'c-CLI-LD1'))->'dados'->'linha') = 2, 'a linha do tempo traz o pedido e o cadastro');
SELECT pg_temp.ok((pg_temp.c('lead', '{"id": "c-CLI-NAO"}')->>'ok')::boolean IS FALSE, 'lead que não existe: a mensagem, sem erro');

-- "Já respondi" e o Desfazer.
CREATE TEMP TABLE r AS SELECT pg_temp.c('lead_marcar', jsonb_build_object('id', 'c-CLI-LD1')) AS x;
SELECT pg_temp.ok((SELECT (x->>'ok')::boolean AND (x->>'pode_desfazer')::boolean FROM r), '"Já respondi" grava e pode desfazer');
SELECT pg_temp.ok((SELECT estado = 'conversa' FROM rx_leads() WHERE nome = 'Pessoa B'), 'a pessoa B fica Em conversa');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM leads_marcas WHERE fontes @> ARRAY['c-CLI-LD1'] AND array_length(fontes, 1) = 2), 'a marca guarda as fontes do lead (o pedido e o cadastro), sem o telefone nem o e-mail');
SELECT pg_temp.ok((rx_central_leads('desfazer', repeat('1', 64), jsonb_build_object('registro_id', (SELECT x->>'registro_id' FROM r)), '', '')->'resposta'->>'ok')::boolean, 'o Desfazer volta');
SELECT pg_temp.ok((SELECT estado = 'sem_resposta' FROM rx_leads() WHERE nome = 'Pessoa B'), 'depois do Desfazer, Sem resposta de novo');
SELECT pg_temp.ok((rx_central_leads('desfazer', repeat('1', 64), jsonb_build_object('registro_id', (SELECT x->>'registro_id' FROM r)), '', '')->'resposta'->>'ok')::boolean IS FALSE, 'desfazer duas vezes, não');

-- Algo novo da pessoa depois da marca volta a Sem resposta; "pediu para parar" não volta.
SELECT pg_temp.c('lead_marcar', jsonb_build_object('id', 'c-CLI-LD1'));
UPDATE leads_marcas SET criado_em = now() - interval '3 hours';
SELECT pg_temp.ok((SELECT estado = 'sem_resposta' FROM rx_leads() WHERE nome = 'Pessoa B'), 'um pedido depois da marca volta a Sem resposta');
SELECT pg_temp.ok((pg_temp.c('lead_encerrar', jsonb_build_object('id', 'c-CLI-LD1', 'motivo', 'xis'))->>'ok')::boolean IS FALSE, 'encerrar sem um motivo válido, não');
SELECT pg_temp.c('lead_encerrar', jsonb_build_object('id', 'c-CLI-LD1', 'motivo', 'parou'));
UPDATE leads_marcas SET criado_em = now() - interval '3 hours';
SELECT pg_temp.ok((SELECT estado = 'encerrado' AND motivo = 'parou' FROM rx_leads() WHERE nome = 'Pessoa B'), '"pediu para parar" fica encerrado mesmo com algo novo');
SELECT pg_temp.ok((pg_temp.c('leads', '{"visao": "encerrados"}')->'dados'->'contagem'->>'encerrados')::int = 1, 'a visão Encerrados conta');
-- A pessoa B volta com um cadastro novo, só com o e-mail: o código do lead pode mudar, mas a marca continua (pelas fontes).
INSERT INTO cadastro (cliente_id, status, email, representante_nome, atualizado_em) VALUES ('CLI-LD3', 'Lead sem aceite', 'b@exemplo.com.br', 'Pessoa B', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'));
SELECT pg_temp.ok((SELECT estado = 'encerrado' AND motivo = 'parou' AND refs @> ARRAY['c-CLI-LD3'] FROM rx_leads() WHERE nome = 'Pessoa B'), 'uma fonte nova da mesma pessoa não apaga o "pediu para parar"');
SELECT pg_temp.ok(rx_leads_marcas_limpar() = 0, 'e a limpeza não apaga a marca do lead que mudou de código');
DELETE FROM cadastro WHERE cliente_id = 'CLI-LD3';
-- Telefone inválido não casa com cliente de telefone vazio.
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, criado_em) VALUES ('Pessoa C', 'Clínica C', 'c@exemplo.com.br', '123', now());
INSERT INTO cadastro (cliente_id, status, email, telefone, data_aceite) VALUES ('CLI-LD4', 'Em teste', 'outro@exemplo.com.br', '', '2026-12-01 10:00:00');
SELECT pg_temp.ok((SELECT estado = 'sem_resposta' FROM rx_leads() WHERE nome = 'Pessoa C'), 'um telefone inválido não vira cliente por engano');
DELETE FROM pedidos_demonstracao WHERE nome = 'Pessoa C'; DELETE FROM cadastro WHERE cliente_id = 'CLI-LD4';

-- O cadastro que aceitou os Termos encerra como cliente.
UPDATE cadastro SET status = 'Em teste', data_aceite = '2026-12-05 10:00:00', telefone = '48900000101' WHERE cliente_id = 'CLI-LD1';
SELECT pg_temp.ok((SELECT estado = 'encerrado' AND motivo = 'cliente' AND cliente_id = 'CLI-LD1' FROM rx_leads() WHERE nome = 'Pessoa A'), 'o mesmo telefone com o aceite: a pessoa A virou cliente');
SELECT pg_temp.ok((pg_temp.c('lead_marcar', jsonb_build_object('id', 'p-' || (SELECT id FROM pedidos_demonstracao WHERE nome = 'Pessoa A')))->>'ok')::boolean IS FALSE, 'lead que virou cliente não recebe marca');

-- A tela desligada.
UPDATE central_config SET valor = 'NAO' WHERE chave = 'tela_leads';
SELECT pg_temp.ok((pg_temp.c('leads', '{}')->>'desligada')::boolean, 'com a tela_leads desligada, nada');
SELECT pg_temp.ok(rx_central_tela_inicio()->'pendencias'->>'leads_sem_resposta' = '0', 'e o Hoje não conta');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_leads';

-- O teto de e-mails (3 para o teste).
DELETE FROM estado_workflows WHERE workflow = 'leads';
UPDATE central_config SET valor = '3' WHERE chave = 'leads_email_teto';
SELECT pg_temp.ok((rx_lead_email_cota('pedido')->>'mandar')::boolean AND (rx_lead_email_cota('teste')->>'mandar')::boolean AND (rx_lead_email_cota('cadastro')->>'mandar')::boolean, 'até o teto, manda');
SELECT pg_temp.ok((rx_lead_email_cota('aceite')->>'mandar')::boolean, 'o aceite não conta');
SELECT pg_temp.ok((SELECT NOT (x->>'mandar')::boolean AND (x->>'resumo')::boolean FROM (SELECT rx_lead_email_cota('pedido') x) t), 'o primeiro depois do teto vira o resumo');
SELECT pg_temp.ok((SELECT NOT (x->>'mandar')::boolean AND NOT (x->>'resumo')::boolean FROM (SELECT rx_lead_email_cota('pedido') x) t), 'o resto do dia, nada');
UPDATE estado_workflows SET valor = jsonb_build_object('dia', '2026-01-01', 'n', 99) WHERE workflow = 'leads';
SELECT pg_temp.ok((rx_lead_email_cota('pedido')->>'n')::int = 1, 'no dia seguinte, conta do zero');

-- A limpeza: a marca sem lead e a de 12 meses saem.
INSERT INTO leads_marcas (lead, estado, criado_em, fontes) VALUES (md5('tsem-lead'), 'conversa', now(), ARRAY['p-0']);
DELETE FROM pedidos_demonstracao WHERE nome = 'Pessoa B';
SELECT pg_temp.ok(rx_leads_marcas_limpar() >= 1, 'a limpeza apaga marcas');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM leads_marcas WHERE lead = md5('tsem-lead')), 'a marca sem nenhuma fonte é apagada');
SELECT pg_temp.ok((rx_limpeza_prazos() ? 'leads_marcas'), 'a limpeza diária conta as marcas');

ROLLBACK;
