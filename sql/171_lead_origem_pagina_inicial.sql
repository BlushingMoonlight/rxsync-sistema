SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/171 · A origem do lead diz "página inicial" em vez de "/" (DEC-324).
-- Quem usa: a Central › Leads (rx_leads, sql/143) e o chat da Maria (sql/125), pela rx_lead_origem.
-- Pode rodar de novo (CREATE OR REPLACE).
-- O que é: o mini teste e o chat guardam a página em que a pessoa estava (o endereço sem a query, mais só a campanha,
--   utm_source, utm_medium e utm_campaign; DEC-261). Quem chega na página inicial sem campanha aparecia na Central só
--   como "/". Agora o caminho "/" (ou o endereço do site sem caminho) aparece como "página inicial"; os outros caminhos,
--   a origem só com a campanha (o cadastro parado, que não tem página) e a campanha seguem como antes, e o
--   identificador do clique continua fora.
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_lead_origem(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  WITH c AS (
    SELECT NULLIF(btrim(COALESCE(p, '')), '') AS bruto,
           regexp_replace(regexp_replace(COALESCE(p, ''), '^https?://[^/]+', ''), '[?#].*$', '') AS caminho,
           NULLIF(substring(COALESCE(p, '') FROM '[?&]utm_campaign=([^&#]{1,80})'), '') AS campanha
  )
  SELECT CASE WHEN bruto IS NULL THEN NULL ELSE
           NULLIF(btrim(concat_ws(' · ',
             CASE WHEN caminho = '/' OR (caminho = '' AND bruto ~* '^https?://') THEN 'página inicial' ELSE NULLIF(caminho, '') END,
             'campanha ' || campanha)), '')
         END
  FROM c
$$;
COMMENT ON FUNCTION rx_lead_origem(text) IS 'A origem do lead para a Central (sql/124, sql/171): o caminho da página ("página inicial" no lugar de "/") e a campanha, sem o resto do endereço (o gclid nunca aparece).';
