-- Teste do sql/229 (DEC-417): a origem do lead em palavras, de onde a pessoa veio (ChatGPT, Google, outro site...).
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as pessoas, as clínicas, os telefones, os e-mails e os sites são inventados.
-- Confere: a lista fixa das fontes (IAs, buscadores, redes) pelo domínio e pelo utm_source; o resto pelo domínio; o
-- utm_source antes do ?ref=; o gclid é "Google, anúncio"; o meio, a campanha e a página; sem nada, "direto"; os quatro
-- tipos de lead (teste ao vivo, pedido de demonstração, chat e cadastro) e a clínica sem lead do funil; o "Leads por
-- fonte" do Crescimento junta pela fonte.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/74_lead_origem_sql229_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
\i scripts/cenarios/04_central_dados.sql
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM leads_marcas; DELETE FROM chat_pedidos;
DELETE FROM uso_mensagens; DELETE FROM cadastro;
CREATE FUNCTION pg_temp.ac(p interval) RETURNS text LANGUAGE sql AS $$ SELECT to_char(now() AT TIME ZONE 'America/Sao_Paulo' - p, 'YYYY-MM-DD HH24:MI:SS') $$;

-- 1) A origem em palavras.
SELECT pg_temp.ok(rx_lead_origem('https://rxsync.com.br/?utm_source=chatgpt.com') = 'ChatGPT (página inicial)', 'o caso de 16/12: utm_source=chatgpt.com é "ChatGPT (página inicial)"');
SELECT pg_temp.ok(rx_lead_origem('/?ref=perplexity.ai') = 'Perplexity (página inicial)'
              AND rx_lead_origem('/?ref=gemini.google.com') = 'Gemini (página inicial)'
              AND rx_lead_origem('/precos.html?ref=www.google.com.br') = 'Google (/precos.html)'
              AND rx_lead_origem('/?ref=l.instagram.com') = 'Instagram (página inicial)'
              AND rx_lead_origem('/?ref=claude.ai') = 'Claude (página inicial)'
              AND rx_lead_origem('/?ref=bing.com') = 'Bing (página inicial)', 'as IAs, os buscadores e as redes da lista, pelo domínio de onde a pessoa veio (o Gemini antes do Google)');
SELECT pg_temp.ok(rx_lead_origem('/?ref=exemplo.com.br') = 'outro site: exemplo.com.br (página inicial)', 'fora da lista: "outro site" com o domínio');
SELECT pg_temp.ok(rx_lead_origem('/?ref=exemplo.com.br&utm_source=instagram') = 'Instagram (página inicial)', 'o utm_source (a fonte dita pelo link) vem antes do ?ref=');
SELECT pg_temp.ok(rx_lead_origem('/?utm_source=google&utm_medium=cpc&utm_campaign=Frente+A') = 'Google, anúncio, campanha Frente A (página inicial)', 'o meio pago é "anúncio" e a campanha vem legível');
SELECT pg_temp.ok(rx_lead_origem('/?gclid=ABC') = 'Google, anúncio (página inicial)' AND rx_lead_origem('/?gclid=ABC') NOT LIKE '%ABC%', 'o gclid sozinho é "Google, anúncio" e nunca aparece');
SELECT pg_temp.ok(rx_lead_origem('/?utm_source=boletim_x&utm_medium=email') = 'boletim_x, e-mail (página inicial)', 'utm_source fora da lista e sem domínio: o próprio valor, limpo; o e-mail como meio');
SELECT pg_temp.ok(rx_lead_origem('https://rxsync.com.br/') = 'direto (página inicial)' AND rx_lead_origem('/?ref=rxsync.com.br') = 'direto (página inicial)', 'sem nada (ou o próprio site): "direto"');
SELECT pg_temp.ok(rx_lead_origem('/?ref=<script>') = 'direto (página inicial)' AND rx_lead_origem('/?utm_source=<b>x</b>') = 'bxb (página inicial)', 'nada fora das letras, números, ponto e hífen passa');
SELECT pg_temp.ok(rx_lead_origem(NULL) IS NULL AND rx_lead_origem_utm(NULL, '', '', '') IS NULL, 'sem nada gravado, vazio (a Central mostra "direto")');

