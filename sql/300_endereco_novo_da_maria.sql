SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/300 · O endereço novo do n8n da Maria na maria_url da config_segredos (DEC-522).
-- O que é: a Maria mudou de projeto no servidor em 30/12/2026 e o n8n dela ganhou endereço novo; o antigo vai ser desligado. Só o endereço
--   muda: a chave dos eventos (maria_eventos_chave) e os caminhos (/webhook/api/v1/...) são os mesmos. O endereço não é segredo.
-- Quem lê: as funções dos eventos, da retomada e do chat (sql/122 a sql/153), pelos workflows 44 (eventos), 45 (só confere se existe) e 47 (retomada do cadastro).
-- Pode rodar de novo: sim. Só troca se o valor for o endereço antigo; sem a linha, ou com outro valor, nada muda.
-- =====================================================================================================================
UPDATE config_segredos
   SET valor = 'https://maria-n8nwithpostgres-41028a-187-127-49-110.sslip.io'
 WHERE nome = 'maria_url'
   AND rtrim(btrim(valor), '/') = 'https://ml-n8nwithpostgres-002353-187-127-49-110.sslip.io';

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_url'
              AND btrim(valor) <> 'https://maria-n8nwithpostgres-41028a-187-127-49-110.sslip.io') THEN
    RAISE WARNING 'sql/300: a maria_url tem um endereço que não é o antigo nem o novo; nada mudou (DEC-522).';
  END IF;
END $$;
