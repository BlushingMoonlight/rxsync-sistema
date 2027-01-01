-- 321 - Dois pacientes no mesmo horário, no mesmo instante (DEC-567).
-- O que é: a conferência do horário livre era feita antes de gravar; dois pedidos juntos viam o mesmo horário livre, e os
--     dois ficavam marcados. Agora, na hora de gravar, o banco põe as gravações da agenda da mesma clínica em fila e
--     confere de novo: a segunda não entra, e quem pediu recebe "conflito" e oferece outro horário.
--     Vale para a consulta que a assistente marca, remarca ou aceita da lista de espera, e para a da equipe, do assistente
--     de gestão e da API sem o "Permitir encaixe". A regra de "ocupado" é a mesma de sempre (rx_ocupado): médicos diferentes
--     no mesmo horário continuam permitidos.
--     Não barra: o encaixe da equipe (o 24 diz na própria gravação se é encaixe), a consulta do Reservio (quem manda no
--     horário é ele), a importação (que já confere linha por linha), a mudança que não mexe no horário nem no médico.
--     Nada do que já está na agenda é conferido nem mudado: duas consultas de antes no mesmo horário ficam como estão.
-- Quem usa: todo mundo que grava em agendamentos (os workflows 10 e 24, a rx_agenda_remarcar, a rx_agenda_importar e a
--     rx_agenda_cancelamento_desfazer).
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não.
-- Mudadas só no trecho (um SQL futuro parte desta versão): as três funções acima.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_agenda_travar(p_cliente text) RETURNS void
LANGUAGE sql VOLATILE AS $f$
  SELECT pg_advisory_xact_lock(hashtext('rx_agenda:' || COALESCE(p_cliente, '')));
$f$;
COMMENT ON FUNCTION rx_agenda_travar(text) IS 'DEC-567: a fila das gravações da agenda de uma clínica; solta sozinha no fim da gravação.';

CREATE OR REPLACE FUNCTION rx_agenda_horario_conferir() RETURNS trigger
LANGUAGE plpgsql VOLATILE AS $f$
BEGIN
  IF NEW.status IS DISTINCT FROM 'confirmado' OR NEW.externo_plataforma = 'reservio' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' THEN
    IF OLD.status = 'confirmado' AND NEW.inicio = OLD.inicio AND NEW.fim = OLD.fim
       AND NEW.medico_id IS NOT DISTINCT FROM OLD.medico_id THEN RETURN NEW; END IF;
  END IF;
  -- Todos entram na fila (também o encaixe), para quem confere enxergar o que acabou de ser gravado.
  PERFORM rx_agenda_travar(NEW.cliente_id);
  -- Confere: a assistente, sempre; a equipe, só quando o 24 disse que não é encaixe. Sem dizer, grava como antes.
  IF (CASE WHEN TG_OP = 'INSERT' THEN NEW.criado_por ELSE NEW.alterado_por END) = 'ia'
     OR current_setting('rxsync.encaixe', true) = 'nao' THEN
    IF rx_ocupado(NEW.cliente_id, NEW.medico_id, NEW.inicio, NEW.fim, NEW.id, rx_modo_medicos(NEW.cliente_id)) THEN
      RETURN NULL;   -- não grava, sem erro: quem pediu responde "conflito"
    END IF;
  END IF;
  RETURN NEW;
END $f$;
COMMENT ON FUNCTION rx_agenda_horario_conferir() IS 'DEC-567: na hora de gravar, o segundo no mesmo horário não entra (a assistente sempre; a equipe, sem o encaixe).';

-- CREATE TRIGGER não confere as linhas que já existem: a agenda de hoje não impede a publicação.
DROP TRIGGER IF EXISTS agendamentos_horario_conferir ON agendamentos;
CREATE TRIGGER agendamentos_horario_conferir BEFORE INSERT OR UPDATE OF status, inicio, fim, medico_id ON agendamentos
  FOR EACH ROW EXECUTE FUNCTION rx_agenda_horario_conferir();

-- As três funções que conferem e gravam em passos separados entram na fila antes de conferir.
DO $do$
DECLARE v text := pg_get_functiondef((SELECT p.oid FROM pg_proc p WHERE p.proname = 'rx_agenda_remarcar'));
        antes text := $a$  r := rx_agenda_regras(p_cliente, v_med, v_tipo, v_ini,$a$;
BEGIN
  IF strpos(v, 'sql/321') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/321: a rx_agenda_remarcar mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  PERFORM rx_agenda_travar(p_cliente);   -- sql/321 (DEC-567)
$a$ || antes);
END $do$;

DO $do$
DECLARE v text := pg_get_functiondef((SELECT p.oid FROM pg_proc p WHERE p.proname = 'rx_agenda_cancelamento_desfazer'));
        antes text := $a$  SELECT * INTO a FROM agendamentos WHERE$a$;
BEGIN
  IF strpos(v, 'sql/321') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/321: a rx_agenda_cancelamento_desfazer mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  PERFORM rx_agenda_travar(btrim(COALESCE(p_cliente, '')));   -- sql/321 (DEC-567)
$a$ || antes);
END $do$;

DO $do$
DECLARE v text := pg_get_functiondef((SELECT p.oid FROM pg_proc p WHERE p.proname = 'rx_agenda_importar'));
        antes text := $a$  PERFORM pg_advisory_xact_lock(hashtext('rx_agenda_importar:' || p_cliente_id));$a$;
BEGIN
  IF strpos(v, 'sql/321') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/321: a rx_agenda_importar mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, antes || $a$
  IF p_gravar THEN PERFORM rx_agenda_travar(p_cliente_id); END IF;   -- sql/321 (DEC-567)$a$);
END $do$;
