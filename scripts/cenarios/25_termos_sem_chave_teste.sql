-- Teste do sql/142 (DEC-290): os Termos sem chave na Central, num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim. Só clínicas inventadas.
-- Confere:
--   1) a versão publicada mais nova (termos_versoes, a data do documento) vale na contratação nova, na hora, e a página
--      antiga recebe "Os Termos mudaram"; a conta criada na versão nova não fica pendente nem recebe aviso;
--   2) quem já é cliente sem aviso continua na versão anterior (faixa sem data, sem aceite tácito); com o aviso há 29
--      ou 30 dias, ainda na anterior (faixa com a data do aviso; o vale_em é a data do e-mail, e a versão nova vale a
--      partir do dia seguinte); com o aviso há 31 dias, na nova (aceite tácito gravado); as versões que a senha nova e
--      o Asaas aceitam são as da clínica (a que ela aceitou e as mais novas, ou só a mais nova);
--   3) o aceite antecipado pela faixa: não fica pendente e não recebe aviso;
--   4) o envio: só das 8h às 20h; só clínicas com conta (sem Cancelado, Dados apagados nem quem nunca aceitou); o
--      e-mail com a data de hoje mais 30, o link e as mudanças das versões do meio só para quem está antes delas;
--      limite por rodada, o resto na seguinte;
--   5) idempotência: a reserva não deixa duas rodadas mandarem ao mesmo tempo (duas reservas seguidas; a trava de
--      transação e a condição da reserva no corpo da função); a data que entra na chave do Resend, a mesma na nova tentativa do dia; enviado uma
--      vez, nunca de novo;
--   6) a falha: sem o id do Resend, não conta como avisada, tenta de novo depois e avisa a equipe na terceira;
--   7) o aviso à mão (Q-TSC-1): só para as clínicas da lista, grava o dia e os 30 dias, sem mexer no aviso que já saiu;
--   8) a Central sem as chaves: nem as linhas, nem as funções, nem os gatilhos; as datas de troca e os aceites ficam;
--   9) quem recebe (Q-TSC-2): as situações de contrato da lista, sem a clínica interna nem o Teste encerrado; a clínica sem e-mail válido vira
--      um aviso ao Jean, uma vez, só com o código e o motivo; corrigido o e-mail, o aviso sai;
--  10) as datas de troca já gravadas (v11_ligada_em e v12_ligada_em) viram avisos manuais (o sql/142 roda de novo);
--  11) a anonimização dos 5 anos leva o e-mail do aviso; a senha nova do painel segue a regra da clínica;
--  12) as mudanças da v10, da v11 e da v12 no e-mail, como no topo dos Termos v12.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/25_termos_sem_chave_teste.sql
BEGIN;
SET client_min_messages = notice;
-- O ajuste do sql/284 (DEC-501) nasce desligado; este teste confere o envio automático com ele ligado.
UPDATE central_config SET valor = 'SIM' WHERE chave = 'termos_aviso_automatico';
\i scripts/cenarios/04_central_dados.sql

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
-- Hoje às 10h, 7h e 21h em Brasília (dentro e fora da janela do envio).
CREATE FUNCTION pg_temp.as_(h int) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT ((now() AT TIME ZONE 'America/Sao_Paulo')::date + make_time(h, 0, 0)) AT TIME ZONE 'America/Sao_Paulo' $$;
CREATE FUNCTION pg_temp.hoje() RETURNS date LANGUAGE sql AS $$ SELECT (now() AT TIME ZONE 'America/Sao_Paulo')::date $$;

-- Uma versão inventada, publicada hoje, para o teste não depender da data em que roda: a 2099-01-v99 é a mais nova.
INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2099-01-v98', pg_temp.hoje() - 3, '[{"titulo": "", "texto": "mudança inventada da v98."}]', ''),
  ('2099-01-v99', pg_temp.hoje(), '[{"titulo": "Item inventado:", "texto": "mudança inventada da v99."}]', 'Nada muda no seu plano, no valor nem na cobrança.'),
  ('2099-02-v100', pg_temp.hoje() + 5, '[]', '');
