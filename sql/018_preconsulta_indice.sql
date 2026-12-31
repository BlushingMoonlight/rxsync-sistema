-- RXSync: ajustes pequenos nas respostas da pré-consulta (Projeto 1, Lote 4), sem mudar nada que já funciona.
-- O que é: um índice só por agendamento_id em respostas_preconsulta (excluir uma consulta no painel apaga as
--   respostas dela, ON DELETE CASCADE, e o índice do 017 começa por cliente_id, que a exclusão não usa) e o
--   comentário da coluna id, que faltou no 017 (o 017 já foi aplicado e não pode ser editado).
-- Quem usa: o próprio banco, ao excluir consulta (workflow 24: agenda_excluir e agenda_excluir_cancelados).
-- Pode rodar de novo sem problema: CREATE INDEX IF NOT EXISTS e COMMENT (substitui o mesmo texto); não apaga nada.
SET client_min_messages = warning;

CREATE INDEX IF NOT EXISTS respostas_preconsulta_agendamento_id ON respostas_preconsulta (agendamento_id);

COMMENT ON COLUMN respostas_preconsulta.id IS 'código da resposta';
