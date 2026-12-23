-- Teste do sql/283 (DEC-493). Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo serve). Tudo
-- roda numa transação desfeita no fim; os dados são inventados.
-- Confere: um chamado por conversa; a nova tentativa do n8n não dobra; na queda geral, todas as linhas e um sinal a cada 10
-- minutos por clínica; resolvido, avisa de novo; o teste do painel e o dado torto não abrem; o volta_em só quando ela parou.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/89_ia_sem_resposta_sql283_teste.sql
BEGIN;
\i scripts/cenarios/10_mensagem_nova_dados.sql
INSERT INTO cadastro (cliente_id, plano, ativo, chave_interna, nome_exibicao, fuso_horario) VALUES
  ('msg-outra', 'Essencial', 'SIM', 'MSGOUTRAMSGOUTRAMSGOUTRAMSG1', 'Clínica Outra', 'America/Sao_Paulo');
DO $$
DECLARE r json; n int; i int; m text; v record;
BEGIN
  r := rx_ia_sem_resposta('msg-nova', 6001, 1, 'Paciente Um', '+55 47 99999-0001', false);
  ASSERT (r->>'chamado')::boolean AND (r->>'avisar')::boolean, 'o primeiro abre e avisa: ' || r;
  SELECT * INTO v FROM atendimento_chamados WHERE conversa_id = 6001;
  ASSERT v.motivo = 'A assistente não conseguiu responder. Responda por aqui.' AND NOT v.urgente AND NOT v.equipe_avisada, 'o motivo: ' || v.motivo;
  r := rx_ia_sem_resposta('msg-nova', 6001, 1, 'Paciente Um', '', false);
  ASSERT NOT (r->>'chamado')::boolean AND NOT (r->>'avisar')::boolean, 'a mesma de novo: nada: ' || r;
  SELECT count(*), max(motivo) INTO n, m FROM atendimento_chamados WHERE conversa_id = 6001;
  ASSERT n = 1 AND m = v.motivo, 'um chamado, o motivo sem repetir';
  -- a queda geral: 30 pacientes, nenhum outro sinal; a outra clínica tem o dela
  FOR i IN 1..30 LOOP
    r := rx_ia_sem_resposta('msg-nova', 6100 + i, 1, '', '', false);
    ASSERT (r->>'chamado')::boolean AND NOT (r->>'avisar')::boolean, 'queda geral: a linha, sem sinal: ' || r;
  END LOOP;
  r := rx_ia_sem_resposta('msg-outra', 7001, 1, '', '', false); ASSERT (r->>'avisar')::boolean, 'a outra clínica: ' || r;
  UPDATE estado_workflows SET atualizado_em = now() - interval '11 minutes' WHERE workflow = '10_sem_resposta' AND chave = 'msg-nova';
  r := rx_ia_sem_resposta('msg-nova', 6200, 1, '', '', false); ASSERT (r->>'avisar')::boolean, 'depois de 10 minutos, outro sinal: ' || r;
  r := rx_ia_sem_resposta('msg-nova', 6201, 1, '', '', false); ASSERT NOT (r->>'avisar')::boolean, 'e de novo só daqui a 10: ' || r;
  -- a equipe resolveu todos: o seguinte avisa, mesmo antes dos 10 minutos
  UPDATE atendimento_chamados SET resolvido_em = now() WHERE cliente_id = 'msg-nova';
  r := rx_ia_sem_resposta('msg-nova', 6001, 1, '', '', false);
  ASSERT (r->>'chamado')::boolean AND (r->>'avisar')::boolean, 'resolvido: abre outro e avisa: ' || r;
  -- o pedido já aberto: junta, sem passar de 600 letras, sem cortar o motivo novo
  PERFORM rx_chamado_registrar('msg-nova', 6300, 1, true, '', '', repeat('a', 300), true, true);
  UPDATE atendimento_chamados SET motivo = repeat('a', 598), avisado_em = now() - interval '1 hour' WHERE conversa_id = 6300;
  r := rx_ia_sem_resposta('msg-nova', 6300, 1, '', '', false); ASSERT NOT (r->>'chamado')::boolean, 'já aberto: ' || r;
  SELECT * INTO v FROM atendimento_chamados WHERE conversa_id = 6300;
  ASSERT length(v.motivo) = 600 AND v.motivo LIKE '%Também: A assistente não conseguiu responder. Responda por aqui.' AND v.urgente AND v.avisado_em < now() - interval '59 minutes', 'junta: ' || right(v.motivo, 80);
  -- o painel: só o pedido em que ela parou tem a hora da volta
  ASSERT (SELECT bool_and((e->>'volta_em' IS NOT NULL) = (e->>'urgente')::boolean) FROM json_array_elements(rx_chamados_painel('msg-nova')) e), 'volta_em só quando ela parou';
  -- o teste do painel e o dado torto
  SELECT count(*) INTO n FROM atendimento_chamados;
  r := rx_ia_sem_resposta('msg-nova', 6400, 1, '', '', true); ASSERT NOT (r->>'chamado')::boolean, 'teste: ' || r;
  r := rx_ia_sem_resposta('', 6400, 1, '', '', false); ASSERT NOT (r->>'chamado')::boolean, 'sem clínica: ' || r;
  r := rx_ia_sem_resposta('nao-existe', 6400, 1, '', '', false); ASSERT NOT (r->>'chamado')::boolean, 'clínica desconhecida: ' || r;
  r := rx_ia_sem_resposta('msg-nova', NULL, NULL, NULL, NULL, NULL); ASSERT NOT (r->>'chamado')::boolean, 'sem conversa: ' || r;
  ASSERT n = (SELECT count(*) FROM atendimento_chamados), 'nenhum a mais';
  RAISE NOTICE 'ok: sql/283';
END $$;
ROLLBACK;
