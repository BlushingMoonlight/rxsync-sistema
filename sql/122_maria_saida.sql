SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/122 · A saída para a Maria (DEC-260; o passo 12 do docs/planos/maria-funcionaria.md do marialuisa-sistema,
-- seções 8.3 a 8.6; ADR 0014 do saas-standards).
-- O que é: a fila maria_saida, onde o site grava o aviso à Maria (a agente que atende pela RXSync) na mesma transação
-- em que grava o próprio dado, e de onde o workflow 44 ("Site - Avisar a Maria") manda e reenvia.
-- Quem usa: os gatilhos do cadastro (o 20), do mini_teste (o 40) e do pedidos_demonstracao (o 41) gravam; o 44 lê e
-- grava o resultado.
-- O PR 12 DO PLANO LIGA: a chave maria_eventos da central_config (a lista dos tipos que entram na fila) nasce com os
-- 4 tipos (a ficha iniciada e concluída, o mini teste e o pedido de demonstração), porque as entradas do lado da Maria
-- ligam no mesmo par (marialuisa-sistema, DEC-281). Nada sai enquanto a URL e a chave da Maria não estiverem na
-- config_segredos (o Jean cola no terminal do Postgres, J-87; nunca no repositório). Pode rodar de novo: sim (a lista
-- só é preenchida se estiver vazia).
-- =====================================================================================================================

