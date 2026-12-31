-- Teste do sql/298 (DEC-520): o mínimo de avisos ao Jean. A rota de cada tipo, a chave aviso_negocio desligada (o caminho de
-- hoje) e ligada (o evento aviso.negocio, uma vez em 24 horas), a queda no e-mail em 10 minutos, o contato novo que não chegou
-- à Maria e o e-mail de emergência num só. Num banco LOCAL com todos os sql/ (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as clínicas e os textos são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/02_avisos_minimo_sql298_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.nl() RETURNS int LANGUAGE sql AS $$ SELECT count(*)::int FROM central_avisos WHERE lido_em IS NULL $$;
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
INSERT INTO cadastro (cliente_id, nome_exibicao, status, ativo, modalidade) VALUES ('CLI-701', 'Clínica <b>Inventada</b>', 'Ativo', 'SIM', 'contratado'), ('CLI-702', 'Clínica Dois', 'Ativo', 'SIM', 'contratado');
INSERT INTO cadastro (cliente_id, nome_exibicao, status, ativo, interna) VALUES ('CLI-703', 'Clínica de Teste Nossa', 'Ativo', 'SIM', 'SIM');

-- 1) a rota
SELECT pg_temp.ok(rx_aviso_rota('atraso_30_dias') = 'agora' AND rx_aviso_rota('calada_inativa') = 'agora' AND rx_aviso_rota('copia_banco') = 'emergencia'
  AND rx_aviso_rota('falha_nova') = 'tecnico' AND rx_aviso_rota('exclusao_amanha') = 'guardar', 'cada tipo na sua rota');
SELECT pg_temp.ok(rx_aviso_rota('tipo_que_ainda_nao_existe') = 'guardar' AND rx_aviso_rota(NULL) = 'guardar', 'o que ninguém classificou é guardar');
SELECT pg_temp.ok((SELECT bool_and(length(decidir) BETWEEN 1 AND 200 AND titulo <> '') FROM rx_aviso_tipos() WHERE rota IN ('agora', 'emergencia')), 'todo aviso que chama o Jean diz o que decidir, em até 200 letras');
SELECT pg_temp.ok((SELECT bool_and(aviso IN ('', 'atraso_30_dias', 'pagamento_diferente', 'pagamento_sem_dono', 'cobranca_falhou', 'whatsapp_sem_codigo', 'assistente_calada',
  'urgencia_nao_entregue', 'contrato_novo', 'central_tentativa', 'ia_parada',
  'pedido_agenda', 'pedido_assinatura', 'teste_quer_pagar')) FROM rx_aviso_tipos() WHERE rota = 'agora'), 'só os avisos do contrato com a Maria');
-- O sql/302 (DEC-525) ligou a chave: para ver o caminho dela desligada, este teste volta ao sql/298 e põe por cima as funções do sql/303 (DEC-526).
-- O WhatsApp que caiu e o pedido de saída, com a chave ligada, estão no 02_ligar_aviso_maria_sql302_teste.sql.
DELETE FROM central_config WHERE chave = 'aviso_negocio';
\i sql/298_avisos_minimo.sql
\i sql/303_sai_o_que_nao_e_usado_com_a_maria.sql
SELECT pg_temp.ok(rx_central_cfg('aviso_negocio') = 'NAO', 'a chave nasce desligada');

