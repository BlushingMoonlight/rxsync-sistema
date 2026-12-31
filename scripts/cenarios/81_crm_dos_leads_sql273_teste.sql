-- Teste do sql/273 ao sql/275 (DEC-485 e DEC-486): o CRM dos leads, a API com a Maria e a Central. Num banco LOCAL com tudo
-- aplicado (o banco-modelo dos cenários). Tudo numa transação desfeita no fim. Só dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/81_crm_dos_leads_sql273_teste.sql
BEGIN;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE TEMP TABLE t_v (k text PRIMARY KEY, v text);
CREATE FUNCTION pg_temp.v(p text) RETURNS text LANGUAGE sql AS $$ SELECT v FROM t_v WHERE k = p $$;
CREATE FUNCTION pg_temp.guarda(p text, q text) RETURNS void LANGUAGE sql AS $$ INSERT INTO t_v VALUES (p, q) ON CONFLICT (k) DO UPDATE SET v = q $$;
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_central_crm(p_acao, pg_temp.v('sessao'), p_dados, '10.0.0.1', 'iPad')->'resposta' $$;
CREATE FUNCTION pg_temp.m(p_tipo text, p_lead text, p_dados jsonb, p_em timestamptz DEFAULT now(), p_pessoa jsonb DEFAULT NULL, p_ev uuid DEFAULT gen_random_uuid()) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_crm_receber(repeat('e', 40), jsonb_strip_nulls(jsonb_build_object('versao', 1, 'tipo', p_tipo, 'evento_id', p_ev, 'ocorrido_em', to_char(p_em AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), 'lead', p_lead, 'pessoa', p_pessoa)) || jsonb_build_object('dados', p_dados)) $$;
CREATE FUNCTION pg_temp.a(p jsonb) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_crm_agenda(repeat('l', 40), p) $$;
CREATE FUNCTION pg_temp.etapa(p_tel text) RETURNS text LANGUAGE sql AS $$ SELECT p.etapa_codigo FROM rx_crm_pessoas() p WHERE (p.l).chave = 't' || p_tel $$;
CREATE FUNCTION pg_temp.lead(p_tel text) RETURNS text LANGUAGE sql AS $$ SELECT codigo FROM crm_leads WHERE chave = 't' || p_tel $$;
CREATE FUNCTION pg_temp.ver(p_tel text) RETURNS int LANGUAGE sql AS $$ SELECT versao FROM crm_leads WHERE chave = 't' || p_tel $$;
DELETE FROM cadastro; DELETE FROM pedidos_demonstracao; DELETE FROM mini_teste; DELETE FROM chat_pedidos; DELETE FROM leads_marcas; DELETE FROM maria_lead_eventos; DELETE FROM maria_saida; DELETE FROM maria_bloqueados;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM config_segredos WHERE nome IN ('maria_saida_chave_sha256', 'maria_estado_chave_sha256', 'maria_url', 'maria_eventos_chave');
INSERT INTO config_segredos (nome, valor) VALUES ('maria_saida_chave_sha256', encode(sha256(convert_to(repeat('e', 40), 'UTF8')), 'hex')), ('maria_estado_chave_sha256', encode(sha256(convert_to(repeat('l', 40), 'UTF8')), 'hex'));
SELECT pg_temp.guarda('sessao', rx_central_abrir_sessao('email', '10.0.0.1', 'iPad')->>'sessao');

-- ---------- quem já existe
INSERT INTO pedidos_demonstracao (id, criado_em, nome, clinica, email, telefone, plano_interesse) VALUES
 (901, now() - interval '3 days', 'Otto', 'Clínica Boa Vereda', 'otto@exemplo.com.br', '00900000101', 'Gestão'), (902, now() - interval '2 days', 'Nina', 'Dermato Pedra Clara', 'nina@exemplo.com.br', '00900000102', '');
