-- Teste do sql/285 (DEC-496): o quadro de Leads e de Clientes. Num banco LOCAL com tudo aplicado (o banco-modelo dos cenários). Tudo numa
-- transação desfeita no fim. Só dados inventados. A primeira parte volta as funções do CRM às de antes (sql/273 a sql/276), monta os leads
-- como a carga os deixou, guarda a receita, a previsão e o que a Maria recebe, aplica o sql/285 e compara.
-- Uso, na raiz do repositório: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/91_quadro_leads_clientes_sql285_teste.sql
BEGIN;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE TEMP TABLE t_v (k text PRIMARY KEY, v text);
CREATE FUNCTION pg_temp.v(p text) RETURNS text LANGUAGE sql AS $$ SELECT v FROM t_v WHERE k = p $$;
CREATE FUNCTION pg_temp.guarda(p text, q text) RETURNS void LANGUAGE sql AS $$ INSERT INTO t_v VALUES (p, q) ON CONFLICT (k) DO UPDATE SET v = q $$;
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE plpgsql AS $$ BEGIN RETURN rx_central_crm(p_acao, pg_temp.v('sessao'), p_dados, '10.0.0.1', 'iPad')->'resposta'; END $$;
CREATE FUNCTION pg_temp.m(p_tipo text, p_lead text, p_dados jsonb, p_em timestamptz DEFAULT clock_timestamp(), p_pessoa jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN RETURN rx_crm_receber(repeat('e', 40), jsonb_strip_nulls(jsonb_build_object('versao', 1, 'tipo', p_tipo, 'evento_id', gen_random_uuid(), 'ocorrido_em', to_char(p_em AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), 'lead', p_lead, 'pessoa', p_pessoa)) || jsonb_build_object('dados', p_dados)); END $$;
CREATE FUNCTION pg_temp.lead(p_n int) RETURNS text LANGUAGE sql AS $$ SELECT codigo FROM crm_leads WHERE chave = 't5500900000' || p_n $$;
CREATE FUNCTION pg_temp.col(p_n int) RETURNS text LANGUAGE sql AS $$ SELECT coluna FROM crm_leads WHERE chave = 't5500900000' || p_n $$;
CREATE FUNCTION pg_temp.ver(p_n int) RETURNS int LANGUAGE sql AS $$ SELECT versao FROM crm_leads WHERE chave = 't5500900000' || p_n $$;
CREATE FUNCTION pg_temp.colunas(p jsonb) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(x->>'codigo' || ' ' || (x->>'total'), ', ' ORDER BY o) FROM jsonb_array_elements(p #> '{dados,colunas}') WITH ORDINALITY y(x, o) $$;
CREATE FUNCTION pg_temp.cartao(p jsonb, p_lead text) RETURNS jsonb LANGUAGE sql AS $$ SELECT k FROM jsonb_array_elements(p #> '{dados,colunas}') x, jsonb_array_elements(x->'cartoes') k WHERE k->>'lead' = p_lead $$;
-- Um contato que a Maria procurou, na carga: o registro e a primeira mensagem dela.
CREATE FUNCTION pg_temp.carga(p_n int, p_dias int, p_jean boolean) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_px jsonb := CASE WHEN p_jean THEN jsonb_build_object('acao', 'outra', 'dono', 'jean', 'em', rx_central_hoje()) END;
BEGIN
  PERFORM pg_temp.m('crm.contato', NULL, '{"origem": "procurada", "base_legal": "legitimo_interesse", "carga": true}', now() - make_interval(days => p_dias), jsonb_build_object('telefone', '5500900000' || p_n, 'clinica', 'Clínica Exemplo ' || p_n));
  PERFORM pg_temp.m('crm.atividade', pg_temp.lead(p_n), jsonb_strip_nulls(jsonb_build_object('quem', 'maria', 'o_que', 'escreveu', 'assunto', 'abertura', 'carga', true, 'versao_lida', pg_temp.ver(p_n), 'proxima', v_px)), now() - make_interval(days => p_dias));
END $$;

DELETE FROM cadastro; DELETE FROM pedidos_demonstracao; DELETE FROM mini_teste; DELETE FROM chat_pedidos; DELETE FROM leads_marcas; DELETE FROM maria_lead_eventos; DELETE FROM maria_saida; DELETE FROM maria_bloqueados;
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
DELETE FROM config_segredos WHERE nome IN ('maria_saida_chave_sha256', 'maria_estado_chave_sha256', 'maria_url', 'maria_eventos_chave');
INSERT INTO config_segredos (nome, valor) VALUES ('maria_saida_chave_sha256', encode(sha256(convert_to(repeat('e', 40), 'UTF8')), 'hex')), ('maria_estado_chave_sha256', encode(sha256(convert_to(repeat('l', 40), 'UTF8')), 'hex'));
SELECT pg_temp.guarda('sessao', rx_central_abrir_sessao('email', '10.0.0.1', 'iPad')->>'sessao');

-- ============================================================ 1) antes e depois, na mesma base
SET CONSTRAINTS ALL IMMEDIATE;
DROP FUNCTION rx_crm_lista(); DROP FUNCTION rx_crm_pessoas(bigint);
\i sql/273_crm_dos_leads.sql
\i sql/274_crm_api_com_a_maria.sql
\i sql/275_crm_na_central.sql
\i sql/276_politica_v43_e_contatos_procurados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave = 'tela_leads_crm';
INSERT INTO pedidos_demonstracao (id, criado_em, nome, clinica, email, telefone, plano_interesse) VALUES (901, now() - interval '5 minutes', 'Otto', 'Clínica Boa Vereda', 'otto@exemplo.com.br', '00900000401', 'Gestão');
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, valor_mensal, data_aceite, data_golive, trial_fim, cancelar_em, inadimplencia_aviso, asaas_link, asaas_ultimo_pagamento, telefone, _nome_fantasia, representante_nome, interna)
 SELECT v.id, v.st, 'SIM', v.md, v.pl, v.vl, to_char(rx_central_hoje() - 20, 'YYYY-MM-DD'), CASE WHEN v.ar THEN to_char(rx_central_hoje() - 19, 'YYYY-MM-DD') ELSE '' END, COALESCE(to_char(rx_central_hoje() + v.tr, 'YYYY-MM-DD'), ''), COALESCE(to_char(rx_central_hoje() + v.sai, 'YYYY-MM-DD'), ''),
        v.atr, v.lk, CASE WHEN v.pg THEN to_char(rx_central_hoje() - 10, 'YYYY-MM-DD') ELSE '' END, '00900000' || v.tel, 'Exemplo ' || v.id, 'Pessoa ' || v.tel, v.it
   FROM (VALUES ('CLI-A', 'Ativo', 'contratado', 'Essencial', '299', true, NULL::int, NULL::int, '', '', true, 501, ''),            -- paga, no ar
                ('CLI-B', 'Em implantação', 'teste', '', '', false, NULL, NULL, '', '', false, 502, ''),                             -- a conta, sem conectar
                ('CLI-C', 'Ativo', 'teste', '', '', true, 5, NULL, '', '', false, 503, ''),                                         -- nos 7 dias
                ('CLI-D', 'Teste encerrado', 'teste', '', '', true, -3, NULL, '', '', false, 504, ''),                              -- acabou há 3 dias
                ('CLI-E', 'Teste encerrado', 'teste', '', '', true, -30, NULL, '', '', false, 505, ''),                             -- passou dos 15 dias
                ('CLI-F', 'Aguardando dados', 'contratado', 'Gestao', '599', false, NULL, NULL, '', 'x', false, 506, ''),            -- contratou, falta pagar
                ('CLI-G', 'Ativo', 'contratado', 'Gestao', '599', true, NULL, NULL, 'HOJE', '', true, 507, ''),                      -- em atraso
                ('CLI-H', 'Suspenso', 'contratado', 'Essencial', '299', true, NULL, NULL, '', '', true, 508, ''),                    -- suspensa
                ('CLI-I', 'Ativo', 'contratado', 'Essencial', '299', true, NULL, 18, '', '', true, 509, ''),                         -- sai em 18 dias
                ('CLI-J', 'Cancelado', 'teste', '', '', false, NULL, NULL, '', '', false, 510, ''),                                  -- cancelou sem conectar
                ('CLI-K', 'Em implantação', 'contratado', 'Essencial', '299', false, NULL, NULL, '', '', true, 511, ''),             -- pagou, falta conectar
                ('CLI-L', 'Ativo', 'contratado', 'Gestao', '599', true, NULL, NULL, '', '', true, 512, 'SIM')) v(id, st, md, pl, vl, ar, tr, sai, atr, lk, pg, tel, it);   -- a interna
UPDATE cadastro SET inadimplencia_aviso = to_char(rx_central_hoje(), 'YYYY-MM-DD') WHERE inadimplencia_aviso = 'HOJE';
-- a carga: 601 e 602 sem resposta; 603 respondeu; 604 disse não; 605 com um retorno dela; 606 com os retornos acabados; 607 com o link; 608 o Jean pegou
SELECT pg_temp.carga(n, 2, n NOT IN (605, 606)) FROM unnest(ARRAY[601, 602, 603, 604, 605, 606, 607, 608]) n;
SELECT pg_temp.m('crm.atividade', pg_temp.lead(n), '{"quem": "pessoa", "o_que": "respondeu", "carga": true}', now() - interval '30 hours') FROM unnest(ARRAY[603, 604, 605, 606, 607]) n;
SELECT pg_temp.m('crm.atividade', pg_temp.lead(604), '{"quem": "pessoa", "o_que": "sem_interesse", "carga": true}', now() - interval '29 hours');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(605), jsonb_build_object('quem', 'maria', 'o_que', 'escreveu', 'assunto', 'duvida', 'versao_lida', pg_temp.ver(605), 'proxima', jsonb_build_object('acao', 'retorno', 'dono', 'maria', 'em', rx_central_hoje() + 20)), now() - interval '28 hours');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(606), jsonb_build_object('quem', 'maria', 'o_que', 'escreveu', 'assunto', 'duvida', 'versao_lida', pg_temp.ver(606), 'proxima', jsonb_build_object('acao', 'voltar_a_falar', 'dono', 'jean', 'em', rx_central_hoje())), now() - interval '28 hours');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(607), '{"quem": "maria", "o_que": "escreveu", "assunto": "link", "carga": true}', now() - interval '27 hours');
SELECT pg_temp.c('crm_acao', jsonb_build_object('lead', pg_temp.lead(608), 'versao', pg_temp.ver(608), 'acao', 'outra', 'dono', 'jean', 'em', rx_central_hoje()));
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads WHERE dono = 'jean' AND acao = 'outra' AND versao_jean = 0) = 5, 'como a carga deixou: cinco leads com o Jean, por um padrão (quatro abertos e um perdido)');
SELECT pg_temp.guarda('previsao', rx_crm_receita()::text), pg_temp.guarda('receita', rx_receita_hoje()::text), pg_temp.guarda('mes', rx_receita_mes()::text), pg_temp.guarda('taxas', (SELECT jsonb_agg(to_jsonb(r) ORDER BY mes, etapa) FROM crm_etapas_resultado r)::text);
CREATE TEMP TABLE t_antes AS SELECT l.id, rx_crm_retrato(l) AS retrato, l.versao, l.contato_em, l.conversou_em, l.pessoa_em, l.contado, l.etapas_vistas,
  (SELECT to_jsonb(p) - ARRAY['l', 'c', 'ultimo', 'apagar_em'] FROM rx_crm_pessoas(l.id) p) AS conta, (SELECT count(*) FROM crm_atividades a WHERE a.lead_id = l.id) AS fatos FROM crm_leads l;