-- O aviso de uma versão sai a partir do dia seguinte ao registro (ou à última mudança) dela (sql/168, DEC-321): as versões
-- inventadas contam como registradas ontem.
UPDATE termos_versoes SET mudou_em = now() - interval '1 day' WHERE versao LIKE '2099-%';
-- As clínicas do teste; as do banco-modelo ficam fora da conta (sem aceite, sem conta).
UPDATE cadastro SET status = 'Dados apagados' WHERE cliente_id NOT LIKE 'CLI-TSC-%';
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos) VALUES
  ('CLI-TSC-SEM', 'sem@clinica-tsc.test', 'Clínica Sem Aviso', 'Ativo', 'SIM', 'contratado', '2099-01-v98'),
  ('CLI-TSC-29', 'd29@clinica-tsc.test', 'Clínica 29', 'Ativo', 'SIM', 'contratado', '2026-10-v7'),
  ('CLI-TSC-30', 'd30@clinica-tsc.test', 'Clínica 30', 'Ativo', 'SIM', 'contratado', '2026-10-v7'),
  ('CLI-TSC-31', 'd31@clinica-tsc.test', 'Clínica 31', 'Ativo', 'SIM', 'contratado', '2026-10-v7'),
  ('CLI-TSC-ANT', 'ant@clinica-tsc.test', 'Clínica Antecipada', 'Ativo', 'SIM', 'contratado', '2099-01-v98'),
  ('CLI-TSC-V7', 'v7@clinica-tsc.test', 'Clínica V7', 'Ativo', 'SIM', 'contratado', '2026-10-v7'),
  ('CLI-TSC-CAN', 'can@clinica-tsc.test', 'Clínica Cancelada', 'Cancelado', 'NAO', 'contratado', '2026-10-v7'),
  ('CLI-TSC-APG', 'apg@clinica-tsc.test', 'Clínica Apagada', 'Dados apagados', 'NAO', 'contratado', '2026-10-v7'),
  ('CLI-TSC-NUN', 'nun@clinica-tsc.test', 'Clínica Sem Aceite', 'Ativo', 'SIM', 'teste', ''),
  ('CLI-TSC-FAL', 'fal@clinica-tsc.test', 'Clínica Falha', 'Ativo', 'SIM', 'contratado', '2099-01-v98');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent) VALUES
  ('CLI-TSC-SEM', 'termos', '2099-01-v98', 'contratacao', '10.0.0.1', 'teste'),
  ('CLI-TSC-ANT', 'termos', '2099-01-v98', 'contratacao', '10.0.0.1', 'teste');
-- Os avisos de 29 e de 30 dias atrás (o vale_em é o dia do envio mais 30, como o 25 grava).
INSERT INTO termos_avisos (cliente_id, versao, email, enviado_em, vale_em, resend_id) VALUES
  ('CLI-TSC-29', '2099-01-v99', 'd29@clinica-tsc.test', now() - interval '29 days', pg_temp.hoje() - 29 + 30, 'resend-29'),
  ('CLI-TSC-30', '2099-01-v99', 'd30@clinica-tsc.test', now() - interval '30 days', pg_temp.hoje() - 30 + 30, 'resend-30'),
  ('CLI-TSC-31', '2099-01-v99', 'd31@clinica-tsc.test', now() - interval '31 days', pg_temp.hoje() - 31 + 30, 'resend-31');

-- 1) a versão mais nova e a contratação nova
SELECT pg_temp.ok((rx_termos_atual()).versao = '2099-01-v99', 'a versão atual é a publicada mais nova (a de data futura ainda não vale)');
SELECT pg_temp.ok(rx_termos_vigente()->>'versao' = '2099-01-v99' AND rx_termos_vigente()->'aceitas_contrato' = '["2099-01-v99"]', 'a contratação nova só aceita a versão mais nova, na hora');
SELECT pg_temp.ok(rx_termos_vigente()->'recusadas_contrato' @> '["2026-12-v12", "2099-01-v98"]' AND NOT rx_termos_vigente()->'recusadas_contrato' @> '["2099-01-v99"]', 'as outras versões são recusadas no contrato novo');
SELECT pg_temp.ok(rx_termos_vigente() ?& ARRAY['versao', 'aceitas', 'aceitas_contrato', 'recusadas_contrato', 'novas', 'clientes_desde', 'clientes_desde_texto', 'troca'], 'a rx_termos_vigente tem o mesmo formato de antes');
SELECT pg_temp.ok(rx_termos_vigente()->'aceitas' = '["2099-01-v99"]', 'a regra geral (contrato novo) aceita só a mais nova; quem já é cliente segue a regra da clínica');
SELECT pg_temp.ok((rx_conta_pedir(jsonb_build_object('nome', 'Pessoa Inventada TSC', 'email', 'nova@clinica-tsc.test', 'whatsapp', '41955550901',
  'aceite', true, 'versao_termos', '2099-01-v98', 'versao_politica', '2026-12-v30'), '9.9.9.1', 'teste')->'resposta'->>'termos_mudaram')::boolean,
  'a página antiga (com a versão anterior) recebe "Os Termos mudaram"');
