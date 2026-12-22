-- Teste do sql/248 (DEC-441): o cliente.pagou, a hora do go-live e a clínica que só tem o WhatsApp da assistente. Num banco
-- LOCAL com instalacao/, sql/historico/ e sql/ aplicados. Tudo numa transação desfeita no fim; os dados são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_maria_eventos_do_teste_sql248_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.n(p_tipo text, p_cli text) RETURNS int LANGUAGE sql AS $$ SELECT count(*)::int FROM maria_saida WHERE tipo = p_tipo AND ref_externa = p_cli $$;
CREATE FUNCTION pg_temp.d(p_tipo text, p_cli text) RETURNS jsonb LANGUAGE sql AS $$ SELECT corpo FROM maria_saida WHERE tipo = p_tipo AND ref_externa = p_cli $$;
-- O banco-modelo já tem o sql/249 (DEC-447): o cliente.pagou ligado, uma vez, no fim, com os outros tipos no lugar.
SELECT pg_temp.ok((SELECT valor LIKE '%onboarding.parado,cliente.pagou%' AND valor NOT LIKE '%cliente.pagou%cliente.pagou%' AND valor LIKE '%ficha.concluida%' AND descricao LIKE '%cliente.pagou (ligado no sql/249%'
  FROM central_config WHERE chave = 'maria_eventos'), 'o cliente.pagou ligado no fim da lista, e a descrição diz');
SELECT pg_temp.ok((SELECT valor NOT LIKE '%cliente.cancelamento%' FROM central_config WHERE chave = 'maria_eventos'), 'o cliente.cancelamento, que faz a Maria escrever, continua desligado');
\i sql/249_maria_liga_cliente_pagou.sql
SELECT pg_temp.ok((SELECT valor NOT LIKE '%cliente.pagou%cliente.pagou%' FROM central_config WHERE chave = 'maria_eventos'), 'rodando de novo, não repete');
UPDATE central_config SET valor = replace(valor, ',cliente.pagou', '') WHERE chave = 'maria_eventos';
DELETE FROM maria_saida; DELETE FROM maria_bloqueados;
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, telefone, dono_whatsapp, numero_whatsapp, representante_nome, _nome_fantasia, email, data_aceite, interna)
VALUES ('CLI-T248-A', 'Em implantação', 'NAO', 'teste', 'Gestão', '48984124801', '48984124802', '5548984124801', 'Dona Inventada', 'Clínica Inventada', 'a248@exemplo.test', '2026-12-20 10:00', ''),
       ('CLI-T248-B', 'Em implantação', 'NAO', 'teste', '', '48984124811', '', '48984124811', 'Dono Inventado', 'Clínica Inventada', 'b248@exemplo.test', '2026-12-20 10:00', ''),
       ('CLI-T248-C', 'Em teste', 'SIM', 'teste', 'Gestão', '48984124821', '', '48984124821', 'Interna', 'Clínica Inventada', 'c248@exemplo.test', '2026-12-20 10:00', 'SIM');

-- 1) desligado: nada entra
UPDATE cadastro SET asaas_ultimo_pagamento = '2026-12-22' WHERE cliente_id LIKE 'CLI-T248-%';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida WHERE tipo = 'cliente.pagou'), 'fora da lista, nada entra');
UPDATE cadastro SET asaas_ultimo_pagamento = '' WHERE cliente_id LIKE 'CLI-T248-%';
UPDATE central_config SET valor = 'onboarding.parado,teste.acabando,whatsapp.caiu,whatsapp.voltou,cliente.golive,cliente.pagou,cliente.cancelamento,cobranca.atrasada' WHERE chave = 'maria_eventos';

