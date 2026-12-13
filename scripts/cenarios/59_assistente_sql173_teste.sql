-- Teste do sql/173 (DEC-326): o assistente de gestão no painel em todos os planos, com o "Desfazer" de 24 horas, direto
-- no banco. Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo
-- roda numa transação desfeita no fim. Só clínicas inventadas.
-- Confere:
--   1) rx_recursos: assistente_painel em todos os planos e no teste; assistente_dono (WhatsApp e resumo) só no Gestão,
--      no Enterprise e no teste, nunca no Essencial; o limite de perguntas por dia: 20 no Essencial (e no plano vazio) e
--      no teste, 60 no Gestão e no Enterprise;
--   2) nasce ligado: a conta nova (INSERT e rx_cadastro_novo) com o assistente e o "pode fazer alterações" ligados;
--   3) descer para o Essencial não desliga o assistente (a pesquisa de satisfação continua desligando);
--   4) a Central liga o assistente e o "pode fazer alterações" no Essencial; a pesquisa continua presa ao plano;
--   5) propor e confirmar pelo canal: no Essencial, pelo painel sim e pelo WhatsApp não; no Gestão, pelos dois;
--   6) o "Desfazer": só depois de gravada; volta só o que a proposta mudou; pelo painel, qualquer pessoa da clínica
--      (fica quem pediu), nunca outra clínica; pelo WhatsApp, a última, e com uma proposta esperando, o "desfaz" a
--      recusa e não desfaz nada; a hora da mudança; um segundo pedido em 2 minutos recusado, e liberado se o 24 não
--      gravou; a lista do que dá para desfazer; uma vez; nunca depois de 24 horas; nunca se o ajuste mudou depois;
--      nunca o item novo; as perguntas frequentes que saíram voltam sem o número antigo; a função do médico sem
--      registro e o tipo de consulta sem o link de pagamento; o aviso de gravação sem o ok do 24 não marca nada;
--   7) a limpeza: as propostas saem 2 dias depois, todo dia (workflow 03) e a cada proposta nova (a confirmada de
--      ontem fica, para o "Desfazer");
--   8) os Termos v15, publicados em 10/12/2026, com o item do assistente, e a mais nova para a contratação.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/59_assistente_sql173_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.rec(p_cli text) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_recursos(c) FROM cadastro c WHERE c.cliente_id = p_cli $$;
CREATE FUNCTION pg_temp.campo(p_cli text, p_campo text) RETURNS text LANGUAGE sql AS $$
  SELECT to_jsonb(c)->>p_campo FROM cadastro c WHERE c.cliente_id = p_cli $$;
