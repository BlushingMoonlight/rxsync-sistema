SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/279 · O índice da pergunta "este telefone já conversou com a clínica?" (DEC-470).
-- O que é: um índice em agendamentos pela clínica e pela chave do telefone (rx_tel_chave), só das consultas com conversa.
--   A lista "Sem lembrete" do painel pergunta isso para cada consulta dos próximos 3 dias (rx_tel_conversou_em, sql/026);
--   sem o índice, cada pergunta lia todas as consultas da clínica.
-- Quem usa: a rx_tel_conversou_em, no workflow 24 (agenda_listar com sem_lembrete) e nos cadastros de paciente.
-- Segura a gravação em agendamentos só enquanto o índice é criado (frações de segundo com alguns milhares de linhas).
-- Pode rodar de novo: sim (IF NOT EXISTS). Muda ou apaga dado: não.
-- Voltar atrás: DROP INDEX agendamentos_tel_conversou, num SQL novo.
-- =====================================================================================================================
CREATE INDEX IF NOT EXISTS agendamentos_tel_conversou ON agendamentos (cliente_id, rx_tel_chave(telefone_paciente)) WHERE conversa_id IS NOT NULL;
COMMENT ON INDEX agendamentos_tel_conversou IS 'O telefone já conversou com a clínica? (rx_tel_conversou_em; sql/279, DEC-470).';