CREATE TEMP TABLE t_estado AS SELECT l.codigo, rx_crm_no_estado('lead', l.codigo) - 'consultado_em' AS r FROM crm_leads l;
CREATE TEMP TABLE t_fila AS SELECT evento_id FROM maria_saida;
SELECT pg_temp.guarda('agenda', (rx_crm_agenda(repeat('l', 40), jsonb_build_object('tipo', 'agenda', 'ate', rx_central_hoje())) #> '{corpo,acoes}')::text);

SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
\i sql/285_quadro_dos_leads_e_clientes.sql
SELECT pg_temp.ok(rx_crm_receita() = pg_temp.v('previsao')::jsonb, 'a previsão é a mesma, etapa por etapa');
SELECT pg_temp.ok(rx_receita_hoje() = pg_temp.v('receita')::jsonb AND rx_receita_mes() = pg_temp.v('mes')::jsonb AND (SELECT jsonb_agg(to_jsonb(r) ORDER BY mes, etapa) FROM crm_etapas_resultado r) IS NOT DISTINCT FROM pg_temp.v('taxas')::jsonb, 'a receita, o mês e as taxas das etapas são os mesmos');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM t_antes a JOIN crm_leads l ON l.id = a.id WHERE (SELECT to_jsonb(p) - ARRAY['l', 'c', 'ultimo', 'apagar_em', 'quadro', 'coluna', 'selos', 'valor_quadro', 'escreveu_em'] FROM rx_crm_pessoas(l.id) p) <> a.conta
   OR (l.conversou_em, l.pessoa_em, l.contado, l.etapas_vistas) IS DISTINCT FROM (a.conversou_em, a.pessoa_em, a.contado, a.etapas_vistas) OR a.fatos <> (SELECT count(*) FROM crm_atividades x WHERE x.lead_id = l.id)), 'a relação, a etapa, a temperatura, o valor e o que aconteceu, de cada pessoa, são os mesmos');
