-- Teste do sql/180 (DEC-334: sem botão; DEC-335: sem a aprovação do responsável técnico; DEC-337: a RX-TESTE na cobrança de teste), num banco LOCAL com instalacao/,
-- sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim; os dados
-- são inventados.
-- Confere: o painel não pausa nem retoma (o estado sempre sem pausar nem retomar; as duas ações recusadas, sem gravar),
-- e a assistente continua parando e voltando só pela conexão; a pausa da Central continua, e o aviso dela não diz mais
-- "pode retomar pelo painel"; a clínica "Em teste" pausada pela Central não aparece como atendendo; a conta nova faz o
-- "Sobre a clínica" sem a declaração do responsável técnico e vai a "Conectar o WhatsApp"; com a declaração, ela fica
-- registrada como antes.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/23_sem_botao_sql180_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.ativo(p_cli text) RETURNS text LANGUAGE sql AS $$
  SELECT ativo FROM cadastro WHERE cliente_id = p_cli ORDER BY row_number LIMIT 1 $$;
CREATE FUNCTION pg_temp.lote(p_cli text, p_estado jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_assistente_conexao_lote(jsonb_build_object(p_cli, p_estado), false) $$;
CREATE FUNCTION pg_temp.pausa(p_cli text, p_acao text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_painel_pausa(p_acao, jsonb_populate_record(NULL::painel_usuarios, jsonb_build_object('cliente_id', p_cli, 'papel', 'dono')), '10.0.0.1', 'teste') -> 'resposta' $$;

UPDATE central_config SET valor = 'SIM' WHERE chave = 'editar_situacao';
INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, data_golive, inbox_id, inbox_id_whatsapp, instancia_evolution, token_autoedicao, modalidade, trial_fim)
VALUES ('CLI-T180A', 'Clínica Sem Botão', 'Essencial', 'Ativo', 'SIM', '2026-12-01', '9981', '9981', 'cli-t180a', 'T180aabcdefghijkmnopqrstuvw', '', ''),
       ('CLI-T180T', 'Clínica Em Teste', 'Essencial', 'Em teste', 'SIM', '2026-12-08', '9982', '9982', 'cli-t180t', 'T180tabcdefghijkmnopqrstuvw', 'teste', '2026-12-30');

-- 1) o painel não pausa nem retoma
SELECT pg_temp.ok(NOT (pg_temp.pausa('CLI-T180A', 'assistente_estado') ->> 'pode_pausar')::boolean
  AND NOT (pg_temp.pausa('CLI-T180A', 'assistente_estado') ->> 'pode_retomar')::boolean
  AND (pg_temp.pausa('CLI-T180A', 'assistente_estado') ->> 'ativo')::boolean, 'atendendo: o estado vem sem pausar nem retomar');
SELECT pg_temp.ok(NOT (pg_temp.pausa('CLI-T180A', 'assistente_pausar') ->> 'ok')::boolean
  AND pg_temp.pausa('CLI-T180A', 'assistente_pausar') ->> 'mensagem' LIKE 'O painel não pausa nem retoma a assistente%', 'o pausar do painel é recusado');
SELECT pg_temp.ok((SELECT ativo = 'SIM' AND COALESCE(pausa_painel_em, '') = '' FROM cadastro WHERE cliente_id = 'CLI-T180A'), 'e nada foi gravado');
-- desconectou, para; o retomar do painel não liga; reconectou, volta sozinha
SELECT pg_temp.ok(pg_temp.lote('CLI-T180A', '{"falhas":3,"estado":"close","avisado":true}') ->> 'parou' = '1' AND pg_temp.ativo('CLI-T180A') = 'NAO', 'desconectou: para');
SELECT pg_temp.ok(pg_temp.pausa('CLI-T180A', 'assistente_estado') ->> 'pausa_motivo' = 'desconectado'
  AND NOT (pg_temp.pausa('CLI-T180A', 'assistente_estado') ->> 'pode_retomar')::boolean, 'o painel diz desconectado, sem retomar');
