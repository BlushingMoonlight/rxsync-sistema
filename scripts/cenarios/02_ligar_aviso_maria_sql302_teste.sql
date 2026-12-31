-- Teste do sql/302 (DEC-525): a chave aviso_negocio liga, sem rajada do que já estava aberto. Num banco LOCAL com todos os sql/ (o banco-modelo
-- dos cenários serve). Tudo roda numa transação desfeita no fim; as clínicas e os textos são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/02_ligar_aviso_maria_sql302_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
SELECT pg_temp.ok(rx_central_cfg('aviso_negocio') = 'SIM', 'o banco com todos os sql/ tem a chave ligada');
SELECT pg_temp.ok(NOT rx_aviso_pela_maria(), 'sem o endereço e a chave da Maria, vale como desligada');

-- Antes: a chave desligada, a Maria configurada, e um aviso aberto de cada tipo "agora" (pelo 02 e pelo SQL direto).
UPDATE central_config SET valor = 'NAO' WHERE chave = 'aviso_negocio';
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test'), ('maria_eventos_chave', repeat('k', 40)) ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
INSERT INTO cadastro (cliente_id, nome_exibicao, status, ativo, modalidade) VALUES ('CLI-721', 'Clínica Inventada', 'Ativo', 'SIM', 'contratado'), ('CLI-722', 'Clínica Dois', 'Ativo', 'SIM', 'contratado');
INSERT INTO cadastro (cliente_id, nome_exibicao, status, ativo, interna) VALUES ('CLI-723', 'Clínica de Teste Nossa', 'Ativo', 'SIM', 'SIM');
SELECT rx_aviso_do_02('alertas', t.tipo, 'CLI-721', 'antigo', '') FROM rx_aviso_tipos() t WHERE t.rota = 'agora';
SELECT rx_central_aviso_gravar('alertas', 'calada_inativa', 'CLI-722', 'antigo, gravado direto', '');
-- O da valor_divergente já saiu pelo 02; o do código do WhatsApp não saiu, e já faz mais de 2 minutos.
UPDATE aviso_saida SET situacao = 'mandado', fim_em = now() WHERE tipo = 'valor_divergente';
UPDATE aviso_saida SET criado_em = criado_em - interval '3 minutes' WHERE canal = 'hoje';
CREATE TEMP TABLE antes AS SELECT count(*) AS avisos, count(*) FILTER (WHERE lido_em IS NULL) AS abertos, (SELECT count(*) FROM aviso_saida) AS saidas FROM central_avisos;
SELECT pg_temp.ok((SELECT abertos > 20 FROM antes), 'há avisos antigos abertos');

\i sql/302_ligar_o_aviso_pela_maria.sql
\i sql/303_sai_o_que_nao_e_usado_com_a_maria.sql
SELECT pg_temp.ok(rx_aviso_pela_maria(), 'ligou');
SELECT pg_temp.ok((SELECT a.avisos = count(*) AND a.abertos = count(*) FILTER (WHERE c.lido_em IS NULL) FROM antes a, central_avisos c GROUP BY a.avisos, a.abertos)
  AND (SELECT saidas FROM antes) = (SELECT count(*) FROM aviso_saida), 'nada foi lido, apagado nem posto para sair');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_maria_saida_lote(100) WHERE tipo = 'aviso.negocio'), 'nenhum aviso antigo vai à Maria');
SELECT pg_temp.ok((SELECT cardinality(ids) = 1 AND html LIKE '%CLI-722%' FROM rx_emergencia_lote()), 'só o e-mail que já estava na fila sai, uma vez');
UPDATE aviso_saida SET situacao = 'mandado' WHERE situacao = 'mandar';
UPDATE aviso_saida SET criado_em = criado_em - interval '11 minutes'; UPDATE central_avisos SET recebido_em = recebido_em - interval '11 minutes';
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_emergencia_lote()), 'e, 10 minutos depois, nenhum aviso antigo vira e-mail');

