-- 032_prospeccao_motor.sql
-- O que é: o MOTOR da prospecção ativa (PR 2 de 4; DEC-069 a DEC-080, e DEC-081 e DEC-082 deste PR). Em cima do sql/031:
--   1. Busca no Google Maps (workflow 50): agenda as buscas, controla os créditos do SerpAPI e grava só o mínimo de cada
--      negócio (DEC-077), com filtros, exclusões, pontuação e sem duplicar (place_id e telefone completo, DEC-074).
--   2. Disparo (workflow 51): cada mensagem sai daqui com TODAS as travas (DEC-072) e, na primeira, o sorteio do anúncio
--      entre os anúncios ativos do conjunto (o lead fica preso a ele, DEC-070 e DEC-081). Follow-ups pela mesma fila.
--      Envio pelo token da própria instância (DEC-071); a primeira resposta da Evolution confirma o token.
--   3. Respostas e IA (workflow 52): confere a instância e o segredo, casa a resposta pelo jid e pelo número completo,
--      "SAIR" e "não contatar" permanente (DEC-073), prompt montado aqui e versionado, memória no banco, marcas (DEC-075).
--   4. Medição completa (item E, DEC-076 e DEC-082): funil por lead, foto do dia com detalhamento, relatório com margem de
--      erro e vencedor por conjunto, custos, atribuição, classificação das conversas sem telefone, regras automáticas e
--      prazos de guarda.
--   5. Central: as telas e ações do motor (leads, conversa, buscas, relatório, exportar sem telefone) entram numa função
--      nova (rx_central_prosp_motor); a rx_central_prosp é copiada do sql/031 com o motor ligado e os resultados no início.
-- Quem usa: workflows 50, 51, 52 e 53 (novos, DESLIGADOS), 54 (avisos) e 04 (Central). Nada liga sozinho: as chaves
-- continuam NAO, e o disparo continua recusado sem prosp_politica_v10 e prosp_balanceamento (DEC-072), aqui de novo.
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS, CREATE ... IF NOT EXISTS, CREATE OR REPLACE FUNCTION).

-- ============================================================ colunas e tabela novas

ALTER TABLE prosp_mensagens ADD COLUMN IF NOT EXISTS situacao text NOT NULL DEFAULT 'enviada';   -- pendente (reservada pelo 51/52), enviada, falhou, recebida ou interna (só o consumo da classificação)
ALTER TABLE prosp_mensagens ADD COLUMN IF NOT EXISTS erro text NOT NULL DEFAULT '';               -- motivo curto da falha (sem dado pessoal)
ALTER TABLE prosp_mensagens ADD COLUMN IF NOT EXISTS tipo text NOT NULL DEFAULT 'texto';           -- texto, audio, imagem, documento ou outro
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS busca_id bigint;                                  -- busca que achou o lead
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS anuncio_versao int;                               -- versão do anúncio sorteado (fica presa ao lead)
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS mensagens_enviadas int NOT NULL DEFAULT 0;        -- abordagem + follow-ups que saíram
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS numero_revisar boolean NOT NULL DEFAULT false;    -- telefone de 10 dígitos que pode ser celular antigo (sem o 9)
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS origem_telefone text NOT NULL DEFAULT 'maps';    -- maps ou wame (link wa.me do campo "site" do Maps)
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS ia_pendente_desde timestamptz;                    -- resposta da IA esperando (debounce ou fora do horário)
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS ia_trabalhando_desde timestamptz;                 -- a IA está montando a resposta (evita duas ao mesmo tempo)
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS ia_falhas int NOT NULL DEFAULT 0;                 -- falhas seguidas da OpenAI neste lead
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS saiu_em timestamptz;                              -- funil (E): pediu para sair
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS recusou_em timestamptz;                           -- funil (E): recusou
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS classificado_em timestamptz;                      -- quando a conversa foi classificada (prosp_classificacoes)
ALTER TABLE prosp_conjuntos ADD COLUMN IF NOT EXISTS teto_reduzido int;                            -- teto reduzido por regra automática (NULL = o da configuração)
ALTER TABLE prosp_conjuntos ADD COLUMN IF NOT EXISTS rodada_enviadas int NOT NULL DEFAULT 0;       -- mensagens do lote atual (o lote da configuração de entrega)
ALTER TABLE prosp_numeros ADD COLUMN IF NOT EXISTS proximo_envio_em timestamptz;                   -- pausa sorteada: antes disso nada sai por este número
ALTER TABLE prosp_buscas ADD COLUMN IF NOT EXISTS paginas_feitas int NOT NULL DEFAULT 0;           -- páginas do SerpAPI já trazidas (uma por rodada do 50)
ALTER TABLE prosp_buscas ADD COLUMN IF NOT EXISTS rodando_desde timestamptz;                       -- quando o 50 pegou a página atual
CREATE INDEX IF NOT EXISTS prosp_leads_situacao_idx ON prosp_leads (situacao, conjunto_id);
CREATE INDEX IF NOT EXISTS prosp_mensagens_numero_idx ON prosp_mensagens (numero_id, criada_em) WHERE direcao = 'saiu';
CREATE INDEX IF NOT EXISTS prosp_mensagens_pendente_idx ON prosp_mensagens (situacao) WHERE situacao = 'pendente';

-- Quem já foi abordado (só o resumo HMAC do telefone): a exclusão "abordado por outra campanha nos últimos X dias" vale
-- mesmo depois que o lead é apagado no prazo. 400 dias.
CREATE TABLE IF NOT EXISTS prosp_abordados (
  resumo      text        PRIMARY KEY,                         -- HMAC-SHA256 do telefone (rx_prosp_tel_resumo)
  ultima      date        NOT NULL,                            -- dia da última abordagem
  campanha_id text        NOT NULL DEFAULT ''                  -- campanha da última abordagem (só o código)
);

-- ============================================================ apoio

-- Relógio da prospecção. Na produção é sempre now(): o ajuste rx.agora só existe no banco LOCAL dos cenários, que não
-- podem depender da hora em que rodam (janela de envio, horário da IA).
CREATE OR REPLACE FUNCTION rx_prosp_agora() RETURNS timestamptz LANGUAGE sql STABLE AS $$
  SELECT COALESCE(NULLIF(current_setting('rx.agora', true), '')::timestamptz, now());
$$;
CREATE OR REPLACE FUNCTION rx_prosp_hoje() RETURNS date LANGUAGE sql STABLE AS $$
  SELECT (rx_prosp_agora() AT TIME ZONE 'America/Sao_Paulo')::date;
$$;

-- Modelo da IA: o mesmo do workflow 10 (DEC-075). O verificar.mjs confere que os dois são iguais.
CREATE OR REPLACE FUNCTION rx_prosp_modelo_ia() RETURNS text LANGUAGE sql IMMUTABLE AS $$ SELECT 'gpt-5.6-luna'; $$;

-- Telefone do Maps: número completo (55 + DDD + 9 + 8 dígitos) e a situação: ok; revisar (10 dígitos começando com 6 a 9:
-- celular antigo sem o 9, conferido no WhatsApp antes de enviar); fixo; invalido. Nunca só os últimos dígitos (DEC-074).
CREATE OR REPLACE FUNCTION rx_prosp_tel(p text) RETURNS jsonb LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE d text := regexp_replace(COALESCE(p, ''), '\D', '', 'g');
BEGIN
  IF length(d) IN (12, 13) AND d LIKE '55%' THEN d := substr(d, 3); END IF;
  d := regexp_replace(d, '^0+', '');
  IF length(d) = 11 AND substr(d, 3, 1) = '9' AND substr(d, 1, 1) <> '0' THEN RETURN jsonb_build_object('tel', '55' || d, 'sit', 'ok'); END IF;
  IF length(d) = 10 AND substr(d, 3, 1) IN ('6', '7', '8', '9') THEN RETURN jsonb_build_object('tel', '55' || substr(d, 1, 2) || '9' || substr(d, 3), 'sit', 'revisar'); END IF;
  IF length(d) = 10 THEN RETURN jsonb_build_object('tel', '', 'sit', 'fixo'); END IF;
  RETURN jsonb_build_object('tel', '', 'sit', 'invalido');
END $$;

-- Número completo de um jid do WhatsApp ("554199990000@s.whatsapp.net"): o WhatsApp manda alguns números antigos sem o
-- 9; aqui ele volta (só para casar a resposta quando o jid exato não bate). Grupos e listas não são números.
CREATE OR REPLACE FUNCTION rx_prosp_tel_do_jid(p_jid text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN COALESCE(p_jid, '') !~ '@s\.whatsapp\.net$' THEN ''
              WHEN d ~ '^55\d{10}$' AND substr(d, 5, 1) IN ('6', '7', '8', '9') THEN substr(d, 1, 4) || '9' || substr(d, 5)
              WHEN d ~ '^55\d{11}$' THEN d ELSE '' END
  FROM (SELECT regexp_replace(split_part(COALESCE(p_jid, ''), '@', 1), '\D', '', 'g') AS d) x;
$$;

-- Dia útil da prospecção: segunda a sexta, sem feriado nacional (feriado_nome sem clínica = só os nacionais; os
-- municipais pediriam o código IBGE, que o lead não tem).
CREATE OR REPLACE FUNCTION rx_prosp_dia_util(p date) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT extract(isodow FROM p) BETWEEN 1 AND 5 AND feriado_nome(NULL, p) IS NULL;
$$;

-- O N-ésimo dia útil depois de uma data (follow-up "depois de N dias úteis", tentativa no dia útil seguinte).
CREATE OR REPLACE FUNCTION rx_prosp_somar_dias_uteis(p date, n int) RETURNS date LANGUAGE plpgsql STABLE AS $$
DECLARE d date := p; k int := 0;
BEGIN
  WHILE k < GREATEST(n, 0) LOOP d := d + 1; IF rx_prosp_dia_util(d) THEN k := k + 1; END IF; END LOOP;
  RETURN d;
END $$;

-- Código do lead: PX- + 5 letras e números, sem os que se confundem (como o P-7KQ3 da DEC-016).
CREATE OR REPLACE FUNCTION rx_prosp_codigo_lead() RETURNS text LANGUAGE plpgsql VOLATILE AS $$
DECLARE v text; a text := 'ACDEFGHJKMNPQRTUVWXY3479'; i int;
BEGIN
  LOOP
    v := 'PX-';
    FOR i IN 1..5 LOOP v := v || substr(a, 1 + (get_byte(gen_random_bytes(1), 0) % length(a)), 1); END LOOP;
    EXIT WHEN NOT EXISTS (SELECT 1 FROM prosp_leads WHERE id = v);
  END LOOP;
  RETURN v;
END $$;

-- Telefones que a prospecção nunca aborda, pelo número completo: clínicas clientes (os cinco números do cadastro), quem
-- pediu demonstração ou fez o mini teste (já falou com a RXSync) e o "não contatar" (DEC-073). Devolve o motivo ou NULL.
CREATE OR REPLACE FUNCTION rx_prosp_tel_excluido(p_tel text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN COALESCE(p_tel, '') = '' THEN 'invalido'
    WHEN EXISTS (SELECT 1 FROM prosp_nao_contatar WHERE resumo = rx_prosp_tel_resumo(p_tel)) THEN 'nao_contatar'
    WHEN EXISTS (SELECT 1 FROM cadastro c, unnest(ARRAY[c.telefone, c.numero_whatsapp, c.numero_reserva, c.whatsapp_alerta, c.dono_whatsapp]) t
                  WHERE btrim(COALESCE(t, '')) <> '' AND rx_prosp_tel(t)->>'tel' = p_tel) THEN 'cliente'
    WHEN EXISTS (SELECT 1 FROM pedidos_demonstracao x WHERE COALESCE(x.telefone, '') <> '' AND rx_prosp_tel(x.telefone)->>'tel' = p_tel) THEN 'demonstracao'
    WHEN EXISTS (SELECT 1 FROM mini_teste x WHERE COALESCE(x.telefone, '') <> '' AND rx_prosp_tel(x.telefone)->>'tel' = p_tel) THEN 'demonstracao'
  END;
$$;

-- Soma 1 numa contagem jsonb ({"novos": 3, "fixo": 1}).
CREATE OR REPLACE FUNCTION rx_prosp_mais(c jsonb, k text) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(c, '{}'::jsonb) || jsonb_build_object(k, COALESCE((c->>k)::int, 0) + 1);
$$;

-- Troca {nome}, {cidade}, {bairro}, {nicho} e {marca} (campo vazio some, sem deixar espaço duplo).
CREATE OR REPLACE FUNCTION rx_prosp_preencher(p_texto text, l prosp_leads, p_marca text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT btrim(regexp_replace(replace(replace(replace(replace(replace(COALESCE(p_texto, ''),
    '{nome}', COALESCE(l.nome, '')), '{cidade}', COALESCE(l.cidade, '')), '{bairro}', COALESCE(l.bairro, '')),
    '{nicho}', COALESCE(l.nicho, '')), '{marca}', COALESCE(p_marca, '')), '[ \t]{2,}', ' ', 'g'));
$$;

-- Faixa da nota para o relatório (E).
CREATE OR REPLACE FUNCTION rx_prosp_faixa_nota(p numeric) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p IS NULL THEN 'sem nota' WHEN p >= 4.5 THEN '4,5–5,0' WHEN p >= 4 THEN '4,0–4,4' WHEN p >= 3 THEN '3,0–3,9' ELSE 'abaixo de 3' END;
$$;

-- ============================================================ 1. busca (workflow 50, DEC-077)

-- Agenda as buscas dos conjuntos ativos de campanhas ativas: "uma vez" = a primeira vez que o conjunto roda; "toda
-- semana" = no dia e a partir da hora escolhidos. Uma busca por termo × lugar, sem repetir antes de "não repetir".
CREATE OR REPLACE FUNCTION rx_prosp_buscas_agendar() RETURNS int LANGUAGE plpgsql AS $$
DECLARE j record; cfg jsonb; t text; l text; k int := 0; agora timestamptz := rx_prosp_agora(); v_dia text;
BEGIN
  IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN 0; END IF;
  v_dia := (ARRAY['seg', 'ter', 'qua', 'qui', 'sex', 'sab', 'dom'])[extract(isodow FROM agora AT TIME ZONE 'America/Sao_Paulo')::int];
  FOR j IN SELECT cj.* FROM prosp_conjuntos cj JOIN prosp_campanhas ca ON ca.id = cj.campanha_id
            WHERE cj.situacao = 'ativo' AND ca.situacao = 'ativa' ORDER BY cj.id LOOP
    cfg := rx_prosp_config('conjunto', j.id) -> 'busca';
    CONTINUE WHEN cfg IS NULL;
    IF cfg #>> '{repetir,tipo}' = 'semanal' THEN
      CONTINUE WHEN cfg #>> '{repetir,dia_semana}' <> v_dia OR extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo') < (cfg #>> '{repetir,hora}')::int;
    ELSE
      CONTINUE WHEN EXISTS (SELECT 1 FROM prosp_buscas b WHERE b.conjunto_id = j.id AND b.pedida_por = 'agenda');
    END IF;
    FOR t IN SELECT jsonb_array_elements_text(cfg->'termos') LOOP
      FOR l IN SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_array_length(cfg->'lugares') = 0 THEN '[""]'::jsonb ELSE cfg->'lugares' END) x LOOP
        CONTINUE WHEN EXISTS (SELECT 1 FROM prosp_buscas b WHERE b.conjunto_id = j.id AND b.termo = t AND b.lugar = l
                                AND b.pedida_em > agora - make_interval(days => (cfg->>'nao_repetir_dias')::int));
        INSERT INTO prosp_buscas (conjunto_id, versao, termo, lugar, paginas, pedida_por, pedida_em) VALUES (j.id, j.versao, t, l, (cfg->>'paginas')::int, 'agenda', agora);
        k := k + 1;
      END LOOP;
    END LOOP;
  END LOOP;
  RETURN k;
END $$;

-- Créditos do SerpAPI que a campanha gastou no mês corrente (1 crédito por página).
CREATE OR REPLACE FUNCTION rx_prosp_creditos_mes(p_campanha text) RETURNS int LANGUAGE sql STABLE AS $$
  SELECT COALESCE(sum(b.creditos), 0)::int FROM prosp_buscas b JOIN prosp_conjuntos j ON j.id = b.conjunto_id
   WHERE j.campanha_id = p_campanha AND date_trunc('month', b.pedida_em AT TIME ZONE 'America/Sao_Paulo') = date_trunc('month', rx_prosp_agora() AT TIME ZONE 'America/Sao_Paulo');
$$;

-- Próxima página para o 50 (agenda antes as buscas da semana; uma página por rodada: a página seguinte só é pedida se a anterior veio cheia, e nenhum crédito
-- vai para página vazia). Confere os créditos da busca e do mês da campanha. Devolve {busca_id: NULL} quando não há.
CREATE OR REPLACE FUNCTION rx_prosp_busca_proxima() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE b prosp_buscas; j prosp_conjuntos; cfg jsonb; v_lim int; agora timestamptz := rx_prosp_agora();
BEGIN
  IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN jsonb_build_object('busca_id', NULL); END IF;
  PERFORM rx_prosp_buscas_agendar();
  -- Página que ficou "rodando" mais de 20 minutos (o 50 caiu no meio): a busca termina com o que já trouxe.
  UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora, rodando_desde = NULL
   WHERE situacao = 'rodando' AND rodando_desde < agora - interval '20 minutes';
  SELECT * INTO b FROM prosp_buscas WHERE situacao IN ('pedida', 'rodando') AND rodando_desde IS NULL ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED;
  IF b.id IS NULL THEN RETURN jsonb_build_object('busca_id', NULL); END IF;
  SELECT * INTO j FROM prosp_conjuntos WHERE id = b.conjunto_id;
  cfg := (SELECT config FROM prosp_versoes WHERE tipo = 'conjunto' AND objeto_id = j.id AND versao = b.versao) -> 'busca';
  v_lim := LEAST(b.paginas, (cfg->>'creditos_busca')::int, (rx_prosp_travas()->>'paginas_max')::int);
  IF j.situacao = 'encerrado' OR b.paginas_feitas >= v_lim THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN b.paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora WHERE id = b.id;
    RETURN jsonb_build_object('busca_id', NULL, 'outra', true);
  END IF;
  IF rx_prosp_creditos_mes(j.campanha_id) + 1 > (rx_prosp_config('campanha', j.campanha_id)->>'creditos_mes')::int THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN b.paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora,
      contagens = rx_prosp_mais(contagens, 'sem_creditos') WHERE id = b.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: busca ' || b.id || ' do conjunto ' || j.id || ' parada: a campanha ' || j.campanha_id || ' chegou ao limite de créditos do SerpAPI no mês.');
    RETURN jsonb_build_object('busca_id', NULL);
  END IF;
  UPDATE prosp_buscas SET situacao = 'rodando', rodando_desde = agora WHERE id = b.id;
  RETURN jsonb_build_object('busca_id', b.id, 'pagina', b.paginas_feitas + 1,
    'q', btrim(b.termo || CASE WHEN b.lugar <> '' THEN ' em ' || b.lugar ELSE '' END),
    'start', b.paginas_feitas * 20, 'hl', COALESCE(cfg->>'idioma', 'pt-br'), 'gl', COALESCE(cfg->>'pais', 'br'),
    'll', CASE WHEN COALESCE(cfg->>'coordenadas', '') <> '' THEN '@' || (cfg->>'coordenadas') || ',' || (cfg->>'zoom') || 'z' ELSE '' END);
END $$;

-- Grava uma página da busca. Recebe só o mínimo de cada negócio (o 50 já cortou o resto, DEC-077): titulo, telefone,
-- site (só para achar o link wa.me; não é guardado), nota, avaliacoes, tipo, tipos, endereco (só para tirar bairro e
-- cidade; não é guardado), place_id e fechado. Filtra, exclui, pontua e grava sem duplicar. Devolve as contagens.
CREATE OR REPLACE FUNCTION rx_prosp_busca_gravar(p_busca bigint, p_resultados jsonb, p_falhou boolean) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  b prosp_buscas; j prosp_conjuntos; cfg jsonb; bu jsonb; q jsonb; ex jsonb; p jsonb; r jsonb; tel jsonb; c jsonb := '{}';
  v_tel text; v_origem text; v_nome text; v_tipo text; v_tipos text; v_nota numeric; v_av int; v_site text; v_pontos numeric;
  v_cidade text; v_bairro text; v_end text; v_vistos text[] := '{}'; v_sit text; v_motivo text; v_redes text[]; v_wame text;
  v_qtd int := 0; agora timestamptz := rx_prosp_agora(); v_termo text;
BEGIN
  SELECT * INTO b FROM prosp_buscas WHERE id = p_busca FOR UPDATE;
  IF b.id IS NULL OR b.situacao <> 'rodando' THEN RETURN jsonb_build_object('ok', false); END IF;
  IF COALESCE(p_falhou, false) OR jsonb_typeof(p_resultados) <> 'array' THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora, rodando_desde = NULL,
      creditos = creditos + 1, contagens = rx_prosp_mais(contagens, 'paginas_com_erro') WHERE id = b.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: busca ' || b.id || ' do conjunto ' || b.conjunto_id || ' falhou no SerpAPI.');
    RETURN jsonb_build_object('ok', false);
  END IF;
  SELECT * INTO j FROM prosp_conjuntos WHERE id = b.conjunto_id;
  cfg := (SELECT config FROM prosp_versoes WHERE tipo = 'conjunto' AND objeto_id = j.id AND versao = b.versao);
  bu := cfg->'busca'; q := cfg->'qualificacao'; ex := cfg->'exclusoes'; p := q->'pesos';
  v_termo := rx_texto_busca(b.termo);
  -- Redes: o mesmo nome em N ou mais endereços nesta página ou já guardado neste conjunto.
  SELECT COALESCE(array_agg(n), '{}') INTO v_redes FROM (
    SELECT n FROM (SELECT rx_texto_busca(x->>'titulo') AS n FROM jsonb_array_elements(p_resultados) x
                   UNION ALL SELECT rx_texto_busca(nome) FROM prosp_leads WHERE conjunto_id = j.id) t
    WHERE n <> '' GROUP BY n HAVING count(*) >= (ex->>'rede_min_enderecos')::int) t2;
  FOR r IN SELECT value FROM jsonb_array_elements(p_resultados) LOOP
    v_qtd := v_qtd + 1;
    c := rx_prosp_mais(c, 'achados');
    v_nome := left(btrim(COALESCE(r->>'titulo', '')), 120); v_site := lower(left(COALESCE(r->>'site', ''), 300));
    v_tipo := left(COALESCE(r->>'tipo', ''), 80);
    v_tipos := rx_texto_busca(v_tipo || ' ' || COALESCE((SELECT string_agg(x, ' ') FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(r->'tipos') = 'array' THEN r->'tipos' ELSE '[]' END) x), ''));
    v_nota := rx_prosp_num(r->'nota'); v_av := COALESCE(rx_prosp_num(r->'avaliacoes'), 0)::int;
    -- Telefone: o do Maps; se não for celular, o do link wa.me no campo "site" do próprio Maps (quando o conjunto aceita).
    tel := rx_prosp_tel(r->>'telefone'); v_origem := 'maps';
    v_wame := substring(v_site from '(?:wa\.me/|api\.whatsapp\.com/send/?\?phone=)\+?(\d{10,13})');
    IF tel->>'sit' <> 'ok' AND (bu->>'aceitar_wame')::boolean AND v_wame IS NOT NULL AND rx_prosp_tel(v_wame)->>'sit' IN ('ok', 'revisar') THEN
      tel := rx_prosp_tel(v_wame); v_origem := 'wame';
    END IF;
    v_tel := tel->>'tel';
    -- Filtros (o negócio descartado só conta; não é guardado).
    v_motivo := CASE
      WHEN tel->>'sit' IN ('fixo', 'invalido') THEN tel->>'sit'
      WHEN tel->>'sit' = 'revisar' AND q->>'revisar_numero' = 'descartar' THEN 'revisar'
      WHEN COALESCE((r->>'fechado')::boolean, false) AND (bu->>'so_aberto')::boolean THEN 'fechado'
      WHEN v_nota IS NULL AND bu->>'sem_nota' = 'descartar' THEN 'nota'
      WHEN v_nota IS NOT NULL AND (v_nota < (bu->>'nota_min')::numeric OR v_nota > (bu->>'nota_max')::numeric) THEN 'nota'
      WHEN v_av < (bu->>'avaliacoes_min')::int THEN 'avaliacoes'
      WHEN jsonb_array_length(bu->'categorias_aceitas') > 0 AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements_text(bu->'categorias_aceitas') x WHERE position(rx_texto_busca(x) IN v_tipos) > 0) THEN 'categoria'
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(bu->'categorias_excluidas') x WHERE position(rx_texto_busca(x) IN v_tipos) > 0) THEN 'categoria'
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(bu->'palavras_excluem') x WHERE (' ' || rx_texto_busca(v_nome || ' ' || v_tipos) || ' ') LIKE ('% ' || rx_texto_busca(x) || ' %')) THEN 'palavra'
      WHEN bu->>'tem_site' = 'sim' AND v_site = '' THEN 'site'
      WHEN bu->>'tem_site' = 'nao' AND v_site <> '' AND v_wame IS NULL THEN 'site'
      WHEN rx_texto_busca(v_nome) = ANY (v_redes)
        OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(ex->'redes_palavras') x WHERE (' ' || rx_texto_busca(v_nome) || ' ') LIKE ('% ' || rx_texto_busca(x) || ' %')) THEN 'rede'
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(ex->'concorrentes') x WHERE position(rx_texto_busca(x) IN rx_texto_busca(v_nome)) > 0 OR position(lower(x) IN v_site) > 0) THEN 'concorrente'
      WHEN v_tel = ANY (v_vistos) THEN 'repetido'
      WHEN EXISTS (SELECT 1 FROM prosp_leads WHERE telefone = v_tel OR (COALESCE(r->>'place_id', '') <> '' AND place_id = r->>'place_id')) THEN 'ja_na_base'
    END;
    IF v_motivo IS NULL THEN v_motivo := rx_prosp_tel_excluido(v_tel); END IF;
    IF v_motivo IS NULL AND EXISTS (SELECT 1 FROM prosp_abordados WHERE resumo = rx_prosp_tel_resumo(v_tel)
                                     AND ultima > rx_prosp_hoje() - (ex->>'outra_campanha_dias')::int) THEN v_motivo := 'abordado'; END IF;
    IF v_motivo IS NOT NULL THEN c := rx_prosp_mais(c, v_motivo); CONTINUE; END IF;
    -- Pontuação (0 a 100) com os pesos do conjunto: nota (3 a 5), avaliações (escala log até 200), categoria (o termo
    -- aparece na categoria do Maps), site e origem do telefone (Maps vale mais que wa.me).
    v_pontos := (p->>'nota')::numeric * COALESCE(LEAST(1, GREATEST(0, (v_nota - 3) / 2)), 0.5)
              + (p->>'avaliacoes')::numeric * LEAST(1, ln(1 + v_av) / ln(201))
              + (p->>'categoria')::numeric * CASE WHEN v_termo <> '' AND position(v_termo IN v_tipos) > 0 THEN 1 ELSE 0.5 END
              + (p->>'site')::numeric * CASE WHEN v_site <> '' THEN 1 ELSE 0 END
              + (p->>'origem')::numeric * CASE WHEN v_origem = 'maps' THEN 1 ELSE 0.5 END;
    IF v_pontos < (q->>'pontos_min')::numeric THEN c := rx_prosp_mais(c, 'pontos'); CONTINUE; END IF;
    -- Bairro e cidade do endereço ("R. X, 123 - Batel, Curitiba - PR, 80000-000"); o endereço não é guardado.
    v_end := COALESCE(r->>'endereco', '');
    v_bairro := left(btrim(COALESCE(substring(v_end from ' - ([^,-]+), [^,]+ - [A-Z]{2}\M'), '')), 60);
    v_cidade := left(btrim(COALESCE(substring(v_end from ',\s*([^,-]+?)\s*-\s*[A-Z]{2}\M'), NULLIF(b.lugar, ''), '')), 60);
    v_sit := CASE WHEN (q->>'revisao_manual')::boolean OR (tel->>'sit' = 'revisar' AND q->>'revisar_numero' = 'manual') THEN 'para_aprovar' ELSE 'na_fila' END;
    INSERT INTO prosp_leads (id, campanha_id, conjunto_id, numero_id, busca_id, place_id, nome, telefone, cidade, bairro, nicho, nota, avaliacoes,
                             categoria, pontos, situacao, numero_revisar, origem_telefone, criado_em, apagar_em)
    VALUES (rx_prosp_codigo_lead(), j.campanha_id, j.id, j.numero_id, b.id, NULLIF(left(COALESCE(r->>'place_id', ''), 200), ''), v_nome, v_tel,
            v_cidade, v_bairro, left(b.termo, 60), v_nota, v_av, v_tipo, round(v_pontos)::int, v_sit, tel->>'sit' = 'revisar', v_origem,
            agora, rx_prosp_hoje() + 90)
    ON CONFLICT DO NOTHING;
    IF FOUND THEN c := rx_prosp_mais(c, 'novos'); v_vistos := v_vistos || v_tel; ELSE c := rx_prosp_mais(c, 'ja_na_base'); END IF;
  END LOOP;
  -- Página cheia (20) e ainda dentro do limite: a próxima rodada pede a página seguinte.
  UPDATE prosp_buscas SET paginas_feitas = paginas_feitas + 1, creditos = creditos + 1, rodando_desde = NULL,
    contagens = (SELECT COALESCE(jsonb_object_agg(k, COALESCE((prosp_buscas.contagens->>k)::int, 0) + COALESCE((c->>k)::int, 0)), '{}')
                   FROM (SELECT jsonb_object_keys(prosp_buscas.contagens || c) AS k) kk),
    situacao = CASE WHEN v_qtd >= 20 AND paginas_feitas + 1 < LEAST(paginas, (bu->>'creditos_busca')::int, (rx_prosp_travas()->>'paginas_max')::int) THEN 'rodando' ELSE 'feita' END,
    feita_em = CASE WHEN v_qtd >= 20 AND paginas_feitas + 1 < LEAST(paginas, (bu->>'creditos_busca')::int, (rx_prosp_travas()->>'paginas_max')::int) THEN NULL ELSE agora END
  WHERE id = b.id;
  RETURN jsonb_build_object('ok', true, 'contagens', c);
