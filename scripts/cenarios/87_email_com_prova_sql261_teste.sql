-- Teste do sql/261 (DEC-462): os e-mails de dinheiro e de contrato só contam como enviados com a prova do Resend. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório.
-- Tudo roda numa transação desfeita no fim; as clínicas, os endereços e os links são inventados.
-- Confere: nada sai pelo arquivo; a data do aviso de atraso (da qual conta a suspensão) só nasce com o id do Resend; o envio
-- que cai, o que cai no meio de vários e o que saiu mas não foi gravado; a mesma chave nunca manda dois; o prazo de 23 horas;
-- a clínica que pagou no meio; o endereço corrigido; os avisos à equipe; o endereço e o texto somem depois.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/87_email_com_prova_sql261_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.em(p_min int DEFAULT 0) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT ((rx_central_hoje() + time '08:10') AT TIME ZONE 'America/Sao_Paulo') + make_interval(mins => p_min) $$;
CREATE FUNCTION pg_temp.dia(p_dias int DEFAULT 0) RETURNS text LANGUAGE sql AS $$ SELECT to_char(rx_central_hoje() + p_dias, 'YYYY-MM-DD') $$;
CREATE FUNCTION pg_temp.m(p text) RETURNS emails_saida LANGUAGE sql AS $$ SELECT * FROM emails_saida WHERE chave = p $$;
CREATE FUNCTION pg_temp.c(p text) RETURNS cadastro LANGUAGE sql AS $$ SELECT * FROM cadastro WHERE cliente_id = p $$;
CREATE FUNCTION pg_temp.pedir(p_tipo text, p_cli text, p_min int DEFAULT 0, p_extra jsonb DEFAULT '{}') RETURNS TABLE (enviar boolean, id bigint, chave text, para text, assunto text, html text, saiu boolean, guardado boolean, motivo text) LANGUAGE sql AS $$
  SELECT * FROM rx_email_reservar(jsonb_build_object('chave', p_tipo || '-' || p_cli || '-' || pg_temp.dia(), 'tipo', p_tipo, 'cliente_id', p_cli, 'para', lower(right(p_cli, 1)) || '@exemplo.invalid',
    'assunto', 'Assunto inventado', 'html', '<p>texto inventado</p>', 'contexto', jsonb_build_object('status', 'Ativo', 'vencimento', pg_temp.dia(-5), 'link_maria', 'https://sandbox.asaas.com/i/pay_' || right(p_cli, 1))) || p_extra, pg_temp.em(p_min)) $$;

SELECT pg_temp.ok((SELECT count(*) = 0 FROM emails_saida), 'a tabela nasce vazia: nenhum e-mail sai pelo arquivo');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_emails_retomar(20, pg_temp.em())), 'sem e-mail guardado, a rodada não faz nada');
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, telefone, email, status, ativo, modalidade)
SELECT 'CLI-T261-' || k, 'Clínica Exemplo ' || k, 'Pessoa ' || k, '4890000310' || ascii(k) % 10, lower(k) || '@exemplo.invalid', 'Ativo', 'SIM', 'contratado' FROM unnest(ARRAY['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J']) k;
UPDATE central_config SET valor = valor || ',cobranca.atrasada' WHERE chave = 'maria_eventos';

-- 1) O envio que dá certo: a data nasce com o id do Resend, e só então.
SELECT pg_temp.ok((SELECT enviar AND NOT saiu AND para = 'a@exemplo.invalid' FROM pg_temp.pedir('atraso', 'CLI-T261-A')), 'o e-mail é guardado e entregue para mandar');
SELECT pg_temp.ok(COALESCE((pg_temp.c('CLI-T261-A')).inadimplencia_aviso, '') = '' AND (SELECT count(*) = 0 FROM maria_saida WHERE tipo = 'cobranca.atrasada'), 'reservado, mas sem a prova: a suspensão não conta e a Maria não sabe');
SELECT pg_temp.ok((SELECT NOT enviar AND NOT saiu FROM pg_temp.pedir('atraso', 'CLI-T261-A', 1)), 'outra execução ao mesmo tempo não manda em paralelo');
SELECT pg_temp.ok((SELECT saiu FROM rx_email_gravar((pg_temp.m('atraso-CLI-T261-A-' || pg_temp.dia())).id, 're_a', '', pg_temp.em(1))), 'com o id do Resend, saiu');
SELECT pg_temp.ok((pg_temp.c('CLI-T261-A')).inadimplencia_aviso = pg_temp.dia(), 'a data do aviso é a do envio confirmado');
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(corpo->'dados'->>'dias' = '5') FROM maria_saida WHERE tipo = 'cobranca.atrasada'), 'o cobranca.atrasada vai à Maria junto, uma vez, com os dias');
SELECT pg_temp.ok((SELECT para = '' AND html = '' AND resend_id = 're_a' AND aviso_pendente = '' FROM pg_temp.m('atraso-CLI-T261-A-' || pg_temp.dia())), 'o endereço e o texto somem; a prova fica; nada a contar à equipe');
SELECT pg_temp.ok((SELECT NOT enviar AND saiu FROM pg_temp.pedir('atraso', 'CLI-T261-A', 60)), 'a repetição no mesmo dia não manda outro');

