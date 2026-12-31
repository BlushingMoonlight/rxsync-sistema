-- 271 · Saem três funções que ninguém chama (DEC-473)
--
-- O que é: apaga
--   * rx_contratacao_chave_nova e rx_contratacao_link (sql/083): a chave de uso único da página de contratação antiga. A
--     página parou de perguntar em 06/12/2026 e o caminho /link-pagamento do workflow 30 sai no mesmo PR;
--   * rx_central_falha_gravar (sql/027): o workflow 01 usa a rx_central_falha_registrar desde o sql/189.
-- Não apaga dado nem coluna: a contratacao_chave_hash e a contratacao_chave_ate do cadastro ficam.
-- Quem usa: ninguém. Sem CASCADE: se algo ainda depender delas, o arquivo para com erro e nada muda.
-- Pode rodar de novo: sim (IF EXISTS).
-- Voltar atrás: recriar pelas definições do sql/083 e do sql/027.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DROP FUNCTION IF EXISTS rx_contratacao_link(text, text);
DROP FUNCTION IF EXISTS rx_contratacao_chave_nova(text);
DROP FUNCTION IF EXISTS rx_central_falha_gravar(text, text, text);