CREATE TEMP TABLE t_conta AS SELECT rx_conta_pedir(jsonb_build_object('nome', 'Pessoa Inventada TSC', 'email', 'nova@clinica-tsc.test',
  'whatsapp', '41955550901', 'aceite', true, 'versao_termos', '2099-01-v99', 'versao_politica', '2026-12-v30'), '9.9.9.1', 'teste') AS r;
UPDATE conta_codigos SET codigo_hash = crypt('909090', gen_salt('bf', 4)) WHERE id = (SELECT (r->>'codigo_id')::bigint FROM t_conta);
CREATE TEMP TABLE t_conf AS SELECT rx_conta_confirmar(jsonb_build_object('email', 'nova@clinica-tsc.test', 'codigo', '909090'), '9.9.9.1', 'teste') AS r;
CREATE TEMP TABLE t_cli AS SELECT r->'resposta'->>'cliente_id' AS c FROM t_conf;
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM aceites_documentos a, t_cli WHERE a.cliente_id = t_cli.c AND a.documento = 'termos' AND a.versao = '2099-01-v99'), 'a conta nova aceita a versão mais nova na hora');
SELECT pg_temp.ok((rx_painel_termos((SELECT c FROM t_cli), '9.9.9.1', 'teste')->>'pendente')::boolean IS FALSE, 'a conta nova não fica pendente');

-- 2) quem já é cliente
SELECT pg_temp.ok(NOT (rx_termos_vigente_clinica('CLI-TSC-SEM')->>'valendo')::boolean AND rx_termos_vigente_clinica('CLI-TSC-SEM')->'aceitas' = '["2099-01-v98", "2099-01-v99"]', 'sem aviso: continua na versão anterior; aceita a dela e a mais nova (não as mais antigas nem a futura)');
SELECT pg_temp.ok(rx_termos_vigente_clinica('CLI-TSC-NUN')->'aceitas' = '["2099-01-v99"]', 'a conta sem aceite nenhum (contrato novo) aceita só a mais nova');
CREATE TEMP TABLE t_sem AS SELECT rx_painel_termos('CLI-TSC-SEM', '10.0.0.1', 'teste') AS r;
SELECT pg_temp.ok((SELECT (r->>'pendente')::boolean AND r->>'clientes_desde_texto' IS NULL AND r->>'versao' = '2099-01-v99' FROM t_sem), 'sem aviso: a faixa aparece, sem data, para o aceite antecipado');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-TSC-SEM' AND versao = '2099-01-v99'), 'sem aviso: nada de aceite tácito');
SELECT pg_temp.ok(NOT (rx_termos_vigente_clinica('CLI-TSC-29')->>'valendo')::boolean, 'aviso há 29 dias: ainda na versão anterior');
CREATE TEMP TABLE t_29 AS SELECT rx_painel_termos('CLI-TSC-29', '10.0.0.1', 'teste') AS r;
SELECT pg_temp.ok((SELECT (r->>'pendente')::boolean AND r->>'clientes_desde_texto' = rx_termos_data_texto(pg_temp.hoje() + 1) FROM t_29), 'aviso há 29 dias: a faixa mostra o dia em que passa a valer (amanhã)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-TSC-29' AND versao = '2099-01-v99'), 'aviso há 29 dias: nada de aceite tácito');
SELECT pg_temp.ok(NOT (rx_termos_vigente_clinica('CLI-TSC-30')->>'valendo')::boolean, 'aviso há 30 dias (hoje é a data do e-mail): ainda na versão anterior');
CREATE TEMP TABLE t_30 AS SELECT rx_painel_termos('CLI-TSC-30', '10.0.0.1', 'teste') AS r;
SELECT pg_temp.ok((SELECT (r->>'pendente')::boolean AND r->>'clientes_desde_texto' = rx_termos_data_texto(pg_temp.hoje()) AND NOT r ? 'tacito' FROM t_30), 'aviso há 30 dias: a faixa ainda pede, sem aceite tácito');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-TSC-30' AND versao = '2099-01-v99'), 'aviso há 30 dias: nada gravado');
SELECT pg_temp.ok((rx_termos_vigente_clinica('CLI-TSC-31')->>'valendo')::boolean AND rx_termos_vigente_clinica('CLI-TSC-31')->'aceitas' = '["2099-01-v99"]', 'aviso há 31 dias: na versão nova, e só ela é aceita');
SELECT pg_temp.ok((rx_painel_termos('CLI-TSC-31', '10.0.0.1', 'teste')->>'tacito')::boolean, 'aviso há 31 dias: o painel grava o aceite tácito');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = 'CLI-TSC-31' AND versao = '2099-01-v99' AND contexto = 'uso_apos_vigencia'), 'o aceite tácito fica no registro (cláusula 20.4)');
SELECT pg_temp.ok((rx_painel_termos('CLI-TSC-31', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE, 'depois do tácito, nada pendente');

-- 3) o aceite antecipado pela faixa
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent) VALUES ('CLI-TSC-ANT', 'termos', '2099-01-v99', 'painel_nova_versao', '10.0.0.1', 'teste');
SELECT pg_temp.ok((rx_painel_termos('CLI-TSC-ANT', '10.0.0.1', 'teste')->>'pendente')::boolean IS FALSE AND (rx_termos_vigente_clinica('CLI-TSC-ANT')->>'valendo')::boolean, 'o aceite antecipado vale na hora');