-- Proposta, confirmação (outra rodada) e a gravação do 24 (aqui, à mão), como o workflow 13 faz. Devolve o número.
CREATE FUNCTION pg_temp.mudar(p_cli text, p_sessao text, p_acao text, p_dados jsonb, p_grava text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  r := rx_assistente_ajuste_propor(p_cli, p_sessao, 'rodada-' || md5(random()::text), p_acao, p_dados, 'Serviços e consultas (Assistente › Sua clínica)', 'antes', 'depois');
  IF r->>'ok' <> 'true' THEN RAISE EXCEPTION 'proposta recusada: %', r; END IF;
  r := rx_assistente_ajuste_confirmar(p_cli, p_sessao, 'rodada-' || md5(random()::text));
  IF r->>'ok' <> 'true' THEN RAISE EXCEPTION 'confirmação recusada: %', r; END IF;
  IF p_grava IS NOT NULL THEN EXECUTE p_grava; END IF;
  RETURN r->>'proposta';
END $$;

-- As clínicas inventadas: G (Gestão), E (Essencial), V (plano vazio), X (Enterprise), T (teste novo), todas com o
-- assistente e o "pode fazer alterações" ligados.
INSERT INTO cadastro (cliente_id, nome_exibicao, plano, ativo, status, assistente_dono_ativa, dono_pode_editar, servicos, pesquisa_ativa) VALUES
  ('CLI-T173-G', 'Clínica T173 G', 'Gestao', 'SIM', 'Ativo', 'SIM', 'SIM', 'Consulta', 'SIM'),
  ('CLI-T173-E', 'Clínica T173 E', 'Essencial', 'SIM', 'Ativo', 'SIM', 'SIM', 'Consulta', ''),
  ('CLI-T173-V', 'Clínica T173 V', '', 'SIM', 'Ativo', 'SIM', 'SIM', 'Consulta', ''),
  ('CLI-T173-X', 'Clínica T173 X', 'Enterprise', 'SIM', 'Ativo', 'SIM', 'SIM', 'Consulta', '');
INSERT INTO cadastro (cliente_id, nome_exibicao, plano, ativo, status, modalidade, data_aceite, assistente_dono_ativa, dono_pode_editar) VALUES
  ('CLI-T173-T', 'Clínica T173 T', 'Essencial', 'SIM', 'Teste', 'teste', to_char((now() + interval '1 minute') AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'), 'SIM', 'SIM');

-- 1) rx_recursos
SELECT pg_temp.ok((pg_temp.rec(c)->>'assistente_painel') = 'true', 'o assistente no painel vale em ' || c)
  FROM unnest(ARRAY['CLI-T173-G', 'CLI-T173-E', 'CLI-T173-V', 'CLI-T173-X', 'CLI-T173-T']) c;
SELECT pg_temp.ok((pg_temp.rec('CLI-T173-E')->>'assistente_dono') = 'false' AND (pg_temp.rec('CLI-T173-V')->>'assistente_dono') = 'false',
  'o Essencial (e o plano vazio) fica sem o assistente pelo WhatsApp e sem o resumo do dia');
SELECT pg_temp.ok((pg_temp.rec('CLI-T173-G')->>'assistente_dono') = 'true' AND (pg_temp.rec('CLI-T173-X')->>'assistente_dono') = 'true'
  AND (pg_temp.rec('CLI-T173-T')->>'assistente_dono') = 'true', 'o Gestão, o Enterprise e o teste seguem com o assistente pelo WhatsApp');
SELECT pg_temp.ok((pg_temp.rec('CLI-T173-E')->>'assistente_limite_dia') = '20' AND (pg_temp.rec('CLI-T173-V')->>'assistente_limite_dia') = '20',
  'limite de 20 perguntas por dia no Essencial e no plano vazio');
SELECT pg_temp.ok((pg_temp.rec('CLI-T173-T')->>'assistente_limite_dia') = '20', 'limite de 20 perguntas por dia no teste');
SELECT pg_temp.ok((pg_temp.rec('CLI-T173-G')->>'assistente_limite_dia') = '60' AND (pg_temp.rec('CLI-T173-X')->>'assistente_limite_dia') = '60',
  'limite de 60 perguntas por dia no Gestão e no Enterprise');

-- 2) nasce ligado
INSERT INTO cadastro (cliente_id, nome_exibicao) VALUES ('CLI-T173-N', 'Clínica T173 nova');
SELECT pg_temp.ok(pg_temp.campo('CLI-T173-N', 'assistente_dono_ativa') = 'SIM' AND pg_temp.campo('CLI-T173-N', 'dono_pode_editar') = 'SIM',
  'conta nova: o assistente e o "pode fazer alterações" nascem ligados');
SELECT pg_temp.ok(pg_temp.campo(r->>'cliente_id', 'assistente_dono_ativa') = 'SIM' AND pg_temp.campo(r->>'cliente_id', 'dono_pode_editar') = 'SIM',
  'conta nova pela rx_cadastro_novo (o teste e a contratação): nasce ligada')
  FROM (SELECT rx_cadastro_novo(jsonb_build_object('email', 'nova@clinica-t173.test', 'status', 'Lead sem aceite', 'ativo', 'NAO')) AS r) x;

-- 3) descer para o Essencial
UPDATE cadastro SET plano = 'Essencial' WHERE cliente_id = 'CLI-T173-G';
SELECT pg_temp.ok(pg_temp.campo('CLI-T173-G', 'assistente_dono_ativa') = 'SIM' AND pg_temp.campo('CLI-T173-G', 'dono_pode_editar') = 'SIM',
  'desceu para o Essencial: o assistente de gestão continua ligado');
