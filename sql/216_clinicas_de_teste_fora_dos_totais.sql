-- sql/216: as clínicas de teste fora dos totais da Central (DEC-399).
-- O que é: uma regra só, a rx_clinica_nos_totais, que diz se uma clínica "conta" nos totais da Central: não conta a
--   clínica marcada como interna (interna = SIM; inclui a marcada como teste pela Central, sql/212), a clínica interna da
--   RXSync (CLI-000, que não tem a marca) e a clínica de teste da cobrança (central_config.cobranca_teste_cliente). As
--   contagens que já deixavam de fora só a interna = SIM passam a perguntar a ela, e as que não deixavam ninguém de fora
--   (a medição do cadastro e o total de mensagens de 30 dias) também:
--   - rx_central_tela_inicio_base (o Hoje: clínicas ativas, em teste, os números do topo);
--   - rx_central_metricas (as métricas do mês);
--   - rx_central_funil_dias e rx_central_tela_funil_completo (o funil e os cadastros por dia);
--   - rx_central_tela_dinheiro_ind (Financeiro: a receita e as clínicas pagantes);
--   - rx_central_foto_dia (a foto de cada dia, que alimenta os gráficos de resultado);
--   - rx_central_cadastro_medicao (a medição do cadastro progressivo: o começo ligado a uma clínica que não conta sai);
--   - rx_central_tela_uso (o total de mensagens de 30 dias; a lista por clínica continua com todas, com a etiqueta).
--   As listas (Clientes, a ficha, Sistema, os agregados por clínica) continuam mostrando todas: lá a clínica de teste
--   aparece com a etiqueta, e é por elas que o Jean a acha.
-- Como: cada função é lida do banco (pg_get_functiondef), o filtro antigo é trocado pela regra nova e ela é recriada; se o
--   trecho esperado não estiver lá exatamente o número de vezes previsto, nada muda e o arquivo para com o erro (a
--   função mudou depois deste arquivo: refaça a conta).
-- Quem usa: o workflow 04 (as telas da Central) e o 01 (a foto do dia).
-- Pode rodar de novo: sim; a função nova é CREATE OR REPLACE, e a troca de cada função só acontece enquanto o filtro
--   antigo estiver lá (na segunda vez, a função já tem a regra nova e é pulada).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_clinica_nos_totais(p cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT upper(btrim(COALESCE(p.interna, ''))) <> 'SIM'
     AND btrim(COALESCE(p.cliente_id, '')) <> 'CLI-000'
     AND btrim(COALESCE(p.cliente_id, '')) IS DISTINCT FROM NULLIF(btrim(COALESCE(rx_central_cfg('cobranca_teste_cliente'), '')), '');
$$;
COMMENT ON FUNCTION rx_clinica_nos_totais(cadastro) IS 'A clínica conta nos totais da Central? (sql/216, DEC-399): não conta a interna (interna = SIM, também a marcada como teste), a CLI-000 (a clínica interna da RXSync) e a de teste da cobrança (cobranca_teste_cliente). A regra única das rx_central_* que contam clínicas.';

CREATE OR REPLACE FUNCTION rx_clinica_nos_totais(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT rx_clinica_nos_totais(c) FROM cadastro c WHERE c.cliente_id = btrim(p_cliente) LIMIT 1),
                  btrim(COALESCE(p_cliente, '')) <> 'CLI-000');
$$;
COMMENT ON FUNCTION rx_clinica_nos_totais(text) IS 'A mesma regra pelo código da clínica (sql/216, DEC-399), para as tabelas que só têm o cliente_id (uso_mensagens, conta_codigos); a clínica que não está no cadastro conta, fora a CLI-000.';

DO $$
DECLARE
  -- a função, o trecho de hoje, o trecho novo e quantas vezes o trecho aparece
  t text[]; v_def text; v_n int;
  trocas text[][] := ARRAY[
    ARRAY['rx_central_tela_inicio_base()', 'COALESCE(btrim(c.interna), '''') <> ''SIM''', 'rx_clinica_nos_totais(c)', '1'],
    ARRAY['rx_central_metricas()', 'COALESCE(btrim(c.interna), '''') <> ''SIM''', 'rx_clinica_nos_totais(c)', '1'],
    ARRAY['rx_central_tela_funil_completo()', 'COALESCE(btrim(c.interna), '''') <> ''SIM''', 'rx_clinica_nos_totais(c)', '1'],
    ARRAY['rx_central_tela_dinheiro_ind()', 'COALESCE(btrim(c.interna), '''') <> ''SIM''', 'rx_clinica_nos_totais(c)', '1'],
    ARRAY['rx_central_funil_dias(integer)', 'COALESCE(btrim(interna), '''') <> ''SIM''', 'rx_clinica_nos_totais(cadastro)', '1'],
    ARRAY['rx_central_foto_dia()', 'COALESCE(btrim(interna), '''') <> ''SIM''', 'rx_clinica_nos_totais(cadastro)', '1'],
    ARRAY['rx_central_tela_uso()', 'FROM uso_mensagens WHERE dia > rx_central_hoje() - 30 GROUP BY dia',
          'FROM uso_mensagens WHERE dia > rx_central_hoje() - 30 AND rx_clinica_nos_totais(cliente_id) GROUP BY dia', '1'],
    ARRAY['rx_central_cadastro_medicao(integer)', 'FROM comeco c
     WHERE c.em >=', 'FROM comeco c
     WHERE (c.cliente_id IS NULL OR rx_clinica_nos_totais(c.cliente_id)) AND c.em >=', '1']];
BEGIN
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_def := pg_get_functiondef(t[1]::regprocedure);
    IF position('rx_clinica_nos_totais' IN v_def) > 0 THEN CONTINUE; END IF;   -- já tem a regra (rodou antes)
    v_n := (length(v_def) - length(replace(v_def, t[2], ''))) / length(t[2]);
    IF v_n <> t[4]::int THEN
      RAISE EXCEPTION 'sql/216: % tem o trecho % vezes (esperava %); nada foi mudado', t[1], v_n, t[4];
    END IF;
    EXECUTE replace(v_def, t[2], t[3]);
  END LOOP;
END $$;
