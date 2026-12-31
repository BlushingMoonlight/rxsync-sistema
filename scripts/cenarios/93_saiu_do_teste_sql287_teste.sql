-- Teste do sql/287 (DEC-504): quem sai do teste sem nunca ter pago é lead. Num banco LOCAL com tudo aplicado (o banco-modelo dos cenários).
-- Tudo numa transação desfeita no fim. Só dados inventados. A primeira parte volta o quadro ao do sql/285, guarda a relação, a etapa, o
-- valor, a previsão e a receita, aplica o sql/287 e compara.
-- Uso, na raiz do repositório: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/93_saiu_do_teste_sql287_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.d(n int) RETURNS text LANGUAGE sql AS $$ SELECT (rx_central_hoje() + n)::text $$;
CREATE FUNCTION pg_temp.k(p text) RETURNS crm_leads LANGUAGE sql AS $$ SELECT l FROM crm_leads l WHERE l.cliente_id = 'CLI-T287-' || p $$;
CREATE FUNCTION pg_temp.p(p text) RETURNS record LANGUAGE sql AS $$ SELECT x FROM rx_crm_pessoas((pg_temp.k(p)).id) x $$;
CREATE TEMP TABLE t_v (k text PRIMARY KEY, v text);
CREATE FUNCTION pg_temp.v(p text) RETURNS text LANGUAGE sql AS $$ SELECT v FROM t_v WHERE k = p $$;
CREATE FUNCTION pg_temp.c(p_acao text, p_dados jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_central_crm(p_acao, pg_temp.v('sessao'), p_dados, '10.0.0.1', 'iPad')->'resposta' $$;
CREATE FUNCTION pg_temp.foto() RETURNS text LANGUAGE sql AS $$
  SELECT jsonb_build_object('pessoas', (SELECT jsonb_agg(jsonb_build_array((x.l).codigo, x.relacao, x.etapa_codigo, x.motivo_codigo, x.perdido_em, x.valor, x.teste_fim) ORDER BY x.id) FROM rx_crm_pessoas() x),
    'previsao', rx_crm_receita(), 'receita', rx_receita_hoje(), 'taxa', (SELECT jsonb_agg(to_jsonb(r) ORDER BY r.mes, r.etapa) FROM crm_etapas_resultado r))::text $$;
CREATE FUNCTION pg_temp.col(p text) RETURNS text LANGUAGE sql AS $$ SELECT (pg_temp.k(p)).coluna $$;

DELETE FROM cadastro; DELETE FROM crm_leads; DELETE FROM pedidos_demonstracao; DELETE FROM mini_teste; DELETE FROM chat_pedidos; DELETE FROM leads_marcas; DELETE FROM maria_lead_eventos; DELETE FROM maria_saida; DELETE FROM maria_bloqueados; DELETE FROM saida_avisos;
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('tela_leads_crm', 'crm_maria', 'crm_procurados', 'editar_teste');
UPDATE central_config SET valor = 'cliente.cancelamento' WHERE chave = 'maria_eventos';
INSERT INTO central_sessoes (token_hash, expira_em) VALUES (rx_central_sha(repeat('a', 64)), now() + interval '1 day');
INSERT INTO t_v VALUES ('sessao', repeat('a', 64));

-- APAGOU: apagou hoje, só com a conta. VENCEU: o teste acabou há 6 dias, no ar. NAO: disse não antes de o teste acabar. CANC: a Central encerrou.
-- VELHO: o teste acabou há 40 dias (exclusão adiada). PAGOU: já foi cliente e saiu. CURSO: em teste. CONTA: ainda não conectou.
INSERT INTO cadastro (cliente_id, email, telefone, nome_exibicao, representante_nome, status, ativo, modalidade, plano, onboarding_status, data_aceite, data_golive, trial_fim, cancelar_em, instancia_evolution, aceite_whatsapp)
SELECT 'CLI-T287-' || x, lower(x) || '@clinica.test', '4890000287' || n, 'Clínica ' || x, 'Ana Inventada', st, 'NAO', md, '', ob, pg_temp.d(-45) || ' 10:00:00', gl, tf, ce, inst, 'SIM'
  FROM (VALUES ('APAGOU', 1, 'Teste encerrado', 'teste', '', '', pg_temp.d(0), '', ''), ('VENCEU', 2, 'Teste encerrado', 'teste', 'Concluido', pg_temp.d(-13), pg_temp.d(-6), '', 'i2'),
               ('NAO', 3, 'Teste encerrado', 'teste', 'Concluido', pg_temp.d(-13), pg_temp.d(-6), '', 'i3'), ('CANC', 4, 'Cancelado', 'teste', 'Concluido', pg_temp.d(-13), pg_temp.d(-5), pg_temp.d(-5), 'i4'),
               ('VELHO', 5, 'Teste encerrado', 'teste', 'Concluido', '', pg_temp.d(-40), '', 'i5'), ('PAGOU', 6, 'Cancelado', 'contratado', 'Concluido', pg_temp.d(-40), '', pg_temp.d(-3), 'i6'),
               ('CURSO', 7, 'Ativo', 'teste', 'Concluido', pg_temp.d(-2), pg_temp.d(5), '', 'i7'), ('CONTA', 8, 'Em teste', 'teste', '', '', '', '', '')) v(x, n, st, md, ob, gl, tf, ce, inst);
UPDATE cadastro SET cliente_desde = rx_central_hoje() - 35 WHERE cliente_id = 'CLI-T287-PAGOU';
UPDATE cadastro SET teste_encerrado_em = pg_temp.d(CASE cliente_id WHEN 'CLI-T287-APAGOU' THEN 0 WHEN 'CLI-T287-VELHO' THEN -39 ELSE -5 END) WHERE status = 'Teste encerrado';
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, expira_em, confirmado_em, caso, resultado) SELECT 'CLI-T287-APAGOU', 1, 'apagou@clinica.test', 'h287', now() + interval '1 day', GREATEST(now() - interval '1 hour', rx_central_hoje()::timestamp AT TIME ZONE 'America/Sao_Paulo'), 'teste', 'teste_encerrado';