SELECT pg_temp.ok(pg_temp.campo('CLI-T173-G', 'pesquisa_ativa') = '', 'desceu para o Essencial: a pesquisa de satisfação desliga, como antes');
UPDATE cadastro SET plano = 'Gestao', pesquisa_ativa = 'SIM' WHERE cliente_id = 'CLI-T173-G';

-- 4) a Central
UPDATE cadastro SET assistente_dono_ativa = '', dono_pode_editar = '' WHERE cliente_id = 'CLI-T173-V';
SELECT pg_temp.ok((rx_central_validar('assistente_dono_ativa', 'SIM', c, rx_recursos(c))->>'ok') = 'true'
  AND (rx_central_validar('dono_pode_editar', 'SIM', c, rx_recursos(c))->>'ok') = 'true', 'Central: liga o assistente e o "pode fazer alterações" no Essencial')
  FROM cadastro c WHERE c.cliente_id = 'CLI-T173-V';
SELECT pg_temp.ok((rx_central_validar('pesquisa_ativa', 'SIM', c, rx_recursos(c))->>'ok') = 'false', 'Central: a pesquisa de satisfação continua presa ao plano')
  FROM cadastro c WHERE c.cliente_id = 'CLI-T173-V';
SELECT pg_temp.ok((rx_central_validar('dono_limite_dia', 'x', c, rx_recursos(c))->>'mensagem') LIKE '%20 no Essencial e no teste, 60 nos outros%',
  'Central: o texto do limite de perguntas diz o do plano') FROM cadastro c WHERE c.cliente_id = 'CLI-T173-V';

-- 5) propor e confirmar pelo canal
SELECT pg_temp.ok((rx_assistente_ajuste_propor('CLI-T173-E', repeat('ab', 32), 'rodada-e-0001', 'salvar', '{"servicos":"Consulta e retorno"}', 'x', 'a', 'b')->>'ok') = 'true',
  'Essencial pelo painel: a proposta é guardada');
SELECT pg_temp.ok(r->>'ok' = 'false' AND r->>'erro' = 'plano' AND r->>'mensagem' LIKE '%pelo WhatsApp faz parte do plano Gestão Inteligente%',
  'Essencial pelo WhatsApp: recusada, com o plano')
  FROM (SELECT rx_assistente_ajuste_propor('CLI-T173-E', '', 'rodada-e-0001', 'salvar', '{"servicos":"x"}', 'x', 'a', 'b') AS r) x;
SELECT pg_temp.ok(r->>'ok' = 'true' AND r->>'proposta' ~ '^\d+$' AND r->>'desfazer' = 'true', 'Essencial pelo painel: confirmada, com o número da proposta')
  FROM (SELECT rx_assistente_ajuste_confirmar('CLI-T173-E', repeat('ab', 32), 'rodada-e-0002') AS r) x;
SELECT pg_temp.ok((rx_assistente_ajuste_confirmar('CLI-T173-E', '', 'rodada-e-0002')->>'erro') = 'plano', 'Essencial pelo WhatsApp: a confirmação também é recusada');
SELECT pg_temp.ok((rx_assistente_ajuste_propor('CLI-T173-G', '', 'rodada-g-0001', 'salvar', '{"servicos":"x"}', 'x', 'a', 'b')->>'ok') = 'true'
  AND (rx_assistente_ajuste_propor('CLI-T173-G', repeat('cd', 32), 'rodada-g-0001', 'salvar', '{"servicos":"x"}', 'x', 'a', 'b')->>'ok') = 'true',
  'Gestão: a proposta vale pelo painel e pelo WhatsApp');