INSERT INTO chat_pedidos (codigo, criado_em, nome, telefone, duvida, aceite_whatsapp, base_legal) VALUES ('CHAT-901', now() - interval '1 day', 'Caio', '5500900000103', 'Quanto custa?', false, 'pedido_do_titular');
INSERT INTO mini_teste (criado_em, atualizado_em, telefone, clinica, especialidade, n_msgs) VALUES (now() - interval '5 days', now() - interval '5 days', '00900000101', '', 'odontologia', 3);
INSERT INTO maria_saida (tipo, ref_externa, estado, corpo) VALUES ('formulario.enviado', '901', 'entregue', NULL), ('chat.iniciado', 'CHAT-901', 'entregue', NULL);
INSERT INTO maria_lead_eventos (evento_id, conteudo, ref_externa, situacao, ocorrido_em) VALUES (gen_random_uuid(), 'x', 'CHAT-901', 'conversa_abriu', now() - interval '20 hours'), (gen_random_uuid(), 'y', 'CHAT-901', 'respondeu', now() - interval '19 hours');
INSERT INTO leads_marcas (lead, estado, motivo, por, fontes) VALUES ('x', 'encerrado', 'sem_retorno', 'jean', ARRAY['p-902']);
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, valor_mensal, data_aceite, data_golive, trial_fim, asaas_ultimo_pagamento, telefone, email, _nome_fantasia, representante_nome, interna) VALUES
 ('CLI-A', 'Ativo', 'SIM', 'contratado', 'Essencial', '299', '2026-11-01', '2026-11-02', '', '2026-12-01', '00900000110', 'a@exemplo.com.br', 'Monte Claro', 'Ana', ''),
 ('CLI-B', 'Em implantação', 'NAO', 'teste', '', '', '2026-12-20', '', '', '', '00900000111', 'b@exemplo.com.br', 'Pé de Vento', 'Lúcia', ''),
 ('CLI-C', 'Aguardando dados', 'NAO', 'contratado', 'Gestao', '599', '2026-12-20', '', '', '', '00900000112', 'c@exemplo.com.br', 'Ipê Amarelo', 'Marta', ''),
 ('CLI-D', 'Cancelado', 'NAO', 'contratado', 'Gestao', '599', '2026-06-20', '2026-06-21', '', '', '00900000113', 'd@exemplo.com.br', 'Bom Retiro', 'Davi', ''),
 ('CLI-E', 'Dados apagados', 'NAO', 'teste', '', '', '2026-06-20', '', '', '', '', '', '', '', ''),
 ('CLI-F', 'Ativo', 'SIM', 'contratado', 'Gestao', '599', '2026-06-20', '2026-06-21', '', '2026-12-01', '00900000115', 'f@exemplo.com.br', 'Interna', 'X', 'SIM');

-- ---------- como as chaves ficam: as da Maria ligadas com a Política v43, a tela esperando o Jean
SELECT pg_temp.ok((SELECT string_agg(chave || ' ' || valor, ', ' ORDER BY chave) FROM central_config WHERE chave IN ('tela_leads_crm', 'crm_maria', 'crm_procurados')) = 'crm_maria SIM, crm_procurados SIM, tela_leads_crm NAO'
  AND rx_politica_vigente()->>'versao' >= '2026-12-v43', 'a crm_maria e a crm_procurados ligam junto com a Política v43 (sql/276); a tela nasce desligada');

-- ---------- desligado (o caso de antes do sql/276): nada acontece
UPDATE central_config SET valor = 'NAO' WHERE chave IN ('crm_maria', 'crm_procurados');
SELECT rx_crm_sincronizar(); SELECT rx_crm_rodada();
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads) = 0 AND NOT (pg_temp.c('crm_leads')->>'ok')::boolean AND pg_temp.c('receita')->>'chave' = 'tela_leads_crm', 'com as chaves desligadas, nada é guardado e a tela diz que está desligada');
SELECT pg_temp.ok((pg_temp.m('crm.preco', 'LEAD-000001', '{"valor": 1}')->>'codigo')::int = 503 AND (pg_temp.a('{"tipo": "conferir"}')->>'codigo')::int = 503, 'as duas portas respondem 503');
SELECT pg_temp.ok(NOT (rx_central_tela_inicio()->'pendencias') ? 'leads_esperam', 'o Hoje não muda');

SELECT rx_maria_pessoa_saiu(repeat('e', 40), jsonb_build_object('versao', 1, 'tipo', 'pessoa.saiu', 'evento_id', gen_random_uuid(), 'ocorrido_em', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'ref_externa', '902', 'pessoa', jsonb_build_object('telefone_hmac', repeat('0', 64)), 'dados', '{"motivo": "pare"}'::jsonb));
SELECT pg_temp.ok((SELECT nome FROM pedidos_demonstracao WHERE id = 902) = 'Nina' AND (SELECT count(*) FROM crm_leads) + (SELECT count(*) FROM crm_saidas) = 0, 'com as chaves desligadas, o "pare" faz só o de antes');
DELETE FROM maria_bloqueados;

