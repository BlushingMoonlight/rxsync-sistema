-- Teste do sql/332 (DEC-569): o nome da clínica não leva endereço de site, e-mail nem o nome da RXSync, em todo caminho que o
-- grava; o nome comum (também com ponto) passa; quem já tem um nome fora da regra não fica travado; o cadastro recusa
-- e-mail temporário; o convite e os avisos mostram o nome como texto comum. Tudo inventado; roda numa transação desfeita.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/20_nome_da_clinica_sql332_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
-- O comando dá o erro da regra?
CREATE FUNCTION pg_temp.recusa(p_sql text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN false; EXCEPTION WHEN check_violation THEN RETURN true; END $$;

-- 1) os nomes comuns passam e voltam iguais
SELECT pg_temp.ok(rx_nome_recusa(n) IS NULL AND rx_nome_texto(n) = n, 'passa: ' || n) FROM unnest(ARRAY['Dra. Ana', 'Dra.Ana Souza', 'Dr.Jo', 'Clínica S.A.', 'Silva Ltda.ME',
  'Clínica N. Sra. das Dores', 'Odonto 24h', 'Central Odontológica', 'Centro 3.0 Saúde', 'Espaço A/B', 'Clínica Bem-Estar (Unidade 2)', 'RX Sincor', 'O.R.L. Clínica', 'Clínica: Corpo e Mente', 'Cia.de Saúde',
  'Dra.Ana/Dr.Jo', 'Dr.Kim', 'Maria Ap.da Silva', 'Mª.da Graça', 'Dr.Eu.da Silva', 'Clin.Odonto', 'Fisio.Vida', 'Av.Brasil', 'C.de Souza', 'N.S. Aparecida', 'Clínica São José', 'Rx Sincronia']) n;
-- 2) o endereço e o nome da RXSync, não
SELECT pg_temp.ok(rx_nome_recusa(n) LIKE 'O nome não pode ter endereço%' AND NOT rx_nome_tem_endereco(rx_nome_texto(n)), 'não passa (endereço): ' || n) FROM unnest(ARRAY['Clínica https://exemplo.test/x',
  'clinica.exemplo.site', 'exemplo.com.br', 'WWW.exemplo.zzz', 'ana@exemplo.com', 'exemplo。com', 'exem' || chr(8203) || 'plo.com', 'dr.exemplo.com', '10.20.30.40',
  'z.co/abc', 'z.com', 'sub.exemplo.com', 'exemplo.monster', 'exemplo.finance', 'exemplo.xn--p1ai', 'exemplo.рф', 'exemplo.c' || chr(6158) || 'om', 'exemplo.c' || chr(65039) || 'om', 'Assoc.de Saúde']) n;
SELECT pg_temp.ok(rx_nome_recusa(n) LIKE 'O nome não pode usar o nome da RXSync%', 'não passa (RXSync): ' || n) FROM unnest(ARRAY['RXSync', 'Equipe rx sync', 'R.X.S.Y.N.C', 'Suporte RX5ync', 'R' || chr(1061) || 'Sync',
  'RXSýnc', 'RXŠync', 'RẌSync', 'RXSyńc', 'RXSупс', 'RXSуոс', 'RXSγnc', 'RXSYИC', 'RXSʏnc']) n;
SELECT pg_temp.ok(rx_nome_recusa('Clínica de teste RXSync', true) IS NULL, 'a clínica de teste pode usar o nome da RXSync');

-- 3) o banco, por qualquer caminho
INSERT INTO cadastro (cliente_id, nome_exibicao, email, status, ativo, representante_nome) VALUES ('CLI-N1', 'Clínica Inventada', 'n1@exemplo.test', 'Em teste', 'NAO', 'Ana Inventada');
SELECT pg_temp.ok(pg_temp.recusa($s$UPDATE cadastro SET nome_exibicao = 'Veja exemplo.com' WHERE cliente_id = 'CLI-N1'$s$), 'trocar o nome direto na tabela');
SELECT pg_temp.ok(pg_temp.recusa($s$SELECT rx_tabela_atualizar('cadastro', 'cliente_id', '{"cliente_id": "CLI-N1", "_nome_fantasia": "RXSync Suporte"}')$s$), 'o nome fantasia pela rx_tabela_atualizar');
SELECT pg_temp.ok(pg_temp.recusa($s$SELECT rx_tabela_inserir('cadastro', '{"cliente_id": "CLI-N2", "representante_nome": "Ana www.exemplo.test"}')$s$), 'o nome de quem representa num cadastro novo');
SELECT pg_temp.ok((SELECT nome_exibicao = 'Clínica Inventada' FROM cadastro WHERE cliente_id = 'CLI-N1'), 'nada mudou com as recusas');

