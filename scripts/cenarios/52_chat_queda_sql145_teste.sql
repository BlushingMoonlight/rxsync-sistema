-- Teste do sql/145 (DEC-293): o chat do site só cai com a fila de verdade parada, e a queda avisa uma vez por hora. Num
-- banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do
-- repositório (o \i). Tudo roda numa transação desfeita no fim; os eventos são inventados (sem pessoa) e a URL e a chave
-- da Maria são de mentira.
-- Confere: 1 pendente com 15 minutos, no ar; 2 com mais de 10 minutos, fora; 1 com 31 minutos, fora; 1 com 3 horas, no
-- ar; o chat.iniciado fora da lista, a URL ou a chave faltando, fora e sem aviso; o aviso sai uma vez, não repete dentro
-- da hora e volta depois de 1 hora; a resposta ao site (o maria) e a rota da rx_chat_pedido_gravar seguem a regra; o
-- sql/145 roda de novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/52_chat_queda_sql145_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
-- Um chat.iniciado pendente criado há p_min minutos (sem corpo de pessoa; a próxima tentativa longe, como um 5xx).
CREATE FUNCTION pg_temp.pendente(p_min int) RETURNS void LANGUAGE sql AS $$
  INSERT INTO maria_saida (tipo, ref_externa, corpo, criado_em, proxima_em)
  VALUES ('chat.iniciado', 'CHAT-T145-' || p_min, '{}', now() - make_interval(mins => p_min), now() + interval '1 hour') $$;
CREATE FUNCTION pg_temp.no_ar() RETURNS boolean LANGUAGE sql AS $$ SELECT (rx_chat_estado()->>'maria')::boolean $$;
CREATE FUNCTION pg_temp.motivo() RETURNS text LANGUAGE sql AS $$ SELECT rx_chat_estado()->>'motivo' $$;
CREATE FUNCTION pg_temp.avisos() RETURNS int LANGUAGE sql AS $$ SELECT count(*)::int FROM rx_chat_queda_aviso() $$;
CREATE FUNCTION pg_temp.limpar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM maria_saida; DELETE FROM estado_workflows WHERE workflow = '44_chat_queda' $$;

-- O sql/145 roda de novo sem erro.
\i sql/145_chat_queda.sql

-- Ligado e com a Maria configurada (o chat.iniciado já está na lista no banco-modelo, sql/144).
DELETE FROM maria_saida; DELETE FROM chat_pedidos;
INSERT INTO config_segredos (nome, valor) VALUES ('maria_url', 'https://maria.exemplo.invalid'), ('maria_eventos_chave', repeat('k', 40))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
SELECT pg_temp.ok(pg_temp.no_ar() AND pg_temp.motivo() = 'no_ar', 'fila vazia: no ar');

-- 1) Um pendente com 15 minutos: no ar (antes, a regra de 1 pedido com 10 minutos derrubava).
SELECT pg_temp.pendente(15);
SELECT pg_temp.ok(pg_temp.no_ar(), '1 pendente com 15 minutos: no ar');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'e nenhum aviso');
-- Com um mais novo que 10 minutos junto, ainda no ar.
SELECT pg_temp.pendente(5);
SELECT pg_temp.ok(pg_temp.no_ar(), '1 com 15 minutos e 1 com 5: no ar');

-- 2) Dois com mais de 10 minutos: fora, pela fila.
SELECT pg_temp.limpar(); SELECT pg_temp.pendente(11); SELECT pg_temp.pendente(12);
SELECT pg_temp.ok(NOT pg_temp.no_ar() AND pg_temp.motivo() = 'fila_parada', '2 pendentes com mais de 10 minutos: fora (fila_parada)');
SELECT pg_temp.ok((SELECT (x->>'esperando')::int = 2 AND (x->>'minutos')::int = 12 FROM rx_chat_estado() x),
                  'o estado diz quantos esperam (2) e há quanto tempo (12 minutos)');
SELECT pg_temp.ok(rx_chat_pedido_gravar(jsonb_build_object('nome', 'Pessoa Chat', 'telefone', '48900014501', 'duvida', 'Oi?', 'pagina', '/'))->>'rota' = 'equipe',
                  'fora pela fila, o pedido novo vai à equipe');

