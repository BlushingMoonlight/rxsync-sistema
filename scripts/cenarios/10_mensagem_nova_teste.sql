-- Teste do sql/128 (DEC-272, P1 de 05/12/2026): o 10 só responde mensagem nova, uma vez cada, e o arquivo vai para a equipe.
-- Confere: a mesma mensagem (o mesmo WAID) reserva uma vez só, mesmo chegando de novo (a reentrega da Evolution); outra
-- mensagem e outra caixa reservam; a instância da Evolution volta da clínica; a rajada conta as conversas da caixa nos
-- últimos 3 minutos; caixa ou mensagem vazias seguem (nova = true, sem gravar); o arquivo abre o "Precisa de você" só na
-- primeira vez da conversa em 24 horas, e o ambiente de teste não abre; depois de 24 horas, abre de novo.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/10_mensagem_nova_teste.sql
\set ON_ERROR_STOP 1
\i scripts/cenarios/10_mensagem_nova_dados.sql
DO $$
DECLARE r json; n int;
BEGIN
  r := rx_mensagem_reservar('7701', 'WAID:AAA1', '5101', '');
  ASSERT (r->>'nova')::boolean, 'a primeira chegada reserva';
  ASSERT r->>'instancia' = 'clinica-msg-nova', 'a instância vem da clínica da caixa: ' || r::text;
  r := rx_mensagem_reservar('7701', 'WAID:AAA1', '5101', '');
  ASSERT NOT (r->>'nova')::boolean, 'a reentrega da mesma mensagem não reserva';
  r := rx_mensagem_reservar('7701', 'WAID:AAA1', '5101', '');
  ASSERT NOT (r->>'nova')::boolean, 'nem na terceira vez';
  r := rx_mensagem_reservar('9999', 'WAID:AAA1', '5101', '');
  ASSERT (r->>'nova')::boolean, 'a mesma chave em outra caixa é outra mensagem';
  ASSERT r->>'instancia' = '', 'caixa sem clínica: sem instância';
  r := rx_mensagem_reservar('7701', 'cw:9102', '5102', '');
  ASSERT (r->>'nova')::boolean, 'sem o WAID, vale o id do Chatwoot';
  PERFORM rx_mensagem_reservar('7701', 'WAID:EEE' || g, (5200 + g)::text, '') FROM generate_series(1, 4) g;
  r := rx_mensagem_reservar('7701', 'WAID:BBB1', '5300', '');
  ASSERT (r->>'rajada')::int = 7, 'a rajada conta as conversas da caixa nos últimos 3 minutos: ' || r::text;
  r := rx_mensagem_reservar('', 'WAID:CCC1', '1', '');
  ASSERT (r->>'nova')::boolean AND (r->>'rajada')::int = 0, 'sem a caixa, segue sem gravar';
  SELECT count(*) INTO n FROM estado_workflows WHERE workflow = '10_mensagem' AND chave LIKE '|%';
  ASSERT n = 0, 'nada gravado sem a caixa';
  -- reservas de mais de 7 dias saem; a mensagem volta a ser nova (não acontece: a Evolution não guarda tanto)
  UPDATE estado_workflows SET atualizado_em = now() - interval '8 days' WHERE workflow = '10_mensagem' AND chave = '7701|WAID:AAA1';
  r := rx_mensagem_reservar('7701', 'WAID:DDD1', '5400', '');
  SELECT count(*) INTO n FROM estado_workflows WHERE workflow = '10_mensagem' AND chave = '7701|WAID:AAA1';
  ASSERT n = 0, 'a reserva de mais de 7 dias saiu';

  -- o arquivo: o "Recebi" uma vez por conversa em 24 horas; o "Precisa de você" abre uma vez e avisa a equipe
  r := rx_arquivo_para_equipe('msg-nova', 5101, 1, 'Paciente Teste', '+55 47 99999-0001', false);
  ASSERT (r->>'primeira')::boolean AND (r->>'chamado')::boolean, 'o primeiro arquivo da conversa: ' || r;
  r := rx_arquivo_para_equipe('msg-nova', 5101, 1, 'Paciente Teste', '+55 47 99999-0001', false);
  ASSERT NOT (r->>'primeira')::boolean AND NOT (r->>'chamado')::boolean, 'o segundo arquivo não: ' || r;
  r := rx_arquivo_para_equipe('msg-nova', 5101, 1, 'Paciente Teste', '+55 47 99999-0001', false);
  ASSERT NOT (r->>'primeira')::boolean, 'nem o terceiro';
  SELECT count(*) INTO n FROM atendimento_chamados WHERE cliente_id = 'msg-nova' AND conversa_id = 5101 AND resolvido_em IS NULL;
  ASSERT n = 1, 'um chamado aberto só: ' || n;
  SELECT count(*) INTO n FROM atendimento_chamados WHERE cliente_id = 'msg-nova' AND conversa_id = 5101 AND telefone = '5547999990001';
  ASSERT n = 1, 'o telefone só com dígitos';
  r := rx_arquivo_para_equipe('msg-nova', 5102, 1, '', '', true);
  ASSERT (r->>'primeira')::boolean AND NOT (r->>'chamado')::boolean, 'a conversa do teste do painel: o Recebi, sem chamado: ' || r;
  SELECT count(*) INTO n FROM atendimento_chamados WHERE cliente_id = 'msg-nova' AND conversa_id = 5102;
  ASSERT n = 0, 'o ambiente de teste não abre chamado';
  r := rx_arquivo_para_equipe('', 5103, 1, '', '', false);
  ASSERT NOT (r->>'primeira')::boolean, 'sem a clínica, não';
  r := rx_arquivo_para_equipe('msg-nova', NULL, 1, '', '', false);
  ASSERT NOT (r->>'primeira')::boolean, 'sem a conversa, não';
  -- a urgência já aberta na conversa fica como está (motivo e marca), sem outro aviso
  PERFORM rx_chamado_registrar('msg-nova', 5104, 1, true, 'Outra Paciente', '5547999990002', 'Dor forte no peito', true);
  r := rx_arquivo_para_equipe('msg-nova', 5104, 1, 'Outra Paciente', '5547999990002', false);
  ASSERT (r->>'primeira')::boolean AND NOT (r->>'chamado')::boolean, 'com chamado aberto, o Recebi sem aviso novo: ' || r;
  SELECT count(*) INTO n FROM atendimento_chamados WHERE cliente_id = 'msg-nova' AND conversa_id = 5104 AND urgente AND motivo = 'Dor forte no peito';
  ASSERT n = 1, 'a urgência e o motivo dela ficam';
  UPDATE estado_workflows SET atualizado_em = now() - interval '25 hours' WHERE workflow = '10_arquivo' AND chave = 'msg-nova:5101';
  r := rx_arquivo_para_equipe('msg-nova', 5101, 1, 'Paciente Teste', '', false);
  ASSERT (r->>'primeira')::boolean, 'depois de 24 horas, de novo';
  RAISE NOTICE 'ok: sql/128 (mensagem nova uma vez só e arquivo para a equipe)';
END $$;
