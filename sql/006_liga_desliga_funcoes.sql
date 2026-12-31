-- RXSync: estrutura liga/desliga das funções da assistente (Projeto 1 — Lote 1A).
-- O que é: uma coluna por função que já existe (itens 3 a 9 e 11 do escopo), guardando 'SIM'/''
--   (o mesmo formato dos outros botões do cadastro, ex.: pesquisa_ativa). 'SIM' = ligada.
-- Entram todas com DEFAULT 'SIM', então os clientes atuais continuam exatamente como estão —
--   os workflows só passam a ler o botão (feature liga = o plano inclui E o botão = 'SIM').
--   O liga/desliga das funções que já existem vale para todos os planos, inclusive Essencial.
-- Quem usa: workflows 10 (documentos, agendamento, briefing, fila, feriados, regras de linguagem),
--   11 (lembretes, fila) e 12 (Reservio); a autoedição mostra os botões.
-- Pode rodar de novo sem problema: cria a coluna só se faltar (IF NOT EXISTS).
SET client_min_messages = warning;

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_documentos      text NOT NULL DEFAULT 'SIM'; -- 3  · leitura de fotos e PDFs
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_agendamento     text NOT NULL DEFAULT 'SIM'; -- 4  · agendamento direto
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_briefing        text NOT NULL DEFAULT 'SIM'; -- 5  · briefing do paciente
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_lembretes       text NOT NULL DEFAULT 'SIM'; -- 6  · lembretes de consulta
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_fila            text NOT NULL DEFAULT 'SIM'; -- 7  · fila de espera
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_feriados        text NOT NULL DEFAULT 'SIM'; -- 8  · feriados por cidade
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_reservio        text NOT NULL DEFAULT 'SIM'; -- 9  · integração com o Reservio
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_regras_linguagem text NOT NULL DEFAULT 'SIM'; -- 11 · regras de linguagem
