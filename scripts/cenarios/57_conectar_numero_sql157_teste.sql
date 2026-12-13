-- Teste do sql/157 (o número que vai atender, escolhido no "Conectar o WhatsApp" do primeiro acesso, DEC-310). Num banco
-- LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação
-- desfeita no fim; clínicas, pessoas e números inventados.
-- Confere: o número escolhido vira o WhatsApp da clínica (numero_whatsapp, com o 55) e o do cadastro (telefone) fica como
-- o contato de quem criou a conta; o número com o 55, com máscara ou sem o DDD; só o dono, pela sessão, e só antes do
-- go-live; o DDD sem zero e o 9 na frente do celular; o limite de pedidos (5 por hora e 10 por dia por clínica, antes da
-- regra do teste); e o teste grátis conta pelo número que vai atender: o número que já fez um teste noutro cadastro é recusado,
-- e o número escolhido passa a contar para o criar a conta de outra pessoa (rx_conta_whatsapp_usado, DEC-280).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/57_conectar_numero_sql157_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.sessao(p_cliente text, p_papel text, p_token text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES (p_cliente, lower(p_cliente) || '-' || p_papel || '@clinica-t157.test', p_papel);
  INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em, como)
    SELECT rx_central_sha(p_token), id, cliente_id, now() + interval '8 hours', 'codigo' FROM painel_usuarios
     WHERE cliente_id = p_cliente AND papel = p_papel;
$$;
-- Zera a contagem dos pedidos das clínicas do teste (cada parte começa sem pedidos).
CREATE FUNCTION pg_temp.zerar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM painel_registro WHERE evento = 'conexao_numero' AND cliente_id LIKE 'CLI-T157-%';
$$;
CREATE FUNCTION pg_temp.pedidos(p_cliente text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM painel_registro WHERE evento = 'conexao_numero' AND cliente_id = p_cliente;
$$;
CREATE FUNCTION pg_temp.cad(p_cliente text, p_campo text) RETURNS text LANGUAGE sql AS $$
  SELECT to_jsonb(c)->>p_campo FROM cadastro c WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
$$;

-- W: a conta nova no "Conectar o WhatsApp" (em teste, sem go-live), com o celular da dona no cadastro, copiado pelo mínimo
-- para o WhatsApp da clínica (o caso real). U: outra clínica, que já testou com o número 41 97777-0303 e foi ao ar.
-- L: a conta nova já no ar. C: o cadastro antigo contratado (sem teste), no conectar.
INSERT INTO cadastro (cliente_id, email, telefone, numero_whatsapp, status, ativo, modalidade, plano, data_golive, onboarding_status)
VALUES ('CLI-T157-W', 'w@clinica-t157.test', '41999990101', '41999990101', 'Em implantação', 'NAO', 'teste', '', '', 'Concluido'),
       ('CLI-T157-U', 'u@clinica-t157.test', '41966660909', '5541977770303', 'Ativo', 'SIM', 'teste', 'Essencial', '2026-11-30', 'Concluido'),
       ('CLI-T157-L', 'l@clinica-t157.test', '41955550505', '5541955550606', 'Ativo', 'SIM', 'teste', '', '2026-12-01', 'Concluido'),
       ('CLI-T157-C', 'c@clinica-t157.test', '41944440404', '', 'Em implantação', 'NAO', 'contratado', 'Essencial', '', 'Concluido');
SELECT pg_temp.sessao('CLI-T157-' || x, 'dono', repeat(t, 32)) FROM (VALUES ('W', 'a1'), ('L', 'b1'), ('C', 'c1')) v(x, t);
SELECT pg_temp.sessao('CLI-T157-W', 'equipe', repeat('e1', 32));

-- 1) Sem número: nada muda (o pedido do código segue como antes).
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '') IS NULL AND rx_conexao_numero(repeat('a1', 32), NULL) IS NULL
  AND pg_temp.cad('CLI-T157-W', 'numero_whatsapp') = '41999990101', 'sem número, a função não muda nada');