-- ============================================================ 1) antes e depois
\i sql/285_quadro_dos_leads_e_clientes.sql
SELECT rx_crm_sincronizar();
UPDATE crm_leads SET perdido_em = now() - interval '12 days', motivo = 'nao_quis', conversou_em = now() - interval '12 days', pessoa_em = now() - interval '12 days' WHERE cliente_id = 'CLI-T287-NAO';
SELECT rx_crm_sincronizar();
INSERT INTO t_v SELECT 'antes', pg_temp.foto();
UPDATE maria_saida SET estado = 'entregue', corpo = NULL, fim_em = now() WHERE estado = 'pendente';
\i sql/287_quem_saiu_do_teste_e_lead.sql
\i sql/298_avisos_minimo.sql
SELECT pg_temp.ok(pg_temp.foto() = pg_temp.v('antes'), 'a relação, a etapa, o valor, a previsão, a receita e a taxa real não mudam');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok(pg_temp.foto() = pg_temp.v('antes'), 'nem na rodada seguinte');
SELECT pg_temp.ok(pg_temp.col('APAGOU') = 'saiu_teste' AND pg_temp.col('VENCEU') = 'saiu_teste' AND pg_temp.col('CANC') = 'saiu_teste', 'quem saiu sem pagar fica em Leads, na coluna Saiu do teste');
SELECT pg_temp.ok(pg_temp.col('NAO') = 'saiu_teste', 'quem disse não antes de o teste acabar também aparece');
SELECT pg_temp.ok(pg_temp.col('VELHO') = 'perdido' AND (pg_temp.k('VELHO')).quadro = 'leads', '30 dias sem resposta: Perdidos');
SELECT pg_temp.ok((pg_temp.k('PAGOU')).quadro = 'clientes' AND pg_temp.col('PAGOU') = 'saiu', 'quem já pagou segue em Clientes, Saíram');
SELECT pg_temp.ok(pg_temp.col('CURSO') = 'teste' AND pg_temp.col('CONTA') = 'conta', 'o teste em curso e a conta sem conectar não mudam');
SELECT pg_temp.ok((pg_temp.k('APAGOU')).temperatura = 'quente' AND (pg_temp.k('NAO')).temperatura = 'morno', 'quente no dia em que sai; morno para quem disse não');
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads WHERE dono = 'maria' AND acao IS NOT NULL OR saida_acao_id IS NOT NULL) = 0, 'quem já tinha saído muda de lugar sem ação da Maria');
SELECT pg_temp.ok((SELECT bool_and(acao = 'ligar' AND dono = 'jean' AND jean_motivo = 'saiu_do_teste') AND count(*) = 4 FROM crm_leads WHERE coluna = 'saiu_teste'), 'todo cartão da coluna tem passo e dono: o Jean');
SELECT pg_temp.ok((SELECT count(*) FROM rx_crm_lista() WHERE precisa_jean IS NOT NULL OR (espera AND coluna = 'saiu_teste')) = 0, 'sem encher o "Precisa de você"');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE estado = 'pendente' AND tipo <> 'crm.mudou') = 0 AND (SELECT count(*) FROM rx_saida_avisos()) = 0, 'e sem mensagem nem aviso');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_saida WHERE tipo = 'crm.mudou' AND estado = 'pendente' AND corpo #>> '{dados,retrato,saida,perguntar}' = 'true'), 'o retrato deles diz para não perguntar');

