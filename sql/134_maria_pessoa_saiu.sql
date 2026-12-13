SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/134 · A pessoa que saiu da Maria (DEC-278; o contrato do pessoa.saiu na seção 3.16 do docs/fluxo/negocios.md do
-- marialuisa-sistema, DEC-279 de lá; ADR 0014 do saas-standards).
-- O que é: quando alguém responde "pare" à Maria (a agente que atende pela RXSync) ou o Jean manda ela esquecer a
-- pessoa, a Maria avisa a RXSync pelo webhook /webhook/maria/saida do workflow 46. Aqui ficam:
--   1) maria_saiu_recebidos: os avisos recebidos (só o evento_id, o resumo do conteúdo, o código e o motivo), para o
--      repetido ser ignorado e o mesmo evento_id com outro conteúdo ser recusado (409); saem em 90 dias;
--   2) maria_bloqueados: de quem a RXSync não manda mais nada à Maria (o código e o resumo SHA-256 do telefone, nunca o
--      telefone), para sempre; o cadastro não é apagado;
--   3) o gatilho maria_saida_bloqueado: o aviso de quem saiu não entra mais na fila maria_saida (vale para os tipos de
--      hoje e para os do PR 17);
--   4) rx_maria_pessoa_saiu(chave, corpo): confere a chave (pelo SHA-256), os campos (exatamente os do contrato), o
--      limite (60 por minuto) e o repetido, acha a pessoa pelo código (cadastro, mini teste, pedido de demonstração ou
--      pedido do chat), bloqueia o código e o telefone e tira da fila o que ainda ia a ela; devolve o código HTTP e o
--      corpo da resposta;
--   5) rx_maria_saida_chave_nova(): gera a chave da Maria para a RXSync, guarda só o SHA-256 e devolve o valor uma vez,
--      para o Jean colar na credencial do n8n da Maria.
-- Quem usa: o 46 (Site - Pessoa que saiu da Maria) chama a rx_maria_pessoa_saiu; o Jean roda a rx_maria_saida_chave_nova
-- no terminal do Postgres quando for ligar.
-- NASCE DESLIGADO: sem o SHA-256 da chave na config_segredos (maria_saida_chave_sha256), o webhook responde 503 a tudo
-- e a Maria tenta de novo depois. Para desligar de novo: apagar essa linha.
-- Pode rodar de novo: sim.
-- =====================================================================================================================