-- 2) Três na mesma rodada, e o do meio cai: só ele fica sem a data.
SELECT pg_temp.pedir('atraso', 'CLI-T261-' || k) FROM unnest(ARRAY['B', 'C', 'D']) k;
SELECT rx_email_gravar((pg_temp.m('atraso-CLI-T261-B-' || pg_temp.dia())).id, 're_b', '', pg_temp.em()), rx_email_gravar((pg_temp.m('atraso-CLI-T261-C-' || pg_temp.dia())).id, '', 'falha inventada 503', pg_temp.em()),
       rx_email_gravar((pg_temp.m('atraso-CLI-T261-D-' || pg_temp.dia())).id, 're_d', '', pg_temp.em());
SELECT pg_temp.ok((pg_temp.c('CLI-T261-B')).inadimplencia_aviso = pg_temp.dia() AND (pg_temp.c('CLI-T261-D')).inadimplencia_aviso = pg_temp.dia() AND COALESCE((pg_temp.c('CLI-T261-C')).inadimplencia_aviso, '') = '',
  'o primeiro e o terceiro contam; o do meio, que caiu, não');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_emails_retomar(20, pg_temp.em(5))), 'antes de 10 minutos, ninguém tenta de novo');
CREATE TEMP TABLE r AS SELECT * FROM rx_emails_retomar(20, pg_temp.em(15));
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(aviso = '' AND chave = 'atraso-CLI-T261-C-' || pg_temp.dia()) FROM r), 'a rodada seguinte tenta só o que caiu');
-- A segunda também cai: a equipe fica sabendo, uma vez, e o aviso só conta depois de sair.
SELECT pg_temp.ok((SELECT enviar AND html = '<p>texto inventado</p>' FROM rx_email_reservar(jsonb_build_object('chave', 'atraso-CLI-T261-C-' || pg_temp.dia()), pg_temp.em(15))), 'a nova tentativa leva o mesmo texto');
SELECT rx_email_gravar((pg_temp.m('atraso-CLI-T261-C-' || pg_temp.dia())).id, '', 'falha inventada 503', pg_temp.em(15));
TRUNCATE r; INSERT INTO r SELECT * FROM rx_emails_retomar(20, pg_temp.em(30));
SELECT pg_temp.ok((SELECT count(*) = 1 FROM r WHERE aviso = 'falhou' AND aviso_equipe LIKE '%Clínica Exemplo C%continua sem sair (falha inventada 503)%não é suspensa.'), 'a segunda falha seguida avisa a equipe, com o motivo');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_emails_retomar(20, pg_temp.em(45)) WHERE aviso <> ''), 'o aviso fica seguro por 30 minutos');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM rx_emails_retomar(20, pg_temp.em(61)) WHERE aviso = 'falhou'), 'se a rodada caiu antes de confirmar, o aviso volta');
SELECT pg_temp.ok(rx_emails_avisados(jsonb_build_array(jsonb_build_object('id', (pg_temp.m('atraso-CLI-T261-C-' || pg_temp.dia())).id, 'aviso', 'falhou'))) = 1
  AND (SELECT count(*) = 0 FROM rx_emails_retomar(20, pg_temp.em(120)) WHERE aviso <> ''), 'confirmado, não volta');