-- 2) Quem pode: só o dono, pela sessão.
SELECT pg_temp.ok(rx_conexao_numero(repeat('e1', 32), '41988880202')->>'ok' = 'false', 'a equipe não escolhe o número');
SELECT pg_temp.ok(rx_conexao_numero(repeat('ff', 32), '41988880202')->>'mensagem' LIKE 'Sua entrada no painel venceu.%', 'sem sessão válida, recusado (a entrada venceu)');
SELECT pg_temp.ok(rx_conexao_numero('', '41988880202')->>'ok' = 'false', 'sem sessão nenhuma (o link de conexão), recusado');
SELECT pg_temp.ok(pg_temp.cad('CLI-T157-W', 'numero_whatsapp') = '41999990101', 'e nada foi gravado');

-- 3) O número escrito errado.
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '9999-0000')->>'campo' = 'numero', 'sem o DDD, recusado no campo do número');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '0199999-0000')->>'ok' = 'false', 'o DDD não começa com zero');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '40999990000')->>'campo' = 'numero', 'o DDD não termina em zero');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41888880202')->>'campo' = 'numero', 'com 11 dígitos, o número começa com 9 (o celular)');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '5541888880202')->>'campo' = 'numero', 'com o 55 também');
SELECT pg_temp.ok(pg_temp.pedidos('CLI-T157-W') = 0 AND pg_temp.pedidos('CLI-T157-C') = 0, 'o número escrito errado, a equipe e a sessão vencida não contam pedido (nada sai à Evolution)');

-- 4) O número escolhido vira o WhatsApp da clínica; o do cadastro fica como o contato da dona.
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '(41) 98888-0202') = '{"ok": true, "numero": "5541988880202"}'::jsonb,
  'o número escolhido, com máscara, volta só com dígitos e o 55');
SELECT pg_temp.ok(pg_temp.cad('CLI-T157-W', 'numero_whatsapp') = '5541988880202', 'o número escolhido vira o WhatsApp da clínica');
SELECT pg_temp.ok(pg_temp.cad('CLI-T157-W', 'telefone') = '41999990101', 'o WhatsApp do cadastro fica como o contato da dona (o telefone)');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '+55 41 98888-0303')->>'numero' = '5541988880303'
  AND pg_temp.cad('CLI-T157-W', 'numero_whatsapp') = '5541988880303', 'com o +55 na frente, também; escolher de novo troca o número');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41999990101')->>'ok' = 'true' AND pg_temp.cad('CLI-T157-W', 'numero_whatsapp') = '5541999990101',
  'o próprio número do cadastro também pode ser o que atende');

-- 5) Um teste por WhatsApp, pelo número que vai atender.
SELECT pg_temp.zerar();
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '(41) 97777-0303') @> '{"ok": false, "campo": "numero", "whatsapp_repetido": true}'::jsonb,
  'o número que já fez um teste noutra clínica é recusado');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '(41) 97777-0303')->>'mensagem' LIKE 'Não deu para começar um teste novo com este WhatsApp.%',
  'com a mesma frase do criar a conta, sem dizer de quem é');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41 7777-0303')->>'ok' = 'false', 'sem o 9 da frente, é o mesmo número (o DDD e os 8 últimos)');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41966660909')->>'ok' = 'false', 'o número de contato de outra clínica que testou também conta');
SELECT pg_temp.ok(pg_temp.cad('CLI-T157-W', 'numero_whatsapp') = '5541999990101', 'recusado, o WhatsApp da clínica fica o de antes');
SELECT rx_conexao_numero(repeat('a1', 32), '41988880202');
SELECT pg_temp.ok(rx_conta_whatsapp_usado('(41) 98888-0202', NULL), 'o número escolhido passa a contar: o criar a conta de outra pessoa com ele é recusado');
SELECT pg_temp.ok(rx_conta_whatsapp_usado('41999990101', NULL), 'e o WhatsApp do cadastro (o contato da dona) continua contando');
SELECT pg_temp.ok(NOT rx_conta_whatsapp_usado('41988880202', 'CLI-T157-W'), 'fora o próprio cadastro');
-- O contratado do cadastro antigo não tem teste: escolhe o número sem a regra do teste.
SELECT pg_temp.ok(rx_conexao_numero(repeat('c1', 32), '41977770303')->>'ok' = 'true' AND pg_temp.cad('CLI-T157-C', 'numero_whatsapp') = '5541977770303',
  'o contratado (sem teste) escolhe o número sem a regra do teste grátis');