-- 4) quem já tinha um nome fora da regra não fica travado
ALTER TABLE cadastro DISABLE TRIGGER cadastro_nome_conferir;
INSERT INTO cadastro (cliente_id, nome_exibicao, email, status, ativo, servicos) VALUES ('CLI-N3', 'Antiga exemplo.com.br', 'n3@exemplo.test', 'Ativo', 'SIM', 'a'), ('CLI-N4', 'Parceira RXSync', 'n4@exemplo.test', 'Ativo', 'SIM', 'a');
ALTER TABLE cadastro ENABLE TRIGGER cadastro_nome_conferir;
SELECT pg_temp.ok(rx_tabela_atualizar('cadastro', 'cliente_id', '{"cliente_id": "CLI-N3", "nome_exibicao": "Antiga exemplo.com.br", "servicos": "b"}') = 1, 'salvar o resto com o nome antigo igual');
SELECT pg_temp.ok(rx_tabela_inserir('cadastro', '{"cliente_id": "CLI-N3", "nome_exibicao": "Antiga exemplo.com.br", "servicos": "c"}') = 1, 'gravar a linha inteira de novo com o nome antigo igual');
SELECT pg_temp.ok((SELECT rx_central_nome(c) = 'Antiga exemplo com br' FROM cadastro c WHERE cliente_id = 'CLI-N3'), 'nos avisos, o nome antigo sai sem endereço');
SELECT pg_temp.ok((SELECT rx_central_nome(c) = 'CLI-N4' FROM cadastro c WHERE cliente_id = 'CLI-N4'), 'nos avisos, o nome que usa o da RXSync dá lugar ao código');
INSERT INTO cadastro (cliente_id, nome_exibicao, interna) VALUES ('CLI-000', 'RXSync', ''), ('CLI-N5', 'Teste RXSync', 'SIM') ON CONFLICT (cliente_id) DO UPDATE SET nome_exibicao = EXCLUDED.nome_exibicao;
SELECT pg_temp.ok((SELECT count(*) = 2 FROM cadastro c WHERE cliente_id IN ('CLI-000', 'CLI-N5') AND rx_central_nome(c) LIKE '%RXSync'), 'a própria RXSync e a clínica de teste dela usam o nome');
SELECT pg_temp.ok((SELECT rx_central_nome(c) = 'Clínica Inventada' FROM cadastro c WHERE cliente_id = 'CLI-N1'), 'nos avisos, o nome comum sai igual');

-- 5) a Central diz o motivo
SELECT pg_temp.ok((SELECT rx_central_validar('nome_exibicao', 'exemplo.com', c, '{}') ->> 'mensagem' LIKE 'O nome não pode ter endereço%' FROM cadastro c WHERE cliente_id = 'CLI-N1'), 'Central: o nome com endereço');
SELECT pg_temp.ok((SELECT (rx_central_validar('nome_exibicao', 'Antiga exemplo.com.br', c, '{}') ->> 'ok')::boolean FROM cadastro c WHERE cliente_id = 'CLI-N3'), 'Central: o nome antigo sem mexer');

-- 6) o convite: o assunto sem o nome e o texto sem endereço
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-N3', 'n3@exemplo.test', 'dono');
CREATE TEMP TABLE cv AS SELECT rx_painel_equipe_convidar(u, 'pessoa@exemplo.test', '', '') AS r FROM painel_usuarios u WHERE u.email = 'n3@exemplo.test';
SELECT pg_temp.ok((SELECT r::text LIKE '%Convite enviado%' AND r -> 'email_aviso' ->> 'assunto' = 'Convite para o painel da RXSync' FROM cv), 'convite: o assunto é fixo');
SELECT pg_temp.ok((SELECT r::text LIKE '%na equipe de Antiga exemplo com br no painel%' AND r::text NOT LIKE '%exemplo.com.br%' FROM cv), 'convite: o nome sem endereço');

SELECT pg_temp.ok((SELECT r::text LIKE '%Este e-mail é da RXSync%' AND NOT r ? 'email_aviso' FROM (SELECT rx_painel_equipe_convidar(u, 'Pessoa@RXSync.com.br', '', '') AS r FROM painel_usuarios u WHERE u.email = 'n3@exemplo.test') z), 'convite: o e-mail da própria RXSync não é convidado');
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-N5', 'n5@exemplo.test', 'dono');
SELECT pg_temp.ok((SELECT r::text LIKE '%Convite enviado%' FROM (SELECT rx_painel_equipe_convidar(u, 'pessoa-inventada@rxsync.com.br', '', '') AS r FROM painel_usuarios u WHERE u.email = 'n5@exemplo.test') z), 'convite: na clínica de teste da RXSync, é');

-- 7) o cadastro
CREATE FUNCTION pg_temp.pedir(p jsonb) RETURNS jsonb LANGUAGE sql AS $$ SELECT rx_conta_pedir('{"nome": "Ana Inventada", "email": "ana@clinica-inventada.test", "whatsapp": "41999990177", "aceite": true}'::jsonb || p, '', '') $$;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'campo' = 'email' AND NOT r ? 'email' FROM (SELECT pg_temp.pedir('{"email": "x@mailinator.com"}') r) z), 'cadastro: e-mail temporário');
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'campo' = 'email' FROM (SELECT pg_temp.pedir('{"email": " X@Caixa.YopMail.com "}') r) z), 'cadastro: e-mail temporário num subdomínio, em maiúsculas');
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'campo' = 'nome' AND NOT r ? 'email' FROM (SELECT pg_temp.pedir('{"nome": "Ana www.exemplo.test"}') r) z), 'cadastro: o nome com endereço não manda e-mail');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM cadastro WHERE telefone = '41999990177'), 'cadastro: a recusa não grava nada');
SELECT pg_temp.ok((SELECT (r -> 'resposta' ->> 'ok')::boolean AND r ? 'email' FROM (SELECT pg_temp.pedir('{}') r) z), 'cadastro: o comum passa');
ROLLBACK;
