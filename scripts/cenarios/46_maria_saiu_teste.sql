-- Teste do sql/134 (DEC-278): o pessoa.saiu que a Maria manda ao webhook /webhook/maria/saida (o workflow 46), num banco
-- LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação
-- desfeita no fim. Só dados inventados.
-- Confere:
--   1) sem o SHA-256 da chave, tudo recebe 503 e nada é gravado;
--   2) a chave errada recebe 401; outro tipo, 403; campo faltando, a mais ou fora do formato, 400 com o nome do campo;
--   3) o aviso certo recebe 202, bloqueia o código e o telefone e tira da fila o que ainda ia à pessoa (pelo código e
--      pelo mesmo telefone com outro código), sem apagar o cadastro;
--   4) o mesmo evento de novo recebe 200 com duplicado; o mesmo evento_id com outro conteúdo, 409;
--   5) depois do bloqueio, os avisos novos dessa pessoa não entram mais na fila; os de outra pessoa entram (o mesmo tipo);
--   6) o código com espaço em volta é achado; o que a RXSync não conhece recebe 202 e não bloqueia nada;
--   7) mais de 60 avisos num minuto recebem 429.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/46_maria_saiu_teste.sql
BEGIN;
SET client_min_messages = notice;

CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

CREATE FUNCTION pg_temp.aviso(p_id text, p_ref text, p_motivo text DEFAULT 'pare') RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('versao', 1, 'evento_id', p_id, 'tipo', 'pessoa.saiu', 'ocorrido_em', '2026-12-05T10:00:00-03:00',
                            'ref_externa', p_ref, 'pessoa', jsonb_build_object('telefone_hmac', repeat('ab', 32)),
                            'dados', jsonb_build_object('motivo', p_motivo))
$$;

-- Ponto de partida: as entradas da Maria ligadas, a fila vazia e duas pessoas inventadas (a mesma pessoa no cadastro
-- e num pedido de demonstração; outra no mini teste).
DELETE FROM maria_saida; DELETE FROM maria_bloqueados; DELETE FROM maria_saiu_recebidos;
DELETE FROM config_segredos WHERE nome = 'maria_saida_chave_sha256';
UPDATE central_config SET valor = 'ficha.iniciada,ficha.concluida,mini_teste.concluido,formulario.enviado' WHERE chave = 'maria_eventos';
INSERT INTO cadastro (cliente_id, status, telefone, email, representante_nome) VALUES ('CLI-T46-A', 'Lead sem aceite', '(48) 90000-4601', 'a@exemplo.test', 'Pessoa Inventada A');
INSERT INTO cadastro (cliente_id, status, telefone, email, representante_nome) VALUES ('CLI-T46-D', 'Lead sem aceite', '(48) 90000-4604', 'd@exemplo.test', 'Pessoa Inventada D');
DELETE FROM maria_saida WHERE ref_externa = 'CLI-T46-D';
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Pessoa Inventada A', 'Clínica Inventada', 'a@exemplo.test', '48900004601');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Pessoa Inventada B', 'Clínica Inventada B', 'b@exemplo.test', '48900004602');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE estado = 'pendente') = 3, 'três avisos na fila (a ficha da A, o pedido da A e o da B)');

-- 1) desligado
SELECT pg_temp.ok((rx_maria_pessoa_saiu(repeat('k', 64), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A'))->>'codigo')::int = 503, 'sem o SHA-256 da chave: 503');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saiu_recebidos) = 0 AND (SELECT count(*) FROM maria_bloqueados) = 0, 'desligado não grava nada');

-- A chave: gerada no banco, devolvida uma vez; só o SHA-256 fica.
CREATE TEMP TABLE t_chave AS SELECT rx_maria_saida_chave_nova() AS k;
SELECT pg_temp.ok((SELECT length(k) FROM t_chave) = 64, 'a chave nova tem 64 letras');
SELECT pg_temp.ok((SELECT valor FROM config_segredos WHERE nome = 'maria_saida_chave_sha256') = (SELECT encode(sha256(convert_to(k, 'UTF8')), 'hex') FROM t_chave), 'o banco guarda só o SHA-256 da chave');

-- 2) os erros
SELECT pg_temp.ok((rx_maria_pessoa_saiu(repeat('x', 64), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A'))->>'codigo')::int = 401, 'chave errada: 401');
SELECT pg_temp.ok((rx_maria_pessoa_saiu('', pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A'))->>'codigo')::int = 401, 'sem chave: 401');
SELECT pg_temp.ok(rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A') || '{"tipo": "ficha.iniciada"}')
                  = '{"codigo": 403, "corpo": {"erro": "tipo_nao_permitido"}}', 'outro tipo: 403');
SELECT pg_temp.ok(rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A') - 'ocorrido_em')
                  = '{"codigo": 400, "corpo": {"erro": "campo", "campo": "ocorrido_em"}}', 'campo faltando: 400 com o nome');
SELECT pg_temp.ok(rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A') || '{"marca": "rxsync"}')
                  = '{"codigo": 400, "corpo": {"erro": "campo", "campo": "marca"}}', 'campo a mais: 400 com o nome');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), jsonb_set(pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A'), '{pessoa,telefone}', '"5548900004601"'))->'corpo'->>'campo') = 'pessoa', 'o telefone aberto na pessoa: 400');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A', 'sumiu'))->'corpo'->>'campo') = 'dados', 'motivo fora de pare e esquecer: 400');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso('nao-e-uuid', 'CLI-T46-A'))->'corpo'->>'campo') = 'evento_id', 'evento_id fora do formato: 400');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A') || '{"versao": 2}')->'corpo'->>'campo') = 'versao', 'outra versão: 400');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A') || '{"ocorrido_em": "2026-13-45T10:00:00-03:00"}')->'corpo'->>'campo') = 'ocorrido_em', 'data impossível: 400');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, ''))->'corpo'->>'campo') = 'ref_externa', 'código vazio: 400');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), NULL)->>'codigo')::int = 400, 'sem corpo: 400');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saiu_recebidos) = 0 AND (SELECT count(*) FROM maria_bloqueados) = 0, 'os erros não gravam nada');