-- A terceira dá certo: a data é a do envio de verdade.
SELECT rx_email_reservar(jsonb_build_object('chave', 'atraso-CLI-T261-C-' || pg_temp.dia()), pg_temp.em(120)), rx_email_gravar((pg_temp.m('atraso-CLI-T261-C-' || pg_temp.dia())).id, 're_c', '', pg_temp.em(1000));
SELECT pg_temp.ok((pg_temp.c('CLI-T261-C')).inadimplencia_aviso = to_char(pg_temp.em(1000) AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD') AND (pg_temp.c('CLI-T261-C')).inadimplencia_aviso = pg_temp.dia(1),
  'saiu só depois da meia-noite: os 5 dias contam do dia em que saiu, não do dia em que caiu');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM rx_emails_retomar(20, pg_temp.em(1015)) WHERE aviso = 'saiu' AND aviso_equipe LIKE '%saiu agora%contam de hoje.'), 'a equipe fica sabendo que saiu');
SELECT pg_temp.ok(rx_emails_avisados(jsonb_build_array(jsonb_build_object('id', (pg_temp.m('atraso-CLI-T261-C-' || pg_temp.dia())).id, 'aviso', 'falhou'))) = 0, 'confirmar um aviso antigo não apaga o novo');

-- 3) O Resend aceitou, mas a gravação caiu: a repetição leva a mesma chave e o mesmo texto (o Resend devolve o mesmo id).
CREATE TEMP TABLE p1 AS SELECT * FROM pg_temp.pedir('suspensao', 'CLI-T261-E', 0, '{"contexto": {"status": "Ativo"}}');
CREATE TEMP TABLE p2 AS SELECT * FROM rx_email_reservar(jsonb_build_object('chave', (SELECT chave FROM p1)), pg_temp.em(15));
SELECT pg_temp.ok((SELECT p2.enviar AND (p1.chave, p1.para, p1.assunto, p1.html) = (p2.chave, p2.para, p2.assunto, p2.html) FROM p1, p2), 'a repetição é idêntica: a chave do Resend não deixa sair dois');
SELECT pg_temp.ok((SELECT saiu FROM rx_email_gravar((SELECT id FROM p1), 're_e', '', pg_temp.em(16))) AND (SELECT saiu FROM rx_email_gravar((SELECT id FROM p1), '', 'atrasado', pg_temp.em(17))) AND (pg_temp.m((SELECT chave FROM p1))).resend_id = 're_e',
  'a resposta atrasada não desfaz o envio');

-- 4) A clínica pagou, ou a situação mudou, antes da nova tentativa: nada mais sai, em silêncio.
SELECT pg_temp.pedir('atraso', 'CLI-T261-F'); SELECT rx_email_gravar((pg_temp.m('atraso-CLI-T261-F-' || pg_temp.dia())).id, '', 'falha inventada', pg_temp.em());
UPDATE cadastro SET asaas_ultimo_pagamento = pg_temp.dia() WHERE cliente_id = 'CLI-T261-F';
SELECT pg_temp.ok((SELECT NOT enviar FROM rx_email_reservar(jsonb_build_object('chave', 'atraso-CLI-T261-F-' || pg_temp.dia()), pg_temp.em(15))), 'pagou: a nova tentativa não manda o aviso de atraso');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_emails_retomar(20, pg_temp.em(15)) WHERE chave LIKE 'atraso-CLI-T261-F%') AND (SELECT encerrado_motivo = 'nao_vale' AND para = '' AND html = '' FROM pg_temp.m('atraso-CLI-T261-F-' || pg_temp.dia())), 'pagou: encerrado, sem o endereço nem o texto');

-- 4b) Duas cobranças vencidas, uma paga hoje antes do aviso: o aviso da outra sai uma vez só, e a data dele é gravada.
UPDATE cadastro SET asaas_ultimo_pagamento = pg_temp.dia() WHERE cliente_id = 'CLI-T261-I';
SELECT pg_temp.ok((SELECT enviar FROM pg_temp.pedir('atraso', 'CLI-T261-I')) AND (SELECT saiu FROM rx_email_gravar((pg_temp.m('atraso-CLI-T261-I-' || pg_temp.dia())).id, 're_i', '', pg_temp.em(1)))
  AND (pg_temp.c('CLI-T261-I')).inadimplencia_aviso = pg_temp.dia(), 'duas vencidas, uma paga antes do aviso: o da outra conta (sem a data, sairia outro igual no dia seguinte)');
