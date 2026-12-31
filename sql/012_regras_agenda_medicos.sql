-- RXSync: regras da agenda por médico num lugar só — Projeto 1, Lote 3a (item 25).
-- O que é: funções usadas pela IA (workflow 10), pela fila (workflow 11) e pelo painel (workflow 24),
--   para os três seguirem exatamente a mesma regra:
--   - rx_modo_medicos: o modo médicos está valendo? (plano Gestão + pelo menos um médico ativo +
--     Reservio desligado; "Reservio ativo" é a mesma regra do workflow 12).
--   - rx_medico_agenda: a IA pode marcar com este médico? (ativo, da clínica e com 'agendamento' ligado).
--   - rx_na_grade: o horário cabe inteiro numa faixa da grade, no mesmo dia? Sem médico = grade da
--     clínica (grade_horarios, como sempre foi); com médico = só a grade dele (grade_medicos; vazia = sem
--     atendimento).
--   - rx_ocupado: já existe consulta confirmada que encosta no horário? Fora do modo médicos, qualquer
--     consulta ocupa (como sempre foi). No modo médicos, só a do mesmo médico ou a sem médico (que vale
--     para todos); consulta de outro médico não ocupa.
-- Quem usa: workflows 10, 11 e 24.
-- Pode rodar de novo sem problema: só CREATE OR REPLACE FUNCTION; não muda nenhuma tabela.
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION rx_modo_medicos(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT btrim(COALESCE(c.plano, '')) !~* '^essencial' FROM cadastro c
                   WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1), false)
     AND EXISTS (SELECT 1 FROM medicos m WHERE m.cliente_id = p_cliente AND m.ativo)
     AND NOT EXISTS (SELECT 1 FROM integracoes_agenda i JOIN cadastro c ON c.cliente_id = i.cliente_id
                     WHERE i.cliente_id = p_cliente AND i.ativo AND i.token_cripto IS NOT NULL AND i.business_id IS NOT NULL
                       AND upper(btrim(c.func_reservio)) = 'SIM');
$$;

CREATE OR REPLACE FUNCTION rx_medico_agenda(p_cliente text, p_medico bigint) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM medicos m WHERE m.cliente_id = p_cliente AND m.id = p_medico AND m.ativo)
     AND COALESCE((SELECT f.ligado FROM funcoes_medico f
                   WHERE f.cliente_id = p_cliente AND f.medico_id = p_medico AND f.funcao = 'agendamento'), true);
$$;

CREATE OR REPLACE FUNCTION rx_na_grade(p_cliente text, p_medico bigint, p_ini timestamptz, p_fim timestamptz, p_tz text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN p_medico IS NULL THEN
           EXISTS (SELECT 1 FROM grade_horarios g WHERE g.cliente_id = p_cliente
                     AND g.dia_semana = EXTRACT(DOW FROM (p_ini AT TIME ZONE p_tz))::int
                     AND (p_ini AT TIME ZONE p_tz)::time >= g.hora_inicio AND (p_fim AT TIME ZONE p_tz)::time <= g.hora_fim
                     AND (p_ini AT TIME ZONE p_tz)::date = (p_fim AT TIME ZONE p_tz)::date)
         ELSE
           EXISTS (SELECT 1 FROM grade_medicos g WHERE g.cliente_id = p_cliente AND g.medico_id = p_medico
                     AND g.dia_semana = EXTRACT(DOW FROM (p_ini AT TIME ZONE p_tz))::int
                     AND (p_ini AT TIME ZONE p_tz)::time >= g.hora_inicio AND (p_fim AT TIME ZONE p_tz)::time <= g.hora_fim
                     AND (p_ini AT TIME ZONE p_tz)::date = (p_fim AT TIME ZONE p_tz)::date)
         END;
$$;

-- p_ignorar: a própria consulta, quando é uma edição. p_por_medico: true só no modo médicos.
-- (Os parâmetros começam com p_ para nunca terem o nome de uma coluna, como "fim" de agendamentos.)
CREATE OR REPLACE FUNCTION rx_ocupado(p_cliente text, p_medico bigint, p_ini timestamptz, p_fim timestamptz, p_ignorar bigint, p_por_medico boolean) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM agendamentos a
                 WHERE a.cliente_id = p_cliente AND a.status = 'confirmado' AND a.inicio < p_fim AND a.fim > p_ini
                   AND (p_ignorar IS NULL OR a.id <> p_ignorar)
                   AND (NOT p_por_medico OR p_medico IS NULL OR a.medico_id IS NULL OR a.medico_id = p_medico));
$$;