-- 3) o aviso certo
SELECT pg_temp.ok(rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso('0b7e1c2a-9d1f-4c55-8c1e-000000004601', 'CLI-T46-A'))
                  = '{"codigo": 202, "corpo": {"recebido": true, "evento_id": "0b7e1c2a-9d1f-4c55-8c1e-000000004601", "duplicado": false}}', 'o aviso certo: 202');
SELECT pg_temp.ok((SELECT count(*) FROM maria_bloqueados WHERE tipo = 'ref' AND valor = 'CLI-T46-A') = 1, 'o código fica bloqueado');
SELECT pg_temp.ok((SELECT count(*) FROM maria_bloqueados WHERE tipo = 'telefone' AND valor = rx_maria_telefone_sha('48900004601')) = 1, 'o telefone fica bloqueado, só pelo código');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_bloqueados WHERE valor = encode(sha256(convert_to('5548900004601', 'UTF8')), 'hex')), 'o código do telefone usa o segredo do banco (não é o SHA-256 sem segredo)');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_bloqueados WHERE valor LIKE '%900004601%'), 'o número não fica guardado');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_saiu_recebidos WHERE conteudo LIKE '%abab%'), 'o HMAC não fica guardado');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE estado = 'saiu' AND corpo IS NULL AND tipo NOT LIKE 'crm.%') = 2, 'os dois avisos da A saem da fila, no estado saiu (o da ficha e o do pedido com o mesmo telefone)');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE estado = 'pendente' AND corpo #>> '{pessoa,telefone}' = '5548900004602') = 1, 'o aviso da B continua na fila');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = 'CLI-T46-A'), 'o cadastro não é apagado');

-- 4) o repetido
SELECT pg_temp.ok(rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso('0b7e1c2a-9d1f-4c55-8c1e-000000004601', 'CLI-T46-A'))
                  = '{"codigo": 200, "corpo": {"recebido": true, "evento_id": "0b7e1c2a-9d1f-4c55-8c1e-000000004601", "duplicado": true}}', 'o mesmo evento de novo: 200, duplicado');
SELECT pg_temp.ok(rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso('0b7e1c2a-9d1f-4c55-8c1e-000000004601', 'CLI-T46-A', 'esquecer'))
                  = '{"codigo": 409, "corpo": {"erro": "evento_id_repetido"}}', 'o mesmo evento_id com outro conteúdo: 409');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-A', 'esquecer'))->>'codigo')::int = 202, 'o esquecer depois do pare, com outro evento_id: 202');
SELECT pg_temp.ok((SELECT motivo FROM maria_bloqueados WHERE tipo = 'ref' AND valor = 'CLI-T46-A') = 'pare', 'o bloqueio guarda o primeiro motivo');

-- 5) depois do bloqueio
UPDATE cadastro SET data_aceite = '2026-12-05 10:00' WHERE cliente_id IN ('CLI-T46-A', 'CLI-T46-D');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE estado = 'pendente' AND tipo = 'ficha.concluida' AND ref_externa = 'CLI-T46-D') = 1, 'sem o bloqueio, a ficha concluída entra na fila (a D)');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Pessoa Inventada A', 'Outra Clínica', 'a2@exemplo.test', '+55 48 90000-4601');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE estado = 'pendente' AND (ref_externa = 'CLI-T46-A' OR corpo #>> '{pessoa,telefone}' = '5548900004601')) = 0, 'os avisos novos da A não entram mais na fila (pelo código e pelo telefone)');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Pessoa Inventada C', 'Clínica Inventada C', 'c@exemplo.test', '48900004603');
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE estado = 'pendente' AND corpo #>> '{pessoa,telefone}' = '5548900004603') = 1, 'o aviso de outra pessoa entra');

-- 6) o código que a RXSync não conhece (e o código com espaço em volta, que é achado)
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, ' CLI-T46-D '))->>'codigo')::int = 202, 'o código com espaço em volta: 202');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM maria_bloqueados WHERE tipo = 'ref' AND valor = 'CLI-T46-D'), 'o código com espaço em volta é achado e bloqueado');
SELECT pg_temp.ok((rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-NAO-EXISTE'))->>'codigo')::int = 202, 'código desconhecido: 202');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM maria_bloqueados WHERE valor = 'CLI-NAO-EXISTE'), 'código desconhecido não bloqueia nada');

-- 7) o limite
DO $$ BEGIN
  FOR i IN 1..60 LOOP
    INSERT INTO maria_saiu_recebidos (evento_id, conteudo, ref_externa, motivo) VALUES (gen_random_uuid(), 'x', 'CLI-T46-L', 'pare');
  END LOOP;
END $$;
SELECT pg_temp.ok(rx_maria_pessoa_saiu((SELECT k FROM t_chave), pg_temp.aviso(gen_random_uuid()::text, 'CLI-T46-B'))
                  = '{"codigo": 429, "corpo": {"erro": "limite", "tente_depois_min": 1}}', 'mais de 60 num minuto: 429');

DO $$ BEGIN RAISE NOTICE 'sql/134: conferências ok'; END $$;
ROLLBACK;