-- 6) O limite de pedidos: 5 por hora e 10 por dia por clínica, contados também quando o número é recusado pela regra
-- do teste (para não servir para descobrir quais números já testaram).
SELECT pg_temp.zerar();
SELECT rx_conexao_numero(repeat('a1', 32), '4197777030' || n) FROM generate_series(1, 2) n;
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41977770303')->>'whatsapp_repetido' = 'true', 'o número repetido, recusado, conta pedido');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41988880404')->>'ok' = 'true', 'o 4º pedido da hora passa');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41988880505')->>'ok' = 'true' AND pg_temp.pedidos('CLI-T157-W') = 5, 'o 5º também; 5 pedidos contados');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41988880606') = '{"ok": false, "campo": "numero", "limite": true, "mensagem": "Muitas tentativas. Tente de novo daqui a uma hora."}'::jsonb,
  'o 6º da hora é recusado no campo do número');
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41977770303') ? 'limite' AND NOT (rx_conexao_numero(repeat('a1', 32), '41977770303') ? 'whatsapp_repetido'),
  'passado o limite, o número repetido não é mais conferido (não dá para descobrir quais números testaram)');
SELECT pg_temp.ok(pg_temp.cad('CLI-T157-W', 'numero_whatsapp') = '5541988880505' AND pg_temp.pedidos('CLI-T157-W') = 5,
  'a recusa pelo limite não grava o número nem conta pedido');
SELECT pg_temp.ok(rx_conexao_numero(repeat('c1', 32), '41988880707')->>'ok' = 'true', 'o limite é por clínica: a outra clínica pede normalmente');
-- Uma hora depois, volta a pedir, até 10 no dia.
UPDATE painel_registro SET quando = quando - interval '2 hours' WHERE evento = 'conexao_numero' AND cliente_id = 'CLI-T157-W';
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '4198888' || (1000 + n)::text)->>'ok' = 'true', 'uma hora depois, pede de novo (' || (5 + n) || 'º do dia)')
  FROM generate_series(1, 5) n;
UPDATE painel_registro SET quando = quando - interval '2 hours' WHERE evento = 'conexao_numero' AND cliente_id = 'CLI-T157-W';
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41988882000')->>'mensagem' = 'Muitas tentativas hoje. Tente de novo amanhã.', 'o 11º do dia é recusado');
UPDATE painel_registro SET quando = quando - interval '1 day' WHERE evento = 'conexao_numero' AND cliente_id = 'CLI-T157-W';
SELECT pg_temp.ok(rx_conexao_numero(repeat('a1', 32), '41988882000')->>'ok' = 'true', 'no dia seguinte, pede de novo');
SELECT pg_temp.ok((SELECT detalhe = '{"final": "2000"}'::jsonb FROM painel_registro WHERE evento = 'conexao_numero' AND cliente_id = 'CLI-T157-W' ORDER BY id DESC LIMIT 1),
  'o registro guarda só os 4 últimos dígitos');

-- 7) Depois do go-live, o número não muda por aqui (é o que está conectado).
SELECT pg_temp.ok(rx_conexao_numero(repeat('b1', 32), '41922220202')->>'ok' = 'false' AND pg_temp.cad('CLI-T157-L', 'numero_whatsapp') = '5541955550606',
  'no ar, o número não muda pela escolha');
SELECT pg_temp.ok((SELECT provolatile FROM pg_proc WHERE proname = 'rx_conexao_numero') = 'v', 'a rx_conexao_numero é volátil (grava)');
ROLLBACK;
