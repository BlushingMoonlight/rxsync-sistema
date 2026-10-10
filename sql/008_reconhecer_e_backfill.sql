-- RXSync: reconhecer quem volta (15) e 1ª vez/retorno (17) — Projeto 1, Lote 1B-ii.
-- O que é: dois botões novos no cadastro (entram DESLIGADOS, só fazem efeito no Gestão) e um
--   preenchimento único que liga as consultas ANTIGAS aos pacientes, por telefone (DDD+8) + nome,
--   para o histórico e o "retorno" ficarem certos mesmo nas consultas de antes do código.
-- Quem usa: workflow 10 (reconhecimento e tipo de visita) e a autoedição (os botões).
-- Pode rodar de novo sem problema: os botões usam IF NOT EXISTS; o preenchimento só mexe em
--   consulta que ainda está sem paciente_id (WHERE paciente_id IS NULL), ignora bloqueios de
--   horário (servico = 'BLOQUEIO') e não apaga nada.
SET client_min_messages = warning;

-- Botões novos (função nova entra desligada: DEFAULT '').
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_reconhecer   text NOT NULL DEFAULT ''; -- 15 · reconhecer quem volta
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS func_tipo_visita  text NOT NULL DEFAULT ''; -- 17 · 1ª vez ou retorno no briefing

-- Preenchimento único: cria pacientes para as consultas antigas (sem código) agrupando por
-- clínica + telefone (DDD+8) + nome, e só quando ainda não existe um paciente igual.
-- Um paciente por vez (bloco DO): cada rx_novo_paciente_id() já enxerga os códigos criados antes
-- nesta mesma leva, então dois códigos iguais não derrubam o SQL. Bloqueios de horário ficam de fora.
DO $$
DECLARE g record;
BEGIN
  FOR g IN
    SELECT s.cliente_id, s.telefone, s.nome
    FROM (
      SELECT a.cliente_id,
             max(regexp_replace(a.telefone_paciente, '\D', '', 'g')) AS telefone,
             min(btrim(a.nome_paciente))                             AS nome,
             rx_tel_chave(a.telefone_paciente)                       AS chave,
             lower(btrim(a.nome_paciente))                           AS nome_norm
      FROM agendamentos a
      WHERE a.paciente_id IS NULL
        AND COALESCE(a.servico, '') <> 'BLOQUEIO'
        AND rx_tel_chave(a.telefone_paciente) IS NOT NULL
        AND btrim(a.nome_paciente) <> ''
      GROUP BY a.cliente_id, rx_tel_chave(a.telefone_paciente), lower(btrim(a.nome_paciente))
    ) s
    WHERE NOT EXISTS (
      SELECT 1 FROM pacientes p
      WHERE p.cliente_id = s.cliente_id
        AND lower(btrim(p.nome)) = s.nome_norm
        AND rx_tel_chave(p.telefone) = s.chave
    )
  LOOP
    INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome)
    VALUES (rx_novo_paciente_id(), g.cliente_id, g.telefone, g.nome);
  END LOOP;
END $$;

-- Liga as consultas antigas ao paciente correspondente (por telefone + nome).
UPDATE agendamentos a
SET paciente_id = p.paciente_id
FROM pacientes p
WHERE a.paciente_id IS NULL
  AND COALESCE(a.servico, '') <> 'BLOQUEIO'
  AND p.cliente_id = a.cliente_id
  AND lower(btrim(p.nome)) = lower(btrim(a.nome_paciente))
  AND rx_tel_chave(p.telefone) IS NOT NULL
  AND rx_tel_chave(p.telefone) = rx_tel_chave(a.telefone_paciente);