-- 2) Os quatro tipos de lead e a clínica sem lead.
INSERT INTO mini_teste (telefone, clinica, especialidade, origem, criado_em) VALUES ('5548900002290', 'Clínica T', 'pediatria', 'https://rxsync.com.br/?utm_source=chatgpt.com', now() - interval '3 hours');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, origem, criado_em) VALUES ('Pessoa P', 'Clínica P', 'p@exemplo.com.br', '48900002291', '/precos.html?ref=exemplo.com.br', now() - interval '2 hours');
INSERT INTO chat_pedidos (codigo, nome, telefone, duvida, pagina, utm_source, utm_medium, utm_campaign, aceite_whatsapp, base_legal, base_legal_texto, rota, criado_em)
  VALUES ('CHAT-T229', 'Pessoa H', '48900002292', 'Uma dúvida inventada', '/?ref=perplexity.ai', NULL, NULL, NULL, false, 'pedido_do_titular', 'x', 'equipe', now() - interval '1 hour');
INSERT INTO cadastro (cliente_id, status, email, telefone, representante_nome, utm_source, utm_medium, utm_campaign, atualizado_em)
  VALUES ('CLI-L229', 'Lead sem aceite', 'l@exemplo.com.br', '48900002293', 'Pessoa L', 'instagram', 'paid_social', 'verao', pg_temp.ac('30 minutes'));
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, telefone, status, modalidade, ativo, interna, data_aceite, trial_fim, utm_source)
  VALUES ('CLI-D229', 'Clínica D', 'Pessoa D', 'd@exemplo.com.br', '48900002294', 'Em teste', 'teste', 'NAO', '', pg_temp.ac('1 day'), '', 'google');

CREATE TEMP TABLE l AS SELECT * FROM rx_leads();
SELECT pg_temp.ok((SELECT origem = 'ChatGPT (página inicial)' FROM l WHERE 'teste' = ANY (fontes)), 'o teste ao vivo: "ChatGPT (página inicial)"');
SELECT pg_temp.ok((SELECT origem = 'outro site: exemplo.com.br (/precos.html)' FROM l WHERE nome = 'Pessoa P'), 'o pedido de demonstração: "outro site" com a página');
SELECT pg_temp.ok((SELECT origem = 'Perplexity (página inicial)' FROM l WHERE nome = 'Pessoa H'), 'o chat: a fonte pelo ?ref= da página');
SELECT pg_temp.ok((SELECT origem = 'Instagram, anúncio, campanha verao' FROM l WHERE nome = 'Pessoa L'), 'o cadastro: a fonte, o meio e a campanha das colunas (antes, só a campanha)');
SELECT pg_temp.ok((SELECT origem = 'Google' FROM rx_leads_funil() WHERE cliente_id = 'CLI-D229'), 'a clínica sem lead do funil: a fonte do cadastro');
UPDATE chat_pedidos SET utm_source = 'chatgpt.com', utm_campaign = 'teste x' WHERE codigo = 'CHAT-T229';
SELECT pg_temp.ok((SELECT origem = 'ChatGPT, campanha teste x (página inicial)' FROM rx_leads() WHERE nome = 'Pessoa H'), 'o chat com os utm_* junta a fonte e a campanha à página com o ?ref=');

-- 3) O Crescimento junta pela fonte.
INSERT INTO mini_teste (telefone, clinica, especialidade, origem, criado_em) VALUES ('5548900002295', 'Clínica U', 'pediatria', '/precos.html?utm_source=chatgpt.com&utm_campaign=y', now() - interval '4 hours');
SELECT pg_temp.ok((SELECT (x->>'leads')::int = 3 FROM jsonb_array_elements(rx_central_tela_funil()->'leads'->'por_origem') x WHERE x->>'origem' = 'ChatGPT'),
                  'o "Leads por fonte" do Crescimento junta pela fonte: três leads do ChatGPT (dois testes e o chat), de páginas e campanhas diferentes');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(rx_central_tela_funil()->'leads'->'por_origem') x WHERE x->>'origem' LIKE '%(%'), 'sem a página no total por fonte');
ROLLBACK;