UPDATE assistente_propostas SET situacao = 'trocada' WHERE cliente_id = 'CLI-T173-G';
UPDATE cadastro SET dono_pode_editar = '' WHERE cliente_id = 'CLI-T173-E';
SELECT pg_temp.ok((rx_assistente_ajuste_propor('CLI-T173-E', repeat('ab', 32), 'rodada-e-0003', 'salvar', '{"servicos":"x"}', 'x', 'a', 'b')->>'mensagem') LIKE 'Alterações pelo assistente estão desligadas%',
  'sem o "pode fazer alterações": recusada, como antes');
UPDATE cadastro SET dono_pode_editar = 'SIM' WHERE cliente_id = 'CLI-T173-E';

-- 6) o "Desfazer" (salvar, pelo painel)
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-E', repeat('ab', 32), id::text)->>'erro') = 'nao_gravada', 'antes de o 24 gravar: nada para desfazer')
  FROM assistente_propostas WHERE cliente_id = 'CLI-T173-E' AND situacao = 'confirmada';
SELECT pg_temp.ok(foto_antes = '{"servicos":"Consulta"}'::jsonb, 'a confirmação guardou o retrato de antes, só do campo que muda')
  FROM assistente_propostas WHERE cliente_id = 'CLI-T173-E' AND situacao = 'confirmada';
SELECT pg_temp.ok(NOT rx_assistente_ajuste_gravada('CLI-T173-E', id::text, 'confirmar', false), 'o 24 não respondeu ok: nada marcado')
  FROM assistente_propostas WHERE cliente_id = 'CLI-T173-E' AND situacao = 'confirmada';
UPDATE cadastro SET servicos = 'Consulta e retorno' WHERE cliente_id = 'CLI-T173-E';   -- o 24 gravou
SELECT pg_temp.ok(rx_assistente_ajuste_gravada('CLI-T173-E', id::text, 'confirmar', true), 'o 24 gravou: o retrato de depois fica guardado')
  FROM assistente_propostas WHERE cliente_id = 'CLI-T173-E' AND situacao = 'confirmada';
SELECT pg_temp.ok(NOT rx_assistente_ajuste_gravada('CLI-T173-E', id::text, 'confirmar', true), 'o aviso repetido não marca de novo')
  FROM assistente_propostas WHERE cliente_id = 'CLI-T173-E' AND situacao = 'confirmada';
SELECT id AS ne FROM assistente_propostas WHERE cliente_id = 'CLI-T173-E' AND situacao = 'confirmada' \gset
SELECT pg_temp.ok(rx_assistente_ajuste_desfaziveis('CLI-T173-E') @> jsonb_build_array(jsonb_build_object('proposta', :'ne', 'o_que', 'x'))
  AND rx_assistente_ajuste_desfaziveis('CLI-T173-E')->0->>'quando' LIKE 'hoje às %', 'a lista do que dá para desfazer (o painel mostra ao abrir a conversa): a mudança, com a hora');
SELECT pg_temp.ok(rx_assistente_ajuste_desfaziveis('CLI-T173-G') = '[]'::jsonb, 'a lista é só da clínica');
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-G', repeat('cd', 32), :'ne')->>'erro') = 'sem_mudanca', 'outra clínica não desfaz');
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-E', '', '')->>'erro') = 'plano', 'Essencial: o "desfaz" pelo WhatsApp é do plano Gestão');
-- Outra pessoa da mesma clínica (outra sessão do painel): desfaz, e fica quem pediu.
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-T173-E', 'equipe-t173@exemplo.com', 'equipe') RETURNING id AS ue \gset
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em) VALUES (rx_central_sha(repeat('cd', 32)), :'ue', 'CLI-T173-E', now() + interval '8 hours');
SELECT pg_temp.ok(r->>'ok' = 'true' AND r->>'acao' = 'salvar' AND r->'dados' = '{"servicos":"Consulta"}'::jsonb AND r->>'depois' = 'a' AND r->>'antes' = 'b'
  AND r->>'quando' LIKE 'hoje às %', 'outra pessoa da clínica desfaz: o pedido volta só o campo que a proposta mudou, com a hora da mudança')
  FROM (SELECT rx_assistente_ajuste_desfazer('CLI-T173-E', repeat('cd', 32), :'ne') AS r) x;
