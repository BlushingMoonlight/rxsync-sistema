SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/228 · As travas do limite da consulta do estado pela Maria (DEC-415; o sql/225, DEC-410).
-- O que é: a rx_maria_estado_pedido (a entrada do workflow 49) contava o limite (60 por minuto; a mesma clínica ou o
--   mesmo lead, 1 a cada 10 segundos) e gravava o registro sem trava: duas chamadas ao mesmo tempo liam a mesma conta e
--   passavam juntas (a 60ª e a 61ª, ou duas do mesmo código em 10 segundos). Agora, depois de conferir a chave, a função
--   pega a trava do limite geral (pg_advisory_xact_lock) e, depois de ler o código, a trava do código, sempre nessa
--   ordem; as duas ficam até o fim da transação, quando o registro já está gravado. A chamada de fora (chave errada,
--   desligado) não pega trava nenhuma. O contrato não muda: os mesmos códigos (200, 400, 401, 404, 429, 503), o mesmo
--   corpo e a mesma ordem das conferências; o workflow 49 não muda.
-- Quem usa: o workflow 49 (Site - Estado para a Maria), pela mesma chamada.
-- Pode rodar de novo: sim (CREATE OR REPLACE; o REVOKE de novo). Não apaga dado.
-- =====================================================================================================================
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION rx_maria_estado_pedido(p_chave text, p_corpo jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_sha text; v_tipo text; v_ref text; k text; r jsonb; v_cod int;
  r_campo constant jsonb := '{"erro": "campo"}';
BEGIN
  -- Desligado: a chave de ligar vazia, sem o SHA-256 da chave de leitura, ou ele igual ao da escrita (as duas têm de ser
  -- diferentes, Q-API-2). A Maria tenta de novo depois.
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_estado_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$'
     OR v_sha = COALESCE((SELECT valor FROM config_segredos WHERE nome = 'maria_saida_chave_sha256'), '')
     OR COALESCE((SELECT upper(btrim(valor)) FROM central_config WHERE chave = 'maria_estado'), '') <> 'SIM' THEN
    RETURN jsonb_build_object('codigo', 503, 'corpo', '{"erro": "desligado"}'::jsonb);
  END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN
    RETURN jsonb_build_object('codigo', 401, 'corpo', '{"erro": "chave"}'::jsonb);
  END IF;
  -- sql/228 (DEC-415): a trava do limite geral. Daqui até o fim da transação (o registro gravado), uma chamada de cada
  -- vez: duas chamadas ao mesmo tempo não contam as 59 juntas e passam as duas (a conta e a gravação ficam juntas).
  -- A trava sai sozinha no fim da transação (pg_advisory_xact_lock), também no erro.
  PERFORM pg_advisory_xact_lock(hashtext('rx_maria_estado|limite'));
  -- O limite da chave: 60 por minuto.
  IF (SELECT count(*) FROM maria_estado_registro WHERE chamado_em > now() - interval '1 minute') >= 60 THEN
    INSERT INTO maria_estado_registro (resultado) VALUES (429);
    RETURN jsonb_build_object('codigo', 429, 'corpo', '{"erro": "limite", "tente_depois_s": 60}'::jsonb);
  END IF;
  -- O corpo: até 2 KB, só "tipo" e "ref" (a marca vem da chave: "marca" no corpo é recusada, trava 71 da Maria).
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 2048 THEN
    INSERT INTO maria_estado_registro (resultado) VALUES (400);
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "corpo"}');
  END IF;
  FOR k IN SELECT jsonb_object_keys(p_corpo) ORDER BY 1 LOOP
    IF k NOT IN ('tipo', 'ref') THEN
      INSERT INTO maria_estado_registro (resultado) VALUES (400);
      RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || jsonb_build_object('campo', left(k, 40)));
    END IF;
  END LOOP;
  IF jsonb_typeof(p_corpo->'tipo') IS DISTINCT FROM 'string' OR p_corpo->>'tipo' NOT IN ('clinica', 'lead') THEN
    INSERT INTO maria_estado_registro (resultado) VALUES (400);
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "tipo"}');
  END IF;
  v_tipo := p_corpo->>'tipo';
  v_ref := btrim(COALESCE(p_corpo->>'ref', ''));
  IF jsonb_typeof(p_corpo->'ref') IS DISTINCT FROM 'string' OR v_ref = '' OR length(v_ref) > 100 THEN
    INSERT INTO maria_estado_registro (tipo, resultado) VALUES (v_tipo, 400);
    RETURN jsonb_build_object('codigo', 400, 'corpo', r_campo || '{"campo": "ref"}');
  END IF;
  -- sql/228 (DEC-415): a trava do código, sempre depois da do limite geral (a mesma ordem em toda chamada: nunca uma
  -- espera a outra em círculo). Hoje a do limite geral já põe as chamadas em fila; esta garante a regra do código
  -- mesmo se a outra mudar.
  PERFORM pg_advisory_xact_lock(hashtext('rx_maria_estado|ref|' || v_ref));
  -- A mesma clínica ou o mesmo lead: 1 a cada 10 segundos.
  IF EXISTS (SELECT 1 FROM maria_estado_registro WHERE ref_externa = v_ref AND chamado_em > now() - interval '10 seconds') THEN
    INSERT INTO maria_estado_registro (tipo, ref_externa, resultado) VALUES (v_tipo, v_ref, 429);
    RETURN jsonb_build_object('codigo', 429, 'corpo', '{"erro": "limite", "tente_depois_s": 10}'::jsonb);
  END IF;
  r := rx_maria_estado(v_tipo, v_ref);
  -- 404 igual para "não existe" e "não é seu" (Q-API-4). A resposta nunca passa de 1 KB.
  v_cod := CASE WHEN r IS NULL THEN 404 WHEN octet_length(r::text) > 1024 THEN 503 ELSE 200 END;
  INSERT INTO maria_estado_registro (tipo, ref_externa, resultado) VALUES (v_tipo, v_ref, v_cod);
  RETURN jsonb_build_object('codigo', v_cod, 'corpo', CASE v_cod WHEN 200 THEN r WHEN 404 THEN '{"erro": "desconhecido"}'::jsonb
                                                                 ELSE '{"erro": "indisponivel"}'::jsonb END);
END $$;
COMMENT ON FUNCTION rx_maria_estado_pedido(text, jsonb) IS 'A entrada da consulta do estado pela Maria (sql/225, DEC-410; as travas, sql/228, DEC-415): confere a ligação (maria_estado), a chave de leitura (só o SHA-256), o limite (60 por minuto; 1 por código a cada 10 segundos; a conta e a gravação do registro sob a trava do limite geral e a do código, uma chamada de cada vez) e o corpo (só tipo e ref), chama a rx_maria_estado e registra a chamada (sem a resposta). Devolve o código HTTP e o corpo. O workflow 49 chama.';
REVOKE EXECUTE ON FUNCTION rx_maria_estado_pedido(text, jsonb) FROM PUBLIC;
