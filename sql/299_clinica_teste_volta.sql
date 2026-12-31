SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/299 · A clínica de teste oficial, RX-TESTE, de volta e pronta para conectar o WhatsApp (DEC-521).
-- O que é: a RX-TESTE do sql/179 (DEC-333) não está mais no cadastro da produção. Este arquivo a cria de novo, com o mesmo
--   código, o mesmo e-mail e o mesmo dono do painel, e já com o mínimo que o primeiro acesso pede em "Sobre a clínica" (o
--   que a rx_conta_minimo e o "salvar" do 24 gravam: o nome, o que atende, quem atende, a duração, o endereço, os horários e
--   a grade). Assim o painel abre direto no passo da agenda, e dele no "Conectar o WhatsApp". Os dados são inventados.
-- O que a protege é a marca interna = 'SIM', como no sql/179: fora dos leads, da Maria, da retomada, do aviso dos Termos, da
--   cobrança (30), do teste grátis (25), da gestão de assinantes (31), da medição e dos totais da Central (DEC-399).
-- A clínica de teste da cobrança (central_config.cobranca_teste_cliente) NÃO muda: o Asaas está na produção (DEC-388).
-- O número do WhatsApp fica vazio: quem escolhe é o dono, no painel (rx_conexao_numero, sql/157 e sql/161).
-- Quem usa: o Jean, pelo painel. Apaga dado: não. Nenhuma tabela, coluna nem função nova.
-- Pode rodar de novo: sim. Se a RX-TESTE já existe (em qualquer situação), nada é gravado nem trocado. Se o e-mail do dono já
--   entra no painel de outra clínica, nada é gravado e fica só um aviso (WARNING), sem travar a publicação.
-- =====================================================================================================================
SET client_min_messages = warning;

DO $$
DECLARE v_email text := 'jean@rxsync.com.br';
BEGIN
  IF EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = 'RX-TESTE') THEN RETURN; END IF;
  -- O e-mail do painel é único (painel_usuarios_email, sql/042).
  IF EXISTS (SELECT 1 FROM painel_usuarios WHERE email = v_email AND cliente_id <> 'RX-TESTE') THEN
    RAISE WARNING 'sql/299: o e-mail do dono já entra no painel de outra clínica; a RX-TESTE não foi criada (DEC-521).';
    RETURN;
  END IF;

  INSERT INTO cadastro (
    cliente_id, interna, nome_exibicao, _nome_fantasia, razao_social, representante_nome, email,
    plano, status, modalidade, ativo, onboarding_status, fuso_horario, instancia_evolution, token_conexao, chave_interna,
    servicos, profissionais, duracao_padrao_min, endereco_atendimento, horario_funcionamento, atualizado_em
  ) VALUES (
    'RX-TESTE', 'SIM', 'Clínica de Teste RXSync', 'Clínica de Teste RXSync', 'RXSync — clínica de teste', 'Equipe RXSync', v_email,
    'Gestao', 'Em implantação', 'contratado', '', 'Concluido', 'America/Sao_Paulo', 'rx-teste', rx_token_28(), rx_token_28(),
    'Consulta de clínica geral e retorno', 'Dra. Exemplo, clínica geral', '30', 'Rua de Exemplo, 100, Centro, Cidade de Exemplo',
    'Segunda: 08:00 às 18:00' || chr(10) || 'Terça: 08:00 às 18:00' || chr(10) || 'Quarta: 08:00 às 18:00' || chr(10)
      || 'Quinta: 08:00 às 18:00' || chr(10) || 'Sexta: 08:00 às 18:00',
    to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD')
  );

  -- A grade que a assistente usa para oferecer horário (0 = domingo): segunda a sexta. Só se não sobrou nenhuma.
  INSERT INTO grade_horarios (cliente_id, dia_semana, hora_inicio, hora_fim)
  SELECT 'RX-TESTE', d, '08:00', '18:00' FROM generate_series(1, 5) d
   WHERE NOT EXISTS (SELECT 1 FROM grade_horarios WHERE cliente_id = 'RX-TESTE');

  -- O dono do painel, sem senha: entra só com o código do e-mail (sql/136).
  INSERT INTO painel_usuarios (cliente_id, email, papel)
  SELECT 'RX-TESTE', v_email, 'dono' WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios WHERE email = v_email);
END $$;
