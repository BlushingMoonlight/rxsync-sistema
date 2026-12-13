-- RXSync: a clínica de teste nova, do zero (DEC-333).
-- O que é: uma clínica de teste interna nova, RX-TESTE, zerada (sem consulta, paciente, conversa, uso nem cobrança), com
--   o e-mail do cadastro e o dono do painel jean@rxsync.com.br. Ela nasce com interna = 'SIM' (a marca do sql/005,
--   DEC-020), e é essa marca que a deixa fora de tudo o que sai para fora:
--     - leads (rx_leads_fontes e rx_leads, sql/124): só entra cadastro com interna <> 'SIM';
--     - avisos à Maria (rx_maria_evento e rx_maria_evento_cliente, sql/135; rx_maria_parados): a interna nunca gera evento;
--     - retomada do cadastro por e-mail (rx_retomada_etapa e rx_retomada_lote, sql/153, workflow 47): fora a interna;
--     - aviso de 30 dias dos Termos (rx_termos_com_conta, sql/142): fora a interna;
--     - cobrança, teste grátis e resumo do teste (workflows 25, 30 e 31): ignoram interna = 'SIM' (sql/005);
--     - medição do cadastro (cadastro_marcos, sql/155): a interna não conta;
--     - e-mail de cadastro e de boas-vindas (workflow 20 e 22): saem só do formulário do site; a clínica nasce aqui, por
--       SQL, sem passar por eles, e o "Reenviar o onboarding" da Central recusa a interna (sql/152).
--   A RX-TESTE-INTERNA antiga (sql/005) fica como está: este arquivo não a lê nem a muda. Quem é a "clínica de teste da
--   cobrança" (central_config.cobranca_teste_cliente) também não muda aqui: é decisão do Jean, pela ficha da Central.
-- Quem usa: o Jean, para testar o painel e o atendimento (entra no painel pelo e-mail, com o código, como qualquer dono).
-- Pode rodar de novo sem problema: a clínica e o dono só entram se faltarem (ON CONFLICT DO NOTHING); nada é apagado nem
--   trocado. Se o e-mail já for de uma pessoa do painel de OUTRA clínica, nada é gravado (nem a clínica sem dono) e o
--   arquivo só deixa um aviso (WARNING) no registro da publicação: sem erro, para não travar a publicação dos outros arquivos e workflows.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- O e-mail do painel é único (painel_usuarios_email, sql/042): confere antes de gravar qualquer coisa. Se já for de
-- outra clínica, a clínica e o dono não entram (o WHERE abaixo) e fica o aviso; o resto da publicação segue.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM painel_usuarios WHERE email = 'jean@rxsync.com.br' AND cliente_id <> 'RX-TESTE') THEN
    RAISE WARNING 'sql/179: o e-mail do dono já entra no painel de outra clínica; a RX-TESTE não foi criada (DEC-333).';
  END IF;
END $$;

-- A clínica. Os tokens são sorteados aqui, como no sql/005 (28 caracteres), para não ficarem no repositório.
-- Entra como "Em implantação", plano Gestão, contratada, sem WhatsApp conectado: o go-live só acontece se o Jean conectar
-- um número de teste (workflow 23), como na RX-TESTE-INTERNA.
INSERT INTO cadastro (
  cliente_id, interna, nome_exibicao, razao_social, representante_nome, email,
  plano, status, modalidade, ativo, fuso_horario, instancia_evolution,
  token_conexao, token_autoedicao
)
SELECT
  'RX-TESTE', 'SIM', 'Clínica de Teste RXSync',
  'RXSync — clínica de teste', 'Equipe RXSync', 'jean@rxsync.com.br',
  'Gestao', 'Em implantação', 'contratado', '', 'America/Sao_Paulo', 'rx-teste',
  substr(md5(random()::text || clock_timestamp()::text), 1, 28),
  substr(md5(random()::text || clock_timestamp()::text), 1, 28)
 WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE email = 'jean@rxsync.com.br' AND cliente_id <> 'RX-TESTE')
ON CONFLICT (cliente_id) DO NOTHING;

-- O dono do painel, sem senha (ele entra pelo código de 6 dígitos ao e-mail e cria a senha no primeiro acesso, sql/042).
INSERT INTO painel_usuarios (cliente_id, email, papel)
SELECT 'RX-TESTE', 'jean@rxsync.com.br', 'dono'
 WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE email = 'jean@rxsync.com.br');