-- ============================================================ 1) a fila
CREATE TABLE IF NOT EXISTS maria_saida (
  evento_id     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tipo          text NOT NULL,
  ref_externa   text NOT NULL DEFAULT '',
  corpo         jsonb,
  tentativas    integer NOT NULL DEFAULT 0,
  proxima_em    timestamptz NOT NULL DEFAULT now(),
  estado        text NOT NULL DEFAULT 'pendente',
  criado_em     timestamptz NOT NULL DEFAULT now(),
  fim_em        timestamptz,
  ultimo_codigo integer
);
DO $$ BEGIN
  ALTER TABLE maria_saida ADD CONSTRAINT maria_saida_estado_ck CHECK (estado IN ('pendente', 'entregue', 'erro', 'desistiu'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
CREATE UNIQUE INDEX IF NOT EXISTS maria_saida_tipo_ref_ux ON maria_saida (tipo, ref_externa);
CREATE INDEX IF NOT EXISTS maria_saida_pendente_ix ON maria_saida (proxima_em) WHERE estado = 'pendente';
COMMENT ON TABLE maria_saida IS 'Os avisos do site à Maria (eventos da seção 8.4 do plano da Maria), com reenvio; o corpo sai assim que termina e a linha, 30 dias depois (sql/122, DEC-260).';
COMMENT ON COLUMN maria_saida.evento_id IS 'O id do evento, gerado aqui e o mesmo em todo reenvio (a Maria ignora o repetido).';
COMMENT ON COLUMN maria_saida.tipo IS 'O tipo do evento: ficha.iniciada, ficha.concluida, mini_teste.concluido ou formulario.enviado.';
COMMENT ON COLUMN maria_saida.ref_externa IS 'O código do lado da RXSync: o cliente_id do cadastro, o id do mini teste ou o do pedido de demonstração. Um evento por tipo e código.';
COMMENT ON COLUMN maria_saida.corpo IS 'O envelope inteiro (seção 8.3), com nome, telefone e e-mail; vira nulo quando o evento é entregue, recusado ou desistido.';
COMMENT ON COLUMN maria_saida.tentativas IS 'Quantas vezes o 44 tentou mandar.';
COMMENT ON COLUMN maria_saida.proxima_em IS 'Quando o 44 tenta de novo (espera dobrada: 1, 2, 4, 8 minutos... até 24 horas).';
COMMENT ON COLUMN maria_saida.estado IS 'pendente, entregue (2xx), erro (400, 401, 403 ou 409: não adianta tentar de novo) ou desistiu (7 dias sem entregar).';
COMMENT ON COLUMN maria_saida.criado_em IS 'Quando o site gravou o evento.';
COMMENT ON COLUMN maria_saida.fim_em IS 'Quando saiu de pendente; a linha é apagada 30 dias depois.';
COMMENT ON COLUMN maria_saida.ultimo_codigo IS 'O último código HTTP da Maria (0 = sem resposta).';

-- ============================================================ 2) a lista dos tipos ligados (vazia = desligado)
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('maria_eventos', 'ficha.iniciada,ficha.concluida,mini_teste.concluido,formulario.enviado', 'Os tipos de aviso à Maria que o site grava na fila, separados por vírgula (ficha.iniciada, ficha.concluida, mini_teste.concluido, formulario.enviado). Vazio = nada entra na fila. Muda por SQL num PR, na ordem do plano da Maria (sql/122, DEC-260)', 2, true)
ON CONFLICT (chave) DO NOTHING;
-- O PR 12 liga os 4 tipos (DEC-260); quem já tinha a chave vazia passa a tê-los, e uma lista já mexida fica como está.
UPDATE central_config SET valor = 'ficha.iniciada,ficha.concluida,mini_teste.concluido,formulario.enviado' WHERE chave = 'maria_eventos' AND btrim(COALESCE(valor, '')) = '';

-- ============================================================ 3) montar e gravar um evento
-- O telefone vai só com dígitos e com o 55 na frente; o texto do aceite, pela versão; o nome da pessoa, o e-mail e o
-- telefone vão à Maria (ela é quem fala com a pessoa), nunca ao Google nem aos avisos internos.
CREATE OR REPLACE FUNCTION rx_maria_telefone(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN length(d) IN (10, 11) THEN '55' || d ELSE d END FROM (SELECT regexp_replace(COALESCE(p, ''), '\D', '', 'g') AS d) x
$$;
COMMENT ON FUNCTION rx_maria_telefone(text) IS 'Telefone só com dígitos e com o 55 na frente, para o envelope da Maria (sql/122).';

CREATE OR REPLACE FUNCTION rx_maria_evento(p_tipo text, p_ref text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_ligados text[]; v_corpo jsonb; v_id uuid := gen_random_uuid(); c record; m record; d record; v_agora text;
  v_texto_versao constant text := '2026-12-v1';
BEGIN
  SELECT string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',') INTO v_ligados FROM central_config WHERE chave = 'maria_eventos';
  IF v_ligados IS NULL OR NOT (p_tipo = ANY (v_ligados)) THEN RETURN NULL; END IF;
  v_agora := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00';
  IF p_tipo IN ('ficha.iniciada', 'ficha.concluida') THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = p_ref;
    IF NOT FOUND OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(c.representante_nome, '')), ''), 'telefone', NULLIF(rx_maria_telefone(c.telefone), ''),
                                   'email', NULLIF(lower(btrim(COALESCE(c.email, ''))), '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(COALESCE(NULLIF(c._nome_fantasia, ''), NULLIF(c.razao_social, ''), '')), '')),
      'origem', jsonb_build_object('canal', 'ficha', 'pagina', '/contratar.html', 'referrer', NULLIF(btrim(COALESCE(c._origem, '')), ''),
                                   'utm_source', NULLIF(c.utm_source, ''), 'utm_medium', NULLIF(c.utm_medium, ''), 'utm_campaign', NULLIF(c.utm_campaign, '')),
      'consentimento', jsonb_build_object('whatsapp', COALESCE(c.aceite_whatsapp, '') = 'SIM', 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN COALESCE(c.aceite_whatsapp, '') = 'SIM' AND COALESCE(c.aceite_whatsapp_em, '') <> ''
                                                             THEN replace(c.aceite_whatsapp_em, ' ', 'T') || '-03:00' END),
      'dados', CASE WHEN p_tipo = 'ficha.iniciada' THEN jsonb_build_object('plano', c.plano, 'ciclo', NULLIF(c._ciclo, ''))
                    ELSE jsonb_build_object('plano', c.plano, 'status', c.status) END);
  ELSIF p_tipo = 'mini_teste.concluido' THEN
    SELECT * INTO m FROM mini_teste WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULL, 'telefone', NULLIF(rx_maria_telefone(m.telefone), ''), 'email', NULL),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(m.clinica), '')),
      'origem', jsonb_build_object('canal', 'mini_teste', 'pagina', NULLIF(left(COALESCE(m.origem, ''), 300), ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', m.aceite_whatsapp, 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN m.aceite_whatsapp THEN to_char(m.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      'dados', jsonb_build_object('especialidade', m.especialidade, 'profissionais', m.profissionais));
  ELSIF p_tipo = 'formulario.enviado' THEN
    SELECT * INTO d FROM pedidos_demonstracao WHERE id::text = p_ref;
    IF NOT FOUND THEN RETURN NULL; END IF;
    v_corpo := jsonb_build_object(
      'pessoa', jsonb_build_object('nome', NULLIF(btrim(d.nome), ''), 'telefone', NULLIF(rx_maria_telefone(d.telefone), ''), 'email', NULLIF(d.email, '')),
      'empresa', jsonb_build_object('nome', NULLIF(btrim(d.clinica), '')),
      'origem', jsonb_build_object('canal', 'demonstracao', 'pagina', NULLIF(d.origem, ''), 'referrer', NULL,
                                   'utm_source', NULL, 'utm_medium', NULL, 'utm_campaign', NULL),
      'consentimento', jsonb_build_object('whatsapp', d.aceite_whatsapp, 'texto_versao', v_texto_versao,
                                          'marcado_em', CASE WHEN d.aceite_whatsapp THEN to_char(d.aceite_whatsapp_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00' END),
      'dados', jsonb_build_object('formulario', 'demonstracao', 'assunto', NULLIF(d.plano_interesse, ''), 'cidade', NULL, 'uf', NULL,
                                  'mensagem', CASE WHEN COALESCE(d.sistema_atual, '') <> '' THEN 'Sistema de agenda ou de gestão: ' || d.sistema_atual END));
  ELSE
    RETURN NULL;
  END IF;
  v_corpo := jsonb_build_object('versao', 1, 'evento_id', v_id, 'tipo', p_tipo, 'ocorrido_em', v_agora, 'ref_externa', p_ref) || v_corpo;
  INSERT INTO maria_saida (evento_id, tipo, ref_externa, corpo) VALUES (v_id, p_tipo, p_ref, v_corpo)
  ON CONFLICT (tipo, ref_externa) DO NOTHING;
  RETURN CASE WHEN FOUND THEN v_id END;
EXCEPTION WHEN OTHERS THEN
  -- O aviso à Maria nunca derruba o cadastro, o teste nem o pedido: falhou, fica só o aviso no registro do Postgres.
  RAISE WARNING 'rx_maria_evento(%): %', p_tipo, SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_evento(text, text) IS 'Grava na maria_saida o evento do tipo para o código, se o tipo estiver ligado na maria_eventos; um por tipo e código; nunca dá erro (sql/122, DEC-260).';

-- ============================================================ 4) os gatilhos (o 20, o 40 e o 41 gravam; o aviso vai junto)
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cadastro() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' AND btrim(COALESCE(NEW.status, '')) = 'Lead sem aceite' THEN
    PERFORM rx_maria_evento('ficha.iniciada', NEW.cliente_id);
  END IF;
  IF btrim(COALESCE(NEW.data_aceite, '')) <> '' AND (TG_OP = 'INSERT' OR btrim(COALESCE(OLD.data_aceite, '')) = '') THEN
    PERFORM rx_maria_evento('ficha.concluida', NEW.cliente_id);
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_gatilho_cadastro() IS 'O lead novo (passo do contato) vira ficha.iniciada; o aceite dos Termos, ficha.concluida (sql/122).';
DROP TRIGGER IF EXISTS rx_maria_cadastro ON cadastro;
CREATE TRIGGER rx_maria_cadastro AFTER INSERT OR UPDATE OF data_aceite ON cadastro
  FOR EACH ROW EXECUTE FUNCTION rx_maria_gatilho_cadastro();

CREATE OR REPLACE FUNCTION rx_maria_gatilho_mini_teste() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  -- O teste acaba na 5ª mensagem; o que acaba pelo tempo (6 horas) entra pela rx_maria_saida_lote.
  IF NEW.n_msgs >= 5 AND COALESCE(OLD.n_msgs, 0) < 5 THEN
    PERFORM rx_maria_evento('mini_teste.concluido', NEW.id::text);
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_gatilho_mini_teste() IS 'O mini teste que chega à 5ª mensagem vira mini_teste.concluido (sql/122).';
DROP TRIGGER IF EXISTS rx_maria_mini_teste ON mini_teste;
CREATE TRIGGER rx_maria_mini_teste AFTER UPDATE OF n_msgs ON mini_teste
  FOR EACH ROW EXECUTE FUNCTION rx_maria_gatilho_mini_teste();

CREATE OR REPLACE FUNCTION rx_maria_gatilho_pedido() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM rx_maria_evento('formulario.enviado', NEW.id::text);
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_maria_gatilho_pedido() IS 'O pedido de demonstração vira formulario.enviado (sql/122).';
DROP TRIGGER IF EXISTS rx_maria_pedido ON pedidos_demonstracao;
CREATE TRIGGER rx_maria_pedido AFTER INSERT ON pedidos_demonstracao
  FOR EACH ROW EXECUTE FUNCTION rx_maria_gatilho_pedido();

-- ============================================================ 5) o 44: o que mandar agora
-- Devolve só o que está na hora e só se a URL e a chave da Maria estiverem na config_segredos. Cada linha devolvida
-- fica 5 minutos reservada (duas rodadas juntas não mandam o mesmo evento duas vezes). Também: o mini teste que acabou
-- pelo tempo (6 a 12 horas atrás) entra na fila; sem a chave, o que passou de 7 dias desiste sem aviso; e a linha
-- terminada há 30 dias sai.
CREATE OR REPLACE FUNCTION rx_maria_saida_lote(p_limite integer DEFAULT 20)
RETURNS TABLE (evento_id uuid, tipo text, url text, chave text, corpo jsonb) LANGUAGE plpgsql AS $$
DECLARE v_url text; v_chave text; r record;
BEGIN
  FOR r IN SELECT t.id FROM mini_teste t
            WHERE t.n_msgs BETWEEN 1 AND 4 AND t.criado_em < now() - interval '6 hours' AND t.criado_em > now() - interval '12 hours'
              AND NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.tipo = 'mini_teste.concluido' AND s.ref_externa = t.id::text)
  LOOP
    PERFORM rx_maria_evento('mini_teste.concluido', r.id::text);
  END LOOP;
  DELETE FROM maria_saida s WHERE s.estado <> 'pendente' AND s.fim_em < now() - interval '30 days';
  SELECT valor INTO v_url FROM config_segredos WHERE nome = 'maria_url';
  SELECT valor INTO v_chave FROM config_segredos WHERE nome = 'maria_eventos_chave';
  IF COALESCE(btrim(v_url), '') !~ '^https://' OR length(COALESCE(v_chave, '')) < 32 THEN
    -- Desligado: o que passou de 7 dias desiste aqui, sem aviso (nada foi tentado). Com a chave, o vencido vai a uma
    -- última tentativa, e o rx_maria_saida_resultado decide a desistência, que o 44 avisa.
    UPDATE maria_saida s SET estado = 'desistiu', corpo = NULL, fim_em = now()
     WHERE s.estado = 'pendente' AND s.criado_em < now() - interval '7 days';
    RETURN;
  END IF;
  RETURN QUERY
  WITH escolhidos AS (
    SELECT s.evento_id FROM maria_saida s
     WHERE s.estado = 'pendente' AND s.proxima_em <= now()
     ORDER BY s.criado_em LIMIT GREATEST(1, LEAST(COALESCE(p_limite, 20), 100))
     FOR UPDATE SKIP LOCKED)
  UPDATE maria_saida s SET proxima_em = now() + interval '5 minutes'
    FROM escolhidos e WHERE s.evento_id = e.evento_id
  RETURNING s.evento_id, s.tipo, rtrim(btrim(v_url), '/') || '/webhook/api/v1/eventos', v_chave, s.corpo;
END $$;
COMMENT ON FUNCTION rx_maria_saida_lote(integer) IS 'O 44: os eventos a mandar agora, com a URL e a chave da Maria (da config_segredos); sem elas, nada (sql/122, DEC-260).';

-- ============================================================ 6) o 44: o resultado de cada envio
CREATE OR REPLACE FUNCTION rx_maria_saida_resultado(p_evento uuid, p_codigo integer) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_estado text; v_t integer; v_criado timestamptz;
BEGIN
  SELECT s.tentativas + 1, s.criado_em INTO v_t, v_criado FROM maria_saida s WHERE s.evento_id = p_evento AND s.estado = 'pendente';
  IF NOT FOUND THEN RETURN 'ignorado'; END IF;
  v_estado := CASE WHEN p_codigo BETWEEN 200 AND 299 THEN 'entregue'
                   WHEN p_codigo IN (400, 401, 403, 409) THEN 'erro'
                   WHEN v_criado < now() - interval '7 days' THEN 'desistiu'
                   ELSE 'pendente' END;
  UPDATE maria_saida s SET tentativas = v_t, ultimo_codigo = COALESCE(p_codigo, 0), estado = v_estado,
         corpo = CASE WHEN v_estado = 'pendente' THEN s.corpo END,
         fim_em = CASE WHEN v_estado = 'pendente' THEN NULL ELSE now() END,
         proxima_em = CASE WHEN v_estado = 'pendente' THEN now() + LEAST(interval '1 minute' * power(2, LEAST(v_t - 1, 11)), interval '24 hours') ELSE s.proxima_em END
   WHERE s.evento_id = p_evento;
  RETURN CASE WHEN v_estado = 'pendente' THEN 'reenviar' ELSE v_estado END;
END $$;
COMMENT ON FUNCTION rx_maria_saida_resultado(uuid, integer) IS 'O 44: grava o código da Maria; 2xx = entregue, 400/401/403/409 = erro, o resto tenta de novo com a espera dobrada até 7 dias (sql/122, DEC-260).';