-- ============================================================ 1) os avisos recebidos
CREATE TABLE IF NOT EXISTS maria_saiu_recebidos (
  evento_id   uuid        PRIMARY KEY,
  conteudo    text        NOT NULL,
  ref_externa text        NOT NULL,
  motivo      text        NOT NULL,
  achou       boolean     NOT NULL DEFAULT false,
  recebido_em timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE maria_saiu_recebidos IS 'Os avisos pessoa.saiu recebidos da Maria (sql/134, DEC-278): o repetido é ignorado e o mesmo evento_id com outro conteúdo é recusado. Saem em 90 dias.';
COMMENT ON COLUMN maria_saiu_recebidos.evento_id IS 'O evento_id que a Maria mandou (o mesmo em todo reenvio).';
COMMENT ON COLUMN maria_saiu_recebidos.conteudo IS 'O SHA-256 do corpo recebido, para conferir se o reenvio é o mesmo; o corpo e o HMAC do telefone não são guardados.';
COMMENT ON COLUMN maria_saiu_recebidos.ref_externa IS 'O código que a RXSync mandou à Maria (CLI-NNN, o número do mini teste ou do pedido de demonstração, ou CHAT-NNN).';
COMMENT ON COLUMN maria_saiu_recebidos.motivo IS 'pare (a pessoa pediu para sair) ou esquecer (o Jean mandou esquecer).';
COMMENT ON COLUMN maria_saiu_recebidos.achou IS 'Se o código era de alguém que a RXSync conhece (o que não conhece recebe 202 e nada muda).';
COMMENT ON COLUMN maria_saiu_recebidos.recebido_em IS 'Quando chegou (a contagem dos 60 por minuto e a limpeza dos 90 dias).';
CREATE INDEX IF NOT EXISTS maria_saiu_recebidos_em_ix ON maria_saiu_recebidos (recebido_em);

-- ============================================================ 2) quem saiu
CREATE TABLE IF NOT EXISTS maria_bloqueados (
  tipo      text        NOT NULL,
  valor     text        NOT NULL,
  motivo    text        NOT NULL,
  desde     timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (tipo, valor)
);
DO $$ BEGIN
  ALTER TABLE maria_bloqueados ADD CONSTRAINT maria_bloqueados_tipo_ck CHECK (tipo IN ('ref', 'telefone'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
COMMENT ON TABLE maria_bloqueados IS 'De quem a RXSync não manda mais nada à Maria, para sempre (sql/134, DEC-278): o "pare" ou o "esquecer" que a Maria avisou. O cadastro fica.';
COMMENT ON COLUMN maria_bloqueados.tipo IS 'ref (o código: CLI-NNN, mini teste, pedido de demonstração ou CHAT-NNN) ou telefone (o código do telefone com o 55: um HMAC com o segredo do banco, que não se lê de volta sem ele).';
COMMENT ON COLUMN maria_bloqueados.valor IS 'O código, ou o código do telefone (HMAC-SHA256 com o segredo maria_bloqueio_segredo) só com dígitos e com o 55 na frente.';
COMMENT ON COLUMN maria_bloqueados.motivo IS 'pare ou esquecer (o primeiro que chegou).';
COMMENT ON COLUMN maria_bloqueados.desde IS 'Quando a RXSync parou de mandar à Maria.';

-- O segredo do código do telefone: gerado aqui, uma vez, e só no banco (nunca sai dele nem vai ao repositório). Sem ele,
-- o código não se desfaz por tentativa (os números possíveis são poucos para um resumo sem segredo).
INSERT INTO config_segredos (nome, valor) VALUES ('maria_bloqueio_segredo', encode(gen_random_bytes(32), 'hex'))
ON CONFLICT (nome) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_maria_telefone_sha(p text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN length(t) >= 12 THEN encode(hmac(convert_to(t, 'UTF8'), convert_to(s.valor, 'UTF8'), 'sha256'), 'hex') END
    FROM (SELECT rx_maria_telefone(p) AS t) x,
         (SELECT valor FROM config_segredos WHERE nome = 'maria_bloqueio_segredo') s
$$;
COMMENT ON FUNCTION rx_maria_telefone_sha(text) IS 'O código do telefone (HMAC-SHA256 com o segredo maria_bloqueio_segredo da config_segredos) só com dígitos e com o 55; nulo com menos de 12 dígitos (sql/134, DEC-278).';

CREATE OR REPLACE FUNCTION rx_maria_bloqueado(p_ref text, p_telefone text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM maria_bloqueados b
                  WHERE (b.tipo = 'ref' AND b.valor = btrim(COALESCE(p_ref, '')))
                     OR (b.tipo = 'telefone' AND b.valor = rx_maria_telefone_sha(p_telefone)))
$$;

-- ============================================================ 3) o aviso de quem saiu não entra mais na fila
-- O estado próprio "saiu" na fila: o que ia à Maria sobre quem pediu para parar (não é falha nem desistência).
ALTER TABLE maria_saida DROP CONSTRAINT IF EXISTS maria_saida_estado_ck;
ALTER TABLE maria_saida ADD CONSTRAINT maria_saida_estado_ck CHECK (estado IN ('pendente', 'entregue', 'erro', 'desistiu', 'saiu'));
COMMENT ON COLUMN maria_saida.estado IS 'pendente, entregue (2xx), erro (400, 401, 403 ou 409: não adianta tentar de novo), desistiu (7 dias sem entregar) ou saiu (a pessoa pediu à Maria para parar antes da entrega, sql/134).';

CREATE OR REPLACE FUNCTION rx_maria_saida_gatilho_bloqueado() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF rx_maria_bloqueado(NEW.ref_externa, NEW.corpo #>> '{pessoa,telefone}') THEN RETURN NULL; END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS maria_saida_bloqueado ON maria_saida;
CREATE TRIGGER maria_saida_bloqueado BEFORE INSERT ON maria_saida
  FOR EACH ROW EXECUTE FUNCTION rx_maria_saida_gatilho_bloqueado();

-- ============================================================ 4) o webhook: conferir, achar e bloquear
-- O telefone de quem tem o código (o mesmo de onde a rx_maria_evento tirou o aviso).
CREATE OR REPLACE FUNCTION rx_maria_ref_telefone(p_ref text) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE v text;
BEGIN
  SELECT c.telefone INTO v FROM cadastro c WHERE c.cliente_id = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  SELECT h.telefone INTO v FROM chat_pedidos h WHERE h.codigo = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  IF p_ref ~ '^\d{1,18}$' THEN
    SELECT d.telefone INTO v FROM pedidos_demonstracao d WHERE d.id::text = p_ref;
    IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  END IF;
  SELECT m.telefone INTO v FROM mini_teste m WHERE m.id::text = p_ref;
  IF FOUND THEN RETURN COALESCE(v, ''); END IF;
  RETURN NULL;
END $$;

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
    UPDATE maria_saida s SET estado = 'saiu', corpo = NULL, fim_em = now()
     WHERE s.estado = 'pendente'
       AND (s.ref_externa = v_ref OR (v_tel_sha IS NOT NULL AND rx_maria_telefone_sha(s.corpo #>> '{pessoa,telefone}') = v_tel_sha));
  END IF;
  DELETE FROM maria_saiu_recebidos WHERE recebido_em < now() - interval '90 days';
  RETURN jsonb_build_object('codigo', 202, 'corpo', jsonb_build_object('recebido', true, 'evento_id', p_corpo->>'evento_id', 'duplicado', false));
END $$;

-- ============================================================ 5) a chave da Maria para a RXSync
-- O Jean roda no terminal do Postgres quando for ligar: SELECT rx_maria_saida_chave_nova();
-- Devolve a chave uma vez (64 letras), para colar na credencial do n8n da Maria; aqui fica só o SHA-256. Rodar de novo
-- troca a chave (a antiga para de valer na hora).
CREATE OR REPLACE FUNCTION rx_maria_saida_chave_nova() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := encode(gen_random_bytes(32), 'hex');
BEGIN
  INSERT INTO config_segredos (nome, valor) VALUES ('maria_saida_chave_sha256', encode(sha256(convert_to(v, 'UTF8')), 'hex'))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;
  RETURN v;
END $$;