-- 4) o envio
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_termos_avisos_reservar(100, pg_temp.as_(7))), 'às 7h nada sai');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_termos_avisos_reservar(100, pg_temp.as_(21))), 'às 21h nada sai');
CREATE TEMP TABLE t_r1 AS SELECT * FROM rx_termos_avisos_reservar(2, pg_temp.as_(10));
SELECT pg_temp.ok((SELECT count(*) FROM t_r1) = 2, 'o limite por rodada vale (2)');
CREATE TEMP TABLE t_r2 AS SELECT * FROM rx_termos_avisos_reservar(100, pg_temp.as_(10));
CREATE TEMP TABLE t_todos AS SELECT * FROM t_r1 UNION ALL SELECT * FROM t_r2;
SELECT pg_temp.ok((SELECT array_agg(cliente_id ORDER BY cliente_id) FROM t_todos) = ARRAY['CLI-TSC-FAL', 'CLI-TSC-SEM', 'CLI-TSC-V7'], 'o resto vai na rodada seguinte; só quem tem conta e ainda não aceitou nem foi avisado (sem Cancelado, Dados apagados, quem nunca aceitou, quem aceitou antes e quem já foi avisado)');
SELECT pg_temp.ok((SELECT bool_and(vale_em::date = pg_temp.hoje() + 30 AND versao = '2099-01-v99') FROM t_todos), 'a data é a de hoje mais 30');
SELECT pg_temp.ok((SELECT assunto = 'Os Termos de Uso da RXSync mudaram (versão 2099-01-v99)' AND para = 'v7@clinica-tsc.test'
  AND html LIKE '%' || rx_termos_data_texto(pg_temp.hoje() + 30) || '%' AND html LIKE '%https://rxsync.com.br/termos/2099-01-v99.html%'
  AND html LIKE '%Item inventado:%' AND html LIKE '%versão anterior à 2099-01-v98%' AND html LIKE '%max-width:600px%' AND html LIKE '%cláusula 20.3%'
  AND html LIKE '%passa a valer para a sua clínica depois de%' AND tentativa = 1 AND aviso_equipe = ''
  FROM t_todos WHERE cliente_id = 'CLI-TSC-V7'), 'o e-mail: assunto, data, link, o que muda, as mudanças da versão do meio para quem está antes dela e a moldura');
