SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/204 · O comentário da rx_painel_token com o nome novo da coluna (DEC-384, DEC-376).
-- O que é: o sql/203 recriou a rx_painel_token(sessão) lendo a cadastro.chave_interna (era token_autoedicao), mas o
--   CREATE OR REPLACE não muda o comentário, que ficou o do sql/100 e ainda citava token_autoedicao. Aqui só o
--   COMMENT ON, com o nome novo; a função, o que ela devolve e quem a chama não mudam.
-- Quem usa: ninguém lê o comentário em produção (é a descrição da função no banco); a função segue a dos workflows 12,
--   13, 23, 24 e 32.
-- Pode rodar de novo: sim (o COMMENT ON só troca o texto). Apaga dado: não.
-- =====================================================================================================================
COMMENT ON FUNCTION rx_painel_token(text) IS 'A chave interna (cadastro.chave_interna) da clínica da sessão do painel, ou NULL. Só a sessão vale (sql/100, DEC-212): o token que vinha no endereço não é mais aceito. Lê a chave_interna desde o sql/203 (DEC-376).';