-- O que nasce depois: o que já tinha saído hoje não repete; o que não saiu e o novo vão à Maria, sem aparelho nem e-mail.
SELECT pg_temp.ok((SELECT NOT aparelho AND NOT email FROM rx_aviso_do_02('financeiro', 'valor_divergente', 'CLI-721', 'de novo', '')), 'ligada: nem aparelho nem e-mail do 02');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_saida WHERE tipo = 'aviso.negocio'), 'o que saiu antes de ligar não repete em 24 horas');
SELECT pg_temp.ok((SELECT NOT aparelho AND NOT email FROM rx_aviso_do_02('alertas', 'whatsapp_sem_codigo', 'CLI-721', 'de novo', '')), 'o do código do WhatsApp também não toca');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE tipo = 'aviso.negocio') = 1, 'e, como não tinha saído, vai à Maria');
SELECT rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-722', 'novo', ''), rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-722', 'repetido', '');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE tipo = 'aviso.negocio' AND ref_externa = 'CLI-722') = 1, 'o novo vai uma vez');
SELECT rx_aviso_do_02('alertas', t.tipo, 'CLI-723', 'da clínica nossa', '') FROM rx_aviso_tipos() t WHERE t.rota = 'agora';
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aviso_saida WHERE clinica = 'CLI-723') AND NOT EXISTS (SELECT 1 FROM maria_saida WHERE ref_externa = 'CLI-723'), 'a clínica de teste nossa não gera aviso');

-- O que tem evento próprio: chama pelo 02, mesmo com o 202 da Maria, e nada fica dado como avisado por ela.
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
INSERT INTO maria_saida (tipo, ref_externa, corpo) VALUES ('whatsapp.caiu', 'CLI-722', '{}'), ('cliente.cancelamento', 'CLI-722', '{}');
SELECT rx_maria_saida_resultado(evento_id, 202, true) FROM maria_saida;
SELECT pg_temp.ok((SELECT aparelho AND email FROM rx_aviso_do_02('alertas', 'whatsapp_caiu', 'CLI-722', 'caiu', '')), 'ligada: o WhatsApp que caiu toca o aparelho e manda o e-mail');
SELECT pg_temp.ok((SELECT aparelho AND email FROM rx_aviso_do_02('alertas', 'whatsapp_caiu', 'CLI-722', 'caiu de novo', '')), 'e cada queda chama, como antes');
SELECT pg_temp.ok((SELECT aparelho AND NOT email FROM rx_aviso_do_02('clientes', 'pedido_cancelamento', 'CLI-722', 'quer sair', '')), 'ligada: o pedido de saída, em Clientes, toca o aparelho, como antes');
SELECT pg_temp.ok((SELECT aparelho AND email FROM rx_aviso_do_02('alertas', 'pedido_cancelamento', 'CLI-722', 'quer sair', '')), 'e, se vier em Alertas, manda também o e-mail');
UPDATE central_avisos SET recebido_em = recebido_em - interval '11 minutes';
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_emergencia_lote()), 'sem repetir no e-mail de emergência');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aviso_saida) AND (SELECT count(*) = 2 AND bool_and(estado = 'entregue') FROM maria_saida), 'nada dado como avisado pela Maria, e o evento próprio dela como estava');
SELECT pg_temp.ok((SELECT bool_and(lido_em IS NULL) FROM (SELECT DISTINCT ON (tipo) lido_em FROM central_avisos ORDER BY tipo, id DESC) x), 'e os dois não lidos na Central');
SELECT pg_temp.ok((SELECT bool_and(NOT d.aparelho AND NOT d.email) FROM (VALUES ('whatsapp_caiu'), ('pedido_cancelamento')) v(t), rx_aviso_do_02('alertas', v.t, 'CLI-723', 'da clínica nossa', '') d), 'a clínica de teste nossa não chama por eles');
SELECT rx_central_aviso_gravar('clientes', 'pedido_cancelamento', 'CLI-721', 'gravado direto', '');
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(canal = 'email' AND situacao = 'mandar') FROM aviso_saida), 'o gravado direto, sem o 02, vai uma vez pelo e-mail de emergência');
CREATE TEMP TABLE so_maria AS SELECT t.tipo, d.aparelho, d.email FROM rx_aviso_tipos() t, rx_aviso_do_02('alertas', t.tipo, 'CLI-722', 'x', '') d WHERE t.rota = 'agora' AND t.evento = '';
SELECT pg_temp.ok((SELECT count(*) = 28 AND bool_and(NOT aparelho AND NOT email) FROM so_maria) AND (SELECT count(*) FROM maria_saida WHERE tipo = 'aviso.negocio') = 28
  AND (SELECT count(*) FROM aviso_saida WHERE canal = 'maria') = 28 AND NOT EXISTS (SELECT 1 FROM aviso_saida WHERE canal = 'evento'), 'os outros 28 vão só pela Maria');

