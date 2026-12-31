-- RXSync: empilhamento de horários (18 a 21) — Projeto 1, Lote 2.
-- O que é: um botão novo no cadastro. Ligado (e só no Gestão), a ferramenta horarios_livres do
--   workflow 10 devolve os MESMOS horários livres de sempre, mas em outra ordem: primeiro os dias que
--   já têm consulta e, em cada dia, os horários colados às consultas marcadas. Desligado, nada muda.
-- Quem usa: workflow 10 (horarios_livres e o prompt da assistente) e a autoedição (o botão).
-- Pode rodar de novo sem problema: só ADD COLUMN IF NOT EXISTS.
SET client_min_messages = warning;

-- Botão novo (função nova entra desligada: DEFAULT '').
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_empilhamento text NOT NULL DEFAULT ''; -- 18 · agrupar pacientes (SIM liga)