-- 3) Um com 31 minutos: fora.
SELECT pg_temp.limpar(); SELECT pg_temp.pendente(31);
SELECT pg_temp.ok(NOT pg_temp.no_ar() AND pg_temp.motivo() = 'fila_parada', '1 pendente com 31 minutos: fora');

-- 4) Um com 3 horas: não conta (fora da janela de 2 horas), no ar.
SELECT pg_temp.limpar(); SELECT pg_temp.pendente(180);
SELECT pg_temp.ok(pg_temp.no_ar(), '1 pendente com 3 horas: no ar');
SELECT pg_temp.pendente(170);
SELECT pg_temp.ok(pg_temp.no_ar(), '2 pendentes com mais de 2 horas: no ar');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'e nenhum aviso');
SELECT pg_temp.ok(rx_chat_pedido_gravar(jsonb_build_object('nome', 'Pessoa Chat', 'telefone', '48900014502', 'duvida', 'Oi?', 'pagina', '/'))->>'rota' = 'maria',
                  'no ar, o pedido novo vai à Maria');

-- 5) O alarme: sai uma vez, não repete dentro da hora e volta depois de 1 hora.
SELECT pg_temp.limpar(); SELECT pg_temp.pendente(11); SELECT pg_temp.pendente(25);
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(esperando = 2 AND minutos = 25) FROM rx_chat_queda_aviso()),
                  'fora pela fila: o aviso sai, com 2 esperando e o mais antigo há 25 minutos');
SELECT pg_temp.ok((SELECT valor ? 'avisado_em' FROM estado_workflows WHERE workflow = '44_chat_queda' AND chave = 'ultimo'),
                  'a hora do aviso fica em estado_workflows (44_chat_queda)');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'no minuto seguinte, não repete');
UPDATE estado_workflows SET valor = jsonb_build_object('avisado_em', now() - interval '59 minutes') WHERE workflow = '44_chat_queda';
SELECT pg_temp.ok(pg_temp.avisos() = 0, '59 minutos depois, ainda não repete');
UPDATE estado_workflows SET valor = jsonb_build_object('avisado_em', now() - interval '61 minutes') WHERE workflow = '44_chat_queda';
SELECT pg_temp.ok(pg_temp.avisos() = 1, '61 minutos depois, volta a avisar');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'e de novo só uma vez');
DELETE FROM estado_workflows WHERE workflow = '44_chat_queda';
SELECT pg_temp.ok(pg_temp.avisos() = 1, 'se a linha sumir, o próximo aviso a recria');

-- 6) Desligado de propósito: fora, sem aviso (com a fila parada junto).
DELETE FROM estado_workflows WHERE workflow = '44_chat_queda';
UPDATE config_segredos SET valor = 'curta' WHERE nome = 'maria_eventos_chave';
SELECT pg_temp.ok(NOT pg_temp.no_ar() AND pg_temp.motivo() = 'sem_maria', 'a chave curta (c): fora (sem_maria)');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'e sem aviso');
UPDATE config_segredos SET valor = repeat('k', 40) WHERE nome = 'maria_eventos_chave';
UPDATE config_segredos SET valor = 'http://maria.exemplo.invalid' WHERE nome = 'maria_url';
SELECT pg_temp.ok(NOT pg_temp.no_ar() AND pg_temp.motivo() = 'sem_maria', 'a URL sem https (b): fora (sem_maria)');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'e sem aviso');
UPDATE config_segredos SET valor = 'https://maria.exemplo.invalid' WHERE nome = 'maria_url';
UPDATE central_config SET valor = 'ficha.concluida' WHERE chave = 'maria_eventos';
SELECT pg_temp.ok(NOT pg_temp.no_ar() AND pg_temp.motivo() = 'desligado', 'o chat.iniciado fora da lista (a): fora (desligado)');
SELECT pg_temp.ok(pg_temp.avisos() = 0, 'e sem aviso');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '44_chat_queda'), 'desligado, nada é gravado');

ROLLBACK;
