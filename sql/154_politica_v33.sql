SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/154 · A Política de Privacidade v33 (DEC-303, o CP-6 do cadastro progressivo): o lembrete do cadastro por e-mail
-- (a retomada, sql/153, workflow 47), as duas bases legais (Q-CP-6), a consulta à Maria antes de cada e-mail e o "Não
-- quero receber" guardado para sempre. A v32 (a do programa de indicação, sql/149) vem antes e continua aceita.
-- O que é: rx_politica_vigente (cópia da do sql/149): a versão vigente passa a ser a v33, e a página de criar a conta
-- ainda pode mandar a v32 (de quem abriu a página antes da troca). A v31 sai das aceitas: desde o sql/149 a página manda
-- a v32, e nada mais depende da v31.
-- Quem usa: o 20 (rx_conta_pedir, pela rx_politica_vigente).
-- Pode rodar de novo: sim (CREATE OR REPLACE).
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v33', 'aceitas', '["2026-12-v32", "2026-12-v33"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';