-- ---------- a tela ligada: todos aparecem sozinhos, na etapa certa
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_leads_crm';
SELECT pg_temp.guarda('funil', pg_temp.c('crm_leads', '{"visao": "funil"}')->>'dados');
SELECT pg_temp.ok((SELECT string_agg(x->>'etapa_codigo' || ' ' || COALESCE(x->>'clinica', x->>'nome'), ', ' ORDER BY x->>'clinica', x->>'nome') FROM jsonb_array_elements(pg_temp.v('funil')::jsonb->'leads') x)
  = 'perdido Bom Retiro, chegou Clínica Boa Vereda, fechando Ipê Amarelo, teste Pé de Vento, conversa Caio', 'cada um na etapa certa');
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads) = 7 AND (SELECT count(*) FROM crm_leads WHERE relacao = 'cliente') = 1, 'o pedido e o teste ao vivo da mesma pessoa são um lead; o cliente fica fora do funil; a interna e a apagada, de tudo');
SELECT pg_temp.ok((SELECT origem || ' ' || veio_sozinha FROM crm_leads WHERE chave = 't5500900000101') = 'teste_ao_vivo true', 'a origem é a primeira porta');
SELECT pg_temp.ok((SELECT string_agg(x->>'motivo_codigo', ',' ORDER BY x->>'motivo_codigo') FROM jsonb_array_elements(pg_temp.c('crm_leads', '{"visao": "perdidos"}') #> '{dados,leads}') x) = 'sem_resposta', 'os perdidos, com o motivo; quem saiu do teste sem pagar segue aberto (sql/287)');
SELECT pg_temp.ok((pg_temp.c('crm_leads') #>> '{dados,contagem,fazer}')::int = 1 AND (rx_central_tela_inicio() #>> '{pendencias,leads_esperam}')::int = 1, 'só quem chegou e ninguém respondeu espera o Jean (sql/285), também no Hoje');
SELECT pg_temp.ok((SELECT string_agg(x->>'codigo' || ' ' || (x->>'clinicas') || ' ' || (x->>'valor'), ', ') FROM jsonb_array_elements(pg_temp.v('funil')::jsonb->'etapas') x)
  = 'procurado 0 0, chegou 1 599.00, conversa 1 299.00, teste 1 299.00, fechando 1 599.00', 'o valor de cada etapa: o plano pedido, o escolhido ou o Essencial');
SELECT pg_temp.guarda('receita', pg_temp.c('receita')->>'dados');
SELECT pg_temp.ok((pg_temp.v('receita')::jsonb #>> '{hoje,valor}')::numeric = 299 AND (pg_temp.v('receita')::jsonb #>> '{leads,valor}')::numeric = 1796 AND (pg_temp.v('receita')::jsonb #>> '{leads,provavel}')::numeric = round(599*.05 + 299*.1 + 299*.18 + 599*.6, 2), 'a previsão bate com as etapas');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE tipo LIKE 'crm.%') = 0, 'com a crm_maria desligada, nada vai à Maria');
SELECT pg_temp.ok(pg_temp.c('crm_lead', jsonb_build_object('lead', 'h-CHAT-901')) #>> '{dados,lead}' = pg_temp.lead('5500900000103') AND pg_temp.c('crm_lead', jsonb_build_object('lead', (SELECT f.lead FROM rx_leads_fontes() f WHERE f.ref = '901'))) #>> '{dados,lead}' = pg_temp.lead('5500900000101'), 'os endereços antigos abrem o lead de hoje');
SELECT pg_temp.ok((SELECT string_agg(x->>'quem' || ':' || (x->>'o_que'), ' ') FROM jsonb_array_elements(pg_temp.c('crm_lead', '{"lead": "h-CHAT-901"}') #> '{dados,atividades}') x) = 'pessoa:respondeu maria:escreveu pessoa:chat', 'o que aconteceu, do mais novo ao mais velho');
SELECT pg_temp.ok(pg_temp.c('crm_lead', '{"cliente_id": "CLI-A"}') #>> '{dados,relacao}' = 'cliente' AND (pg_temp.c('crm_lead', '{"cliente_id": "CLI-F"}')->>'ok')::boolean, 'a ficha do cliente e a da interna abrem');

-- ---------- o que o Jean muda
SELECT pg_temp.guarda('r', pg_temp.c('crm_acao', jsonb_build_object('lead', pg_temp.lead('5500900000101'), 'versao', pg_temp.ver('5500900000101'), 'acao', 'ligar', 'nota', 'pediu desconto', 'dono', 'jean', 'em', rx_central_hoje() + 2))::text);
SELECT pg_temp.ok((pg_temp.v('r')::jsonb->>'ok')::boolean AND (SELECT dono || ' ' || acao || ' ' || acao_nota FROM crm_leads WHERE chave = 't5500900000101') = 'jean ligar pediu desconto', 'a próxima ação');
SELECT pg_temp.ok((pg_temp.c('crm_dono', jsonb_build_object('lead', pg_temp.lead('5500900000101'), 'versao', 1, 'dono', 'maria'))->>'versao_velha')::boolean, 'versão velha é recusada');
SELECT pg_temp.ok((pg_temp.c('desfazer', jsonb_build_object('registro_id', pg_temp.v('r')::jsonb->'registro_id'))->>'ok')::boolean, 'o "Desfazer"');
SELECT pg_temp.ok((SELECT acao IS NULL AND dono = 'maria' FROM crm_leads WHERE chave = 't5500900000101'), 'volta como estava');
SELECT pg_temp.ok(NOT (pg_temp.c('desfazer', jsonb_build_object('registro_id', pg_temp.v('r')::jsonb->'registro_id'))->>'ok')::boolean, 'e só uma vez');
SELECT pg_temp.guarda('r', pg_temp.c('crm_mover', jsonb_build_object('lead', pg_temp.lead('5500900000101'), 'versao', pg_temp.ver('5500900000101'), 'etapa', 'fechando'))::text);
SELECT pg_temp.ok(pg_temp.etapa('5500900000101') = 'fechando', 'a proposta enviada leva a "Fechando"');
SELECT pg_temp.guarda('r', pg_temp.c('crm_mover', jsonb_build_object('lead', pg_temp.lead('5500900000111'), 'versao', pg_temp.ver('5500900000111'), 'etapa', 'conversa'))::text);
SELECT pg_temp.ok(pg_temp.etapa('5500900000111') = 'teste' AND pg_temp.v('r')::jsonb->>'mensagem' IS NOT NULL, 'com o teste valendo, ninguém volta para antes de "Em teste"');
SELECT pg_temp.guarda('r', pg_temp.c('crm_perdido', jsonb_build_object('lead', pg_temp.lead('5500900000103'), 'versao', pg_temp.ver('5500900000103'), 'motivo', 'preco'))::text);
SELECT pg_temp.ok(pg_temp.etapa('5500900000103') = 'perdido', 'perdido, com o motivo');
SELECT pg_temp.guarda('r', pg_temp.c('crm_reabrir', jsonb_build_object('lead', pg_temp.lead('5500900000103'), 'versao', pg_temp.ver('5500900000103')))::text);
SELECT pg_temp.ok(pg_temp.etapa('5500900000103') = 'conversa', 'reaberto volta à etapa que os fatos dizem');
SELECT pg_temp.guarda('r', pg_temp.c('crm_reabrir', jsonb_build_object('lead', pg_temp.lead('5500900000102'), 'versao', pg_temp.ver('5500900000102')))::text);
SELECT pg_temp.ok(pg_temp.etapa('5500900000102') = 'chegou', 'também o encerrado pela tela de antes');
SELECT pg_temp.guarda('r', pg_temp.c('crm_plano', jsonb_build_object('lead', pg_temp.lead('5500900000102'), 'versao', pg_temp.ver('5500900000102'), 'plano', 'enterprise', 'ciclo', 'mensal', 'preco_combinado', ''))::text);
SELECT pg_temp.ok((pg_temp.c('receita') #>> '{dados,leads,sem_preco}')::int = 1, 'o Enterprise sem preço fica fora da soma e é contado à parte');
SELECT pg_temp.ok(pg_temp.c('crm_plano', jsonb_build_object('lead', pg_temp.lead('5500900000102'), 'versao', pg_temp.ver('5500900000102'), 'plano', 'gestao', 'ciclo', 'mensal', 'preco_combinado', '450'))->>'mensagem' LIKE 'O preço combinado vem da Maria%', 'o preço combinado não tem segunda fonte');
SELECT pg_temp.ok((pg_temp.c('crm_nota', jsonb_build_object('lead', pg_temp.lead('5500900000102'), 'nota', 'Atende só à tarde.'))->>'ok')::boolean, 'a nota não precisa da versão');

-- ---------- a API com a Maria
UPDATE central_config SET valor = 'SIM' WHERE chave = 'crm_maria';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT string_agg(corpo #>> '{dados,refs}', ' ' ORDER BY corpo #>> '{dados,refs}') FROM maria_saida WHERE tipo = 'crm.mudou') = '["901"] ["CHAT-901"]', 'ao ligar, a Maria recebe o LEAD- só de quem ela conhece');
SELECT pg_temp.ok((SELECT bool_and(corpo::text !~ '0090000|exemplo|Otto|Caio|desconto') FROM maria_saida WHERE tipo = 'crm.mudou'), 'sem nome, contato nem nota');
SELECT pg_temp.ok((rx_crm_receber('errada', '{}')->>'codigo')::int = 401 AND (pg_temp.m('crm.outro', NULL, '{}')->>'codigo')::int = 403 AND pg_temp.m('crm.preco', pg_temp.lead('5500900000101'), '{"valor": 1, "x": 2}') #>> '{corpo,campo}' = 'dados.x' AND (pg_temp.m('crm.preco', 'LEAD-999999', '{"valor": 1}')->>'codigo')::int = 404, '401, 403, 400 e 404');
-- quem ela procurou: recusado com a chave própria desligada, e nada fica
SELECT pg_temp.guarda('p', '{"telefone": "5500900000201", "nome": "Irene", "clinica": "Rio Manso", "cidade": "Vila Exemplo", "especialidade": "psicologia"}');
SELECT pg_temp.ok(pg_temp.m('crm.contato', NULL, '{"origem": "procurada", "base_legal": "legitimo_interesse"}', now(), pg_temp.v('p')::jsonb) #>> '{corpo,erro}' = 'procurados_desligado' AND pg_temp.lead('5500900000201') IS NULL AND (SELECT count(*) FROM crm_recebidos) = 0, 'a prospecção fica fora com a crm_procurados desligada, e nada é guardado');
SELECT pg_temp.ok(pg_temp.m('crm.contato', NULL, '{"origem": "indicacao", "base_legal": "legitimo_interesse"}', now(), pg_temp.v('p')::jsonb) #>> '{corpo,erro}' = 'procurados_desligado', 'também a indicada que a Maria chamou primeiro');
-- quem escreveu primeiro entra
SELECT pg_temp.guarda('r', pg_temp.m('crm.contato', NULL, '{"origem": "escreveu_primeiro", "base_legal": "pedido_do_titular"}', now() - interval '1 hour', '{"telefone": "5500900000202", "nome": "Joana"}')::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb->>'codigo' = '202' AND pg_temp.v('r')::jsonb #>> '{corpo,retrato,etapa_codigo}' = 'chegou' AND (pg_temp.v('r')::jsonb #>> '{corpo,novo}')::boolean, 'quem escreveu primeiro entra em "Vieram até nós"');
SELECT pg_temp.ok(pg_temp.m('crm.contato', NULL, '{"origem": "chat", "base_legal": "pedido_do_titular", "ref_externa": "CHAT-901"}', now(), '{"telefone": "550090000103"}') #>> '{corpo,lead}' = pg_temp.lead('5500900000103'), 'quem já existe volta com o mesmo código, também sem o 9');
-- o repetido
SELECT pg_temp.guarda('e', gen_random_uuid()::text); SELECT pg_temp.guarda('t', now()::text);
SELECT pg_temp.guarda('d', '{"quem": "pessoa", "o_que": "respondeu", "assunto": "preco"}');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead('5500900000202'), pg_temp.v('d')::jsonb, pg_temp.v('t')::timestamptz, NULL, pg_temp.v('e')::uuid)::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #>> '{corpo,retrato,etapa_codigo}' = 'conversa', 'respondeu: "Em conversa"');
SELECT pg_temp.ok((pg_temp.m('crm.atividade', pg_temp.lead('5500900000202'), pg_temp.v('d')::jsonb, pg_temp.v('t')::timestamptz, NULL, pg_temp.v('e')::uuid)->>'codigo')::int = 200
  AND pg_temp.m('crm.atividade', pg_temp.lead('5500900000202'), '{"quem": "pessoa", "o_que": "so_robo"}', pg_temp.v('t')::timestamptz, NULL, pg_temp.v('e')::uuid) #>> '{corpo,erro}' = 'evento_id_repetido', 'o repetido igual é ignorado; com outro conteúdo, recusado');
-- a próxima ação, a agenda e o "Eu cuido"
SELECT pg_temp.ok(pg_temp.m('crm.atividade', pg_temp.lead('5500900000202'), '{"quem": "maria", "o_que": "escreveu", "proxima": {"acao": "retorno", "dono": "maria", "em": "2026-12-28"}}') #>> '{corpo,campo}' = 'dados.versao_lida', 'a próxima ação exige a versão que ela leu');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead('5500900000202'), jsonb_build_object('quem', 'maria', 'o_que', 'escreveu', 'assunto', 'link', 'tentativa', 1, 'tentativas_max', 2, 'versao_lida', pg_temp.ver('5500900000202'), 'proxima', jsonb_build_object('acao', 'retorno', 'dono', 'maria', 'em', rx_central_hoje())))::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb->>'codigo' = '202' AND pg_temp.a(jsonb_build_object('tipo', 'agenda', 'ate', rx_central_hoje())) #>> '{corpo,acoes,0,acao_id}' = pg_temp.v('r')::jsonb #>> '{corpo,retrato,acao_id}', 'a ação dela aparece na agenda');
SELECT pg_temp.ok(pg_temp.m('crm.adiada', pg_temp.lead('5500900000202'), jsonb_build_object('acao_id', pg_temp.v('r')::jsonb #> '{corpo,retrato,acao_id}', 'motivo', 'prospeccao_pausada'))->>'codigo' = '202' AND pg_temp.c('crm_leads') #>> '{dados,maria,parada_por}' = 'prospeccao_pausada', 'adiada: a Central diz por quê');
SELECT pg_temp.c('crm_dono', jsonb_build_object('lead', pg_temp.lead('5500900000202'), 'versao', pg_temp.ver('5500900000202'), 'dono', 'jean'));
SELECT pg_temp.ok(jsonb_array_length(pg_temp.a(jsonb_build_object('tipo', 'agenda', 'ate', rx_central_hoje())) #> '{corpo,acoes}') = 0, 'com "Eu cuido", a ação sai da agenda dela');
SELECT pg_temp.ok((SELECT corpo #>> '{dados,retrato,dono}' FROM maria_saida WHERE tipo = 'crm.mudou' AND ref_externa = pg_temp.lead('5500900000202') AND estado = 'pendente') = 'jean', 'e ela é avisada, uma vez');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead('5500900000202'), jsonb_build_object('quem', 'maria', 'o_que', 'escreveu', 'versao_lida', (pg_temp.v('r')::jsonb #>> '{corpo,retrato,versao}')::int, 'proxima', jsonb_build_object('acao', 'retorno', 'dono', 'maria', 'em', rx_central_hoje() + 3)))::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #>> '{corpo,erro}' = 'versao_velha' AND pg_temp.v('r')::jsonb #>> '{corpo,retrato,dono}' = 'jean' AND (SELECT count(*) FROM crm_atividades a JOIN crm_leads l ON l.id = a.lead_id WHERE l.chave = 't5500900000202' AND a.o_que = 'escreveu') = 2, 'por cima do Jean, não: o fato fica, a ação dela não');
SELECT pg_temp.ok(pg_temp.m('crm.preco', pg_temp.lead('5500900000202'), '{"valor": 249.5, "plano": "essencial"}') #>> '{corpo,retrato,preco_combinado}' = '249.50', 'o preço combinado chega pela Maria');
SELECT pg_temp.ok((SELECT p.valor || ' ' || (p.plano->>'por_que') FROM rx_crm_pessoas() p WHERE (p.l).chave = 't5500900000202') = '249.50 É o preço que você combinou', 'e vale na previsão');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead('5500900000103'), '{"quem": "maria", "o_que": "passou_ao_jean"}')::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #>> '{corpo,retrato,dono}' = 'jean' AND pg_temp.v('r')::jsonb #>> '{corpo,retrato,acao}' = 'responder', 'passou ao Jean: responder, hoje');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead('5500900000103'), '{"quem": "pessoa", "o_que": "sem_interesse", "motivo": "ja_tem_outro"}', clock_timestamp())::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #>> '{corpo,retrato,motivo_codigo}' = 'ja_tem_outro', 'sem interesse: perdido, com o motivo');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead('5500900000103'), '{"quem": "pessoa", "o_que": "respondeu"}', clock_timestamp())::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #>> '{corpo,retrato,etapa_codigo}' = 'conversa', 'voltou a escrever: volta ao funil sozinha');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead('5500900000103'), '{"quem": "pessoa", "o_que": "sem_interesse"}', now() - interval '3 hours')::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #>> '{corpo,retrato,etapa_codigo}' = 'conversa', 'o "sem interesse" velho, fora de ordem, não encerra');
SELECT pg_temp.ok(jsonb_array_length(pg_temp.a('{"tipo": "conferir"}') #> '{corpo,leads}') = (SELECT count(*) FROM crm_leads) AND jsonb_array_length(pg_temp.a('{"tipo": "conferir", "depois_de": "LEAD-999999"}') #> '{corpo,leads}') = 0, 'a conferência');
SELECT pg_temp.ok(rx_crm_no_estado('lead', pg_temp.lead('5500900000103'))->>'etapa_codigo' = 'conversa' AND rx_crm_no_estado('lead', '901')->>'etapa_codigo' = 'fechando' AND (SELECT count(*) FROM jsonb_object_keys(rx_crm_no_estado('lead', pg_temp.lead('5500900000103')))) = (SELECT count(*) FROM jsonb_object_keys(rx_crm_no_estado('lead', '901'))), 'o estado aceita o LEAD-, diz a mesma etapa e tem os mesmos campos');

-- ---------- a procurada, com a chave dela, e a segunda pessoa da mesma clínica
UPDATE central_config SET valor = 'SIM' WHERE chave = 'crm_procurados';
SELECT pg_temp.guarda('r', pg_temp.m('crm.contato', NULL, '{"origem": "procurada", "origem_detalhe": "google", "base_legal": "legitimo_interesse", "carga": true}', now() - interval '20 days', pg_temp.v('p')::jsonb)::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #>> '{corpo,retrato,etapa_codigo}' = 'procurado' AND pg_temp.v('r')::jsonb #>> '{corpo,retrato,temperatura}' = 'frio' AND pg_temp.v('r')::jsonb #>> '{corpo,retrato,dono}' = 'maria' AND (SELECT apagar_em FROM rx_crm_pessoas() p WHERE (p.l).chave = 't5500900000201') > rx_central_hoje() + 150, 'a carga: procurada, fria, sem ação vencida e com o dia de apagar');
SELECT pg_temp.m('crm.atividade', pg_temp.lead('5500900000201'), jsonb_build_object('quem', 'maria', 'o_que', 'escreveu', 'carga', true, 'versao_lida', 1, 'proxima', jsonb_build_object('acao', 'retorno', 'dono', 'maria', 'em', rx_central_hoje() - 5)), now() - interval '19 days');
SELECT pg_temp.ok((SELECT acao IS NULL AND acao_em IS NULL AND dono = 'maria' FROM crm_leads WHERE chave = 't5500900000201'), 'na carga, a ação velha não entra, e nada vira trabalho do Jean (sql/285)');
SELECT pg_temp.m('crm.contato', NULL, jsonb_build_object('origem', 'procurada', 'base_legal', 'legitimo_interesse', 'junto_de', pg_temp.lead('5500900000201')), now(), '{"telefone": "5500900000203", "nome": "Secretária"}');
SELECT pg_temp.ok((SELECT x->>'pessoas' || ' ' || (x->>'clinicas') || ' ' || (x->>'valor') FROM jsonb_array_elements(pg_temp.c('receita') #> '{dados,leads,etapas}') x WHERE x->>'codigo' = 'procurado') = '2 1 299.00', 'duas pessoas da mesma clínica contam uma vez');
SELECT pg_temp.m('crm.atividade', pg_temp.lead('5500900000201'), '{"quem": "maria", "o_que": "fim_das_tentativas"}');
SELECT pg_temp.ok((SELECT motivo_codigo FROM crm_leads WHERE chave = 't5500900000201') = 'sem_resposta', 'acabaram as tentativas: "Não respondeu"');
SELECT pg_temp.ok((SELECT perdeu FROM crm_etapas_resultado WHERE etapa = 'procurado') = 1, 'conta na taxa real da etapa');

-- ---------- o fato vence a mão: pagou, é cliente
SELECT pg_temp.c('crm_perdido', jsonb_build_object('lead', pg_temp.lead('5500900000112'), 'versao', pg_temp.ver('5500900000112'), 'motivo', 'preco'));
UPDATE cadastro SET asaas_ultimo_pagamento = to_char(rx_central_hoje(), 'YYYY-MM-DD') WHERE cliente_id = 'CLI-C';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT relacao || ' ' || etapa_codigo FROM crm_leads WHERE cliente_id = 'CLI-C') = 'cliente em_dia' AND (SELECT ganhou FROM crm_etapas_resultado WHERE etapa = 'fechando') = 1 AND (SELECT perdeu FROM crm_etapas_resultado WHERE etapa = 'fechando') = 0, 'quem paga vira cliente mesmo marcado como perdido');
SELECT pg_temp.ok(pg_temp.c('receita') #>> '{dados,mes,0,tipo}' = 'novo', 'e entra como cliente novo no mês');

-- ---------- "pare": os dados saem dos dois lados
SELECT pg_temp.guarda('l', pg_temp.lead('5500900000101'));
SELECT pg_temp.ok((pg_temp.c('crm_perdido', jsonb_build_object('lead', pg_temp.v('l'), 'versao', pg_temp.ver('5500900000101'), 'motivo', 'parou'))->>'nivel')::int = 2, 'pede a confirmação');
SELECT pg_temp.guarda('r', pg_temp.c('crm_perdido', jsonb_build_object('lead', pg_temp.v('l'), 'versao', pg_temp.ver('5500900000101'), 'motivo', 'parou', 'confirmacao', 'CONFIRMAR'))::text);
SELECT pg_temp.ok((pg_temp.v('r')::jsonb->>'ok')::boolean AND (SELECT count(*) FROM crm_leads WHERE codigo = pg_temp.v('l')) = 0 AND (SELECT telefone || nome || email FROM pedidos_demonstracao WHERE id = 901) = '' AND NOT EXISTS (SELECT 1 FROM mini_teste WHERE telefone <> ''), 'o contato sai do CRM e das fontes do site');
SELECT pg_temp.ok((SELECT corpo #>> '{dados,motivo}' || (corpo::text ~ '0090000')::text FROM maria_saida WHERE tipo = 'crm.saiu') = 'parefalse', 'a Maria recebe o crm.saiu, sem o telefone');
SELECT pg_temp.ok((pg_temp.m('crm.atividade', pg_temp.v('l'), '{"quem": "maria", "o_que": "escreveu"}')->>'codigo')::int = 410 AND (pg_temp.m('crm.contato', NULL, '{"origem": "escreveu_primeiro", "base_legal": "pedido_do_titular"}', now(), '{"telefone": "5500900000101"}')->>'codigo')::int = 410, 'e dali em diante é 410');
SELECT pg_temp.ok((pg_temp.c('crm_leads', '{"visao": "perdidos"}') #> '{dados,motivos}') @> '[{"codigo": "parou", "n": 1}]', 'fica só o número em Perdidos');
SELECT pg_temp.ok((rx_maria_pessoa_saiu(repeat('e', 40), jsonb_build_object('versao', 1, 'tipo', 'pessoa.saiu', 'evento_id', gen_random_uuid(), 'ocorrido_em', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'ref_externa', pg_temp.lead('5500900000202'), 'pessoa', jsonb_build_object('telefone_hmac', repeat('0', 64)), 'dados', '{"motivo": "esquecer"}'::jsonb))->>'codigo')::int = 202 AND pg_temp.lead('5500900000202') IS NULL, 'o 46 aceita o LEAD- e apaga');
SELECT rx_maria_pessoa_saiu(repeat('e', 40), jsonb_build_object('versao', 1, 'tipo', 'pessoa.saiu', 'evento_id', gen_random_uuid(), 'ocorrido_em', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'ref_externa', 'CLI-A', 'pessoa', jsonb_build_object('telefone_hmac', repeat('0', 64)), 'dados', '{"motivo": "pare"}'::jsonb));
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT telefone <> '' AND rx_relacao(c) = 'cliente' FROM cadastro c WHERE cliente_id = 'CLI-A') AND (SELECT so_jean AND dono = 'jean' FROM crm_leads WHERE cliente_id = 'CLI-A'), 'quem tem contrato segue cliente, com o cadastro inteiro; só a Maria para de escrever');
-- o "pare" que chega antes da rodada do CRM: o pedido acabou de entrar no site e ainda não tem linha no CRM
INSERT INTO pedidos_demonstracao (id, criado_em, nome, clinica, email, telefone) VALUES (904, now(), 'Rita', 'Clínica Água Clara', 'rita@exemplo.com.br', '00900000104');
SELECT pg_temp.ok(pg_temp.lead('5500900000104') IS NULL AND (rx_maria_pessoa_saiu(repeat('e', 40), jsonb_build_object('versao', 1, 'tipo', 'pessoa.saiu', 'evento_id', gen_random_uuid(), 'ocorrido_em', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'ref_externa', '904', 'pessoa', jsonb_build_object('telefone_hmac', repeat('0', 64)), 'dados', '{"motivo": "pare"}'::jsonb))->>'codigo')::int = 202, 'o "pare" antes da primeira rodada é aceito');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT nome || clinica || email || telefone FROM pedidos_demonstracao WHERE id = 904) = '' AND pg_temp.lead('5500900000104') IS NULL AND rx_maria_bloqueado('904', '5500900000104'), 'e o contato sai do pedido do site, sem voltar ao CRM');
-- voltou a escrever pelo site depois do "pare": entra, e só o Jean fala
INSERT INTO pedidos_demonstracao (id, criado_em, nome, telefone) VALUES (903, clock_timestamp() + interval '1 second', 'Otto', '00900000101');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT so_jean FROM crm_leads WHERE chave = 't5500900000101') AND pg_temp.lead('5500900000101') <> pg_temp.v('l'), 'quem volta pelo site depois do "pare" entra de novo, só para o Jean');

-- ---------- os prazos
SELECT rx_crm_limpar();
UPDATE crm_leads SET contato_em = now() - interval '7 months' WHERE chave = 't5500900000201';
DELETE FROM pedidos_demonstracao WHERE id = 902;
SELECT rx_crm_limpar();
SELECT pg_temp.ok(pg_temp.lead('5500900000201') IS NULL AND pg_temp.lead('5500900000102') IS NULL AND pg_temp.lead('5500900000112') IS NOT NULL, '6 meses sem contato, ou a fonte do site apagada no prazo dela: o lead sai');
ROLLBACK;
