-- Teste do sql/307 (DEC-530): o "pare" e o "esquecer" que chegam atrasados. Num banco LOCAL com tudo aplicado (o banco-modelo dos cenários).
-- Tudo numa transação desfeita no fim; só dados inventados.
-- Confere:
--   1) para cada jeito de voltar (pedido, chat, teste ao vivo, cadastro novo, cadastro refeito com o mesmo e-mail, virou cliente, não voltou) e cada
--      motivo, o que fica no banco com o aviso atrasado é igual ao que fica com o aviso na hora, com o que o dono fez depois da volta;
--   2) o que fica tem base legal própria e é só do dono, e a pessoa continua bloqueada para a Maria;
--   3) o relógio com diferença não deixa dado de antes; o código citado é sempre de antes; o cadastro sem prova da data sai;
--   4) o repetido é 200, e o mesmo pedido por outro código da pessoa não apaga o que ficou;
--   5) o "Pediu para não chamar" da Central apaga tudo, como antes;
--   6) o nome, o e-mail e o WhatsApp do pedido de código (conta_codigos) saem com o resto, e a linha fica;
--   7) quem vira cliente no meio da saída não é tocado, nem a prova do aceite dele;
--   8) a hora muito velha (relógio quebrado) vale como 8 dias atrás: o cadastro de quem não voltou sai.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/46_saida_atrasada_sql307_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.saiu(p_ref text, p_motivo text, p_em timestamptz, p_id uuid DEFAULT gen_random_uuid()) RETURNS text LANGUAGE sql AS $$
  SELECT rx_maria_pessoa_saiu(repeat('e', 40), jsonb_build_object('versao', 1, 'tipo', 'pessoa.saiu', 'evento_id', p_id, 'ocorrido_em', to_char(p_em AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'ref_externa', p_ref,
    'pessoa', jsonb_build_object('telefone_hmac', repeat('0', 64)), 'dados', jsonb_build_object('motivo', p_motivo)))->>'codigo' $$;
CREATE FUNCTION pg_temp.conta(p_email text, p_nome text) RETURNS text LANGUAGE sql AS $$
  SELECT rx_conta('conta_pedir', jsonb_build_object('nome', p_nome, 'email', p_email, 'whatsapp', '41999993071', 'aceite', true, 'versao_termos', rx_termos_vigente()->>'versao',
    'versao_politica', rx_politica_vigente()->>'versao'), '9.9.7.1', 'iPhone · Safari') #>> '{resposta,ok}' $$;

DELETE FROM maria_saida; DELETE FROM maria_bloqueados; DELETE FROM mini_teste; DELETE FROM chat_pedidos; DELETE FROM pedidos_demonstracao; DELETE FROM cadastro; DELETE FROM crm_leads; DELETE FROM conta_codigos;
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('tela_leads_crm', 'crm_maria', 'crm_procurados');
INSERT INTO config_segredos (nome, valor) VALUES ('maria_saida_chave_sha256', encode(sha256(convert_to(repeat('e', 40), 'UTF8')), 'hex')) ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;

-- O que há da pessoa antes da saída: um pedido e um cadastro parado, o lead, a nota do dono e o que a Maria contou.
CREATE FUNCTION pg_temp.antes() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO pedidos_demonstracao (id, nome, clinica, email, telefone, sistema_atual, criado_em) VALUES (3071, 'Ana antiga', 'Clínica Antiga', 'ana@exemplo.com.br', '41999993071', 'Sistema antigo', now() - interval '25 days');
  INSERT INTO cadastro (cliente_id, status, ativo, telefone, email, representante_nome, _nome_fantasia, _cidade, descricao_curta, aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto, atualizado_em)
  VALUES ('CLI-901', 'Lead sem aceite', 'NAO', '41999993071', 'ana@exemplo.com.br', 'Ana antiga', 'Clínica Antiga', 'Vila Antiga', 'Descrição antiga', 'SIM', '2026-01-02 10:00:00', 'o texto antigo', '2026-01-02');
  UPDATE maria_saida SET criado_em = now() - interval '25 days';
  INSERT INTO conta_codigos (email_hash, cliente_id, codigo_hash, aceite, criado_em, expira_em, ip) VALUES (rx_central_sha('ana@exemplo.com.br'), 'CLI-901', 'x',
    '{"versao_termos": "1", "ip": "9.9.7.2", "nome": "Ana antiga", "email": "ana@exemplo.com.br", "whatsapp": "41999993071"}', now() - interval '25 days', now() - interval '25 days', '9.9.7.2');
  INSERT INTO maria_lead_eventos (evento_id, conteudo, ref_externa, situacao, ocorrido_em) VALUES (gen_random_uuid(), 'x', '3071', 'respondeu', now() - interval '20 days');
  PERFORM rx_crm_sincronizar();
  UPDATE crm_leads SET criado_em = now() - interval '25 days', proposta_em = now() - interval '20 days', acao = 'outra', acao_nota = 'ação antiga', acao_em = current_date, acao_id = 1, dono = 'jean';
  INSERT INTO crm_atividades (lead_id, quem, o_que, texto, em) SELECT id, 'jean', 'nota', 'nota antiga', now() - interval '20 days' FROM crm_leads;
END $$;
-- A volta, 2 dias atrás (a do cadastro, agora: a função de verdade grava a hora dela), e o que o dono fez depois.
CREATE FUNCTION pg_temp.volta(p_caso text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_em timestamptz := now() - interval '2 days';
BEGIN
  IF p_caso = 'pedido' THEN INSERT INTO pedidos_demonstracao (id, nome, clinica, email, telefone, criado_em) VALUES (3072, 'Ana nova', 'Clínica Nova', 'ana@exemplo.com.br', '41999993071', v_em);
  ELSIF p_caso = 'chat' THEN INSERT INTO chat_pedidos (codigo, nome, telefone, duvida, base_legal, criado_em) VALUES ('CHAT-3072', 'Ana nova', '41999993071', 'Quanto custa?', 'pedido_do_titular', v_em);
  ELSIF p_caso = 'teste' THEN INSERT INTO mini_teste (telefone, clinica, especialidade, n_msgs, nome, criado_em) VALUES ('41999993071', '', 'odontologia', 3, 'Ana nova', v_em);
  ELSIF p_caso = 'cadastro' THEN PERFORM pg_temp.ok(pg_temp.conta('nova@exemplo.com.br', 'Ana nova') = 'true', 'o cadastro novo entra');
  ELSIF p_caso = 'refeito' THEN PERFORM pg_temp.ok(pg_temp.conta('ana@exemplo.com.br', 'Ana nova') = 'true', 'o cadastro refeito entra');
  ELSIF p_caso = 'cliente' THEN
    INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, valor_mensal, data_aceite, data_golive, asaas_ultimo_pagamento, telefone, email, _nome_fantasia, representante_nome) VALUES
      ('CLI-902', 'Ativo', 'SIM', 'contratado', 'Essencial', '299', to_char(v_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'), to_char(rx_central_hoje() - 1, 'YYYY-MM-DD'), to_char(rx_central_hoje(), 'YYYY-MM-DD'), '41999993071', 'nova@exemplo.com.br', 'Clínica Nova', 'Ana nova');
  END IF;
  PERFORM rx_crm_sincronizar();
  INSERT INTO crm_atividades (lead_id, quem, o_que, texto, em) SELECT l.id, 'jean', x.o_que, x.texto, now() + interval '1 minute' FROM crm_leads l, (VALUES ('nota', 'nota nova'), ('acao_mudou', NULL)) x(o_que, texto) WHERE p_caso <> 'nada';
  UPDATE crm_leads SET acao = 'ligar', acao_nota = 'ação nova', acao_em = current_date, acao_id = 2, dono = 'jean', jean_motivo = 'eu_quis', jean_por = 'jean' WHERE p_caso <> 'nada';
END $$;
-- Tudo o que o banco guarda da pessoa, sem os códigos nem as horas (o LEAD- e o CLI- podem mudar).
CREATE FUNCTION pg_temp.foto() RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object(
    'site', (SELECT jsonb_agg(DISTINCT x) FROM (SELECT nome || '|' || clinica || '|' || email || '|' || telefone || '|' || sistema_atual AS x FROM pedidos_demonstracao UNION ALL SELECT concat_ws('|', nome, telefone, duvida) FROM chat_pedidos
              UNION ALL SELECT nome || '|' || telefone FROM mini_teste UNION ALL SELECT concat_ws('|', status, representante_nome, email, telefone, _nome_fantasia, _cidade, descricao_curta, aceite_whatsapp, aceite_whatsapp_texto) FROM cadastro WHERE status <> 'Dados apagados') y WHERE x ~ '[a-z0-9]'),
    'apagado_inteiro', (SELECT COALESCE(bool_and(c.representante_nome || c.email || c.telefone || c._nome_fantasia || c._cidade || c.descricao_curta = ''), true) FROM cadastro c WHERE status = 'Dados apagados'),
    'codigos', (SELECT jsonb_agg(concat_ws('|', aceite->>'nome', aceite->>'email', aceite->>'whatsapp') ORDER BY criado_em) FROM conta_codigos),
    'leads', (SELECT jsonb_agg(jsonb_build_object('chave', l.chave, 'fontes', (SELECT jsonb_agg(left(r, 1) ORDER BY r) FROM unnest(l.refs) r), 'conta', l.cliente_id IS NOT NULL, 'so_jean', l.so_jean, 'dono', l.dono, 'base', l.base_legal, 'origem', l.origem,
              'quadro', l.quadro, 'coluna', l.coluna, 'etapa', l.etapa_codigo, 'proposta', l.proposta_em, 'conversou', l.conversou_em, 'acao', l.acao, 'nota', l.acao_nota, 'motivo', l.jean_motivo,
              'feito', (SELECT jsonb_agg(concat_ws(' ', a.quem, a.o_que, a.texto) ORDER BY a.o_que) FROM crm_atividades a WHERE a.lead_id = l.id))) FROM crm_leads l),
    'fila', (SELECT count(*) FROM maria_saida WHERE estado = 'pendente' AND tipo NOT LIKE 'crm.%'), 'contou', (SELECT count(*) FROM maria_lead_eventos WHERE ref_externa = '3071'),
    'telefone_bloqueado', rx_maria_bloqueado(NULL, '41999993071'), 'perdidos', (SELECT sum(n) FROM crm_saidas)) $$;
-- As duas ordens. Cada rodada se desfaz e devolve só a foto. "Na hora": a saída é recebida antes da volta, e o bloqueio fica com 5 dias.
CREATE FUNCTION pg_temp.rodada(p_caso text, p_motivo text, p_atrasado boolean, p_ref text DEFAULT '3071') RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    PERFORM pg_temp.antes();
    IF p_atrasado THEN
      PERFORM pg_temp.volta(p_caso);
      IF pg_temp.saiu(p_ref, p_motivo, now() - interval '5 days') <> '202' THEN RAISE EXCEPTION 'não aceitou'; END IF;
    ELSE
      IF pg_temp.saiu(p_ref, p_motivo, now()) <> '202' THEN RAISE EXCEPTION 'não aceitou'; END IF;
      UPDATE maria_bloqueados SET desde = now() - interval '5 days';
      PERFORM pg_temp.volta(p_caso);
    END IF;
    PERFORM rx_crm_sincronizar();
    v := pg_temp.foto()::text;
    RAISE EXCEPTION USING ERRCODE = 'RX307', MESSAGE = v;
  EXCEPTION WHEN SQLSTATE 'RX307' THEN RETURN SQLERRM::jsonb; END;
END $$;

-- ---------- 1) e 2) na hora e atrasado, para cada volta e motivo
CREATE TEMP TABLE r AS SELECT c.caso, m.motivo, ref.ref, pg_temp.rodada(c.caso, m.motivo, false, ref.ref) AS na_hora, pg_temp.rodada(c.caso, m.motivo, true, ref.ref) AS atrasado
  FROM (VALUES ('pedido'), ('chat'), ('teste'), ('cadastro'), ('refeito'), ('cliente'), ('nada')) c(caso), (VALUES ('pare'), ('esquecer')) m(motivo), (VALUES ('3071'), ('CLI-901')) ref(ref);
\if :{?mostrar}
SELECT caso, motivo, ref, na_hora = atrasado AS igual, jsonb_pretty(na_hora) AS na_hora, jsonb_pretty(atrasado) AS atrasado FROM r ORDER BY 1, 2, 3;
\endif
SELECT pg_temp.ok(na_hora = atrasado, format('%s, "%s" pelo código %s: atrasado fica igual a na hora', caso, motivo, ref)) FROM r ORDER BY caso, motivo, ref;
SELECT pg_temp.ok(count(*) = 28 AND bool_and(na_hora::text !~* 'antig' AND atrasado::text !~* 'antig'), 'nada de antes sobra, nem do pedido, nem do cadastro, nem do que o dono anotou') FROM r;
SELECT pg_temp.ok(bool_and(atrasado->'site' #>> '{0}' ~ 'Ana nova' AND jsonb_array_length(atrasado->'leads') = 1 AND atrasado #>> '{leads,0,so_jean}' = 'true' AND atrasado #>> '{leads,0,dono}' = 'jean'
  AND atrasado #>> '{leads,0,nota}' = 'ação nova' AND atrasado #> '{leads,0,feito}' = '["jean acao_mudou", "jean nota nota nova"]'), 'quem voltou fica, só com o dono, com o que ele fez depois') FROM r WHERE caso <> 'nada';
SELECT pg_temp.ok(bool_and(atrasado #>> '{leads,0,base}' = CASE caso WHEN 'cliente' THEN 'contrato' ELSE 'pedido_do_titular' END), 'o que fica tem base legal própria: o pedido novo ou o contrato') FROM r WHERE caso <> 'nada';
SELECT pg_temp.ok(bool_and(atrasado->>'site' IS NULL AND atrasado->>'leads' IS NULL AND atrasado->>'apagado_inteiro' = 'true'), 'quem não voltou sai inteiro') FROM r WHERE caso = 'nada';
SELECT pg_temp.ok(bool_and(atrasado->>'telefone_bloqueado' = 'true' AND atrasado->>'fila' = '0' AND atrasado->>'contou' = '0'), 'e em todos a Maria continua sem poder chamar, e nada fica na fila dela') FROM r;
SELECT pg_temp.ok(bool_and(atrasado->'codigos' = CASE caso WHEN 'cadastro' THEN '["", "Ana nova|nova@exemplo.com.br|41999993071"]' WHEN 'refeito' THEN '["", "Ana nova|ana@exemplo.com.br|41999993071"]' ELSE '[""]' END::jsonb),
  'do pedido de código de antes sai quem é a pessoa, e a linha fica; o de depois fica inteiro') FROM r;

-- ---------- 3) o relógio, o código citado e o cadastro sem prova
INSERT INTO pedidos_demonstracao (id, nome, telefone, criado_em) VALUES (3080, 'Bia antiga', '41999993080', now() - interval '5 days'), (3081, 'Bia antiga', '41999993080', now() - interval '5 days' + interval '1 minute'),
  (3082, 'Bia nova', '41999993080', now() - interval '5 days' + interval '3 minutes');
SELECT pg_temp.ok(pg_temp.saiu('3080', 'esquecer', now() - interval '5 days' - interval '30 seconds') = '202', 'a saída com o relógio da Maria 30 segundos atrás');
SELECT pg_temp.ok((SELECT string_agg(nome, ',' ORDER BY id) FROM pedidos_demonstracao WHERE id BETWEEN 3080 AND 3082) = ',,Bia nova', 'sai o que é de até 2 minutos depois; o seguinte fica');
INSERT INTO pedidos_demonstracao (id, nome, telefone, criado_em) VALUES (3083, 'Caio antigo', '41999993083', now() - interval '1 day');
SELECT pg_temp.ok(pg_temp.saiu('3083', 'esquecer', now() - interval '5 days') = '202', 'aceita');
SELECT pg_temp.ok((SELECT nome || telefone FROM pedidos_demonstracao WHERE id = 3083) = '', 'o código que a Maria citou é de antes, diga o relógio o que disser');
INSERT INTO pedidos_demonstracao (id, nome, telefone, criado_em) VALUES (3084, 'Davi antigo', '41999993084', now() - interval '9 days');
INSERT INTO cadastro (cliente_id, status, ativo, telefone, email, representante_nome, atualizado_em) VALUES ('CLI-904', 'Lead sem aceite', 'NAO', '41999993084', 'davi@exemplo.com.br', 'Davi antigo', to_char(rx_central_hoje(), 'YYYY-MM-DD'));
DELETE FROM maria_saida WHERE ref_externa = 'CLI-904';
SELECT pg_temp.ok(pg_temp.saiu('3084', 'esquecer', now() - interval '5 days') = '202', 'aceita');
SELECT pg_temp.ok((SELECT status || representante_nome || email FROM cadastro WHERE cliente_id = 'CLI-904') = 'Dados apagados', 'o cadastro mexido depois, sem prova de que a pessoa voltou, sai');
SELECT pg_temp.ok(pg_temp.saiu('3082', 'pare', now() + interval '3 hours') = '202', 'aceita');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_bloqueados WHERE desde > now()), 'a hora no futuro vale como agora');

-- ---------- 4) o repetido e o segundo código da mesma pessoa
SELECT pg_temp.antes(); SELECT pg_temp.volta('refeito'); INSERT INTO pedidos_demonstracao (id, nome, email, telefone, criado_em) VALUES (3073, 'Ana nova', 'ana@exemplo.com.br', '41999993071', now() - interval '2 days'); SELECT rx_crm_sincronizar();
CREATE TEMP TABLE lead AS SELECT codigo FROM crm_leads WHERE chave = 't5541999993071';
SELECT pg_temp.ok(pg_temp.saiu('3071', 'esquecer', now() - interval '5 days', '00000000-0000-4000-8000-000000003071') = '202', 'a primeira');
CREATE TEMP TABLE depois AS SELECT pg_temp.foto() - 'perdidos' AS f, (SELECT codigo FROM crm_leads WHERE chave = 't5541999993071') AS lead;
SELECT pg_temp.ok(pg_temp.saiu('3071', 'esquecer', now() - interval '5 days', '00000000-0000-4000-8000-000000003071') = '200', 'aceita');
SELECT pg_temp.ok(pg_temp.foto() - 'perdidos' = (SELECT f FROM depois), 'o repetido: 200, e nada muda');
SELECT pg_temp.ok(pg_temp.saiu('CLI-901', 'esquecer', now() - interval '5 days') || pg_temp.saiu((SELECT codigo FROM lead), 'esquecer', now() - interval '5 days') = '202202', 'aceita');
SELECT pg_temp.ok(pg_temp.foto() - 'perdidos' = (SELECT f FROM depois)
  AND (SELECT codigo FROM crm_leads WHERE chave = 't5541999993071') = (SELECT lead FROM depois), 'o mesmo pedido pelos outros códigos dela: 202, e o que ficou, com o mesmo lead, não muda');

-- ---------- 5) pela Central, tudo sai
SELECT pg_temp.ok(rx_crm_esquecer((SELECT id FROM crm_leads WHERE chave = 't5541999993071'), 'pare', 'jean'), 'aceita');
SELECT pg_temp.ok((SELECT nome FROM pedidos_demonstracao WHERE id = 3073) = '' AND (SELECT status FROM cadastro WHERE cliente_id = 'CLI-901') = 'Dados apagados'
  AND (SELECT count(*) = 2 AND bool_and(NOT aceite ?| ARRAY['nome', 'email', 'whatsapp'] AND aceite ? 'versao_termos') FROM conta_codigos WHERE cliente_id = 'CLI-901'), 'o "Pediu para não chamar" apaga tudo, como antes');
