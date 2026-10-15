-- 033_prospeccao_custos_inicio.sql
-- O que é: a tela Prospecção › Custos da Central (PR 3 de 4, site) mostra os valores já guardados. A função
--   rx_prosp_resumo_inicio (sql/032), que a ação prosp_inicio devolve em "resultados", passa a trazer também
--   "custos": { tipo: { valor, descricao, atualizado_em } }, lidos de prosp_custos (sql/031). Sem tabela nova, sem coluna nova.
-- Quem usa: workflow 04 (Central), ação prosp_inicio. Nenhum workflow novo, nenhuma chave muda.
-- Pode rodar de novo: sim (CREATE OR REPLACE FUNCTION). Copiada do sql/032 com só a linha "custos" a mais.

CREATE OR REPLACE FUNCTION rx_prosp_resumo_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'ultimos_7_dias', rx_prosp_relatorio(jsonb_build_object('de', (rx_prosp_hoje() - 6)::text, 'nivel', 'campanha'))->'linhas',
    'para_aprovar', (SELECT count(*) FROM prosp_leads WHERE situacao = 'para_aprovar'),
    'com_voce', (SELECT count(*) FROM prosp_leads WHERE situacao = 'com_voce'),
    'na_fila', (SELECT count(*) FROM prosp_leads WHERE situacao = 'na_fila'),
    'avisos_na_fila', (SELECT count(*) FROM prosp_avisos WHERE enviado_em IS NULL AND tentativas < 5),
    'disparo_liberado', rx_prosp_disparo_liberado(),
    'custos', (SELECT COALESCE(jsonb_object_agg(tipo, jsonb_build_object('valor', valor, 'descricao', descricao, 'atualizado_em', atualizado_em)), '{}') FROM prosp_custos));
$$;