-- O corpo cabe no que a Maria confere (a ml.aviso_do_negocio_invalido e o envelope dela, contrato 1.7.0).
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
UPDATE cadastro SET nome_exibicao = repeat('N', 200) WHERE cliente_id = 'CLI-721';
SELECT rx_aviso_do_02('alertas', t.tipo, x.c, E'Texto\nConversa: 41\n', '') FROM rx_aviso_tipos() t, (VALUES ('CLI-721'), ('')) x(c) WHERE t.rota = 'agora';
SELECT pg_temp.ok((SELECT count(*) = (SELECT 2 * count(*) FROM rx_aviso_tipos() WHERE rota = 'agora' AND aviso <> '') AND bool_and(
    corpo->'versao' = '1' AND corpo->>'ref_externa' ~ '^[A-Za-z0-9_.:-]{1,60}$' AND corpo->>'ocorrido_em' ~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}-03:00$'
    AND corpo#>>'{dados,aviso}' IN ('atraso_30_dias', 'pagamento_diferente', 'pagamento_sem_dono', 'cobranca_falhou', 'whatsapp_sem_codigo', 'assistente_calada', 'urgencia_nao_entregue',
      'contrato_novo', 'central_tentativa', 'ia_parada', 'pedido_agenda', 'pedido_assinatura', 'teste_quer_pagar')
    AND corpo#>>'{dados,clinica}' ~ '^[A-Za-z0-9_.:-]{0,60}$' AND length(corpo#>>'{dados,clinica_nome}') <= 120 AND length(corpo#>>'{dados,decidir}') BETWEEN 1 AND 200)
  FROM maria_saida WHERE tipo = 'aviso.negocio'), 'todo tipo cai num dos treze avisos dela, nos tamanhos dela');

-- A recusa e a falta de resposta não perdem o aviso.
CREATE FUNCTION pg_temp.volta(p_codigo int, p_minutos int) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
  PERFORM rx_aviso_do_02('financeiro', 'valor_divergente', 'CLI-722', 'x', '');
  PERFORM rx_maria_saida_resultado(evento_id, p_codigo, false) FROM rx_maria_saida_lote(1);
  UPDATE aviso_saida SET criado_em = criado_em - make_interval(mins => p_minutos); UPDATE central_avisos SET recebido_em = recebido_em - make_interval(mins => p_minutos);
  RETURN EXISTS (SELECT 1 FROM rx_emergencia_lote());
END $$;
SELECT pg_temp.ok(pg_temp.volta(400, 0) AND pg_temp.volta(409, 0), '400 e 409: o e-mail de emergência na hora');
SELECT pg_temp.ok((SELECT bool_and(NOT pg_temp.volta(c, 0) AND pg_temp.volta(c, 11)) FROM unnest(ARRAY[401, 403, 429, 500, 0]) c), '401, 403, 429, 500 e sem resposta: tenta de novo e, em 10 minutos, o e-mail');

\i sql/302_ligar_o_aviso_pela_maria.sql
\i sql/303_sai_o_que_nao_e_usado_com_a_maria.sql
SELECT pg_temp.ok(rx_central_cfg('aviso_negocio') = 'SIM', 'pode rodar de novo');
ROLLBACK;
