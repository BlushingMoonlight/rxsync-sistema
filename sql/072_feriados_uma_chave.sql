-- RXSync: os feriados com uma chave só (S12 da #203): vale o cadastro.func_feriados.
-- O que é: até aqui havia duas chaves para "não atender em feriados": o botão func_feriados do cadastro (que os
--   workflows 10 e 14 e as funções da agenda já recebem) e o ativo do feriados_config (lido pela feriado_nome). O feriado
--   só bloqueava com as duas ligadas; o painel mostrava um controle só, que gravava as duas (decisão 7).
--   1) quem tinha o feriados_config.ativo desligado e o func_feriados ligado fica com o func_feriados desligado: o efeito
--      de cada clínica não muda (a contagem fica em conferencias_sql, arquivo '072');
--   2) a feriado_nome (sql/historico/10) deixa de olhar o feriados_config.ativo: quem decide é o func_feriados, que todos os
--      que a chamam já conferem antes (workflows 10 e 14, rx_agenda_remarcar do sql/054); a prospecção chama sem
--      clínica (NULL), como antes;
--   3) o feriados_config.ativo fica sem uso (a coluna não sai: um SQL futuro pode tirar).
--   O workflow 24 passa a responder o "ativo" de Feriados pelo func_feriados e a gravar o func_feriados quando o pedido
--   traz o ativo (mesmo PR).
-- Quem usa: workflows 10, 14 e 24 (e o 13 e o 26, pelo 24); a Central mostra o func_feriados em "funções".
-- Pode rodar de novo sem problema: o passo 1 só pega quem ainda está com as duas chaves diferentes; o resto é CREATE OR
--   REPLACE e COMMENT. Rodar de novo só acrescenta outra linha de conferência.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): feriado_nome (sql/historico/10_feriados.sql); só a
--   linha marcada "sql/072" sai.
-- Revert: rodar de novo a feriado_nome do sql/historico/10_feriados.sql (o passo 1 não volta sozinho: as clínicas da
--   conferência voltariam a ter o func_feriados 'SIM' à mão).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) uma chave só: o func_feriados guarda o efeito de hoje

INSERT INTO conferencias_sql (arquivo, etapa, dados)
SELECT '072', 'antes', jsonb_build_object(
  'clinicas_com_config_desligado_e_botao_ligado', count(*),
  'clinicas', COALESCE(jsonb_agg(c.cliente_id ORDER BY c.cliente_id), '[]'))
  FROM cadastro c JOIN feriados_config f ON f.cliente_id = c.cliente_id
 WHERE NOT f.ativo AND upper(btrim(COALESCE(c.func_feriados, 'SIM'))) = 'SIM';

UPDATE cadastro c SET func_feriados = ''
  FROM feriados_config f
 WHERE f.cliente_id = c.cliente_id AND NOT f.ativo AND upper(btrim(COALESCE(c.func_feriados, 'SIM'))) = 'SIM';

INSERT INTO conferencias_sql (arquivo, etapa, dados)
SELECT '072', 'depois', jsonb_build_object('clinicas_com_config_desligado_e_botao_ligado', count(*))
  FROM cadastro c JOIN feriados_config f ON f.cliente_id = c.cliente_id
 WHERE NOT f.ativo AND upper(btrim(COALESCE(c.func_feriados, 'SIM'))) = 'SIM';

COMMENT ON COLUMN feriados_config.ativo IS 'Sem uso desde o sql/072 (S12): a chave de não atender em feriados é o cadastro.func_feriados.';

-- ============================================================ 2) feriado_nome sem o feriados_config.ativo

-- Nome do feriado da clínica no dia (nacional, do estado, da cidade ou ponto facultativo marcado), ou NULL. Quem chama
-- confere antes o func_feriados da clínica. considerar_excecoes: os dias em que a clínica marcou que atende não contam.
-- (cópia do sql/historico/10_feriados.sql; sql/072: sai o "COALESCE(c.ativo, true)")
CREATE OR REPLACE FUNCTION feriado_nome(cid text, d date, considerar_excecoes boolean DEFAULT true) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT r.nome
  FROM feriados_regras r
  LEFT JOIN feriados_config c ON c.cliente_id = cid
  WHERE (NOT considerar_excecoes OR NOT (d = ANY(COALESCE(c.atende_em, '{}'::date[]))))
    AND ((r.pascoa IS NULL AND r.mes = EXTRACT(MONTH FROM d) AND r.dia = EXTRACT(DAY FROM d))
         OR (r.pascoa IS NOT NULL AND d = pascoa(EXTRACT(YEAR FROM d)::int) + r.pascoa))
    AND (r.tipo = 'nacional'
         OR (r.tipo = 'estadual' AND r.uf = c.uf)
         OR (r.tipo = 'municipal' AND r.codigo_ibge = c.codigo_ibge)
         OR (r.tipo = 'facultativo' AND r.chave = ANY(COALESCE(c.facultativos, '{}'::text[]))))
  ORDER BY CASE r.tipo WHEN 'nacional' THEN 1 WHEN 'estadual' THEN 2 WHEN 'municipal' THEN 3 ELSE 4 END
  LIMIT 1
$$;