SELECT pg_temp.ok(desfeita_por = :'ue' AND desfazer_pedido_em IS NOT NULL, 'fica quem pediu o "Desfazer" (a pessoa do painel)')
  FROM assistente_propostas WHERE id = :'ne'::bigint;
SELECT pg_temp.ok(pg_temp.campo('CLI-T173-E', 'servicos') = 'Consulta e retorno', 'o "Desfazer" não grava nada sozinho (quem grava é o 24)');
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-E', repeat('ab', 32), :'ne')->>'erro') = 'em_andamento', 'um segundo pedido em menos de 2 minutos: recusado');
SELECT pg_temp.ok(NOT rx_assistente_ajuste_gravada('CLI-T173-E', :'ne', 'desfazer', false), 'o 24 não gravou o desfazer: nada marcado');
SELECT pg_temp.ok(desfazer_pedido_em IS NULL AND desfeita_por IS NULL AND desfeita_em IS NULL, 'o 24 não gravou: o pedido sai, e dá para pedir de novo')
  FROM assistente_propostas WHERE id = :'ne'::bigint;
SELECT pg_temp.ok(r->>'ok' = 'true', 'a mesma pessoa que confirmou também desfaz')
  FROM (SELECT rx_assistente_ajuste_desfazer('CLI-T173-E', repeat('ab', 32), :'ne') AS r) x;
UPDATE cadastro SET servicos = 'Consulta' WHERE cliente_id = 'CLI-T173-E';   -- o 24 gravou o desfazer
SELECT pg_temp.ok(rx_assistente_ajuste_gravada('CLI-T173-E', id::text, 'desfazer', true), 'o desfazer gravado fica marcado')
  FROM assistente_propostas WHERE cliente_id = 'CLI-T173-E' AND situacao = 'confirmada';
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-E', repeat('ab', 32), id::text)->>'erro') = 'ja_desfeita', 'desfaz uma vez só')
  FROM assistente_propostas WHERE cliente_id = 'CLI-T173-E' AND situacao = 'confirmada';
SELECT pg_temp.ok(rx_assistente_ajuste_desfaziveis('CLI-T173-E') = '[]'::jsonb, 'a mudança desfeita sai da lista');

-- o "desfaz" do WhatsApp: a última mudança gravada pelo WhatsApp
SELECT pg_temp.mudar('CLI-T173-G', '', 'salvar', '{"servicos":"Primeira"}', $q$UPDATE cadastro SET servicos = 'Primeira' WHERE cliente_id = 'CLI-T173-G'$q$) AS n1 \gset
SELECT rx_assistente_ajuste_gravada('CLI-T173-G', :'n1', 'confirmar', true);
SELECT pg_temp.mudar('CLI-T173-G', '', 'salvar', '{"formas_pagamento":"Pix"}', $q$UPDATE cadastro SET formas_pagamento = 'Pix' WHERE cliente_id = 'CLI-T173-G'$q$) AS n2 \gset
SELECT rx_assistente_ajuste_gravada('CLI-T173-G', :'n2', 'confirmar', true);
SELECT pg_temp.ok(r->>'proposta' = :'n2' AND r->'dados' = '{"formas_pagamento":""}'::jsonb, '"desfaz" pelo WhatsApp: a última mudança, só o campo dela')
  FROM (SELECT rx_assistente_ajuste_desfazer('CLI-T173-G', '', '') AS r) x;
