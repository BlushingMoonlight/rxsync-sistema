-- RXSync: liga ao paciente as consultas gravadas pelo painel e pelo assistente do dono (Projeto 1, pendência
--   do Lote 1: itens 14 e 16, sempre ligados, todos os planos).
-- O que é: o mesmo preenchimento do sql/008, de novo. Desde o 008, a IA (workflow 10) grava o paciente em
--   cada consulta, mas o painel (workflow 24) e o assistente do dono (workflow 13, que grava pelo painel)
--   não gravavam. O workflow 24 passa a gravar no mesmo PR deste arquivo; este SQL liga as consultas que
--   ficaram sem paciente até agora, por clínica + telefone (DDD + 8 finais, rx_tel_chave) + nome.
-- Quem usa: workflow 10 (histórico, reconhecer quem volta e 1ª vez/retorno) e o painel.
-- Pode rodar de novo sem problema: só mexe em consulta que ainda está sem paciente_id
--   (WHERE paciente_id IS NULL), ignora bloqueios de horário (servico = 'BLOQUEIO'), telefone sem DDD
--   e nome vazio, reaproveita o paciente que já existe e não apaga nada. Não cria tabela nem coluna.
SET client_min_messages = warning;

-- Cria os pacientes que faltam, agrupando por clínica + telefone (DDD+8) + nome, só quando ainda não
-- existe um paciente igual. Nome e telefone do paciente novo = os da consulta mais recente do grupo. Um paciente por vez (bloco DO): cada rx_novo_paciente_id() já enxerga os
-- códigos criados antes nesta mesma leva, então dois códigos iguais não derrubam o SQL.
DO $$
DECLARE g record;
BEGIN
  FOR g IN
    SELECT s.cliente_id, s.telefone, s.nome
    FROM (
      SELECT a.cliente_id,
             (array_agg(regexp_replace(a.telefone_paciente, '\D', '', 'g') ORDER BY a.criado_em DESC, a.id DESC))[1] AS telefone,
             (array_agg(btrim(a.nome_paciente) ORDER BY a.criado_em DESC, a.id DESC))[1]                             AS nome,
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

-- Liga as consultas sem paciente ao paciente correspondente (clínica + telefone + nome). Se houver mais de
-- um paciente igual (o mais antigo vale, como na IA e no painel), usa o criado primeiro.
UPDATE agendamentos a
SET paciente_id = (
  SELECT p.paciente_id FROM pacientes p
  WHERE p.cliente_id = a.cliente_id
    AND lower(btrim(p.nome)) = lower(btrim(a.nome_paciente))
    AND rx_tel_chave(p.telefone) IS NOT NULL
    AND rx_tel_chave(p.telefone) = rx_tel_chave(a.telefone_paciente)
  ORDER BY p.criado_em, p.paciente_id LIMIT 1)
WHERE a.paciente_id IS NULL
  AND COALESCE(a.servico, '') <> 'BLOQUEIO'
  AND rx_tel_chave(a.telefone_paciente) IS NOT NULL
  AND btrim(a.nome_paciente) <> ''
  AND EXISTS (
    SELECT 1 FROM pacientes p
    WHERE p.cliente_id = a.cliente_id
      AND lower(btrim(p.nome)) = lower(btrim(a.nome_paciente))
      AND rx_tel_chave(p.telefone) IS NOT NULL
      AND rx_tel_chave(p.telefone) = rx_tel_chave(a.telefone_paciente));