SELECT pg_temp.ok(NOT (pg_temp.pausa('CLI-T180A', 'assistente_retomar') ->> 'ok')::boolean AND pg_temp.ativo('CLI-T180A') = 'NAO', 'o retomar do painel é recusado e não liga');
SELECT pg_temp.ok(pg_temp.lote('CLI-T180A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '1' AND pg_temp.ativo('CLI-T180A') = 'SIM', 'reconectou: volta sozinha, sem botão');

-- 2) a pausa da Central continua; o aviso não diz mais "pode retomar pelo painel"; a pausa antiga do painel não volta pelo painel
CREATE TEMP TABLE t_p AS SELECT rx_central_cliente('situacao_pausar', '{"cliente_id":"CLI-T180A","confirmacao":"CONFIRMAR"}', NULL, '10.0.0.1', 'teste') AS r;
SELECT pg_temp.ok((SELECT (r -> 'resposta' ->> 'ok')::boolean FROM t_p) AND pg_temp.ativo('CLI-T180A') = 'NAO', 'Central: pausa a pedido');
SELECT pg_temp.ok((SELECT r::text NOT LIKE '%pode retomar pelo painel%' AND r::text LIKE '%Só a Central retoma%' FROM t_p), 'o aviso diz que só a Central retoma');
SELECT pg_temp.ok(pg_temp.pausa('CLI-T180A', 'assistente_estado') ->> 'pausa_motivo' = 'pedido'
  AND NOT (pg_temp.pausa('CLI-T180A', 'assistente_estado') ->> 'pode_retomar')::boolean, 'o painel mostra a pausa a pedido, sem retomar');
SELECT pg_temp.ok(NOT (pg_temp.pausa('CLI-T180A', 'assistente_retomar') ->> 'ok')::boolean AND pg_temp.ativo('CLI-T180A') = 'NAO', 'a pausa a pedido: o painel não retoma');
SELECT pg_temp.ok(pg_temp.lote('CLI-T180A', '{"falhas":0,"estado":"open"}') ->> 'voltou' = '0' AND pg_temp.ativo('CLI-T180A') = 'NAO', 'a pausa a pedido conectada: fica parada');
CREATE TEMP TABLE t_r AS SELECT rx_central_cliente('situacao_retomar', '{"cliente_id":"CLI-T180A","confirmacao":"CONFIRMAR"}', NULL, '10.0.0.1', 'teste') AS r;
SELECT pg_temp.ok((SELECT (r -> 'resposta' ->> 'ok')::boolean FROM t_r) AND pg_temp.ativo('CLI-T180A') = 'SIM', 'Central: "Retomar o atendimento" liga');
UPDATE cadastro SET ativo = 'NAO', pausa_painel_em = '2026-12-09 10:00' WHERE cliente_id = 'CLI-T180A';
SELECT pg_temp.ok(NOT (pg_temp.pausa('CLI-T180A', 'assistente_retomar') ->> 'ok')::boolean AND pg_temp.ativo('CLI-T180A') = 'NAO', 'a pausa antiga do painel: o painel não retoma (só a Central)');

-- 3) a clínica "Em teste" pausada pela Central não aparece como atendendo
UPDATE cadastro SET ativo = 'NAO', pausa_central_em = '2026-12-10 15:00' WHERE cliente_id = 'CLI-T180T';
SELECT pg_temp.ok(NOT (pg_temp.pausa('CLI-T180T', 'assistente_estado') ->> 'ativo')::boolean
  AND pg_temp.pausa('CLI-T180T', 'assistente_estado') ->> 'pausa_motivo' = 'rxsync', 'Em teste pausada: o estado diz parada (rxsync), nunca atendendo');

-- 4) começar sem a aprovação do responsável técnico
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, modalidade, plano, token_autoedicao, data_golive, onboarding_status,
                      data_aceite, numero_whatsapp, aprovacao_conteudo, interna, instancia_evolution, token_conexao, nome_exibicao)
VALUES ('CLI-T180N', 'n@clinica-t180.test', '41999995180', 'Aguardando dados', 'NAO', 'teste', '', 'T180nabcdefghijkmnopqrstuvw', '', '', '', '', '', '', '', '', ''),
       ('CLI-T180R', 'r@clinica-t180.test', '41999995181', 'Aguardando dados', 'NAO', 'teste', '', 'T180rabcdefghijkmnopqrstuvw', '', '', '', '', '', '', '', '', '');
