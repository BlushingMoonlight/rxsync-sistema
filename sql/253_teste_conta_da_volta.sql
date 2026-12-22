SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/253 · O teste grátis que conta a partir de um dia combinado (DEC-451).
-- O que é: a clínica pode conectar o WhatsApp antes de um recesso, com a assistente já atendendo, e os 7 dias grátis só
--   contarem do dia da volta. Até aqui, a Central só estendia o teste depois do go-live, e o go-live gravava sempre hoje + 7.
--   Na ação teste_estender da rx_central_cliente (remendo sobre a versão valendo, no molde do sql/218):
--   1) antes do go-live, com o campo "conta_de" (o dia combinado, de amanhã a 30 dias), grava o trial_fim = conta_de + 7, a mesma
--      conta do go-live. O workflow 23 fica com a data mais tarde entre essa e hoje + 7. Marcar de novo troca a data;
--   2) se a clínica foi ao ar enquanto a janela estava aberta, o mesmo dia combinado vira os dias que faltam da extensão de
--      sempre (até 30 no total);
--   3) sem o "conta_de", tudo como antes.
--   E a rx_teste_espera_inicio(c): a clínica com o dia marcado que ainda não chegou e que não foi ao ar. Enquanto ela for
--   verdadeira, a retomada (o e-mail da rx_retomada_lote e o aviso à Maria da rx_retomada_maria_conectar) não cobra o
--   WhatsApp. O 25 faz a mesma conta para o "Teste parado" e conta os 30 dias do cadastro parado a partir do dia marcado.
-- Quem usa: a Central (workflow 04, ficha da clínica, aba Cobrança, "Estender o teste"); lido pelo 23, pelo 25 e pelo 47.
-- Pode rodar de novo: sim (o trecho novo já presente é pulado). Apaga dado: não. Nenhuma clínica muda no Merge.
-- =====================================================================================================================
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION rx_teste_espera_inicio(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' AND btrim(COALESCE(c.data_golive, '')) = ''
     AND COALESCE(rx_central_hoje() < rx_central_dia(c.trial_fim) - 7, false);
$$;
COMMENT ON FUNCTION rx_teste_espera_inicio(cadastro) IS 'A clínica em teste que ainda não foi ao ar, com o dia do começo combinado na Central (trial_fim marcado = o dia + 7) ainda por vir: a retomada não cobra o WhatsApp dela (sql/253, DEC-451).';

DO $patch$
DECLARE
  v_fn regprocedure := 'rx_central_cliente(text,jsonb,bigint,text,text)'::regprocedure;
  v_def text := pg_get_functiondef(v_fn);
  v_velho text := $velho$    IF lower(btrim(c.modalidade)) <> 'teste' THEN RAISE EXCEPTION 'A clínica não está em teste.'; END IF;
    IF btrim(c.status) NOT IN ('Ativo', 'Teste encerrado')$velho$;
  v_novo text := $novo$    IF lower(btrim(c.modalidade)) <> 'teste' THEN RAISE EXCEPTION 'A clínica não está em teste.'; END IF;
    -- sql/253 (DEC-451): o dia combinado em que os 7 dias começam a contar.
    IF btrim(COALESCE(d ->> 'conta_de', '')) <> '' THEN
      v_dia := CASE WHEN d ->> 'conta_de' ~ '^\s*\d{4}-\d{2}-\d{2}\s*$' THEN rx_central_dia(btrim(d ->> 'conta_de')) END;
      IF v_dia IS NULL OR v_dia NOT BETWEEN hoje + 1 AND hoje + 30 THEN RAISE EXCEPTION 'O dia em que o teste começa a contar: de amanhã a 30 dias.'; END IF;
      IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
      IF btrim(c.data_golive) = '' THEN
        IF btrim(c.status) NOT IN ('Em teste', 'Aguardando dados', 'Em implantação') THEN RAISE EXCEPTION 'A clínica está %: não dá para marcar o começo do teste.', btrim(c.status); END IF;
        antes := jsonb_build_object('trial_fim', c.trial_fim);
        linha := jsonb_build_object('cliente_id', c.cliente_id, 'trial_fim', (v_dia + 7)::text, 'atualizado_em', agora_txt, 'expurgo_aviso', '');
        PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha);
        INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
        VALUES (c.cliente_id, 'inicio_teste', jsonb_build_object('conta_de', v_dia, 'antes', c.trial_fim, 'depois', v_dia + 7), left(v_motivo, 300), left(v_combinado, 500), p_sessao);
        v_id := rx_central_registrar('teste_inicio_marcado', jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', linha - 'cliente_id' - 'atualizado_em'), p_ip, p_nav, p_sessao);
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
            'mensagem', 'Os 7 dias contam de ' || to_char(v_dia, 'DD/MM/YYYY') || '. Teste até ' || to_char(v_dia + 7, 'DD/MM/YYYY') || '.'),
          'aviso_equipe', '⏳ Central RXSync: o teste de ' || v_nome || ' (' || c.cliente_id || ') conta a partir de ' || to_char(v_dia, 'DD/MM/YYYY') || ', até '
            || to_char(v_dia + 7, 'DD/MM/YYYY') || '. A assistente atende desde a conexão.');
      END IF;
      IF rx_central_dia(c.trial_fim) IS NOT NULL THEN
        IF v_dia + 7 <= rx_central_dia(c.trial_fim) THEN RAISE EXCEPTION 'O teste já vai até %, essa data ou depois dela.', to_char(rx_central_dia(c.trial_fim), 'DD/MM/YYYY'); END IF;
        d := d || jsonb_build_object('dias', (v_dia + 7 - GREATEST(rx_central_dia(c.trial_fim), hoje - 1))::text);
      END IF;
    END IF;
    IF btrim(c.status) NOT IN ('Ativo', 'Teste encerrado')$novo$;