-- E a que paga enquanto o aviso está saindo: a data não é gravada.
SELECT pg_temp.pedir('atraso', 'CLI-T261-J'); UPDATE cadastro SET asaas_ultimo_pagamento = pg_temp.dia() WHERE cliente_id = 'CLI-T261-J';
SELECT pg_temp.ok((SELECT saiu FROM rx_email_gravar((pg_temp.m('atraso-CLI-T261-J-' || pg_temp.dia())).id, 're_j', '', pg_temp.em(1))) AND COALESCE((pg_temp.c('CLI-T261-J')).inadimplencia_aviso, '') = '',
  'pagou enquanto o aviso saía: a suspensão não começa a contar');

-- 5) 23 horas sem sair: encerra, avisa a equipe e a clínica não é suspensa; o aviso do dia seguinte é outro e-mail.
SELECT pg_temp.pedir('atraso', 'CLI-T261-G'); SELECT rx_email_gravar((pg_temp.m('atraso-CLI-T261-G-' || pg_temp.dia())).id, '', 'falha inventada', pg_temp.em());
SELECT pg_temp.ok((SELECT NOT enviar AND NOT guardado FROM rx_email_reservar(jsonb_build_object('chave', 'atraso-CLI-T261-G-' || pg_temp.dia()), pg_temp.em(23 * 60))), 'com 23 horas, não tenta mais (a chave do Resend está para vencer)');
TRUNCATE r; INSERT INTO r SELECT * FROM rx_emails_retomar(20, pg_temp.em(23 * 60)) WHERE chave LIKE '%-G-%';
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(aviso = 'nao_confirmado' AND aviso_equipe LIKE '%não é suspensa sem o aviso%') FROM r) AND COALESCE((pg_temp.c('CLI-T261-G')).inadimplencia_aviso, '') = '', 'encerrado e contado à equipe; sem data, sem suspensão');
SELECT pg_temp.ok((SELECT enviar FROM pg_temp.pedir('atraso', 'CLI-T261-G', 24 * 60, jsonb_build_object('chave', 'atraso-CLI-T261-G-' || pg_temp.dia(1)))), 'no dia seguinte, o 31 manda um aviso novo');

-- 6) Sem e-mail válido: nada vai ao Resend; corrigido no cadastro, sai para o endereço novo.
UPDATE cadastro SET email = 'errado' WHERE cliente_id = 'CLI-T261-H';
SELECT pg_temp.ok((SELECT NOT enviar AND guardado AND motivo = 'sem e-mail válido no cadastro' FROM pg_temp.pedir('cobranca', 'CLI-T261-H', 0, '{"para": "errado", "contexto": {}}')), 'sem endereço válido: guardado, sem mandar');
UPDATE cadastro SET email = 'certo@exemplo.invalid' WHERE cliente_id = 'CLI-T261-H';
SELECT pg_temp.ok((SELECT enviar AND para = 'certo@exemplo.invalid' FROM rx_email_reservar(jsonb_build_object('chave', 'cobranca-CLI-T261-H-' || pg_temp.dia()), pg_temp.em(15))), 'corrigido o cadastro, sai para o endereço novo');

-- 7) O pedido torto não entra.
DO $$ BEGIN
  PERFORM rx_email_reservar('{"chave": "x"}'); RAISE EXCEPTION 'passou';
EXCEPTION WHEN raise_exception THEN IF SQLERRM = 'passou' THEN RAISE; END IF; END $$;
DO $$ BEGIN
  PERFORM rx_email_reservar('{"chave": "outro-tipo-1", "tipo": "propaganda", "cliente_id": "CLI-1", "assunto": "a", "html": "b"}'); RAISE EXCEPTION 'passou';
EXCEPTION WHEN raise_exception THEN IF SQLERRM = 'passou' THEN RAISE; END IF; END $$;
SELECT pg_temp.ok((SELECT NOT enviar AND NOT guardado FROM rx_email_reservar('{"chave": "nao-existe-1"}')), 'só com uma chave desconhecida, nada sai');
ROLLBACK;
