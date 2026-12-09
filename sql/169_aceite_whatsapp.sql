SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/169 · O aceite dos Termos 2026-12-v13 por WhatsApp, confirmado pelo Jean (DEC-322).
-- O que é: o Jean avisou as clínicas pelo WhatsApp da mudança da v13 (a Anthropic no Anexo II, DEC-321), com o link da
--   v13, e o "ok" de cada uma, naquela conversa, vale como o aceite da v13. O canal oficial do aviso continua sendo o
--   e-mail de 30 dias (o 25, sql/142): o WhatsApp é um canal a mais, que só antecipa o aceite de quem respondeu. Este arquivo:
--   0) deixa a coluna whatsapp de aceites_documentos (sql/139) valer também no contexto "WhatsApp, confirmado pelo Jean":
--      ali vai o número da clínica de onde veio o "ok" (nunca de paciente), só dígitos, DDD e número, sem o 55;
--   1) cria a rx_termos_aceite_whatsapp(cliente, hora do ok, número), que grava o aceite em aceites_documentos (documento
--      termos, versão 2026-12-v13, contexto "WhatsApp, confirmado pelo Jean", aceito_em = a hora do ok, sem IP nem
--      navegador, com o número de onde veio o ok) e uma linha no registro da Central. Recusa: a clínica que não existe, a
--      hora vazia, a hora no futuro, o número fora do padrão do sql/157 (DDD e 8 dígitos, ou 9 começando com 9) e a hora antes de a Anthropic entrar na v13 (9/12/2026, 0h em Brasília). Não duplica: quem já aceitou a v13 (por
--      qualquer caminho) fica como está;
--   2) cria a rx_termos_aceite_whatsapp_texto(cliente, hora em texto, número), que lê a hora como o WhatsApp mostra, só no
--      formato AAAA-MM-DD HH:MM, em Brasília, e grava o fim daquele minuto (HH:MM:59): o WhatsApp não mostra os
--      segundos, e o aceite nunca fica com hora anterior à do ok;
--   3) grava o aceite de cada clínica da lista abaixo. Se só algumas clínicas da lista existirem, para com erro (código
--      escrito errado); se nenhuma existir, é o banco de teste, e nada muda.
--   Com o aceite gravado: a clínica passa ao Claude na próxima mensagem, se a chave ia_claude_todas estiver ligada
--   (rx_ia_escolher → rx_ia_claude_termos_ok, sql/168), e o 25 não reserva para ela o aviso de 30 dias da v13
--   (rx_termos_avisos_reservar → rx_termos_aceitou, sql/142). O aviso que já saiu, ou que o 25 já reservou, sai como saiu.
-- Quem usa: este arquivo (uma vez) e o teste 59_aceite_whatsapp_sql169_teste.sql.
-- Pode rodar de novo: sim. O aceite já gravado não se repete. Enquanto os marcadores (@...@) não forem trocados pelo
--   código, pela hora e pelo número, o arquivo para com erro (e o verificar.mjs acusa).
-- =====================================================================================================================

-- 0) O número de onde veio o ok, na coluna whatsapp (sql/139), também no aceite por WhatsApp; nome e e-mail seguem vazios.
ALTER TABLE aceites_documentos DROP CONSTRAINT IF EXISTS aceites_documentos_quem_so_cadastro_conta;
ALTER TABLE aceites_documentos ADD CONSTRAINT aceites_documentos_quem_so_cadastro_conta
  CHECK (contexto = 'cadastro_conta' OR (nome = '' AND email = '' AND (whatsapp = '' OR contexto = 'WhatsApp, confirmado pelo Jean')));
COMMENT ON COLUMN aceites_documentos.whatsapp IS 'WhatsApp da clínica, só dígitos, sem o 55: no contexto cadastro_conta, o informado no pedido do código (sql/139, DEC-286); no contexto "WhatsApp, confirmado pelo Jean", o número da clínica de onde veio o ok (sql/169, DEC-322), nunca de paciente; vazio nos outros.';