-- 2) desligada: o caminho de hoje
SELECT pg_temp.ok((SELECT rota = 'agora' AND aparelho AND email FROM rx_aviso_do_02('alertas', 'whatsapp_caiu', 'CLI-701', 'caiu', '')), 'desligada: o WhatsApp que caiu toca o aparelho e manda o e-mail');
SELECT pg_temp.ok((SELECT aparelho AND NOT email FROM rx_aviso_do_02('financeiro', 'valor_divergente', 'CLI-701', 'valor', '')), 'desligada: o do Financeiro toca o aparelho, como hoje');
SELECT pg_temp.ok((SELECT NOT aparelho AND NOT email FROM rx_aviso_do_02('alertas', 'whatsapp_voltou', 'CLI-701', 'voltou', '')), 'notícia boa não toca nem manda e-mail');
SELECT pg_temp.ok((SELECT NOT aparelho AND NOT email FROM rx_aviso_do_02('falhas', 'falha_nova', '', 'falha', '')), 'a falha técnica não toca nem manda e-mail');
SELECT pg_temp.ok((SELECT NOT aparelho AND NOT email FROM rx_aviso_do_02('entradas', 'central_mudanca', '', 'Central RXSync: preço', '')), 'o que o Jean faz na Central não toca');
SELECT pg_temp.ok((SELECT aparelho AND id IS NULL FROM rx_aviso_do_02('painel_chamado', 'precisa_de_voce', 'CLI-701', 'Precisa de você', '')), 'o "Precisa de você" toca a clínica e não entra na Central');
SELECT pg_temp.ok(pg_temp.nl() = 1, 'só o valor diferente ficou não lido (o WhatsApp voltou e fechou a queda)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_emergencia_lote()) AND NOT EXISTS (SELECT 1 FROM aviso_saida WHERE canal <> 'hoje'), 'desligada: o que passa pelo 02 não entra na fila do e-mail de emergência');
DELETE FROM aviso_saida;
SELECT rx_central_aviso_gravar('alertas', 'calada_inativa', 'CLI-701', 'Mensagem de paciente sem resposta', '');
SELECT pg_temp.ok((SELECT canal = 'email' AND situacao = 'mandar' FROM aviso_saida), 'desligada: o SQL que grava direto deixou de ser mudo');
SELECT pg_temp.ok((SELECT assunto = 'A assistente está parada, e chegou paciente' AND html LIKE '%Clínica &lt;b&gt;Inventada%' AND html NOT LIKE '%Mensagem de paciente%' FROM rx_emergencia_lote()), 'o e-mail diz a clínica e o que fazer, sem o texto do aviso');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_emergencia_lote()), 'não manda de novo antes de 10 minutos');
SELECT pg_temp.ok(rx_emergencia_mandado((SELECT array_agg(id) FROM aviso_saida), false) = 0, 'sem o id do Resend, continua por mandar');
UPDATE aviso_saida SET proxima_em = now();
SELECT pg_temp.ok((SELECT rx_emergencia_mandado(ids, true) FROM rx_emergencia_lote()) = 1, 'com o id do Resend, fecha');
SELECT pg_temp.ok((SELECT situacao FROM aviso_saida) = 'mandado', 'e não vai de novo');

-- 3) ligada: a Maria
UPDATE central_config SET valor = 'SIM' WHERE chave = 'aviso_negocio';
DELETE FROM central_avisos; DELETE FROM aviso_saida;
SELECT pg_temp.ok((SELECT aparelho AND email FROM rx_aviso_do_02('alertas', 'whatsapp_sem_codigo', 'CLI-701', 'código', '')), 'ligada sem o endereço da Maria: segue o caminho de hoje');
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.test'), ('maria_eventos_chave', repeat('k', 40)) ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
SELECT pg_temp.ok((SELECT NOT aparelho AND NOT email FROM rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-701', '30 dias', '')), 'ligada: nem aparelho nem e-mail');
SELECT pg_temp.ok((SELECT tipo = 'aviso.negocio' AND ref_externa = 'CLI-701' AND corpo->>'evento_id' = evento_id::text AND corpo->'dados' = jsonb_build_object('aviso', 'atraso_30_dias', 'clinica', 'CLI-701',
  'clinica_nome', 'Clínica <b>Inventada</b>', 'decidir', 'A clínica está há 30 dias sem pagar. Decida se encerra o contrato ou espera.') FROM maria_saida), 'o evento, pelo contrato');
SELECT pg_temp.ok((SELECT bool_and(k IN ('versao', 'evento_id', 'tipo', 'ocorrido_em', 'ref_externa', 'dados')) FROM maria_saida, jsonb_object_keys(corpo) k), 'só os campos do envelope que a Maria aceita');
SELECT rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-701', '30 dias de novo', '');
SELECT rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-702', '30 dias', '');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida) = 2, 'o mesmo aviso da mesma clínica não repete em 24 horas; o de outra clínica vai');
SELECT rx_aviso_do_02('financeiro', 'pagamento_nao_identificado', '', 'pagamento A', ''), rx_aviso_do_02('financeiro', 'pagamento_nao_identificado', '', 'pagamento B', '');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'pagamento_sem_dono' AND corpo#>>'{dados,clinica}' = '') = 2, 'dois pagamentos sem dono são dois avisos');
SELECT pg_temp.ok((SELECT bool_and(aviso <> '' OR evento <> '') FROM rx_aviso_tipos() WHERE rota = 'agora'), 'todo aviso "agora" tem caminho pela Maria');
SELECT rx_aviso_do_02('suporte', 'ajuda_agenda', 'CLI-701', 'ajuda', ''), rx_aviso_do_02('financeiro', 'pedido_assinatura', 'CLI-701', 'frase escrita pela clínica', ''), rx_aviso_do_02('financeiro', 'teste_quer_pagar', 'CLI-701', 'pagar', '');
SELECT pg_temp.ok((SELECT count(*) = 3 AND bool_and(ref_externa = 'CLI-701' AND corpo::text NOT LIKE '%frase escrita%') FROM maria_saida WHERE corpo#>>'{dados,aviso}' IN ('pedido_agenda', 'pedido_assinatura', 'teste_quer_pagar'))
  AND NOT EXISTS (SELECT 1 FROM aviso_saida WHERE canal = 'email'), 'os pedidos da clínica vão pela Maria, com o texto fixo, e não por e-mail');
SELECT rx_aviso_do_02('alertas', 'whatsapp_sem_codigo', 'CLI-703', 'código', '');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aviso_saida WHERE clinica = 'CLI-703'), 'a clínica de teste nossa fica só na Central');
UPDATE aviso_saida SET criado_em = criado_em - interval '25 hours' WHERE clinica = 'CLI-702';
SELECT rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-702', '30 dias, no outro dia', '');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-702') = 2, 'depois de 24 horas, vai de novo');