SELECT pg_temp.ok((SELECT html NOT LIKE '%versão anterior à%' FROM t_todos WHERE cliente_id = 'CLI-TSC-SEM'), 'quem já está na versão do meio não recebe as mudanças dela');
SELECT pg_temp.ok((SELECT count(*) FROM termos_avisos WHERE cliente_id LIKE 'CLI-TSC-%' AND enviado_em IS NULL AND reservado_em IS NOT NULL) = 3, 'as três ficam reservadas, ainda sem contar como avisadas');
SELECT pg_temp.ok(NOT (rx_termos_vigente_clinica('CLI-TSC-V7')->>'valendo')::boolean AND rx_termos_vigente_clinica('CLI-TSC-V7')->>'clientes_desde' IS NULL, 'reservada não é avisada');

-- 5) idempotência
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_termos_avisos_reservar(100, pg_temp.as_(10) + interval '10 minutes')), 'duas reservas seguidas: a segunda não devolve as mesmas clínicas');
SELECT pg_temp.ok(position('pg_try_advisory_xact_lock' IN (SELECT prosrc FROM pg_proc WHERE proname = 'rx_termos_avisos_reservar')) > 0
  AND position('t.reservado_em IS NULL OR t.reservado_em <= p_agora - interval ''30 minutes''' IN (SELECT prosrc FROM pg_proc WHERE proname = 'rx_termos_avisos_reservar')) > 0,
  'a reserva tem a trava de transação e só muda a linha livre há 30 minutos');
SELECT pg_temp.ok((rx_termos_aviso_gravar('CLI-TSC-V7', '2099-01-v99', pg_temp.hoje() + 30, 're_v7', '', pg_temp.as_(10))->>'avisado')::boolean, 'com o id do Resend, a clínica está avisada');
SELECT pg_temp.ok((SELECT enviado_em = pg_temp.as_(10) AND resend_id = 're_v7' AND vale_em = pg_temp.hoje() + 30 AND email = 'v7@clinica-tsc.test' AND versao_antes = '2026-10-v7' AND origem = 'automatico'
  FROM termos_avisos WHERE cliente_id = 'CLI-TSC-V7'), 'o registro: quem, para onde, quando, qual versão, o id do Resend e o dia em que vale');
SELECT pg_temp.ok((rx_termos_aviso_gravar('CLI-TSC-V7', '2099-01-v99', pg_temp.hoje() + 40, 're_outro', '', pg_temp.as_(11))->>'ja_estava')::boolean, 'gravar de novo responde que já estava avisada');
SELECT pg_temp.ok((SELECT resend_id = 're_v7' AND vale_em = pg_temp.hoje() + 30 FROM termos_avisos WHERE cliente_id = 'CLI-TSC-V7'), 'gravar de novo não muda o aviso que já saiu');
SELECT pg_temp.ok((rx_termos_vigente_clinica('CLI-TSC-V7')->>'clientes_desde') = to_char(pg_temp.hoje() + 30, 'YYYY-MM-DD'), 'avisada: a data dela é a do e-mail');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_termos_avisos_reservar(100, pg_temp.as_(10) + interval '2 hours') WHERE cliente_id = 'CLI-TSC-V7'), 'avisada uma vez, nunca de novo');
SELECT pg_temp.ok((SELECT count(*) FROM termos_avisos WHERE cliente_id = 'CLI-TSC-V7') = 1, 'uma linha por clínica e por versão');