CREATE OR REPLACE FUNCTION rx_termos_aceite_whatsapp(p_cliente text, p_hora timestamptz, p_numero text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_num text := regexp_replace(COALESCE(p_numero, ''), '\D', '', 'g');
  v_versao constant text := '2026-12-v13';
  v_canal constant text := 'WhatsApp, confirmado pelo Jean';
  -- A Anthropic entrou na v13 em 9/12/2026 (DEC-321): um ok de antes não foi para este texto.
  v_desde constant timestamptz := TIMESTAMP '2026-12-09 00:00' AT TIME ZONE 'America/Sao_Paulo';
BEGIN
  IF NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = COALESCE(p_cliente, '')) THEN
    RAISE EXCEPTION 'sql/169: a clínica % não existe no cadastro', COALESCE(p_cliente, '(vazia)');
  END IF;
  -- O número da clínica de onde veio o ok: com o 55 na frente, fica só o DDD e o número; o padrão do sql/157.
  IF length(v_num) IN (12, 13) AND left(v_num, 2) = '55' THEN v_num := substr(v_num, 3); END IF;
  IF v_num !~ '^[1-9][1-9](9\d{8}|\d{8})$' THEN
    RAISE EXCEPTION 'sql/169: o número de onde veio o ok da clínica % tem de ser o DDD e o número, só dígitos', p_cliente;
  END IF;
  IF p_hora IS NULL THEN RAISE EXCEPTION 'sql/169: falta a hora do ok da clínica %', p_cliente; END IF;
  IF p_hora > now() THEN
    RAISE EXCEPTION 'sql/169: a hora do ok da clínica % está no futuro (%)', p_cliente, p_hora AT TIME ZONE 'America/Sao_Paulo';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM termos_versoes WHERE versao = v_versao) THEN
    RAISE EXCEPTION 'sql/169: os Termos % não estão em termos_versoes', v_versao;
  END IF;
  IF p_hora < v_desde THEN
    RAISE EXCEPTION 'sql/169: a hora do ok da clínica % (%) é antes de a Anthropic entrar nos Termos % (9/12/2026)', p_cliente,
      p_hora AT TIME ZONE 'America/Sao_Paulo', v_versao;
  END IF;
  IF rx_termos_aceitou(p_cliente, v_versao) THEN
    RETURN jsonb_build_object('ok', true, 'gravado', false, 'cliente_id', p_cliente, 'motivo', 'já aceitou a ' || v_versao);
  END IF;
  INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em, whatsapp)
  VALUES (p_cliente, 'termos', v_versao, v_canal, '', '', p_hora, v_num);
  PERFORM rx_central_registrar('termos_aceite_whatsapp',
    jsonb_build_object('cliente_id', p_cliente, 'versao', v_versao, 'canal', v_canal, 'aceito_em', p_hora), '', 'sql/169', NULL);
  RETURN jsonb_build_object('ok', true, 'gravado', true, 'cliente_id', p_cliente);
END $$;
COMMENT ON FUNCTION rx_termos_aceite_whatsapp(text, timestamptz, text) IS 'O aceite dos Termos 2026-12-v13 dado pela clínica no WhatsApp e confirmado pelo Jean (sql/169, DEC-322; o canal oficial do aviso segue o e-mail de 30 dias): grava em aceites_documentos com a hora do ok, o número da clínica de onde veio o ok e o contexto "WhatsApp, confirmado pelo Jean"; recusa clínica inexistente, número fora do padrão do sql/157, hora vazia, no futuro ou antes de 9/12/2026 (a Anthropic na v13); não duplica. Quem usa: o sql/169 e o teste dele.';

CREATE OR REPLACE FUNCTION rx_termos_aceite_whatsapp_texto(p_cliente text, p_hora text, p_numero text) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(p_hora, '') !~ '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$' THEN
    RAISE EXCEPTION 'sql/169: a hora do ok da clínica % tem de estar no formato AAAA-MM-DD HH:MM, em Brasília (veio "%")', p_cliente, p_hora;
  END IF;
  RETURN rx_termos_aceite_whatsapp(p_cliente, ((p_hora || ':59')::timestamp) AT TIME ZONE 'America/Sao_Paulo', p_numero);
END $$;
COMMENT ON FUNCTION rx_termos_aceite_whatsapp_texto(text, text, text) IS 'A hora do ok como o WhatsApp mostra (AAAA-MM-DD HH:MM, Brasília), gravada no fim do minuto (HH:MM:59), para nunca ficar antes do ok; recusa outro formato (sql/169, DEC-322).';

-- As clínicas que deram o ok: o código (CLI-NNN), a hora do ok em Brasília, como o WhatsApp mostra (AAAA-MM-DD HH:MM),
-- e o número da clínica de onde veio o ok (só dígitos, DDD e número; nunca de paciente).
-- Troque os marcadores; com uma clínica só, apague a outra linha.
DO $$
DECLARE r record; v_total int; v_existem int;
BEGIN
  DROP TABLE IF EXISTS t169_lista;
  CREATE TEMP TABLE t169_lista ON COMMIT DROP AS SELECT * FROM (VALUES
      ('@CLINICA_1@', '@HORA_DO_OK_1@', '@NUMERO_1@'),
      ('@CLINICA_2@', '@HORA_DO_OK_2@', '@NUMERO_2@')
    ) AS x(cliente_id, hora, numero);
  IF EXISTS (SELECT 1 FROM t169_lista WHERE cliente_id LIKE '%@%' OR hora LIKE '%@%' OR numero LIKE '%@%') THEN
    RAISE EXCEPTION 'sql/169: troque os marcadores pelo código da clínica, pela hora do ok (Brasília) e pelo número antes do Merge';
  END IF;
  SELECT count(*), count(*) FILTER (WHERE EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = l.cliente_id))
    INTO v_total, v_existem FROM t169_lista l;
  IF v_existem = 0 THEN RETURN; END IF;   -- banco de teste: nenhuma clínica da lista existe
  IF v_existem < v_total THEN
    RAISE EXCEPTION 'sql/169: % das % clínicas da lista não existem no cadastro (código escrito errado?)', v_total - v_existem, v_total;
  END IF;
  FOR r IN SELECT * FROM t169_lista LOOP
    PERFORM rx_termos_aceite_whatsapp_texto(r.cliente_id, r.hora, r.numero);
  END LOOP;
END $$;
