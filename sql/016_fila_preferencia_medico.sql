-- RXSync: preferência de médico na lista de espera (Projeto 1, pendência do Lote 3a).
-- O que é: uma coluna nova em fila_espera. No modo médicos (rx_modo_medicos), a IA pergunta se a pessoa tem
--   preferência de médico ao entrar na fila: quem escolheu um médico só recebe vaga daquele médico; quem disse
--   "tanto faz" (coluna vazia) recebe vaga de qualquer um. Quem prefere outro médico é pulado na oferta sem
--   perder a posição na fila. Fora do modo médicos, ou se o médico preferido sair, a preferência é ignorada.
-- Quem usa: workflows 10 (entrar_na_fila) e 11 (oferta da vaga).
-- Pode rodar de novo sem problema: cria a coluna só se faltar (IF NOT EXISTS) e não apaga nada.
SET client_min_messages = warning;

ALTER TABLE fila_espera ADD COLUMN IF NOT EXISTS medico_pref_id bigint; -- médico preferido (medicos.id); vazio = tanto faz