END $$;

-- ============================================================ 2. disparo (workflow 51, DEC-071, DEC-072 e DEC-081)

-- O disparo só sai com as três chaves: a da Central e as duas que só um SQL liga (Política v10 e balanceamento, DEC-072).
-- Conferido aqui de novo, além da Central: mesmo com a chave mudada direto no banco, nada sai sem as outras duas.
CREATE OR REPLACE FUNCTION rx_prosp_disparo_liberado() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_central_cfg('prosp_disparo') = 'SIM' AND rx_central_cfg('prosp_politica_v10') = 'SIM' AND rx_central_cfg('prosp_balanceamento') = 'SIM';
$$;

-- Agora está dentro da entrega do conjunto? Dia útil (sem feriado nacional), um dos dias escolhidos e dentro de uma das
-- janelas, no fuso do conjunto (as janelas já foram conferidas contra a trava de 8h às 18h ao salvar).
CREATE OR REPLACE FUNCTION rx_prosp_na_janela(en jsonb, p_agora timestamptz) RETURNS boolean LANGUAGE plpgsql STABLE AS $$
DECLARE v_local timestamp := p_agora AT TIME ZONE COALESCE(en->>'fuso', 'America/Sao_Paulo'); v_hm text;
BEGIN
  v_hm := to_char(v_local, 'HH24:MI');
  RETURN rx_prosp_dia_util(v_local::date)
     AND COALESCE(en->'dias', '[]') ? (ARRAY['seg', 'ter', 'qua', 'qui', 'sex', 'sab', 'dom'])[extract(isodow FROM v_local)::int]
     AND EXISTS (SELECT 1 FROM jsonb_array_elements(COALESCE(en->'janelas', '[]')) j WHERE v_hm >= j->>0 AND v_hm < j->>1);
END $$;

-- Mensagens de prospecção (abordagem e follow-up) que contam nos tetos. Respostas da IA e a confirmação do "SAIR" não
-- contam: são resposta a quem escreveu.
CREATE OR REPLACE FUNCTION rx_prosp_contam(p_numero int, p_conjunto text, p_campanha text, p_desde timestamptz) RETURNS int LANGUAGE sql STABLE AS $$
  SELECT count(*)::int FROM prosp_mensagens m
   WHERE m.direcao = 'saiu' AND m.autor IN ('disparo', 'followup') AND m.situacao IN ('pendente', 'enviada')
     AND (p_numero IS NULL OR m.numero_id = p_numero) AND (p_conjunto IS NULL OR m.conjunto_id = p_conjunto)
     AND (p_campanha IS NULL OR m.campanha_id = p_campanha) AND (p_desde IS NULL OR m.criada_em >= p_desde);
$$;

-- Sorteio do anúncio (DEC-081): partes iguais entre os anúncios ATIVOS do conjunto, na primeira mensagem de cada lead.
-- O lead fica preso ao anúncio e à versão sorteados (follow-ups e IA usam os mesmos).
CREATE OR REPLACE FUNCTION rx_prosp_sortear_anuncio(p_conjunto text) RETURNS text LANGUAGE sql VOLATILE AS $$
  SELECT id FROM prosp_anuncios WHERE conjunto_id = p_conjunto AND situacao = 'ativo' ORDER BY random() LIMIT 1;
$$;

