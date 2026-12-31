SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/250 · O número da assistente e o de quem pediu para parar, com ou sem o 9 (DEC-448).
-- O que é: o WhatsApp às vezes devolve o celular sem o 9 depois do DDD, e o go-live grava o número assim. Os avisos à Maria
--   comparavam o número inteiro: o da própria assistente, escrito sem o 9, parecia o de outra pessoa.
--   1) rx_maria_telefone_dono: compara o DDD e os 8 últimos dígitos (a rx_tel_chave, como o "Juntar FAQ" do 10). O número da
--      assistente nunca vai à Maria como se fosse o do dono. DDD diferente com o mesmo final continua sendo outro número;
--   2) rx_maria_telefone_formas: o mesmo celular com e sem o 9;
--   3) rx_maria_bloqueado e rx_maria_pessoa_saiu: quem pediu à Maria para parar é reconhecido nas duas formas (o telefone
--      fica guardado só como código, e o código de cada forma é diferente).
-- Quem usa: a rx_maria_evento_cliente (os avisos das clínicas; o onboarding.parado e o cliente.pagou já ligados), o gatilho
--   da maria_saida, a retomada (o 47), a consulta do estado (o 49) e o workflow 46.
-- Pode rodar de novo: sim. Apaga dado: não. Muda dado de produção: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) o WhatsApp do dono, nunca o da assistente (cópia do sql/135)
CREATE OR REPLACE FUNCTION rx_maria_telefone_dono(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT t FROM cadastro c,
         LATERAL (VALUES (1, rx_maria_telefone(c.dono_whatsapp)), (2, rx_maria_telefone(c.telefone))) x(ordem, t)
   WHERE c.cliente_id = p_cliente AND length(t) >= 12
     AND rx_tel_chave(t) IS DISTINCT FROM rx_tel_chave(c.numero_whatsapp)
   ORDER BY ordem LIMIT 1
$$;
COMMENT ON FUNCTION rx_maria_telefone_dono(text) IS 'O WhatsApp do responsável pela conta para os avisos à Maria (o dono_whatsapp, senão o telefone), com o 55; nulo se for o número da assistente, comparado pelo DDD e pelos 8 últimos dígitos, com ou sem o 9 (sql/135, DEC-279; sql/250, DEC-448).';

-- ============================================================ 2) as duas formas do mesmo celular
CREATE OR REPLACE FUNCTION rx_maria_telefone_formas(p text) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN t ~ '^55\d{2}9\d{8}$' THEN ARRAY[t, left(t, 4) || right(t, 8)]
              -- Sem o 9: só o celular (o número começa por 6 a 9); o fixo tem uma forma só.
              WHEN t ~ '^55\d{2}[6-9]\d{7}$' THEN ARRAY[t, left(t, 4) || '9' || right(t, 8)]
              ELSE ARRAY[t] END
    FROM (SELECT rx_maria_telefone(p) AS t) x
$$;
COMMENT ON FUNCTION rx_maria_telefone_formas(text) IS 'O telefone com o 55 e, no celular, também a forma com ou sem o 9 depois do DDD (sql/250, DEC-448). Quem usa: rx_maria_bloqueado e rx_maria_pessoa_saiu.';