-- 4) a queda no e-mail
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
SELECT rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-701', '30 dias', ''), rx_aviso_do_02('financeiro', 'valor_divergente', 'CLI-701', 'valor', ''), rx_aviso_do_02('alertas', 'whatsapp_sem_codigo', 'CLI-701', 'código', '');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_emergencia_lote()), 'antes de 10 minutos, espera a Maria');
UPDATE maria_saida SET estado = 'entregue', corpo = NULL, fim_em = now() WHERE corpo#>>'{dados,aviso}' = 'atraso_30_dias';
UPDATE maria_saida SET estado = 'erro', corpo = NULL, fim_em = now() WHERE corpo#>>'{dados,aviso}' = 'pagamento_diferente';
SELECT pg_temp.ok((SELECT assunto = 'Pagamento com valor diferente' AND cardinality(ids) = 1 FROM rx_emergencia_lote()), 'a recusa da Maria cai no e-mail na hora');
SELECT pg_temp.ok((SELECT situacao FROM aviso_saida WHERE tipo = 'atraso_30_dias') = 'avisado', 'o que ela confirmou não vai por e-mail');
UPDATE aviso_saida SET criado_em = criado_em - interval '11 minutes' WHERE tipo = 'whatsapp_sem_codigo';
UPDATE central_avisos SET recebido_em = recebido_em - interval '11 minutes' WHERE tipo = 'whatsapp_sem_codigo';
SELECT pg_temp.ok((SELECT assunto = 'O código do WhatsApp não apareceu' FROM rx_emergencia_lote()), 'sem confirmação em 10 minutos, vai por e-mail');
SELECT pg_temp.ok((SELECT estado = 'venceu' AND corpo IS NULL FROM maria_saida WHERE evento_id = (SELECT evento_id FROM aviso_saida WHERE tipo = 'whatsapp_sem_codigo')), 'e o evento parado não chega horas depois');

-- 5) o que se resolveu antes de a Maria confirmar
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
SELECT rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-702', '30 dias', '');
UPDATE aviso_saida SET criado_em = criado_em - interval '11 minutes'; UPDATE central_avisos SET recebido_em = recebido_em - interval '11 minutes', lido_em = now();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_emergencia_lote()), 'lido antes: nada a avisar');
SELECT pg_temp.ok((SELECT situacao FROM aviso_saida) = 'fechado', 'e a linha fecha');
SELECT rx_aviso_do_02('financeiro', 'atraso_30_dias', 'CLI-702', '30 dias, de novo', '');
SELECT pg_temp.ok((SELECT count(*) FROM aviso_saida) = 2, 'o que fechou sem sair não conta nas 24 horas');
UPDATE aviso_saida SET criado_em = criado_em - interval '11 minutes' WHERE situacao = 'esperando'; UPDATE central_avisos SET recebido_em = recebido_em - interval '11 minutes' WHERE lido_em IS NULL;
SELECT pg_temp.ok((SELECT html LIKE '%CLI-702%' FROM rx_emergencia_lote()), 'com a Maria fora, ele vai por e-mail');