-- ---------- 7) a corrida: a pessoa cria a conta depois de a saída ler o lead (o lead ainda aponta para o cadastro parado)
CREATE FUNCTION pg_temp.corrida(p_ate timestamptz, p_refeito boolean) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    DELETE FROM crm_leads; DELETE FROM cadastro; DELETE FROM pedidos_demonstracao; DELETE FROM conta_codigos; DELETE FROM maria_bloqueados;
    PERFORM pg_temp.antes(); IF p_refeito THEN PERFORM pg_temp.volta('refeito'); END IF;
    UPDATE cadastro SET _cidade = 'Vila da Conta', data_aceite = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS'), status = 'Em teste', modalidade = 'teste' WHERE cliente_id = 'CLI-901';
    PERFORM pg_temp.ok((SELECT 'c-CLI-901' = ANY (refs) FROM crm_leads), 'o lead ainda aponta para o cadastro parado');
    PERFORM rx_crm_esquecer((SELECT id FROM crm_leads), 'esquecer', 'maria', '3071', '41999993071', p_ate);
    SELECT concat_ws('|', c.status, c.representante_nome, c._cidade, c.aceite_whatsapp, (SELECT count(*) FROM conta_codigos WHERE aceite ?& ARRAY['nome', 'email', 'whatsapp'])) INTO v FROM cadastro c WHERE cliente_id = 'CLI-901';
    RAISE EXCEPTION USING ERRCODE = 'RX307', MESSAGE = v;
  EXCEPTION WHEN SQLSTATE 'RX307' THEN RETURN SQLERRM; END;
