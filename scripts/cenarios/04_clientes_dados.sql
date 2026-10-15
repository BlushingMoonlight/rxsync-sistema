-- Dados de teste da aba Clientes da Central (workflow 04, sql/029) para o banco LOCAL do simulador. Nunca na produção.
-- Rode depois do 04_central_dados.sql (que cria a sessão 1111…). Liga no banco LOCAL as chaves da aba Clientes (na
-- produção elas começam desligadas) e cria 3 clínicas de teste:
--   CLI-TESTE-ESS (Essencial, contratado, com assinatura no Asaas e uma cobrança aberta na foto),
--   CLI-TESTE-GES (Gestao, teste grátis no ar há 5 dias, sem cobrança),
--   CLI-TESTE-SUS (Gestao, suspensa pelo 31, sem motivo = inadimplência),
--   CLI-TESTE-NOVA (Essencial, contratado, aceite registrado e cobrança criada, nunca pagou: a única que pode ser a
--   clínica de teste da cobrança), CLI-TESTE-PAGO (Pago, contratado) e CLI-TESTE-PAGOU (teste encerrado, mas já teve
--   pagamento confirmado).
DELETE FROM recursos_liberados WHERE cliente_id LIKE 'CLI-TESTE-%';
DELETE FROM combinados_comerciais WHERE cliente_id LIKE 'CLI-TESTE-%';
DELETE FROM central_pedidos_asaas WHERE cliente_id LIKE 'CLI-TESTE-%';
DELETE FROM asaas_fotos WHERE cliente_id LIKE 'CLI-TESTE-%';
DELETE FROM uso_mensagens WHERE cliente_id LIKE 'CLI-TESTE-%';
DELETE FROM cadastro WHERE cliente_id LIKE 'CLI-TESTE-%';
SELECT rx_tabela_inserir('cadastro', x) FROM jsonb_array_elements('[
  {"cliente_id": "CLI-TESTE-ESS", "plano": "Essencial", "status": "Ativo", "ativo": "SIM", "modalidade": "contratado", "_ciclo": "mensal",
   "nome_exibicao": "Clínica Teste Essencial", "razao_social": "Clinica Teste Ltda", "cnpj": "11222333000181", "representante_nome": "Ana Teste",
   "representante_cpf": "12345678909", "email": "teste-ess@exemplo.com", "telefone": "48999990001", "valor_mensal": "299", "valor_setup": "999",
   "data_aceite": "01/10/2026, 10:00:00", "versao_termos": "2026-10-v3", "ip_aceite": "10.0.0.9", "data_golive": "2026-10-05",
   "asaas_cliente_id": "cus_teste1", "asaas_assinatura_id": "sub_teste1", "asaas_valor": "299", "asaas_taxa_id": "pay_taxa1",
   "token_autoedicao": "TkTesteEssabcdefghijkmnopqrs", "token_conexao": "TcTesteEssabcdefghijkmnopqrs", "numero_whatsapp": "4830001000"},
  {"cliente_id": "CLI-TESTE-GES", "plano": "Gestao", "status": "Ativo", "ativo": "SIM", "modalidade": "teste", "nome_exibicao": "Clínica Teste Gestão",
   "email": "teste-ges@exemplo.com", "data_golive": "2026-10-10", "trial_fim": "2026-10-17", "trial_aviso": "2026-10-15",
   "valor_mensal": "599", "token_autoedicao": "TkTesteGesabcdefghijkmnopqrs"},
  {"cliente_id": "CLI-TESTE-SUS", "plano": "Gestao", "status": "Suspenso", "ativo": "NAO", "modalidade": "contratado", "nome_exibicao": "Clínica Teste Suspensa",
   "email": "teste-sus@exemplo.com", "suspenso_em": "2026-10-01", "suspensao_motivo": "", "data_golive": "2026-09-01"},
  {"cliente_id": "CLI-TESTE-NOVA", "plano": "Essencial", "status": "Aceite registrado", "ativo": "NAO", "modalidade": "contratado",
   "_nome_fantasia": "Clínica Nova de Teste", "email": "teste-nova@exemplo.com", "data_aceite": "15/10/2026, 09:00:00",
   "asaas_cliente_id": "cus_teste9", "asaas_assinatura_id": "sub_teste9", "asaas_valor": "299", "valor_mensal": "299"},
  {"cliente_id": "CLI-TESTE-PAGO", "plano": "Gestao", "status": "Pago", "ativo": "NAO", "modalidade": "contratado",
   "nome_exibicao": "Clínica Teste Paga", "email": "teste-pago@exemplo.com", "asaas_cliente_id": "cus_teste8"},
  {"cliente_id": "CLI-TESTE-PAGOU", "plano": "Gestao", "status": "Teste encerrado", "ativo": "NAO", "modalidade": "teste",
   "nome_exibicao": "Clínica Teste Que Pagou", "email": "teste-pagou@exemplo.com", "asaas_cliente_id": "cus_teste7",
   "asaas_ultimo_pagamento": "2026-10-02"}
]'::jsonb) x;
INSERT INTO asaas_fotos (cliente_id, cobrancas) VALUES ('CLI-TESTE-ESS',
  '[{"id": "pay_mes1", "status": "PENDING", "valor": 299, "vencimento": "2026-10-20", "pago_em": "", "forma": "PIX", "assinatura": "sub_teste1", "taxa": false},
    {"id": "pay_taxa1", "status": "PENDING", "valor": 999, "vencimento": "2026-10-20", "pago_em": "", "forma": "PIX", "assinatura": "", "taxa": true}]');
UPDATE central_config SET valor = 'SIM' WHERE fase = 4 AND chave <> 'cobranca_teste_cliente';
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('editar_limites', 'editar_chaves_api');
UPDATE central_config SET valor = '' WHERE chave = 'cobranca_teste_cliente';