-- Quando sai o próximo follow-up de um lead que já recebeu m mensagens (NULL = acabou): depois de N dias úteis, às 9h do
-- fuso do conjunto, se o anúncio tem esse follow-up e a frequência do conjunto deixa.
CREATE OR REPLACE FUNCTION rx_prosp_proximo_followup(l prosp_leads, m int) RETURNS timestamptz LANGUAGE plpgsql STABLE AS $$
DECLARE a jsonb; c jsonb; f jsonb;
BEGIN
  a := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
  c := rx_prosp_config('conjunto', l.conjunto_id);
  IF a IS NULL OR c IS NULL OR m >= LEAST((c #>> '{frequencia,max_mensagens}')::int, (rx_prosp_travas()->>'frequencia_max')::int) THEN RETURN NULL; END IF;
  f := a->'followups'->(m - 1);
  IF f IS NULL THEN RETURN NULL; END IF;
  RETURN (rx_prosp_somar_dias_uteis(rx_prosp_hoje(), GREATEST((f->>'dias_uteis')::int, (c #>> '{frequencia,intervalo_dias_uteis}')::int)) + time '09:00')
         AT TIME ZONE COALESCE(c #>> '{entrega,fuso}', 'America/Sao_Paulo');
END $$;

-- O lote do 51 (a cada 2 minutos): no máximo UMA mensagem por número por rodada, cada uma reservada aqui (linha
-- "pendente") com todas as travas conferidas. Devolve [{msg_id, instancia, token, numero, conferir, texto}]: "conferir" =
-- primeira mensagem sem jid ainda (o 51 confere o número no WhatsApp antes de enviar).
CREATE OR REPLACE FUNCTION rx_prosp_lote() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  t jsonb := rx_prosp_travas(); agora timestamptz := rx_prosp_agora(); v_hoje date := rx_prosp_hoje(); n prosp_numeros; j prosp_conjuntos;
  l prosp_leads; cfg jsonb; camp jsonb; en jsonb; an jsonb; v_token text; v_teto int; v_texto text; v_autor text; v_msg bigint;
  v_anuncio text; v_versao int; out jsonb := '[]'; v_ini timestamptz := (v_hoje::timestamp AT TIME ZONE 'America/Sao_Paulo'); v_excl text; v_pausa int;
BEGIN
  -- Reserva que o 51 não devolveu em 15 minutos (caiu no meio): falhou, sem contar tentativa do lead.
  UPDATE prosp_mensagens SET situacao = 'falhou', erro = 'sem resposta do 51' WHERE situacao = 'pendente' AND criada_em < agora - interval '15 minutes';
  IF NOT rx_prosp_disparo_liberado() THEN RETURN out; END IF;
  FOR n IN SELECT * FROM prosp_numeros WHERE situacao = 'conectado' AND ligado AND token_aceito IS DISTINCT FROM false
             AND instancia ~ '^prospec-[a-z0-9-]{2,30}$' AND (proximo_envio_em IS NULL OR proximo_envio_em <= agora) ORDER BY id FOR UPDATE SKIP LOCKED LOOP
    SELECT token INTO v_token FROM prosp_numeros_segredos WHERE numero_id = n.id;
    CONTINUE WHEN COALESCE(v_token, '') = '';
    -- Tetos do número: o do aquecimento (10, 20, 30, 40) e o próprio, nunca acima de 40 por dia e 10 por hora.
    v_teto := rx_prosp_teto_numero(n);
    CONTINUE WHEN rx_prosp_contam(n.id, NULL, NULL, v_ini) >= v_teto OR rx_prosp_contam(n.id, NULL, NULL, agora - interval '1 hour') >= (t->>'teto_numero_hora')::int;
    <<conjuntos>>
    FOR j IN SELECT cj.* FROM prosp_conjuntos cj JOIN prosp_campanhas ca ON ca.id = cj.campanha_id
              WHERE cj.numero_id = n.id AND cj.situacao = 'ativo' AND ca.situacao = 'ativa'
              ORDER BY rx_prosp_contam(NULL, cj.id, NULL, v_ini), cj.id LOOP
      cfg := rx_prosp_config('conjunto', j.id); camp := rx_prosp_config('campanha', j.campanha_id); en := cfg->'entrega';
      CONTINUE WHEN cfg IS NULL OR camp IS NULL;
      CONTINUE WHEN COALESCE(camp->>'inicio', '') <> '' AND v_hoje < (camp->>'inicio')::date;
      CONTINUE WHEN COALESCE(camp->>'fim', '') <> '' AND v_hoje > (camp->>'fim')::date;
      CONTINUE WHEN NOT rx_prosp_na_janela(en, agora);
      CONTINUE WHEN rx_prosp_contam(NULL, j.id, NULL, v_ini) >= LEAST(COALESCE(j.teto_reduzido, (en->>'teto_dia')::int), (en->>'teto_dia')::int);
      CONTINUE WHEN rx_prosp_contam(NULL, NULL, j.campanha_id, v_ini) >= (camp->>'orcamento_msgs_dia')::int;
      CONTINUE WHEN (camp->>'limite_total')::int > 0 AND rx_prosp_contam(NULL, NULL, j.campanha_id, NULL) >= (camp->>'limite_total')::int;
      v_texto := NULL;
      -- 1) Follow-up vencido (mesmo número, mesmo anúncio e versão; o anúncio continua ativo).
      FOR l IN SELECT x.* FROM prosp_leads x JOIN prosp_anuncios a ON a.id = x.anuncio_id AND a.situacao = 'ativo'
                WHERE x.conjunto_id = j.id AND x.numero_id = n.id AND x.situacao = 'enviado' AND x.mensagens_enviadas >= 1
                  AND x.proximo_envio_em <= agora ORDER BY x.proximo_envio_em LIMIT 3 FOR UPDATE OF x SKIP LOCKED LOOP
        v_excl := rx_prosp_tel_excluido(l.telefone);
        IF v_excl IS NOT NULL THEN UPDATE prosp_leads SET proximo_envio_em = NULL, motivo = v_excl WHERE id = l.id; CONTINUE; END IF;
        an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
        IF an->'followups'->(l.mensagens_enviadas - 1) IS NULL OR l.mensagens_enviadas >= LEAST((cfg #>> '{frequencia,max_mensagens}')::int, (t->>'frequencia_max')::int) THEN
          UPDATE prosp_leads SET proximo_envio_em = NULL WHERE id = l.id; CONTINUE;
        END IF;
        v_texto := rx_prosp_preencher(an->'followups'->(l.mensagens_enviadas - 1)->>'texto', l, camp->>'marca');
        v_autor := 'followup'; v_anuncio := l.anuncio_id; v_versao := l.anuncio_versao;
        EXIT;
      END LOOP;
      -- 2) Lead novo da fila (pontuação ou sorteio), conferido de novo contra o "não contatar", clientes e outra campanha.
      IF v_texto IS NULL THEN
        FOR l IN SELECT x.* FROM prosp_leads x WHERE x.conjunto_id = j.id AND x.situacao = 'na_fila' AND (x.proximo_envio_em IS NULL OR x.proximo_envio_em <= agora)
                  ORDER BY CASE WHEN en->>'ordem' = 'sorteio' THEN random() * 100 ELSE 100 - x.pontos END, x.criado_em LIMIT 5 FOR UPDATE SKIP LOCKED LOOP
          v_excl := rx_prosp_tel_excluido(l.telefone);
          IF v_excl IS NULL AND EXISTS (SELECT 1 FROM prosp_abordados WHERE resumo = rx_prosp_tel_resumo(l.telefone) AND campanha_id <> l.campanha_id
                                         AND ultima > v_hoje - (cfg #>> '{exclusoes,outra_campanha_dias}')::int) THEN v_excl := 'abordado'; END IF;
          IF v_excl IS NOT NULL THEN UPDATE prosp_leads SET situacao = 'descartado', motivo = v_excl WHERE id = l.id; CONTINUE; END IF;
          v_anuncio := rx_prosp_sortear_anuncio(j.id);
          IF v_anuncio IS NULL THEN EXIT; END IF;   -- conjunto sem anúncio ativo: passa para o próximo conjunto
          SELECT versao INTO v_versao FROM prosp_anuncios WHERE id = v_anuncio;
          an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = v_anuncio AND versao = v_versao);
          UPDATE prosp_leads SET anuncio_id = v_anuncio, anuncio_versao = v_versao, numero_id = n.id WHERE id = l.id RETURNING * INTO l;
          v_texto := rx_prosp_preencher(an->>'abordagem', l, camp->>'marca'); v_autor := 'disparo';
          EXIT;
        END LOOP;
      END IF;
      CONTINUE WHEN v_texto IS NULL OR v_texto = '';
      v_texto := left(v_texto || E'\n\n' || btrim(an->>'texto_saida'), (t->>'mensagem_max')::int + 200);
      INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, direcao, autor, dia, hora, nicho, cidade,
                                   texto, situacao, criada_em)
      VALUES (l.id, l.campanha_id, l.conjunto_id, v_anuncio, v_versao, n.id, 'saiu', v_autor, v_hoje, extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'),
              l.nicho, l.cidade, v_texto, 'pendente', agora)
      RETURNING id INTO v_msg;
      -- Pausa: dentro do lote, 20 a 40 segundos; no fim do lote, a pausa sorteada do conjunto (nunca menos que a trava).
      IF j.rodada_enviadas + 1 < (en->>'lote')::int THEN
        UPDATE prosp_conjuntos SET rodada_enviadas = rodada_enviadas + 1 WHERE id = j.id; v_pausa := 20 + floor(random() * 21)::int;
      ELSE
        UPDATE prosp_conjuntos SET rodada_enviadas = 0 WHERE id = j.id;
        v_pausa := GREATEST((t->>'pausa_min_s')::int, (en->>'pausa_min_s')::int + floor(random() * GREATEST(0, (en->>'pausa_max_s')::int - (en->>'pausa_min_s')::int + 1))::int);
      END IF;
      UPDATE prosp_numeros SET proximo_envio_em = agora + make_interval(secs => v_pausa) WHERE id = n.id;
      out := out || jsonb_build_object('msg_id', v_msg, 'instancia', n.instancia, 'token', v_token, 'texto', v_texto,
        'numero', CASE WHEN l.jid <> '' THEN split_part(l.jid, '@', 1) ELSE l.telefone END, 'conferir', l.jid = '');
      EXIT conjuntos;
    END LOOP;
  END LOOP;
  RETURN out;
END $$;

-- Pausa um conjunto por regra (fixa ou do Jean) e registra.
CREATE OR REPLACE FUNCTION rx_prosp_pausar_conjunto(p_conjunto text, p_regra int, p_medido numeric, p_motivo text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  UPDATE prosp_conjuntos SET situacao = 'pausado', pausa_motivo = left(p_motivo, 120), atualizado_em = now() WHERE id = p_conjunto AND situacao = 'ativo';
  IF FOUND THEN
    INSERT INTO prosp_regras_disparos (regra_id, alvo_id, medido, acao) VALUES (p_regra, p_conjunto, p_medido, 'pausou o conjunto');
    PERFORM rx_prosp_aviso('⏸️ Prospecção: conjunto ' || p_conjunto || ' pausado sozinho (' || p_motivo || '). Veja na Central › Marketing.');
  END IF;
END $$;

-- Resultado de um envio (51 e 52). p_erro: '' quando deu certo; 'sem_whatsapp' quando o número não tem WhatsApp;
-- qualquer outro texto curto na falha. p_status = código HTTP da Evolution (401/403 = token recusado).
CREATE OR REPLACE FUNCTION rx_prosp_envio_resultado(p_msg bigint, p_ok boolean, p_evolution_id text, p_jid text, p_erro text, p_status int)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE m prosp_mensagens; l prosp_leads; n prosp_numeros; cfg jsonb; v_m int; v_falhas int; g prosp_regras; agora timestamptz := rx_prosp_agora();
BEGIN
  SELECT * INTO m FROM prosp_mensagens WHERE id = p_msg AND situacao = 'pendente' FOR UPDATE;
  IF m.id IS NULL THEN RETURN jsonb_build_object('ok', false); END IF;
  SELECT * INTO l FROM prosp_leads WHERE id = m.lead_id FOR UPDATE;
  SELECT * INTO n FROM prosp_numeros WHERE id = m.numero_id;
  cfg := rx_prosp_config('conjunto', m.conjunto_id);
  IF COALESCE(p_ok, false) THEN
    UPDATE prosp_mensagens SET situacao = 'enviada', evolution_id = left(COALESCE(p_evolution_id, ''), 120) WHERE id = m.id;
    IF n.token_aceito IS NULL THEN
      UPDATE prosp_numeros SET token_aceito = true, token_testado_em = now() WHERE id = n.id;
      PERFORM rx_prosp_aviso('✅ Prospecção: a Evolution aceitou o token da instância ' || n.instancia || ' no primeiro envio.');
    END IF;
    IF l.id IS NOT NULL AND m.autor IN ('disparo', 'followup') THEN
      v_m := l.mensagens_enviadas + 1;
      UPDATE prosp_leads SET mensagens_enviadas = v_m, situacao = CASE WHEN situacao = 'na_fila' THEN 'enviado' ELSE situacao END,
        enviada_em = COALESCE(enviada_em, agora), ultimo_contato_em = agora, tentativas = 0,
        jid = CASE WHEN jid = '' AND COALESCE(p_jid, '') ~ '^\d{10,15}@s\.whatsapp\.net$' THEN p_jid ELSE jid END,
        apagar_em = GREATEST(COALESCE(apagar_em, rx_prosp_hoje()), rx_prosp_hoje() + 90)
      WHERE id = l.id RETURNING * INTO l;
      UPDATE prosp_leads SET proximo_envio_em = rx_prosp_proximo_followup(l, v_m) WHERE id = l.id;
      INSERT INTO prosp_abordados (resumo, ultima, campanha_id) VALUES (rx_prosp_tel_resumo(l.telefone), rx_prosp_hoje(), l.campanha_id)
      ON CONFLICT (resumo) DO UPDATE SET ultima = EXCLUDED.ultima, campanha_id = EXCLUDED.campanha_id;
    ELSIF l.id IS NOT NULL THEN
      UPDATE prosp_leads SET ultimo_contato_em = agora WHERE id = l.id;
    END IF;
    RETURN jsonb_build_object('ok', true);
  END IF;
  UPDATE prosp_mensagens SET situacao = 'falhou', erro = left(COALESCE(NULLIF(p_erro, ''), 'falhou'), 80) WHERE id = m.id;
  IF p_status IN (401, 403) THEN
    -- Token da instância recusado: o número para de enviar e o Jean decide (a alternativa da DEC-071: o 54 envia).
    UPDATE prosp_numeros SET token_aceito = false, token_testado_em = now(), ligado = false WHERE id = n.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: a Evolution RECUSOU o token da instância ' || n.instancia || ' (HTTP ' || p_status || '). O número foi pausado; nada sai por ele até decidir a alternativa (DEC-071).');
    RETURN jsonb_build_object('ok', false);
  END IF;
  IF l.id IS NOT NULL AND p_erro = 'sem_whatsapp' AND m.autor = 'disparo' THEN
    UPDATE prosp_leads SET situacao = 'sem_whatsapp', motivo = 'número sem WhatsApp', proximo_envio_em = NULL WHERE id = l.id;
  ELSIF l.id IS NOT NULL AND m.autor IN ('disparo', 'followup') THEN
    UPDATE prosp_leads SET tentativas = tentativas + 1,
      situacao = CASE WHEN m.autor = 'disparo' AND tentativas + 1 > (cfg #>> '{entrega,tentativas}')::int THEN 'falhou' ELSE situacao END,
      proximo_envio_em = CASE WHEN tentativas + 1 > (cfg #>> '{entrega,tentativas}')::int THEN NULL
                              ELSE (rx_prosp_somar_dias_uteis(rx_prosp_hoje(), GREATEST(1, COALESCE((cfg #>> '{entrega,intervalo_tentativa_dias}')::int, 1))) + time '09:00')
                                   AT TIME ZONE COALESCE(cfg #>> '{entrega,fuso}', 'America/Sao_Paulo') END
    WHERE id = l.id;
  END IF;
  -- Falhas seguidas no conjunto (regra fixa "fixa_falhas" e as do Jean com a mesma métrica): pausa o conjunto.
  SELECT count(*) INTO v_falhas FROM (
    SELECT situacao, sum(CASE WHEN situacao = 'enviada' THEN 1 ELSE 0 END) OVER (ORDER BY id DESC) AS boas
      FROM prosp_mensagens WHERE conjunto_id = m.conjunto_id AND direcao = 'saiu' AND situacao IN ('enviada', 'falhou') AND erro <> 'sem_whatsapp') x
   WHERE boas = 0;
  FOR g IN SELECT * FROM prosp_regras WHERE ligada AND metrica = 'falhas_seguidas' AND nivel = 'conjunto' AND alvo_id IN ('', m.conjunto_id) ORDER BY fixa DESC, id LOOP
    IF v_falhas > g.valor THEN PERFORM rx_prosp_pausar_conjunto(m.conjunto_id, g.id, v_falhas, v_falhas || ' falhas seguidas no envio'); EXIT; END IF;
  END LOOP;
  RETURN jsonb_build_object('ok', false);
END $$;

-- Vários resultados de uma vez (o 51 e o 52 mandam a lista: [{msg_id, ok, evolution_id, jid, erro, status}]).
CREATE OR REPLACE FUNCTION rx_prosp_envio_resultados(p_lista jsonb) RETURNS int LANGUAGE plpgsql AS $$
DECLARE x jsonb; k int := 0;
BEGIN
  FOR x IN SELECT value FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_lista) = 'array' THEN p_lista ELSE '[]' END) LOOP
    CONTINUE WHEN COALESCE(x->>'msg_id', '') !~ '^\d{1,18}$';
    PERFORM rx_prosp_envio_resultado((x->>'msg_id')::bigint, COALESCE((x->>'ok')::boolean, false), x->>'evolution_id', x->>'jid', COALESCE(x->>'erro', ''),
                                     CASE WHEN COALESCE(x->>'status', '') ~ '^\d{3}$' THEN (x->>'status')::int END);
    k := k + 1;
  END LOOP;
  RETURN k;
END $$;

-- ============================================================ 3. respostas e IA (workflow 52, DEC-073 a DEC-075)

-- Reserva uma mensagem de resposta (IA ou confirmação do "SAIR") para o 52 enviar pelo token da instância.
CREATE OR REPLACE FUNCTION rx_prosp_reservar(l prosp_leads, p_autor text, p_texto text, p_prompt bigint, p_tok_in int, p_tok_out int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE n prosp_numeros; v_token text; v_msg bigint; agora timestamptz := rx_prosp_agora();
BEGIN
  SELECT * INTO n FROM prosp_numeros WHERE id = l.numero_id;
  SELECT token INTO v_token FROM prosp_numeros_segredos WHERE numero_id = n.id;
  IF n.id IS NULL OR n.situacao <> 'conectado' OR COALESCE(v_token, '') = '' OR n.token_aceito IS FALSE OR n.instancia !~ '^prospec-[a-z0-9-]{2,30}$' OR btrim(COALESCE(p_texto, '')) = '' THEN
    RETURN NULL;
  END IF;
  INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, prompt_id, numero_id, direcao, autor, dia, hora, nicho, cidade,
                               texto, situacao, tokens_entrada, tokens_saida, criada_em)
  VALUES (l.id, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.anuncio_versao, p_prompt, n.id, 'saiu', p_autor, rx_prosp_hoje(),
          extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'), l.nicho, l.cidade, p_texto, 'pendente', p_tok_in, p_tok_out, agora)
  RETURNING id INTO v_msg;
  RETURN jsonb_build_object('msg_id', v_msg, 'instancia', n.instancia, 'token', v_token, 'texto', p_texto,
    'numero', CASE WHEN l.jid <> '' THEN split_part(l.jid, '@', 1) ELSE l.telefone END);
END $$;

-- Aviso de conversa (categoria vendas): só códigos, nunca nome nem telefone (DEC-079). Respeita o "avisar" da campanha.
CREATE OR REPLACE FUNCTION rx_prosp_avisar_lead(l prosp_leads, p_tipo text, p_texto text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_tipo = '' OR COALESCE((rx_prosp_config('campanha', l.campanha_id) #>> ARRAY['ia', 'avisar', p_tipo])::boolean, true) THEN
    PERFORM rx_prosp_aviso(p_texto || ' Lead ' || l.id || ' (' || l.campanha_id || ' › ' || l.conjunto_id || COALESCE(' › ' || l.anuncio_id, '') || '). Veja na Central › Marketing › Leads.');
  END IF;
END $$;

-- "SAIR" (ou qualquer palavra de saída, ou marcado na Central): "não contatar" PERMANENTE, para todas as campanhas, só o
-- resumo HMAC do telefone (DEC-073). O lead para tudo (follow-up, IA) e os dados saem em 30 dias.
CREATE OR REPLACE FUNCTION rx_prosp_sair(p_lead text, p_origem text) RETURNS prosp_leads LANGUAGE plpgsql AS $$
DECLARE l prosp_leads;
BEGIN
  UPDATE prosp_leads SET situacao = 'saiu', saiu_em = COALESCE(saiu_em, rx_prosp_agora()), motivo = p_origem, proximo_envio_em = NULL,
    ia_pendente_desde = NULL, apagar_em = rx_prosp_hoje() + 30
  WHERE id = p_lead RETURNING * INTO l;
  IF l.id IS NOT NULL AND l.telefone <> '' THEN
    INSERT INTO prosp_nao_contatar (resumo, origem, campanha_id) VALUES (rx_prosp_tel_resumo(l.telefone), p_origem, l.campanha_id) ON CONFLICT (resumo) DO NOTHING;
  END IF;
  RETURN l;
END $$;

-- O texto tem uma palavra de saída? (as 6 fixas + as da campanha; palavra inteira, sem acento, sem maiúscula)
CREATE OR REPLACE FUNCTION rx_prosp_quer_sair(p_texto text, p_palavras jsonb) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT EXISTS (SELECT 1 FROM jsonb_array_elements_text(COALESCE(p_palavras, '[]')) w
                  WHERE btrim(w) <> '' AND (' ' || regexp_replace(rx_texto_busca(p_texto), '[^a-z0-9 ]', ' ', 'g') || ' ') LIKE ('% ' || rx_texto_busca(w) || ' %'));
$$;

-- Evento da Evolution que chegou ao 52. p = {instancia, segredo, evento, jid, jid_alt, de_mim, id, tipo, texto, status,
-- estado, codigo}, já reduzido no 52 (nada mais do corpo chega aqui). Confere a instância ("prospec-", cadastrada) e o
-- segredo do cabeçalho (o resumo SHA-256 guardado pelo 54). Sem isso, nada é gravado. Remetente desconhecido: ignorado e
-- não gravado. Devolve {ok, envio?: {...} (confirmação do SAIR), ia?: {lead_id, msg_id}}.
CREATE OR REPLACE FUNCTION rx_prosp_recebida(p jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  n prosp_numeros; s prosp_numeros_segredos; l prosp_leads; v_jid text; v_tel text; v_texto text; v_tipo text; camp jsonb; an jsonb; v_msg bigint;
  v_estado text; agora timestamptz := rx_prosp_agora(); v_env jsonb;
BEGIN
  SELECT * INTO n FROM prosp_numeros WHERE instancia = lower(btrim(COALESCE(p->>'instancia', ''))) AND instancia ~ '^prospec-[a-z0-9-]{2,30}$';
  IF n.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'motivo', 'instancia'); END IF;
  SELECT * INTO s FROM prosp_numeros_segredos WHERE numero_id = n.id;
  IF COALESCE(s.webhook_segredo_hash, '') = '' OR rx_central_sha(COALESCE(p->>'segredo', '')) <> s.webhook_segredo_hash THEN
    RETURN jsonb_build_object('ok', false, 'motivo', 'segredo');
  END IF;

  -- Conexão: a mesma regra da vigia do 54 (queda pausa os conjuntos do número e avisa). 403 = número bloqueado.
  IF p->>'evento' = 'connection.update' THEN
    v_estado := lower(COALESCE(p->>'estado', ''));
    PERFORM rx_prosp_numero_mudar(n.id, CASE WHEN v_estado = 'close' AND p->>'codigo' = '403' THEN 'banido' ELSE rx_prosp_situacao_de(v_estado, n.situacao) END, v_estado);
    RETURN jsonb_build_object('ok', true);
  END IF;

  -- Entrega e leitura das nossas mensagens (E).
  IF p->>'evento' = 'messages.update' THEN
    UPDATE prosp_mensagens SET entregue_em = COALESCE(entregue_em, agora),
      lida_em = CASE WHEN upper(COALESCE(p->>'status', '')) IN ('READ', 'PLAYED') THEN COALESCE(lida_em, agora) ELSE lida_em END
    WHERE evolution_id = COALESCE(p->>'id', '') AND evolution_id <> '' AND numero_id = n.id AND direcao = 'saiu'
      AND upper(COALESCE(p->>'status', '')) IN ('DELIVERY_ACK', 'READ', 'PLAYED')
    RETURNING lead_id INTO v_tel;
    IF v_tel IS NOT NULL THEN
      UPDATE prosp_leads SET entregue_em = COALESCE(entregue_em, agora),
        lida_em = CASE WHEN upper(p->>'status') IN ('READ', 'PLAYED') THEN COALESCE(lida_em, agora) ELSE lida_em END WHERE id = v_tel;
    END IF;
    RETURN jsonb_build_object('ok', true);
  END IF;
  IF p->>'evento' <> 'messages.upsert' THEN RETURN jsonb_build_object('ok', true, 'ignorado', 'evento'); END IF;

  -- Mensagem: só conversa individual (grupos, status e canais ficam de fora). O jid "@lid" vem com o número no jid_alt.
  v_jid := CASE WHEN COALESCE(p->>'jid', '') ~ '@s\.whatsapp\.net$' THEN p->>'jid' WHEN COALESCE(p->>'jid_alt', '') ~ '@s\.whatsapp\.net$' THEN p->>'jid_alt' ELSE '' END;
  IF v_jid = '' THEN RETURN jsonb_build_object('ok', true, 'ignorado', 'nao_individual'); END IF;
  -- Eco das nossas mensagens (o 51 e o 52 já gravaram).
  IF COALESCE(p->>'id', '') <> '' AND EXISTS (SELECT 1 FROM prosp_mensagens WHERE evolution_id = p->>'id' AND numero_id = n.id) THEN
    RETURN jsonb_build_object('ok', true, 'ignorado', 'repetida');
  END IF;
  -- Casa pelo jid exato; senão, pelo número completo (com o 9) dentro deste número de prospecção (DEC-074).
  SELECT * INTO l FROM prosp_leads WHERE numero_id = n.id AND jid = v_jid ORDER BY enviada_em DESC NULLS LAST LIMIT 1 FOR UPDATE;
  IF l.id IS NULL THEN
    v_tel := rx_prosp_tel_do_jid(v_jid);
    SELECT * INTO l FROM prosp_leads WHERE numero_id = n.id AND telefone = v_tel AND v_tel <> '' AND enviada_em IS NOT NULL ORDER BY enviada_em DESC LIMIT 1 FOR UPDATE;
  END IF;
  IF l.id IS NULL THEN RETURN jsonb_build_object('ok', true, 'ignorado', 'desconhecido'); END IF;
  IF l.jid = '' THEN UPDATE prosp_leads SET jid = v_jid WHERE id = l.id; END IF;

  v_tipo := CASE WHEN p->>'tipo' IN ('texto', 'audio', 'imagem', 'documento') THEN p->>'tipo' ELSE 'outro' END;
  v_texto := left(btrim(COALESCE(p->>'texto', '')), 2000);
  IF v_texto = '' THEN v_texto := CASE v_tipo WHEN 'audio' THEN '[áudio]' WHEN 'imagem' THEN '[imagem]' WHEN 'documento' THEN '[documento]' ELSE '[mensagem]' END; END IF;

  -- Mensagem escrita pelo Jean no próprio celular do número: a conversa passa para ele (a IA para).
  IF COALESCE((p->>'de_mim')::boolean, false) THEN
    INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, direcao, autor, dia, hora, nicho, cidade, texto, tipo,
                                 evolution_id, situacao, criada_em)
    VALUES (l.id, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.anuncio_versao, n.id, 'saiu', 'voce', rx_prosp_hoje(),
            extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'), l.nicho, l.cidade, v_texto, v_tipo, left(COALESCE(p->>'id', ''), 120), 'enviada', agora);
    UPDATE prosp_leads SET assumido_em = COALESCE(assumido_em, agora), ultimo_contato_em = agora, ia_pendente_desde = NULL, proximo_envio_em = NULL,
      situacao = CASE WHEN situacao IN ('enviado', 'respondeu', 'positivo') THEN 'com_voce' ELSE situacao END WHERE id = l.id;
    RETURN jsonb_build_object('ok', true, 'gravada', 'voce');
  END IF;

  INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, direcao, autor, dia, hora, nicho, cidade, texto, tipo,
                               evolution_id, situacao, criada_em)
  VALUES (l.id, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.anuncio_versao, n.id, 'entrou', 'lead', rx_prosp_hoje(),
          extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo'), l.nicho, l.cidade, v_texto, v_tipo, left(COALESCE(p->>'id', ''), 120), 'recebida', agora)
  RETURNING id INTO v_msg;
  UPDATE prosp_leads SET respondeu_em = COALESCE(respondeu_em, agora), ultimo_contato_em = agora, proximo_envio_em = NULL,
    situacao = CASE WHEN situacao = 'enviado' THEN 'respondeu' ELSE situacao END,
    apagar_em = GREATEST(COALESCE(apagar_em, rx_prosp_hoje()), rx_prosp_hoje() + 180)
  WHERE id = l.id RETURNING * INTO l;
  camp := rx_prosp_config('campanha', l.campanha_id);
  an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);

  -- SAIR: vale em qualquer situação (menos quem já saiu), com ou sem IA. Confirma uma vez, curto.
  IF l.situacao <> 'saiu' AND v_tipo = 'texto' AND rx_prosp_quer_sair(v_texto, (rx_prosp_travas()->'palavras_saida_fixas') || COALESCE(camp #> '{ia,palavras_saida}', '[]')) THEN
    l := rx_prosp_sair(l.id, 'pediu_na_conversa');
    PERFORM rx_prosp_avisar_lead(l, 'saiu', '🚫 Prospecção: pediu para sair (não contatar, para sempre).');
    v_env := rx_prosp_reservar(l, 'sistema', COALESCE(NULLIF(btrim(an->>'texto_confirmacao'), ''), 'Pronto, não vou mais escrever para este número.'), NULL, NULL, NULL);
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead', 'envio', v_env);
  END IF;
  -- Quem já saiu, recusou, virou cadastro ou está com o Jean: só grava.
  IF l.situacao NOT IN ('respondeu', 'positivo') OR l.assumido_em IS NOT NULL THEN RETURN jsonb_build_object('ok', true, 'gravada', 'lead'); END IF;
  -- Áudio, imagem ou documento: a IA não lê; passa para o Jean.
  IF v_tipo <> 'texto' THEN
    UPDATE prosp_leads SET situacao = 'com_voce', ia_pendente_desde = NULL, pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: mandou ' || v_texto || '; a conversa passou para você.');
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead');
  END IF;
  -- IA desligada (chave ou campanha): avisa a primeira resposta e a conversa fica com o Jean.
  IF rx_central_cfg('prosp_ia') <> 'SIM' OR NOT COALESCE((camp #>> '{ia,ligada}')::boolean, true) THEN
    IF l.respondeu_em = agora THEN PERFORM rx_prosp_avisar_lead(l, '', '💬 Prospecção: respondeu (a IA está desligada; responda pelo celular do número).'); END IF;
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead');
  END IF;
  -- Limite de mensagens da IA: passa para o Jean.
  IF l.ia_mensagens >= LEAST((camp #>> '{ia,max_mensagens}')::int, (rx_prosp_travas()->>'ia_mensagens_max')::int) THEN
    UPDATE prosp_leads SET situacao = 'com_voce', ia_pendente_desde = NULL WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: a IA chegou ao limite de mensagens; a conversa passou para você.');
    RETURN jsonb_build_object('ok', true, 'gravada', 'lead');
  END IF;
  UPDATE prosp_leads SET ia_pendente_desde = COALESCE(ia_pendente_desde, agora) WHERE id = l.id;
  RETURN jsonb_build_object('ok', true, 'gravada', 'lead', 'ia', jsonb_build_object('lead_id', l.id, 'msg_id', v_msg));
END $$;

-- Texto do prompt da campanha (ou o próprio do anúncio) + as regras fixas. NÃO tem dado de lead: é o que vai para
-- prosp_prompts (versão do prompt na medição). Os dados do contato vão numa segunda mensagem, fora do prompt.
CREATE OR REPLACE FUNCTION rx_prosp_prompt(camp jsonb, an jsonb) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE ia jsonb := camp->'ia'; v text;
BEGIN
  IF COALESCE(an->>'prompt_proprio', '') <> '' THEN
    v := an->>'prompt_proprio';
  ELSE
    v := 'Você é a assistente virtual da ' || (camp->>'marca') || '. Você conversa pelo WhatsApp com clínicas e profissionais de saúde que receberam '
      || 'uma mensagem nossa e responderam.' || E'\n\nO que oferecemos:\n' || (camp->>'produto')
      || E'\n\nSeu objetivo: ' || COALESCE(ia->>'objetivo_texto', '') || '.'
      || E'\nTom: ' || COALESCE(ia->>'tom', '') || '.'
      || CASE WHEN jsonb_array_length(COALESCE(ia->'objecoes', '[]')) > 0 THEN E'\n\nComo responder às objeções:\n- ' || (SELECT string_agg(x, E'\n- ') FROM jsonb_array_elements_text(ia->'objecoes') x) ELSE '' END
      || E'\n\nPasse a conversa para uma pessoa da equipe ' || COALESCE(ia->>'passar_para_voce', 'quando pedirem uma pessoa') || '.'
      || CASE WHEN COALESCE(camp->>'link_agenda', '') <> '' THEN E'\nSe quiserem conversar com uma pessoa, ofereça a agenda: ' || (camp->>'link_agenda') ELSE '' END;
  END IF;
  RETURN v || E'\n\nREGRAS QUE NUNCA MUDAM:'
    || E'\n- Você é uma assistente virtual (inteligência artificial). Nunca diga nem dê a entender que é uma pessoa. Se perguntarem, diga que é a assistente virtual.'
    || E'\n- Preços oficiais (nunca dê outro preço, desconto ou condição): Essencial R$ ' || rx_preco_oficial('essencial', 'mensal', '') || '/mês ou, no plano anual, R$ '
    || rx_preco_oficial('essencial', 'anual', 'parcelado') || '/mês (R$ ' || rx_preco_oficial('essencial', 'anual', 'avista') || ' à vista); Gestão R$ '
    || rx_preco_oficial('gestao', 'mensal', '') || '/mês ou, no plano anual, R$ ' || rx_preco_oficial('gestao', 'anual', 'parcelado') || '/mês (R$ '
    || rx_preco_oficial('gestao', 'anual', 'avista') || ' à vista). Enterprise: sob consulta (passe para uma pessoa).'
    || E'\n- Link: só o link de contratação que vem nos dados do contato. Nenhum outro link.'
    || E'\n- Nunca diga: ' || (SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(ia->'nunca_dizer', '[]')) x) || '.'
    || E'\n- Escrita: ' || COALESCE((SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(ia->'regras_escrita', '[]')) x), '') || '. No máximo '
    || COALESCE(ia->>'tamanho_max', '350') || ' letras.'
    || E'\n- Se a pessoa pedir para não receber mais mensagens, responda só [SAIR].'
    || E'\n- No fim da resposta, quando couber, ponha UMA marca: [INTERESSE] quando mostrar interesse; [FECHOU] quando disser que vai contratar ou pedir o link;'
    || ' [HUMANO] quando pedir uma pessoa ou quando a conversa precisar de uma pessoa; [RECUSOU] quando recusar. A marca não aparece para a pessoa.';
END $$;

-- Prepara a chamada à OpenAI de um lead (depois da espera de 20 s do 52, ou pela rodada de 15 minutos para quem chegou
-- fora do horário). Devolve {pedido: NULL} quando não é para responder agora: mensagem mais nova chegou (a execução dela
-- responde tudo junto), fora do horário da IA (fica pendente), outra resposta em andamento, ou a conversa saiu da IA.
CREATE OR REPLACE FUNCTION rx_prosp_ia_preparar(p_lead text, p_msg bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE l prosp_leads; camp jsonb; an jsonb; v_prompt text; v_pid bigint; v_hora int; agora timestamptz := rx_prosp_agora(); v_hist jsonb; n prosp_numeros;
BEGIN
  SELECT * INTO l FROM prosp_leads WHERE id = p_lead FOR UPDATE;
  IF l.id IS NULL OR l.ia_pendente_desde IS NULL OR l.situacao NOT IN ('respondeu', 'positivo') OR l.assumido_em IS NOT NULL OR rx_central_cfg('prosp_ia') <> 'SIM' THEN
    RETURN jsonb_build_object('pedido', NULL);
  END IF;
  IF EXISTS (SELECT 1 FROM prosp_mensagens WHERE lead_id = l.id AND direcao = 'entrou' AND id > COALESCE(p_msg, 0)) THEN RETURN jsonb_build_object('pedido', NULL, 'motivo', 'mais_nova'); END IF;
  IF l.ia_trabalhando_desde > agora - interval '3 minutes' THEN RETURN jsonb_build_object('pedido', NULL, 'motivo', 'andamento'); END IF;
  camp := rx_prosp_config('campanha', l.campanha_id);
  v_hora := extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo');
  IF v_hora < GREATEST((camp #>> '{ia,hora_inicio}')::int, (rx_prosp_travas()->>'ia_hora_inicio_min')::int)
     OR v_hora >= LEAST((camp #>> '{ia,hora_fim}')::int, (rx_prosp_travas()->>'ia_hora_fim_max')::int) THEN
    RETURN jsonb_build_object('pedido', NULL, 'motivo', 'fora_do_horario');
  END IF;
  SELECT * INTO n FROM prosp_numeros WHERE id = l.numero_id;
  IF n.situacao IS DISTINCT FROM 'conectado' THEN RETURN jsonb_build_object('pedido', NULL, 'motivo', 'numero'); END IF;
  an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
  v_prompt := rx_prosp_prompt(camp, an);
  INSERT INTO prosp_prompts (sha, texto) VALUES (rx_central_sha(v_prompt), v_prompt) ON CONFLICT (sha) DO NOTHING;
  SELECT id INTO v_pid FROM prosp_prompts WHERE sha = rx_central_sha(v_prompt);
  -- Memória: as últimas 20 mensagens da conversa (do banco; nada fica no n8n).
  SELECT COALESCE(jsonb_agg(jsonb_build_object('role', CASE WHEN direcao = 'entrou' THEN 'user' ELSE 'assistant' END, 'content', texto) ORDER BY id), '[]')
    INTO v_hist FROM (SELECT id, direcao, texto FROM prosp_mensagens WHERE lead_id = l.id AND texto IS NOT NULL AND situacao IN ('enviada', 'recebida', 'pendente')
                        AND autor <> 'sistema' ORDER BY id DESC LIMIT 20) x;
  UPDATE prosp_leads SET ia_trabalhando_desde = agora, ia_pendente_desde = NULL WHERE id = l.id;
  RETURN jsonb_build_object('lead_id', l.id, 'prompt_id', v_pid, 'pedido', jsonb_build_object(
    'model', rx_prosp_modelo_ia(), 'reasoning_effort', 'none', 'max_completion_tokens', 400,
    'messages', jsonb_build_array(
      jsonb_build_object('role', 'system', 'content', v_prompt),
      jsonb_build_object('role', 'system', 'content', 'Dados do contato: negócio "' || l.nome || '"' || CASE WHEN l.nicho <> '' THEN ' (' || l.nicho || ')' ELSE '' END
        || CASE WHEN l.cidade <> '' THEN ', em ' || l.cidade ELSE '' END || '. Link de contratação deste contato: '
        || replace(rx_prosp_travas()->>'link_contratacao', '{lead}', l.id))) || v_hist));
END $$;

-- Leads esperando a IA (chegaram fora do horário ou a resposta falhou): a rodada de 15 minutos do 52 tenta de novo.
CREATE OR REPLACE FUNCTION rx_prosp_ia_pendentes() RETURNS TABLE (lead_id text, msg_id bigint) LANGUAGE sql STABLE AS $$
  SELECT l.id, (SELECT max(m.id) FROM prosp_mensagens m WHERE m.lead_id = l.id AND m.direcao = 'entrou')
    FROM prosp_leads l
   WHERE rx_central_cfg('prosp_ia') = 'SIM' AND l.ia_pendente_desde < rx_prosp_agora() - interval '1 minute'
     AND l.situacao IN ('respondeu', 'positivo') AND l.assumido_em IS NULL
     AND (l.ia_trabalhando_desde IS NULL OR l.ia_trabalhando_desde < rx_prosp_agora() - interval '3 minutes')
   ORDER BY l.ia_pendente_desde LIMIT 10;
$$;

-- Resposta da OpenAI (corpo inteiro da chat completions, ou o erro). Lê as marcas, limpa o texto (sem marca, sem link
-- de fora, no tamanho da campanha), muda a situação do lead e reserva o envio. Falhou 3 vezes: passa para o Jean.
CREATE OR REPLACE FUNCTION rx_prosp_ia_resultado(p_lead text, p_prompt bigint, p_resposta jsonb, p_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  l prosp_leads; camp jsonb; an jsonb; v_txt text; v_bruto text; v_max int; v_in int; v_out int; v_marca text := ''; v_env jsonb; agora timestamptz := rx_prosp_agora();
  v_corte int;
BEGIN
  SELECT * INTO l FROM prosp_leads WHERE id = p_lead FOR UPDATE;
  IF l.id IS NULL THEN RETURN jsonb_build_object('envio', NULL); END IF;
  camp := rx_prosp_config('campanha', l.campanha_id);
  an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
  v_bruto := btrim(COALESCE(p_resposta #>> '{choices,0,message,content}', ''));
  v_in := (p_resposta #>> '{usage,prompt_tokens}')::int; v_out := (p_resposta #>> '{usage,completion_tokens}')::int;
  IF COALESCE(p_erro, '') <> '' OR v_bruto = '' THEN
    UPDATE prosp_leads SET ia_trabalhando_desde = NULL, ia_falhas = ia_falhas + 1,
      ia_pendente_desde = CASE WHEN ia_falhas + 1 < 3 THEN agora END,
      situacao = CASE WHEN ia_falhas + 1 >= 3 THEN 'com_voce' ELSE situacao END WHERE id = l.id RETURNING * INTO l;
    IF l.situacao = 'com_voce' THEN PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '⚠️ Prospecção: a IA falhou 3 vezes; a conversa passou para você.'); END IF;
    RETURN jsonb_build_object('envio', NULL);
  END IF;
  v_marca := CASE WHEN v_bruto ~* '\[SAIR\]' THEN 'SAIR' WHEN v_bruto ~* '\[RECUSOU\]' THEN 'RECUSOU' WHEN v_bruto ~* '\[HUMANO\]' THEN 'HUMANO'
                  WHEN v_bruto ~* '\[FECHOU\]' THEN 'FECHOU' WHEN v_bruto ~* '\[INTERESSE\]' THEN 'INTERESSE' ELSE '' END;
  -- Limpeza: tira as marcas e qualquer link que não seja do rxsync.com.br; corta no tamanho da campanha, no fim de frase.
  v_txt := regexp_replace(v_bruto, '\[(SAIR|RECUSOU|HUMANO|FECHOU|INTERESSE)\]', '', 'gi');
  v_txt := regexp_replace(v_txt, '(https?://|www\.)(?!(www\.)?rxsync\.com\.br)[^[:space:]]+', '', 'gi');
  v_txt := btrim(regexp_replace(regexp_replace(v_txt, '[ \t]{2,}', ' ', 'g'), '\n{3,}', E'\n\n', 'g'));
  v_max := LEAST(COALESCE((camp #>> '{ia,tamanho_max}')::int, 350), (rx_prosp_travas()->>'resposta_max')::int);
  IF length(v_txt) > v_max THEN
    v_corte := length(substring(left(v_txt, v_max) from '^(.*[.!?])'));
    v_txt := CASE WHEN v_corte >= v_max / 2 THEN left(v_txt, v_corte) ELSE left(v_txt, v_max) END;
  END IF;
  UPDATE prosp_leads SET ia_trabalhando_desde = NULL, ia_falhas = 0, ia_mensagens = ia_mensagens + 1 WHERE id = l.id RETURNING * INTO l;
  IF v_marca = 'SAIR' THEN
    l := rx_prosp_sair(l.id, 'pediu_na_conversa');
    PERFORM rx_prosp_avisar_lead(l, 'saiu', '🚫 Prospecção: pediu para sair (não contatar, para sempre).');
    RETURN jsonb_build_object('marca', v_marca, 'envio', rx_prosp_reservar(l, 'sistema', COALESCE(NULLIF(btrim(an->>'texto_confirmacao'), ''), 'Pronto, não vou mais escrever para este número.'), NULL, NULL, NULL));
  ELSIF v_marca = 'RECUSOU' THEN
    UPDATE prosp_leads SET situacao = 'recusou', recusou_em = COALESCE(recusou_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'recusou', '👋 Prospecção: recusou.');
  ELSIF v_marca = 'HUMANO' THEN
    UPDATE prosp_leads SET situacao = 'com_voce', pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: pediu uma pessoa; a conversa passou para você.');
  ELSIF v_marca = 'FECHOU' THEN
    UPDATE prosp_leads SET situacao = 'positivo', positiva_em = COALESCE(positiva_em, agora), pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'fechou', '🎯 Prospecção: quer contratar (recebeu o link).');
  ELSIF v_marca = 'INTERESSE' AND l.positiva_em IS NULL THEN
    UPDATE prosp_leads SET situacao = 'positivo', positiva_em = agora WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'interessado', '✨ Prospecção: mostrou interesse.');
  END IF;
  -- Chegou ao limite de mensagens da IA: esta é a última; a conversa passa para o Jean.
  IF l.situacao IN ('respondeu', 'positivo') AND l.ia_mensagens >= LEAST((camp #>> '{ia,max_mensagens}')::int, (rx_prosp_travas()->>'ia_mensagens_max')::int) THEN
    UPDATE prosp_leads SET situacao = 'com_voce' WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: a IA chegou ao limite de mensagens; a conversa passou para você.');
  END IF;
  v_env := rx_prosp_reservar(l, 'ia', v_txt, p_prompt, v_in, v_out);
  RETURN jsonb_build_object('marca', v_marca, 'envio', v_env);
END $$;

-- Clique no link de contratação (?ref=PX-…): o site avisa o 52 (PR do site). Só marca a data (E).
CREATE OR REPLACE FUNCTION rx_prosp_clique(p_ref text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(p_ref, '') !~ '^PX-[ACDEFGHJKMNPQRTUVWXY3479]{5}$' THEN RETURN false; END IF;
  UPDATE prosp_leads SET abriu_link_em = COALESCE(abriu_link_em, rx_prosp_agora()) WHERE id = p_ref;
  RETURN FOUND;
END $$;

-- ============================================================ 4. rotinas e medição (workflow 53, item E, DEC-076 e DEC-082)

-- Lead que virou cadastro (contratar.html) ou cliente (primeiro pagamento no Asaas): pelo número completo (os cinco
-- números do cadastro) ou pelo código ?ref=PX-… quando o site o mandar no _origem (PR do site). Cliente entra no "não
-- contatar" (origem cliente) e os dados do lead saem em 30 dias. Devolve quantos mudaram.
CREATE OR REPLACE FUNCTION rx_prosp_marcar_clientes() RETURNS int LANGUAGE plpgsql AS $$
DECLARE l prosp_leads; c record; k int := 0; v_pago timestamptz; agora timestamptz := rx_prosp_agora();
BEGIN
  FOR l IN SELECT * FROM prosp_leads WHERE enviada_em IS NOT NULL AND pagou_em IS NULL AND telefone <> '' FOR UPDATE SKIP LOCKED LOOP
    SELECT x.cliente_id INTO c FROM cadastro x
     WHERE position(l.id IN COALESCE(x._origem, '')) > 0
        OR EXISTS (SELECT 1 FROM unnest(ARRAY[x.telefone, x.numero_whatsapp, x.numero_reserva, x.whatsapp_alerta, x.dono_whatsapp]) t
                    WHERE btrim(COALESCE(t, '')) <> '' AND rx_prosp_tel(t)->>'tel' = l.telefone)
     ORDER BY x.cliente_id LIMIT 1;
    CONTINUE WHEN c.cliente_id IS NULL;
    SELECT min(NULLIF(e->>'pago_em', '')::timestamptz) INTO v_pago FROM asaas_fotos f, jsonb_array_elements(f.cobrancas) e
     WHERE f.cliente_id = c.cliente_id AND COALESCE(e->>'pago_em', '') ~ '^\d{4}-\d{2}-\d{2}';
    IF l.cadastrou_em IS NULL OR (v_pago IS NOT NULL AND l.pagou_em IS NULL) THEN
      UPDATE prosp_leads SET cliente_id = c.cliente_id, cadastrou_em = COALESCE(cadastrou_em, agora), pagou_em = COALESCE(pagou_em, v_pago),
        situacao = CASE WHEN v_pago IS NOT NULL THEN 'cliente' ELSE 'cadastrou' END, ia_pendente_desde = NULL, proximo_envio_em = NULL,
        apagar_em = rx_prosp_hoje() + 30 WHERE id = l.id RETURNING * INTO l;
      IF v_pago IS NOT NULL THEN
        INSERT INTO prosp_nao_contatar (resumo, origem, campanha_id) VALUES (rx_prosp_tel_resumo(l.telefone), 'cliente', l.campanha_id) ON CONFLICT (resumo) DO NOTHING;
      END IF;
      PERFORM rx_prosp_avisar_lead(l, '', CASE WHEN v_pago IS NOT NULL THEN '💰 Prospecção: virou cliente (' || c.cliente_id || ').' ELSE '📝 Prospecção: fez o cadastro (' || c.cliente_id || ').' END);
      k := k + 1;
    END IF;
  END LOOP;
  RETURN k;
END $$;

-- Contagens do funil por camada num período (dias do evento, no horário de Brasília). Cada evento conta no dia em que
-- aconteceu e vai para o anúncio, o conjunto e a campanha do lead. Cadastro e pagamento só contam dentro da janela de
-- atribuição da campanha (dias depois da primeira mensagem). Os detalhamentos (hora, dia da semana, nicho, cidade,
-- faixa da nota, categoria) vêm da PRIMEIRA mensagem do lead. Usada pela foto do dia e pelo relatório (o dia de hoje).
CREATE OR REPLACE FUNCTION rx_prosp_contar(p_de date, p_ate date)
RETURNS TABLE (dia date, campanha_id text, conjunto_id text, anuncio_id text, numero_id int, numeros jsonb) LANGUAGE sql STABLE AS $$
  WITH ev AS (
    -- eventos do lead (funil)
    SELECT (e.quando AT TIME ZONE 'America/Sao_Paulo')::date AS dia, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, '') AS anuncio_id, COALESCE(l.numero_id, 0) AS numero_id,
           e.evento, 1::numeric AS qtd,
           extract(hour FROM l.enviada_em AT TIME ZONE 'America/Sao_Paulo')::int::text AS hora,
           extract(isodow FROM l.enviada_em AT TIME ZONE 'America/Sao_Paulo')::int::text AS dia_semana,
           l.nicho, l.cidade, rx_prosp_faixa_nota(l.nota) AS faixa_nota, l.categoria
      FROM prosp_leads l, LATERAL (VALUES ('enviados', l.enviada_em), ('entregues', l.entregue_em), ('lidos', l.lida_em), ('responderam', l.respondeu_em),
                                           ('positivas', l.positiva_em), ('pediram_link', l.pediu_link_em), ('abriram_link', l.abriu_link_em),
                                           ('cadastros', CASE WHEN l.cadastrou_em <= l.enviada_em + make_interval(days => COALESCE((rx_prosp_config('campanha', l.campanha_id)->>'atribuicao_dias')::int, 30)) THEN l.cadastrou_em END),
                                           ('pagamentos', CASE WHEN l.pagou_em <= l.enviada_em + make_interval(days => COALESCE((rx_prosp_config('campanha', l.campanha_id)->>'atribuicao_dias')::int, 30)) THEN l.pagou_em END),
                                           ('sairam', l.saiu_em), ('recusaram', l.recusou_em)) e(evento, quando)
     WHERE e.quando IS NOT NULL AND l.enviada_em IS NOT NULL AND (e.quando AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN p_de AND p_ate
    UNION ALL
    -- eventos das mensagens (follow-ups, IA, falhas, sem WhatsApp, tokens)
    SELECT m.dia, m.campanha_id, m.conjunto_id, m.anuncio_id, COALESCE(m.numero_id, 0), x.evento, x.qtd,
           m.hora::text, extract(isodow FROM m.dia)::int::text, m.nicho, m.cidade, '', ''
      FROM prosp_mensagens m, LATERAL (VALUES
             ('followups', CASE WHEN m.autor = 'followup' AND m.situacao = 'enviada' THEN 1 END),
             ('mensagens_ia', CASE WHEN m.autor = 'ia' AND m.situacao = 'enviada' THEN 1 END),
             ('falhas', CASE WHEN m.direcao = 'saiu' AND m.situacao = 'falhou' AND m.erro <> 'sem_whatsapp' THEN 1 END),
             ('sem_whatsapp', CASE WHEN m.situacao = 'falhou' AND m.erro = 'sem_whatsapp' THEN 1 END),
             ('tokens_entrada', m.tokens_entrada), ('tokens_saida', m.tokens_saida)) x(evento, qtd)
     WHERE m.dia BETWEEN p_de AND p_ate AND x.qtd IS NOT NULL AND x.qtd <> 0),
  porchave AS (
    SELECT ev.dia, ev.campanha_id, ev.conjunto_id, ev.anuncio_id, ev.numero_id, d.dim, d.valor, ev.evento, sum(ev.qtd) AS qtd
      FROM ev, LATERAL (VALUES ('total', ''), ('hora', ev.hora), ('dia_semana', ev.dia_semana), ('nicho', ev.nicho), ('cidade', ev.cidade),
                               ('faixa_nota', ev.faixa_nota), ('categoria', ev.categoria)) d(dim, valor)
     WHERE d.dim = 'total' OR COALESCE(d.valor, '') <> ''
     GROUP BY 1, 2, 3, 4, 5, 6, 7, 8),
  porvalor AS (
    SELECT dia, campanha_id, conjunto_id, anuncio_id, numero_id, dim, valor, jsonb_object_agg(evento, qtd) AS c
      FROM porchave GROUP BY 1, 2, 3, 4, 5, 6, 7),
  pordim AS (
    SELECT dia, campanha_id, conjunto_id, anuncio_id, numero_id, dim,
           CASE WHEN dim = 'total' THEN (array_agg(c))[1] ELSE jsonb_object_agg(valor, c) END AS c
      FROM porvalor GROUP BY 1, 2, 3, 4, 5, 6)
  SELECT dia, campanha_id, conjunto_id, anuncio_id, numero_id, jsonb_object_agg(dim, c) FROM pordim GROUP BY 1, 2, 3, 4, 5;
$$;

-- Foto do dia (E): grava as contagens de um dia em prosp_indicadores_dia (25 meses). O relatório soma as fotos; o dia de
-- hoje é contado na hora. Pode rodar de novo para o mesmo dia (substitui).
CREATE OR REPLACE FUNCTION rx_prosp_foto_dia(p_dia date) RETURNS int LANGUAGE plpgsql AS $$
DECLARE k int;
BEGIN
  DELETE FROM prosp_indicadores_dia WHERE dia = p_dia;
  INSERT INTO prosp_indicadores_dia (dia, campanha_id, conjunto_id, anuncio_id, numero_id, numeros)
  SELECT dia, campanha_id, conjunto_id, anuncio_id, numero_id, numeros FROM rx_prosp_contar(p_dia, p_dia);
  GET DIAGNOSTICS k = ROW_COUNT;
  RETURN k;
END $$;

-- Uma métrica de uma camada nos últimos N dias (0 = desde o começo), em % dos enviados (ou dos enviados com 1 dia, na
-- entrega), e os enviados (para o "depois de N envios"). Custos em reais (custo_resposta, custo_cadastro).
CREATE OR REPLACE FUNCTION rx_prosp_medir(p_nivel text, p_alvo text, p_metrica text, p_janela int) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v_de date := CASE WHEN p_janela > 0 THEN rx_prosp_hoje() - p_janela ELSE date '2026-01-01' END; v_env numeric; v_x numeric; v_custo numeric; r record;
BEGIN
  SELECT count(*) FILTER (WHERE l.enviada_em IS NOT NULL) AS env,
         count(*) FILTER (WHERE l.saiu_em IS NOT NULL) AS pare, count(*) FILTER (WHERE l.recusou_em IS NOT NULL) AS recusa,
         count(*) FILTER (WHERE l.enviada_em < rx_prosp_agora() - interval '1 day') AS env1d,
         count(*) FILTER (WHERE l.enviada_em < rx_prosp_agora() - interval '1 day' AND l.entregue_em IS NULL) AS sem_entrega,
         count(*) FILTER (WHERE l.respondeu_em IS NOT NULL) AS resposta, count(*) FILTER (WHERE l.positiva_em IS NOT NULL) AS positiva,
         count(*) FILTER (WHERE l.cadastrou_em IS NOT NULL) AS cadastro
    INTO r FROM prosp_leads l
   WHERE l.enviada_em >= (v_de::timestamp AT TIME ZONE 'America/Sao_Paulo')
     AND CASE p_nivel WHEN 'anuncio' THEN l.anuncio_id = p_alvo WHEN 'conjunto' THEN l.conjunto_id = p_alvo
                      WHEN 'campanha' THEN l.campanha_id = p_alvo WHEN 'numero' THEN l.numero_id::text = p_alvo ELSE false END;
  v_env := r.env;
  IF p_metrica IN ('custo_resposta', 'custo_cadastro') THEN
    SELECT COALESCE(sum(m.tokens_entrada), 0) / 1000.0 * COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_entrada'), 0)
         + COALESCE(sum(m.tokens_saida), 0) / 1000.0 * COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_saida'), 0)
      INTO v_custo FROM prosp_mensagens m
     WHERE m.dia >= v_de AND CASE p_nivel WHEN 'anuncio' THEN m.anuncio_id = p_alvo WHEN 'conjunto' THEN m.conjunto_id = p_alvo
                                          WHEN 'campanha' THEN m.campanha_id = p_alvo WHEN 'numero' THEN m.numero_id::text = p_alvo ELSE false END;
    v_x := CASE p_metrica WHEN 'custo_resposta' THEN r.resposta ELSE r.cadastro END;
    RETURN jsonb_build_object('enviados', v_env, 'valor', CASE WHEN v_x > 0 THEN round(v_custo / v_x, 2) END);
  END IF;
  v_x := CASE p_metrica WHEN 'pare' THEN r.pare WHEN 'recusa' THEN r.recusa WHEN 'sem_entrega' THEN r.sem_entrega WHEN 'resposta' THEN r.resposta
                        WHEN 'positiva' THEN r.positiva END;
  IF p_metrica = 'sem_entrega' THEN RETURN jsonb_build_object('enviados', r.env1d, 'valor', CASE WHEN r.env1d > 0 THEN round(100.0 * v_x / r.env1d, 1) END); END IF;
  RETURN jsonb_build_object('enviados', v_env, 'valor', CASE WHEN v_env > 0 THEN round(100.0 * v_x / v_env, 1) END);
END $$;

-- Regras automáticas (G): SE a métrica passar do valor depois de N envios ENTÃO pausar, reduzir ou avisar. Nunca
-- aumentam nada. Cada regra age no máximo uma vez por alvo a cada 24 horas. Devolve quantas agiram.
CREATE OR REPLACE FUNCTION rx_prosp_regras_rodar() RETURNS int LANGUAGE plpgsql AS $$
DECLARE g prosp_regras; a text; v jsonb; k int := 0; v_txt text;
BEGIN
  FOR g IN SELECT * FROM prosp_regras WHERE ligada AND metrica NOT IN ('falhas_seguidas', 'desconectado') ORDER BY fixa DESC, id LOOP
    FOR a IN SELECT x FROM (
        SELECT id AS x FROM prosp_anuncios WHERE g.nivel = 'anuncio' AND situacao = 'ativo'
        UNION ALL SELECT id FROM prosp_conjuntos WHERE g.nivel = 'conjunto' AND situacao = 'ativo'
        UNION ALL SELECT id FROM prosp_campanhas WHERE g.nivel = 'campanha' AND situacao = 'ativa'
        UNION ALL SELECT id::text FROM prosp_numeros WHERE g.nivel = 'numero' AND situacao = 'conectado' AND ligado) t
      WHERE g.alvo_id = '' OR x = g.alvo_id LOOP
      CONTINUE WHEN EXISTS (SELECT 1 FROM prosp_regras_disparos WHERE regra_id = g.id AND alvo_id = a AND criado_em > now() - interval '24 hours');
      v := rx_prosp_medir(g.nivel, a, g.metrica, g.janela_dias);
      CONTINUE WHEN (v->>'valor') IS NULL OR (v->>'enviados')::int < GREATEST(g.depois_de, 1);
      CONTINUE WHEN NOT (CASE g.operador WHEN '>' THEN (v->>'valor')::numeric > g.valor ELSE (v->>'valor')::numeric < g.valor END);
      v_txt := g.metrica || ' ' || (v->>'valor') || CASE WHEN g.metrica LIKE 'custo%' THEN ' reais' ELSE '%' END || ' ' || g.operador || ' ' || g.valor
        || ' depois de ' || (v->>'enviados') || ' envios';
      IF g.acao = 'pausar' THEN
        IF g.nivel = 'anuncio' THEN UPDATE prosp_anuncios SET situacao = 'cortado', pausa_motivo = left('regra ' || g.id || ': ' || v_txt, 120), atualizado_em = now() WHERE id = a;
        ELSIF g.nivel = 'conjunto' THEN UPDATE prosp_conjuntos SET situacao = 'pausado', pausa_motivo = left('regra ' || g.id || ': ' || v_txt, 120), atualizado_em = now() WHERE id = a;
        ELSIF g.nivel = 'campanha' THEN UPDATE prosp_campanhas SET situacao = 'pausada', atualizada_em = now() WHERE id = a;
        ELSE UPDATE prosp_numeros SET ligado = false WHERE id = a::int; END IF;
      ELSIF g.acao = 'reduzir' THEN
        IF g.nivel = 'conjunto' THEN UPDATE prosp_conjuntos SET teto_reduzido = GREATEST(1, ceil(LEAST(COALESCE(teto_reduzido, 40), (rx_prosp_config('conjunto', id) #>> '{entrega,teto_dia}')::int) / 2.0)::int) WHERE id = a;
        ELSIF g.nivel = 'numero' THEN UPDATE prosp_numeros SET teto_dia = GREATEST(1, ceil(rx_prosp_teto_numero(prosp_numeros) / 2.0)::int) WHERE id = a::int;
        ELSIF g.nivel = 'campanha' THEN UPDATE prosp_conjuntos SET teto_reduzido = GREATEST(1, ceil(LEAST(COALESCE(teto_reduzido, 40), (rx_prosp_config('conjunto', id) #>> '{entrega,teto_dia}')::int) / 2.0)::int) WHERE campanha_id = a;
        ELSE UPDATE prosp_conjuntos SET teto_reduzido = GREATEST(1, ceil(LEAST(COALESCE(teto_reduzido, 40), (rx_prosp_config('conjunto', id) #>> '{entrega,teto_dia}')::int) / 2.0)::int) WHERE id = (SELECT conjunto_id FROM prosp_anuncios WHERE id = a); END IF;
      END IF;
      INSERT INTO prosp_regras_disparos (regra_id, alvo_id, medido, acao) VALUES (g.id, a, (v->>'valor')::numeric, g.acao);
      PERFORM rx_prosp_aviso(CASE g.acao WHEN 'pausar' THEN '⏸️' WHEN 'reduzir' THEN '🔻' ELSE '📏' END || ' Prospecção: regra ' || g.id || CASE WHEN g.fixa THEN ' (fixa)' ELSE '' END
        || ' — ' || CASE g.acao WHEN 'pausar' THEN 'pausou ' WHEN 'reduzir' THEN 'reduziu pela metade o teto de ' ELSE 'avisa sobre ' END
        || CASE g.nivel WHEN 'numero' THEN (SELECT instancia FROM prosp_numeros WHERE id = a::int) ELSE a END || ': ' || v_txt || '.');
      k := k + 1;
    END LOOP;
  END LOOP;
  RETURN k;
END $$;

-- Listas fixas da classificação (E). A IA só escolhe destas; o que vier fora vira "outro".
CREATE OR REPLACE FUNCTION rx_prosp_listas_classificacao() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'etapa', jsonb_build_array('so_leu', 'respondeu_curto', 'conversou', 'interessado', 'pediu_link', 'cadastrou', 'recusou', 'saiu'),
    'objecoes', jsonb_build_array('preco', 'ja_tem_secretaria', 'ja_tem_sistema', 'sem_tempo', 'desconfianca_ia', 'pouco_paciente', 'nao_decide', 'momento_ruim', 'outro'),
    'motivo_recusa', jsonb_build_array('', 'preco', 'nao_precisa', 'ja_tem_solucao', 'nao_gosta_de_ia', 'nao_e_o_responsavel', 'sem_interesse', 'outro'));
$$;

-- Conversas a classificar (no máximo 5 por rodada; só com a chave da IA ligada, porque gasta tokens): terminadas (saiu, recusou, cadastrou, cliente, com o Jean) ou paradas
-- há 7 dias, com pelo menos uma resposta. Devolve o pedido à OpenAI SEM telefone e sem o nome (vira "[negócio]").
CREATE OR REPLACE FUNCTION rx_prosp_classificar_pendentes() RETURNS TABLE (lead_id text, pedido jsonb) LANGUAGE sql AS $$
  SELECT l.id, jsonb_build_object('model', rx_prosp_modelo_ia(), 'reasoning_effort', 'none', 'max_completion_tokens', 300,
      'response_format', jsonb_build_object('type', 'json_object'),
      'messages', jsonb_build_array(
        jsonb_build_object('role', 'system', 'content', 'Classifique a conversa de prospecção abaixo. Responda só um JSON {"etapa": "...", "objecoes": ["..."], "motivo_recusa": "..."} '
          || 'usando SÓ estas listas: ' || rx_prosp_listas_classificacao()::text || '. etapa = onde a conversa parou.'),
        jsonb_build_object('role', 'user', 'content', (
          SELECT string_agg(CASE WHEN m.direcao = 'entrou' THEN 'Contato: ' ELSE 'Assistente: ' END
                            || replace(m.texto, l.nome, '[negócio]'), E'\n' ORDER BY m.id)
            FROM (SELECT * FROM prosp_mensagens WHERE prosp_mensagens.lead_id = l.id AND texto IS NOT NULL ORDER BY id DESC LIMIT 30) m))))
    FROM prosp_leads l
   WHERE rx_central_cfg('prosp_ia') = 'SIM' AND l.classificado_em IS NULL AND l.respondeu_em IS NOT NULL AND l.nome <> ''
     AND (l.situacao IN ('saiu', 'recusou', 'cadastrou', 'cliente', 'com_voce') OR l.ultimo_contato_em < rx_prosp_agora() - interval '7 days')
   ORDER BY l.ultimo_contato_em LIMIT 5;
$$;

-- Grava a classificação (SEM telefone, nome ou código do lead: só camadas, nicho, cidade, faixa da nota e as listas
-- fixas; 25 meses). p_resposta = corpo da OpenAI (ou NULL quando falhou: vira etapa pelo funil, sem objeções).
CREATE OR REPLACE FUNCTION rx_prosp_classificacao_gravar(p_lead text, p_resposta jsonb) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE l prosp_leads; j jsonb; li jsonb := rx_prosp_listas_classificacao(); v_etapa text; v_obj text[]; v_mot text; v_tok int;
BEGIN
  SELECT * INTO l FROM prosp_leads WHERE id = p_lead AND classificado_em IS NULL FOR UPDATE;
  IF l.id IS NULL THEN RETURN false; END IF;
  BEGIN j := (p_resposta #>> '{choices,0,message,content}')::jsonb; EXCEPTION WHEN OTHERS THEN j := '{}'; END;
  j := COALESCE(j, '{}');
  v_etapa := CASE WHEN li->'etapa' ? COALESCE(j->>'etapa', '') THEN j->>'etapa'
                  WHEN l.saiu_em IS NOT NULL THEN 'saiu' WHEN l.recusou_em IS NOT NULL THEN 'recusou' WHEN l.cadastrou_em IS NOT NULL THEN 'cadastrou'
                  WHEN l.pediu_link_em IS NOT NULL THEN 'pediu_link' WHEN l.positiva_em IS NOT NULL THEN 'interessado' ELSE 'conversou' END;
  SELECT COALESCE(array_agg(DISTINCT CASE WHEN li->'objecoes' ? x THEN x ELSE 'outro' END), '{}') INTO v_obj
    FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(j->'objecoes') = 'array' THEN j->'objecoes' ELSE '[]' END) x;
  v_mot := CASE WHEN li->'motivo_recusa' ? COALESCE(j->>'motivo_recusa', '') THEN COALESCE(j->>'motivo_recusa', '') ELSE 'outro' END;
  INSERT INTO prosp_classificacoes (campanha_id, conjunto_id, anuncio_id, nicho, cidade, faixa_nota, etapa, objecoes, motivo_recusa, mensagens_ia, passou_para_voce, dia)
  VALUES (l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.nicho, l.cidade, rx_prosp_faixa_nota(l.nota), v_etapa, v_obj, v_mot, l.ia_mensagens,
          l.assumido_em IS NOT NULL OR l.situacao = 'com_voce', rx_prosp_hoje());
  v_tok := (p_resposta #>> '{usage,prompt_tokens}')::int;
  -- O consumo da classificação entra no custo da campanha (linha de sistema, sem texto e sem lead).
  IF v_tok IS NOT NULL THEN
    INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, numero_id, direcao, autor, dia, hora, nicho, cidade, texto, situacao, erro, tokens_entrada, tokens_saida, criada_em)
    VALUES (NULL, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, ''), l.numero_id, 'saiu', 'sistema', rx_prosp_hoje(), extract(hour FROM rx_prosp_agora() AT TIME ZONE 'America/Sao_Paulo'),
            l.nicho, l.cidade, NULL, 'interna', 'classificacao', v_tok, (p_resposta #>> '{usage,completion_tokens}')::int, rx_prosp_agora());
  END IF;
  UPDATE prosp_leads SET classificado_em = rx_prosp_agora() WHERE id = l.id;
  RETURN true;
END $$;

-- Prazos de guarda (DEC-051 e Política v10, seção 8; DEC-076). Antes de apagar um lead, o texto das mensagens sai (a linha
-- fica para a medição, sem texto e sem contato). Devolve o que apagou.
CREATE OR REPLACE FUNCTION rx_prosp_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ids text[]; k_leads int; k_msg int; k_outros int := 0; x int; v_hoje date := rx_prosp_hoje();
BEGIN
  SELECT COALESCE(array_agg(id), '{}') INTO v_ids FROM prosp_leads
   WHERE apagar_em <= v_hoje                                                          -- prazo do lead (90, 180 ou 30 dias)
      OR (enviada_em IS NULL AND criado_em < rx_prosp_agora() - interval '90 days');  -- achado e nunca abordado
  UPDATE prosp_mensagens SET texto = NULL WHERE lead_id = ANY (v_ids) AND texto IS NOT NULL;
  DELETE FROM prosp_leads WHERE id = ANY (v_ids);
  GET DIAGNOSTICS k_leads = ROW_COUNT;
  DELETE FROM prosp_mensagens WHERE criada_em < now() - interval '25 months';
  GET DIAGNOSTICS k_msg = ROW_COUNT;
  DELETE FROM prosp_classificacoes WHERE criada_em < now() - interval '25 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_indicadores_dia WHERE dia < v_hoje - interval '25 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_anotacoes WHERE criada_em < now() - interval '25 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_buscas WHERE pedida_em < now() - interval '25 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_regras_disparos WHERE criado_em < now() - interval '12 months'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_abordados WHERE ultima < v_hoje - 400; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_avisos WHERE (enviado_em IS NOT NULL OR tentativas >= 5) AND criado_em < now() - interval '30 days'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  DELETE FROM prosp_numeros_pedidos WHERE criado_em < now() - interval '30 days'; GET DIAGNOSTICS x = ROW_COUNT; k_outros := k_outros + x;
  RETURN jsonb_build_object('leads', k_leads, 'mensagens', k_msg, 'outros', k_outros);
END $$;

-- Rotina diária do 53 (3h40): foto de ontem, prazos de guarda e o resumo de ontem no Telegram (só números e códigos).
CREATE OR REPLACE FUNCTION rx_prosp_rotina_dia() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ontem date := rx_prosp_hoje() - 1; v_foto int; v_limpo jsonb; s jsonb;
BEGIN
  v_foto := rx_prosp_foto_dia(v_ontem);
  v_limpo := rx_prosp_limpar();
  SELECT jsonb_object_agg(k, v) INTO s FROM (
    SELECT e.key AS k, sum(e.value::numeric) AS v FROM prosp_indicadores_dia i, jsonb_each_text(i.numeros->'total') e WHERE i.dia = v_ontem GROUP BY 1) t;
  IF COALESCE((s->>'enviados')::int, 0) + COALESCE((s->>'responderam')::int, 0) + COALESCE((s->>'followups')::int, 0) > 0 THEN
    PERFORM rx_prosp_aviso('📊 Prospecção, ' || to_char(v_ontem, 'DD/MM') || ': ' || COALESCE(s->>'enviados', '0') || ' abordagens, '
      || COALESCE(s->>'followups', '0') || ' follow-ups, ' || COALESCE(s->>'entregues', '0') || ' entregues, ' || COALESCE(s->>'responderam', '0') || ' responderam, '
      || COALESCE(s->>'positivas', '0') || ' positivas, ' || COALESCE(s->>'cadastros', '0') || ' cadastros, ' || COALESCE(s->>'sairam', '0') || ' pediram para sair.');
  END IF;
  RETURN jsonb_build_object('foto', v_foto, 'limpeza', v_limpo);
END $$;

-- ============================================================ 5. relatório (item E, DEC-082)

-- Distribuição normal (aproximação de Abramowitz e Stegun, erro < 0,0000002), para o teste do vencedor.
CREATE OR REPLACE FUNCTION rx_prosp_normal(z numeric) RETURNS numeric LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE x numeric := abs(z) / sqrt(2); t numeric; e numeric;
BEGIN
  t := 1 / (1 + 0.3275911 * x);
  e := 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x);
  RETURN CASE WHEN z >= 0 THEN 0.5 * (1 + e) ELSE 0.5 * (1 - e) END;
END $$;

-- Margem de erro (95%, Wilson) de uma taxa x/n, em pontos percentuais: "12% ± 4".
CREATE OR REPLACE FUNCTION rx_prosp_margem(x numeric, n numeric) RETURNS numeric LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN COALESCE(n, 0) = 0 THEN NULL ELSE
    round(100 * (1.96 * sqrt((x / n) * (1 - x / n) / n + 1.96 ^ 2 / (4 * n ^ 2))) / (1 + 1.96 ^ 2 / n), 1) END;
$$;

-- Teste de duas proporções (bicaudal): o p (chance de a diferença ser só acaso).
CREATE OR REPLACE FUNCTION rx_prosp_teste(x1 numeric, n1 numeric, x2 numeric, n2 numeric) RETURNS numeric LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE p numeric; se numeric;
BEGIN
  IF COALESCE(n1, 0) = 0 OR COALESCE(n2, 0) = 0 THEN RETURN NULL; END IF;
  p := (x1 + x2) / (n1 + n2);
  se := sqrt(p * (1 - p) * (1 / n1 + 1 / n2));
  IF se = 0 THEN RETURN 1; END IF;
  RETURN round(2 * (1 - rx_prosp_normal(abs(x1 / n1 - x2 / n2) / se)), 4);
END $$;

-- Envios por anúncio para ver uma diferença entre duas taxas (95% de confiança, 80% de poder).
CREATE OR REPLACE FUNCTION rx_prosp_amostra(p1 numeric, p2 numeric) RETURNS int LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p1 IS NULL OR p2 IS NULL OR p1 = p2 THEN NULL ELSE
    ceil((1.96 * sqrt(2 * ((p1 + p2) / 2) * (1 - (p1 + p2) / 2)) + 0.8416 * sqrt(p1 * (1 - p1) + p2 * (1 - p2))) ^ 2 / (p1 - p2) ^ 2)::int END;
$$;

-- Evento do objetivo da campanha (o que decide o vencedor).
CREATE OR REPLACE FUNCTION rx_prosp_evento_objetivo(p_objetivo text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_objetivo WHEN 'resposta' THEN 'responderam' WHEN 'cadastro' THEN 'cadastros' WHEN 'pagamento' THEN 'pagamentos' ELSE 'positivas' END;
$$;

-- Relatório (Central › Marketing › Relatórios). d = {de, ate (aaaa-mm-dd; padrão: últimos 30 dias), nivel (campanha,
-- conjunto, anuncio ou numero), campanha_id, conjunto_id (filtros), detalhar (dia, hora, dia_semana, nicho, cidade,
-- faixa_nota ou categoria)}. Soma as fotos do dia e conta na hora os dias sem foto. Devolve as linhas com taxas, margem de
-- erro, custos, o vencedor de cada conjunto, as classificações e as anotações do período.
CREATE OR REPLACE FUNCTION rx_prosp_relatorio(d jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_hoje date := rx_prosp_hoje(); v_de date; v_ate date; v_nivel text := COALESCE(NULLIF(d->>'nivel', ''), 'campanha'); v_det text := COALESCE(d->>'detalhar', '');
  v_cmp text := COALESCE(d->>'campanha_id', ''); v_cj text := COALESCE(d->>'conjunto_id', ''); v_foto date; v_linhas jsonb; v_venc jsonb; v_cls jsonb;
  v_pc numeric; v_pti numeric; v_pto numeric; v_fixo numeric;
BEGIN
  v_de := CASE WHEN COALESCE(d->>'de', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN (d->>'de')::date ELSE v_hoje - 29 END;
  v_ate := CASE WHEN COALESCE(d->>'ate', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN LEAST((d->>'ate')::date, v_hoje) ELSE v_hoje END;
  IF v_nivel NOT IN ('campanha', 'conjunto', 'anuncio', 'numero') OR v_det NOT IN ('', 'dia', 'hora', 'dia_semana', 'nicho', 'cidade', 'faixa_nota', 'categoria')
     OR v_de > v_ate OR v_ate - v_de > 800 THEN
    RETURN jsonb_build_object('erro', 'Período ou detalhamento inválido.');
  END IF;
  SELECT max(dia) INTO v_foto FROM prosp_indicadores_dia;
  v_pc := COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_credito_serpapi'), 0);
  v_pti := COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_entrada'), 0);
  v_pto := COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_saida'), 0);
  v_fixo := COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'fixo_mensal'), 0) * (v_ate - v_de + 1) / 30.0;

  WITH base AS (
    SELECT i.dia, i.campanha_id, i.conjunto_id, i.anuncio_id, i.numero_id, i.numeros FROM prosp_indicadores_dia i
     WHERE v_foto IS NOT NULL AND i.dia BETWEEN v_de AND LEAST(v_ate, v_foto)
    UNION ALL
    SELECT c.dia, c.campanha_id, c.conjunto_id, c.anuncio_id, c.numero_id, c.numeros FROM rx_prosp_contar(GREATEST(v_de, COALESCE(v_foto + 1, v_de)), v_ate) c
     WHERE GREATEST(v_de, COALESCE(v_foto + 1, v_de)) <= v_ate),
  filtrada AS (SELECT * FROM base WHERE (v_cmp = '' OR campanha_id = v_cmp) AND (v_cj = '' OR conjunto_id = v_cj)),
  -- uma linha por (chave, valor do detalhamento, campanha, evento)
  ev AS (
    SELECT CASE v_nivel WHEN 'campanha' THEN f.campanha_id WHEN 'conjunto' THEN f.conjunto_id WHEN 'anuncio' THEN f.anuncio_id ELSE f.numero_id::text END AS chave,
           CASE WHEN v_det = '' THEN '' WHEN v_det = 'dia' THEN f.dia::text ELSE dv.key END AS valor, f.campanha_id, e.key AS evento, sum(e.value::numeric) AS qtd
      FROM filtrada f
      LEFT JOIN LATERAL jsonb_each(CASE WHEN v_det NOT IN ('', 'dia') THEN COALESCE(f.numeros->v_det, '{}') END) dv ON true
      CROSS JOIN LATERAL jsonb_each_text(CASE WHEN v_det IN ('', 'dia') THEN f.numeros->'total' ELSE dv.value END) e
     GROUP BY 1, 2, 3, 4),
  porcmp AS (
    SELECT chave, valor, campanha_id, jsonb_object_agg(evento, qtd) AS c FROM ev GROUP BY 1, 2, 3),
  creditos AS (
    SELECT j.campanha_id, sum(b.creditos) AS cr FROM prosp_buscas b JOIN prosp_conjuntos j ON j.id = b.conjunto_id
     WHERE (b.pedida_em AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN v_de AND v_ate GROUP BY 1),
  envcmp AS (SELECT campanha_id, sum(COALESCE((c->>'enviados')::numeric, 0)) AS env FROM porcmp GROUP BY 1),
  envtot AS (SELECT sum(env) AS env FROM envcmp),
  linhas AS (
    SELECT p.chave, p.valor,
           (SELECT jsonb_object_agg(k, s) FROM (SELECT k, sum((x.c->>k)::numeric) AS s FROM porcmp x, jsonb_object_keys(x.c) k
                                                 WHERE x.chave = p.chave AND x.valor = p.valor GROUP BY k) t) AS c,
           sum(COALESCE(cr.cr, 0) * v_pc * CASE WHEN ec.env > 0 THEN COALESCE((p.c->>'enviados')::numeric, 0) / ec.env ELSE 0 END) AS custo_serpapi,
           sum(v_fixo * CASE WHEN et.env > 0 THEN COALESCE((p.c->>'enviados')::numeric, 0) / et.env ELSE 0 END) AS custo_fixo
      FROM porcmp p LEFT JOIN creditos cr ON cr.campanha_id = p.campanha_id LEFT JOIN envcmp ec ON ec.campanha_id = p.campanha_id CROSS JOIN envtot et
     GROUP BY p.chave, p.valor)
  SELECT COALESCE(jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'numeros', c,
      'taxas', jsonb_build_object(
        'entrega', round(100 * COALESCE((c->>'entregues')::numeric, 0) / NULLIF((c->>'enviados')::numeric, 0), 1),
        'leitura', round(100 * COALESCE((c->>'lidos')::numeric, 0) / NULLIF((c->>'enviados')::numeric, 0), 1),
        'resposta', round(100 * COALESCE((c->>'responderam')::numeric, 0) / NULLIF((c->>'enviados')::numeric, 0), 1),
        'resposta_margem', rx_prosp_margem(COALESCE((c->>'responderam')::numeric, 0), (c->>'enviados')::numeric),
        'positiva', round(100 * COALESCE((c->>'positivas')::numeric, 0) / NULLIF((c->>'enviados')::numeric, 0), 1),
        'positiva_margem', rx_prosp_margem(COALESCE((c->>'positivas')::numeric, 0), (c->>'enviados')::numeric),
        'cadastro', round(100 * COALESCE((c->>'cadastros')::numeric, 0) / NULLIF((c->>'enviados')::numeric, 0), 2),
        'saida', round(100 * COALESCE((c->>'sairam')::numeric, 0) / NULLIF((c->>'enviados')::numeric, 0), 1),
        'recusa', round(100 * COALESCE((c->>'recusaram')::numeric, 0) / NULLIF((c->>'enviados')::numeric, 0), 1)),
      'custos', jsonb_build_object(
        'serpapi', round(custo_serpapi, 2), 'fixo', round(custo_fixo, 2),
        'ia', round(COALESCE((c->>'tokens_entrada')::numeric, 0) / 1000 * v_pti + COALESCE((c->>'tokens_saida')::numeric, 0) / 1000 * v_pto, 2),
        'total', round(custo_serpapi + custo_fixo + COALESCE((c->>'tokens_entrada')::numeric, 0) / 1000 * v_pti + COALESCE((c->>'tokens_saida')::numeric, 0) / 1000 * v_pto, 2)))
    ORDER BY chave, valor), '[]')
    INTO v_linhas FROM linhas;
  -- custo por resposta, por positiva e por cadastro
  SELECT COALESCE(jsonb_agg(x || jsonb_build_object('custos', (x->'custos') || jsonb_build_object(
      'por_resposta', round((x #>> '{custos,total}')::numeric / NULLIF((x #>> '{numeros,responderam}')::numeric, 0), 2),
      'por_positiva', round((x #>> '{custos,total}')::numeric / NULLIF((x #>> '{numeros,positivas}')::numeric, 0), 2),
      'por_cadastro', round((x #>> '{custos,total}')::numeric / NULLIF((x #>> '{numeros,cadastros}')::numeric, 0), 2)))), '[]')
    INTO v_linhas FROM jsonb_array_elements(v_linhas) x;

  -- Vencedor de cada conjunto (anúncios do período, pelo objetivo da campanha): o melhor contra o segundo, teste de duas
  -- proporções. "aprendendo" até cada anúncio ter a fase de aprendizado do conjunto; "vencedor" com p < 0,05.
  WITH porg AS (
    SELECT i.conjunto_id, i.anuncio_id, i.campanha_id, e.key AS evento, sum(e.value::numeric) AS qtd
      FROM (SELECT * FROM prosp_indicadores_dia WHERE v_foto IS NOT NULL AND dia BETWEEN v_de AND LEAST(v_ate, v_foto)
            UNION ALL SELECT * FROM rx_prosp_contar(GREATEST(v_de, COALESCE(v_foto + 1, v_de)), v_ate) WHERE GREATEST(v_de, COALESCE(v_foto + 1, v_de)) <= v_ate) i,
           jsonb_each_text(i.numeros->'total') e
     WHERE i.anuncio_id <> '' AND (v_cmp = '' OR i.campanha_id = v_cmp) AND (v_cj = '' OR i.conjunto_id = v_cj)
     GROUP BY 1, 2, 3, 4),
  an AS (
    SELECT conjunto_id, anuncio_id, campanha_id,
           COALESCE(sum(qtd) FILTER (WHERE evento = 'enviados'), 0) AS n,
           COALESCE(sum(qtd) FILTER (WHERE evento = rx_prosp_evento_objetivo(rx_prosp_config('campanha', campanha_id)->>'objetivo')), 0) AS x
      FROM porg GROUP BY 1, 2, 3),
  ord AS (SELECT *, row_number() OVER (PARTITION BY conjunto_id ORDER BY x / NULLIF(n, 0) DESC NULLS LAST, n DESC) AS pos, count(*) OVER (PARTITION BY conjunto_id) AS qtd FROM an),
  par AS (
    SELECT a.conjunto_id, a.anuncio_id AS primeiro, b.anuncio_id AS segundo, a.x AS x1, a.n AS n1, b.x AS x2, b.n AS n2,
           COALESCE((rx_prosp_config('conjunto', a.conjunto_id)->>'aprendizado_min')::int, 100) AS minimo,
           rx_prosp_config('campanha', a.campanha_id)->>'objetivo' AS objetivo
      FROM ord a LEFT JOIN ord b ON b.conjunto_id = a.conjunto_id AND b.pos = 2 WHERE a.pos = 1)
  SELECT COALESCE(jsonb_agg(jsonb_build_object('conjunto_id', conjunto_id, 'objetivo', objetivo, 'primeiro', primeiro, 'segundo', segundo,
      'taxa_primeiro', round(100 * x1 / NULLIF(n1, 0), 1), 'taxa_segundo', round(100 * x2 / NULLIF(n2, 0), 1), 'envios_primeiro', n1, 'envios_segundo', n2,
      'p', rx_prosp_teste(x1, n1, x2, n2),
      'situacao', CASE WHEN segundo IS NULL THEN 'um_anuncio' WHEN LEAST(n1, n2) < minimo THEN 'aprendendo'
                       WHEN rx_prosp_teste(x1, n1, x2, n2) < 0.05 THEN 'vencedor' ELSE 'empate' END,
      'faltam', CASE WHEN segundo IS NULL THEN NULL
                     ELSE GREATEST(0, GREATEST(minimo, COALESCE(rx_prosp_amostra(x1 / NULLIF(n1, 0), x2 / NULLIF(n2, 0)), minimo)) - LEAST(n1, n2))::int END)
    ORDER BY conjunto_id), '[]') INTO v_venc FROM par;

  -- Classificação das conversas do período (sem telefone, nome ou código): etapas, objeções e motivos.
  SELECT jsonb_build_object(
      'etapas', COALESCE((SELECT jsonb_object_agg(etapa, q) FROM (SELECT etapa, count(*) AS q FROM prosp_classificacoes c WHERE c.dia BETWEEN v_de AND v_ate
                          AND (v_cmp = '' OR c.campanha_id = v_cmp) AND (v_cj = '' OR c.conjunto_id = v_cj) GROUP BY 1) t), '{}'),
      'objecoes', COALESCE((SELECT jsonb_object_agg(o, q) FROM (SELECT o, count(*) AS q FROM prosp_classificacoes c, unnest(c.objecoes) o WHERE c.dia BETWEEN v_de AND v_ate
                          AND (v_cmp = '' OR c.campanha_id = v_cmp) AND (v_cj = '' OR c.conjunto_id = v_cj) GROUP BY 1) t), '{}'),
      'motivos_recusa', COALESCE((SELECT jsonb_object_agg(motivo_recusa, q) FROM (SELECT motivo_recusa, count(*) AS q FROM prosp_classificacoes c WHERE c.dia BETWEEN v_de AND v_ate
                          AND c.motivo_recusa <> '' AND (v_cmp = '' OR c.campanha_id = v_cmp) AND (v_cj = '' OR c.conjunto_id = v_cj) GROUP BY 1) t), '{}'))
    INTO v_cls;

  RETURN jsonb_build_object('de', v_de, 'ate', v_ate, 'nivel', v_nivel, 'detalhar', v_det, 'linhas', v_linhas, 'vencedores', v_venc, 'classificacao', v_cls,
    'anotacoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'texto', texto, 'campanha_id', campanha_id) ORDER BY dia), '[]') FROM prosp_anotacoes
                   WHERE dia BETWEEN v_de AND v_ate AND (v_cmp = '' OR campanha_id IN ('', v_cmp))),
    'colunas_salvas', (SELECT COALESCE(jsonb_object_agg(nome, config), '{}') FROM prosp_relatorios));
END $$;

-- Resultados dos últimos 7 dias para a tela inicial (por campanha) e o que pede atenção.
CREATE OR REPLACE FUNCTION rx_prosp_resumo_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'ultimos_7_dias', rx_prosp_relatorio(jsonb_build_object('de', (rx_prosp_hoje() - 6)::text, 'nivel', 'campanha'))->'linhas',
    'para_aprovar', (SELECT count(*) FROM prosp_leads WHERE situacao = 'para_aprovar'),
    'com_voce', (SELECT count(*) FROM prosp_leads WHERE situacao = 'com_voce'),
    'na_fila', (SELECT count(*) FROM prosp_leads WHERE situacao = 'na_fila'),
    'avisos_na_fila', (SELECT count(*) FROM prosp_avisos WHERE enviado_em IS NULL AND tentativas < 5),
    'disparo_liberado', rx_prosp_disparo_liberado());
$$;

-- ============================================================ 6. Central › Marketing: telas e ações do motor

-- Lead para a tela: nunca o telefone inteiro (só os 4 últimos dígitos) nem o jid.
CREATE OR REPLACE FUNCTION rx_prosp_lead_tela(l prosp_leads) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', l.id, 'nome', l.nome, 'telefone_fim', CASE WHEN l.telefone <> '' THEN '•••• ' || right(l.telefone, 4) ELSE '' END,
    'cidade', l.cidade, 'bairro', l.bairro, 'nicho', l.nicho, 'nota', l.nota, 'avaliacoes', l.avaliacoes, 'categoria', l.categoria, 'pontos', l.pontos,
    'situacao', l.situacao, 'motivo', l.motivo, 'campanha_id', l.campanha_id, 'conjunto_id', l.conjunto_id, 'anuncio_id', l.anuncio_id, 'anuncio_versao', l.anuncio_versao,
    'numero', (SELECT instancia FROM prosp_numeros WHERE id = l.numero_id), 'numero_revisar', l.numero_revisar, 'origem_telefone', l.origem_telefone,
    'mensagens_enviadas', l.mensagens_enviadas, 'ia_mensagens', l.ia_mensagens, 'proximo_envio_em', l.proximo_envio_em, 'assumido_em', l.assumido_em,
    'cliente_id', l.cliente_id, 'criado_em', l.criado_em, 'ultimo_contato_em', l.ultimo_contato_em, 'apagar_em', l.apagar_em,
    'funil', jsonb_build_object('enviada', l.enviada_em, 'entregue', l.entregue_em, 'lida', l.lida_em, 'respondeu', l.respondeu_em, 'positiva', l.positiva_em,
      'pediu_link', l.pediu_link_em, 'abriu_link', l.abriu_link_em, 'cadastrou', l.cadastrou_em, 'pagou', l.pagou_em, 'saiu', l.saiu_em, 'recusou', l.recusou_em));
$$;

CREATE OR REPLACE FUNCTION rx_prosp_csv(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT '"' || replace(replace(replace(COALESCE(p, ''), '"', '""'), E'\n', ' '), E'\r', ' ') || '"';
$$;

-- Telas e ações do motor (chamada pela rx_central_prosp, depois das chaves e do nível). Nunca devolve telefone inteiro,
-- jid, token ou segredo. O CSV sai sem telefone (DEC-079).
CREATE OR REPLACE FUNCTION rx_central_prosp_motor(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  l prosp_leads; o jsonb; v_pag int; v_txt text; v_k int := 0; v_pulei int := 0; cfg jsonb; t text; lg text; v_csv text; v_filtro text;
  v_cmp text := COALESCE(d->>'campanha_id', ''); v_cj text := COALESCE(d->>'conjunto_id', ''); v_an text := COALESCE(d->>'anuncio_id', '');
  v_sit text := COALESCE(d->>'situacao', ''); v_busca text := rx_texto_busca(COALESCE(d->>'busca', ''));
BEGIN
  IF p_acao = 'prosp_leads' THEN
    v_pag := CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN GREATEST(1, (d->>'pagina')::int) ELSE 1 END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('pagina', v_pag,
      'total', (SELECT count(*) FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an)
                  AND (v_sit = '' OR x.situacao = v_sit) AND (v_busca = '' OR position(v_busca IN rx_texto_busca(x.nome || ' ' || x.cidade || ' ' || x.bairro || ' ' || x.id)) > 0)),
      'por_situacao', (SELECT COALESCE(jsonb_object_agg(situacao, q), '{}') FROM (SELECT x.situacao, count(*) AS q FROM prosp_leads x
                        WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) GROUP BY 1) s),
      'leads', (SELECT COALESCE(jsonb_agg(rx_prosp_lead_tela(x) ORDER BY x.ultimo_contato_em DESC NULLS LAST, x.pontos DESC, x.id), '[]') FROM (
                  SELECT * FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an)
                     AND (v_sit = '' OR x.situacao = v_sit) AND (v_busca = '' OR position(v_busca IN rx_texto_busca(x.nome || ' ' || x.cidade || ' ' || x.bairro || ' ' || x.id)) > 0)
                   ORDER BY x.ultimo_contato_em DESC NULLS LAST, x.pontos DESC, x.id LIMIT 50 OFFSET (v_pag - 1) * 50) x))));

  ELSIF p_acao = 'prosp_lead' THEN
    SELECT * INTO l FROM prosp_leads WHERE id = COALESCE(d->>'id', '');
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (pode ter saído no prazo de guarda).')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('lead', rx_prosp_lead_tela(l),
      'mensagens', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'direcao', m.direcao, 'autor', m.autor, 'texto', m.texto, 'tipo', m.tipo, 'situacao', m.situacao,
                      'erro', m.erro, 'criada_em', m.criada_em, 'entregue_em', m.entregue_em, 'lida_em', m.lida_em, 'prompt_id', m.prompt_id) ORDER BY m.id), '[]')
                    FROM prosp_mensagens m WHERE m.lead_id = l.id AND m.situacao <> 'interna'))));

  ELSIF p_acao = 'prosp_buscas' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object(
      'buscas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', b.id, 'conjunto_id', b.conjunto_id, 'versao', b.versao, 'termo', b.termo, 'lugar', b.lugar,
                   'paginas', b.paginas, 'paginas_feitas', b.paginas_feitas, 'creditos', b.creditos, 'contagens', b.contagens, 'situacao', b.situacao,
                   'pedida_por', b.pedida_por, 'pedida_em', b.pedida_em, 'feita_em', b.feita_em) ORDER BY b.id DESC), '[]')
                 FROM (SELECT * FROM prosp_buscas b WHERE (v_cj = '' OR b.conjunto_id = v_cj) ORDER BY b.id DESC LIMIT 50) b),
      'creditos_mes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('campanha_id', c.id, 'gastos', rx_prosp_creditos_mes(c.id),
                         'limite', (rx_prosp_config('campanha', c.id)->>'creditos_mes')::int) ORDER BY c.id), '[]') FROM prosp_campanhas c WHERE c.situacao <> 'encerrada'),
      'busca_ligada', rx_central_cfg('prosp_busca') = 'SIM')));

  ELSIF p_acao = 'prosp_buscar_agora' THEN
    IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A busca está desligada (chave "prosp_busca" em Configurações).')); END IF;
    o := rx_prosp_obj('conjunto', v_cj);
    IF o IS NULL OR o->>'situacao' = 'encerrado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Conjunto não encontrado ou encerrado.')); END IF;
    cfg := rx_prosp_config('conjunto', v_cj) -> 'busca';
    FOR t IN SELECT jsonb_array_elements_text(cfg->'termos') LOOP
      FOR lg IN SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_array_length(cfg->'lugares') = 0 THEN '[""]'::jsonb ELSE cfg->'lugares' END) x LOOP
        IF EXISTS (SELECT 1 FROM prosp_buscas b WHERE b.conjunto_id = v_cj AND b.termo = t AND b.lugar = lg
                    AND (b.situacao IN ('pedida', 'rodando') OR b.pedida_em > rx_prosp_agora() - make_interval(days => (cfg->>'nao_repetir_dias')::int))) THEN
          v_pulei := v_pulei + 1; CONTINUE;
        END IF;
        INSERT INTO prosp_buscas (conjunto_id, versao, termo, lugar, paginas, pedida_por, pedida_em)
        VALUES (v_cj, (o->>'versao')::int, t, lg, (cfg->>'paginas')::int, left('central ' || COALESCE(p_nav, ''), 80), rx_prosp_agora());
        v_k := v_k + 1;
      END LOOP;
    END LOOP;
    PERFORM rx_central_registrar('prosp_buscar', jsonb_build_object('conjunto', v_cj, 'buscas', v_k, 'puladas', v_pulei), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(v_k > 0, jsonb_build_object('pedidas', v_k, 'puladas', v_pulei, 'mensagem', CASE WHEN v_k > 0
      THEN v_k || ' busca(s) na fila; o workflow 50 traz uma página a cada 5 minutos.' || CASE WHEN v_pulei > 0 THEN ' ' || v_pulei || ' pulada(s) (feita há menos de "não repetir").' ELSE '' END
      ELSE 'Nada a buscar: os termos e lugares foram buscados há pouco (veja "não repetir").' END));

  ELSIF p_acao = 'prosp_lead_aprovar' THEN
    UPDATE prosp_leads SET situacao = CASE WHEN upper(COALESCE(d->>'valor', 'SIM')) = 'NAO' THEN 'descartado' ELSE 'na_fila' END,
      motivo = CASE WHEN upper(COALESCE(d->>'valor', 'SIM')) = 'NAO' THEN 'descartado na Central' ELSE motivo END
    WHERE id = COALESCE(d->>'id', '') AND situacao = 'para_aprovar' RETURNING * INTO l;
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não está esperando aprovação.')); END IF;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'aprovar', 'id', l.id, 'depois', l.situacao), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('situacao', l.situacao));

  ELSIF p_acao = 'prosp_leads_aprovar_todos' THEN
    IF rx_prosp_obj('conjunto', v_cj) IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Conjunto não encontrado.')); END IF;
    WITH x AS (UPDATE prosp_leads SET situacao = 'na_fila' WHERE conjunto_id = v_cj AND situacao = 'para_aprovar' RETURNING 1) SELECT count(*) INTO v_k FROM x;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'aprovar_todos', 'conjunto', v_cj, 'quantos', v_k), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('aprovados', v_k, 'mensagem', v_k || ' lead(s) foram para a fila.'));

  ELSIF p_acao = 'prosp_lead_marcar' THEN
    IF v_sit NOT IN ('positivo', 'recusou', 'cadastrou', 'com_voce') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Situação: positivo, recusou, cadastrou ou com você.')); END IF;
    UPDATE prosp_leads SET situacao = v_sit, ia_pendente_desde = NULL,
      positiva_em = CASE WHEN v_sit IN ('positivo', 'cadastrou') THEN COALESCE(positiva_em, rx_prosp_agora()) ELSE positiva_em END,
      recusou_em = CASE WHEN v_sit = 'recusou' THEN COALESCE(recusou_em, rx_prosp_agora()) ELSE recusou_em END,
      cadastrou_em = CASE WHEN v_sit = 'cadastrou' THEN COALESCE(cadastrou_em, rx_prosp_agora()) ELSE cadastrou_em END,
      proximo_envio_em = CASE WHEN v_sit IN ('recusou', 'cadastrou', 'com_voce') THEN NULL ELSE proximo_envio_em END
    WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu', 'cliente') RETURNING * INTO l;
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (ou já saiu ou é cliente).')); END IF;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'marcar', 'id', l.id, 'depois', v_sit), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('situacao', l.situacao));

  ELSIF p_acao = 'prosp_lead_nao_contatar' THEN
    SELECT * INTO l FROM prosp_leads WHERE id = COALESCE(d->>'id', '');
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado.')); END IF;
    l := rx_prosp_sair(l.id, 'marcado_na_central');
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', 'nao_contatar', 'id', l.id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Não contatar, para sempre e em todas as campanhas.'), '🚫 Prospecção: lead ' || l.id || ' marcado para não contatar.');

  ELSIF p_acao IN ('prosp_lead_assumir', 'prosp_lead_devolver') THEN
    IF p_acao = 'prosp_lead_assumir' THEN
      UPDATE prosp_leads SET assumido_em = rx_prosp_agora(), ia_pendente_desde = NULL, proximo_envio_em = NULL,
        situacao = CASE WHEN situacao IN ('enviado', 'respondeu', 'positivo') THEN 'com_voce' ELSE situacao END
      WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu') RETURNING * INTO l;
    ELSE
      UPDATE prosp_leads SET assumido_em = NULL,
        situacao = CASE WHEN situacao = 'com_voce' THEN CASE WHEN positiva_em IS NOT NULL THEN 'positivo' WHEN respondeu_em IS NOT NULL THEN 'respondeu' ELSE 'enviado' END ELSE situacao END
      WHERE id = COALESCE(d->>'id', '') AND situacao NOT IN ('saiu') RETURNING * INTO l;
    END IF;
    IF l.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Lead não encontrado (ou já saiu).')); END IF;
    PERFORM rx_central_registrar('prosp_lead', jsonb_build_object('acao', CASE WHEN p_acao = 'prosp_lead_assumir' THEN 'assumir' ELSE 'devolver' END, 'id', l.id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('situacao', l.situacao, 'mensagem', CASE WHEN p_acao = 'prosp_lead_assumir'
      THEN 'A conversa é sua: a IA e os follow-ups pararam. Responda pelo celular do número.' ELSE 'A IA volta a responder na próxima mensagem do contato.' END));

  ELSIF p_acao = 'prosp_exportar' THEN
    v_filtro := CASE WHEN v_cj <> '' THEN v_cj WHEN v_cmp <> '' THEN v_cmp ELSE 'todos' END;
    SELECT 'codigo;nome;cidade;bairro;nicho;nota;avaliacoes;categoria;pontos;situacao;campanha;conjunto;anuncio;enviada;respondeu;positiva;cadastrou;pagou' || E'\n'
           || COALESCE(string_agg(array_to_string(ARRAY[ rx_prosp_csv(x.id), rx_prosp_csv(x.nome), rx_prosp_csv(x.cidade), rx_prosp_csv(x.bairro), rx_prosp_csv(x.nicho),
                rx_prosp_csv(replace(x.nota::text, '.', ',')), COALESCE(x.avaliacoes::text, ''), rx_prosp_csv(x.categoria), x.pontos::text, x.situacao, x.campanha_id, x.conjunto_id, COALESCE(x.anuncio_id, ''),
                COALESCE(to_char(x.enviada_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''), COALESCE(to_char(x.respondeu_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''),
                COALESCE(to_char(x.positiva_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''), COALESCE(to_char(x.cadastrou_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), ''),
                COALESCE(to_char(x.pagou_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD'), '')]::text[], ';', ''), E'\n' ORDER BY x.id), '')
      INTO v_csv FROM (SELECT * FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_sit = '' OR x.situacao = v_sit)
                        ORDER BY x.id LIMIT 5000) x;
    PERFORM rx_central_registrar('prosp_exportar', jsonb_build_object('filtro', v_filtro, 'situacao', v_sit), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('arquivo', 'leads-' || v_filtro || '.csv', 'csv', v_csv));

  ELSIF p_acao = 'prosp_relatorio' THEN
    o := rx_prosp_relatorio(d);
    IF o ? 'erro' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', o->>'erro')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', o));
  END IF;
  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;

-- ============================================================ rx_central_prosp (sql/031) com o motor
-- Cópia inteira da rx_central_prosp do sql/031 com duas mudanças: (1) as ações do motor (rx_prosp_acoes_motor) vão para a
-- rx_central_prosp_motor, em vez de responder "chega com o motor"; (2) a tela inicial traz os resultados dos últimos 7
-- dias (rx_prosp_resumo_inicio) no lugar de "resultados": NULL. Um SQL futuro que mexer nela precisa partir desta versão.

-- Telas e edições da prospecção na Central. Chamada só pela rx_central, depois da sessão e do nível de confirmação.
-- Chaves: tela_prospeccao (telas), editar_prospeccao (campanhas, conjuntos, anúncios, regras, custos, anotações,
-- relatórios) e editar_numeros_prospeccao (números). Nunca devolve token, segredo, telefone ou QR (o QR vem do 54,
-- direto na resposta do 04). A Central NUNCA lista instâncias da Evolution: só as linhas de prosp_numeros ("prospec-…").
CREATE OR REPLACE FUNCTION rx_central_prosp(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  TELAS CONSTANT text[] := ARRAY['prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead', 'prosp_relatorio', 'prosp_buscas'];
  v_chave text; r jsonb; o jsonb; n prosp_numeros; v_id text; v_tipo text := COALESCE(d->>'tipo', ''); v_valor text := upper(COALESCE(d->>'valor', ''));
  v_ped bigint; v_txt text; v_num int; v_cont int; x jsonb; v_reg prosp_regras; t jsonb := rx_prosp_travas();
BEGIN
  v_chave := CASE WHEN p_acao = ANY (TELAS) THEN 'tela_prospeccao'
                  WHEN p_acao LIKE 'prosp\_numero\_%' OR (p_acao = 'prosp_ligar' AND v_tipo = 'numero') THEN 'editar_numeros_prospeccao'
                  ELSE 'editar_prospeccao' END;
  IF rx_central_cfg('tela_prospeccao') <> 'SIM' THEN v_chave := 'tela_prospeccao'; END IF;
  IF rx_central_cfg(v_chave) <> 'SIM' THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('desligada', true, 'chave', v_chave, 'mensagem', 'Esta parte está desligada.'));
  END IF;
  IF p_acao = ANY (rx_prosp_acoes_motor()) THEN
    RETURN rx_central_prosp_motor(p_acao, d, p_sessao, p_ip, p_nav);
  END IF;
  IF p_acao IN ('prosp_ligar', 'prosp_encerrar', 'prosp_apagar_rascunho', 'prosp_duplicar', 'prosp_objeto', 'prosp_historico')
     AND v_tipo NOT IN ('campanha', 'conjunto', 'anuncio', 'numero') THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.'));
  END IF;
  IF v_tipo = 'numero' AND p_acao NOT IN ('prosp_ligar') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.')); END IF;

  -- ---------------------------------------------------------------- telas
  IF p_acao = 'prosp_inicio' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object(
      'campanhas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'situacao', c.situacao, 'versao', c.versao, 'atualizada_em', c.atualizada_em,
          'conjuntos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', j.id, 'nome', j.nome, 'situacao', j.situacao, 'versao', j.versao, 'pausa_motivo', j.pausa_motivo,
              'numero', (SELECT jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'situacao', nn.situacao) FROM prosp_numeros nn WHERE nn.id = j.numero_id),
              'anuncios', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', a.id, 'nome', a.nome, 'situacao', a.situacao, 'versao', a.versao, 'pausa_motivo', a.pausa_motivo) ORDER BY a.id), '[]') FROM prosp_anuncios a WHERE a.conjunto_id = j.id))
            ORDER BY j.id), '[]') FROM prosp_conjuntos j WHERE j.campanha_id = c.id)) ORDER BY c.atualizada_em DESC), '[]') FROM prosp_campanhas c),
      'numeros', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'nome', nn.nome, 'situacao', nn.situacao, 'ligado', nn.ligado, 'teto_hoje', rx_prosp_teto_numero(nn)) ORDER BY nn.id), '[]') FROM prosp_numeros nn WHERE nn.situacao <> 'apagado'),
      'chaves', jsonb_build_object('prosp_busca', rx_central_cfg('prosp_busca'), 'prosp_ia', rx_central_cfg('prosp_ia'), 'prosp_disparo', rx_central_cfg('prosp_disparo'),
        'prosp_politica_v10', rx_central_cfg('prosp_politica_v10'), 'prosp_balanceamento', rx_central_cfg('prosp_balanceamento')),
      'nao_contatar', (SELECT count(*) FROM prosp_nao_contatar),
      'resultados', rx_prosp_resumo_inicio(), 'travas', t)));

  ELSIF p_acao = 'prosp_objeto' THEN
    IF COALESCE(d->>'id', '') = '' THEN
      RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('objeto', NULL, 'config', rx_prosp_padrao(v_tipo), 'versoes', '[]'::jsonb, 'travas', t)));
    END IF;
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('objeto', o, 'config', rx_prosp_config(v_tipo, d->>'id'), 'travas', t,
      'versoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('versao', versao, 'criada_em', criada_em, 'criada_por', criada_por, 'motivo', motivo) ORDER BY versao DESC), '[]')
                    FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id'))));

  ELSIF p_acao = 'prosp_historico' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    v_num := CASE WHEN COALESCE(d->>'versao', '') ~ '^\d{1,6}$' THEN (d->>'versao')::int ELSE (o->>'versao')::int END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('versao', v_num, 'mudancas', rx_prosp_diferenca(
      (SELECT config FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id' AND versao = v_num - 1),
      (SELECT config FROM prosp_versoes WHERE tipo = v_tipo AND objeto_id = d->>'id' AND versao = v_num)))));

  ELSIF p_acao = 'prosp_numeros' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('travas', t,
      'numeros', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', nn.id, 'instancia', nn.instancia, 'nome', nn.nome, 'situacao', nn.situacao, 'desde', nn.situacao_desde,
          'ligado', nn.ligado, 'verificado_em', nn.verificado_em, 'aquecimento_inicio', nn.aquecimento_inicio, 'teto_dia', nn.teto_dia, 'teto_hoje', rx_prosp_teto_numero(nn),
          'token_aceito', nn.token_aceito, 'token_testado_em', nn.token_testado_em,
          'conjuntos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', j.id, 'nome', j.nome, 'situacao', j.situacao) ORDER BY j.id), '[]') FROM prosp_conjuntos j WHERE j.numero_id = nn.id AND j.situacao <> 'encerrado'),
          'ultimo_pedido', (SELECT jsonb_build_object('acao', p.acao, 'criado_em', p.criado_em, 'ok', p.ok, 'resumo', p.resumo) FROM prosp_numeros_pedidos p WHERE p.numero_id = nn.id ORDER BY p.id DESC LIMIT 1))
        ORDER BY nn.situacao = 'apagado', nn.id), '[]') FROM prosp_numeros nn))));

  ELSIF p_acao = 'prosp_regras' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('regras', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', g.id, 'fixa', g.fixa, 'ligada', g.ligada,
      'nivel', g.nivel, 'alvo_id', g.alvo_id, 'metrica', g.metrica, 'operador', g.operador, 'valor', g.valor, 'depois_de', g.depois_de, 'janela_dias', g.janela_dias, 'acao', g.acao,
      'disparos_30d', (SELECT count(*) FROM prosp_regras_disparos x WHERE x.regra_id = g.id AND x.criado_em > now() - interval '30 days')) ORDER BY g.fixa DESC, g.id), '[]') FROM prosp_regras g))));

  -- ---------------------------------------------------------------- campanhas, conjuntos e anúncios
  ELSIF p_acao IN ('prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar') THEN
    v_tipo := split_part(p_acao, '_', 2);
    r := rx_prosp_salvar(v_tipo, d, p_nav);
    IF NOT (r->>'ok')::boolean THEN RETURN rx_prosp_resp(false, r - 'ok'); END IF;
    PERFORM rx_central_registrar('prosp_salvar', jsonb_build_object('tipo', v_tipo, 'id', r->>'id', 'versao', (r->>'versao')::int,
      'campos', (SELECT COALESCE(jsonb_agg(m->>0), '[]') FROM jsonb_array_elements(r->'mudancas') m)), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', r->>'id', 'versao', (r->>'versao')::int, 'mudancas', r->'mudancas', 'mensagem', 'Salvo (versão ' || (r->>'versao') || ').'),
      '✏️ Prospecção: ' || (r->>'id') || ' salvo (versão ' || (r->>'versao') || ').');

  ELSIF p_acao = 'prosp_duplicar' THEN
    v_id := rx_prosp_duplicar(v_tipo, d->>'id', NULL, p_nav);
    IF v_id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    PERFORM rx_central_registrar('prosp_duplicar', jsonb_build_object('tipo', v_tipo, 'de', d->>'id', 'para', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_id, 'mensagem', 'Cópia criada em rascunho: ' || v_id || '.'));

  ELSIF p_acao = 'prosp_ligar' THEN
    IF v_valor NOT IN ('SIM', 'NAO') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    IF v_tipo = 'numero' THEN
      SELECT * INTO n FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END FOR UPDATE;
      IF n.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Número não encontrado.')); END IF;
      IF v_valor = 'SIM' AND n.situacao <> 'conectado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Só dá para ligar um número conectado.')); END IF;
      UPDATE prosp_numeros SET ligado = (v_valor = 'SIM') WHERE id = n.id;
      PERFORM rx_central_registrar('prosp_ligar', jsonb_build_object('tipo', 'numero', 'id', n.instancia, 'antes', n.ligado, 'depois', v_valor = 'SIM'), p_ip, p_nav, p_sessao);
      RETURN rx_prosp_resp(true, jsonb_build_object('antes', CASE WHEN n.ligado THEN 'SIM' ELSE 'NAO' END, 'depois', v_valor),
        CASE WHEN v_valor = 'SIM' THEN '▶️' ELSE '⏸️' END || ' Prospecção: número ' || n.instancia || CASE WHEN v_valor = 'SIM' THEN ' ligado.' ELSE ' pausado.' END);
    END IF;
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei.')); END IF;
    IF o->>'situacao' IN ('encerrada', 'encerrado') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Encerrado não volta: duplique para usar de novo.')); END IF;
    v_txt := CASE WHEN v_valor = 'NAO' THEN CASE WHEN o->>'situacao' IN ('ativa', 'ativo') THEN CASE v_tipo WHEN 'campanha' THEN 'pausada' ELSE 'pausado' END ELSE o->>'situacao' END
                  ELSE CASE v_tipo WHEN 'campanha' THEN 'ativa' ELSE 'ativo' END END;
    IF v_txt = o->>'situacao' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Já está ' || v_txt || '.')); END IF;
    IF v_tipo = 'conjunto' AND v_valor = 'SIM' AND rx_prosp_obj('campanha', o->>'pai')->>'situacao' = 'encerrada' THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A campanha está encerrada.'));
    END IF;
    IF v_tipo = 'campanha' THEN UPDATE prosp_campanhas SET situacao = v_txt, atualizada_em = now() WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN UPDATE prosp_conjuntos SET situacao = v_txt, pausa_motivo = '', atualizado_em = now() WHERE id = o->>'id';
    ELSE UPDATE prosp_anuncios SET situacao = v_txt, pausa_motivo = '', atualizado_em = now() WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_ligar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id', 'antes', o->>'situacao', 'depois', v_txt), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', o->>'situacao', 'depois', v_txt),
      CASE WHEN v_valor = 'SIM' THEN '▶️' ELSE '⏸️' END || ' Prospecção: ' || (o->>'id') || ' ' || v_txt || '.');

  ELSIF p_acao = 'prosp_encerrar' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL OR o->>'situacao' IN ('encerrada', 'encerrado') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Não encontrei (ou já está encerrado).')); END IF;
    IF v_tipo = 'campanha' THEN
      UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE conjunto_id IN (SELECT id FROM prosp_conjuntos WHERE campanha_id = o->>'id');
      UPDATE prosp_conjuntos SET situacao = 'encerrado', atualizado_em = now() WHERE campanha_id = o->>'id';
      UPDATE prosp_campanhas SET situacao = 'encerrada', atualizada_em = now() WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN
      UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE conjunto_id = o->>'id';
      UPDATE prosp_conjuntos SET situacao = 'encerrado', atualizado_em = now() WHERE id = o->>'id';
    ELSE UPDATE prosp_anuncios SET situacao = 'encerrado', atualizado_em = now() WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_encerrar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id', 'antes', o->>'situacao'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', (o->>'id') || ' encerrado.'), '⏹️ Prospecção: ' || (o->>'id') || ' encerrado.');

  ELSIF p_acao = 'prosp_apagar_rascunho' THEN
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NULL OR o->>'situacao' <> 'rascunho' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Só dá para apagar rascunho.')); END IF;
    IF EXISTS (SELECT 1 FROM prosp_leads WHERE (v_tipo = 'campanha' AND campanha_id = o->>'id') OR (v_tipo = 'conjunto' AND conjunto_id = o->>'id') OR (v_tipo = 'anuncio' AND anuncio_id = o->>'id'))
       OR (v_tipo = 'campanha' AND EXISTS (SELECT 1 FROM prosp_conjuntos WHERE campanha_id = o->>'id' AND situacao <> 'rascunho'))
       OR (v_tipo = 'conjunto' AND EXISTS (SELECT 1 FROM prosp_anuncios WHERE conjunto_id = o->>'id' AND situacao <> 'rascunho')) THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tem algo ligado ou com leads dentro: encerre em vez de apagar.'));
    END IF;
    DELETE FROM prosp_versoes WHERE (tipo = v_tipo AND objeto_id = o->>'id')
       OR (v_tipo = 'campanha' AND tipo = 'conjunto' AND objeto_id IN (SELECT id FROM prosp_conjuntos WHERE campanha_id = o->>'id'))
       OR (v_tipo IN ('campanha', 'conjunto') AND tipo = 'anuncio' AND objeto_id IN (SELECT a.id FROM prosp_anuncios a JOIN prosp_conjuntos j ON j.id = a.conjunto_id
                                                                                      WHERE j.id = o->>'id' OR j.campanha_id = o->>'id'));
    IF v_tipo = 'campanha' THEN DELETE FROM prosp_campanhas WHERE id = o->>'id';
    ELSIF v_tipo = 'conjunto' THEN DELETE FROM prosp_conjuntos WHERE id = o->>'id';
    ELSE DELETE FROM prosp_anuncios WHERE id = o->>'id'; END IF;
    PERFORM rx_central_registrar('prosp_apagar', jsonb_build_object('tipo', v_tipo, 'id', o->>'id'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Rascunho apagado.'));

  -- ---------------------------------------------------------------- números de WhatsApp (pedidos ao 54)
  ELSIF p_acao = 'prosp_numero_criar' THEN
    v_txt := btrim(COALESCE(d->>'nome', ''));
    IF length(v_txt) NOT BETWEEN 3 AND 40 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nome: de 3 a 40 letras.')); END IF;
    IF (SELECT count(*) FROM prosp_numeros WHERE situacao <> 'apagado') >= 5 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'No máximo 5 números de prospecção ao mesmo tempo.'));
    END IF;
    LOOP
      v_id := 'prospec-' || lpad(nextval('prosp_seq_numero')::text, 2, '0');
      EXIT WHEN NOT EXISTS (SELECT 1 FROM prosp_numeros WHERE instancia = v_id)
            AND NOT EXISTS (SELECT 1 FROM cadastro WHERE lower(btrim(instancia_evolution)) = v_id);
    END LOOP;
    INSERT INTO prosp_numeros (instancia, nome) VALUES (v_id, v_txt) RETURNING id INTO v_num;
    v_ped := rx_prosp_pedir(v_num, 'criar', p_sessao);
    PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', 'criar', 'instancia', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('numero', jsonb_build_object('id', v_num, 'instancia', v_id), 'mensagem', 'Número ' || v_id || ' criado. Leia o código no celular.'),
      '📱 Central RXSync: número de prospecção ' || v_id || ' criado.') || jsonb_build_object('pedido_numero', v_ped);

  ELSIF p_acao IN ('prosp_numero_qr', 'prosp_numero_situacao', 'prosp_numero_desconectar', 'prosp_numero_apagar', 'prosp_numero_webhook', 'prosp_numero_teto') THEN
    SELECT * INTO n FROM prosp_numeros WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END;
    IF n.id IS NULL OR n.situacao = 'apagado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Número não encontrado (ou já apagado).')); END IF;
    IF p_acao = 'prosp_numero_teto' THEN
      IF COALESCE(d->>'teto', '') <> '' AND (d->>'teto' !~ '^\d{1,3}$' OR (d->>'teto')::int NOT BETWEEN 1 AND (t->>'teto_numero_dia')::int) THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Teto: de 1 a ' || (t->>'teto_numero_dia') || ' (vazio = só o aquecimento).'));
      END IF;
      UPDATE prosp_numeros SET teto_dia = NULLIF(d->>'teto', '')::int WHERE id = n.id;
      PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', 'teto', 'instancia', n.instancia, 'antes', n.teto_dia, 'depois', NULLIF(d->>'teto', '')), p_ip, p_nav, p_sessao);
      RETURN rx_prosp_resp(true, jsonb_build_object('antes', n.teto_dia, 'depois', NULLIF(d->>'teto', '')), '🎚️ Prospecção: teto do número ' || n.instancia || ' mudado.');
    END IF;
    v_txt := CASE p_acao WHEN 'prosp_numero_qr' THEN CASE WHEN n.situacao = 'novo' THEN 'criar' ELSE 'qr' END WHEN 'prosp_numero_situacao' THEN 'situacao'
             WHEN 'prosp_numero_desconectar' THEN 'desconectar' WHEN 'prosp_numero_apagar' THEN 'apagar' ELSE 'webhook' END;
    IF v_txt IN ('qr', 'desconectar', 'webhook') AND n.situacao = 'novo' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Este número ainda não foi criado na Evolution: toque em "Mostrar o código".')); END IF;
    BEGIN
      v_ped := rx_prosp_pedir(n.id, v_txt, p_sessao);
    EXCEPTION WHEN raise_exception THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', SQLERRM));
    END;
    IF v_txt = 'desconectar' THEN UPDATE prosp_numeros SET ligado = false WHERE id = n.id; END IF;
    IF v_txt <> 'situacao' THEN
      PERFORM rx_central_registrar('prosp_numero', jsonb_build_object('acao', v_txt, 'instancia', n.instancia), p_ip, p_nav, p_sessao);
    END IF;
    RETURN rx_prosp_resp(true, jsonb_build_object('numero', jsonb_build_object('id', n.id, 'instancia', n.instancia)),
      CASE v_txt WHEN 'desconectar' THEN '🔌 Central RXSync: número ' || n.instancia || ' desconectado.' WHEN 'apagar' THEN '🗑️ Central RXSync: número ' || n.instancia || ' apagado.'
                 WHEN 'webhook' THEN '🔗 Central RXSync: webhook do número ' || n.instancia || ' configurado de novo.' ELSE '' END) || jsonb_build_object('pedido_numero', v_ped);

  -- ---------------------------------------------------------------- regras, anotações, custos e relatórios
  ELSIF p_acao = 'prosp_regra_salvar' THEN
    IF COALESCE(d->>'id', '') <> '' THEN
      SELECT * INTO v_reg FROM prosp_regras WHERE id = CASE WHEN d->>'id' ~ '^\d{1,9}$' THEN (d->>'id')::int END;
      IF v_reg.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra não encontrada.')); END IF;
      IF v_reg.fixa THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra fixa de segurança: não muda.')); END IF;
    END IF;
    IF COALESCE(d->>'nivel', '') NOT IN ('anuncio', 'conjunto', 'campanha', 'numero')
       OR COALESCE(d->>'metrica', '') NOT IN ('pare', 'recusa', 'sem_entrega', 'falhas_seguidas', 'resposta', 'positiva', 'custo_resposta', 'custo_cadastro')
       OR COALESCE(d->>'operador', '') NOT IN ('>', '<') OR COALESCE(d->>'acao', '') NOT IN ('pausar', 'reduzir', 'avisar')
       OR rx_prosp_num(d->'valor') IS NULL OR rx_prosp_num(d->'valor') < 0
       OR COALESCE(d->>'depois_de', '0') !~ '^\d{1,6}$' OR COALESCE(d->>'janela_dias', '0') !~ '^\d{1,3}$' THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra incompleta: nível, métrica, passou de/abaixo de, valor, depois de N envios e ação (pausar, reduzir ou avisar).'));
    END IF;
    IF d->>'metrica' = 'pare' AND d->>'operador' = '>' AND rx_prosp_num(d->'valor') > (t->>'pare_regra_max')::numeric THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'O "pare" não pode ser configurado acima de ' || (t->>'pare_regra_max') || '% (trava).'));
    END IF;
    IF v_reg.id IS NULL THEN
      INSERT INTO prosp_regras (nivel, alvo_id, metrica, operador, valor, depois_de, janela_dias, acao)
      VALUES (d->>'nivel', left(COALESCE(d->>'alvo_id', ''), 20), d->>'metrica', d->>'operador', rx_prosp_num(d->'valor'), COALESCE(d->>'depois_de', '0')::int, COALESCE(d->>'janela_dias', '0')::int, d->>'acao')
      RETURNING * INTO v_reg;
    ELSE
      UPDATE prosp_regras SET nivel = d->>'nivel', alvo_id = left(COALESCE(d->>'alvo_id', ''), 20), metrica = d->>'metrica', operador = d->>'operador', valor = rx_prosp_num(d->'valor'),
        depois_de = COALESCE(d->>'depois_de', '0')::int, janela_dias = COALESCE(d->>'janela_dias', '0')::int, acao = d->>'acao', atualizada_em = now()
      WHERE id = v_reg.id RETURNING * INTO v_reg;
    END IF;
    PERFORM rx_central_registrar('prosp_regra', jsonb_build_object('id', v_reg.id, 'metrica', v_reg.metrica, 'valor', v_reg.valor, 'acao', v_reg.acao), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_reg.id, 'mensagem', 'Regra salva.'));

  ELSIF p_acao = 'prosp_regra_ligar' THEN
    SELECT * INTO v_reg FROM prosp_regras WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,9}$' THEN (d->>'id')::int END;
    IF v_reg.id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra não encontrada.')); END IF;
    IF v_reg.fixa THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Regra fixa de segurança: não desliga.')); END IF;
    IF v_valor NOT IN ('SIM', 'NAO') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    UPDATE prosp_regras SET ligada = (v_valor = 'SIM'), atualizada_em = now() WHERE id = v_reg.id;
    PERFORM rx_central_registrar('prosp_regra', jsonb_build_object('id', v_reg.id, 'antes', v_reg.ligada, 'depois', v_valor = 'SIM'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', CASE WHEN v_reg.ligada THEN 'SIM' ELSE 'NAO' END, 'depois', v_valor));

  ELSIF p_acao = 'prosp_anotar' THEN
    IF COALESCE(d->>'dia', '') !~ '^\d{4}-\d{2}-\d{2}$' OR length(btrim(COALESCE(d->>'texto', ''))) NOT BETWEEN 3 AND 500 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Anotação: dia (aaaa-mm-dd) e texto de 3 a 500 letras.'));
    END IF;
    INSERT INTO prosp_anotacoes (dia, texto, campanha_id) VALUES ((d->>'dia')::date, btrim(d->>'texto'), left(COALESCE(d->>'campanha_id', ''), 20));
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Anotado.'));

  ELSIF p_acao = 'prosp_custos_salvar' THEN
    IF jsonb_typeof(d->'itens') <> 'array' OR jsonb_array_length(d->'itens') = 0 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nada para salvar.')); END IF;
    FOR x IN SELECT value FROM jsonb_array_elements(d->'itens') LOOP
      IF COALESCE(x->>'tipo', '') NOT IN ('preco_credito_serpapi', 'preco_mil_tokens_entrada', 'preco_mil_tokens_saida', 'fixo_mensal')
         OR rx_prosp_num(x->'valor') IS NULL OR rx_prosp_num(x->'valor') < 0 OR rx_prosp_num(x->'valor') > 100000 THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Custo inválido (tipo ou valor).'));
      END IF;
      INSERT INTO prosp_custos (tipo, valor, descricao) VALUES (x->>'tipo', rx_prosp_num(x->'valor'), left(btrim(COALESCE(x->>'descricao', '')), 120))
      ON CONFLICT (tipo) DO UPDATE SET valor = EXCLUDED.valor, descricao = EXCLUDED.descricao, atualizado_em = now();
    END LOOP;
    PERFORM rx_central_registrar('prosp_custos', jsonb_build_object('itens', d->'itens'), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Custos salvos.'));

  ELSIF p_acao = 'prosp_relatorio_salvar' THEN
    IF length(btrim(COALESCE(d->>'nome', ''))) NOT BETWEEN 3 AND 40 OR jsonb_typeof(d->'config') <> 'object' OR length((d->'config')::text) > 4000 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Relatório: nome de 3 a 40 letras e colunas válidas.'));
    END IF;
    INSERT INTO prosp_relatorios (nome, config) VALUES (btrim(d->>'nome'), d->'config')
    ON CONFLICT (nome) DO UPDATE SET config = EXCLUDED.config, atualizado_em = now();
    RETURN rx_prosp_resp(true, jsonb_build_object('mensagem', 'Colunas salvas.'));
  END IF;

  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;
