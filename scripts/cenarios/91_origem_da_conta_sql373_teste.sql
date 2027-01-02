-- Teste do sql/373 (DEC-618), num banco LOCAL (o banco-modelo dos cenários). O rodar_testes.mjs roda numa cópia descartável.
-- "De onde veio" continua na ficha depois que a pessoa cria a conta; sem origem guardada, continua vazio.
DO $$
DECLARE v jsonb;
BEGIN
  INSERT INTO cadastro (cliente_id, plano, ativo, status, nome_exibicao, email, telefone, utm_source, data_aceite) VALUES
    ('CLI-981', 'Gestão', 'NAO', 'Em implantação', 'Clínica Exemplo', 'a@exemplo.com', '5511900000009', 'chatgpt.com', '2027-01-02 10:00'),
    ('CLI-982', 'Gestão', 'NAO', 'Em implantação', 'Clínica Modelo', 'b@exemplo.com', '5511900000008', '', '2027-01-02 10:00');
  PERFORM rx_crm_sincronizar();
  SELECT jsonb_object_agg(x->>'cliente_id', x->'origem_detalhe') INTO v FROM (SELECT rx_crm_item(to_jsonb(q)) AS x FROM rx_crm_pessoas(NULL) q) t;
  IF v->>'CLI-981' IS DISTINCT FROM 'ChatGPT' THEN RAISE EXCEPTION 'ERRO: a conta que veio do ChatGPT: %', v; END IF;
  IF v->'CLI-982' IS DISTINCT FROM 'null'::jsonb THEN RAISE EXCEPTION 'ERRO: a conta sem origem: %', v; END IF;
  IF NOT EXISTS (SELECT 1 FROM rx_crm_lista() y WHERE rx_crm_item(to_jsonb(y))->>'origem_detalhe' = 'ChatGPT') THEN RAISE EXCEPTION 'ERRO: a lista do quadro'; END IF;
END $$;
SELECT 'sql/373: a origem da conta aparece' AS resultado;
