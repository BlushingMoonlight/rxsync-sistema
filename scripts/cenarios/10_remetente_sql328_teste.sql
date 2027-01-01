-- Teste do sql/328 (DEC-557), num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários
-- serve). O rodar_testes.mjs roda numa cópia descartável. Dados inventados.
-- Uso: psql -v ON_ERROR_STOP=1 -d rx_t328 -f scripts/cenarios/10_remetente_sql328_teste.sql
--   um chamado por conversa, um sinal a cada 10 minutos por clínica, o motivo junta uma vez, e o teste do painel não abre.
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.conf(p_ok boolean, p_o_que text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p_ok, false) THEN RAISE EXCEPTION 'ERRO: %', p_o_que; END IF; END $$;
CREATE FUNCTION pg_temp.r(p_conversa bigint, p_teste boolean DEFAULT false) RETURNS text LANGUAGE sql AS $$
  SELECT (r->>'chamado') || ' ' || (r->>'avisar') FROM rx_mensagem_sem_confirmacao('t328', p_conversa, 1, 'Paciente Um', '11977770001', p_teste) r $$;

INSERT INTO cadastro (cliente_id, plano, ativo) VALUES ('t328', 'Essencial', 'SIM');
SELECT pg_temp.conf(pg_temp.r(1, true) = 'false false', 'o teste do painel não abre');
SELECT pg_temp.conf(pg_temp.r(1) = 'true true', 'a primeira abre e avisa');
SELECT pg_temp.conf(pg_temp.r(1) = 'false false', 'a segunda na mesma conversa não abre nem avisa');
SELECT pg_temp.conf(pg_temp.r(2) = 'true false', 'outra conversa em menos de 10 minutos abre sem aviso');
UPDATE estado_workflows SET atualizado_em = now() - interval '11 minutes' WHERE workflow = '10_sem_confirmacao' AND chave = 't328';
SELECT pg_temp.conf(pg_temp.r(3) = 'true true', 'depois de 10 minutos, avisa de novo');
UPDATE atendimento_chamados SET motivo = 'Quer falar com a equipe.' WHERE cliente_id = 't328' AND conversa_id = 2;
SELECT pg_temp.r(2), pg_temp.r(2);
SELECT pg_temp.conf((SELECT motivo LIKE 'Quer falar com a equipe. Também: Não deu para confirmar%' AND length(motivo) < 200 FROM atendimento_chamados
  WHERE cliente_id = 't328' AND conversa_id = 2), 'o motivo junta ao chamado aberto uma vez só');
SELECT pg_temp.conf((SELECT count(*) = 3 AND bool_and(NOT urgente) FROM atendimento_chamados WHERE cliente_id = 't328'), 'um chamado por conversa');
DO $$ BEGIN RAISE NOTICE 'sql/328: 7 conferências ok'; END $$;
