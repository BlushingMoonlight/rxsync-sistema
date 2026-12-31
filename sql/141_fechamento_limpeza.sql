-- sql/141: tira do banco a única função que ninguém chama mais (o fechamento da pilha do cadastro progressivo, DEC-289).
-- O que é: DROP FUNCTION da rx_retomada_reservar (sql/054, DEC-123): reservava uma retomada por mensagem para o workflow
--   10. A retomada saiu do 10 na DEC-282 (sql e workflow), e desde então nenhum workflow (n8n/), nenhuma função em vigor,
--   nenhum gatilho e nenhuma página do site (rxsync) a chama; só o teste avulso 10_agenda_regras_teste.sql a usava, e o
--   trecho dela saiu no mesmo PR. O DROP sem CASCADE passa no banco-modelo (nada depende dela).
--   As linhas '10_retomada' que ela gravava em estado_workflows ficam (nenhum dado sai aqui); a última tem mais de 3 dias.
--   Fica de propósito, sem quem chame: a rx_central_reiniciar (o desbloqueio de emergência da Central, só por SQL num PR,
--   DEC-062), como no sql/104.
--   O número 140 fica para o PR que tira o Chatwoot do site (DEC-288).
-- Quem usa: ninguém. Nenhuma tabela nem dado muda.
-- Pode rodar de novo: só DROP FUNCTION IF EXISTS, sem CASCADE (se algo passar a depender dela, o SQL para).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DROP FUNCTION IF EXISTS rx_retomada_reservar(bigint, bigint);