END $$;
SELECT pg_temp.ok(pg_temp.corrida(now() - interval '5 days', true) = 'Em teste|Ana nova|Vila da Conta|SIM|2', 'o cadastro refeito que virou conta na corrida não é tocado, nem a prova do aceite');
SELECT pg_temp.ok(pg_temp.corrida(now(), false) = 'Em teste|Ana antiga|Vila da Conta|SIM|1', 'nem o que não foi refeito');

-- ---------- 8) o relógio quebrado: o cadastro nasceu há 20 dias (com a prova da data), e a hora da saída vem de 1970
CREATE FUNCTION pg_temp.quebrado(p_em timestamptz, p_nasceu interval) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    INSERT INTO cadastro (cliente_id, status, ativo, telefone, email, representante_nome, atualizado_em) VALUES ('CLI-905', 'Lead sem aceite', 'NAO', '41999993085', 'eva@exemplo.com.br', 'Eva', to_char(now() - p_nasceu, 'YYYY-MM-DD'));
    DELETE FROM maria_saida WHERE ref_externa = 'CLI-905';
    INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo, criado_em) VALUES (gen_random_uuid(), 'ficha.iniciada', 'CLI-905', '{}', now() - p_nasceu);
    PERFORM pg_temp.ok(pg_temp.saiu('CLI-905', 'esquecer', p_em) = '202', 'aceita');
    SELECT concat_ws('|', status, representante_nome, email) INTO v FROM cadastro WHERE cliente_id = 'CLI-905';
    RAISE EXCEPTION USING ERRCODE = 'RX307', MESSAGE = v;
  EXCEPTION WHEN SQLSTATE 'RX307' THEN RETURN SQLERRM; END;
END $$;
SELECT pg_temp.ok(pg_temp.quebrado('1970-01-01 00:00+00', '20 days') = 'Dados apagados||', 'a hora de 1970: o cadastro de quem não voltou sai');
SELECT pg_temp.ok(pg_temp.quebrado(now() - interval '7 days', '6 days') = 'Lead sem aceite|Eva|eva@exemplo.com.br', 'o aviso de 7 dias atrás, o mais velho que a Maria reenvia, ainda guarda o cadastro de depois');
ROLLBACK;