SELECT pg_temp.ok(desfeita_por = 'whatsapp', 'fica quem pediu: o WhatsApp') FROM assistente_propostas WHERE id = :'n2'::bigint;
SELECT rx_assistente_ajuste_gravada('CLI-T173-G', :'n2', 'desfazer', false);   -- o 24 não gravou
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-G', repeat('ab', 32), '')->>'erro') = 'sem_mudanca', 'pelo painel, sem o número da mudança: nada');
-- "desfaz" com uma proposta esperando a confirmação: é um "não" a ela, e nada é desfeito
SELECT (rx_assistente_ajuste_propor('CLI-T173-G', '', 'rodada-g-0099', 'salvar', '{"convenios_parcerias":"Unimed"}', 'Convênios (Assistente › Valores, convênios e regras)', '(vazio)', 'Unimed')->'proposta') IS NOT NULL AS proposta_aberta;
SELECT pg_temp.ok(r->>'erro' = 'recusou' AND r->>'mensagem' = 'Certo, não mudei nada: Convênios continua como estava.', '"desfaz" com a proposta esperando: recusa a proposta, não desfaz a anterior')
  FROM (SELECT rx_assistente_ajuste_desfazer('CLI-T173-G', '', '') AS r) x;
SELECT pg_temp.ok(situacao = 'recusada', 'a proposta fica recusada') FROM assistente_propostas WHERE cliente_id = 'CLI-T173-G' AND rodada = 'rodada-g-0099';
SELECT pg_temp.ok(desfeita_em IS NULL AND desfazer_pedido_em IS NULL AND pg_temp.campo('CLI-T173-G', 'formas_pagamento') = 'Pix', 'a mudança anterior continua (não foi desfeita)')
  FROM assistente_propostas WHERE id = :'n2'::bigint;
SELECT pg_temp.ok((rx_assistente_ajuste_confirmar('CLI-T173-G', '', 'rodada-g-0100')->>'erro') = 'sem_proposta', 'a proposta recusada não se confirma depois');
-- mudou depois: não desfaz
UPDATE cadastro SET formas_pagamento = 'Pix e cartão' WHERE cliente_id = 'CLI-T173-G';
SELECT pg_temp.ok(r->>'erro' = 'mudou_depois' AND r->>'mensagem' LIKE '%Confira em Assistente › Sua clínica.', 'o ajuste mudou depois: não desfaz, e diz onde conferir')
  FROM (SELECT rx_assistente_ajuste_desfazer('CLI-T173-G', repeat('ab', 32), :'n2') AS r) x;
SELECT pg_temp.ok(NOT (rx_assistente_ajuste_desfaziveis('CLI-T173-G') @> jsonb_build_array(jsonb_build_object('proposta', :'n2'))), 'o ajuste que mudou depois sai da lista');
-- 24 horas
UPDATE assistente_propostas SET decidida_em = now() - interval '25 hours' WHERE id = :'n1'::bigint;
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-G', repeat('ab', 32), :'n1')->>'erro') = 'vencida', 'depois de 24 horas: não desfaz');
SELECT pg_temp.ok(NOT (rx_assistente_ajuste_desfaziveis('CLI-T173-G') @> jsonb_build_array(jsonb_build_object('proposta', :'n1'))), 'depois de 24 horas, sai da lista');
UPDATE assistente_propostas SET decidida_em = now() - interval '23 hours' WHERE id = :'n1'::bigint;
SELECT pg_temp.ok(rx_assistente_ajuste_desfaziveis('CLI-T173-G') @> jsonb_build_array(jsonb_build_object('proposta', :'n1')), 'com 23 horas: na lista');
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-G', repeat('ab', 32), :'n1')->>'ok') = 'true', 'com 23 horas: ainda desfaz (pelo painel, a mudança feita pelo WhatsApp)');

