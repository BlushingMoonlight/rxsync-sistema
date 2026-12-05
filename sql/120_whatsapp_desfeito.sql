-- sql/120: a Central sabe quando o próprio WhatsApp desfez o aparelho da clínica (DEC-257).
-- O que é: a coluna nova central_whatsapp.motivo e a rx_central_whatsapp_gravar (sql/027) de novo, que passa a preenchê-la.
--   O estado ao vivo continua vindo do workflow 05 (a cada 10 minutos, pelo /instance/connectionState da Evolution). O
--   motivo vem da vigia do workflow 23 (de 5 em 5 minutos), que guarda em estado_workflows ('23_conexao', a clínica) a
--   marca precisa_ler quando a Evolution gravou um 401 ou 403 depois da última vez conectado e o estado é close: esse tipo
--   de desconexão não volta sozinho, e a clínica precisa reconectar. Fora do ar sem essa marca, o motivo fica vazio.
-- Quem usa: o workflow 05 (grava) e a Central (a ficha da clínica, "WhatsApp desconectado pelo WhatsApp, precisa
--   reconectar"), pela rx_central_tela_cliente, que já manda a linha inteira da central_whatsapp.
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE central_whatsapp ADD COLUMN IF NOT EXISTS motivo text NOT NULL DEFAULT '';  -- 'whatsapp' quando o próprio WhatsApp desfez o aparelho (a vigia do 23, DEC-257); vazio nos outros casos

CREATE OR REPLACE FUNCTION rx_central_whatsapp_gravar(p_lista jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE e jsonb; n int := 0; v_estado text; v_motivo text;
BEGIN
  FOR e IN SELECT * FROM jsonb_array_elements(COALESCE(p_lista, '[]')) LOOP
    v_estado := left(COALESCE(e->>'estado', 'desconhecido'), 20);
    -- DEC-257: a marca da vigia só vale com o WhatsApp fora do ar agora.
    v_motivo := CASE WHEN v_estado <> 'open' AND EXISTS (
                  SELECT 1 FROM estado_workflows w
                  WHERE w.workflow = '23_conexao' AND w.chave = e->>'cliente_id' AND (w.valor->>'precisa_ler') = 'true')
                THEN 'whatsapp' ELSE '' END;
    INSERT INTO central_whatsapp (cliente_id, estado, motivo) VALUES (e->>'cliente_id', v_estado, v_motivo)
    ON CONFLICT (cliente_id) DO UPDATE SET
      desde = CASE WHEN central_whatsapp.estado = EXCLUDED.estado THEN central_whatsapp.desde ELSE now() END,
      estado = EXCLUDED.estado, motivo = EXCLUDED.motivo, verificado_em = now();
    n := n + 1;
  END LOOP;
  DELETE FROM central_whatsapp WHERE cliente_id NOT IN (SELECT e2->>'cliente_id' FROM jsonb_array_elements(COALESCE(p_lista, '[]')) e2);
  RETURN n;
END $$;

COMMENT ON COLUMN central_whatsapp.motivo IS 'Por que o WhatsApp está fora: ''whatsapp'' quando o próprio WhatsApp desfez o aparelho (401 ou 403 depois da última vez conectado, a marca precisa_ler da vigia do 23) e a clínica precisa reconectar; vazio nos outros casos e com o WhatsApp no ar (DEC-257).';
