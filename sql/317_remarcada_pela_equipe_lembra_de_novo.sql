-- 317 - A consulta remarcada pela equipe volta a ser lembrada no horário novo (DEC-547).
-- O que é: remarcar pela assistente ou pelo Reservio já zera o que foi lembrado e confirmado no horário de antes. Remarcar
--   pelo painel, pela API ou pelo assistente de gestão (o agenda_editar do 24) não zerava: quem já tinha recebido o lembrete
--   não recebia outro para a data nova, e a consulta seguia como "Confirmou presença" num horário que o paciente não confirmou.
--   O gatilho da mudança de horário (sql/200) passa a zerar também nesses casos, só na consulta que vai para o futuro.
--   O "Desfazer" (volta ao horário de antes em até 10 minutos, sem lembrete no meio) devolve o que havia.
-- Quem usa: o 11 (lembretes) e o 24 (Agenda e Resultados), pelas colunas de sempre.
-- Pode rodar de novo: sim. Apaga dado: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS lembrete_antes jsonb; -- o que já fora lembrado e confirmado no horário de antes, para o "Desfazer"
COMMENT ON COLUMN agendamentos.lembrete_antes IS 'Os lembretes, as tentativas e a confirmação de presença do horário de antes, guardados pelo gatilho agendamentos_inicio_anterior quando a equipe remarca (sql/317, DEC-547). Só serve para o "Desfazer" devolver. Sem dado do paciente.';

CREATE OR REPLACE FUNCTION rx_agenda_inicio_anterior() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  -- sql/317: quem remarca pela assistente (ia) ou pelo Reservio já zera por conta própria.
  IF NEW.inicio > now() AND COALESCE(NEW.alterado_por, '') NOT IN ('ia', 'reservio') THEN
    IF NEW.inicio = OLD.inicio_anterior AND OLD.inicio_mudou_em > now() - interval '10 minutes'
       AND OLD.lembrete_antes IS NOT NULL AND COALESCE(OLD.lembretes_enviados, '') = '' THEN
      NEW.lembretes_enviados := COALESCE(OLD.lembrete_antes ->> 'enviados', '');
      NEW.lembrete_tentativas := COALESCE((OLD.lembrete_antes ->> 'tentativas')::int, 0);
      NEW.presenca_confirmada := COALESCE((OLD.lembrete_antes ->> 'presenca')::boolean, false);
      NEW.presenca_em := (OLD.lembrete_antes ->> 'presenca_em')::timestamptz;
      NEW.lembrete_antes := NULL;
    ELSE
      NEW.lembrete_antes := jsonb_build_object('enviados', OLD.lembretes_enviados, 'tentativas', OLD.lembrete_tentativas,
                                               'presenca', OLD.presenca_confirmada, 'presenca_em', OLD.presenca_em);
      NEW.lembretes_enviados := '';
      NEW.lembrete_tentativas := 0;
      NEW.presenca_confirmada := false;
      NEW.presenca_em := NULL;
    END IF;
  END IF;
  NEW.inicio_anterior := OLD.inicio;
  NEW.inicio_mudou_em := clock_timestamp();
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_agenda_inicio_anterior() IS 'Gatilho (sql/200, DEC-366; sql/317, DEC-547): quando o horário da consulta muda, guarda o início de antes e a hora da mudança e, na remarcação feita pela equipe, zera os lembretes e a confirmação do horário de antes (o "Desfazer" em até 10 minutos devolve).';

SELECT rx_leitura_liberar();
