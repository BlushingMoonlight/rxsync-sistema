-- Teste do sql/250 (DEC-448): os 4 avisos que fazem a Maria escrever entram na lista, e nada sai pelo que já aconteceu. Num
-- banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados, rodado da raiz do repositório (o \i). Tudo numa transação
-- desfeita no fim; os dados são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_maria_liga_avisos_sql250_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.lista() RETURNS text[] LANGUAGE sql AS $$
  SELECT string_to_array(valor, ',') FROM central_config WHERE chave = 'maria_eventos' $$;
SELECT pg_temp.ok(pg_temp.lista() @> ARRAY['whatsapp.caiu', 'whatsapp.voltou', 'teste.acabando', 'cliente.golive', 'cliente.pagou', 'onboarding.parado', 'chat.iniciado', 'ficha.concluida'], 'os 4 entram, e os de antes ficam');
SELECT pg_temp.ok(NOT pg_temp.lista() && ARRAY['cliente.cancelamento', 'cliente.parou', 'cobranca.atrasada'], 'os outros continuam desligados');

-- Desligado de novo, para criar uma clínica com a queda, o go-live e o aviso de fim de teste de antes de ligar.
UPDATE central_config SET valor = 'onboarding.parado,cliente.pagou' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida;
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, telefone, dono_whatsapp, numero_whatsapp, email, data_aceite, data_golive, trial_fim, trial_aviso, interna)
VALUES ('CLI-T250-A', 'Ativo', 'NAO', 'teste', '48984125001', '48984125002', '5548984125001', 'a250@exemplo.test', '2026-12-10 10:00', '2026-12-14', '2026-12-21', '2026-12-19', '');
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('23_conexao', 'CLI-T250-A', '{"falhas": 9, "avisado": true, "clinica": true, "inicio": "2026-12-14T19:20:39Z"}');
\i sql/250_maria_liga_avisos_que_escrevem.sql
SELECT pg_temp.ok(pg_temp.lista() = ARRAY['onboarding.parado', 'cliente.pagou', 'whatsapp.caiu', 'whatsapp.voltou', 'teste.acabando', 'cliente.golive'], 'entram no fim, na ordem');
\i sql/250_maria_liga_avisos_que_escrevem.sql
SELECT pg_temp.ok(cardinality(pg_temp.lista()) = 6, 'rodando de novo, não repete');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida), 'ligar não manda nada pelo que já aconteceu');

-- A vigia passa de novo com a mesma queda, e depois o WhatsApp volta: nada, porque a queda é de antes.
UPDATE estado_workflows SET valor = valor || '{"falhas": 10}' WHERE workflow = '23_conexao' AND chave = 'CLI-T250-A';
UPDATE estado_workflows SET valor = '{"falhas": 0, "avisado": false, "clinica": false, "aberto_em": "2026-12-23T10:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T250-A';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida), 'a queda de antes não gera aviso, nem a volta dela');
-- A queda nova, sim, ao WhatsApp do dono.
UPDATE estado_workflows SET valor = '{"falhas": 3, "avisado": true, "clinica": true, "inicio": "2026-12-24T10:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T250-A';
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(corpo #>> '{pessoa,telefone}' = '5548984125002') FROM maria_saida WHERE tipo = 'whatsapp.caiu'), 'a queda nova gera um aviso, com o WhatsApp do dono');
ROLLBACK;
