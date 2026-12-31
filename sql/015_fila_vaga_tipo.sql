-- RXSync: tipo de consulta da vaga oferecida pela lista de espera (Projeto 1, pendência do Lote 3b, item 24).
-- O que é: uma coluna nova em fila_espera. No modo médicos (rx_modo_medicos), quando uma consulta com tipo é
--   cancelada, o workflow 11 oferece a vaga já com o tipo dela (ex.: Retorno, 30 min), e o workflow 10 marca a
--   consulta com esse tipo quando a pessoa aceita. Fora do modo médicos a coluna fica vazia e nada muda.
-- Quem usa: workflows 11 (oferta da vaga) e 10 (aceitar_vaga).
-- Pode rodar de novo sem problema: cria a coluna só se faltar (IF NOT EXISTS) e não apaga nada.
SET client_min_messages = warning;

ALTER TABLE fila_espera ADD COLUMN IF NOT EXISTS vaga_tipo_id bigint; -- tipo de consulta da vaga oferecida (tipos_consulta.id); vazio = sem tipo