-- ============================================================ 2) a tela
SELECT pg_temp.ok((SELECT string_agg(x->>'codigo' || ' ' || (x->>'total'), ', ' ORDER BY o) FROM jsonb_array_elements(pg_temp.c('crm_quadro', '{"quadro": "leads"}') #> '{dados,colunas}') WITH ORDINALITY y(x, o))
  = 'chegou 0, contatado 0, conversa 0, proposta 0, conta 1, saiu_teste 4', 'o quadro de Leads com a coluna nova');
SELECT pg_temp.ok((SELECT k->'selos' = jsonb_build_array(jsonb_build_object('codigo', 'apagou_conta', 'em', rx_central_hoje(), 'ate_onde', 'conta')) FROM jsonb_array_elements(pg_temp.c('crm_quadro', '{"quadro": "leads"}') #> '{dados,colunas,5,cartoes}') k
  WHERE k->>'cliente_id' = 'CLI-T287-APAGOU'), 'o selo: o que houve, o dia e até onde chegou');
SELECT pg_temp.ok((SELECT k #>> '{selos,0,codigo}' = 'teste_acabou' AND k #>> '{selos,0,em}' = pg_temp.d(-6) AND k #>> '{selos,0,ate_onde}' = 'no_ar' FROM jsonb_array_elements(pg_temp.c('crm_quadro', '{"quadro": "leads"}') #> '{dados,colunas,5,cartoes}') k
  WHERE k->>'cliente_id' = 'CLI-T287-VENCEU'), 'o teste que acabou, com o último dia do teste');
SELECT pg_temp.ok(pg_temp.c('crm_lead', '{"cliente_id": "CLI-T287-APAGOU"}') #>> '{dados,atividades,0,o_que}' = 'apagou_conta', 'a ficha conta o que aconteceu');
SELECT pg_temp.ok(pg_temp.c('crm_lead', '{"cliente_id": "CLI-T287-VENCEU"}') #>> '{dados,apagar_em}' = pg_temp.d(9), 'e o dia em que os dados saem');
SELECT pg_temp.ok((pg_temp.c('crm_mover', jsonb_build_object('lead', (pg_temp.k('CONTA')).codigo, 'versao', (pg_temp.k('CONTA')).versao, 'coluna', 'saiu_teste')))->>'ok' = 'false', 'ninguém põe em Saiu do teste à mão');
SELECT pg_temp.c('crm_mover', jsonb_build_object('lead', (pg_temp.k('CANC')).codigo, 'versao', (pg_temp.k('CANC')).versao, 'coluna', 'conversa'));
SELECT pg_temp.ok(pg_temp.col('CANC') = 'conversa', 'o Jean move');
SELECT pg_temp.c('crm_perdido', jsonb_build_object('lead', (pg_temp.k('CANC')).codigo, 'versao', (pg_temp.k('CANC')).versao, 'motivo', 'preco'));
SELECT pg_temp.ok(pg_temp.col('CANC') = 'perdido', 'e marca como perdido');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((pg_temp.c('desfazer', jsonb_build_object('registro_id', (SELECT max(id) FROM central_registro WHERE evento = 'crm_mudou')))->>'ok')::boolean AND pg_temp.col('CANC') = 'conversa', 'o "Desfazer" vale depois da rodada');
SELECT pg_temp.c('crm_perdido', jsonb_build_object('lead', (pg_temp.k('CANC')).codigo, 'versao', (pg_temp.k('CANC')).versao, 'motivo', 'preco'));
SELECT pg_temp.c('crm_reabrir', jsonb_build_object('lead', (pg_temp.k('CANC')).codigo, 'versao', (pg_temp.k('CANC')).versao));
SELECT pg_temp.ok(pg_temp.col('CANC') <> 'perdido', 'e reabre');
SELECT pg_temp.c('crm_reabrir', jsonb_build_object('lead', (pg_temp.k('VELHO')).codigo, 'versao', (pg_temp.k('VELHO')).versao));
SELECT pg_temp.ok(pg_temp.col('VELHO') = 'saiu_teste', 'reaberto depois dos 30 dias, volta à vista');

-- ============================================================ 3) a saída nova: a ação, o evento e o aviso
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, expira_em, caso) VALUES ('CLI-T287-CONTA', 1, 'conta@clinica.test', 'h288', now() + interval '1 day', 'teste');
UPDATE cadastro SET status = 'Teste encerrado', trial_fim = pg_temp.d(0) WHERE cliente_id = 'CLI-T287-CONTA';
UPDATE conta_exclusoes SET confirmado_em = now(), resultado = 'teste_encerrado' WHERE cliente_id = 'CLI-T287-CONTA';
SELECT pg_temp.ok((SELECT corpo->'dados' @> '{"em_teste": true, "saida": "apagou_conta", "chegou_ate": "conta", "aceitou_whatsapp": true, "origem": "cadastro", "avisar_jean": true, "pode_perguntar": true}' AND corpo #>> '{dados,criou_em}' <> ''
  AND corpo #>> '{dados,lead}' = (pg_temp.k('CONTA')).codigo AND corpo->'dados' ? 'motivo_escolhido' FROM maria_saida WHERE tipo = 'cliente.cancelamento' AND ref_externa = 'CLI-T287-CONTA'), 'o evento leva até onde chegou, quando criou, a origem e o aceite');
SELECT pg_temp.ok((SELECT count(*) FROM rx_saida_avisos()) = 0, 'na fila há menos de 5 minutos: espera a Maria');
UPDATE maria_saida SET criado_em = now() - interval '6 minutes' WHERE ref_externa = 'CLI-T287-CONTA' AND tipo = 'cliente.cancelamento';
UPDATE conta_exclusoes SET confirmado_em = now() - interval '6 minutes' WHERE cliente_id = 'CLI-T287-CONTA';
SELECT pg_temp.ok((SELECT count(*) = 1 AND min(texto) LIKE '%Saiu do teste: Clínica CONTA%Apagou a conta%Só criou a conta%' AND min(texto) NOT LIKE '%não vai perguntar%' FROM rx_saida_avisos()), 'a entrega passou de 5 minutos: o aviso sai daqui, sem dizer o que a Maria vai fazer (sql/298)');
SELECT pg_temp.ok((SELECT estado = 'pendente' AND corpo #>> '{dados,avisar_jean}' = 'false' FROM maria_saida WHERE ref_externa = 'CLI-T287-CONTA' AND tipo = 'cliente.cancelamento'), 'e o evento atrasado chega sem mandar a Maria avisar de novo');
SELECT pg_temp.ok((SELECT count(*) FROM rx_saida_avisos()) = 0, 'uma vez só');
DELETE FROM saida_avisos WHERE cliente_id = 'CLI-T287-CONTA';
UPDATE maria_saida SET estado = 'erro', criado_em = now() - interval '5 minutes' WHERE ref_externa = 'CLI-T287-CONTA' AND tipo = 'cliente.cancelamento';
SELECT pg_temp.ok((SELECT count(*) FROM rx_saida_avisos()) = 1, 'a Maria recusou o evento: o aviso sai daqui');
SAVEPOINT passo; SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((l).dono = 'jean' AND (l).acao = 'ligar' AND rx_crm_retrato(l) #>> '{saida,perguntar}' = 'false', 'recusou: o passo é do Jean') FROM (SELECT pg_temp.k('CONTA') AS l) x;
ROLLBACK TO passo;
DELETE FROM saida_avisos WHERE cliente_id = 'CLI-T287-CONTA';
UPDATE maria_saida SET estado = 'entregue', corpo = NULL WHERE ref_externa = 'CLI-T287-CONTA' AND tipo = 'cliente.cancelamento';
SELECT rx_maria_jean_avisado(evento_id, false) FROM maria_saida WHERE ref_externa = 'CLI-T287-CONTA' AND tipo = 'cliente.cancelamento';
SELECT pg_temp.ok((SELECT count(*) FROM rx_saida_avisos()) = 1, 'entregue sem o jean_avisado: o aviso sai daqui, só guardado');
SELECT pg_temp.ok((SELECT por FROM saida_avisos WHERE cliente_id = 'CLI-T287-CONTA') = 'central', 'e fica escrito que é na Central');
SAVEPOINT passo; SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((l).dono = 'maria' AND (l).acao = 'voltar_a_falar' AND rx_crm_retrato(l) #>> '{saida,perguntar}' = 'true', 'recebeu, sem o jean_avisado: a Maria continua com o passo e pergunta') FROM (SELECT pg_temp.k('CONTA') AS l) x;
ROLLBACK TO passo;
DELETE FROM saida_avisos WHERE cliente_id = 'CLI-T287-CONTA';
SELECT rx_maria_jean_avisado(evento_id, true) FROM maria_saida WHERE ref_externa = 'CLI-T287-CONTA' AND tipo = 'cliente.cancelamento';
SELECT pg_temp.ok((SELECT count(*) FROM rx_saida_avisos()) = 0, 'com o jean_avisado: a Maria avisa, e nenhum e-mail sai daqui');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM saida_avisos WHERE cliente_id = 'CLI-T287-CONTA' AND por = 'maria'), 'e fica escrito que é ela');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((l).acao = 'voltar_a_falar' AND (l).dono = 'maria' AND (l).acao_em <= rx_central_hoje() + 1 AND rx_crm_retrato(l) #>> '{saida,perguntar}' = 'true' AND rx_crm_retrato(l) @> '{"relacao": "lead", "etapa_codigo": "perdido", "quadro": "leads", "coluna": "saiu_teste"}', 'a Maria pergunta na próxima janela dela, e o retrato diz') FROM (SELECT pg_temp.k('CONTA') AS l) x;
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads WHERE saida_acao_id IS NOT NULL) = 1, 'a segunda rodada não cria outra');
UPDATE crm_leads SET acao_id = nextval('crm_acao_seq'), acao = 'retorno' WHERE cliente_id = 'CLI-T287-CONTA';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok(rx_crm_retrato(pg_temp.k('CONTA')) #>> '{saida,perguntar}' = 'true', 'a Maria marcou outra ação: a pergunta continua valendo');
UPDATE crm_leads SET acao_id = saida_acao_id, acao = 'voltar_a_falar' WHERE cliente_id = 'CLI-T287-CONTA';
UPDATE crm_leads SET escreveu_em = clock_timestamp() + interval '1 second' WHERE cliente_id = 'CLI-T287-CONTA';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((l).acao IS NULL AND (l).coluna = 'saiu_teste' AND rx_crm_retrato(l) #>> '{saida,perguntar}' = 'false', 'perguntou uma vez: a ação sai e o cartão espera') FROM (SELECT pg_temp.k('CONTA') AS l) x;
UPDATE crm_leads SET conversou_em = clock_timestamp() + interval '2 seconds', pessoa_em = clock_timestamp() WHERE cliente_id = 'CLI-T287-CONTA';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok(pg_temp.col('CONTA') = 'conversa' AND rx_crm_retrato(pg_temp.k('CONTA')) @> '{"etapa_codigo": "perdido", "quadro": "leads", "coluna": "conversa", "dono": "maria"}', 'respondeu: Conversa, sozinho, e o retrato diz');

-- O e-mail foi na frente do evento: a Maria não pergunta, e o passo é do Jean. O envio em andamento não é mexido.
INSERT INTO cadastro (cliente_id, email, telefone, nome_exibicao, status, ativo, modalidade, data_aceite, data_golive, trial_fim, cancelar_em, instancia_evolution, aceite_whatsapp)
SELECT 'CLI-T287-' || x, lower(x) || '@clinica.test', '4890000289' || n, 'Clínica ' || x, st, 'SIM', md, pg_temp.d(-2) || ' 10:00:00', gl, tf, '', '', 'SIM'
  FROM (VALUES ('FILA', 1, 'Ativo', 'teste', pg_temp.d(-2), pg_temp.d(5)), ('SEMGO', 2, 'Ativo', 'contratado', '', ''), ('VOLTOU', 3, 'Ativo', 'teste', pg_temp.d(-2), pg_temp.d(5))) v(x, n, st, md, gl, tf);
SELECT rx_crm_sincronizar();
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, expira_em, caso) SELECT 'CLI-T287-' || x, 1, lower(x) || '@clinica.test', 'h-' || x, now() + interval '1 day', cs
  FROM (VALUES ('FILA', 'teste'), ('SEMGO', 'sem_golive'), ('VOLTOU', 'teste')) v(x, cs);
UPDATE cadastro SET status = 'Teste encerrado', ativo = 'NAO', trial_fim = pg_temp.d(0) WHERE cliente_id IN ('CLI-T287-FILA', 'CLI-T287-VOLTOU');
UPDATE cadastro SET cancelar_em = pg_temp.d(0), ativo = 'NAO' WHERE cliente_id = 'CLI-T287-SEMGO';
UPDATE conta_exclusoes SET confirmado_em = now(), resultado = 'x' WHERE cliente_id IN ('CLI-T287-FILA', 'CLI-T287-SEMGO', 'CLI-T287-VOLTOU');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT bool_and((pg_temp.k(x)).coluna = 'saiu_teste' AND (pg_temp.k(x)).acao = 'voltar_a_falar') FROM unnest(ARRAY['FILA', 'SEMGO', 'VOLTOU']) x), 'as três saíram, e a Maria ia perguntar');
SELECT pg_temp.ok((SELECT corpo->'dados' @> '{"em_teste": true, "saida": "apagou_conta", "avisar_jean": true}' FROM maria_saida WHERE ref_externa = 'CLI-T287-SEMGO' AND tipo = 'cliente.cancelamento'), 'contratou, não foi ao ar e nunca pagou: o evento vai como o do teste, e a Maria diz se avisa');
SELECT rx_maria_saida_resultado(evento_id, 202, true), rx_maria_jean_avisado(evento_id, true) FROM maria_saida WHERE ref_externa = 'CLI-T287-SEMGO' AND tipo = 'cliente.cancelamento';
SELECT pg_temp.ok((SELECT count(*) FROM rx_saida_avisos()) = 0, 'e a Maria avisa: nenhum e-mail');
SELECT pg_temp.ok((SELECT por FROM saida_avisos WHERE cliente_id = 'CLI-T287-SEMGO') = 'maria', 'e fica escrito que é ela, também aqui');
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test'), ('maria_eventos_chave', repeat('k', 40)) ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
UPDATE maria_saida SET proxima_em = now() + interval '1 hour' WHERE estado = 'pendente' AND NOT (ref_externa = 'CLI-T287-FILA' AND tipo = 'cliente.cancelamento');
UPDATE maria_saida SET criado_em = now() - interval '6 minutes' WHERE ref_externa IN ('CLI-T287-FILA', 'CLI-T287-VOLTOU') AND tipo = 'cliente.cancelamento';
UPDATE conta_exclusoes SET confirmado_em = now() - interval '6 minutes' WHERE cliente_id IN ('CLI-T287-FILA', 'CLI-T287-VOLTOU');
SELECT pg_temp.ok((SELECT count(*) FROM rx_maria_saida_lote(20)) = 1, 'o 44 pega o aviso para mandar');
SELECT pg_temp.ok((SELECT string_agg(cliente_id, ',') FROM rx_saida_avisos()) = 'CLI-T287-VOLTOU', 'o que está saindo agora espera a resposta; o outro, parado na fila, vai por e-mail');
SELECT pg_temp.ok((SELECT corpo #>> '{dados,avisar_jean}' FROM maria_saida WHERE ref_externa = 'CLI-T287-FILA' AND tipo = 'cliente.cancelamento') = 'true', 'e o conteúdo do que está saindo não muda');
SELECT rx_maria_saida_resultado(evento_id, 503, false) FROM maria_saida WHERE ref_externa = 'CLI-T287-FILA' AND tipo = 'cliente.cancelamento';
SELECT pg_temp.ok((SELECT string_agg(cliente_id, ',') FROM rx_saida_avisos()) = 'CLI-T287-FILA' AND (SELECT corpo #>> '{dados,avisar_jean}' FROM maria_saida WHERE ref_externa = 'CLI-T287-FILA' AND tipo = 'cliente.cancelamento') IS NOT NULL, 'o envio falhou: agora o e-mail sai');
SELECT pg_temp.ok((SELECT corpo #>> '{dados,avisar_jean}' FROM maria_saida WHERE ref_externa = 'CLI-T287-FILA' AND tipo = 'cliente.cancelamento') = 'false', 'e a nova tentativa vai sem o aviso');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((l).acao = 'ligar' AND (l).dono = 'jean' AND (l).jean_motivo = 'saiu_do_teste' AND (l).saida_acao_id IS NULL AND rx_crm_retrato(l) #>> '{saida,perguntar}' = 'false', 'o cartão passa ao Jean, e o retrato diz para não perguntar') FROM (SELECT pg_temp.k('FILA') AS l) x;
SELECT pg_temp.ok((pg_temp.k('SEMGO')).acao = 'voltar_a_falar', 'o que a Maria avisou segue com ela');

-- Apagou a conta e voltou ao teste pela Central.
SELECT pg_temp.ok((rx_central_cliente('teste_estender', '{"cliente_id": "CLI-T287-VOLTOU", "dias": 5, "motivo": "pediu mais dias", "combinado": "por mensagem de hoje", "confirmacao": "CONFIRMAR"}', (SELECT max(id) FROM central_sessoes), '10.0.0.1', 'iPad') #>> '{resposta,ok}')::boolean, 'o "Estender o teste" devolve a conta');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((l).quadro = 'clientes' AND (l).coluna = 'teste' AND (l).acao IS NULL AND (l).saida_codigo IS NULL AND rx_crm_retrato(l)->>'saida' IS NULL AND (l).etapa_codigo = 'teste', 'voltou: Em teste, sem a pergunta nem a saída no retrato') FROM (SELECT pg_temp.k('VOLTOU') AS l) x;
SELECT pg_temp.ok((SELECT anulado_em IS NOT NULL FROM conta_exclusoes WHERE cliente_id = 'CLI-T287-VOLTOU'), 'a exclusão de antes foi anulada');
UPDATE cadastro SET status = 'Teste encerrado', ativo = 'NAO', trial_fim = pg_temp.d(-1) WHERE cliente_id = 'CLI-T287-VOLTOU';
SELECT pg_temp.ok(rx_clinica_saida(c) @> jsonb_build_object('codigo', 'teste_acabou', 'em', pg_temp.d(-1)), 'o teste dela acabou depois: a saída leva a data nova') FROM cadastro c WHERE cliente_id = 'CLI-T287-VOLTOU';
SELECT pg_temp.ok((SELECT string_agg(cliente_id, ',') FROM rx_saida_avisos()) = 'CLI-T287-VOLTOU', 'e o Jean é avisado de novo');

-- Quem não pode ser procurado, a nossa e a "Clínica Teste".
INSERT INTO cadastro (cliente_id, email, telefone, nome_exibicao, status, ativo, modalidade, data_aceite, trial_fim, teste_encerrado_em, aceite_whatsapp, interna)
SELECT 'CLI-T287-' || x, lower(x) || '@clinica.test', '4890000288' || n, nm, 'Teste encerrado', 'NAO', 'teste', pg_temp.d(-9) || ' 10:00:00', pg_temp.d(-1), pg_temp.d(0), ac, it
  FROM (VALUES ('RECUSOU', 1, 'Clínica R', 'NAO', ''), ('PAROU', 2, 'Clínica P', 'SIM', ''), ('TESTE', 3, 'Clínica Teste', 'SIM', ''), ('INTERNA', 4, 'Clínica I', 'SIM', 'SIM'), ('ACABOU', 5, 'Clínica A', 'SIM', ''), ('SEMCAIXA', 6, 'Clínica S', '', '')) v(x, n, nm, ac, it);
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', 'CLI-T287-PAROU', 'pare');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT string_agg(cliente_id, ',' ORDER BY cliente_id) FROM crm_leads WHERE saida_acao_id IS NOT NULL AND cliente_id <> 'CLI-T287-SEMGO') IS NULL, 'com a maria_teste_acabou em NAO, o teste que acabou aparece sem a pergunta');
SELECT pg_temp.ok((SELECT bool_and(acao = 'ligar' AND dono = 'jean') FROM crm_leads WHERE coluna = 'saiu_teste' AND cliente_id <> 'CLI-T287-SEMGO'), 'e o passo é do Jean');
UPDATE crm_leads SET conversou_em = clock_timestamp() + interval '1 second' WHERE cliente_id = 'CLI-T287-SEMCAIXA';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((l).coluna = 'conversa' AND (l).dono = 'maria' AND (l).acao IS NULL, 'voltou a conversar: a Maria cuida de novo') FROM (SELECT pg_temp.k('SEMCAIXA') AS l) x;
UPDATE crm_leads SET dono = 'maria', jean_motivo = NULL, acao = NULL, acao_id = NULL, acao_em = NULL WHERE cliente_id = 'CLI-T287-ACABOU';
UPDATE central_config SET valor = 'SIM' WHERE chave = 'maria_teste_acabou';
UPDATE crm_leads SET saida_vista_em = NULL WHERE cliente_id LIKE 'CLI-T287-%' AND saida_codigo = 'teste_acabou' AND cliente_id NOT IN ('CLI-T287-NAO', 'CLI-T287-VENCEU', 'CLI-T287-VELHO', 'CLI-T287-VOLTOU');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT string_agg(cliente_id, ',' ORDER BY cliente_id) FROM crm_leads WHERE saida_acao_id IS NOT NULL AND cliente_id <> 'CLI-T287-SEMGO') = 'CLI-T287-ACABOU', 'com ela em SIM, só quem pode ser procurado ganha a pergunta');
UPDATE central_config SET valor = 'NAO' WHERE chave = 'maria_teste_acabou';
DELETE FROM maria_saida WHERE tipo = 'cliente.cancelamento' AND ocorrencia LIKE 'teste\_acabou-%';
SELECT pg_temp.ok(pg_temp.col('RECUSOU') = 'saiu_teste' AND pg_temp.col('PAROU') = 'saiu_teste' AND (pg_temp.k('INTERNA')).id IS NULL, 'os outros aparecem; a interna, não');
SELECT pg_temp.ok((SELECT string_agg(cliente_id, ',' ORDER BY cliente_id) FROM rx_saida_avisos()) = 'CLI-T287-ACABOU,CLI-T287-PAROU,CLI-T287-RECUSOU,CLI-T287-SEMCAIXA', 'o Jean é avisado do teste que acabou, menos da interna e da Clínica Teste');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_saida WHERE tipo = 'cliente.cancelamento' AND ref_externa = 'CLI-T287-ACABOU'), 'com a maria_teste_acabou em NAO, o teste que acabou não vai como cancelamento');

-- A Lista e o Quadro contam igual.
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT bool_and(aberto = (coluna <> 'perdido')) AND count(*) FILTER (WHERE coluna = 'saiu_teste' AND aberto) > 0 FROM rx_crm_lista() WHERE quadro = 'leads'), 'em Leads, aberto é o que não está em Perdidos');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(pg_temp.c('crm_leads', '{"visao": "perdidos"}') #> '{dados,leads}') x WHERE x->>'cliente_id' = 'CLI-T287-RECUSOU')
  AND EXISTS (SELECT 1 FROM jsonb_array_elements(pg_temp.c('crm_leads', '{"visao": "funil"}') #> '{dados,leads}') x WHERE x->>'cliente_id' = 'CLI-T287-RECUSOU'), 'a Lista mostra quem saiu do teste entre os abertos');

-- Voltou a conversar e pediu para apagar tudo: nunca vira contato, com ou sem uma rodada no meio.
UPDATE crm_leads SET conversou_em = clock_timestamp() + interval '1 minute', pessoa_em = clock_timestamp(), contato_em = clock_timestamp() WHERE cliente_id IN ('CLI-T287-FILA', 'CLI-T287-SEMGO');
SELECT rx_crm_sincronizar();
CREATE TEMP TABLE t_pediu AS SELECT id, telefone FROM crm_leads WHERE cliente_id IN ('CLI-T287-FILA', 'CLI-T287-SEMGO');
SELECT pg_temp.ok((SELECT count(*) FROM t_pediu) = 2 AND pg_temp.col('FILA') = 'conversa' AND pg_temp.col('SEMGO') = 'conversa', 'as duas voltaram a conversar');
INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado) SELECT x, 'exclusao_a_pedido', '{}', 'pediu para apagar', 'e-mail de hoje' FROM unnest(ARRAY['CLI-T287-FILA', 'CLI-T287-SEMGO']) x;
UPDATE cadastro SET status = 'Dados apagados' WHERE cliente_id = 'CLI-T287-FILA';
UPDATE cadastro SET status = 'Excluir agora' WHERE cliente_id = 'CLI-T287-SEMGO';
SELECT rx_crm_sincronizar();
UPDATE cadastro SET status = 'Dados apagados' WHERE cliente_id = 'CLI-T287-SEMGO';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM crm_leads l JOIN t_pediu t ON t.id = l.id) AND NOT EXISTS (SELECT 1 FROM crm_leads WHERE nome IN ('Clínica FILA', 'Clínica SEMGO') OR telefone LIKE '%4890000289%'), 'o lead sai nas duas ordens, sem virar contato');
DELETE FROM crm_saidas WHERE motivo = 'teste_encerrado';

-- ============================================================ 4) a conta que volta e o prazo dos dados
UPDATE cadastro SET status = 'Ativo', trial_fim = pg_temp.d(3), data_golive = pg_temp.d(-8) WHERE cliente_id = 'CLI-T287-ACABOU';
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok(pg_temp.col('ACABOU') = 'teste' AND (pg_temp.k('ACABOU')).acao IS NULL AND (pg_temp.k('ACABOU')).saida_vista_em IS NULL, 'o teste estendido volta a Clientes, sem a pergunta');
CREATE TEMP TABLE t_conta AS SELECT id FROM crm_leads WHERE cliente_id = 'CLI-T287-CONTA';
UPDATE cadastro SET status = 'Dados apagados' WHERE cliente_id IN ('CLI-T287-CONTA', 'CLI-T287-VENCEU', 'CLI-T287-APAGOU');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT l.cliente_id IS NULL AND l.da_maria AND l.telefone IS NOT NULL AND l.saida_codigo IS NULL AND l.coluna = 'conversa' FROM crm_leads l JOIN t_conta USING (id)), 'voltou a conversar: fica como contato da Maria, sem a conta');
SELECT pg_temp.ok((pg_temp.k('VENCEU')).id IS NULL AND (pg_temp.k('APAGOU')).id IS NULL AND (SELECT n FROM crm_saidas WHERE motivo = 'teste_encerrado' AND dia = rx_central_hoje()) = 2, 'os outros saem com os dados, e fica só a contagem');
SELECT pg_temp.ok((SELECT (x->>'n')::int >= 2 FROM jsonb_array_elements(pg_temp.c('crm_quadro', '{"quadro": "leads", "coluna": "perdido"}') #> '{dados,motivos}') x WHERE x->>'codigo' = 'teste_encerrado'), 'Perdidos conta por motivo');
UPDATE crm_leads SET contato_em = now() - interval '7 months', pessoa_em = now() - interval '7 months' WHERE id = (SELECT id FROM t_conta);
SELECT rx_crm_limpar();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM crm_leads JOIN t_conta USING (id)), '6 meses sem contato: sai');
ROLLBACK;
