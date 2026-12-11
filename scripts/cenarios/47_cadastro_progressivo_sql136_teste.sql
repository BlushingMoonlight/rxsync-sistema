-- Teste do sql/136 (o cadastro progressivo, DEC-280), com os pontos da revisão independente do CP-2. Num banco LOCAL
-- com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação
-- desfeita no fim; os dados são inventados.
-- Confere: o WhatsApp é conferido antes do e-mail (o e-mail que já é cliente recebe a mesma recusa); a recusa do
-- WhatsApp conta nos limites por e-mail e por IP; a falha do Resend dá a mesma mensagem com ou sem conta; o mínimo pede
-- o responsável técnico (desde o sql/151, DEC-301, que também abriu o mínimo a quem está no meio do cadastro antigo), e
-- só o texto dos horários apaga a grade de antes.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/47_cadastro_progressivo_sql136_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.pedir(p_email text, p_tel text, p_ip text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_conta('conta_pedir', jsonb_build_object('nome', 'Pessoa Inventada', 'email', p_email, 'whatsapp', p_tel, 'aceite', true,
    'versao_termos', rx_termos_vigente()->>'versao',  -- a versão mais nova do banco, não uma fixa
    'versao_politica', 'v29'), p_ip, 'iPhone · Safari');
$$;

INSERT INTO cadastro (cliente_id, representante_nome, email, telefone, produto, status, ativo, modalidade, plano, token_autoedicao, data_golive, onboarding_status, data_aceite)
VALUES ('CLI-T136-T', 'Teste Inventado', 'testou@clinica-t136.test', '41999991404', 'RXSync', 'Em teste', 'NAO', 'teste', '', 'T136Tabcdefghijkmnopqrstuvw', '', 'Minimo', '2026-12-01 10:00:00'),
       ('CLI-T136-A', 'Ativo Inventado', 'ativo@clinica-t136.test', '41999991606', 'RXSync', 'Ativo', 'SIM', 'contratado', 'Essencial', 'T136Aabcdefghijkmnopqrstuvw', '2026-10-01 10:00:00', 'Concluido', '2026-09-20 10:00:00'),
       ('CLI-T136-V', 'Antigo Inventado', 'antigo@clinica-t136.test', '41999991707', 'RXSync', 'Em teste', 'NAO', 'teste', '', 'T136Vabcdefghijkmnopqrstuvw', '', 'Minimo', '2026-12-01 10:00:00'),
       ('CLI-T136-N', 'Nova Inventada', 'nova@clinica-t136.test', '41999991808', 'RXSync', 'Em teste', 'NAO', 'teste', '', 'T136Nabcdefghijkmnopqrstuvw', '', 'Minimo', '2026-12-01 10:00:00');

-- 1) A ordem: o e-mail que já é cliente, com o WhatsApp já usado, recebe a recusa do WhatsApp (e não o "ok").
SELECT pg_temp.ok((pg_temp.pedir('ativo@clinica-t136.test', '41999991404', '9.9.9.1')->'resposta'->>'whatsapp_repetido')::boolean,
  'o e-mail que já é cliente com o WhatsApp usado recebe a recusa do WhatsApp');
SELECT pg_temp.ok((pg_temp.pedir('ninguem@clinica-t136.test', '41999991404', '9.9.9.2')->'resposta') =
                  (pg_temp.pedir('ativo2@clinica-t136.test', '41999991404', '9.9.9.3')->'resposta'),
  'a recusa do WhatsApp é igual para qualquer e-mail');

-- 2) A recusa do WhatsApp conta nos limites: no mesmo e-mail (1 por minuto) e no mesmo IP (10 por hora).
SELECT pg_temp.ok(pg_temp.pedir('ninguem@clinica-t136.test', '41999991404', '9.9.9.4')->'resposta'->>'mensagem' = 'Espere 1 minuto para pedir outro código.',
  'a recusa do WhatsApp conta no limite por e-mail');
SELECT pg_temp.pedir('ip' || g || '@clinica-t136.test', '41999991404', '8.8.8.8') FROM generate_series(1, 10) g;
SELECT pg_temp.ok((SELECT count(*) FROM conta_codigos WHERE ip = '8.8.8.8' AND fim = 'whatsapp_repetido' AND codigo_hash = '') = 10,
  'as 10 recusas do mesmo IP ficam gravadas, sem código');
