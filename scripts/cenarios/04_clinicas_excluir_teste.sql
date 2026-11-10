-- Teste do sql/086 (pedidos do Jean, PJ-24 a PJ-28; DEC-190; o "agora" do sql/093, DEC-205), num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: "É uma clínica de teste" só para quem nunca pagou; "Excluir a clínica" apaga na hora a de teste (banco, painel,
-- FAQ, foto, pedidos e o cliente do Asaas na fila) e só encerra hoje a de verdade (e-mail, 15 dias); o nome da clínica e a
-- senha recente no nível 3; excluir várias só de teste, com "EXCLUIR" e o número; o e-mail de entrada do dono (aviso ao
-- antigo e ao novo, sessões e aparelhos saem); a modalidade só na de teste; o 31 tira a linha da de teste depois.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_clinicas_excluir_teste.sql
BEGIN;
SET client_min_messages = notice;
\i scripts/cenarios/04_central_dados.sql
\i scripts/cenarios/04_clientes_dados.sql
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('editar_situacao', 'editar_empresa');
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.x(p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_clinicas(p_acao, repeat('1', 64), p_dados, '10.0.0.1', 'iPad · Safari') $$;
CREATE FUNCTION pg_temp.c3(p_cliente text, p_nome text, p_mais jsonb DEFAULT '{}') RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('cliente_id', p_cliente, 'confirmacao', 'CONFIRMAR', 'confirmacao_nome', p_nome) || p_mais $$;

-- sem sessão
SELECT pg_temp.ok((rx_central_clinicas('cliente_excluir', repeat('9', 64), '{}', '', '') -> 'resposta' ->> 'sair') = 'true', 'sem sessão: sai');
-- níveis
SELECT pg_temp.ok((rx_central_niveis() #>> '{acoes,cliente_excluir}') = '3' AND (rx_central_niveis() #>> '{acoes,cliente_editar_cadastro}') = '2', 'os níveis novos (o e-mail de entrada e a modalidade pelo cliente_editar_cadastro desde o sql/093)');

-- ---- marcar como teste
SELECT pg_temp.ok((pg_temp.x('cliente_marcar_teste', pg_temp.c3('CLI-TESTE-GES', 'Outra')) -> 'resposta' ->> 'mensagem') LIKE 'Para confirmar, digite o nome da clínica%', 'marcar: o nome errado é recusado');
SELECT pg_temp.ok((pg_temp.x('cliente_marcar_teste', pg_temp.c3('CLI-TESTE-PAGOU', 'Clínica Teste Que Pagou')) -> 'resposta' ->> 'mensagem') LIKE '%já pagou%', 'marcar: quem já pagou (Último pagamento) não vira teste');
INSERT INTO combinados_comerciais (cliente_id, tipo, motivo) VALUES ('CLI-TESTE-PAGO', 'pagamento_fora_asaas', 'Pix de teste');
SELECT pg_temp.ok((pg_temp.x('cliente_marcar_teste', pg_temp.c3('CLI-TESTE-PAGO', 'Clínica Teste Paga')) -> 'resposta' ->> 'ok') = 'false', 'marcar: quem pagou fora do Asaas não vira teste');
INSERT INTO asaas_fotos (cliente_id, cobrancas) VALUES ('CLI-TESTE-SUS', '[{"id": "pay_x", "status": "RECEIVED", "pago_em": "2026-09-05"}]');
SELECT pg_temp.ok((pg_temp.x('cliente_marcar_teste', pg_temp.c3('CLI-TESTE-SUS', 'Clínica Teste Suspensa')) -> 'resposta' ->> 'ok') = 'false', 'marcar: cobrança paga na foto do Asaas também conta');
SELECT pg_temp.ok((pg_temp.x('cliente_marcar_teste', pg_temp.c3('CLI-TESTE-GES', 'Clínica Teste Gestão')) -> 'resposta' ->> 'ok') = 'true', 'marcar: quem nunca pagou vira teste');
SELECT pg_temp.ok((SELECT interna FROM cadastro WHERE cliente_id = 'CLI-TESTE-GES') = 'SIM', 'marcar: interna = SIM');
SELECT pg_temp.ok((pg_temp.x('cliente_marcar_teste', pg_temp.c3('CLI-TESTE-GES', 'Clínica Teste Gestão')) -> 'resposta' ->> 'mensagem') LIKE '%já é uma clínica de teste%', 'marcar duas vezes: avisa');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_registro WHERE evento = 'clinica_marcada_teste'), 'marcar: fica no registro');

-- ---- excluir uma clínica de teste: na hora
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-TESTE-GES', 'dono-ges@exemplo.com', 'dono');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em) SELECT 'h-ges', id, 'CLI-TESTE-GES', now() + interval '8 hours' FROM painel_usuarios WHERE email = 'dono-ges@exemplo.com';
INSERT INTO faq (categoria, pergunta, resposta) VALUES ('onb-CLI-TESTE-GES-1', 'P', 'R'), ('onb-CLI-TESTE-GESX-1', 'P', 'R');
INSERT INTO pacientes (paciente_id, cliente_id, nome, telefone) VALUES ('PAC-TESTE-GES-1', 'CLI-TESTE-GES', 'Paciente Teste', '48999990009');
UPDATE cadastro SET asaas_cliente_id = 'cus_teste5' WHERE cliente_id = 'CLI-TESTE-GES';
CREATE TEMP TABLE ex1 AS SELECT pg_temp.x('cliente_excluir', pg_temp.c3('CLI-TESTE-GES', 'Clínica Teste Gestão')) AS r;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'ok' = 'true' AND r -> 'resposta' ->> 'mensagem' LIKE '%saem agora%' AND r -> 'agora' -> 0 ->> 'acao' = 'apagar' FROM ex1), 'excluir a de teste: ok, e o WhatsApp e o Chatwoot saem agora (sql/093)');
SELECT pg_temp.ok((SELECT count(*) FROM pacientes WHERE cliente_id = 'CLI-TESTE-GES') = 0, 'excluir a de teste: os pacientes saem na hora');
SELECT pg_temp.ok((SELECT count(*) FROM painel_usuarios WHERE cliente_id = 'CLI-TESTE-GES') = 0 AND (SELECT encerrada_em IS NOT NULL FROM painel_sessoes WHERE token_hash = 'h-ges'), 'excluir a de teste: a conta do painel sai e a sessão termina');
SELECT pg_temp.ok((SELECT count(*) FROM faq WHERE categoria = 'onb-CLI-TESTE-GES-1') = 0 AND (SELECT count(*) FROM faq WHERE categoria = 'onb-CLI-TESTE-GESX-1') = 1, 'excluir a de teste: só a FAQ dela sai');
SELECT pg_temp.ok((SELECT status = 'Excluir agora' AND ativo = 'NAO' FROM cadastro WHERE cliente_id = 'CLI-TESTE-GES'), 'excluir a de teste: o cadastro fica "Excluir agora" para o 31');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-GES' AND tipo = 'apagar_cliente' AND metodo = 'DELETE' AND caminho = '/customers/cus_teste5'), 'excluir a de teste: o cliente do Asaas (sandbox) vai para a fila');
SELECT pg_temp.ok((pg_temp.x('cliente_excluir', pg_temp.c3('CLI-TESTE-GES', 'Clínica Teste Gestão')) -> 'resposta' ->> 'mensagem') = 'Esta clínica já foi excluída.', 'excluir de novo: avisa');
-- o 31: só tira a linha depois do "apagar_dados" (Dados apagados) e nunca a de verdade
SELECT pg_temp.ok(rx_clinica_teste_remover('CLI-TESTE-GES') = 0, 'o 31 ainda não tira a linha antes de apagar fora do banco');
UPDATE cadastro SET status = 'Dados apagados' WHERE cliente_id IN ('CLI-TESTE-GES', 'CLI-TESTE-SUS');
SELECT pg_temp.ok(rx_clinica_teste_remover('CLI-TESTE-GES') = 1, 'o 31 tira a linha da de teste depois do apagar_dados');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = 'CLI-TESTE-GES'), 'a linha da de teste saiu do cadastro');
SELECT pg_temp.ok(rx_clinica_teste_remover('CLI-TESTE-SUS') = 0, 'a de verdade nunca sai do cadastro');
UPDATE cadastro SET status = 'Suspenso' WHERE cliente_id = 'CLI-TESTE-SUS';

