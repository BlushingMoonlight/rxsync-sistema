SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/131 · O Hoje da Central com o número de avisos não lidos (AF-24 do ajuste fino, DEC-275).
-- O que é: a rx_central_tela_inicio de novo (copiada do sql/124, a versão em vigor), com uma pendência a mais,
--   avisos_nao_lidos: os avisos da central de avisos ainda não lidos (central_avisos.lido_em vazio, o mesmo total que a
--   tela Avisos mostra, sql/082), só com a tela Avisos ligada (chave tela_avisos). A Central mostra o número no botão
--   Avisos (menu, trilho e barra) e soma no "Mais" o das seções que ficam nele. Nada mais muda.
-- Quem usa: workflow 04 (Central, ação "inicio").
-- Pode rodar de novo: sim (só CREATE OR REPLACE FUNCTION).
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_set(b, '{pendencias}', COALESCE(b->'pendencias', '{}') || (
    SELECT jsonb_build_object('leads_sem_resposta', count(*), 'leads_24h', count(*) FILTER (WHERE x.ultimo < now() - interval '24 hours'),
                              'leads_mais_antigo', min(x.ultimo))
      FROM rx_leads() x WHERE x.estado = 'sem_resposta' AND rx_central_cfg('tela_leads') = 'SIM') || jsonb_build_object(
    'avisos_nao_lidos', CASE WHEN rx_central_cfg('tela_avisos') = 'SIM' THEN (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL) ELSE 0 END))
    FROM (SELECT rx_central_tela_inicio_base() AS b) t
$$;
COMMENT ON FUNCTION rx_central_tela_inicio() IS 'O Hoje da Central: o de antes (rx_central_tela_inicio_base) mais os leads sem resposta, os de mais de 24 horas e o mais antigo (sql/124, DEC-264) e os avisos não lidos (sql/131, DEC-275).';