-- 5b) a cobrança que falha e a agenda que para
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
INSERT INTO central_falhas_estado (workflow, tipo) VALUES ('30 - Teste', 'ErroA'), ('31 - Teste', 'ErroB');
SELECT rx_aviso_do_02('falhas', 'falha_cobranca', '', 'falha', id::text) FROM central_falhas_estado WHERE tipo IN ('ErroA', 'ErroB');
SELECT rx_aviso_do_02('alertas', 'agenda_parada', 'CLI-701', 'parou', '');
SELECT pg_temp.ok((SELECT count(*) FILTER (WHERE corpo#>>'{dados,aviso}' = 'cobranca_falhou') = 2 AND count(*) FILTER (WHERE corpo#>>'{dados,aviso}' = 'assistente_calada') = 1 FROM maria_saida), 'duas falhas da cobrança e a agenda parada vão pela Maria');
SELECT rx_aviso_do_02('falhas', 'falha_voltou', '', 'voltou', id::text) FROM central_falhas_estado WHERE tipo = 'ErroA';
SELECT pg_temp.ok((SELECT count(*) FROM central_avisos WHERE lido_em IS NULL AND tipo = 'falha_cobranca') = 1, 'a que voltou a funcionar fecha o aviso dela');

-- 5b2) quem saiu do teste: só guardado, com a chave ligada e desligada
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
SELECT pg_temp.ok((SELECT NOT aparelho AND NOT email FROM rx_aviso_do_02('alertas', 'saiu_do_teste', 'CLI-701', 'Saiu do teste', '')), 'ligada: quem saiu do teste não toca nem manda e-mail');
UPDATE central_config SET valor = 'NAO' WHERE chave = 'aviso_negocio';
SELECT pg_temp.ok((SELECT NOT aparelho AND NOT email FROM rx_aviso_do_02('alertas', 'saiu_do_teste', 'CLI-701', 'Saiu do teste', '')), 'desligada: também não');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'aviso_negocio';
SELECT pg_temp.ok((SELECT count(*) = 2 AND bool_and(lido_em IS NOT NULL) FROM central_avisos) AND NOT EXISTS (SELECT 1 FROM aviso_saida) AND NOT EXISTS (SELECT 1 FROM maria_saida), 'fica guardado e lido na Central, sem aviso pela Maria nem na fila do e-mail');

-- 5b3) causas diferentes com o mesmo nome de aviso na mesma clínica, e a urgência por paciente
SELECT pg_temp.ok((SELECT count(*) = count(DISTINCT (aviso, decidir)) FROM rx_aviso_tipos() WHERE rota = 'agora'), 'cada causa tem o seu texto do que decidir');
CREATE FUNCTION pg_temp.causas() RETURNS void LANGUAGE sql AS $$
  SELECT rx_aviso_do_02('financeiro', 'cobranca_faltam_dados', 'CLI-701', 'falta', ''), rx_aviso_do_02('financeiro', 'cobranca_incompleta', 'CLI-701', 'metade', ''), rx_aviso_do_02('financeiro', 'cobranca_faltam_dados', 'CLI-701', 'falta de novo', '');
  SELECT rx_aviso_do_02('alertas', 'agenda_parada', 'CLI-701', 'parou', ''), rx_central_aviso_gravar('alertas', 'calada_inativa', 'CLI-701', 'x', ''), rx_central_aviso_gravar('alertas', 'calada_atribuida', 'CLI-701', 'x', '');
  SELECT rx_aviso_do_02('alertas', 'urgencia_nao_chegou', 'CLI-701', E'Aviso\nConversa: 41\n', ''), rx_aviso_do_02('alertas', 'urgencia_nao_chegou', 'CLI-701', E'Aviso\nConversa: 42\n', ''), rx_aviso_do_02('alertas', 'urgencia_nao_chegou', 'CLI-701', E'Aviso\nConversa: 41\n', '');
  SELECT rx_aviso_do_02('alertas', 'aviso_equipe_nao_chegou', 'CLI-701', E'Aviso\nConversa: 43\n', ''), rx_aviso_do_02('alertas', 'aviso_equipe_nao_chegou', 'CLI-701', E'Aviso\nConversa: 44\n', '');
$$;
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
SELECT pg_temp.causas();
CREATE FUNCTION pg_temp.q(p text) RETURNS int LANGUAGE sql AS $$ SELECT count(*)::int FROM aviso_saida WHERE tipo LIKE p $$;
SELECT pg_temp.ok(pg_temp.q('cobranca_faltam_dados') = 1 AND pg_temp.q('cobranca_incompleta') = 1, 'ligada: duas causas da cobrança são dois; a mesma repetida, um');
SELECT pg_temp.ok(pg_temp.q('agenda_parada') = 1 AND pg_temp.q('calada_%') = 2, 'ligada: a agenda parada não cala o paciente sem resposta, nem um motivo o outro');
SELECT pg_temp.ok(pg_temp.q('urgencia_nao_chegou') = 2 AND pg_temp.q('aviso_equipe_nao_chegou') = 1, 'ligada: dois pacientes urgentes são dois, o mesmo repetido é um, e dois recados comuns são um');
SELECT pg_temp.ok((SELECT count(*) = 8 AND count(DISTINCT (corpo#>>'{dados,aviso}', corpo#>>'{dados,decidir}')) = 8 AND bool_and(length(corpo#>>'{dados,decidir}') <= 200) FROM maria_saida), 'a Maria consegue separar os oito pelo aviso e pelo que decidir');
UPDATE maria_saida SET estado = 'erro';
SELECT pg_temp.ok((SELECT html LIKE '%Conversa 41.%' AND html LIKE '%Conversa 42.%' FROM rx_emergencia_lote()), 'na queda, o e-mail diz as duas conversas');
UPDATE central_config SET valor = 'NAO' WHERE chave = 'aviso_negocio';
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
SELECT pg_temp.causas();
SELECT pg_temp.ok(pg_temp.q('cobranca_%') = 2 AND pg_temp.q('agenda_parada') = 1 AND pg_temp.q('calada_%') = 2 AND pg_temp.q('urgencia_nao_chegou') = 2 AND pg_temp.q('aviso_equipe_nao_chegou') = 1, 'desligada: a mesma regra');
DELETE FROM aviso_saida;
SELECT pg_temp.ok((SELECT bool_and(aparelho AND email) FROM (SELECT (rx_aviso_do_02('alertas', 'whatsapp_caiu', 'CLI-702', 'caiu', '')).* UNION ALL SELECT (rx_aviso_do_02('alertas', 'whatsapp_caiu', 'CLI-702', 'caiu', '')).*) x), 'desligada: cada queda do WhatsApp chama, como antes');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'aviso_negocio';

-- 5c) a falha que fecha e reabre no mesmo dia: um aviso só, com a chave ligada e desligada
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida; DELETE FROM central_falhas_estado;
-- abre uma falha (número novo a cada vez) e avisa pelo 02; devolve se tocou
CREATE FUNCTION pg_temp.abre(p_wf text, p_erro text) RETURNS TABLE (id bigint, tocou boolean) LANGUAGE plpgsql AS $$
DECLARE f bigint; r record;
BEGIN
  UPDATE central_falhas_estado SET resolvida_em = now(), sucessos = 3 WHERE resolvida_em IS NULL AND workflow = p_wf AND tipo = p_erro;
  INSERT INTO central_falhas_estado (workflow, tipo) VALUES (p_wf, p_erro) RETURNING central_falhas_estado.id INTO f;
  SELECT * INTO r FROM rx_aviso_do_02('falhas', 'falha_cobranca', '', 'falha ' || f, f::text);
  id := r.id; tocou := r.aparelho OR r.email; RETURN NEXT;
END $$;
CREATE FUNCTION pg_temp.fecha() RETURNS void LANGUAGE sql AS $$ SELECT rx_aviso_do_02('falhas', 'falha_voltou', '', 'voltou', max(f.id)::text) FROM central_falhas_estado f $$;
-- ligada
SELECT pg_temp.abre('30 - Teste', 'ErroA'); SELECT pg_temp.fecha();
UPDATE maria_saida SET estado = 'entregue', fim_em = now();
SELECT * FROM rx_emergencia_lote();
SELECT pg_temp.abre('30 - Teste', 'ErroA'); SELECT pg_temp.fecha(); SELECT pg_temp.abre('30 - Teste', 'ErroA');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida) = 1, 'ligada: a falha que fecha e reabre chama uma vez só');
SELECT pg_temp.ok((SELECT lido_em IS NULL FROM central_avisos ORDER BY id DESC LIMIT 1), 'e continua não lida na Central');
SELECT pg_temp.abre('30 - Teste', 'ErroB'); SELECT pg_temp.abre('31 - Teste', 'ErroA');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida) = 3, 'ligada: outro tipo de erro e outro workflow são outros avisos');
UPDATE aviso_saida SET criado_em = criado_em - interval '25 hours';
SELECT pg_temp.abre('30 - Teste', 'ErroA');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida) = 4, 'ligada: depois de 24 horas, volta a chamar');
-- desligada
UPDATE central_config SET valor = 'NAO' WHERE chave = 'aviso_negocio';
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida; DELETE FROM central_falhas_estado;
CREATE TEMP TABLE ab AS SELECT * FROM pg_temp.abre('30 - Teste', 'ErroA');
SELECT pg_temp.ok((SELECT tocou FROM ab), 'desligada: a primeira vez toca e manda o e-mail');
SELECT pg_temp.ok((SELECT NOT tocou FROM pg_temp.abre('30 - Teste', 'ErroA')), 'com o primeiro envio saindo, a segunda não toca');
SELECT rx_aviso_do_02_saiu((SELECT id FROM ab), false);
UPDATE aviso_saida SET criado_em = criado_em - interval '3 minutes';
DELETE FROM ab; INSERT INTO ab SELECT * FROM pg_temp.abre('30 - Teste', 'ErroA');
SELECT pg_temp.ok((SELECT tocou FROM ab), 'o primeiro envio não saiu: a próxima vez chama');
SELECT pg_temp.ok(rx_aviso_do_02_saiu((SELECT id FROM ab), true) = 1, 'este saiu');
UPDATE aviso_saida SET criado_em = criado_em - interval '3 minutes';
SELECT pg_temp.fecha();
SELECT pg_temp.ok((SELECT NOT tocou FROM pg_temp.abre('30 - Teste', 'ErroA')), 'desligada: a falha que fecha e reabre não toca de novo');
SELECT pg_temp.ok((SELECT lido_em IS NULL FROM central_avisos ORDER BY id DESC LIMIT 1), 'e continua não lida na Central');
SELECT pg_temp.ok((SELECT tocou FROM pg_temp.abre('30 - Teste', 'ErroB')), 'desligada: outro tipo de erro toca');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_emergencia_lote()), 'nada disso vai para o e-mail de emergência');
UPDATE aviso_saida SET criado_em = criado_em - interval '25 hours';
SELECT pg_temp.ok((SELECT tocou FROM pg_temp.abre('30 - Teste', 'ErroA')), 'desligada: depois de 24 horas, volta a chamar');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'aviso_negocio';

