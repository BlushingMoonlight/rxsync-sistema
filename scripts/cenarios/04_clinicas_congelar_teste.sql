-- Teste do sql/093 (grupo B do plano de 10/11/2026; DEC-205 e DEC-206), num banco LOCAL com instalacao/, sql/historico/
-- e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: congelar (só contratada e no ar, sem cobrança vencida; a assinatura sai pela fila, o painel fecha, o WhatsApp
-- desconecta na hora, 90 dias), renovar, reativar (o vencimento, a assinatura nova pela fila e o código dela no cadastro,
-- os dias somados); o cadastro numa folha só (nada mudou, o nível 3 quando o e-mail de entrada muda, a empresa pela regra
-- de sempre, a modalidade só na de teste); a lista da Central ("saiu"); a planilha da agenda e dos pacientes (sem
-- fórmula); excluir a de verdade sem o pedido (encerra hoje, desconecta na hora) e a pedido dela (apaga na hora e guarda
-- o mínimo).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/04_clinicas_congelar_teste.sql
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
CREATE FUNCTION pg_temp.hoje(p int DEFAULT 0) RETURNS text LANGUAGE sql AS $$ SELECT ((now() AT TIME ZONE 'America/Sao_Paulo')::date + p)::text $$;

SELECT pg_temp.ok((rx_central_niveis() #>> '{acoes,cliente_congelar}') = '3' AND (rx_central_niveis() #>> '{acoes,cliente_editar_cadastro}') = '2'
                  AND (rx_central_niveis() #>> '{acoes,cliente_congelar_renovar}') = '2', 'os níveis das ações novas');
SELECT pg_temp.ok(NOT (rx_central_ia_acoes() && ARRAY['cliente_congelar', 'cliente_descongelar', 'cliente_congelar_renovar', 'cliente_editar_cadastro']),
  'as ações novas ficam fora do assistente da Central');

-- ---- congelar
SELECT pg_temp.ok((pg_temp.x('cliente_congelar', pg_temp.c3('CLI-TESTE-PAGO', 'Clínica Teste Paga', '{"motivo": "Férias da clínica", "combinado": "e-mail de 10/11"}'))
                   -> 'resposta' ->> 'mensagem') LIKE 'Só dá para congelar%', 'congelar: só a clínica no ar (Pago, em implantação, é recusada)');
SELECT pg_temp.ok((pg_temp.x('cliente_congelar', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', '{"motivo": "Férias"}'))
                   -> 'resposta' ->> 'mensagem') LIKE 'Escreva o motivo e como foi combinado%', 'congelar: pede o motivo e o combinado');
UPDATE asaas_fotos SET cobrancas = jsonb_set(cobrancas, '{0,status}', '"OVERDUE"') WHERE cliente_id = 'CLI-TESTE-ESS';
SELECT pg_temp.ok((pg_temp.x('cliente_congelar', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', '{"motivo": "Férias da clínica", "combinado": "e-mail de 10/11"}'))
                   -> 'resposta' ->> 'mensagem') LIKE 'Há cobrança vencida%', 'congelar: com cobrança vencida, recusa');
UPDATE asaas_fotos SET cobrancas = jsonb_set(cobrancas, '{0,status}', '"PENDING"') WHERE cliente_id = 'CLI-TESTE-ESS';
INSERT INTO painel_usuarios (cliente_id, email, papel) VALUES ('CLI-TESTE-ESS', 'dono-ess@exemplo.com', 'dono');
INSERT INTO painel_sessoes (token_hash, usuario_id, cliente_id, expira_em) SELECT 'h-ess', id, 'CLI-TESTE-ESS', now() + interval '8 hours' FROM painel_usuarios WHERE email = 'dono-ess@exemplo.com';
SELECT pg_temp.ok(rx_painel_aberto('CLI-TESTE-ESS'), 'antes de congelar, o painel abre');
CREATE TEMP TABLE cg AS SELECT pg_temp.x('cliente_congelar', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', '{"motivo": "Férias da clínica", "combinado": "e-mail de 10/11"}')) AS r;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'ok' = 'true' AND r -> 'agora' -> 0 ->> 'acao' = 'desconectar' AND r -> 'agora' -> 0 ->> 'cliente_id' = 'CLI-TESTE-ESS' FROM cg),
  'congelar: ok, e o 31 desconecta o WhatsApp na hora');
SELECT pg_temp.ok((SELECT r -> 'email_clinica' ->> 'para' = 'teste-ess@exemplo.com' AND r -> 'email_clinica' ->> 'html' LIKE '%não há cobrança%' FROM cg), 'congelar: o e-mail à clínica');
SELECT pg_temp.ok((SELECT status = 'Congelado' AND ativo = 'NAO' AND congelado_em = pg_temp.hoje() AND congelado_ate = pg_temp.hoje(90)
                          AND congelado_status_antes = 'Ativo' AND congelado_proximo_venc = '2026-10-20' FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS'),
  'congelar: situação, 90 dias e o próximo vencimento da foto (sem a taxa)');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'cancelar_assinatura' AND metodo = 'DELETE'
                           AND caminho = '/subscriptions/sub_teste1' AND efeito ->> 'asaas_assinatura_id' = ''), 'congelar: a assinatura sai do Asaas pela fila');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM combinados_comerciais WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'congelamento' AND combinado = 'e-mail de 10/11'), 'congelar: o combinado fica registrado');
SELECT pg_temp.ok(NOT rx_painel_aberto('CLI-TESTE-ESS') AND (SELECT encerrada_em IS NOT NULL FROM painel_sessoes WHERE token_hash = 'h-ess'), 'congelar: o painel fecha e a sessão termina');
SELECT pg_temp.ok((pg_temp.x('cliente_congelar', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', '{"motivo": "De novo", "combinado": "de novo"}'))
                   -> 'resposta' ->> 'ok') = 'false', 'congelar duas vezes: recusa');
-- o pedido ao Asaas deu certo: o código da assinatura sai do cadastro
UPDATE central_pedidos_asaas SET status = 'enviando' WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'cancelar_assinatura';
SELECT rx_asaas_pedido_resultado((SELECT id FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'cancelar_assinatura'), true, 'ok apagada', '[]');
SELECT pg_temp.ok((SELECT asaas_assinatura_id = '' FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS'), 'congelar: depois do Asaas, a assinatura sai do cadastro');

-- ---- renovar
SELECT pg_temp.ok((pg_temp.x('cliente_congelar_renovar', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR"}') -> 'resposta' ->> 'ok') = 'true', 'renovar: ok');
SELECT pg_temp.ok((SELECT congelado_ate = pg_temp.hoje(180) FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS'), 'renovar: mais 90 dias');
SELECT pg_temp.ok((pg_temp.x('cliente_congelar_renovar', '{"cliente_id": "CLI-TESTE-PAGO", "confirmacao": "CONFIRMAR"}') -> 'resposta' ->> 'ok') = 'false', 'renovar: só a congelada');

-- ---- a lista da Central
SELECT pg_temp.ok((SELECT x ->> 'congelado_ate' = pg_temp.hoje(180) AND x ->> 'saiu' = 'false' FROM jsonb_array_elements(rx_central_tela_clientes() -> 'clientes') x WHERE x ->> 'cliente_id' = 'CLI-TESTE-ESS'),
  'lista: a congelada continua (não "saiu") e leva o congelado_ate');

-- ---- reativar
UPDATE cadastro SET congelado_em = pg_temp.hoje(-10) WHERE cliente_id = 'CLI-TESTE-ESS';
SELECT pg_temp.ok((pg_temp.x('cliente_descongelar', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', jsonb_build_object('vencimento', pg_temp.hoje())))
                   -> 'resposta' ->> 'mensagem') LIKE 'Escolha o próximo vencimento%', 'reativar: o vencimento precisa ser depois de hoje');
CREATE TEMP TABLE rv AS SELECT pg_temp.x('cliente_descongelar', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', jsonb_build_object('vencimento', pg_temp.hoje(5)))) AS r;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'ok' = 'true' AND r -> 'email_clinica' ->> 'html' LIKE '%a tela Hoje, botão "Reconectar"%' FROM rv), 'reativar: ok, e o e-mail diz como reconectar o WhatsApp');
SELECT pg_temp.ok((SELECT status = 'Ativo' AND ativo = 'SIM' AND congelado_em = '' AND congelado_ate = '' AND congelado_dias_total = '10'
                   FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS'), 'reativar: volta ao que era e soma os 10 dias congelados');
SELECT pg_temp.ok((SELECT corpo ->> 'nextDueDate' = pg_temp.hoje(5) AND corpo ->> 'cycle' = 'MONTHLY' AND corpo ->> 'customer' = 'cus_teste1'
                          AND (corpo ->> 'value')::numeric = 299 AND corpo ->> 'externalReference' = 'CLI-TESTE-ESS' AND metodo = 'POST' AND caminho = '/subscriptions'
                   FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'assinatura_recriar'), 'reativar: a assinatura nova vai para a fila com o vencimento escolhido');
UPDATE central_pedidos_asaas SET status = 'enviando' WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'assinatura_recriar';
SELECT rx_asaas_pedido_resultado((SELECT id FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'assinatura_recriar'), true, 'ok ACTIVE sub_nova123', '[]');
SELECT pg_temp.ok((SELECT asaas_assinatura_id = 'sub_nova123' AND asaas_valor::numeric = 299 FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS'), 'reativar: o código da assinatura nova vai para o cadastro');
SELECT pg_temp.ok(rx_painel_aberto('CLI-TESTE-ESS'), 'reativar: o painel abre de novo');

-- ---- o cadastro numa folha só
SELECT pg_temp.ok((pg_temp.x('cliente_editar_cadastro', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR", "login_email": "dono-ess@exemplo.com"}')
                   -> 'resposta' ->> 'mensagem') = 'Nada mudou.', 'cadastro: o mesmo e-mail de entrada não muda nada');
SELECT pg_temp.ok((pg_temp.x('cliente_editar_cadastro', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR", "login_email": "outro@exemplo.com"}')
                   -> 'resposta' ->> 'nivel') = '3', 'cadastro: trocar o e-mail de entrada pede o nível 3 (o nome da clínica)');
CREATE TEMP TABLE cd AS SELECT pg_temp.x('cliente_editar_cadastro', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial',
  '{"login_email": "Outro@Exemplo.com", "campos": {"telefone": "48999990777"}}')) AS r;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'ok' = 'true' AND r -> 'email_clinica' ->> 'para' = 'dono-ess@exemplo.com' AND r -> 'email_clinica' ->> 'cc' = 'outro@exemplo.com' FROM cd),
  'cadastro: salvo junto, e o aviso vai ao e-mail antigo e ao novo');
SELECT pg_temp.ok((SELECT telefone = '48999990777' FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS') AND (SELECT email FROM painel_usuarios WHERE cliente_id = 'CLI-TESTE-ESS') = 'outro@exemplo.com',
  'cadastro: o telefone e o e-mail de entrada gravados');
SELECT pg_temp.ok((pg_temp.x('cliente_editar_cadastro', '{"cliente_id": "CLI-TESTE-ESS", "confirmacao": "CONFIRMAR", "modalidade": "teste"}')
                   -> 'resposta' ->> 'mensagem') LIKE '%só muda na clínica de teste%', 'cadastro: a modalidade só muda na de teste');

-- ---- a planilha da agenda e dos pacientes
INSERT INTO pacientes (paciente_id, cliente_id, nome, telefone) VALUES ('PAC-TESTE-ESS-1', 'CLI-TESTE-ESS', '=HYPERLINK("x")', '48999990009');
SELECT pg_temp.ok((SELECT (x ->> 'pacientes') LIKE '%"''=HYPERLINK(""x"")"%' AND (x ->> 'n_pacientes')::int = 1 AND (x ->> 'agenda') LIKE '%Código,Início,Fim%'
                   FROM (SELECT rx_dados_clinica_csv('CLI-TESTE-ESS') AS x) y), 'planilha: os pacientes, sem fórmula, e o cabeçalho da agenda');

-- ---- excluir a de verdade sem o pedido: encerra hoje e desconecta na hora
CREATE TEMP TABLE e1 AS SELECT pg_temp.x('cliente_excluir', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', '{"motivo": "Contrato encerrado pela equipe"}')) AS r;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'encerrada' = 'true' AND r -> 'agora' -> 0 ->> 'acao' = 'desconectar' FROM e1), 'excluir sem o pedido: encerra hoje e desconecta na hora');
SELECT pg_temp.ok((SELECT cancelar_em = pg_temp.hoje() AND ativo = 'NAO' AND status = 'Ativo' FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS'), 'excluir sem o pedido: a assistente para; os dados ficam 15 dias');
SELECT pg_temp.ok((SELECT x ->> 'saiu' = 'true' FROM jsonb_array_elements(rx_central_tela_clientes() -> 'clientes') x WHERE x ->> 'cliente_id' = 'CLI-TESTE-ESS'),
  'lista: a clínica encerrada hoje sai de "Todas" na hora');

-- ---- excluir a de verdade a pedido dela: apaga na hora e guarda o mínimo
UPDATE cadastro SET cancelar_em = '', ativo = 'SIM' WHERE cliente_id = 'CLI-TESTE-ESS';
SELECT pg_temp.ok((pg_temp.x('cliente_excluir', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial', '{"motivo": "A clínica fechou", "a_pedido": "true"}'))
                   -> 'resposta' ->> 'mensagem') LIKE 'Escreva como a clínica pediu%', 'excluir a pedido: pede como a clínica pediu');
CREATE TEMP TABLE e2 AS SELECT pg_temp.x('cliente_excluir', pg_temp.c3('CLI-TESTE-ESS', 'Clínica Teste Essencial',
  '{"motivo": "A clínica fechou", "a_pedido": "true", "combinado": "e-mail do dono de 10/11"}')) AS r;
SELECT pg_temp.ok((SELECT r -> 'resposta' ->> 'excluida' = 'true' AND r -> 'agora' -> 0 ->> 'acao' = 'apagar' AND r -> 'email_clinica' ->> 'html' LIKE '%Como você pediu%' FROM e2),
  'excluir a pedido: ok, o 31 apaga o WhatsApp e o Chatwoot na hora e a clínica recebe o e-mail');
SELECT pg_temp.ok((SELECT count(*) FROM pacientes WHERE cliente_id = 'CLI-TESTE-ESS') = 0 AND (SELECT count(*) FROM painel_usuarios WHERE cliente_id = 'CLI-TESTE-ESS') = 0,
  'excluir a pedido: os pacientes e a conta do painel saem na hora');
SELECT pg_temp.ok((SELECT status = 'Excluir agora' AND cnpj = '11222333000181' FROM cadastro WHERE cliente_id = 'CLI-TESTE-ESS'), 'excluir a pedido: o cadastro fica (5 anos) e vai para o 31');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM combinados_comerciais WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'exclusao_a_pedido' AND combinado = 'e-mail do dono de 10/11'),
  'excluir a pedido: o pedido fica registrado');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'cancelar_assinatura' AND caminho = '/subscriptions/sub_nova123' AND status = 'pendente')
                  AND NOT EXISTS (SELECT 1 FROM central_pedidos_asaas WHERE cliente_id = 'CLI-TESTE-ESS' AND tipo = 'apagar_cliente'),
  'excluir a pedido: só a assinatura sai do Asaas (o cliente e as cobranças pagas ficam)');
SELECT pg_temp.ok(rx_clinica_teste_remover('CLI-TESTE-ESS') = 0, 'excluir a pedido: o 31 nunca tira a linha da de verdade');
ROLLBACK;
