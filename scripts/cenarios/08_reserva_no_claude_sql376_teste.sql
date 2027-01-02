-- Teste do sql/376 e do sql/377 (DEC-606, DEC-607): só o Claude responde, com o outro modelo dele de reserva, num banco LOCAL (o
-- banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim. Só clínicas inventadas. Junta o que valia dos
-- testes do sql/178 e do sql/282.
-- Confere: a ia_nova e a ia_nova_todas escolhem qual Sonnet vem primeiro; as ia_claude_* não mudam nada e saíram da tela; a marca
--   "o Claude parou" não muda quem responde; nenhum caminho devolve a OpenAI; o mini teste no Haiku 5.5; o aviso 'outro' uma vez por
--   dia; o texto do aviso ao Jean; e os preços.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/08_reserva_no_claude_sql376_teste.sql
BEGIN;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.cfg(p_chave text, p_valor text) RETURNS void LANGUAGE sql AS $$
  UPDATE central_config SET valor = p_valor WHERE chave = p_chave $$;
CREATE FUNCTION pg_temp.antes(p_cli text, p_origem text) RETURNS boolean LANGUAGE sql AS $$
  SELECT rx_ia_escolher(p_cli, p_origem) = jsonb_build_object('provedor', 'claude', 'modelo', 'claude-sonnet-5-5', 'outro', 'claude-sonnet-5-6',
    'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false) $$;
CREATE FUNCTION pg_temp.nova(p_cli text, p_origem text) RETURNS boolean LANGUAGE sql AS $$
  SELECT rx_ia_escolher(p_cli, p_origem) = jsonb_build_object('provedor', 'claude', 'modelo', 'claude-sonnet-5-6', 'outro', 'claude-sonnet-5-5',
    'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false, 'nova', true) $$;
INSERT INTO cadastro (cliente_id, nome_exibicao, status, ativo, interna) VALUES
  ('CLI-T376-C', 'Clínica T376 C', 'Ativo', 'SIM', 'NAO'), ('CLI-T376-I', 'Clínica T376 I', 'Ativo', 'SIM', 'SIM');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM central_config WHERE chave IN ('ia_nova', 'ia_nova_todas') AND valor = 'NAO' AND NOT so_por_sql),
  'as duas chaves nascem desligadas, e o Jean as muda na Central');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM central_config WHERE chave IN ('ia_claude_interna', 'ia_claude_todas') AND so_por_sql AND descricao LIKE 'Sem efeito%'),
  'as chaves antigas saíram da tela e dizem que não têm efeito');
SELECT pg_temp.ok(pg_temp.antes('CLI-T376-C', '10') AND pg_temp.antes('CLI-T376-I', '13') AND pg_temp.antes('', '06') AND pg_temp.antes(NULL, '10') AND pg_temp.antes('CLI-T376-C', '99'),
  'tudo desligado (também as ia_claude_*): o Sonnet 5.5, com o 5.6 de reserva');
SELECT pg_temp.cfg('ia_nova_todas', 'SIM');
SELECT pg_temp.ok(pg_temp.antes('CLI-T376-I', '10'), 'só a ia_nova_todas, sem a ia_nova: o Sonnet 5.5');
SELECT pg_temp.cfg('ia_nova_todas', 'NAO');
SELECT pg_temp.cfg('ia_nova', 'SIM');
SELECT pg_temp.ok(pg_temp.antes('CLI-T376-C', '10') AND pg_temp.antes('nao-existe', '10') AND pg_temp.nova('CLI-T376-I', '10') AND pg_temp.nova('', '06'),
  'ia_nova: a clínica interna e a Central no Sonnet 5.6; a de cliente, não');
SELECT pg_temp.cfg('ia_nova_todas', 'SIM');
SELECT pg_temp.ok(pg_temp.nova('CLI-T376-C', '10') AND pg_temp.nova('CLI-T376-C', '13'), 'ia_nova_todas: a clínica de cliente no Sonnet 5.6, com o 5.5 de reserva');
SELECT pg_temp.ok(rx_ia_reserva_ligar('chave'), 'a marca "o Claude parou" entra');
SELECT pg_temp.ok(pg_temp.nova('CLI-T376-C', '10'), 'com a marca, quem responde não muda: cada mensagem tenta o Claude');
SELECT pg_temp.ok(rx_ia_reserva_desligar(), 'a marca sai');
SELECT pg_temp.ok(rx_ia_mini_teste_modelo() = 'claude-haiku-5-5', 'o mini teste no Haiku 5.5');
SELECT pg_temp.ok(rx_ia_falha_avisar('outro'), 'o aviso dos dois modelos sai');
SELECT pg_temp.ok(NOT rx_ia_falha_avisar('outro'), 'uma vez por dia');
SELECT pg_temp.ok((SELECT titulo = 'O Claude parou de responder' AND decidir LIKE '%a chave não vale%' AND length(decidir) <= 200 AND rota = 'agora' AND aviso = 'ia_parada'
  FROM rx_aviso_tipos() WHERE tipo = 'ia_reserva'), 'o aviso ao Jean não fala mais de reserva');
SELECT pg_temp.ok((SELECT count(*) > 60 FROM rx_aviso_tipos()), 'os outros tipos de aviso continuam');
SELECT pg_temp.ok(rx_ia_preco('claude-sonnet-5-6', 'entrada') = 2 AND rx_ia_preco('claude-sonnet-5-6', 'saida') = 10
  AND rx_ia_preco('claude-sonnet-5-6', 'cache_leitura') = 0.1 AND rx_ia_preco('claude-sonnet-5-6', 'cache_escrita') = 2.5
  AND rx_ia_preco('claude-haiku-5-5', 'saida') = 0.5, 'os preços dos modelos novos');
ROLLBACK;