-- 6) a falha
SELECT pg_temp.ok(NOT (rx_termos_aviso_gravar('CLI-TSC-FAL', '2099-01-v99', pg_temp.hoje() + 30, '', 'statusCode 500', pg_temp.as_(10))->>'avisado')::boolean, 'sem o id do Resend, não conta como avisada');
SELECT pg_temp.ok((SELECT enviado_em IS NULL AND tentativas = 1 AND ultimo_erro = 'statusCode 500' AND resend_id = '' FROM termos_avisos WHERE cliente_id = 'CLI-TSC-FAL'), 'a falha fica com a tentativa e o motivo');
SELECT pg_temp.ok(NOT (rx_termos_vigente_clinica('CLI-TSC-FAL')->>'valendo')::boolean AND rx_termos_vigente_clinica('CLI-TSC-FAL')->>'clientes_desde' IS NULL, 'quem não recebeu segue na versão anterior, sem data');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM rx_termos_avisos_reservar(100, pg_temp.as_(13)) WHERE cliente_id = 'CLI-TSC-FAL' AND tentativa = 2 AND vale_em::date = pg_temp.hoje() + 30), 'a falha volta na rodada seguinte, com a tentativa 2 e a mesma data (a mesma chave no Resend)');
SELECT pg_temp.ok(rx_termos_aviso_gravar('CLI-TSC-FAL', '2099-01-v99', pg_temp.hoje() + 30, '', 'statusCode 500', pg_temp.as_(13))->>'aviso_equipe' IS NULL, 'segunda falha: ainda sem aviso à equipe');
SELECT pg_temp.ok(rx_termos_aviso_gravar('CLI-TSC-FAL', '2099-01-v99', pg_temp.hoje() + 30, '', '', pg_temp.as_(14))->>'aviso_equipe' LIKE '%CLI-TSC-FAL%3 tentativas%', 'terceira falha: aviso à equipe');
SELECT pg_temp.ok((rx_termos_aviso_gravar('CLI-TSC-FAL', '2099-01-v99', pg_temp.hoje() + 30, 're_fal', '', pg_temp.as_(15))->>'avisado')::boolean, 'quando sai, conta como avisada');
SELECT pg_temp.ok((SELECT tentativas = 4 AND ultimo_erro = '' AND enviado_em = pg_temp.as_(15) FROM termos_avisos WHERE cliente_id = 'CLI-TSC-FAL'), 'a data é a do envio que deu certo');
SELECT pg_temp.ok((rx_termos_aviso_gravar('CLI-TSC-NADA', '2099-01-v99', NULL, 're_x', '', pg_temp.as_(13))->>'ok')::boolean IS FALSE, 'sem reserva, nada é gravado');

-- 7) o aviso à mão (Q-TSC-1)
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos) VALUES ('CLI-TSC-MAN', 'man@clinica-tsc.test', 'Clínica Manual', 'Ativo', 'SIM', 'contratado', '2099-01-v98');
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos) VALUES ('CLI-TSC-MA2', 'ma2@clinica-tsc.test', 'Clínica Manual 2', 'Ativo', 'SIM', 'contratado', '2099-01-v98');
SELECT pg_temp.ok(rx_termos_aviso_manual('2099-01-v99', pg_temp.hoje(), ARRAY['CLI-TSC-MAN', 'CLI-TSC-V7', 'CLI-TSC-ANT', 'CLI-TSC-CAN', 'CLI-TSC-NUN']) = 1, 'o aviso à mão grava só as clínicas da lista ainda sem aviso');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM termos_avisos WHERE cliente_id = 'CLI-TSC-MA2'), 'a clínica fora da lista não é marcada como avisada');
SELECT pg_temp.ok((SELECT origem = 'manual' AND resend_id = '' AND vale_em = pg_temp.hoje() + 30 AND (enviado_em AT TIME ZONE 'America/Sao_Paulo')::date = pg_temp.hoje()
  FROM termos_avisos WHERE cliente_id = 'CLI-TSC-MAN'), 'o aviso à mão: o dia dado e os 30 dias');
SELECT pg_temp.ok((SELECT resend_id = 're_v7' AND origem = 'automatico' FROM termos_avisos WHERE cliente_id = 'CLI-TSC-V7'), 'o aviso à mão não mexe no que já saiu');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM termos_avisos WHERE cliente_id IN ('CLI-TSC-ANT', 'CLI-TSC-CAN', 'CLI-TSC-NUN') ), 'o aviso à mão só vale para quem tem conta e não aceitou');

-- 8) a Central sem as chaves
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_config WHERE chave ~ '^termos_v'), 'as chaves termos_v7 a termos_v12 saíram da central_config');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname ~ '^rx_central_termos_v|^rx_termos_v\d+_data$|^rx_termos_vigente_v\d+$'), 'as funções das chaves e a cadeia antiga saíram');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname ~ '^central_config_termos_v'), 'os gatilhos das chaves saíram');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname IN ('rx_central_extra', 'rx_central_conferir_nivel') AND prosrc ~ 'termos'), 'a rx_central_extra e a rx_central_conferir_nivel não falam mais dos Termos');
SELECT pg_temp.ok((rx_central('ligar_chave', repeat('1', 64), '{"chave": "termos_v12", "valor": "SIM", "confirmacao": "CONFIRMAR", "confirmacao_nome": "Termos v12"}', '10.0.0.1', 'teste')->'resposta'->>'ok')::boolean IS FALSE, 'ligar uma chave dos Termos é recusado (chave desconhecida)');
SELECT pg_temp.ok((rx_central_extra('ligar_chave', repeat('1', 64), '{"chave": "termos_v8", "valor": "SIM"}', '10.0.0.1', 'teste')->'resposta'->>'ok') IS DISTINCT FROM 'true', 'a rx_central_extra não liga mais a termos_v8');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc WHERE prosrc ~ 'termos_v\d+''|ligada_em' AND proname LIKE 'rx_%' AND proname <> 'rx_central'), 'nenhuma função lê as chaves nem as datas de troca (fora o ramo sem uso da rx_central)');