SELECT pg_temp.ok((SELECT a.contato_em = now() AND l.contato_em = now() - interval '2 days' FROM t_antes a JOIN crm_leads l ON l.id = a.id WHERE l.codigo = pg_temp.lead(601)) AND (SELECT count(*) FROM t_antes a JOIN crm_leads l ON l.id = a.id WHERE l.contato_em > a.contato_em) = 0,
  'o último contato volta a ser o de verdade: quem nunca escreveu ganhava a hora de cada mudança, e o prazo de 6 meses andava junto');
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads) = (SELECT count(*) FROM t_antes) AND (SELECT count(*) FROM t_estado e WHERE rx_crm_no_estado('lead', e.codigo) - 'consultado_em' IS DISTINCT FROM e.r) = 0, 'ninguém saiu, e o estado que a Maria pergunta é igual');

-- ---------- quem passou à Maria
SELECT pg_temp.ok((SELECT string_agg(right(l.chave, 3), ',' ORDER BY l.chave) FROM crm_passagem_antes a JOIN crm_leads l ON l.id = a.lead_id) = '601,602,603,604,607', 'passaram os cinco do padrão, também o perdido');
SELECT pg_temp.ok((SELECT bool_and(l.dono = 'maria' AND l.acao IS NULL AND l.acao_id IS NULL AND l.acao_em IS NULL AND l.acao_nota IS NULL) FROM crm_passagem_antes a JOIN crm_leads l ON l.id = a.lead_id), 'sem ação e sem data');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM t_antes a JOIN crm_leads l ON l.id = a.id WHERE NOT EXISTS (SELECT 1 FROM crm_passagem_antes x WHERE x.lead_id = l.id) AND rx_crm_retrato(l) - ARRAY['quadro', 'coluna', 'precisa_jean'] <> a.retrato), 'nos outros, o retrato e a versão não mudaram, só ganharam os três campos: o retorno marcado da 605, o da 606 e o que o Jean pegou');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM t_antes a JOIN crm_leads l ON l.id = a.id JOIN crm_passagem_antes x ON x.lead_id = l.id WHERE rx_crm_retrato(l) - ARRAY['quadro', 'coluna', 'precisa_jean', 'versao', 'dono', 'acao', 'acao_id', 'acao_em'] <> a.retrato - ARRAY['versao', 'dono', 'acao', 'acao_id', 'acao_em'] OR l.versao <> a.versao + 1), 'nos cinco, só o dono e a ação');
-- ---------- a prospecção segue parada: nada do que chega à Maria pede mensagem
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT count(*) = 5 AND bool_and(tipo = 'crm.mudou' AND corpo #>> '{dados,retrato,dono}' = 'maria' AND corpo #> '{dados,retrato,acao}' = 'null' AND corpo #> '{dados,retrato,acao_em}' = 'null' AND corpo #> '{dados,retrato,acao_id}' = 'null') FROM maria_saida WHERE evento_id NOT IN (SELECT evento_id FROM t_fila)),
  'à Maria vão só cinco crm.mudou, sem ação, sem data e sem número de ação: não há o que fazer nem retorno a remarcar');
SELECT pg_temp.ok((rx_crm_agenda(repeat('l', 40), jsonb_build_object('tipo', 'agenda', 'ate', rx_central_hoje())) #> '{corpo,acoes}') = pg_temp.v('agenda')::jsonb, 'a agenda dela é a mesma de antes: ninguém novo para escrever');
SELECT pg_temp.ok((SELECT acao || ' ' || (acao_em - rx_central_hoje()) FROM crm_leads WHERE codigo = pg_temp.lead(605)) = 'retorno 20', 'o retorno que já existia fica no dia dele');
-- ---------- de novo: nada muda
CREATE TEMP TABLE t_de_novo AS SELECT l.* FROM crm_leads l;
SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
TRUNCATE t_fila; INSERT INTO t_fila SELECT evento_id FROM maria_saida;
\i sql/285_quadro_dos_leads_e_clientes.sql
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT count(*) FROM crm_passagem_antes) = 5 AND (SELECT count(*) FROM (SELECT * FROM crm_leads EXCEPT SELECT * FROM t_de_novo) x) = 0 AND NOT EXISTS (SELECT 1 FROM maria_saida WHERE evento_id NOT IN (SELECT evento_id FROM t_fila)), 'aplicar de novo não muda ninguém nem avisa ninguém');
-- ---------- a volta, como o cabeçalho do SQL diz
SAVEPOINT volta;
UPDATE crm_leads l SET dono = a.dono, acao_id = a.acao_id, acao = a.acao, acao_nota = a.acao_nota, acao_em = a.acao_em FROM crm_passagem_antes a WHERE a.lead_id = l.id AND l.dono = 'maria' AND l.acao IS NULL;
SELECT rx_crm_publicar(a.lead_id, true) FROM crm_passagem_antes a JOIN crm_leads l ON l.id = a.lead_id WHERE l.acao_id = a.acao_id;
SELECT pg_temp.ok((SELECT count(*) = 0 FROM t_antes a JOIN crm_leads l ON l.id = a.id WHERE rx_crm_retrato(l) - ARRAY['quadro', 'coluna', 'precisa_jean', 'versao'] <> a.retrato - 'versao'), 'e dá para voltar como estava');
ROLLBACK TO volta;