INSERT INTO aceites_documentos (cliente_id, contexto, documento, versao, aceito_em)
SELECT x, 'cadastro_conta', 'termos', 'v15', now() FROM unnest(ARRAY['CLI-T180N', 'CLI-T180R']) x;
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-T180N', 'n@clinica-t180.test', 'dono'), ('CLI-T180R', 'r@clinica-t180.test', 'dono');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
  SELECT rx_central_sha(CASE cliente_id WHEN 'CLI-T180N' THEN repeat('e8', 32) ELSE repeat('f8', 32) END), id, cliente_id, now() + interval '8 hours', 'codigo'
    FROM painel_usuarios WHERE cliente_id IN ('CLI-T180N', 'CLI-T180R');
CREATE FUNCTION pg_temp.minimo(p_token text, p_extra jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta_minimo(p_token, '{"nome": "Clínica Inventada", "o_que_atende": "Clínica geral", "horario_texto": "Segunda a sexta, das 8h às 18h"}'::jsonb || p_extra,
    '9.9.8.1', 'iPad · Safari')->'resposta';
$$;
SELECT pg_temp.ok((pg_temp.minimo(repeat('e8', 32), '{}') ->> 'ok')::boolean, 'sem o responsável técnico nem a declaração, o "Sobre a clínica" passa');
SELECT pg_temp.ok((SELECT status = 'Em implantação' AND COALESCE(aprovacao_conteudo, '') = '' FROM cadastro WHERE cliente_id = 'CLI-T180N'), 'segue "Em implantação", sem aprovação registrada');
SELECT pg_temp.ok(rx_painel_primeiro('CLI-T180N') = 'whatsapp', 'e vai a "Conectar o WhatsApp", não volta a "Sobre a clínica"');
SELECT pg_temp.ok((pg_temp.minimo(repeat('f8', 32), '{"resp_tecnico_nome": "Dra. Inventada", "resp_tecnico_conselho": "CRO-PR 00000", "declaracao_rt": true}') ->> 'ok')::boolean, 'com a declaração, passa');
SELECT pg_temp.ok((SELECT aprovacao_conteudo = 'SIM' AND aprovacao_registro LIKE 'Declaração do responsável técnico no painel%' AND resp_tecnico_nome = 'Dra. Inventada' FROM cadastro WHERE cliente_id = 'CLI-T180R'),
  'com a declaração, ela fica registrada como antes (cláusula 9.2)');
SELECT pg_temp.ok((pg_temp.minimo(repeat('e8', 32), '{"resp_tecnico_nome": "Dra. Inventada", "resp_tecnico_conselho": "CRO-PR 00000"}') ->> 'ok')::boolean, 'de novo, com o nome e sem a declaração, passa');
SELECT pg_temp.ok((SELECT COALESCE(aprovacao_conteudo, '') = '' AND resp_tecnico_nome = 'Dra. Inventada' FROM cadastro WHERE cliente_id = 'CLI-T180N'),
  'o nome sem a declaração: guarda o nome, sem registrar aprovação');
SELECT pg_temp.ok((pg_temp.minimo(repeat('f8', 32), '{"nome": "Clínica Inventada Nova"}') ->> 'ok')::boolean, 'a que aprovou grava de novo, sem a declaração');
SELECT pg_temp.ok((SELECT COALESCE(aprovacao_conteudo, '') = '' AND COALESCE(data_aprovacao, '') = '' FROM cadastro WHERE cliente_id = 'CLI-T180R'),
  'a aprovação de antes não fica marcada sobre o conteúdo novo');

-- 5) a RX-TESTE é a clínica de teste da cobrança no sandbox (o banco-modelo tem a RX-TESTE do sql/179); desde o sql/202
--    (DEC-373, o Asaas na produção), a clínica de teste da cobrança fica vazia
SELECT pg_temp.ok(CASE WHEN rx_central_cfg('asaas_ambiente') = 'producao' THEN COALESCE(rx_central_cfg('cobranca_teste_cliente'), '') = ''
                       ELSE rx_central_cfg('cobranca_teste_cliente') = 'RX-TESTE' END,
  'a RX-TESTE é a clínica de teste da cobrança no sandbox; na produção (sql/202), nenhuma');

ROLLBACK;
