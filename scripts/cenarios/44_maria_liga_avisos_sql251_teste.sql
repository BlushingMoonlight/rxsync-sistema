-- Teste do sql/251 (DEC-449): os 4 avisos que fazem a Maria escrever entram na lista, e nada sai pelo que já aconteceu. Num
-- banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados, rodado da raiz do repositório (o \i). Tudo numa transação
-- desfeita no fim; os dados são inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_maria_liga_avisos_sql251_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.lista() RETURNS text[] LANGUAGE sql AS $$
  SELECT string_to_array(valor, ',') FROM central_config WHERE chave = 'maria_eventos' $$;
SELECT pg_temp.ok(pg_temp.lista() @> ARRAY['whatsapp.caiu', 'whatsapp.voltou', 'teste.acabando', 'cliente.golive', 'cliente.pagou', 'onboarding.parado', 'chat.iniciado', 'ficha.concluida'], 'os 4 entram, e os de antes ficam');
SELECT pg_temp.ok(pg_temp.lista() @> ARRAY['cliente.cancelamento', 'cliente.parou', 'cobranca.atrasada'], 'os outros entraram no sql/256 (DEC-455)');

-- Desligado de novo, para criar uma clínica com a queda, o go-live e o aviso de fim de teste de antes de ligar.
UPDATE central_config SET valor = 'onboarding.parado,cliente.pagou' WHERE chave = 'maria_eventos';
DELETE FROM maria_saida;
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, telefone, dono_whatsapp, numero_whatsapp, email, data_aceite, data_golive, trial_fim, trial_aviso, interna)
VALUES ('CLI-T251-A', 'Ativo', 'NAO', 'teste', '48984126001', '48984126002', '5548984126001', 'a251@exemplo.test', '2026-03-02 10:00', '2026-03-03', '2026-03-10', '2026-03-08', '');
INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('23_conexao', 'CLI-T251-A', '{"falhas": 9, "avisado": true, "clinica": true, "inicio": "2026-03-05T12:00:00Z"}');
\i sql/251_maria_liga_avisos_que_escrevem.sql
SELECT pg_temp.ok(pg_temp.lista() = ARRAY['onboarding.parado', 'cliente.pagou', 'whatsapp.caiu', 'whatsapp.voltou', 'teste.acabando', 'cliente.golive'], 'entram no fim, na ordem');
\i sql/251_maria_liga_avisos_que_escrevem.sql
SELECT pg_temp.ok(cardinality(pg_temp.lista()) = 6, 'rodando de novo, não repete');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida), 'ligar não manda nada pelo que já aconteceu');

-- A vigia passa de novo com a mesma queda, e depois o WhatsApp volta: nada, porque a queda é de antes.
UPDATE estado_workflows SET valor = valor || '{"falhas": 10}' WHERE workflow = '23_conexao' AND chave = 'CLI-T251-A';
UPDATE estado_workflows SET valor = '{"falhas": 0, "avisado": false, "clinica": false, "aberto_em": "2026-03-06T12:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T251-A';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM maria_saida), 'a queda de antes não gera aviso, nem a volta dela');
-- A queda nova, sim, ao WhatsApp do dono.
UPDATE estado_workflows SET valor = '{"falhas": 3, "avisado": true, "clinica": true, "inicio": "2026-03-07T12:00:00Z"}' WHERE workflow = '23_conexao' AND chave = 'CLI-T251-A';
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(corpo #>> '{pessoa,telefone}' = '5548984126002') FROM maria_saida WHERE tipo = 'whatsapp.caiu'), 'a queda nova gera um aviso, com o WhatsApp do dono');
ROLLBACK;
