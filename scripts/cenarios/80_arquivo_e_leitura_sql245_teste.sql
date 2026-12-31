-- Teste do sql/245 (DEC-437). Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo serve). Tudo
-- roda numa transação desfeita no fim; os dados são inventados.
-- Confere: a falha em série avisa na terceira, uma vez por dia e por tipo, e o acerto zera; o ambiente de teste nunca abre
-- chamado; o chamado resolvido no meio de uma sequência abre outro; dado torto não dá erro.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/80_arquivo_e_leitura_sql245_teste.sql
BEGIN;
\i scripts/cenarios/10_mensagem_nova_dados.sql
DO $$
DECLARE r json; n int;
BEGIN
  DELETE FROM central_avisos; DELETE FROM avisos_internos_dia WHERE assunto LIKE 'leitura_%'; DELETE FROM estado_workflows WHERE workflow = '10_leitura';
  ASSERT NOT rx_leitura_vigiar('audio', false) AND NOT rx_leitura_vigiar('audio', false), 'duas falhas não avisam';
  PERFORM rx_leitura_vigiar('audio', true);
  ASSERT NOT rx_leitura_vigiar('audio', false) AND NOT rx_leitura_vigiar('audio', NULL), 'o acerto zerou; vazio conta como falha';
  ASSERT rx_leitura_vigiar('audio', false), 'a terceira seguida avisa';
  ASSERT NOT rx_leitura_vigiar('audio', false), 'a quarta, no mesmo dia, não';
  PERFORM rx_leitura_vigiar('documento', false); PERFORM rx_leitura_vigiar('documento', false);
  ASSERT rx_leitura_vigiar('documento', false), 'o documento tem a conta dele';
  SELECT count(*) INTO n FROM central_avisos WHERE tipo = 'leitura_falhou_seguidas' AND categoria = 'alertas' AND lido_em IS NULL AND cliente_id = '';
  ASSERT n = 2, 'dois avisos em Pede ação, sem clínica: ' || n;
  UPDATE avisos_internos_dia SET dia = dia - 1 WHERE assunto = 'leitura_audio';
  ASSERT rx_leitura_vigiar('audio', false), 'no dia seguinte, ainda falhando, avisa de novo';
  ASSERT NOT rx_leitura_vigiar('outro', false), 'tipo desconhecido: falso, sem erro';
  -- o teste do painel: responde, sem chamado, e a sequência também vale
  r := rx_arquivo_para_equipe('msg-nova', 5302, 1, '', '', true); ASSERT (r->>'primeira')::boolean AND NOT (r->>'chamado')::boolean, 'teste: ' || r;
  r := rx_arquivo_para_equipe('msg-nova', 5302, 1, '', '', true); ASSERT NOT (r->>'primeira')::boolean AND NOT (r->>'chamado')::boolean, 'teste, em sequência: ' || r;
  -- resolvido no meio da sequência
  r := rx_arquivo_para_equipe('msg-nova', 5301, 1, 'Paciente Teste', '5547999990001', false); ASSERT (r->>'primeira')::boolean AND (r->>'chamado')::boolean, 'o primeiro: ' || r;
  r := rx_arquivo_para_equipe('msg-nova', 5301, 1, 'Paciente Teste', '5547999990001', false); ASSERT NOT (r->>'primeira')::boolean AND NOT (r->>'chamado')::boolean, 'em sequência: ' || r;
  UPDATE atendimento_chamados SET resolvido_em = now() WHERE conversa_id = 5301;
  r := rx_arquivo_para_equipe('msg-nova', 5301, 1, 'Paciente Teste', '5547999990001', false); ASSERT (r->>'primeira')::boolean AND (r->>'chamado')::boolean, 'resolvido: outro chamado e resposta: ' || r;
  SELECT count(*) INTO n FROM atendimento_chamados WHERE conversa_id = 5301; ASSERT n = 2, 'dois chamados, um resolvido: ' || n;
  RAISE NOTICE 'ok: sql/245';
END $$;
ROLLBACK;