-- 9) quem recebe (Q-TSC-2) e a clínica sem e-mail
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos, interna) VALUES
  ('CLI-TSC-INT', 'int@clinica-tsc.test', 'Clínica Interna', 'Ativo', 'SIM', 'contratado', '2099-01-v98', 'SIM'),
  ('CLI-TSC-TEN', 'ten@clinica-tsc.test', 'Clínica Teste Encerrado', 'Teste encerrado', 'NAO', 'teste', '2099-01-v98', ''),
  ('CLI-TSC-ACE', 'ace@clinica-tsc.test', 'Clínica Aceite Registrado', 'Aceite registrado', 'NAO', 'contratado', '2099-01-v98', ''),
  ('CLI-TSC-CON', 'con@clinica-tsc.test', 'Clínica Congelada', 'Congelado', 'NAO', 'contratado', '2099-01-v98', ''),
  ('CLI-TSC-OUT', 'out@clinica-tsc.test', 'Clínica Outra Situação', 'Situação inventada', 'NAO', 'contratado', '2099-01-v98', ''),
  ('CLI-TSC-EXC', 'exc@clinica-tsc.test', 'Clínica Excluir', 'Excluir agora', 'NAO', 'contratado', '2099-01-v98', ''),
  ('CLI-TSC-SEMEMAIL', 'sem-arroba', 'Clínica Sem E-mail', 'Ativo', 'SIM', 'contratado', '2099-01-v98', '');
CREATE TEMP TABLE t_r9 AS SELECT * FROM rx_termos_avisos_reservar(100, pg_temp.as_(16));
SELECT pg_temp.ok((SELECT array_agg(cliente_id ORDER BY cliente_id) FROM t_r9 WHERE para <> '') @> ARRAY['CLI-TSC-ACE', 'CLI-TSC-CON']
  AND NOT EXISTS (SELECT 1 FROM t_r9 WHERE cliente_id IN ('CLI-TSC-INT', 'CLI-TSC-TEN', 'CLI-TSC-OUT', 'CLI-TSC-EXC') OR (cliente_id = 'CLI-TSC-SEMEMAIL' AND para <> '')),
  'recebem: Aceite registrado e Congelado; não recebem: a interna, Teste encerrado, a situação fora da lista e Excluir agora');
SELECT pg_temp.ok((SELECT aviso_equipe LIKE 'A clínica CLI-TSC-SEMEMAIL não tem e-mail válido%' AND aviso_equipe NOT LIKE '%sem-arroba%' AND para = '' AND html = ''
  FROM t_r9 WHERE cliente_id = 'CLI-TSC-SEMEMAIL'), 'sem e-mail válido: um aviso ao Jean, só com o código e o motivo');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_termos_avisos_reservar(100, pg_temp.as_(17)) WHERE cliente_id = 'CLI-TSC-SEMEMAIL'), 'o aviso da clínica sem e-mail sai uma vez só');
SELECT pg_temp.ok(NOT (rx_termos_vigente_clinica('CLI-TSC-SEMEMAIL')->>'valendo')::boolean AND rx_termos_vigente_clinica('CLI-TSC-SEMEMAIL')->>'clientes_desde' IS NULL, 'sem e-mail: segue na versão anterior');
UPDATE cadastro SET email = 'corrigido@clinica-tsc.test' WHERE cliente_id = 'CLI-TSC-SEMEMAIL';
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM rx_termos_avisos_reservar(100, pg_temp.as_(18)) WHERE cliente_id = 'CLI-TSC-SEMEMAIL' AND para = 'corrigido@clinica-tsc.test' AND tentativa = 1),
  'corrigido o e-mail, o aviso sai na rodada seguinte');