-- item novo: não desfaz
SELECT pg_temp.mudar('CLI-T173-G', '', 'agenda_medico_salvar', '{"nome":"Dra. Nova"}', NULL) AS n3 \gset
SELECT rx_assistente_ajuste_gravada('CLI-T173-G', :'n3', 'confirmar', true);
SELECT pg_temp.ok((rx_assistente_ajuste_desfazer('CLI-T173-G', repeat('ab', 32), :'n3')->>'erro') = 'criou', 'médico novo: não se desfaz pelo assistente');
SELECT pg_temp.ok(NOT (rx_assistente_ajuste_desfaziveis('CLI-T173-G') @> jsonb_build_array(jsonb_build_object('proposta', :'n3'))), 'médico novo: fora da lista');

-- os outros ajustes: perguntas frequentes, função do médico, tipo de consulta, horários e perguntas antes de agendar
INSERT INTO faq (categoria, pergunta, resposta) VALUES ('onb-CLI-T173-G-1', 'Tem estacionamento?', 'Sim, na frente.'), ('onb-CLI-T173-G-2', 'Aceita cartão?', 'Sim.');
SELECT pg_temp.mudar('CLI-T173-G', '', 'faq_salvar', '{"itens":[{"pergunta":"Nova?","resposta":"Sim."}]}',
  $q$DELETE FROM faq WHERE categoria LIKE 'onb-CLI-T173-G-%' AND pergunta = 'Aceita cartão?'$q$) AS n4 \gset
SELECT rx_assistente_ajuste_gravada('CLI-T173-G', :'n4', 'confirmar', true);
SELECT pg_temp.ok(jsonb_array_length(r->'dados'->'itens') = 2 AND (r->'dados'->'itens'->0) ? 'id' AND NOT ((r->'dados'->'itens'->1) ? 'id')
  AND r->'dados'->'itens'->1->>'pergunta' = 'Aceita cartão?', 'perguntas frequentes: a lista de antes volta; a que saiu volta sem o número antigo')
  FROM (SELECT rx_assistente_ajuste_desfazer('CLI-T173-G', repeat('ab', 32), :'n4') AS r) x;
INSERT INTO medicos (id, cliente_id, nome) VALUES (98731, 'CLI-T173-G', 'Dra. T173');
INSERT INTO tipos_consulta (id, cliente_id, medico_id, nome, duracao_min, link_pagamento) VALUES (98732, 'CLI-T173-G', 98731, 'Consulta', 30, 'https://pagamento.example/t173');
INSERT INTO grade_medicos (cliente_id, medico_id, dia_semana, hora_inicio, hora_fim) VALUES ('CLI-T173-G', 98731, 1, '08:00', '12:00');
INSERT INTO perguntas_preconsulta (id, cliente_id, texto, obrigatoria) VALUES (98733, 'CLI-T173-G', 'Tem alergia?', true);
SELECT pg_temp.ok(rx_assistente_ajuste_foto('CLI-T173-G', 'agenda_medico_funcao', '{"medico_id":"98731","funcao":"agendamento","ligado":false}')
  = '{"medico_id":"98731","funcao":"agendamento","ligado":true}'::jsonb
  AND rx_assistente_ajuste_foto('CLI-T173-G', 'agenda_medico_funcao', '{"medico_id":"98731","funcao":"paga_consultorio","ligado":true}')->>'ligado' = 'false',
  'função do médico sem registro: vale como no painel (a assistente marca ligada, paga no consultório desligada)');
SELECT pg_temp.ok(f->>'nome' = 'Consulta' AND (f->>'duracao_min')::int = 30 AND NOT (f ? 'link_pagamento') AND f::text NOT LIKE '%pagamento.example%',
  'tipo de consulta: o retrato vem sem o link de pagamento')
  FROM (SELECT rx_assistente_ajuste_foto('CLI-T173-G', 'agenda_tipo_salvar', '{"id":"98732","nome":"Retorno","duracao_min":20}') AS f) x;
