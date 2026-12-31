-- Teste do sql/299 (DEC-521): a clínica de teste RX-TESTE de volta, pronta para conectar o WhatsApp. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo numa transação desfeita no fim.
-- O banco-modelo já tem a RX-TESTE do sql/179: o teste a exclui antes pelo caminho da Central (rx_clinica_apagar_ja e
-- rx_clinica_teste_remover), como na produção, e confere:
--   1) ela nasce uma vez, e só cadastro, painel_usuarios e grade_horarios mudam (nem Maria, e-mail, Asaas, lead ou ajuste);
--   2) rodar de novo não duplica nem troca nada, nem quando ela já foi mexida;
--   3) o caminho do dono: o código do e-mail, o painel no passo do WhatsApp e o número inventado aceito; o reservado, não;
--   4) no go-live, nada sai à Maria, a cobrança e os totais não a veem, e a assistente a acha pela caixa;
--   5) com o e-mail do dono em outra clínica, nada é gravado.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/60_clinica_teste_volta_sql299_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
-- O conteúdo de cada tabela, num resumo: o que mudar aparece pelo nome.
CREATE FUNCTION pg_temp.foto() RETURNS TABLE (tabela text, resumo text) LANGUAGE plpgsql AS $$
DECLARE t text;
BEGIN
  FOR t IN SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE' LOOP
    tabela := t;
    EXECUTE format('SELECT md5(COALESCE(string_agg(x::text, chr(10) ORDER BY x::text), '''')) FROM %I x', t) INTO resumo;
    RETURN NEXT;
  END LOOP;
END $$;

-- Todos os eventos da Maria ligados: a marca de interna é a única coisa que segura.
UPDATE central_config SET valor = 'ficha.iniciada,ficha.concluida,cliente.ativo,cliente.golive,cliente.pagou,onboarding.parado,teste.acabando'
 WHERE chave = 'maria_eventos';
SELECT pg_temp.ok((SELECT count(*) = 1 FROM central_config WHERE chave = 'maria_eventos'), 'os eventos da Maria estão ligados no teste');

-- A exclusão, como a Central e o 31 fazem.
SELECT rx_clinica_apagar_ja(c, NULL) FROM cadastro c WHERE cliente_id = 'RX-TESTE';
UPDATE cadastro SET status = 'Dados apagados' WHERE cliente_id = 'RX-TESTE';
SELECT pg_temp.ok(rx_clinica_teste_remover('RX-TESTE') = 1 AND NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE email = 'jean@rxsync.com.br'),
                  'excluída pela Central: sem a linha do cadastro e sem o dono');

-- 1) Nasce, e só onde deve.
CREATE TEMP TABLE f0 AS SELECT * FROM pg_temp.foto();
\i sql/299_clinica_teste_volta.sql
SET client_min_messages = notice;
CREATE TEMP TABLE f1 AS SELECT * FROM pg_temp.foto();
SELECT pg_temp.ok((SELECT array_agg(f1.tabela ORDER BY f1.tabela) = ARRAY['cadastro', 'grade_horarios', 'painel_usuarios']
                     FROM f0 JOIN f1 USING (tabela) WHERE f0.resumo <> f1.resumo), 'só cadastro, grade_horarios e painel_usuarios mudaram');
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(interna = 'SIM' AND plano = 'Gestao' AND modalidade = 'contratado' AND status = 'Em implantação'
                     AND ativo = '' AND numero_whatsapp = '' AND telefone = '' AND whatsapp_alerta = '' AND asaas_cliente_id = ''
                     AND token_conexao ~ '^[A-Za-z0-9]{28}$' AND chave_interna ~ '^[A-Za-z0-9]{28}$' AND token_conexao <> chave_interna)
                     FROM cadastro WHERE cliente_id = 'RX-TESTE'), 'interna, Gestão, contratada, em implantação, sem telefone e com os tokens sorteados');
SELECT pg_temp.ok((SELECT count(*) = 5 AND min(dia_semana) = 1 AND max(dia_semana) = 5 FROM grade_horarios WHERE cliente_id = 'RX-TESTE'), 'a grade de segunda a sexta');
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(cliente_id = 'RX-TESTE' AND papel = 'dono' AND senha_hash IS NULL AND desativado_em IS NULL)
                     FROM painel_usuarios WHERE email = 'jean@rxsync.com.br'), 'o dono do painel, sem senha');
SELECT pg_temp.ok((SELECT btrim(valor) = '' FROM central_config WHERE chave = 'cobranca_teste_cliente'), 'a clínica de teste da cobrança continua vazia');

-- 2) De novo, sem mudar nada; e de novo depois de mexida.
\i sql/299_clinica_teste_volta.sql
SET client_min_messages = notice;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_temp.foto() n JOIN f1 USING (tabela) WHERE n.resumo <> f1.resumo), 'a segunda vez não muda nada');
SAVEPOINT mexida;
UPDATE cadastro SET nome_exibicao = 'Outro nome' WHERE cliente_id = 'RX-TESTE';
DELETE FROM grade_horarios WHERE cliente_id = 'RX-TESTE';
\i sql/299_clinica_teste_volta.sql
SET client_min_messages = notice;
SELECT pg_temp.ok((SELECT nome_exibicao = 'Outro nome' FROM cadastro WHERE cliente_id = 'RX-TESTE')
              AND NOT EXISTS (SELECT 1 FROM grade_horarios WHERE cliente_id = 'RX-TESTE'), 'o que o Jean mudou fica como está');
ROLLBACK TO SAVEPOINT mexida;

-- 3) O caminho do dono, até o número.
CREATE TEMP TABLE pedido AS SELECT rx_painel_preparar('entrar_email', '{"email":"jean@rxsync.com.br"}', '192.0.2.99', 'iPad') AS r;
SELECT pg_temp.ok((SELECT r ? 'email_codigo' FROM pedido), 'o código sai para o e-mail do dono');
CREATE TEMP TABLE entrou AS SELECT rx_painel('entrar_codigo', NULL, jsonb_build_object('desafio', r->>'desafio',
    'codigo', substring(r::text FROM 'painel: (\d{6})')), '192.0.2.99', 'iPad')->'resposta' AS r FROM pedido;
SELECT pg_temp.ok((SELECT (r->>'ok')::boolean AND r->>'sessao' ~ '^[0-9a-f]{64}$' FROM entrou), 'entra com o código');
SELECT pg_temp.ok((SELECT t->>'primeiro_acesso' = 'whatsapp' AND (t->>'primeiro_voltar')::boolean = false
                     FROM (SELECT rx_painel('termos_estado', r->>'sessao', '{}', '192.0.2.99', 'iPad')->'resposta' AS t FROM entrou) x),
                  'o painel abre no passo do WhatsApp, sem "Sobre a clínica"');
SELECT pg_temp.ok((SELECT a.cliente_id = 'RX-TESTE' AND a.via = 'painel' FROM entrou, rx_conexao_achar('', r->>'sessao') a), 'o 23 a acha pela sessão');
INSERT INTO config_segredos (nome, valor) VALUES ('numeros_reservados', '5548900000001') ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
SELECT pg_temp.ok((SELECT (rx_conexao_numero(r->>'sessao', '48900000001')->>'numero_reservado')::boolean FROM entrou), 'o número reservado é recusado');
SELECT pg_temp.ok((SELECT rx_conexao_numero(r->>'sessao', '(48) 90000-0299') = '{"ok": true, "numero": "5548900000299"}' FROM entrou), 'o número não reservado é aceito');

-- 4) O go-live (o que o "Ligar o cliente" do 23 grava).
SELECT rx_tabela_atualizar('cadastro', 'cliente_id', '{"cliente_id":"RX-TESTE","inbox_id":"990299","inbox_id_whatsapp":"990299","ativo":"SIM","status":"Ativo","data_golive":"2026-12-30","trial_fim":""}'::jsonb);
SELECT pg_temp.ok((SELECT ativo = 'SIM' AND status = 'Ativo' AND rx_painel_primeiro('RX-TESTE') = '' FROM cadastro WHERE cliente_id = 'RX-TESTE' AND inbox_id = '990299'),
                  'no ar: a assistente a acha pela caixa e o painel abre inteiro');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_temp.foto() n JOIN f0 USING (tabela) WHERE n.resumo <> f0.resumo
                               AND n.tabela IN ('maria_saida', 'emails_saida', 'central_pedidos_asaas', 'cadastro_marcos', 'receita_movimentos', 'indicacoes')),
                  'nada à Maria, nenhum e-mail na fila, nada ao Asaas, nem com a clínica no ar');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM rx_leads() l WHERE l.cliente_id = 'RX-TESTE' OR 'RX-TESTE' = ANY (l.refs) OR l.email = 'jean@rxsync.com.br')
              AND NOT rx_clinica_nos_totais('RX-TESTE'::text), 'não é lead nem entra nos totais da Central');

-- 5) O e-mail do dono já em outra clínica.
DELETE FROM painel_sessoes WHERE cliente_id = 'RX-TESTE';
DELETE FROM painel_desafios z USING painel_usuarios u WHERE u.id = z.usuario_id AND u.cliente_id = 'RX-TESTE';
DELETE FROM painel_usuarios WHERE cliente_id = 'RX-TESTE';
DELETE FROM grade_horarios WHERE cliente_id = 'RX-TESTE';
DELETE FROM cadastro WHERE cliente_id = 'RX-TESTE';
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-OUTRA-299', 'jean@rxsync.com.br', 'dono');
\i sql/299_clinica_teste_volta.sql
SET client_min_messages = notice;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = 'RX-TESTE') AND NOT EXISTS (SELECT 1 FROM grade_horarios WHERE cliente_id = 'RX-TESTE')
              AND (SELECT count(*) = 1 FROM painel_usuarios WHERE email = 'jean@rxsync.com.br'), 'e-mail em outra clínica: nada é gravado, sem erro');
ROLLBACK;