-- 10) as datas de troca já gravadas viram avisos manuais: a conversão do sql/142, de novo, sobre uma data inventada
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos) VALUES
  ('CLI-TSC-C11', 'c11@clinica-tsc.test', 'Clínica Conversão', 'Ativo', 'SIM', 'contratado', '2026-11-v9'),
  ('CLI-TSC-C12', 'c12@clinica-tsc.test', 'Clínica Já na v12', 'Ativo', 'SIM', 'contratado', '2026-12-v12');
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v12_ligada_em', jsonb_build_object('em', '2026-12-06T15:00:00+00:00'::timestamptz))
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor;
-- O sql/142 inteiro roda de novo (pode rodar de novo), agora com a data gravada.
\i sql/142_termos_sem_chave.sql
SELECT pg_temp.ok((SELECT origem = 'manual' AND resend_id = '' AND enviado_em = '2026-12-06T15:00:00+00:00'::timestamptz AND vale_em = '2027-01-05'::date AND versao_antes = '2026-11-v9'
  FROM termos_avisos WHERE cliente_id = 'CLI-TSC-C11' AND versao = '2026-12-v12'), 'a data de troca gravada vira o aviso manual: o dia gravado e os 30 dias');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM termos_avisos WHERE cliente_id = 'CLI-TSC-C12' AND versao = '2026-12-v12'), 'quem já aceitou aquela versão não ganha aviso');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v12_ligada_em'), 'a data de troca fica em estado_workflows');

-- 11) a anonimização dos 5 anos leva o e-mail do aviso; a senha nova segue a regra da clínica
INSERT INTO cadastro (cliente_id, email, nome_exibicao, status, ativo, modalidade, versao_termos, expurgo_em) VALUES
  ('CLI-TSC-5AN', '5an@clinica-tsc.test', 'Clínica Cinco Anos', 'Dados apagados', 'NAO', 'contratado', '2026-10-v7', to_char(pg_temp.hoje() - interval '6 years', 'YYYY-MM-DD'));
INSERT INTO termos_avisos (cliente_id, versao, email, enviado_em, vale_em, resend_id) VALUES ('CLI-TSC-5AN', '2099-01-v98', '5an@clinica-tsc.test', now(), pg_temp.hoje() + 30, 're_5an');
SELECT rx_cadastro_cinco_anos();
SELECT pg_temp.ok((SELECT email = '' AND resend_id = 're_5an' FROM termos_avisos WHERE cliente_id = 'CLI-TSC-5AN') AND (SELECT email FROM cadastro WHERE cliente_id = 'CLI-TSC-5AN') = '',
  'os 5 anos: o e-mail sai do cadastro e do aviso; o registro do envio fica');
SELECT pg_temp.ok((SELECT email = 'v7@clinica-tsc.test' FROM termos_avisos WHERE cliente_id = 'CLI-TSC-V7' AND versao = '2099-01-v99'), 'o aviso de quem não chegou aos 5 anos fica igual');
SELECT pg_temp.ok((SELECT count(*) FROM pg_proc WHERE proname = 'rx_painel' AND prosrc ~ 'rx_termos_vigente_clinica\(u\.cliente_id\)->''aceitas''') = 1
  AND (SELECT prosrc FROM pg_proc WHERE proname = 'rx_painel') !~ 'rx_termos_vigente\(\)->''aceitas''', 'a senha nova do painel usa as versões da clínica');

-- 12) as mudanças no e-mail, como no topo dos Termos v12
SELECT pg_temp.ok((SELECT mudancas::text LIKE '%BrasilAPI e o sslip.io%' AND mudancas::text LIKE '%Reservio%' FROM termos_versoes WHERE versao = '2026-12-v10'), 'a v10: a BrasilAPI e o sslip.io e o Reservio no Anexo II');
SELECT pg_temp.ok((SELECT jsonb_array_length(mudancas) = 7 AND mudancas::text LIKE '%cláusula 1.3%' AND mudancas::text LIKE '%BrasilAPI (Anexo II, item 9)%' FROM termos_versoes WHERE versao = '2026-12-v12'), 'a v12: as 7 mudanças do documento, com a 1.3 e a BrasilAPI');

DO $$ BEGIN RAISE NOTICE 'sql/142: conferências ok'; END $$;
ROLLBACK;