-- ============================================================ 3) quem pediu para parar (cópias do sql/134; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_maria_bloqueado(p_ref text, p_telefone text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM maria_bloqueados b
                  WHERE (b.tipo = 'ref' AND b.valor = btrim(COALESCE(p_ref, '')))
                     -- sql/250 (DEC-448): o mesmo número com ou sem o 9.
                     OR (b.tipo = 'telefone' AND b.valor = ANY (SELECT rx_maria_telefone_sha(f) FROM unnest(rx_maria_telefone_formas(p_telefone)) f)))
$$;

CREATE OR REPLACE FUNCTION rx_maria_pessoa_saiu(p_chave text, p_corpo jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_sha text; v_conteudo text; v_antes text; v_ref text; v_motivo text; v_tel text; v_tel_sha text; k text;
  v_campos constant text[] := ARRAY['dados', 'evento_id', 'ocorrido_em', 'pessoa', 'ref_externa', 'tipo', 'versao'];
  r_campo constant jsonb := '{"erro": "campo"}';
BEGIN
  -- Desligado: sem o SHA-256 da chave, nada é conferido nem gravado (a Maria tenta de novo depois).
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_saida_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$' THEN RETURN jsonb_build_object('codigo', 503, 'corpo', '{"erro": "desligado"}'::jsonb); END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN
    RETURN jsonb_build_object('codigo', 401, 'corpo', '{"erro": "chave"}'::jsonb);
  END IF;
  IF (SELECT count(*) FROM maria_saiu_recebidos WHERE recebido_em > now() - interval '1 minute') >= 60 THEN
    RETURN jsonb_build_object('codigo', 429, 'corpo', '{"erro": "limite", "tente_depois_min": 1}'::jsonb);
  END IF;
  -- Os campos: exatamente os do contrato, nenhum a mais.
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 16384 THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "corpo"}');
  END IF;
  FOR k IN SELECT jsonb_object_keys(p_corpo) LOOP
    IF NOT k = ANY (v_campos) THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', k)); END IF;
  END LOOP;
  FOREACH k IN ARRAY v_campos LOOP
    IF NOT p_corpo ? k THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', k)); END IF;
  END LOOP;
  IF jsonb_typeof(p_corpo->'tipo') <> 'string' THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "tipo"}'); END IF;
  IF p_corpo->>'tipo' <> 'pessoa.saiu' THEN RETURN jsonb_build_object('codigo', 403, 'corpo', '{"erro": "tipo_nao_permitido"}'::jsonb); END IF;
  IF p_corpo->'versao' <> '1'::jsonb THEN RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "versao"}'); END IF;
  IF jsonb_typeof(p_corpo->'evento_id') <> 'string' OR p_corpo->>'evento_id' !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "evento_id"}');
  END IF;
  IF jsonb_typeof(p_corpo->'ocorrido_em') <> 'string' OR p_corpo->>'ocorrido_em' !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
  END IF;
  BEGIN
    PERFORM (p_corpo->>'ocorrido_em')::timestamptz;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ocorrido_em"}');
  END;
  v_ref := btrim(p_corpo->>'ref_externa');
  IF jsonb_typeof(p_corpo->'ref_externa') <> 'string' OR btrim(v_ref) = '' OR length(v_ref) > 100 THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ref_externa"}');
  END IF;
  IF jsonb_typeof(p_corpo->'pessoa') <> 'object' OR (SELECT count(*) FROM jsonb_object_keys(p_corpo->'pessoa')) <> 1
     OR jsonb_typeof(p_corpo->'pessoa'->'telefone_hmac') IS DISTINCT FROM 'string' OR p_corpo#>>'{pessoa,telefone_hmac}' !~ '^[0-9a-f]{64}$' THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "pessoa"}');
  END IF;
  v_motivo := p_corpo#>>'{dados,motivo}';
  IF jsonb_typeof(p_corpo->'dados') <> 'object' OR (SELECT count(*) FROM jsonb_object_keys(p_corpo->'dados')) <> 1
     OR jsonb_typeof(p_corpo->'dados'->'motivo') IS DISTINCT FROM 'string' OR v_motivo NOT IN ('pare', 'esquecer') THEN
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "dados"}');
  END IF;

  -- O repetido: o mesmo conteúdo é ignorado (200); outro conteúdo com o mesmo evento_id é recusado (409).
  v_conteudo := encode(sha256(convert_to(p_corpo::text, 'UTF8')), 'hex');
  PERFORM pg_advisory_xact_lock(hashtext('maria_saiu:' || (p_corpo->>'evento_id')));
  SELECT conteudo INTO v_antes FROM maria_saiu_recebidos WHERE evento_id = (p_corpo->>'evento_id')::uuid;
  IF FOUND THEN
    IF v_antes = v_conteudo THEN
      RETURN jsonb_build_object('codigo', 200, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', true));
    END IF;
    RETURN jsonb_build_object('codigo', 409, 'corpo', '{"erro": "evento_id_repetido"}'::jsonb);
  END IF;

  -- Achar a pessoa pelo código. O HMAC do telefone usa a chave da Maria, que a RXSync não tem: não serve para achar a
  -- pessoa e não é guardado (só entra no resumo do conteúdo). O código que a RXSync não conhece recebe 202 e nada muda.
  v_tel := rx_maria_ref_telefone(v_ref);
  INSERT INTO maria_saiu_recebidos (evento_id, conteudo, ref_externa, motivo, achou)
  VALUES ((p_corpo->>'evento_id')::uuid, v_conteudo, v_ref, v_motivo, v_tel IS NOT NULL);
  IF v_tel IS NOT NULL THEN
    INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('ref', v_ref, v_motivo) ON CONFLICT (tipo, valor) DO NOTHING;
    v_tel_sha := rx_maria_telefone_sha(v_tel);
    IF v_tel_sha IS NOT NULL THEN
      INSERT INTO maria_bloqueados (tipo, valor, motivo) VALUES ('telefone', v_tel_sha, v_motivo) ON CONFLICT (tipo, valor) DO NOTHING;
    END IF;
    -- O que ainda ia à Maria sobre essa pessoa sai da fila, no estado próprio "saiu" (sem aviso: não é falha), e o
    -- pedido do chat dela não vira o alerta "a Maria não recebeu" (a rx_chat_atrasados pula quem já tem a marca).
    UPDATE chat_pedidos h SET atraso_avisado_em = now() WHERE h.codigo = v_ref AND h.atraso_avisado_em IS NULL;
    -- sql/250 (DEC-448): o mesmo número com ou sem o 9 é a mesma pessoa.
    UPDATE maria_saida s SET estado = 'saiu', corpo = NULL, fim_em = now()
     WHERE s.estado = 'pendente'
       AND (s.ref_externa = v_ref OR rx_maria_telefone_sha(s.corpo #>> '{pessoa,telefone}') = ANY (SELECT rx_maria_telefone_sha(f) FROM unnest(rx_maria_telefone_formas(v_tel)) f));
  END IF;
  DELETE FROM maria_saiu_recebidos WHERE recebido_em < now() - interval '90 days';
  RETURN jsonb_build_object('codigo', 202, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', false));
END $$;