-- 6) a emergência: um e-mail só, uma vez em 24 horas por grupo
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
SELECT rx_aviso_do_02('alertas', 'chat_fora', '', 'fora 1', ''), rx_aviso_do_02('sistema', 'aviso_maria', '', 'não chegou', ''), rx_aviso_do_02('alertas', 'copia_banco', '', 'atrasada', '');
SELECT rx_aviso_do_02('alertas', 'chat_fora', '', 'fora 2', '');
SELECT pg_temp.ok((SELECT count(*) FROM aviso_saida) = 2, 'o chat fora e o aviso à Maria são uma emergência só; a cópia é outra');
SELECT rx_aviso_do_02('vendas', 'chat_atrasado', '', 'dúvida de uma pessoa', '');
SELECT pg_temp.ok((SELECT assunto = 'RXSync: 3 avisos' AND cardinality(ids) = 3 AND html NOT LIKE '%dúvida de uma pessoa%' FROM rx_emergencia_lote()), 'o pedido do chat depois de um aviso à Maria vai, num e-mail só, sem texto de ninguém');
UPDATE aviso_saida SET situacao = 'mandado';
SELECT rx_aviso_do_02('vendas', 'chat_atrasado', '', 'dúvida de uma pessoa', ''), rx_aviso_do_02('vendas', 'chat_atrasado', '', 'dúvida de outra pessoa', '');
SELECT pg_temp.ok((SELECT assunto = 'Um pedido do chat não chegou à Maria' AND html LIKE '%(2)%' FROM rx_emergencia_lote()), 'cada pedido do chat vai, também o seguinte e o de texto igual');
SELECT rx_aviso_do_02('alertas', 'chat_teto', '', 'teto', ''), rx_aviso_do_02('vendas', 'pedido_demonstracao_nao_gravado', '', 'não guardado', ''), rx_aviso_do_02('vendas', 'pedido_demonstracao_nao_gravado', '', 'não guardado', ''), rx_aviso_do_02('alertas', 'mini_teste_teto', '', 'teto', '');
SELECT pg_temp.ok((SELECT count(*) FROM aviso_saida WHERE tipo = 'pedido_demonstracao_nao_gravado') = 2 AND NOT EXISTS (SELECT 1 FROM aviso_saida WHERE tipo = 'mini_teste_teto'), 'cada pedido não guardado vai, mesmo depois de um teto do site; o segundo teto, não');
SELECT rx_aviso_do_02('alertas', 'banco_fora', '', 'Cadastro', ''), rx_aviso_do_02('painel', 'banco_fora', '', 'Painel', '');
SELECT pg_temp.ok((SELECT count(*) FROM aviso_saida WHERE tipo = 'banco_fora') = 1, 'o banco que não respondeu vai uma vez por dia');
SELECT rx_aviso_do_02('alertas', 'aviso_teste', '', 'teste 1', ''), rx_aviso_do_02('alertas', 'aviso_teste', '', 'teste 2', '');
SELECT pg_temp.ok((SELECT count(*) FROM aviso_saida WHERE tipo = 'aviso_teste') = 2, 'o alerta de teste sai toda vez que o Jean pede');
SELECT rx_aviso_do_02('vendas', 'pedido_chat_equipe', '', 'pedido', '');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aviso_saida WHERE tipo = 'pedido_chat_equipe'), 'o pedido do chat com a Maria fora já tem o e-mail do 45');

