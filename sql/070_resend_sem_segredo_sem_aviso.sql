-- RXSync: o aviso diário "segredo do Resend ainda não cadastrado" deixa de sair (S16 da #203).
-- O que é: com a recusa do webhook do Resend abandonada (DEC-160), o segredo pode nunca ser colado, e o workflow 41
--   avisava no Telegram 1 vez por dia (motivo sem_segredo). Agora esse motivo só entra na contagem do dia
--   (estado_workflows, '41_assinatura'), sem aviso. Os outros motivos (assinatura faltando, errada, fora do prazo…)
--   continuam avisando como antes, 1 vez por dia.
-- Quem usa: workflow 41 (nó "Assinatura vale? (Resend)"; o "Avisar da assinatura?" só avisa com avisar = true).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE. Não cria tabela nem coluna.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_resend_assinatura (sql/060); só o trecho
--   marcado "sql/070" muda.
-- Revert: rodar de novo a rx_resend_assinatura do sql/060.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- (cópia do sql/060; sql/070: sem aviso para o motivo sem_segredo, S16)
CREATE OR REPLACE FUNCTION rx_resend_assinatura(p_id text, p_hora text, p_corpo_b64 text, p_assinatura text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE
  v_seg text; v_modo text; v_motivo text; v_corpo bytea; v_chave bytea; v_calc text; v_avisar boolean := false;
  v_dia text := to_char(rx_central_hoje(), 'YYYY-MM-DD'); v_k text; v_seguir boolean;
BEGIN
  SELECT valor INTO v_seg FROM config_segredos WHERE nome = 'resend_webhook_segredo';
  SELECT valor INTO v_modo FROM config_segredos WHERE nome = 'resend_webhook_modo';
  v_modo := CASE WHEN lower(btrim(COALESCE(v_modo, ''))) = 'recusar' THEN 'recusar' ELSE 'observar' END;
  IF btrim(COALESCE(v_seg, '')) = '' THEN v_motivo := 'sem_segredo';
  ELSIF btrim(COALESCE(p_assinatura, '')) = '' OR btrim(COALESCE(p_hora, '')) = '' OR btrim(COALESCE(p_id, '')) = '' THEN v_motivo := 'sem_assinatura';
  ELSIF btrim(p_hora) !~ '^[0-9]{9,11}$' THEN v_motivo := 'hora_invalida';
  ELSIF abs(extract(epoch FROM now())::bigint - btrim(p_hora)::bigint) > 300 THEN v_motivo := 'fora_do_prazo';
  ELSIF COALESCE(p_corpo_b64, '') = '' THEN v_motivo := 'sem_corpo';
  ELSE
    BEGIN
      v_corpo := decode(p_corpo_b64, 'base64');
      v_chave := decode(regexp_replace(btrim(v_seg), '^whsec_', ''), 'base64');
    EXCEPTION WHEN others THEN v_motivo := 'corpo_ilegivel';
    END;
    IF v_motivo IS NULL THEN
      v_calc := encode(hmac(convert_to(btrim(p_id) || '.' || btrim(p_hora) || '.', 'UTF8') || v_corpo, v_chave, 'sha256'), 'base64');
      IF NOT EXISTS (SELECT 1 FROM regexp_split_to_table(btrim(p_assinatura), '\s+') s WHERE s = 'v1,' || v_calc) THEN
        v_motivo := 'assinatura_errada';
      END IF;
    END IF;
  END IF;
  v_seguir := v_motivo IS NULL OR v_motivo = 'sem_segredo' OR v_modo = 'observar';
  -- Contagem do dia (Adminer: SELECT chave, valor FROM estado_workflows WHERE workflow = '41_assinatura').
  v_k := COALESCE(v_motivo, 'ok');
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('41_assinatura', v_dia, jsonb_build_object(v_k, 1))
  ON CONFLICT (workflow, chave) DO UPDATE
    SET valor = estado_workflows.valor || jsonb_build_object(v_k, COALESCE((estado_workflows.valor->>v_k)::int, 0) + 1), atualizado_em = now();
  DELETE FROM estado_workflows WHERE workflow = '41_assinatura' AND atualizado_em < now() - interval '30 days';
  -- sql/070 (S16): sem o segredo cadastrado não há aviso no Telegram (a recusa foi abandonada, DEC-160); a contagem continua.
  IF v_motivo IS NOT NULL AND v_motivo <> 'sem_segredo' THEN
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('resend_' || v_motivo, rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING true INTO v_avisar;
  END IF;
  RETURN jsonb_build_object('seguir', v_seguir, 'motivo', COALESCE(v_motivo, 'ok'), 'modo', v_modo, 'avisar', COALESCE(v_avisar, false),
    'texto', CASE
      WHEN v_motivo IS NULL THEN ''
      WHEN v_motivo = 'sem_segredo' THEN '🔐 Webhook do Resend (workflow 41): o segredo ainda não foi cadastrado (config_segredos, '
        || 'resend_webhook_segredo). Os e-mails seguem sem conferir a assinatura. Roteiro no README ("Segredo do webhook do Resend").'
      ELSE '🔐 Webhook do Resend (workflow 41): aviso de e-mail com ' || CASE v_motivo
          WHEN 'sem_assinatura' THEN 'a assinatura faltando'
          WHEN 'hora_invalida' THEN 'a hora da assinatura ilegível'
          WHEN 'fora_do_prazo' THEN 'a assinatura de mais de 5 minutos'
          WHEN 'sem_corpo' THEN 'o corpo cru faltando (a opção "Raw Body" do Webhook do 41)'
          WHEN 'corpo_ilegivel' THEN 'o corpo ou o segredo ilegível'
          ELSE 'a assinatura errada' END
        || CASE WHEN v_modo = 'recusar' THEN '. Foi descartado.'
                ELSE '. Modo observar: seguiu como antes. Se isso aparecer com os e-mails de verdade, NÃO mude para recusar.' END
        || ' Aviso 1 vez por dia; a contagem do dia está em estado_workflows (41_assinatura).'
    END);
END $$;