-- ---- excluir uma clínica de verdade: encerra hoje
SELECT pg_temp.ok((pg_temp.x('cliente_excluir', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial')) -> 'resposta' ->> 'mensagem') LIKE 'Escreva o motivo%', 'excluir a de verdade: pede o motivo');
CREATE TEMP TABLE ex2 AS SELECT pg_temp.x('cliente_excluir', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', '{"motivo": "Pedido da clínica por e-mail"}')) AS r;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'encerrada' = 'true' AND r -> 'email_clinica' ->> 'para' = 'teste-ess@exemplo.com'
                     AND r -> 'email_clinica' ->> 'html' LIKE '%15 dias%' FROM ex2), 'excluir a de verdade: encerra hoje e manda o e-mail dos 15 dias');
SELECT pg_temp.ok((SELECT cancelar_em = to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date, 'YYYY-MM-DD') AND interna IS DISTINCT FROM 'SIM' AND status <> 'Excluir agora'
                   FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS'), 'excluir a de verdade: cancelar_em = hoje, nada apagado na hora');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'apagar_cliente'), 'excluir a de verdade: o Asaas fica com o 31 (cancelar), sem apagar o cliente');

-- ---- senha recente no nível 3
UPDATE central_sessoes SET senha_em = now() - interval '13 hours';
SELECT pg_temp.ok((pg_temp.x('cliente_excluir', pg_temp.c3('CLI-TESTE-NOVA', 'Clínica Nova de Teste')) -> 'resposta' ->> 'pedir_senha') = 'true', 'nível 3 com a senha de 13 horas atrás: pede a senha');
UPDATE central_sessoes SET senha_em = now();

-- ---- excluir várias: só de teste
UPDATE cadastro SET interna = 'SIM' WHERE cliente_id = 'CLI-TESTE-NOVA';
SELECT pg_temp.ok((pg_temp.x('cliente_excluir_lote', '{"ids": ["CLI-TESTE-NOVA", "CLI-TESTE-PAGO"], "confirmacao": "CONFIRMAR", "confirmacao_nome": "EXCLUIR", "quantas": "2"}') -> 'resposta' ->> 'mensagem') LIKE 'Só clínicas de teste%', 'lote: uma de verdade no meio, nada é apagado');
SELECT pg_temp.ok((SELECT status FROM cadastro WHERE cliente_id = 'CLI-TESTE-NOVA') <> 'Excluir agora', 'lote recusado: a de teste continua');
SELECT pg_temp.ok((pg_temp.x('cliente_excluir_lote', '{"ids": ["CLI-TESTE-NOVA"], "confirmacao": "CONFIRMAR", "confirmacao_nome": "EXCLUIR", "quantas": "2"}') -> 'resposta' ->> 'mensagem') LIKE '%EXCLUIR e o número de clínicas (1)%', 'lote: o número errado é recusado');
SELECT pg_temp.ok((pg_temp.x('cliente_excluir_lote', '{"ids": ["CLI-TESTE-NOVA"], "confirmacao": "CONFIRMAR", "confirmacao_nome": "excluir", "quantas": "1"}') -> 'resposta' ->> 'excluidas') = '1', 'lote: "excluir" e 1 apaga');
SELECT pg_temp.ok((SELECT status FROM cadastro WHERE cliente_id = 'CLI-TESTE-NOVA') = 'Excluir agora', 'lote: a de teste fica "Excluir agora"');

-- ---- o e-mail de entrada do dono
SELECT pg_temp.ok((pg_temp.x('cliente_editar_cadastro', pg_temp.c3('CLI-TESTE-PAGO', 'Clínica Teste Paga', '{"login_email": "novo@exemplo.com"}')) -> 'resposta' ->> 'mensagem') LIKE '%ainda não tem conta no painel%', 'login: sem conta no painel, avisa');
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-TESTE-PAGO', 'antigo@exemplo.com', 'dono'), ('CLI-OUTRA', 'ocupado@exemplo.com', 'dono');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em) SELECT 'h-pago', id, 'CLI-TESTE-PAGO', now() + interval '8 hours' FROM painel_usuarios WHERE email = 'antigo@exemplo.com';
SELECT pg_temp.ok((pg_temp.x('cliente_editar_cadastro', pg_temp.c3('CLI-TESTE-PAGO', 'Clínica Teste Paga', '{"login_email": "Ocupado@Exemplo.com"}')) -> 'resposta' ->> 'mensagem') LIKE '%já entra em outro painel%', 'login: e-mail de outro painel é recusado');
CREATE TEMP TABLE lg AS SELECT pg_temp.x('cliente_editar_cadastro', pg_temp.c3('CLI-TESTE-PAGO', 'Clínica Teste Paga', '{"login_email": " Novo@Exemplo.com "}')) AS r;
SELECT pg_temp.ok((SELECT r -> 'email_clinica' ->> 'para' = 'antigo@exemplo.com' AND r -> 'email_clinica' ->> 'cc' = 'novo@exemplo.com' FROM lg), 'login: o aviso vai ao e-mail antigo e ao novo');
SELECT pg_temp.ok((SELECT email FROM painel_usuarios WHERE cliente_id = 'CLI-TESTE-PAGO') = 'novo@exemplo.com' AND (SELECT encerrada_em IS NOT NULL FROM painel_sessoes WHERE token_hash = 'h-pago'), 'login: trocado (minúsculo) e a sessão termina');

-- ---- a modalidade: só na de teste
SELECT pg_temp.ok((pg_temp.x('cliente_editar_cadastro', '{"cliente_id": "CLI-TESTE-PAGO", "confirmacao": "CONFIRMAR", "modalidade": "teste"}') -> 'resposta' ->> 'mensagem') LIKE '%só muda na clínica de teste%', 'modalidade: a de verdade não muda');
UPDATE cadastro SET interna = 'SIM', status = 'Ativo' WHERE cliente_id = 'CLI-TESTE-PAGOU';
SELECT pg_temp.ok((pg_temp.x('cliente_editar_cadastro', '{"cliente_id": "CLI-TESTE-PAGOU", "confirmacao": "CONFIRMAR", "modalidade": "contratado"}') -> 'resposta' ->> 'ok') = 'true', 'modalidade: a de teste muda');
SELECT pg_temp.ok((SELECT modalidade FROM cadastro WHERE cliente_id = 'CLI-TESTE-PAGOU') = 'contratado', 'modalidade: gravada');

-- ---- a origem da campanha
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'cadastro' AND column_name = 'origem_campanha'), 'cadastro.origem_campanha existe');
ROLLBACK;
