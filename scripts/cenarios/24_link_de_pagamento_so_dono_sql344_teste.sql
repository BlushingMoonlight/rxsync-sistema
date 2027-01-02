-- Teste do sql/344 (DEC-577), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários
-- serve). O rodar_testes.mjs roda numa cópia descartável. Dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d rx_t344 -f scripts/cenarios/24_link_de_pagamento_so_dono_sql344_teste.sql
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.conf(p_ok boolean, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p_ok, false) THEN RAISE EXCEPTION 'ERRO: %', p_o_que; END IF; END $$;
INSERT INTO cadastro (cliente_id, plano, ativo, pagamento_link) VALUES ('t344', 'Gestão', 'SIM', 'https://pagar.exemplo/geral');
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('t344', 'dono@exemplo.com.br', 'dono'), ('t344', 'equipe@exemplo.com.br', 'equipe');
INSERT INTO painel_sessoes (usuario_id, cliente_id, token_hash, expira_em) SELECT id, cliente_id, rx_central_sha(md5(papel) || md5(papel)), now() + interval '1 day' FROM painel_usuarios WHERE cliente_id = 't344';
INSERT INTO medicos (cliente_id, nome) VALUES ('t344', 'Dra. Exemplo');
INSERT INTO tipos_consulta (cliente_id, medico_id, nome, duracao_min, link_pagamento) SELECT 't344', id, 'Retorno', 30, 'https://pagar.exemplo/retorno' FROM medicos WHERE cliente_id = 't344';
CREATE FUNCTION pg_temp.p(p_quem text, p_acao text, d jsonb) RETURNS text LANGUAGE sql AS $$ SELECT COALESCE(rx_painel_pode(md5(p_quem) || md5(p_quem), p_acao, d), 'pode') $$;
CREATE FUNCTION pg_temp.tipo(p_link text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('id', id, 'nome', 'Retorno', 'duracao_min', 40, 'link_pagamento', p_link) FROM tipos_consulta WHERE cliente_id = 't344' $$;
SELECT pg_temp.conf(pg_temp.p('equipe', 'salvar', '{"pagamento_link":"https://outro.exemplo"}') LIKE 'Só o dono%Link de pagamento da clínica%', 'a equipe não troca o link geral');
SELECT pg_temp.conf(pg_temp.p('equipe', 'salvar', '{"pagamento_link":"https://pagar.exemplo/geral","pagamento_texto":"Oi"}') = 'pode', 'o mesmo link e a frase: a equipe salva');
SELECT pg_temp.conf(pg_temp.p('equipe', 'agenda_tipo_salvar', pg_temp.tipo('https://outro.exemplo')) LIKE 'Só o dono%Link de pagamento%', 'a equipe não troca o link do tipo');
SELECT pg_temp.conf(pg_temp.p('equipe', 'agenda_tipo_salvar', pg_temp.tipo('')) LIKE 'Só o dono%', 'nem apaga o link do tipo');
SELECT pg_temp.conf(pg_temp.p('equipe', 'agenda_tipo_salvar', pg_temp.tipo('https://pagar.exemplo/retorno')) = 'pode', 'com o mesmo link, a equipe edita o tipo');
SELECT pg_temp.conf(pg_temp.p('equipe', 'agenda_tipo_salvar', '{"nome":"Novo","duracao_min":30,"link_pagamento":""}') = 'pode', 'a equipe cria um tipo sem link');
SELECT pg_temp.conf(pg_temp.p('equipe', 'agenda_tipo_salvar', '{"nome":"Novo","duracao_min":30,"link_pagamento":"https://outro.exemplo"}') LIKE 'Só o dono%', 'mas não com link');
SELECT pg_temp.conf(pg_temp.p('equipe', 'agenda_tipo_salvar', pg_temp.tipo('') || jsonb_build_object('id', '0' || (pg_temp.tipo('')->>'id'))) LIKE 'Só o dono%', 'nem com o código do tipo escrito de outro jeito');
SELECT pg_temp.conf(pg_temp.p('dono', 'agenda_tipo_salvar', pg_temp.tipo('https://outro.exemplo')) = 'pode' AND pg_temp.p('dono', 'salvar', '{"pagamento_link":"https://outro.exemplo"}') = 'pode', 'o dono muda os dois');
DO $$ BEGIN RAISE NOTICE 'sql/344: 9 conferências ok'; END $$;