-- 2) o go-live, com a hora
UPDATE cadastro SET status = 'Ativo', ativo = 'SIM', data_golive = '2026-12-22', trial_fim = '2026-12-28' WHERE cliente_id LIKE 'CLI-T248-%';
SELECT pg_temp.ok(pg_temp.d('cliente.golive', 'CLI-T248-A')->'dados' @> '{"golive_em": "2026-12-22", "plano": "Gestão"}'
  AND (pg_temp.d('cliente.golive', 'CLI-T248-A') #>> '{dados,conectado_em}')::timestamptz = date_trunc('second', now()), 'o go-live leva a hora em que conectou');
SELECT pg_temp.ok(pg_temp.d('cliente.golive', 'CLI-T248-A') #>> '{pessoa,telefone}' = '5548984124802', 'com o WhatsApp do dono, vai o do dono');
SELECT pg_temp.ok(pg_temp.n('cliente.golive', 'CLI-T248-B') = 1 AND pg_temp.d('cliente.golive', 'CLI-T248-B')->'pessoa'->'telefone' = 'null'::jsonb
  AND pg_temp.d('cliente.golive', 'CLI-T248-B')::text NOT LIKE '%984124811%', 'só com o da assistente: vai pelo código, sem o número');
SELECT pg_temp.ok(pg_temp.d('cliente.golive', 'CLI-T248-B')->'pessoa' = '{"nome": null, "telefone": null, "email": null}' AND pg_temp.d('cliente.golive', 'CLI-T248-B')->'empresa' = '{"nome": null}'
  AND pg_temp.d('cliente.golive', 'CLI-T248-B')::text NOT LIKE '%b248@exemplo.test%' AND pg_temp.d('cliente.golive', 'CLI-T248-B')::text NOT LIKE '%Inventad%', 'e sem o nome, o e-mail nem a clínica');
SELECT pg_temp.ok(pg_temp.d('cliente.golive', 'CLI-T248-A') #>> '{pessoa,nome}' = 'Dona Inventada' AND pg_temp.d('cliente.golive', 'CLI-T248-A') #>> '{pessoa,email}' = 'a248@exemplo.test'
  AND pg_temp.d('cliente.golive', 'CLI-T248-A') #>> '{empresa,nome}' = 'Clínica Inventada', 'com o WhatsApp do dono, o nome, o e-mail e a clínica continuam');

-- 3) o fim do teste, a queda e o cancelamento de quem só tem o da assistente
UPDATE cadastro SET trial_aviso = '2026-12-26' WHERE cliente_id = 'CLI-T248-B';
SELECT pg_temp.ok(pg_temp.d('teste.acabando', 'CLI-T248-B') #>> '{dados,termina_em}' = '2026-12-28', 'o teste acabando, com a data');
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('23_conexao', 'CLI-T248-B', '{"avisado": true, "clinica": true, "inicio": "2026-12-23T10:00:00Z"}');
UPDATE estado_workflows SET valor = '{"avisado": false, "aberto_em": "2026-12-23T11:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T248-B';
SELECT pg_temp.ok(pg_temp.n('whatsapp.caiu', 'CLI-T248-B') = 1 AND pg_temp.n('whatsapp.voltou', 'CLI-T248-B') = 1, 'a queda e a volta');
INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, expira_em, caso) VALUES ('CLI-T248-B', 1, 'b248@exemplo.test', 't248-hash', now() + interval '1 day', 'teste');
UPDATE conta_exclusoes SET confirmado_em = now() WHERE link_hash = 't248-hash';
SELECT pg_temp.ok(pg_temp.n('cliente.cancelamento', 'CLI-T248-B') = 1, 'o cancelamento');
SELECT pg_temp.ok(rx_maria_cobranca_atrasada('CLI-T248-B', 6, 'https://sandbox.asaas.com/i/inventado') IS NULL, 'a cobrança sem outro número continua sem ir');
SELECT pg_temp.ok(rx_maria_evento_cliente('onboarding.parado', 'CLI-T248-B', 'conectar', '{}') IS NULL, 'o onboarding.parado, que está ligado, não muda');

-- 4) o primeiro pagamento, uma vez; a interna, nunca
UPDATE cadastro SET status = 'Pago', asaas_ultimo_pagamento = '2026-12-24' WHERE cliente_id LIKE 'CLI-T248-%';
SELECT pg_temp.ok(pg_temp.n('cliente.pagou', 'CLI-T248-A') = 1 AND pg_temp.n('cliente.pagou', 'CLI-T248-B') = 1 AND pg_temp.n('cliente.pagou', 'CLI-T248-C') = 0, 'o primeiro pagamento, um por clínica, menos a interna');
SELECT pg_temp.ok(pg_temp.d('cliente.pagou', 'CLI-T248-A')->'dados' ? 'pago_em' AND pg_temp.d('cliente.pagou', 'CLI-T248-A') #>> '{dados,plano}' = 'Gestão', 'com a hora e o plano, sem valor');
DELETE FROM maria_saida;
UPDATE cadastro SET asaas_ultimo_pagamento = '2027-01-24' WHERE cliente_id = 'CLI-T248-A';
SELECT pg_temp.ok(pg_temp.n('cliente.pagou', 'CLI-T248-A') = 0, 'a mensalidade seguinte não é aviso');
UPDATE cadastro SET asaas_ultimo_pagamento = '' WHERE cliente_id = 'CLI-T248-B';
UPDATE cadastro SET pagamento_fora_asaas = 'SIM' WHERE cliente_id = 'CLI-T248-B';
SELECT pg_temp.ok(pg_temp.n('cliente.pagou', 'CLI-T248-B') = 1, 'o Pix combinado conta como pagamento');

-- 5) quem pediu para parar não gera aviso, nem sem o telefone
DELETE FROM maria_saida;
INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', 'CLI-T248-B', 'pare');
UPDATE cadastro SET data_golive = '' WHERE cliente_id = 'CLI-T248-B';
UPDATE cadastro SET data_golive = '2026-12-30' WHERE cliente_id = 'CLI-T248-B';
SELECT pg_temp.ok(pg_temp.n('cliente.golive', 'CLI-T248-B') = 0, 'quem pediu para parar não gera aviso');
ROLLBACK;