SELECT pg_temp.ok(pg_temp.pedir('ip11@clinica-t136.test', '41999991404', '8.8.8.8')->'resposta'->>'mensagem' = 'Já foram pedidos muitos códigos nesta hora. Espere um pouco.',
  'a 11ª tentativa do mesmo IP para no limite por IP');

-- 4) A falha do Resend: a mesma mensagem para quem já tem conta e para quem recebeu o código.
CREATE TEMP TABLE r4 AS SELECT pg_temp.pedir('testou@clinica-t136.test', '41999992606', '9.9.9.5') AS conta,
                               pg_temp.pedir('livre@clinica-t136.test', '41999992707', '9.9.9.6') AS novo;
SELECT pg_temp.ok((SELECT (conta->'resposta') - 'email' - 'mensagem' = (novo->'resposta') - 'email' - 'mensagem' FROM r4),
  'a resposta do e-mail que já tem conta tem as mesmas chaves e valores da do e-mail novo');
SELECT pg_temp.ok((SELECT conta ? 'codigo_id' AND novo ? 'codigo_id' FROM r4), 'os dois caminhos devolvem o codigo_id');
SELECT pg_temp.ok((SELECT (SELECT codigo_hash FROM conta_codigos WHERE id = (conta->>'codigo_id')::bigint) LIKE '$2%' FROM r4),
  'o caminho de quem já tem conta faz o bcrypt de enfeite');
SELECT pg_temp.ok((SELECT rx_conta_envio((conta->>'codigo_id')::bigint, false) = rx_conta_envio((novo->>'codigo_id')::bigint, false) FROM r4),
  'a falha do Resend dá a mesma mensagem com ou sem conta');

-- 5) O mínimo: só a conta que nasceu pelo caminho novo; só o texto dos horários apaga a grade de antes.
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-T136-V', 'antigo@clinica-t136.test', 'dono'), ('CLI-T136-N', 'nova@clinica-t136.test', 'dono');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
  SELECT rx_central_sha(CASE cliente_id WHEN 'CLI-T136-V' THEN repeat('a1', 32) ELSE repeat('b2', 32) END), id, cliente_id, now() + interval '8 hours', 'codigo'
    FROM painel_usuarios WHERE cliente_id IN ('CLI-T136-V', 'CLI-T136-N');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
VALUES ('CLI-T136-N', 'termos', '2026-12-v11', 'cadastro_conta', '9.9.9.7', 'teste', now());
INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim) VALUES ('CLI-T136-N', 1, '08:00', '12:00');
SELECT pg_temp.ok(NOT (rx_conta_minimo(repeat('a1', 32), '{"nome": "Clínica Antiga", "o_que_atende": "Clínica geral", "horario_texto": "Segunda a sexta, das 8h às 18h"}', '9.9.9.8', 'iPad · Safari')->'resposta'->>'ok')::boolean
  , 'sem o responsável técnico, o mínimo não passa (sql/151)');
SELECT pg_temp.ok((SELECT status FROM cadastro WHERE cliente_id = 'CLI-T136-V') = 'Em teste', 'e continua "Em teste"');
SELECT pg_temp.ok((rx_conta_minimo(repeat('b2', 32), '{"nome": "Clínica Nova", "o_que_atende": "Clínica geral", "horario_texto": "Segunda a sexta, das 8h às 18h", "resp_tecnico_nome": "Dra. Inventada", "resp_tecnico_conselho": "CRO-PR 00000", "declaracao_rt": true}', '9.9.9.8', 'iPad · Safari')->'resposta'->>'ok')::boolean
  , 'a conta do caminho novo passa pelo mínimo');
SELECT pg_temp.ok((SELECT status FROM cadastro WHERE cliente_id = 'CLI-T136-N') = 'Em implantação', 'e fica "Em implantação"');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM grade_horarios WHERE cliente_id = 'CLI-T136-N'), 'só o texto dos horários apaga a grade de antes');
ROLLBACK;
