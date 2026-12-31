-- RXSync: pacientes com número próprio (Projeto 1 — Lote 1B, itens 14 e 16).
-- O que é: uma tabela de pacientes (um registro por pessoa, por clínica) com um código curto
--   único (ex.: P-7KQ3), e a coluna paciente_id nos agendamentos para juntar o histórico da
--   pessoa num só lugar. O telefone identifica o CONTATO; um contato (telefone) pode ter mais de
--   um paciente (mãe e filho, casal) — por isso o paciente é achado por telefone + nome.
-- Quem usa: workflow 10 (ao marcar consulta, amarra a consulta ao paciente). Mais adiante os
--   itens 15 e 17 (reconhecer quem volta, 1ª vez/retorno) usam esta tabela.
-- Pode rodar de novo sem problema: cria só se faltar (IF NOT EXISTS) e não apaga nada.
SET client_min_messages = warning;

CREATE TABLE IF NOT EXISTS pacientes (
  paciente_id    text        PRIMARY KEY,                 -- código curto único no sistema (ex.: P-7KQ3)
  cliente_id     text        NOT NULL,                    -- a clínica dona do paciente
  telefone       text        NOT NULL DEFAULT '',         -- só dígitos (contato); comparado por DDD + 8 finais
  nome           text        NOT NULL DEFAULT '',         -- nome do paciente
  criado_em      timestamptz NOT NULL DEFAULT now(),
  ultima_consulta timestamptz                             -- início da consulta mais recente marcada (informativo)
);
-- Busca do contato pelo telefone, dentro da clínica.
CREATE INDEX IF NOT EXISTS pacientes_cliente_tel ON pacientes (cliente_id, telefone);

-- Liga cada consulta ao paciente (item 16). Fica vazio nas consultas antigas; passa a ser
-- preenchido daqui para a frente.
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS paciente_id text;
CREATE INDEX IF NOT EXISTS agendamentos_paciente ON agendamentos (cliente_id, paciente_id);

-- Chave do telefone para comparar contatos: DDD + 8 dígitos finais, tirando o 55 do país de
-- número longo (com ou sem o 9). Devolve NULL quando o telefone é curto demais para comparar.
CREATE OR REPLACE FUNCTION rx_tel_chave(t text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  WITH x AS (SELECT regexp_replace(COALESCE(t, ''), '\D', '', 'g') AS d),
       y AS (SELECT CASE WHEN length(d) >= 12 AND left(d, 2) = '55' THEN substr(d, 3) ELSE d END AS d FROM x)
  SELECT CASE WHEN length(d) >= 10 THEN left(d, 2) || right(d, 8) ELSE NULL END FROM y
$$;

-- Gera um código de paciente único (tenta de novo se sortear um repetido). 'P-' + 5 caracteres.
CREATE OR REPLACE FUNCTION rx_novo_paciente_id() RETURNS text LANGUAGE plpgsql AS $$
DECLARE code text;
BEGIN
  LOOP
    code := 'P-' || upper(substr(md5(random()::text || clock_timestamp()::text), 1, 5));
    EXIT WHEN NOT EXISTS (SELECT 1 FROM pacientes WHERE paciente_id = code);
  END LOOP;
  RETURN code;
END $$;
