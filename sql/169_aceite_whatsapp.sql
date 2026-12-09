SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/169 · O aceite dos Termos 2026-12-v13 por WhatsApp, confirmado pelo Jean (DEC-322).
-- O que é: o Jean avisou as clínicas pelo WhatsApp da mudança da v13 (a Anthropic no Anexo II, DEC-321), e o "ok" de
--   cada uma, naquela conversa, vale como o aceite da v13. Este arquivo:
--   1) cria a rx_termos_aceite_whatsapp(cliente, hora do ok), que grava o aceite em aceites_documentos (documento
--      termos, versão 2026-12-v13, contexto "WhatsApp, confirmado pelo Jean", aceito_em = a hora verdadeira do ok, sem
--      IP nem navegador) e uma linha no registro da Central. Recusa: a clínica que não existe, a hora no futuro, a hora
--      antes da publicação da v13 (7/12/2026, 0h em Brasília) e a hora vazia. Não duplica: quem já aceitou a v13 (por
--      qualquer caminho) fica como está;
--   2) grava o aceite de cada clínica da lista abaixo (o código e a hora do ok, em Brasília).
--   Com o aceite gravado: a clínica passa ao Claude na próxima mensagem, se a chave ia_claude_todas estiver ligada
--   (rx_ia_escolher → rx_ia_claude_termos_ok, sql/168), e o 25 não manda a ela o aviso de 30 dias da v13
--   (rx_termos_avisos_reservar → rx_termos_aceitou, sql/142). O aviso que já saiu fica como saiu.
-- Quem usa: este arquivo (uma vez) e o teste 59_aceite_whatsapp_sql169_teste.sql.
-- Pode rodar de novo: sim. O aceite já gravado não se repete. No banco de teste, a clínica da lista que não existe é
--   pulada. Enquanto os marcadores (@...@) não forem trocados pelo código e pela hora, o arquivo para com erro.
-- =====================================================================================================================

CREATE OR REPLACE FUNCTION rx_termos_aceite_whatsapp(p_cliente text, p_hora timestamptz) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_versao constant text := '2026-12-v13';
  v_canal constant text := 'WhatsApp, confirmado pelo Jean';
  v_pub date;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = COALESCE(p_cliente, '')) THEN
    RAISE EXCEPTION 'sql/169: a clínica % não existe no cadastro', COALESCE(p_cliente, '(vazia)');
  END IF;
  IF p_hora IS NULL THEN RAISE EXCEPTION 'sql/169: falta a hora do ok da clínica %', p_cliente; END IF;
  IF p_hora > now() THEN
    RAISE EXCEPTION 'sql/169: a hora do ok da clínica % está no futuro (%)', p_cliente, p_hora AT TIME ZONE 'America/Sao_Paulo';
  END IF;
  SELECT publicada_em INTO v_pub FROM termos_versoes WHERE versao = v_versao;
  IF v_pub IS NULL THEN RAISE EXCEPTION 'sql/169: os Termos % não estão em termos_versoes', v_versao; END IF;
  IF p_hora < (v_pub::timestamp AT TIME ZONE 'America/Sao_Paulo') THEN
    RAISE EXCEPTION 'sql/169: a hora do ok da clínica % (%) é antes da publicação dos Termos % (%)', p_cliente,
      p_hora AT TIME ZONE 'America/Sao_Paulo', v_versao, v_pub;
  END IF;
  IF rx_termos_aceitou(p_cliente, v_versao) THEN
    RETURN jsonb_build_object('ok', true, 'gravado', false, 'cliente_id', p_cliente, 'motivo', 'já aceitou a ' || v_versao);
  END IF;
  INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
  VALUES (p_cliente, 'termos', v_versao, v_canal, '', '', p_hora);
  PERFORM rx_central_registrar('termos_aceite_whatsapp',
    jsonb_build_object('cliente_id', p_cliente, 'versao', v_versao, 'canal', v_canal, 'aceito_em', p_hora), '', 'sql/169', NULL);
  RETURN jsonb_build_object('ok', true, 'gravado', true, 'cliente_id', p_cliente);
END $$;
COMMENT ON FUNCTION rx_termos_aceite_whatsapp(text, timestamptz) IS 'O aceite dos Termos 2026-12-v13 dado pela clínica no WhatsApp e confirmado pelo Jean (sql/169, DEC-322): grava em aceites_documentos com a hora verdadeira do ok e o contexto "WhatsApp, confirmado pelo Jean"; recusa clínica inexistente, hora vazia, no futuro ou antes da publicação da v13; não duplica. Quem usa: o sql/169 e o teste dele.';

-- As clínicas que deram o ok: o código (CLI-NNN) e a hora do ok em Brasília (AAAA-MM-DD HH:MM). Troque os marcadores;
-- com uma clínica só, apague a outra linha.
DO $$
DECLARE r record; v_hora timestamptz;
BEGIN
  FOR r IN SELECT * FROM (VALUES
      ('@CLINICA_1@', '@HORA_DO_OK_1@'),
      ('@CLINICA_2@', '@HORA_DO_OK_2@')
    ) AS x(cliente_id, hora) LOOP
    IF r.cliente_id LIKE '%@%' OR r.hora LIKE '%@%' THEN
      RAISE EXCEPTION 'sql/169: troque os marcadores pelo código da clínica e pela hora do ok (Brasília) antes do Merge';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = r.cliente_id) THEN CONTINUE; END IF;   -- banco de teste
    v_hora := (r.hora::timestamp) AT TIME ZONE 'America/Sao_Paulo';
    PERFORM rx_termos_aceite_whatsapp(r.cliente_id, v_hora);
  END LOOP;
END $$;
