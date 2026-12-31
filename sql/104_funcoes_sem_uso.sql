-- sql/104: tira do banco 11 funções que ninguém chama (pente fino da camada 8, limpeza).
-- O que é: DROP FUNCTION das funções sem uso, com a prova no relatório
--   docs/auditorias/2026-11-18-pente-fino-camada-8-limpeza.md: nenhuma função em vigor, nenhum workflow (n8n/), nenhum
--   gatilho, nenhum script, cenário ou teste e nenhuma tela do site (rxsync) as cita, e o DROP sem CASCADE passa no
--   banco-modelo (nada depende delas).
--   - rx_planilha_atualizar e rx_planilha_inserir: as antigas da planilha, aposentadas (trocadas pela rx_tabela_*);
--   - rx_central_faceid_desafio, rx_central_faceid_gastar, rx_central_faceid_rp, rx_central_faceid_falta e
--     rx_central_aparelho_chave: o Face ID da Central, sem uso desde o sql/048 (DEC-109);
--   - rx_base32 e rx_central_totp_cifrar: o cadastro do app autenticador, sem uso desde o sql/083 (DEC-186);
--   - rx_clinica_teste_apagar_ja: sem uso desde o sql/093, que a trocou pela rx_clinica_apagar_ja (DEC-205);
--   - rx_recursos_cliente: os recursos pelo código da clínica; todos chamam a rx_recursos com a linha do cadastro.
--   Ficam (ainda chamadas por funções em vigor da entrada da Central): rx_central_totp_ok, rx_central_totp_ativo,
--   rx_central_totp_abrir, rx_totp_codigo, rx_central_recuperacao_usar e as tabelas central_aparelhos e central_recuperacao.
-- Quem usa: ninguém. Nenhuma tabela nem dado muda.
-- Pode rodar de novo: só DROP FUNCTION IF EXISTS, sem CASCADE (se algo passar a depender de uma delas, o SQL para).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DROP FUNCTION IF EXISTS rx_planilha_atualizar(text, text, jsonb);
DROP FUNCTION IF EXISTS rx_planilha_inserir(text, jsonb);
DROP FUNCTION IF EXISTS rx_central_faceid_desafio(text, bigint);
DROP FUNCTION IF EXISTS rx_central_faceid_gastar(text, text, bigint);
DROP FUNCTION IF EXISTS rx_central_faceid_rp();
DROP FUNCTION IF EXISTS rx_central_faceid_falta();
DROP FUNCTION IF EXISTS rx_central_aparelho_chave(text);
DROP FUNCTION IF EXISTS rx_base32(bytea);
DROP FUNCTION IF EXISTS rx_central_totp_cifrar(bytea);
DROP FUNCTION IF EXISTS rx_clinica_teste_apagar_ja(cadastro, bigint);
DROP FUNCTION IF EXISTS rx_recursos_cliente(text);
