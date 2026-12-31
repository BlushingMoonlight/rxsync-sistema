-- =====================================================================================================================
-- sql/244 · A leitura de foto e PDF no GPT-6 Luna (DEC-435; decisão do Jean de 21/12/2026). O gpt-4o-mini sai do ar em
-- 14/01/2027.
-- O que é: o preço do GPT-6 Luna na central_config, no padrão do sql/239 (ia_preco_<modelo>_<campo>): 0,10 entrada; 0,50
--   saída; 0,01 cache lido; 0,125 cache gravado, dólares por milhão de tokens, pedidos de até 272 mil tokens. Fonte oficial
--   de 21/12/2026: developers.openai.com/api/docs/models/gpt-6-luna. O preço do gpt-4o-mini fica, para as linhas da ia_uso
--   de antes da troca.
-- Quem usa: o workflow 10 ("Registrar o uso (documento)") e a Central › Métricas (a rx_ia_custo_mes lê o preço).
-- As mesmas 4 chaves estão no sql/242 (a reserva e o mini teste, #557), com o mesmo valor: os dois usam ON CONFLICT DO
--   NOTHING, então vale quem entrar primeiro, em qualquer ordem. Pode rodar de novo: sim. Apaga dado: não.
-- Revert: o do workflow 10; o preço pode ficar.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('ia_preco_gpt-6-luna_entrada', '0.1', 'GPT-6 Luna: dólares por milhão de tokens de entrada, pedidos de até 272 mil tokens (DEC-435)', 1, true),
  ('ia_preco_gpt-6-luna_saida', '0.5', 'GPT-6 Luna: dólares por milhão de tokens de saída, com o raciocínio (DEC-435)', 1, true),
  ('ia_preco_gpt-6-luna_cache_leitura', '0.01', 'GPT-6 Luna: dólares por milhão de tokens lidos do cache (DEC-435)', 1, true),
  ('ia_preco_gpt-6-luna_cache_escrita', '0.125', 'GPT-6 Luna: dólares por milhão de tokens gravados no cache de 30 minutos (1,25x a entrada; DEC-435)', 1, true)
ON CONFLICT (chave) DO NOTHING;