-- ============================================================ 2) as colunas
SELECT pg_temp.guarda('q', pg_temp.c('crm_quadro', '{"quadro": "leads"}')::text);
SELECT pg_temp.ok(pg_temp.colunas(pg_temp.v('q')::jsonb) = 'chegou 1, contatado 3, conversa 3, proposta 1, conta 1', 'Leads: cada um na coluna do fato; o link do teste leva a "Proposta enviada"');
SELECT pg_temp.ok(pg_temp.v('q')::jsonb #> '{dados,contagem}' = '{"fora": 2, "abertos": 9, "precisa": 2, "esfriando": 1}', 'as contagens; precisam do Jean só os retornos que acabaram e o que ele pegou; esfria a conta parada há 20 dias');
SELECT pg_temp.ok((SELECT string_agg(pg_temp.cartao(pg_temp.v('q')::jsonb, pg_temp.lead(n))->>'precisa_jean', ',' ORDER BY n) FROM unnest(ARRAY[606, 608]) n) = 'retornos_acabaram,eu_quis', 'com o motivo');
SELECT pg_temp.ok((pg_temp.v('q')::jsonb #>> '{dados,valor}')::numeric = 599 + 8 * 299 AND pg_temp.v('q')::jsonb #> '{dados,valor_hoje}' = 'null', 'a soma "se fecharem", sem os perdidos');
SELECT pg_temp.guarda('q', pg_temp.c('crm_quadro', '{"quadro": "clientes"}')::text);
SELECT pg_temp.ok(pg_temp.colunas(pg_temp.v('q')::jsonb) = 'teste 2, implantacao 2, ativo 2, atraso 2', 'Clientes: dos 7 dias em diante; a interna fica fora');
SELECT pg_temp.ok((SELECT string_agg(l.cliente_id || ' ' || l.quadro || ' ' || l.coluna, ', ' ORDER BY l.cliente_id) FROM crm_leads l WHERE l.cliente_id IS NOT NULL)
  = 'CLI-A clientes ativo, CLI-B leads conta, CLI-C clientes teste, CLI-D clientes teste, CLI-E clientes saiu, CLI-F clientes implantacao, CLI-G clientes atraso, CLI-H clientes atraso, CLI-I clientes ativo, CLI-J leads perdido, CLI-K clientes implantacao', 'cada clínica na sua coluna; a que nunca conectou fica em Leads');
SELECT pg_temp.ok((SELECT string_agg(l.cliente_id || ' ' || (SELECT string_agg(s->>'codigo', '+') FROM jsonb_array_elements(p.selos) s), ', ' ORDER BY l.cliente_id) FROM crm_leads l, rx_crm_pessoas(l.id) p WHERE p.selos <> '[]')
  = 'CLI-C teste_fim, CLI-D teste_acabou, CLI-F falta_pagar+falta_conectar, CLI-H suspensa, CLI-I sai_em, CLI-K falta_conectar', 'os selos');
SELECT pg_temp.ok((pg_temp.v('q')::jsonb #>> '{dados,valor_hoje}')::numeric = (rx_receita_hoje() #>> '{hoje,valor}')::numeric AND (SELECT sum((x->>'valor')::numeric) FROM jsonb_array_elements(pg_temp.v('q')::jsonb #> '{dados,colunas}') x WHERE x->>'codigo' IN ('ativo', 'atraso')) = 299 + 299 + 599, 'o que entra hoje é a conta do Financeiro; a suspensa não soma');
SELECT pg_temp.ok((SELECT count(*) FROM jsonb_array_elements(rx_central_tela_clientes()->'clientes') x WHERE x->>'cliente_id' = 'CLI-C' AND x->>'quadro' = 'clientes' AND x->>'coluna' = 'teste' AND x->>'relacao' = 'lead' OR x->>'cliente_id' = 'CLI-B' AND x->>'quadro' = 'leads' AND x->>'coluna' = 'conta' OR x->>'cliente_id' = 'CLI-L' AND x->>'quadro' IS NULL) = 3
  AND rx_central_tela_cliente('CLI-C') #>> '{cliente,coluna}' = 'teste', 'a lista e a ficha de Clientes dizem o quadro e a coluna; a relação é a de sempre');

-- ============================================================ 3) a mão e o fato
SELECT pg_temp.guarda('previsao', rx_crm_receita()::text);
SELECT pg_temp.guarda('r', pg_temp.c('crm_mover', jsonb_build_object('lead', pg_temp.lead(601), 'versao', pg_temp.ver(601), 'coluna', 'proposta'))::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb->>'coluna' = 'proposta' AND (pg_temp.v('r')::jsonb->>'pode_desfazer')::boolean AND rx_crm_receita() = pg_temp.v('previsao')::jsonb AND (SELECT proposta_em IS NULL AND etapa_codigo = 'procurado' FROM crm_leads WHERE codigo = pg_temp.lead(601)), 'move o cartão; a etapa e a previsão ficam');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(601), '{"quem": "pessoa", "o_que": "respondeu"}');
SELECT pg_temp.ok(pg_temp.col(601) = 'proposta' AND (SELECT etapa_codigo FROM crm_leads WHERE codigo = pg_temp.lead(601)) = 'conversa', 'o fato nunca anda para trás');
SELECT pg_temp.c('crm_mover', jsonb_build_object('lead', pg_temp.lead(607), 'versao', pg_temp.ver(607), 'coluna', 'contatado'));
SELECT pg_temp.ok(pg_temp.col(607) = 'contatado', 'a mão vale por cima do que aconteceu antes, também para trás');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(607), '{"quem": "maria", "o_que": "escreveu", "assunto": "link"}', now() - interval '1 hour');
SELECT pg_temp.ok(pg_temp.col(607) = 'contatado', 'o fato de antes da mão, que chega atrasado, não anda');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(607), '{"quem": "pessoa", "o_que": "respondeu"}');
SELECT pg_temp.ok(pg_temp.col(607) = 'conversa', 'o fato novo, mais adiante, anda de novo');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead(607), jsonb_build_object('quem', 'maria', 'o_que', 'escreveu', 'assunto', 'retorno', 'mostrou', '["preco"]'::jsonb))::text);
SELECT pg_temp.ok(pg_temp.col(607) = 'proposta' AND pg_temp.v('r')::jsonb #>> '{corpo,retrato,coluna}' = 'proposta', 'o preço dentro do retorno (mostrou) também é proposta, e o retrato que volta já diz a coluna');
SELECT pg_temp.guarda('r', pg_temp.c('crm_mover', jsonb_build_object('lead', pg_temp.lead(607), 'versao', pg_temp.ver(607), 'coluna', 'chegou'))::text);
SELECT pg_temp.ok((SELECT corpo #>> '{dados,retrato,coluna}' = 'chegou' AND corpo #> '{dados,retrato,acao_em}' = 'null' FROM maria_saida WHERE tipo = 'crm.mudou' AND ref_externa = pg_temp.lead(607) AND estado = 'pendente'), 'a Maria sabe da coluna que o Jean escolheu, sem nenhuma ação junto');
SELECT pg_temp.guarda('d', pg_temp.c('desfazer', jsonb_build_object('registro_id', pg_temp.v('r')::jsonb->'registro_id'))::text);
SELECT pg_temp.ok((pg_temp.v('d')::jsonb->>'ok')::boolean AND pg_temp.col(607) = 'proposta' AND NOT EXISTS (SELECT 1 FROM crm_atividades a JOIN crm_leads l ON l.id = a.lead_id WHERE l.codigo = pg_temp.lead(607) AND a.o_que = 'moveu' AND a.assunto = 'chegou')
  AND (SELECT count(*) FROM central_registro WHERE id = (pg_temp.v('r')::jsonb->>'registro_id')::bigint AND desfeito_em IS NOT NULL AND detalhe->>'acao' = 'crm_mover') = 1, 'o "Desfazer" volta, e fica no registro');
SELECT pg_temp.ok((pg_temp.c('crm_mover', jsonb_build_object('lead', pg_temp.lead(601), 'versao', 1, 'coluna', 'chegou'))->>'versao_velha')::boolean, 'a versão velha é recusada');
SELECT pg_temp.ok((SELECT bool_and(NOT (pg_temp.c('crm_mover', jsonb_build_object('lead', pg_temp.lead(x.n), 'versao', pg_temp.ver(x.n), 'coluna', x.c))->>'ok')::boolean) FROM (VALUES (601, 'conta'), (601, 'teste'), (601, 'perdido'), (601, 'xis'), (502, 'conversa'), (503, 'conversa'), (506, 'proposta'), (501, 'conversa'), (604, 'conversa')) x(n, c))
  AND pg_temp.col(502) = 'conta', 'a conta, o teste e o pagamento só pelo fato, para entrar e para sair; o perdido pede o motivo ou reabrir');
SELECT pg_temp.guarda('r', pg_temp.c('crm_mover', jsonb_build_object('lead', pg_temp.lead(602), 'versao', pg_temp.ver(602), 'etapa', 'fechando'))::text);
SELECT pg_temp.ok((SELECT etapa_codigo || ' ' || coluna FROM crm_leads WHERE codigo = pg_temp.lead(602)) = 'fechando proposta', 'o "Mudar a etapa" da tela de antes segue igual');
SELECT pg_temp.c('desfazer', jsonb_build_object('registro_id', pg_temp.v('r')::jsonb->'registro_id'));
SELECT pg_temp.m('crm.preco', pg_temp.lead(603), '{"valor": 249.5, "plano": "essencial"}');
SELECT pg_temp.ok(pg_temp.col(603) = 'proposta', 'o preço combinado é proposta');
-- perdido, o motivo e reabrir
SELECT pg_temp.c('crm_perdido', jsonb_build_object('lead', pg_temp.lead(602), 'versao', pg_temp.ver(602), 'motivo', 'preco'));
SELECT pg_temp.guarda('q', pg_temp.c('crm_quadro', '{"quadro": "leads", "coluna": "perdido"}')::text);
SELECT pg_temp.ok(pg_temp.col(602) = 'perdido' AND pg_temp.colunas(pg_temp.v('q')::jsonb) = 'perdido 3' AND pg_temp.v('q')::jsonb #> '{dados,motivos}' @> '[{"codigo": "preco", "n": 1}, {"codigo": "nao_quis", "n": 1}]' AND pg_temp.v('q')::jsonb #>> '{dados,colunas,0,cartoes,0,motivo_codigo}' = 'preco', 'os perdidos, só quando pedidos, do mais novo ao mais velho, com os motivos');
SELECT pg_temp.ok(pg_temp.colunas(pg_temp.c('crm_quadro', '{"quadro": "leads", "coluna": "perdido", "motivo": "nao_quis"}')) = 'perdido 1', 'por motivo');
SELECT pg_temp.c('crm_reabrir', jsonb_build_object('lead', pg_temp.lead(602), 'versao', pg_temp.ver(602)));
SELECT pg_temp.ok(pg_temp.col(602) = 'contatado', 'reaberto, volta à coluna dos fatos');
-- os 7 dias começam: vai sozinho para Clientes
UPDATE cadastro SET trial_fim = to_char(rx_central_hoje() + 7, 'YYYY-MM-DD') WHERE cliente_id = 'CLI-B';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT quadro || ' ' || coluna || ' ' || relacao || ' ' || etapa_codigo FROM crm_leads WHERE cliente_id = 'CLI-B') = 'clientes teste lead teste', 'conectou o WhatsApp: vai para Clientes, e para a receita continua lead');

-- ============================================================ 4) "Precisa de você"
SELECT pg_temp.ok((rx_central_tela_inicio()->'pendencias') @> '{"leads_precisam": 2, "clientes_precisam": 0, "leads_esperam": 2}', 'o Hoje e o menu contam o mesmo que o filtro; quem chegou há 5 minutos ainda é da Maria');
UPDATE pedidos_demonstracao SET criado_em = now() - interval '11 minutes' WHERE id = 901; UPDATE crm_leads SET contato_em = now() - interval '11 minutes', pessoa_em = now() - interval '11 minutes' WHERE codigo = pg_temp.lead(401);
SELECT pg_temp.ok((rx_central_tela_inicio() #>> '{pendencias,leads_esperam}')::int = 3 AND (pg_temp.c('crm_leads') #>> '{dados,contagem,fazer}')::int = 3, 'passou de 10 minutos sem a Maria escrever: espera o Jean, também na tela de antes');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead(605), jsonb_build_object('quem', 'maria', 'o_que', 'passou_ao_jean', 'precisa_jean', 'desconto_ou_pagamento', 'versao_lida', pg_temp.ver(605)))::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb->>'codigo' = '202' AND pg_temp.v('r')::jsonb #> '{corpo,retrato}' @> '{"dono": "jean", "acao": "responder", "precisa_jean": "desconto_ou_pagamento", "quadro": "leads"}' AND pg_temp.cartao(pg_temp.c('crm_quadro', '{"quadro": "leads", "precisa": true}'), pg_temp.lead(605))->>'precisa_jean' = 'desconto_ou_pagamento', 'a Maria diz o motivo, que volta no retrato; o dono continua jean, que é o que a segura');
-- os fatos que não são mensagem: resolvido, retorno_marcado, reuniao e interesse
CREATE TEMP TABLE t_parado AS SELECT id, contato_em, pessoa_em, conversou_em, coluna FROM crm_leads;
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead(605), jsonb_build_object('quem', 'maria', 'o_que', 'resolvido', 'precisa_jean', 'nao', 'versao_lida', pg_temp.ver(605)))::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb->>'codigo' = '202' AND pg_temp.v('r')::jsonb #> '{corpo,retrato}' @> '{"dono": "maria", "acao": null, "acao_em": null, "precisa_jean": null}', 'resolvido do lado dela: o selo sai, sem ação e sem data');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead(605), jsonb_build_object('quem', 'maria', 'o_que', 'retorno_marcado', 'versao_lida', pg_temp.ver(605), 'proxima', jsonb_build_object('acao', 'retorno', 'dono', 'maria', 'em', rx_central_hoje() + 25)))::text);
SELECT pg_temp.ok((pg_temp.v('r')::jsonb #>> '{corpo,retrato,acao_em}')::date = rx_central_hoje() + 25, 'retorno_marcado traz o dia novo');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead(605), jsonb_build_object('quem', 'maria', 'o_que', 'retorno_marcado', 'versao_lida', pg_temp.ver(605), 'acao_feita', pg_temp.v('r')::jsonb #> '{corpo,retrato,acao_id}'))::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #> '{corpo,retrato,acao}' = 'null' AND pg_temp.v('r')::jsonb->>'codigo' = '202', 'e, sem a próxima, o retorno que parou sai');
SELECT pg_temp.ok((pg_temp.m('crm.atividade', pg_temp.lead(605), '{"quem": "maria", "o_que": "reuniao"}')->>'codigo')::int = 202 AND (pg_temp.m('crm.atividade', pg_temp.lead(605), '{"quem": "pessoa", "o_que": "interesse"}')->>'codigo')::int = 202
  AND pg_temp.m('crm.atividade', pg_temp.lead(605), '{"quem": "pessoa", "o_que": "reuniao"}') #>> '{corpo,campo}' = 'dados.o_que' AND pg_temp.m('crm.atividade', pg_temp.lead(605), '{"quem": "maria", "o_que": "interesse"}') #>> '{corpo,campo}' = 'dados.o_que', 'a reunião é dela e o interesse é da pessoa; trocados, são recusados');
SELECT pg_temp.ok((SELECT (l.contato_em, l.pessoa_em, l.conversou_em, l.coluna) IS NOT DISTINCT FROM (t.contato_em, t.pessoa_em, t.conversou_em, t.coluna) FROM crm_leads l JOIN t_parado t ON t.id = l.id WHERE l.codigo = pg_temp.lead(605))
  AND (SELECT count(*) FROM crm_atividades a JOIN crm_leads l ON l.id = a.lead_id WHERE l.codigo = pg_temp.lead(605) AND a.o_que IN ('resolvido', 'retorno_marcado', 'reuniao', 'interesse')) = 5, 'ficam no que aconteceu e não contam como contato: o "parado há" não muda');
SELECT pg_temp.guarda('r', pg_temp.m('crm.atividade', pg_temp.lead(608), jsonb_build_object('quem', 'maria', 'o_que', 'resolvido', 'precisa_jean', 'nao', 'versao_lida', pg_temp.ver(608)))::text);
SELECT pg_temp.ok(pg_temp.v('r')::jsonb #>> '{corpo,erro}' = 'versao_velha' AND pg_temp.v('r')::jsonb #>> '{corpo,retrato,precisa_jean}' = 'eu_quis' AND (SELECT dono FROM crm_leads WHERE codigo = pg_temp.lead(608)) = 'jean', 'o que o Jean pegou para si, só ele devolve');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(608), '{"quem": "pessoa", "o_que": "sem_interesse"}');
SELECT pg_temp.ok((SELECT dono || ' ' || coluna FROM crm_leads WHERE codigo = pg_temp.lead(608)) = 'jean perdido' AND (SELECT precisa_jean IS NULL FROM rx_crm_lista() x WHERE (x.l).codigo = pg_temp.lead(608)), 'o não encerra sem tirar o que é do Jean, e o perdido não precisa de ninguém');
SELECT pg_temp.guarda('r', pg_temp.c('crm_resolvi', jsonb_build_object('lead', pg_temp.lead(606), 'versao', pg_temp.ver(606)))::text);
SELECT pg_temp.ok((pg_temp.v('r')::jsonb->>'ok')::boolean AND (SELECT dono = 'maria' AND acao IS NULL AND acao_em IS NULL AND jean_motivo IS NULL FROM crm_leads WHERE codigo = pg_temp.lead(606)), '"Resolvi" devolve à Maria, sem ação e sem data');
SELECT pg_temp.guarda('d', pg_temp.c('desfazer', jsonb_build_object('registro_id', pg_temp.v('r')::jsonb->'registro_id'))::text);
SELECT pg_temp.ok((pg_temp.v('d')::jsonb->>'ok')::boolean AND (SELECT dono || ' ' || acao FROM crm_leads WHERE codigo = pg_temp.lead(606)) = 'jean voltar_a_falar', 'e tem "Desfazer"');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(606), '{"quem": "pessoa", "o_que": "sem_interesse"}');
SELECT pg_temp.ok((SELECT dono || COALESCE(acao, '') FROM crm_leads WHERE codigo = pg_temp.lead(606)) = 'maria', 'o que a Maria tinha passado sai com o "não quer"');
-- a secretária: um cartão só, com o que ela precisa
SELECT pg_temp.m('crm.contato', NULL, jsonb_build_object('origem', 'procurada', 'base_legal', 'legitimo_interesse', 'junto_de', pg_temp.lead(603)), clock_timestamp(), '{"telefone": "5500900000609", "nome": "Secretária"}');
SELECT pg_temp.m('crm.atividade', pg_temp.lead(609), '{"quem": "maria", "o_que": "passou_ao_jean", "precisa_jean": "pergunta"}');
SELECT pg_temp.guarda('q', pg_temp.c('crm_quadro', '{"quadro": "leads", "busca": "secretaria"}')::text);
SELECT pg_temp.ok(pg_temp.cartao(pg_temp.v('q')::jsonb, pg_temp.lead(609)) IS NULL AND pg_temp.cartao(pg_temp.v('q')::jsonb, pg_temp.lead(603)) @> '{"pessoas": 2, "precisa_jean": "pergunta", "valor": 249.50}' AND (pg_temp.c('crm_lead', jsonb_build_object('lead', pg_temp.lead(603))) #>> '{dados,junto,0,nome}') = 'Secretária', 'a segunda pessoa está dentro do cartão da clínica, que se acha pelo nome dela');
SELECT pg_temp.c('crm_resolvi', jsonb_build_object('lead', pg_temp.lead(603), 'versao', pg_temp.ver(603)));
SELECT pg_temp.ok((SELECT dono FROM crm_leads WHERE codigo = pg_temp.lead(609)) = 'maria', '"Resolvi" no cartão vale para ela');
SELECT pg_temp.ok((pg_temp.c('crm_resolvi', jsonb_build_object('lead', pg_temp.lead(603), 'versao', pg_temp.ver(603)))->>'mensagem') = 'Já estava resolvido.', 'uma vez só');
-- quem só o Jean pode chamar
UPDATE crm_leads SET so_jean = true, dono = 'jean' WHERE codigo = pg_temp.lead(602); SELECT rx_crm_publicar(NULL);
SELECT pg_temp.ok(pg_temp.cartao(pg_temp.c('crm_quadro', '{"quadro": "leads"}'), pg_temp.lead(602))->>'precisa_jean' = 'so_jean', 'pediu para a Maria não escrever e voltou: precisa do Jean');
SELECT pg_temp.c('crm_resolvi', jsonb_build_object('lead', pg_temp.lead(602), 'versao', pg_temp.ver(602)));
SELECT pg_temp.ok((SELECT dono = 'jean' AND so_jean FROM crm_leads WHERE codigo = pg_temp.lead(602)) AND (SELECT precisa_jean IS NULL FROM rx_crm_lista() x WHERE (x.l).codigo = pg_temp.lead(602)), 'resolvido, sai a marca, e a Maria continua sem poder escrever');

-- ============================================================ 5) a carga nova, os campos novos e o formato de hoje
SELECT pg_temp.carga(610, 3, true);
SELECT pg_temp.ok((SELECT dono = 'maria' AND acao IS NULL AND acao_nota IS NULL AND coluna = 'contatado' FROM crm_leads WHERE codigo = pg_temp.lead(610)), 'a causa: na carga, a pessoa nasce com a Maria, e o "outra, com o Jean" dela não vira trabalho dele');
SELECT pg_temp.ok((SELECT string_agg(pg_temp.m('crm.atividade', pg_temp.lead(610), x) #>> '{corpo,campo}', ',') FROM unnest(ARRAY['{"quem": "maria", "o_que": "escreveu", "precisa_jean": "xis", "versao_lida": 1}', '{"quem": "maria", "o_que": "escreveu", "precisa_jean": 1}',
  '{"quem": "maria", "o_que": "escreveu", "mostrou": ["xis"]}', '{"quem": "maria", "o_que": "escreveu", "mostrou": "preco"}', '{"quem": "pessoa", "o_que": "respondeu", "mostrou": ["link"]}']::jsonb[]) x) = 'dados.precisa_jean,dados.precisa_jean,dados.mostrou,dados.mostrou,dados.mostrou', 'o que não é do contrato é recusado, com o campo');
SELECT pg_temp.ok((pg_temp.m('crm.atividade', pg_temp.lead(610), '{"quem": "maria", "o_que": "escreveu", "assunto": "duvida", "precisa_jean": null, "mostrou": null}')->>'codigo')::int = 202 AND (pg_temp.m('crm.atividade', pg_temp.lead(610), '{"quem": "maria", "o_que": "escreveu", "mostrou": []}')->>'codigo')::int = 202 AND pg_temp.col(610) = 'contatado', 'vazios e ausentes valem como hoje');
SELECT pg_temp.ok((SELECT rx_crm_retrato(l) - ARRAY['quadro', 'coluna', 'precisa_jean'] ?& (SELECT array_agg(k) FROM jsonb_object_keys((SELECT retrato FROM t_antes LIMIT 1)) k) AND (SELECT count(*) FROM jsonb_object_keys(rx_crm_retrato(l))) = 16 FROM crm_leads l LIMIT 1), 'o retrato tem os 13 campos de antes e os 3 novos');

-- ============================================================ 6) o quadro: ordem, busca, "Ver mais" e quem esfria
DELETE FROM crm_recebidos;   -- o limite de 120 por minuto
SELECT pg_temp.carga(n, 6, false) FROM generate_series(700, 725) n;
UPDATE crm_leads SET acao = 'retorno', acao_em = rx_central_hoje() - 1, acao_parada_por = 'prospeccao_pausada' WHERE codigo = pg_temp.lead(700); UPDATE crm_leads SET acao = 'retorno', acao_em = rx_central_hoje() + 3 WHERE codigo = pg_temp.lead(701);
SELECT pg_temp.guarda('q', pg_temp.c('crm_quadro', '{"quadro": "leads", "esfriando": true}')::text);
SELECT pg_temp.ok((pg_temp.v('q')::jsonb #>> '{dados,contagem,esfriando}')::int = 24 AND pg_temp.cartao(pg_temp.v('q')::jsonb, pg_temp.lead(700)) IS NULL AND pg_temp.cartao(pg_temp.v('q')::jsonb, pg_temp.lead(701)) IS NULL AND pg_temp.v('q')::jsonb #>> '{dados,colunas,1,cartoes,0,parado_dias}' = '6', 'esfria quem está parado há 5 dias sem próximo passo; em pausa ou com o passo marcado, não');
SELECT pg_temp.guarda('q', pg_temp.c('crm_quadro', '{"quadro": "leads"}')::text);
SELECT pg_temp.ok(jsonb_array_length(pg_temp.v('q')::jsonb #> '{dados,colunas,1,cartoes}') = 20 AND (pg_temp.v('q')::jsonb #>> '{dados,colunas,1,mais}')::boolean AND (pg_temp.v('q')::jsonb #>> '{dados,colunas,1,total}')::int = 28, 'os primeiros 20 de cada coluna, com o total e a soma inteiros');
SELECT pg_temp.guarda('q2', pg_temp.c('crm_quadro', '{"quadro": "leads", "coluna": "contatado", "desde": 20}')::text), pg_temp.guarda('q3', pg_temp.c('crm_quadro', '{"quadro": "leads", "ate": {"contatado": 40}}')::text);
SELECT pg_temp.ok(jsonb_array_length(pg_temp.v('q2')::jsonb #> '{dados,colunas}') = 1 AND (pg_temp.v('q')::jsonb #> '{dados,colunas,1,cartoes}') || (pg_temp.v('q2')::jsonb #> '{dados,colunas,0,cartoes}') = pg_temp.v('q3')::jsonb #> '{dados,colunas,1,cartoes}', '"Ver mais" continua de onde parou, e recarregar com "ate" traz os mesmos, na mesma ordem');
SELECT pg_temp.ok((pg_temp.c('crm_quadro', '{"quadro": "leads", "busca": "00900000725"}') #>> '{dados,colunas,1,total}') = '1' AND NOT (pg_temp.c('crm_quadro', '{"quadro": "xis"}')->>'ok')::boolean AND NOT (pg_temp.c('crm_quadro', '{"quadro": "leads", "coluna": "ativo"}')->>'ok')::boolean, 'a busca pelo telefone; e o quadro ou a coluna que não existe é recusado');

-- ============================================================ 7) a marca
SET CONSTRAINTS ALL IMMEDIATE;
SELECT rx_crm_sincronizar(); UPDATE crm_marca SET marca = 0;
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT marca FROM crm_marca) = 0, 'a rodada sem novidade não muda a marca');
SELECT pg_temp.c('crm_nota', jsonb_build_object('lead', pg_temp.lead(701), 'nota', 'Atende só à tarde.'));
SELECT pg_temp.ok((SELECT marca FROM crm_marca) = pg_current_xact_id()::text::bigint, 'a nota muda');
UPDATE crm_marca SET marca = 0; UPDATE cadastro SET _nome_fantasia = 'Exemplo Novo' WHERE cliente_id = 'CLI-A'; SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT marca FROM crm_marca) > 0, 'o que só muda no cadastro (o nome, o valor) muda na rodada');
UPDATE crm_marca SET marca = 0; UPDATE central_sessoes SET ultimo_uso_em = now() - interval '20 minutes';
INSERT INTO pedidos_demonstracao (id, criado_em, nome, telefone) VALUES (902, now(), 'Nina', '00900000402');
SELECT pg_temp.ok(pg_temp.c('crm_marca') #>> '{dados,marca}' = to_char(rx_central_hoje(), 'YYYYMMDD') || '-0' AND pg_temp.lead(402) IS NULL, 'perguntar a marca não dispara a sincronização');
SELECT pg_temp.ok((SELECT bool_and(ultimo_uso_em = now() - interval '20 minutes') FROM central_sessoes), 'nem renova a sessão');
SELECT pg_temp.ok((pg_temp.c('crm_quadro', '{"quadro": "leads", "sozinha": true}')->>'ok')::boolean, 'a carga que a aba faz sozinha');
SELECT pg_temp.ok((SELECT bool_and(ultimo_uso_em = now() - interval '20 minutes') FROM central_sessoes), 'também não');
SELECT pg_temp.ok((pg_temp.c('crm_quadro', '{"quadro": "leads"}')->>'ok')::boolean, 'a carga que a pessoa pede');
SELECT pg_temp.ok((SELECT bool_or(ultimo_uso_em = now()) FROM central_sessoes), 'renova');
UPDATE central_sessoes SET ultimo_uso_em = now() - interval '31 minutes';
SELECT pg_temp.ok((pg_temp.c('crm_marca')->>'sair')::boolean AND (pg_temp.c('crm_quadro', '{"quadro": "leads", "sozinha": true}')->>'sair')::boolean, 'parada há mais de 30 minutos, sai');
ROLLBACK;