-- 7) os leads
DELETE FROM central_avisos; DELETE FROM aviso_saida; DELETE FROM maria_saida;
SELECT pg_temp.ok(NOT (rx_lead_email_cota('pedido')->>'mandar')::boolean AND NOT (rx_lead_email_cota('aceite')->>'mandar')::boolean AND (rx_lead_email_cota('chat')->>'mandar')::boolean, 'com a Maria, o cadastro, o pedido e o teste não vão por e-mail; o chat com ela fora, sim');
INSERT INTO maria_saida (tipo, ref_externa, corpo, criado_em) VALUES ('ficha.iniciada', 'CLI-801', '{}', now() - interval '11 minutes'), ('ficha.concluida', 'CLI-801', '{}', now() - interval '11 minutes'),
  ('formulario.enviado', '9', '{}', now() - interval '11 minutes'), ('mini_teste.concluido', 'novo', '{}', now() - interval '5 minutes');
INSERT INTO maria_saida (tipo, ref_externa, estado, criado_em) VALUES ('formulario.enviado', '8', 'entregue', now() - interval '11 minutes');
SELECT pg_temp.ok((SELECT cardinality(ids) = 2 AND html LIKE '%Um contato novo não chegou à Maria (2)%' FROM rx_emergencia_lote()), 'o contato novo que não chegou a ela em 10 minutos vai por e-mail, um por pessoa');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_emergencia_lote()), 'uma vez só');
SELECT rx_aviso_do_02('sistema', 'aviso_maria', '', 'não chegou', '');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aviso_saida WHERE tipo = 'aviso_maria'), 'a mesma queda da Maria não gera outro e-mail');
DELETE FROM config_segredos WHERE nome = 'maria_url';
SELECT pg_temp.ok((rx_lead_email_cota('pedido')->>'mandar')::boolean, 'sem a Maria configurada, o pedido vai por e-mail, como antes');

-- 8) o que já estava guardado fica lido; nada é apagado
ALTER TABLE central_avisos DISABLE TRIGGER USER;
DELETE FROM central_avisos;
INSERT INTO central_avisos (categoria, tipo, cliente_id, texto) VALUES ('entradas', 'outro', '', 'Entrada na Central'), ('alertas', 'lembrete_nao_saiu', 'CLI-701', 'x'), ('financeiro', 'atraso_30_dias', 'CLI-701', 'x');
ALTER TABLE central_avisos ENABLE TRIGGER USER;
\i sql/298_avisos_minimo.sql
SELECT pg_temp.ok(pg_temp.nl() = 1 AND (SELECT count(*) FROM central_avisos) = 3, 'só o que pede o Jean continua não lido');
SELECT pg_temp.ok(rx_central_cfg('aviso_negocio') = 'SIM', 'rodar de novo não desliga a chave');
ROLLBACK;