BEGIN
  IF position('sql/253 (DEC-451)' IN v_def) = 0 THEN
    IF (length(v_def) - length(replace(v_def, v_velho, ''))) / length(v_velho) <> 1 THEN
      RAISE EXCEPTION 'sql/253: o trecho do teste_estender não apareceu uma vez na rx_central_cliente; nada foi mudado';
    END IF;
    EXECUTE replace(v_def, v_velho, v_novo);
  END IF;
END $patch$;

DO $patch$
DECLARE
  -- a função, o trecho de hoje e o trecho novo (uma vez em cada função)
  t text[]; v_def text;
  trocas text[][] := ARRAY[
    ARRAY['rx_retomada_lote(integer)',
          'AND btrim(COALESCE(c.data_golive, '''')) = ''''
       AND lower(btrim(COALESCE(c.email, '''')))',
          'AND btrim(COALESCE(c.data_golive, '''')) = '''' AND NOT rx_teste_espera_inicio(c)   -- sql/253 (DEC-451)
       AND lower(btrim(COALESCE(c.email, '''')))'],
    ARRAY['rx_retomada_maria_conectar()',
          'AND btrim(COALESCE(c.data_golive, '''')) = ''''
       AND EXISTS',
          'AND btrim(COALESCE(c.data_golive, '''')) = '''' AND NOT rx_teste_espera_inicio(c)   -- sql/253 (DEC-451)
       AND EXISTS']];
BEGIN
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_def := pg_get_functiondef(t[1]::regprocedure);
    IF position('rx_teste_espera_inicio' IN v_def) > 0 THEN CONTINUE; END IF;
    IF (length(v_def) - length(replace(v_def, t[2], ''))) / length(t[2]) <> 1 THEN
      RAISE EXCEPTION 'sql/253: o trecho não apareceu uma vez na %; nada foi mudado', t[1];
    END IF;
    EXECUTE replace(v_def, t[2], t[3]);
  END LOOP;
END $patch$;
COMMENT ON FUNCTION rx_central_cliente(text, jsonb, bigint, text, text) IS 'As ações da Central na ficha da clínica (workflow 04). Desde o sql/209 (DEC-392), "Liberar um recurso" vale também no teste grátis em curso, qualquer que seja o plano escolhido: a liberação passa a valer sozinha quando a clínica fica num plano sem o recurso. Desde o sql/253 (DEC-451), "Estender o teste" aceita, antes do go-live, o dia combinado em que os 7 dias começam a contar (conta_de).';
