-- RXSync: agenda por médico — cópia da grade da clínica para os médicos sem grade (Projeto 1, Lote 3a).
-- O que é: com a regra nova (decisão de 10/10/2026), todo médico tem grade própria e grade vazia quer
--   dizer "sem atendimento". Os médicos cadastrados antes desta regra, que ainda não têm nenhuma faixa
--   em grade_medicos, recebem uma cópia da grade geral da clínica (grade_horarios), uma vez.
-- Quem usa: workflow 24 (painel). A IA passa a usar grade_medicos numa etapa seguinte.
-- Pode rodar de novo sem problema: só copia para médico que não tem NENHUMA faixa (WHERE NOT EXISTS).
--   Não muda nem apaga nada em grade_horarios.
SET client_min_messages = warning;

INSERT INTO grade_medicos (cliente_id, medico_id, dia_semana, hora_inicio, hora_fim)
SELECT m.cliente_id, m.id, g.dia_semana, g.hora_inicio, g.hora_fim
FROM medicos m
JOIN grade_horarios g ON g.cliente_id = m.cliente_id
WHERE NOT EXISTS (SELECT 1 FROM grade_medicos x WHERE x.cliente_id = m.cliente_id AND x.medico_id = m.id);