SELECT pg_temp.ok(rx_assistente_ajuste_foto('CLI-T173-G', 'agenda_grade_medico_salvar', '{"medico_id":"98731","grade":[]}')
  = '{"medico_id":"98731","grade":[{"dia":1,"inicio":"08:00","fim":"12:00"}]}'::jsonb, 'horários do médico: o retrato no formato do pedido');
SELECT pg_temp.mudar('CLI-T173-G', '', 'agenda_pergunta_ativo', '{"id":"98733","ativo":false}',
  $q$UPDATE perguntas_preconsulta SET ativo = false WHERE id = 98733$q$) AS n5 \gset
SELECT rx_assistente_ajuste_gravada('CLI-T173-G', :'n5', 'confirmar', true);
SELECT pg_temp.ok(r->>'acao' = 'agenda_pergunta_ativo' AND r->'dados' = '{"id":"98733","ativo":true}'::jsonb, 'pergunta antes de agendar: volta a ficar ativa')
  FROM (SELECT rx_assistente_ajuste_desfazer('CLI-T173-G', repeat('ab', 32), :'n5') AS r) x;
SELECT pg_temp.ok(rx_assistente_ajuste_foto('CLI-T173-G', 'agenda_pergunta_salvar', '{"texto":"Nova"}') IS NULL, 'pergunta nova: sem retrato (não se desfaz)');

-- 7) a limpeza: 2 dias
UPDATE assistente_propostas SET criada_em = now() - interval '30 hours' WHERE id = :'n5'::bigint;
UPDATE assistente_propostas SET criada_em = now() - interval '3 days' WHERE id = :'n3'::bigint;
SELECT pg_temp.ok(rx_assistente_propostas_limpar() >= 1, 'a limpeza de todo dia (workflow 03) apaga as propostas de mais de 2 dias');
UPDATE assistente_propostas SET criada_em = now() - interval '3 days' WHERE id = :'n4'::bigint;
SELECT rx_assistente_ajuste_propor('CLI-T173-X', '', 'rodada-x-0001', 'salvar', '{"servicos":"x"}', 'x', 'a', 'b');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM assistente_propostas WHERE id = :'n4'::bigint), 'a proposta nova também limpa as de mais de 2 dias');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM assistente_propostas WHERE id = :'n5'::bigint) AND NOT EXISTS (SELECT 1 FROM assistente_propostas WHERE id = :'n3'::bigint),
  'a proposta de 30 horas fica (o "Desfazer" vale 24 horas da confirmação); a de 3 dias sai');

-- 8) os Termos v15
SELECT pg_temp.ok(publicada_em = '2026-12-10' AND mudancas->0->>'texto' LIKE '%assistente de gestão no Painel de Configuração passa a fazer parte de todos os planos%'
  AND mudancas::text LIKE '%20 perguntas por dia%' AND mudancas::text LIKE '%24 horas, menos a criação de um item novo%' AND mudancas::text LIKE '%alterado de novo depois%', 'os Termos v15: publicados em 10/12/2026, com o assistente em todos os planos')
  FROM termos_versoes WHERE versao = '2026-12-v15';
-- A contratação nova aceita a versão mais nova já publicada (a v15 neste PR; depois, a que vier), lida do banco.
SELECT pg_temp.ok(rx_termos_num(rx_termos_vigente()->>'versao') >= 15 AND rx_termos_vigente()->>'versao' =
  (SELECT versao FROM termos_versoes WHERE publicada_em <= (now() AT TIME ZONE 'America/Sao_Paulo')::date ORDER BY publicada_em DESC, rx_termos_num(versao) DESC LIMIT 1),
  'a contratação nova aceita a versão mais nova publicada (a v15 ou uma posterior)');
ROLLBACK;
