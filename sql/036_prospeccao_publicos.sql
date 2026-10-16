-- 036_prospeccao_publicos.sql
-- O que é: PÚBLICOS na prospecção (DEC-088), independentes da campanha, como no Meta Ads. O público guarda a busca no Google
--   Maps (todos os filtros que ficavam no conjunto), os contatos achados e quem foi tirado à mão. O conjunto deixa de buscar
--   e ESCOLHE um ou mais públicos do mesmo fuso; a entrega e os anúncios continuam no conjunto, e o sorteio também.
--   1. Contato = um negócio achado (uma linha por telefone, mesmo em vários públicos). Quem nunca recebeu mensagem é
--      apagado 90 dias depois de encontrado, mesmo estando num público, e achar de novo não reinicia a data.
--   2. Lead = o contato no momento em que um conjunto o pega para mandar mensagem (rx_prosp_lote). O telefone continua
--      único em prosp_leads: o mesmo contato nunca fica em dois conjuntos.
--   3. No envio, tudo é conferido de novo: "não contatar", clientes, demonstração e mini teste, órgãos públicos (agora
--      também no envio), 60 dias entre campanhas e o fuso.
--   4. Créditos do SerpAPI por público no mês e um teto geral do mês (prosp_ajustes, editável na Central em nível 2).
--   5. Medição por público (leads, mensagens e foto do dia ganham o público).
--   6. Migração: cada conjunto que tinha busca ganha um público com ela; os leads que nunca receberam mensagem viram
--      contatos (os "na fila" selecionados, os "para aprovar" tirados), sem mudar o prazo; nada é apagado.
-- Quem usa: workflows 50 (busca), 51 (lote), 53 (limpeza e foto do dia) e 04 (Central). As consultas dos workflows não mudam.
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE, e a migração só pega o que ainda está no formato antigo).
-- Funções copiadas (só o trecho marcado "sql/036" muda; um SQL futuro que mexer nelas parte desta versão):
--   rx_central (sql/035), rx_central_prosp e rx_central_prosp_motor (sql/032), rx_central_niveis, rx_central_nivel,
--   rx_prosp_padrao, rx_prosp_validar, rx_prosp_obj, rx_prosp_salvar e rx_prosp_duplicar (sql/031), rx_central_leituras
--   (sql/035), rx_prosp_busca_gravar (sql/034) e rx_prosp_buscas_agendar, rx_prosp_busca_proxima, rx_prosp_lote,
--   rx_prosp_limpar, rx_prosp_contar, rx_prosp_foto_dia, rx_prosp_relatorio e rx_prosp_lead_tela (sql/032).

-- ============================================================ tabelas e colunas

CREATE SEQUENCE IF NOT EXISTS prosp_seq_publico;

CREATE TABLE IF NOT EXISTS prosp_publicos (
  id            text        PRIMARY KEY,                       -- PB-0001
  nome          text        NOT NULL,                          -- nome do público
  situacao      text        NOT NULL DEFAULT 'ativo'           -- ativo ou arquivado (arquivado não busca nem entrega)
                  CHECK (situacao IN ('ativo', 'arquivado')),
  versao        int         NOT NULL DEFAULT 1,                -- versão da configuração em uso (prosp_versoes, tipo publico)
  duplicado_de  text        NOT NULL DEFAULT '',               -- de qual público veio a cópia
  criado_em     timestamptz NOT NULL DEFAULT now(),            -- quando foi criado
  atualizado_em timestamptz NOT NULL DEFAULT now()             -- última mudança
);

CREATE TABLE IF NOT EXISTS prosp_contatos (
  id              bigserial   PRIMARY KEY,                     -- número do contato
  place_id        text,                                        -- identificador do negócio no Google (não duplicar)
  nome            text        NOT NULL DEFAULT '',             -- nome do negócio
  telefone        text        NOT NULL,                        -- número completo, só dígitos (55 + DDD + 9 + 8)
  cidade          text        NOT NULL DEFAULT '',             -- cidade
  bairro          text        NOT NULL DEFAULT '',             -- bairro
  uf              text        NOT NULL DEFAULT '',             -- estado (do endereço do Maps; o endereço não é guardado)
  nicho           text        NOT NULL DEFAULT '',             -- nicho (termo da busca)
  nota            numeric(2,1),                                -- nota no Maps no dia em que foi encontrado
  avaliacoes      int,                                         -- nº de avaliações no dia em que foi encontrado
  categoria       text        NOT NULL DEFAULT '',             -- categoria do Maps
  pontos          int         NOT NULL DEFAULT 0,              -- pontuação (0 a 100)
  numero_revisar  boolean     NOT NULL DEFAULT false,          -- telefone de 10 dígitos que pode ser celular antigo (sem o 9)
  origem_telefone text        NOT NULL DEFAULT 'maps',         -- maps ou wame (link wa.me do campo "site" do Maps)
  encontrado_em   timestamptz NOT NULL DEFAULT now(),          -- a PRIMEIRA vez que foi encontrado (achar de novo não muda)
  apagar_em       date        NOT NULL                         -- encontrado + 90 dias (Política v10, seção 8)
);
CREATE UNIQUE INDEX IF NOT EXISTS prosp_contatos_telefone_idx ON prosp_contatos (telefone);
CREATE UNIQUE INDEX IF NOT EXISTS prosp_contatos_place_idx ON prosp_contatos (place_id) WHERE place_id IS NOT NULL AND place_id <> '';
CREATE INDEX IF NOT EXISTS prosp_contatos_apagar_idx ON prosp_contatos (apagar_em);

CREATE TABLE IF NOT EXISTS prosp_publico_contatos (
  publico_id  text        NOT NULL REFERENCES prosp_publicos(id) ON DELETE CASCADE,  -- o público
  contato_id  bigint      NOT NULL REFERENCES prosp_contatos(id) ON DELETE CASCADE,  -- o contato (sai junto com ele)
  selecionado boolean     NOT NULL DEFAULT true,               -- false = tirado à mão (não recebe mensagem por este público)
  busca_id    bigint,                                          -- busca que o trouxe para este público (vazio = cópia ou migração)
  entrou_em   timestamptz NOT NULL DEFAULT now(),              -- quando entrou neste público
  mudou_em    timestamptz,                                     -- última vez que foi tirado ou posto de volta
  PRIMARY KEY (publico_id, contato_id)
);
CREATE INDEX IF NOT EXISTS prosp_publico_contatos_contato_idx ON prosp_publico_contatos (contato_id);

CREATE TABLE IF NOT EXISTS prosp_ajustes (
  chave         text        PRIMARY KEY CHECK (chave IN ('creditos_mes_total')), -- creditos_mes_total = teto geral do SerpAPI no mês
  valor         numeric     NOT NULL CHECK (valor >= 0),         -- o valor (créditos)
  atualizado_em timestamptz NOT NULL DEFAULT now()               -- última mudança
);
INSERT INTO prosp_ajustes (chave, valor) VALUES ('creditos_mes_total', 300) ON CONFLICT (chave) DO NOTHING;

ALTER TABLE prosp_versoes DROP CONSTRAINT IF EXISTS prosp_versoes_tipo_check;
ALTER TABLE prosp_versoes ADD CONSTRAINT prosp_versoes_tipo_check CHECK (tipo IN ('campanha', 'conjunto', 'anuncio', 'publico'));

ALTER TABLE prosp_buscas ADD COLUMN IF NOT EXISTS publico_id text REFERENCES prosp_publicos(id);   -- o público (o conjunto fica só no histórico)
ALTER TABLE prosp_buscas ALTER COLUMN conjunto_id DROP NOT NULL;
CREATE INDEX IF NOT EXISTS prosp_buscas_publico_idx ON prosp_buscas (publico_id, pedida_em DESC);
ALTER TABLE prosp_leads ADD COLUMN IF NOT EXISTS publico_id text NOT NULL DEFAULT '';          -- público de onde veio o lead (medição)
ALTER TABLE prosp_mensagens ADD COLUMN IF NOT EXISTS publico_id text NOT NULL DEFAULT '';      -- público do lead (medição; 25 meses)
ALTER TABLE prosp_indicadores_dia ADD COLUMN IF NOT EXISTS publico_id text NOT NULL DEFAULT ''; -- público (foto do dia)
ALTER TABLE prosp_indicadores_dia DROP CONSTRAINT IF EXISTS prosp_indicadores_dia_pkey;
ALTER TABLE prosp_indicadores_dia ADD PRIMARY KEY (dia, campanha_id, conjunto_id, anuncio_id, numero_id, publico_id);

-- A mensagem leva o público do lead (para os relatórios por público, mesmo depois que o lead sai no prazo).
CREATE OR REPLACE FUNCTION rx_prosp_mensagem_publico() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(NEW.publico_id, '') = '' AND NEW.lead_id IS NOT NULL THEN
    NEW.publico_id := COALESCE((SELECT publico_id FROM prosp_leads WHERE id = NEW.lead_id), '');
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS prosp_mensagens_publico ON prosp_mensagens;
CREATE TRIGGER prosp_mensagens_publico BEFORE INSERT ON prosp_mensagens FOR EACH ROW EXECUTE FUNCTION rx_prosp_mensagem_publico();

-- ============================================================ ajudantes

-- Grupo de fuso (diferença para o UTC). O Brasil não tem horário de verão desde 2019.
CREATE OR REPLACE FUNCTION rx_prosp_fuso_grupo(p_fuso text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p_fuso = 'America/Rio_Branco' THEN '-5'
              WHEN p_fuso IN ('America/Manaus', 'America/Boa_Vista', 'America/Porto_Velho', 'America/Cuiaba', 'America/Campo_Grande') THEN '-4'
              WHEN p_fuso = 'America/Noronha' THEN '-2' ELSE '-3' END;
$$;
-- Grupo de fuso de um estado (vazio = não sei). O Amazonas tem uma pontinha a -5; aqui vale a capital (-4).
CREATE OR REPLACE FUNCTION rx_prosp_uf_grupo(p_uf text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p_uf = 'AC' THEN '-5' WHEN p_uf IN ('AM', 'RR', 'RO', 'MT', 'MS') THEN '-4'
              WHEN p_uf ~ '^[A-Z]{2}$' AND p_uf IN ('AL','AP','BA','CE','DF','ES','GO','MA','MG','PA','PB','PE','PI','PR','RJ','RN','RS','SC','SE','SP','TO') THEN '-3' ELSE '' END;
$$;

-- Créditos do SerpAPI gastos neste mês: por público e no total.
CREATE OR REPLACE FUNCTION rx_prosp_creditos_publico_mes(p_publico text) RETURNS int LANGUAGE sql STABLE AS $$
  SELECT COALESCE(sum(b.creditos), 0)::int FROM prosp_buscas b
   WHERE b.publico_id = p_publico AND date_trunc('month', b.pedida_em AT TIME ZONE 'America/Sao_Paulo') = date_trunc('month', rx_prosp_agora() AT TIME ZONE 'America/Sao_Paulo');
$$;
CREATE OR REPLACE FUNCTION rx_prosp_creditos_total_mes() RETURNS int LANGUAGE sql STABLE AS $$
  SELECT COALESCE(sum(b.creditos), 0)::int FROM prosp_buscas b
   WHERE date_trunc('month', b.pedida_em AT TIME ZONE 'America/Sao_Paulo') = date_trunc('month', rx_prosp_agora() AT TIME ZONE 'America/Sao_Paulo');
$$;
CREATE OR REPLACE FUNCTION rx_prosp_creditos_teto() RETURNS int LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT valor FROM prosp_ajustes WHERE chave = 'creditos_mes_total'), 0)::int;
$$;

-- Conjuntos (não encerrados) que usam o público, pela versão em uso de cada um.
CREATE OR REPLACE FUNCTION rx_prosp_publico_conjuntos(p_publico text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', j.id, 'nome', j.nome, 'situacao', j.situacao, 'campanha_id', j.campanha_id,
           'ativo', j.situacao = 'ativo' AND c.situacao = 'ativa') ORDER BY j.id), '[]')
    FROM prosp_conjuntos j JOIN prosp_campanhas c ON c.id = j.campanha_id
   WHERE j.situacao <> 'encerrado' AND COALESCE(rx_prosp_config('conjunto', j.id)->'publicos', '[]') ? p_publico;
$$;
-- Algum conjunto ativo (de campanha ativa) usa o público?
CREATE OR REPLACE FUNCTION rx_prosp_publico_em_uso(p_publico text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM jsonb_array_elements(rx_prosp_publico_conjuntos(p_publico)) x WHERE (x->>'ativo')::boolean);
$$;

-- Situação de um contato num público, para a Central e para as contagens. Ordem: bloqueado para sempre (não contatar,
-- cliente, demonstração, órgão público), tirado à mão, já é lead (em conjunto ou abordado), abordado há menos de 60 dias,
-- disponível. Conferido de novo no envio (rx_prosp_lote).
CREATE OR REPLACE FUNCTION rx_prosp_contato_situacao(c prosp_contatos, p_selecionado boolean) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN rx_prosp_tel_excluido(c.telefone) IS NOT NULL THEN rx_prosp_tel_excluido(c.telefone)
    WHEN rx_prosp_orgao_publico(c.nome, c.categoria) THEN 'orgao_publico'
    WHEN NOT p_selecionado THEN 'tirado'
    WHEN EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone AND l.situacao IN ('na_fila', 'para_aprovar', 'enviado', 'respondeu', 'positivo', 'com_voce')) THEN 'em_conjunto'
    WHEN EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone) THEN 'abordado'
    WHEN EXISTS (SELECT 1 FROM prosp_abordados a WHERE a.resumo = rx_prosp_tel_resumo(c.telefone)
                  AND a.ultima > rx_prosp_hoje() - (rx_prosp_travas()->>'outra_campanha_dias_min')::int) THEN 'abordado'
    ELSE 'disponivel' END;
$$;

-- Números de um público (tamanho, disponíveis, em conjuntos, tirados, quantos expiram em 7 dias e em quantos dias).
CREATE OR REPLACE FUNCTION rx_prosp_publico_numeros(p_publico text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH s AS (SELECT c.apagar_em, rx_prosp_contato_situacao(c, pc.selecionado) AS sit,
                    EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone) AS lead
               FROM prosp_publico_contatos pc JOIN prosp_contatos c ON c.id = pc.contato_id WHERE pc.publico_id = p_publico)
  SELECT jsonb_build_object('tamanho', count(*), 'disponiveis', count(*) FILTER (WHERE sit = 'disponivel'),
    'em_conjunto', count(*) FILTER (WHERE sit = 'em_conjunto'), 'abordados', count(*) FILTER (WHERE sit = 'abordado'),
    'tirados', count(*) FILTER (WHERE sit = 'tirado'), 'bloqueados', count(*) FILTER (WHERE sit IN ('nao_contatar', 'cliente', 'demonstracao', 'orgao_publico')),
    'expiram_7d', count(*) FILTER (WHERE NOT lead AND apagar_em <= rx_prosp_hoje() + 7),
    'expira_em_dias', min(apagar_em - rx_prosp_hoje()) FILTER (WHERE NOT lead AND apagar_em <= rx_prosp_hoje() + 7))
  FROM s;
$$;

-- Contato para a tela: nunca o telefone inteiro (só os 4 últimos dígitos).
CREATE OR REPLACE FUNCTION rx_prosp_contato_tela(c prosp_contatos, pc prosp_publico_contatos) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', c.id, 'nome', c.nome, 'telefone_fim', '•••• ' || right(c.telefone, 4), 'cidade', c.cidade, 'bairro', c.bairro, 'uf', c.uf,
    'nicho', c.nicho, 'nota', c.nota, 'avaliacoes', c.avaliacoes, 'categoria', c.categoria, 'pontos', c.pontos, 'numero_revisar', c.numero_revisar,
    'origem_telefone', c.origem_telefone, 'encontrado_em', c.encontrado_em, 'apagar_em', c.apagar_em, 'expira_em_dias', c.apagar_em - rx_prosp_hoje(),
    'selecionado', pc.selecionado, 'entrou_em', pc.entrou_em, 'mudou_em', pc.mudou_em, 'situacao', rx_prosp_contato_situacao(c, pc.selecionado),
    'lead', (SELECT jsonb_build_object('id', l.id, 'conjunto_id', l.conjunto_id, 'situacao', l.situacao, 'enviada_em', l.enviada_em) FROM prosp_leads l WHERE l.telefone = c.telefone));
$$;

-- ============================================================ padrões e conferência (cópias do sql/031)

-- Configuração padrão de cada camada (cópia do sql/031). sql/036: o conjunto perde a busca, a qualificação, as redes e os
-- concorrentes (foram para o público) e ganha a lista de públicos; o público é novo.
CREATE OR REPLACE FUNCTION rx_prosp_padrao(p_tipo text) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_tipo
  WHEN 'campanha' THEN jsonb_build_object(
    'marca', '', 'produto', '', 'objetivo', 'positiva', 'link_agenda', '', 'orcamento_msgs_dia', 40, 'creditos_mes', 120,
    'inicio', '', 'fim', '', 'limite_total', 2000, 'atribuicao_dias', 30,
    'ia', jsonb_build_object('ligada', true, 'tom', 'próximo, curto, sem pressão', 'objetivo_texto', 'levar ao teste grátis pelo link',
      'objecoes', '[]'::jsonb, 'nunca_dizer', '[]'::jsonb, 'passar_para_voce', 'quando pedir uma pessoa, orçamento personalizado ou contrato',
      'tamanho_max', 350, 'regras_escrita', jsonb_build_array('sem travessão', 'sem lista', 'no máximo um emoji', 'no máximo três linhas'),
      'max_mensagens', 8, 'hora_inicio', 8, 'hora_fim', 20, 'palavras_saida', '[]'::jsonb,
      'avisar', jsonb_build_object('fechou', true, 'interessado', true, 'pediu_voce', true, 'recusou', false, 'saiu', true)))
  WHEN 'conjunto' THEN jsonb_build_object(
    'publicos', '[]'::jsonb,   -- sql/036: os públicos que o conjunto usa (PB-…), do mesmo fuso da entrega
    'exclusoes', jsonb_build_object('outra_campanha_dias', 90),
    'entrega', jsonb_build_object('dias', jsonb_build_array('seg', 'ter', 'qua', 'qui', 'sex'), 'janelas', jsonb_build_array(jsonb_build_array('09:00', '11:30'), jsonb_build_array('14:00', '17:30')),
      'fuso', 'America/Sao_Paulo', 'lote', 1, 'pausa_min_s', 180, 'pausa_max_s', 540, 'teto_dia', 20, 'ordem', 'pontuacao',
      'tentativas', 2, 'intervalo_tentativa_dias', 1),
    'frequencia', jsonb_build_object('max_mensagens', 3, 'intervalo_dias_uteis', 2),
    'aprendizado_min', 100)
  WHEN 'publico' THEN jsonb_build_object(   -- sql/036
    'busca', jsonb_build_object('termos', '[]'::jsonb, 'lugares', '[]'::jsonb, 'coordenadas', '', 'zoom', 14, 'idioma', 'pt-br', 'pais', 'br',
      'paginas', 3, 'nota_min', 4.0, 'nota_max', 5.0, 'sem_nota', 'descartar', 'avaliacoes_min', 10, 'categorias_aceitas', '[]'::jsonb,
      'categorias_excluidas', '[]'::jsonb, 'palavras_excluem', jsonb_build_array('hospital', 'rede', 'franquia', 'UBS', 'SUS', 'prefeitura', 'laboratório'),
      'tem_site', 'tanto_faz', 'so_celular', true, 'aceitar_wame', true, 'so_aberto', true,
      'repetir', jsonb_build_object('tipo', 'uma_vez', 'dia_semana', 'seg', 'hora', 8), 'creditos_busca', 10, 'nao_repetir_dias', 7),
    'qualificacao', jsonb_build_object('pesos', jsonb_build_object('nota', 40, 'avaliacoes', 25, 'categoria', 20, 'site', 10, 'origem', 5),
      'pontos_min', 50, 'revisar_numero', 'whatsapp'),
    'exclusoes', jsonb_build_object('redes_palavras', '[]'::jsonb, 'rede_min_enderecos', 3, 'concorrentes', '[]'::jsonb),
    'fuso', 'America/Sao_Paulo', 'creditos_mes', 120, 'novos_entram', 'selecionados')
  WHEN 'anuncio' THEN jsonb_build_object(
    'abordagem', '', 'tamanho_max', 400, 'followups', '[]'::jsonb,
    'texto_saida', 'Se não quiser receber mensagens, responda SAIR.',
    'texto_confirmacao', 'Pronto, não vou mais escrever para este número. Obrigada pela atenção!',
    'palavras_proibidas', '[]'::jsonb, 'prompt_proprio', '')
  END;
$$;

-- Fusos do Brasil aceitos na entrega e no público.
CREATE OR REPLACE FUNCTION rx_prosp_fusos() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['America/Sao_Paulo', 'America/Manaus', 'America/Cuiaba', 'America/Campo_Grande', 'America/Porto_Velho', 'America/Boa_Vista',
               'America/Rio_Branco', 'America/Belem', 'America/Fortaleza', 'America/Recife', 'America/Bahia', 'America/Maceio', 'America/Araguaina', 'America/Noronha'];
$$;

-- Confere e completa a configuração de uma camada (cópia do sql/031). sql/036: a parte de busca, filtros, qualificação,
-- redes e concorrentes passou do conjunto para o público (com o fuso, os créditos do mês e "novos entram"); o conjunto
-- confere a lista de públicos (existem, estão ativos e têm o fuso da entrega).
CREATE OR REPLACE FUNCTION rx_prosp_validar(p_tipo text, p_cfg jsonb, p_campanha jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  t jsonb := rx_prosp_travas(); c jsonb; e text[] := '{}'; v numeric; v2 numeric; j jsonb; i int; s text; ia jsonb;
  b jsonb; q jsonb; en jsonb; fq jsonb; ex jsonb; f jsonb; marca text; pb prosp_publicos; v_pbs jsonb;
BEGIN
  IF p_tipo NOT IN ('campanha', 'conjunto', 'anuncio', 'publico') THEN RETURN jsonb_build_object('erros', jsonb_build_array('tipo inválido'), 'config', '{}'::jsonb); END IF;
  c := rx_prosp_juntar(rx_prosp_padrao(p_tipo), CASE WHEN jsonb_typeof(p_cfg) = 'object' THEN p_cfg ELSE '{}'::jsonb END);

  IF p_tipo = 'campanha' THEN
    marca := btrim(COALESCE(c->>'marca', ''));
    IF length(marca) NOT BETWEEN 1 AND 40 THEN e := array_append(e, 'Marca: de 1 a 40 letras.'); END IF;
    IF length(btrim(COALESCE(c->>'produto', ''))) NOT BETWEEN 20 AND 1500 THEN e := array_append(e, 'Produto: de 20 a 1.500 letras (é o que a IA conta).'); END IF;
    IF COALESCE(c->>'objetivo', '') NOT IN ('resposta', 'positiva', 'cadastro', 'pagamento') THEN e := array_append(e, 'Objetivo: resposta, positiva, cadastro ou pagamento.'); END IF;
    IF COALESCE(c->>'link_agenda', '') <> '' AND c->>'link_agenda' !~ '^https://[^[:space:]]{4,300}$' THEN e := array_append(e, 'Link da agenda: começa com https://.'); END IF;
    v := rx_prosp_num(c->'orcamento_msgs_dia'); IF v IS NULL OR v NOT BETWEEN 1 AND 400 THEN e := array_append(e, 'Mensagens por dia: de 1 a 400 (o teto de cada número vale por cima).'); END IF;
    v := rx_prosp_num(c->'creditos_mes'); IF v IS NULL OR v NOT BETWEEN 0 AND 5000 THEN e := array_append(e, 'Créditos do SerpAPI no mês: de 0 a 5.000.'); END IF;
    v := rx_prosp_num(c->'limite_total'); IF v IS NULL OR v NOT BETWEEN 0 AND 100000 THEN e := array_append(e, 'Limite total de mensagens: de 0 a 100.000.'); END IF;
    v := rx_prosp_num(c->'atribuicao_dias'); IF v IS NULL OR v NOT BETWEEN 1 AND 90 THEN e := array_append(e, 'Janela de atribuição: de 1 a 90 dias.'); END IF;
    IF COALESCE(c->>'inicio', '') <> '' AND c->>'inicio' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Início: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'fim', '') <> '' AND c->>'fim' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Fim: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'inicio', '') ~ '^\d{4}-\d{2}-\d{2}$' AND COALESCE(c->>'fim', '') ~ '^\d{4}-\d{2}-\d{2}$' AND (c->>'fim')::date < (c->>'inicio')::date THEN e := array_append(e, 'O fim vem antes do início.'); END IF;
    ia := c->'ia';
    v := rx_prosp_num(ia->'tamanho_max'); IF v IS NULL OR v < 50 OR v > (t->>'resposta_max')::int THEN e := array_append(e, ('IA: tamanho máximo de 50 a ' || (t->>'resposta_max') || ' letras.')); END IF;
    v := rx_prosp_num(ia->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'ia_mensagens_max')::int THEN e := array_append(e, ('IA: de 1 a ' || (t->>'ia_mensagens_max') || ' mensagens antes de passar para você.')); END IF;
    v := rx_prosp_num(ia->'hora_inicio'); v2 := rx_prosp_num(ia->'hora_fim');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'ia_hora_inicio_min')::int OR v2 > (t->>'ia_hora_fim_max')::int OR v >= v2 THEN
      e := array_append(e, ('IA: horário entre ' || (t->>'ia_hora_inicio_min') || 'h e ' || (t->>'ia_hora_fim_max') || 'h (nunca de madrugada).'));
    END IF;
    ia := ia || jsonb_build_object(
      'palavras_saida', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'palavras_saida_fixas') || rx_prosp_lista(ia->'palavras_saida', 40, 40)) w),
      'nunca_dizer', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'nunca_dizer_fixo') || rx_prosp_lista(ia->'nunca_dizer', 30, 200)) w),
      'objecoes', rx_prosp_lista(ia->'objecoes', 15, 400), 'regras_escrita', rx_prosp_lista(ia->'regras_escrita', 20, 200),
      'ligada', COALESCE((ia->>'ligada')::boolean, true));
    c := c || jsonb_build_object('ia', ia, 'marca', marca, 'produto', left(btrim(COALESCE(c->>'produto', '')), 1500));

  ELSIF p_tipo = 'publico' THEN   -- sql/036: a busca, os filtros e a qualificação que ficavam no conjunto
    b := c->'busca';
    b := b || jsonb_build_object('termos', rx_prosp_lista(b->'termos', 10, 60), 'lugares', rx_prosp_lista(b->'lugares', 20, 80),
      'categorias_aceitas', rx_prosp_lista(b->'categorias_aceitas', 30, 80), 'categorias_excluidas', rx_prosp_lista(b->'categorias_excluidas', 30, 80),
      'palavras_excluem', rx_prosp_lista(b->'palavras_excluem', 50, 60));
    IF jsonb_array_length(b->'termos') = 0 THEN e := array_append(e, 'Busca: pelo menos um termo.'); END IF;
    IF jsonb_array_length(b->'lugares') = 0 AND COALESCE(b->>'coordenadas', '') = '' THEN e := array_append(e, 'Busca: pelo menos uma cidade ou bairro (ou coordenadas).'); END IF;
    IF COALESCE(b->>'coordenadas', '') <> '' AND b->>'coordenadas' !~ '^-?\d{1,2}\.\d+,-?\d{1,3}\.\d+$' THEN e := array_append(e, 'Busca: coordenadas no formato -25.43,-49.27.'); END IF;
    v := rx_prosp_num(b->'zoom'); IF v IS NULL OR v NOT BETWEEN 10 AND 18 THEN e := array_append(e, 'Busca: zoom de 10 (cidade) a 18 (quarteirão).'); END IF;
    v := rx_prosp_num(b->'paginas'); IF v IS NULL OR v < 1 OR v > (t->>'paginas_max')::int THEN e := array_append(e, ('Busca: de 1 a ' || (t->>'paginas_max') || ' páginas.')); END IF;
    v := rx_prosp_num(b->'nota_min'); v2 := rx_prosp_num(b->'nota_max');
    IF v IS NULL OR v2 IS NULL OR v < 0 OR v2 > 5 OR v > v2 THEN e := array_append(e, 'Busca: nota mínima e máxima entre 0 e 5.'); END IF;
    IF COALESCE(b->>'sem_nota', '') NOT IN ('aceitar', 'descartar') THEN e := array_append(e, 'Busca: sem nota = aceitar ou descartar.'); END IF;
    v := rx_prosp_num(b->'avaliacoes_min'); IF v IS NULL OR v < 0 OR v > 10000 THEN e := array_append(e, 'Busca: avaliações mínimas de 0 a 10.000.'); END IF;
    IF COALESCE(b->>'tem_site', '') NOT IN ('sim', 'nao', 'tanto_faz') THEN e := array_append(e, 'Busca: tem site = sim, não ou tanto faz.'); END IF;
    IF COALESCE(b #>> '{repetir,tipo}', '') NOT IN ('uma_vez', 'semanal') THEN e := array_append(e, 'Busca: repetir = uma vez ou toda semana.'); END IF;
    v := rx_prosp_num(b->'creditos_busca'); IF v IS NULL OR v NOT BETWEEN 1 AND 60 THEN e := array_append(e, 'Busca: de 1 a 60 créditos por busca.'); END IF;
    v := rx_prosp_num(b->'nao_repetir_dias'); IF v IS NULL OR v < 7 THEN e := array_append(e, 'Busca: não repetir o mesmo termo e lugar antes de 7 dias.'); END IF;
    q := c->'qualificacao';
    SELECT sum(rx_prosp_num(value)) INTO v FROM jsonb_each(q->'pesos');
    IF v IS DISTINCT FROM 100 THEN e := array_append(e, 'Qualificação: os pesos da pontuação somam 100.'); END IF;
    v := rx_prosp_num(q->'pontos_min'); IF v IS NULL OR v NOT BETWEEN 0 AND 100 THEN e := array_append(e, 'Qualificação: pontuação mínima de 0 a 100.'); END IF;
    IF COALESCE(q->>'revisar_numero', '') NOT IN ('whatsapp', 'manual', 'descartar') THEN e := array_append(e, 'Qualificação: número "revisar" = conferir no WhatsApp, deixar tirado ou descartar.'); END IF;
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'rede_min_enderecos'); IF v IS NULL OR v NOT BETWEEN 2 AND 50 THEN e := array_append(e, 'Exclusões: rede = o mesmo nome em 2 a 50 endereços.'); END IF;
    ex := ex || jsonb_build_object('redes_palavras', rx_prosp_lista(ex->'redes_palavras', 50, 60), 'concorrentes', rx_prosp_lista(ex->'concorrentes', 100, 120));
    IF NOT (COALESCE(c->>'fuso', '') = ANY (rx_prosp_fusos())) THEN e := array_append(e, 'Fuso do Brasil (o público só junta cidades de um fuso).'); END IF;
    v := rx_prosp_num(c->'creditos_mes'); IF v IS NULL OR v NOT BETWEEN 0 AND 5000 THEN e := array_append(e, 'Créditos do SerpAPI no mês (este público): de 0 a 5.000.'); END IF;
    IF COALESCE(c->>'novos_entram', '') NOT IN ('selecionados', 'tirados') THEN e := array_append(e, 'Contatos novos entram selecionados ou tirados.'); END IF;
    c := c || jsonb_build_object('busca', b, 'exclusoes', ex);

  ELSIF p_tipo = 'conjunto' THEN
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'outra_campanha_dias'); IF v IS NULL OR v < (t->>'outra_campanha_dias_min')::int THEN e := array_append(e, ('Exclusões: abordado por outra campanha há pelo menos ' || (t->>'outra_campanha_dias_min') || ' dias.')); END IF;
    en := c->'entrega';
    IF jsonb_typeof(en->'dias') <> 'array' OR jsonb_array_length(en->'dias') = 0
       OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(en->'dias') d WHERE NOT (t->'dias') ? d) THEN
      e := array_append(e, 'Entrega: só dias úteis (seg a sex).');
    END IF;
    IF jsonb_typeof(en->'janelas') <> 'array' OR jsonb_array_length(en->'janelas') = 0 THEN e := array_append(e, 'Entrega: pelo menos uma janela de horário.');
    ELSE
      FOR j IN SELECT value FROM jsonb_array_elements(en->'janelas') LOOP
        IF jsonb_typeof(j) <> 'array' OR (j->>0) !~ '^\d{2}:\d{2}$' OR (j->>1) !~ '^\d{2}:\d{2}$' OR (j->>0) >= (j->>1)
           OR (j->>0) < lpad((t->>'janela_inicio'), 2, '0') || ':00' OR (j->>1) > lpad((t->>'janela_fim'), 2, '0') || ':00' THEN
          e := array_append(e, ('Entrega: janelas dentro de ' || (t->>'janela_inicio') || 'h–' || (t->>'janela_fim') || 'h, no formato 09:00–11:30.')); EXIT;
        END IF;
      END LOOP;
    END IF;
    IF NOT (COALESCE(en->>'fuso', '') = ANY (rx_prosp_fusos())) THEN e := array_append(e, 'Entrega: fuso do Brasil.'); END IF;
    v := rx_prosp_num(en->'lote'); IF v IS NULL OR v < 1 OR v > (t->>'lote_max')::int THEN e := array_append(e, ('Entrega: lote de 1 a ' || (t->>'lote_max') || '.')); END IF;
    v := rx_prosp_num(en->'pausa_min_s'); v2 := rx_prosp_num(en->'pausa_max_s');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'pausa_min_s')::int OR v2 < v OR v2 > 3600 THEN e := array_append(e, ('Entrega: pausa sorteada de ' || (t->>'pausa_min_s') || ' s a 1 hora.')); END IF;
    v := rx_prosp_num(en->'teto_dia'); IF v IS NULL OR v < 1 OR v > (t->>'teto_numero_dia')::int THEN e := array_append(e, ('Entrega: teto do conjunto de 1 a ' || (t->>'teto_numero_dia') || ' (o do número vale por cima).')); END IF;
    IF COALESCE(en->>'ordem', '') NOT IN ('pontuacao', 'sorteio') THEN e := array_append(e, 'Entrega: ordem = pontuação ou sorteio.'); END IF;
    v := rx_prosp_num(en->'tentativas'); IF v IS NULL OR v < 0 OR v > (t->>'tentativas_max')::int THEN e := array_append(e, ('Entrega: de 0 a ' || (t->>'tentativas_max') || ' tentativas.')); END IF;
    fq := c->'frequencia';
    v := rx_prosp_num(fq->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'frequencia_max')::int THEN e := array_append(e, ('Frequência: de 1 a ' || (t->>'frequencia_max') || ' mensagens por lead.')); END IF;
    v := rx_prosp_num(fq->'intervalo_dias_uteis'); IF v IS NULL OR v < (t->>'intervalo_lead_dias_uteis')::int THEN e := array_append(e, ('Frequência: pelo menos ' || (t->>'intervalo_lead_dias_uteis') || ' dias úteis entre mensagens ao mesmo lead.')); END IF;
    v := rx_prosp_num(c->'aprendizado_min'); IF v IS NULL OR v NOT BETWEEN 30 AND 2000 THEN e := array_append(e, 'Fase de aprendizado: de 30 a 2.000 envios por anúncio.'); END IF;
    -- sql/036: os públicos (até 10), cada um existente, ativo e do fuso da entrega (DEC-088, opção A do fuso).
    v_pbs := (SELECT COALESCE(jsonb_agg(DISTINCT x), '[]') FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(c->'publicos') = 'array' THEN c->'publicos' ELSE '[]' END) x WHERE btrim(x) <> '');
    IF jsonb_array_length(v_pbs) > 10 THEN e := array_append(e, 'Públicos: no máximo 10 por conjunto.'); END IF;
    FOR s IN SELECT jsonb_array_elements_text(v_pbs) LOOP
      SELECT * INTO pb FROM prosp_publicos WHERE id = s;
      IF pb.id IS NULL THEN e := array_append(e, ('Público ' || s || ' não existe.')); CONTINUE; END IF;
      IF pb.situacao <> 'ativo' THEN e := array_append(e, ('O público ' || s || ' está arquivado.')); END IF;
      IF rx_prosp_fuso_grupo(rx_prosp_config('publico', s)->>'fuso') <> rx_prosp_fuso_grupo(en->>'fuso') THEN
        e := array_append(e, ('O público ' || s || ' é de outro fuso: o conjunto só usa públicos do fuso da entrega.'));
      END IF;
    END LOOP;
    c := c || jsonb_build_object('publicos', v_pbs, 'exclusoes', jsonb_build_object('outra_campanha_dias', ex->'outra_campanha_dias'));

  ELSE -- anúncio (revisão automática)
    v := rx_prosp_num(c->'tamanho_max'); IF v IS NULL OR v < 100 OR v > (t->>'mensagem_max')::int THEN e := array_append(e, ('Tamanho máximo de 100 a ' || (t->>'mensagem_max') || ' letras.')); v := (t->>'mensagem_max')::int; END IF;
    IF btrim(COALESCE(c->>'texto_saida', '')) !~ '\mSAIR\M' THEN e := array_append(e, 'O texto de saída precisa ter a palavra SAIR (não dá para tirar).'); END IF;
    IF length(btrim(COALESCE(c->>'texto_confirmacao', ''))) NOT BETWEEN 10 AND 300 THEN e := array_append(e, 'Confirmação do descadastro: de 10 a 300 letras.'); END IF;
    s := rx_prosp_revisar_texto(c->>'abordagem', c->>'texto_saida', v::int, c->'palavras_proibidas');
    IF s <> '' THEN e := array_append(e, ('Abordagem recusada: ' || s || '.')); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ 'assistente virtual' THEN e := array_append(e, 'Abordagem recusada: precisa dizer que é a assistente virtual.'); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ '(google|maps)' THEN e := array_append(e, 'Abordagem recusada: precisa dizer de onde veio o contato (ex.: "vi no Google Maps").'); END IF;
    marca := btrim(COALESCE(p_campanha->>'marca', ''));
    IF COALESCE(c->>'abordagem', '') !~ '\{marca\}' AND (marca = '' OR position(lower(marca) IN lower(COALESCE(c->>'abordagem', ''))) = 0) THEN
      e := array_append(e, 'Abordagem recusada: precisa ter a marca ({marca} ou o nome dela).');
    END IF;
    IF jsonb_typeof(c->'followups') <> 'array' OR jsonb_array_length(c->'followups') > (t->>'followups_max')::int THEN
      e := array_append(e, ('No máximo ' || (t->>'followups_max') || ' follow-ups.'));
    ELSE
      i := 0;
      FOR f IN SELECT value FROM jsonb_array_elements(c->'followups') LOOP
        i := i + 1;
        v2 := rx_prosp_num(f->'dias_uteis');
        IF v2 IS NULL OR v2 < (t->>'intervalo_lead_dias_uteis')::int OR v2 > 30 THEN e := array_append(e, ('Follow-up ' || i || ': de ' || (t->>'intervalo_lead_dias_uteis') || ' a 30 dias úteis.')); END IF;
        s := rx_prosp_revisar_texto(f->>'texto', c->>'texto_saida', v::int, c->'palavras_proibidas');
        IF s <> '' THEN e := array_append(e, ('Follow-up ' || i || ' recusado: ' || s || '.')); END IF;
      END LOOP;
    END IF;
    IF COALESCE(c->>'prompt_proprio', '') <> '' AND length(c->>'prompt_proprio') NOT BETWEEN 50 AND 8000 THEN e := array_append(e, 'Prompt próprio: de 50 a 8.000 letras (ou vazio para usar o da campanha).'); END IF;
    c := c || jsonb_build_object('palavras_proibidas', rx_prosp_lista(c->'palavras_proibidas', 50, 60));
  END IF;
  RETURN jsonb_build_object('erros', to_jsonb(e), 'config', c);
END $$;

-- ============================================================ camadas: ler, salvar e duplicar (cópias do sql/031)

-- Uma camada como jsonb, ou NULL (cópia do sql/031). sql/036: o público.
CREATE OR REPLACE FUNCTION rx_prosp_obj(p_tipo text, p_id text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE p_tipo
    WHEN 'campanha' THEN (SELECT jsonb_build_object('tipo', 'campanha', 'id', id, 'nome', nome, 'situacao', situacao, 'versao', versao, 'pai', '') FROM prosp_campanhas WHERE id = p_id)
    WHEN 'conjunto' THEN (SELECT jsonb_build_object('tipo', 'conjunto', 'id', id, 'nome', nome, 'situacao', situacao, 'versao', versao, 'pai', campanha_id, 'numero_id', numero_id, 'pausa_motivo', pausa_motivo) FROM prosp_conjuntos WHERE id = p_id)
    WHEN 'anuncio'  THEN (SELECT jsonb_build_object('tipo', 'anuncio', 'id', id, 'nome', nome, 'situacao', situacao, 'versao', versao, 'pai', conjunto_id, 'pausa_motivo', pausa_motivo) FROM prosp_anuncios WHERE id = p_id)
    WHEN 'publico'  THEN (SELECT jsonb_build_object('tipo', 'publico', 'id', id, 'nome', nome, 'situacao', situacao, 'versao', versao, 'pai', '') FROM prosp_publicos WHERE id = p_id)   -- sql/036
  END;
$$;

-- Salvar uma camada (cópia do sql/031): confere (rx_prosp_validar), cria ou grava a versão N+1. Nunca edita uma versão.
-- sql/036: o público; e o conjunto vindo da página antiga (com busca) é recusado, para nada se perder em silêncio.
CREATE OR REPLACE FUNCTION rx_prosp_salvar(p_tipo text, d jsonb, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_id text := btrim(COALESCE(d->>'id', '')); v_nome text := btrim(COALESCE(d->>'nome', '')); o jsonb; v jsonb; v_cfg jsonb; v_antes jsonb;
  v_pai text; v_camp jsonb; v_num int; v_versao int; v_prompt text;
BEGIN
  IF length(v_nome) NOT BETWEEN 3 AND 80 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Nome: de 3 a 80 letras.'); END IF;
  IF p_tipo = 'conjunto' AND jsonb_typeof(d->'config') = 'object' AND (d->'config' ? 'busca' OR d->'config' ? 'qualificacao') THEN   -- sql/036
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esta página é de antes dos Públicos: atualize a página (a busca agora fica em Prospecção › Públicos).');
  END IF;
  IF v_id <> '' THEN
    o := rx_prosp_obj(p_tipo, v_id);
    IF o IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Não encontrei ' || v_id || '.'); END IF;
    IF o->>'situacao' = 'encerrada' OR o->>'situacao' = 'encerrado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', v_id || ' está encerrado: duplique para usar de novo.'); END IF;
    IF o->>'situacao' = 'arquivado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', v_id || ' está arquivado: duplique para usar de novo.'); END IF;
    v_pai := o->>'pai';
  ELSE
    v_pai := btrim(COALESCE(d->>CASE p_tipo WHEN 'conjunto' THEN 'campanha_id' WHEN 'anuncio' THEN 'conjunto_id' ELSE 'x' END, ''));
  END IF;
  IF p_tipo = 'conjunto' THEN
    IF rx_prosp_obj('campanha', v_pai) IS NULL OR rx_prosp_obj('campanha', v_pai)->>'situacao' = 'encerrada' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Campanha não encontrada ou encerrada.'); END IF;
    IF COALESCE(d->>'numero_id', '') <> '' THEN
      SELECT id INTO v_num FROM prosp_numeros WHERE id = CASE WHEN d->>'numero_id' ~ '^\d{1,9}$' THEN (d->>'numero_id')::int END AND situacao <> 'apagado';
      IF v_num IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Número de WhatsApp não encontrado (ou apagado).'); END IF;
    END IF;
  ELSIF p_tipo = 'anuncio' THEN
    IF rx_prosp_obj('conjunto', v_pai) IS NULL OR rx_prosp_obj('conjunto', v_pai)->>'situacao' = 'encerrado' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Conjunto não encontrado ou encerrado.'); END IF;
    v_camp := rx_prosp_config('campanha', rx_prosp_obj('conjunto', v_pai)->>'pai');
  END IF;
  v := rx_prosp_validar(p_tipo, d->'config', v_camp);
  IF jsonb_array_length(v->'erros') > 0 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Confira: ' || (SELECT string_agg(x, ' ') FROM jsonb_array_elements_text(v->'erros') x), 'erros', v->'erros');
  END IF;
  v_cfg := v->'config';
  IF p_tipo = 'anuncio' AND COALESCE(v_cfg->>'prompt_proprio', '') <> '' THEN
    v_prompt := v_cfg->>'prompt_proprio';
    INSERT INTO prosp_prompts (sha, texto) VALUES (rx_central_sha(v_prompt), v_prompt) ON CONFLICT (sha) DO NOTHING;
  END IF;
  IF v_id = '' THEN
    v_id := CASE p_tipo WHEN 'campanha' THEN 'CMP-' || lpad(nextval('prosp_seq_campanha')::text, 4, '0')
                        WHEN 'conjunto' THEN 'CJ-' || lpad(nextval('prosp_seq_conjunto')::text, 4, '0')
                        WHEN 'publico' THEN 'PB-' || lpad(nextval('prosp_seq_publico')::text, 4, '0')   -- sql/036
                        ELSE 'AN-' || lpad(nextval('prosp_seq_anuncio')::text, 4, '0') END;
    IF p_tipo = 'campanha' THEN INSERT INTO prosp_campanhas (id, nome) VALUES (v_id, v_nome);
    ELSIF p_tipo = 'conjunto' THEN INSERT INTO prosp_conjuntos (id, campanha_id, nome, numero_id) VALUES (v_id, v_pai, v_nome, v_num);
    ELSIF p_tipo = 'publico' THEN INSERT INTO prosp_publicos (id, nome) VALUES (v_id, v_nome);   -- sql/036
    ELSE INSERT INTO prosp_anuncios (id, conjunto_id, nome) VALUES (v_id, v_pai, v_nome); END IF;
    v_versao := 1;
  ELSE
    v_antes := rx_prosp_config(p_tipo, v_id);
    IF v_antes = v_cfg AND o->>'nome' = v_nome AND (p_tipo <> 'conjunto' OR (o->>'numero_id')::int IS NOT DISTINCT FROM v_num) THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Nada mudou.');
    END IF;
    v_versao := (o->>'versao')::int + 1;
    IF p_tipo = 'campanha' THEN UPDATE prosp_campanhas SET nome = v_nome, versao = v_versao, atualizada_em = now() WHERE id = v_id;
    ELSIF p_tipo = 'conjunto' THEN UPDATE prosp_conjuntos SET nome = v_nome, versao = v_versao, numero_id = v_num, atualizado_em = now() WHERE id = v_id;
    ELSIF p_tipo = 'publico' THEN UPDATE prosp_publicos SET nome = v_nome, versao = v_versao, atualizado_em = now() WHERE id = v_id;   -- sql/036
    ELSE UPDATE prosp_anuncios SET nome = v_nome, versao = v_versao, atualizado_em = now() WHERE id = v_id; END IF;
  END IF;
  INSERT INTO prosp_versoes (tipo, objeto_id, versao, config, motivo, criada_por)
  VALUES (p_tipo, v_id, v_versao, v_cfg, left(btrim(COALESCE(d->>'motivo', '')), 300), left(COALESCE(p_nav, ''), 80));
  RETURN jsonb_build_object('ok', true, 'id', v_id, 'versao', v_versao, 'mudancas', rx_prosp_diferenca(v_antes, v_cfg));
END $$;

-- Duplicar uma camada (cópia do sql/031; a cópia nasce em rascunho, sem leads). A campanha leva os conjuntos e anúncios
-- junto. sql/036: o público é copiado com a configuração e os contatos SELECIONADOS (sem buscar, sem gastar crédito); o
-- conjunto copiado usa os mesmos públicos (estão na configuração).
CREATE OR REPLACE FUNCTION rx_prosp_duplicar(p_tipo text, p_id text, p_pai text, p_nav text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE o jsonb := rx_prosp_obj(p_tipo, p_id); v_novo text; v_filho record;
BEGIN
  IF o IS NULL THEN RETURN NULL; END IF;
  v_novo := CASE p_tipo WHEN 'campanha' THEN 'CMP-' || lpad(nextval('prosp_seq_campanha')::text, 4, '0')
                        WHEN 'conjunto' THEN 'CJ-' || lpad(nextval('prosp_seq_conjunto')::text, 4, '0')
                        WHEN 'publico' THEN 'PB-' || lpad(nextval('prosp_seq_publico')::text, 4, '0')
                        ELSE 'AN-' || lpad(nextval('prosp_seq_anuncio')::text, 4, '0') END;
  IF p_tipo = 'campanha' THEN INSERT INTO prosp_campanhas (id, nome, duplicada_de) VALUES (v_novo, left(o->>'nome' || ' (cópia)', 80), p_id);
  ELSIF p_tipo = 'conjunto' THEN INSERT INTO prosp_conjuntos (id, campanha_id, nome, numero_id, duplicado_de) VALUES (v_novo, COALESCE(p_pai, o->>'pai'), left(o->>'nome' || CASE WHEN p_pai IS NULL THEN ' (cópia)' ELSE '' END, 80), (o->>'numero_id')::int, p_id);
  ELSIF p_tipo = 'publico' THEN INSERT INTO prosp_publicos (id, nome, duplicado_de) VALUES (v_novo, left(o->>'nome' || ' (cópia)', 80), p_id);   -- sql/036
  ELSE INSERT INTO prosp_anuncios (id, conjunto_id, nome, duplicado_de) VALUES (v_novo, COALESCE(p_pai, o->>'pai'), left(o->>'nome' || CASE WHEN p_pai IS NULL THEN ' (cópia)' ELSE '' END, 80), p_id); END IF;
  INSERT INTO prosp_versoes (tipo, objeto_id, versao, config, motivo, criada_por)
  VALUES (p_tipo, v_novo, 1, rx_prosp_config(p_tipo, p_id), 'cópia de ' || p_id || ' (versão ' || (o->>'versao') || ')', left(COALESCE(p_nav, ''), 80));
  IF p_tipo = 'campanha' THEN
    FOR v_filho IN SELECT id FROM prosp_conjuntos WHERE campanha_id = p_id AND situacao <> 'encerrado' ORDER BY id LOOP PERFORM rx_prosp_duplicar('conjunto', v_filho.id, v_novo, p_nav); END LOOP;
  ELSIF p_tipo = 'conjunto' THEN
    FOR v_filho IN SELECT id FROM prosp_anuncios WHERE conjunto_id = p_id AND situacao <> 'encerrado' ORDER BY id LOOP PERFORM rx_prosp_duplicar('anuncio', v_filho.id, v_novo, p_nav); END LOOP;
  ELSIF p_tipo = 'publico' THEN   -- sql/036
    INSERT INTO prosp_publico_contatos (publico_id, contato_id, selecionado, busca_id, entrou_em)
    SELECT v_novo, contato_id, true, NULL, now() FROM prosp_publico_contatos WHERE publico_id = p_id AND selecionado;
  END IF;
  RETURN v_novo;
END $$;

-- ============================================================ busca: dos públicos (cópias do sql/032 e do sql/034)

-- Agenda as buscas dos públicos (cópia do sql/032). sql/036: a busca sai do PÚBLICO, e só agenda sozinha o público que um
-- conjunto ativo (de campanha ativa) usa; os outros só buscam quando o Jean pede na Central (nada gasta crédito à toa).
CREATE OR REPLACE FUNCTION rx_prosp_buscas_agendar() RETURNS int LANGUAGE plpgsql AS $$
DECLARE pb prosp_publicos; cfg jsonb; t text; l text; k int := 0; agora timestamptz := rx_prosp_agora(); v_dia text;
BEGIN
  IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN 0; END IF;
  v_dia := (ARRAY['seg', 'ter', 'qua', 'qui', 'sex', 'sab', 'dom'])[extract(isodow FROM agora AT TIME ZONE 'America/Sao_Paulo')::int];
  FOR pb IN SELECT * FROM prosp_publicos WHERE situacao = 'ativo' ORDER BY id LOOP
    CONTINUE WHEN NOT rx_prosp_publico_em_uso(pb.id);
    cfg := rx_prosp_config('publico', pb.id) -> 'busca';
    CONTINUE WHEN cfg IS NULL;
    IF cfg #>> '{repetir,tipo}' = 'semanal' THEN
      CONTINUE WHEN cfg #>> '{repetir,dia_semana}' <> v_dia OR extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo') < (cfg #>> '{repetir,hora}')::int;
    ELSE
      CONTINUE WHEN EXISTS (SELECT 1 FROM prosp_buscas b WHERE b.publico_id = pb.id AND b.pedida_por = 'agenda');
    END IF;
    FOR t IN SELECT jsonb_array_elements_text(cfg->'termos') LOOP
      FOR l IN SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_array_length(cfg->'lugares') = 0 THEN '[""]'::jsonb ELSE cfg->'lugares' END) x LOOP
        CONTINUE WHEN EXISTS (SELECT 1 FROM prosp_buscas b WHERE b.publico_id = pb.id AND b.termo = t AND b.lugar = l
                                AND b.pedida_em > agora - make_interval(days => (cfg->>'nao_repetir_dias')::int));
        INSERT INTO prosp_buscas (publico_id, versao, termo, lugar, paginas, pedida_por, pedida_em) VALUES (pb.id, pb.versao, t, l, (cfg->>'paginas')::int, 'agenda', agora);
        k := k + 1;
      END LOOP;
    END LOOP;
  END LOOP;
  RETURN k;
END $$;

-- Pede as buscas de um público agora (Central). Pula termo e lugar buscados há menos de "não repetir" ou já na fila.
CREATE OR REPLACE FUNCTION rx_prosp_publico_pedir_buscas(p_publico text, p_por text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE pb prosp_publicos; cfg jsonb; t text; lg text; v_k int := 0; v_pulei int := 0;
BEGIN
  SELECT * INTO pb FROM prosp_publicos WHERE id = p_publico;
  IF pb.id IS NULL OR pb.situacao <> 'ativo' THEN RETURN jsonb_build_object('pedidas', 0, 'puladas', 0, 'erro', 'Público não encontrado ou arquivado.'); END IF;
  cfg := rx_prosp_config('publico', pb.id) -> 'busca';
  FOR t IN SELECT jsonb_array_elements_text(cfg->'termos') LOOP
    FOR lg IN SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_array_length(cfg->'lugares') = 0 THEN '[""]'::jsonb ELSE cfg->'lugares' END) x LOOP
      IF EXISTS (SELECT 1 FROM prosp_buscas b WHERE b.publico_id = pb.id AND b.termo = t AND b.lugar = lg
                  AND (b.situacao IN ('pedida', 'rodando') OR b.pedida_em > rx_prosp_agora() - make_interval(days => (cfg->>'nao_repetir_dias')::int))) THEN
        v_pulei := v_pulei + 1; CONTINUE;
      END IF;
      INSERT INTO prosp_buscas (publico_id, versao, termo, lugar, paginas, pedida_por, pedida_em)
      VALUES (pb.id, pb.versao, t, lg, (cfg->>'paginas')::int, left('central ' || COALESCE(p_por, ''), 80), rx_prosp_agora());
      v_k := v_k + 1;
    END LOOP;
  END LOOP;
  RETURN jsonb_build_object('pedidas', v_k, 'puladas', v_pulei);
END $$;

-- Próxima página para o 50 (cópia do sql/032). sql/036: a configuração é a do público (versão da busca), e os créditos
-- são conferidos no público (no mês) e no teto geral do mês (prosp_ajustes).
CREATE OR REPLACE FUNCTION rx_prosp_busca_proxima() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE b prosp_buscas; pb prosp_publicos; cfg jsonb; v_lim int; agora timestamptz := rx_prosp_agora(); v_teto_pb int;
BEGIN
  IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN jsonb_build_object('busca_id', NULL); END IF;
  PERFORM rx_prosp_buscas_agendar();
  UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora, rodando_desde = NULL
   WHERE situacao = 'rodando' AND rodando_desde < agora - interval '20 minutes';
  SELECT * INTO b FROM prosp_buscas WHERE situacao IN ('pedida', 'rodando') AND rodando_desde IS NULL ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED;
  IF b.id IS NULL THEN RETURN jsonb_build_object('busca_id', NULL); END IF;
  SELECT * INTO pb FROM prosp_publicos WHERE id = b.publico_id;
  cfg := (SELECT config FROM prosp_versoes WHERE tipo = 'publico' AND objeto_id = pb.id AND versao = b.versao) -> 'busca';
  v_lim := LEAST(b.paginas, (cfg->>'creditos_busca')::int, (rx_prosp_travas()->>'paginas_max')::int);
  IF pb.id IS NULL OR pb.situacao <> 'ativo' OR cfg IS NULL OR b.paginas_feitas >= v_lim THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN b.paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora WHERE id = b.id;
    RETURN jsonb_build_object('busca_id', NULL, 'outra', true);
  END IF;
  v_teto_pb := COALESCE((rx_prosp_config('publico', pb.id)->>'creditos_mes')::int, 0);
  IF rx_prosp_creditos_publico_mes(pb.id) + 1 > v_teto_pb OR rx_prosp_creditos_total_mes() + 1 > rx_prosp_creditos_teto() THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN b.paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora,
      contagens = rx_prosp_mais(contagens, 'sem_creditos') WHERE id = b.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: busca ' || b.id || ' do público ' || pb.id || ' parada: ' ||
      CASE WHEN rx_prosp_creditos_publico_mes(pb.id) + 1 > v_teto_pb THEN 'o público chegou ao limite de créditos do SerpAPI no mês.'
           ELSE 'o teto geral de créditos do SerpAPI no mês foi atingido.' END);
    RETURN jsonb_build_object('busca_id', NULL);
  END IF;
  UPDATE prosp_buscas SET situacao = 'rodando', rodando_desde = agora WHERE id = b.id;
  RETURN jsonb_build_object('busca_id', b.id, 'pagina', b.paginas_feitas + 1,
    'q', btrim(b.termo || CASE WHEN b.lugar <> '' THEN ' em ' || b.lugar ELSE '' END),
    'start', b.paginas_feitas * 20, 'hl', COALESCE(cfg->>'idioma', 'pt-br'), 'gl', COALESCE(cfg->>'pais', 'br'),
    'll', CASE WHEN COALESCE(cfg->>'coordenadas', '') <> '' THEN '@' || (cfg->>'coordenadas') || ',' || (cfg->>'zoom') || 'z' ELSE '' END);
END $$;

-- Grava uma página da busca (cópia do sql/034). sql/036: grava em contatos e no público (não cria lead), confere o fuso
-- do público pelo estado do endereço, e os 60 dias valem pela trava (o conjunto confere os dele no envio).
CREATE OR REPLACE FUNCTION rx_prosp_busca_gravar(p_busca bigint, p_resultados jsonb, p_falhou boolean) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  b prosp_buscas; pb prosp_publicos; cfg jsonb; bu jsonb; q jsonb; ex jsonb; p jsonb; r jsonb; tel jsonb; c jsonb := '{}';
  v_tel text; v_origem text; v_nome text; v_tipo text; v_tipos text; v_nota numeric; v_av int; v_site text; v_pontos numeric;
  v_cidade text; v_bairro text; v_end text; v_vistos text[] := '{}'; v_sit text; v_motivo text; v_redes text[]; v_wame text;
  v_qtd int := 0; agora timestamptz := rx_prosp_agora(); v_termo text; v_uf text; v_ct bigint; v_sel boolean; v_grupo text; v_novo boolean;
BEGIN
  SELECT * INTO b FROM prosp_buscas WHERE id = p_busca FOR UPDATE;
  IF b.id IS NULL OR b.situacao <> 'rodando' THEN RETURN jsonb_build_object('ok', false); END IF;
  IF COALESCE(p_falhou, false) OR jsonb_typeof(p_resultados) <> 'array' THEN
    UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = agora, rodando_desde = NULL,
      creditos = creditos + 1, contagens = rx_prosp_mais(contagens, 'paginas_com_erro') WHERE id = b.id;
    PERFORM rx_prosp_aviso('⚠️ Prospecção: busca ' || b.id || ' do público ' || COALESCE(b.publico_id, '?') || ' falhou no SerpAPI.');
    RETURN jsonb_build_object('ok', false);
  END IF;
  -- sql/036: a busca é do público; a configuração é a da versão que pediu a busca.
  SELECT * INTO pb FROM prosp_publicos WHERE id = b.publico_id;
  cfg := (SELECT config FROM prosp_versoes WHERE tipo = 'publico' AND objeto_id = pb.id AND versao = b.versao);
  IF pb.id IS NULL OR cfg IS NULL THEN UPDATE prosp_buscas SET situacao = 'falhou', feita_em = agora, rodando_desde = NULL WHERE id = b.id; RETURN jsonb_build_object('ok', false); END IF;
  v_grupo := rx_prosp_fuso_grupo(cfg->>'fuso');
  -- Contatos novos entram tirados quando a configuração pede ou quando um conjunto ativo usa o público (DEC-088).
  v_sel := cfg->>'novos_entram' = 'selecionados' AND NOT rx_prosp_publico_em_uso(pb.id);
  bu := cfg->'busca'; q := cfg->'qualificacao'; ex := cfg->'exclusoes'; p := q->'pesos';
  v_termo := rx_texto_busca(b.termo);
  -- Redes: o mesmo nome em N ou mais endereços nesta página ou já guardado neste público.
  SELECT COALESCE(array_agg(n), '{}') INTO v_redes FROM (
    SELECT n FROM (SELECT rx_texto_busca(x->>'titulo') AS n FROM jsonb_array_elements(p_resultados) x
                   UNION ALL SELECT rx_texto_busca(ct.nome) FROM prosp_publico_contatos x JOIN prosp_contatos ct ON ct.id = x.contato_id WHERE x.publico_id = pb.id) t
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
      WHEN rx_prosp_orgao_publico(v_nome, v_tipos) THEN 'orgao_publico'          -- lista fixa (sql/034); não se tira pela Central
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(bu->'palavras_excluem') x WHERE (' ' || rx_texto_busca(v_nome || ' ' || v_tipos) || ' ') LIKE ('% ' || rx_texto_busca(x) || ' %')) THEN 'palavra'
      WHEN bu->>'tem_site' = 'sim' AND v_site = '' THEN 'site'
      WHEN bu->>'tem_site' = 'nao' AND v_site <> '' AND v_wame IS NULL THEN 'site'
      WHEN rx_texto_busca(v_nome) = ANY (v_redes)
        OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(ex->'redes_palavras') x WHERE (' ' || rx_texto_busca(v_nome) || ' ') LIKE ('% ' || rx_texto_busca(x) || ' %')) THEN 'rede'
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements_text(ex->'concorrentes') x WHERE position(rx_texto_busca(x) IN rx_texto_busca(v_nome)) > 0 OR position(lower(x) IN v_site) > 0) THEN 'concorrente'
      WHEN v_tel = ANY (v_vistos) THEN 'repetido'
      -- sql/036: o fuso do público (pelo estado do endereço); um negócio de outro fuso não entra (DEC-088, opção A).
      WHEN rx_prosp_uf_grupo(COALESCE(substring(COALESCE(r->>'endereco', '') from ' - ([A-Z]{2})\M'), '')) NOT IN ('', v_grupo) THEN 'outro_fuso'
    END;
    IF v_motivo IS NULL THEN v_motivo := rx_prosp_tel_excluido(v_tel); END IF;
    IF v_motivo IS NULL AND EXISTS (SELECT 1 FROM prosp_abordados WHERE resumo = rx_prosp_tel_resumo(v_tel)
                                     AND ultima > rx_prosp_hoje() - (rx_prosp_travas()->>'outra_campanha_dias_min')::int) THEN v_motivo := 'abordado'; END IF;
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
    v_uf := COALESCE(substring(v_end from ' - ([A-Z]{2})\M'), '');
    -- sql/036: grava o CONTATO (uma linha por telefone; achar de novo não muda a data nem o prazo) e o põe no público.
    INSERT INTO prosp_contatos (place_id, nome, telefone, cidade, bairro, uf, nicho, nota, avaliacoes, categoria, pontos, numero_revisar, origem_telefone,
                                encontrado_em, apagar_em)
    VALUES (NULLIF(left(COALESCE(r->>'place_id', ''), 200), ''), v_nome, v_tel, v_cidade, v_bairro, v_uf, left(b.termo, 60), v_nota, v_av, v_tipo,
            round(v_pontos)::int, tel->>'sit' = 'revisar', v_origem, agora, rx_prosp_hoje() + 90)
    ON CONFLICT DO NOTHING RETURNING id INTO v_ct;
    v_novo := v_ct IS NOT NULL;
    IF v_novo THEN c := rx_prosp_mais(c, 'novos');
    ELSE SELECT id INTO v_ct FROM prosp_contatos WHERE telefone = v_tel OR (COALESCE(r->>'place_id', '') <> '' AND place_id = r->>'place_id') ORDER BY telefone = v_tel DESC LIMIT 1; END IF;
    v_vistos := v_vistos || v_tel;
    CONTINUE WHEN v_ct IS NULL;
    INSERT INTO prosp_publico_contatos (publico_id, contato_id, selecionado, busca_id, entrou_em)
    VALUES (pb.id, v_ct, v_sel AND NOT (tel->>'sit' = 'revisar' AND q->>'revisar_numero' = 'manual'), b.id, agora)
    ON CONFLICT DO NOTHING;
    IF NOT FOUND THEN c := rx_prosp_mais(c, 'ja_no_publico');
    ELSIF NOT v_novo THEN c := rx_prosp_mais(c, 'de_outro_publico'); END IF;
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

-- ============================================================ disparo: do público ao lead

-- Lote do 51 (cópia do sql/032). sql/036: depois dos follow-ups e das novas tentativas dos leads na fila, pega um
-- contato dos públicos do conjunto (o passo 3).
CREATE OR REPLACE FUNCTION rx_prosp_lote() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  t jsonb := rx_prosp_travas(); agora timestamptz := rx_prosp_agora(); v_hoje date := rx_prosp_hoje(); n prosp_numeros; j prosp_conjuntos;
  l prosp_leads; cfg jsonb; camp jsonb; en jsonb; an jsonb; v_token text; v_teto int; v_texto text; v_autor text; v_msg bigint;
  v_anuncio text; v_versao int; out jsonb := '[]'; v_ini timestamptz := (v_hoje::timestamp AT TIME ZONE 'America/Sao_Paulo'); v_excl text; v_pausa int; ct record;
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
      -- 3) sql/036 (DEC-088): um contato disponível dos públicos do conjunto (pontuação ou sorteio). Tudo é conferido de
      --    novo aqui: público ativo e do fuso da entrega, prazo do contato, "não contatar", clientes, demonstração e mini
      --    teste, órgãos públicos e os dias do conjunto desde a última abordagem. O lead nasce agora; o telefone é único,
      --    então se outro conjunto pegou o mesmo contato, este pula (o mesmo contato nunca fica em dois conjuntos).
      IF v_texto IS NULL THEN
        v_anuncio := rx_prosp_sortear_anuncio(j.id);
        IF v_anuncio IS NOT NULL THEN
          FOR ct IN SELECT c.*, pc.publico_id, pc.busca_id FROM prosp_publico_contatos pc
                      JOIN prosp_contatos c ON c.id = pc.contato_id
                      JOIN prosp_publicos p ON p.id = pc.publico_id AND p.situacao = 'ativo'
                     WHERE pc.selecionado AND pc.publico_id IN (SELECT jsonb_array_elements_text(COALESCE(cfg->'publicos', '[]')))
                       AND rx_prosp_fuso_grupo(rx_prosp_config('publico', p.id)->>'fuso') = rx_prosp_fuso_grupo(en->>'fuso')
                       AND c.apagar_em > v_hoje
                       AND NOT EXISTS (SELECT 1 FROM prosp_leads x WHERE x.telefone = c.telefone OR (c.place_id IS NOT NULL AND x.place_id = c.place_id))
                       AND NOT EXISTS (SELECT 1 FROM prosp_abordados a WHERE a.resumo = rx_prosp_tel_resumo(c.telefone)
                                        AND a.ultima > v_hoje - GREATEST((cfg #>> '{exclusoes,outra_campanha_dias}')::int, (t->>'outra_campanha_dias_min')::int))
                     ORDER BY CASE WHEN en->>'ordem' = 'sorteio' THEN random() * 100 ELSE 100 - c.pontos END, c.encontrado_em
                     LIMIT 5 FOR UPDATE OF pc SKIP LOCKED LOOP
            v_excl := rx_prosp_tel_excluido(ct.telefone);
            IF v_excl IS NULL AND rx_prosp_orgao_publico(ct.nome, ct.categoria) THEN v_excl := 'orgao_publico'; END IF;
            IF v_excl IS NOT NULL THEN   -- bloqueado para sempre: sai da seleção deste público (aparece como bloqueado)
              UPDATE prosp_publico_contatos SET selecionado = false, mudou_em = agora WHERE publico_id = ct.publico_id AND contato_id = ct.id;
              CONTINUE;
            END IF;
            SELECT versao INTO v_versao FROM prosp_anuncios WHERE id = v_anuncio;
            INSERT INTO prosp_leads (id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, busca_id, publico_id, place_id, nome, telefone,
                                     cidade, bairro, nicho, nota, avaliacoes, categoria, pontos, situacao, numero_revisar, origem_telefone, criado_em, apagar_em)
            VALUES (rx_prosp_codigo_lead(), j.campanha_id, j.id, v_anuncio, v_versao, n.id, ct.busca_id, ct.publico_id, ct.place_id, ct.nome, ct.telefone,
                    ct.cidade, ct.bairro, ct.nicho, ct.nota, ct.avaliacoes, ct.categoria, ct.pontos, 'na_fila', ct.numero_revisar, ct.origem_telefone, agora, ct.apagar_em)
            ON CONFLICT DO NOTHING RETURNING * INTO l;
            CONTINUE WHEN l.id IS NULL;
            an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = v_anuncio AND versao = v_versao);
            v_texto := rx_prosp_preencher(an->>'abordagem', l, camp->>'marca'); v_autor := 'disparo';
            EXIT;
          END LOOP;
        END IF;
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

-- ============================================================ medição por público (cópias do sql/032)

-- Contagens de um período (cópia do sql/032). sql/036: cada linha ganha o público (no fim, na mesma ordem das colunas de
-- prosp_indicadores_dia). Mudou o formato da saída, por isso sai e entra de novo.
DROP FUNCTION IF EXISTS rx_prosp_contar(date, date);
CREATE FUNCTION rx_prosp_contar(p_de date, p_ate date)
RETURNS TABLE (dia date, campanha_id text, conjunto_id text, anuncio_id text, numero_id int, numeros jsonb, publico_id text) LANGUAGE sql STABLE AS $$
  WITH ev AS (
    SELECT (e.quando AT TIME ZONE 'America/Sao_Paulo')::date AS dia, l.campanha_id, l.conjunto_id, COALESCE(l.anuncio_id, '') AS anuncio_id, COALESCE(l.numero_id, 0) AS numero_id,
           COALESCE(l.publico_id, '') AS publico_id, e.evento, 1::numeric AS qtd,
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
    SELECT m.dia, m.campanha_id, m.conjunto_id, m.anuncio_id, COALESCE(m.numero_id, 0), COALESCE(m.publico_id, ''), x.evento, x.qtd,
           m.hora::text, extract(isodow FROM m.dia)::int::text, m.nicho, m.cidade, '', ''
      FROM prosp_mensagens m, LATERAL (VALUES
             ('followups', CASE WHEN m.autor = 'followup' AND m.situacao = 'enviada' THEN 1 END),
             ('mensagens_ia', CASE WHEN m.autor = 'ia' AND m.situacao = 'enviada' THEN 1 END),
             ('falhas', CASE WHEN m.direcao = 'saiu' AND m.situacao = 'falhou' AND m.erro <> 'sem_whatsapp' THEN 1 END),
             ('sem_whatsapp', CASE WHEN m.situacao = 'falhou' AND m.erro = 'sem_whatsapp' THEN 1 END),
             ('tokens_entrada', m.tokens_entrada), ('tokens_saida', m.tokens_saida)) x(evento, qtd)
     WHERE m.dia BETWEEN p_de AND p_ate AND x.qtd IS NOT NULL AND x.qtd <> 0),
  porchave AS (
    SELECT ev.dia, ev.campanha_id, ev.conjunto_id, ev.anuncio_id, ev.numero_id, ev.publico_id, d.dim, d.valor, ev.evento, sum(ev.qtd) AS qtd
      FROM ev, LATERAL (VALUES ('total', ''), ('hora', ev.hora), ('dia_semana', ev.dia_semana), ('nicho', ev.nicho), ('cidade', ev.cidade),
                               ('faixa_nota', ev.faixa_nota), ('categoria', ev.categoria)) d(dim, valor)
     WHERE d.dim = 'total' OR COALESCE(d.valor, '') <> ''
     GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9),
  porvalor AS (
    SELECT dia, campanha_id, conjunto_id, anuncio_id, numero_id, publico_id, dim, valor, jsonb_object_agg(evento, qtd) AS c
      FROM porchave GROUP BY 1, 2, 3, 4, 5, 6, 7, 8),
  pordim AS (
    SELECT dia, campanha_id, conjunto_id, anuncio_id, numero_id, publico_id, dim,
           CASE WHEN dim = 'total' THEN (array_agg(c))[1] ELSE jsonb_object_agg(valor, c) END AS c
      FROM porvalor GROUP BY 1, 2, 3, 4, 5, 6, 7)
  SELECT dia, campanha_id, conjunto_id, anuncio_id, numero_id, jsonb_object_agg(dim, c), publico_id FROM pordim GROUP BY 1, 2, 3, 4, 5, publico_id;
$$;

-- Foto do dia (cópia do sql/032). sql/036: com o público.
CREATE OR REPLACE FUNCTION rx_prosp_foto_dia(p_dia date) RETURNS int LANGUAGE plpgsql AS $$
DECLARE k int;
BEGIN
  DELETE FROM prosp_indicadores_dia WHERE dia = p_dia;
  INSERT INTO prosp_indicadores_dia (dia, campanha_id, conjunto_id, anuncio_id, numero_id, publico_id, numeros)
  SELECT dia, campanha_id, conjunto_id, anuncio_id, numero_id, publico_id, numeros FROM rx_prosp_contar(p_dia, p_dia);
  GET DIAGNOSTICS k = ROW_COUNT;
  RETURN k;
END $$;

-- Prazos de guarda (cópia do sql/032). sql/036: os contatos dos públicos.
CREATE OR REPLACE FUNCTION rx_prosp_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ids text[]; k_leads int; k_msg int; k_outros int := 0; x int; v_hoje date := rx_prosp_hoje(); k_contatos int;
BEGIN
  SELECT COALESCE(array_agg(id), '{}') INTO v_ids FROM prosp_leads
   WHERE apagar_em <= v_hoje                                                          -- prazo do lead (90, 180 ou 30 dias)
      OR (enviada_em IS NULL AND criado_em < rx_prosp_agora() - interval '90 days');  -- achado e nunca abordado
  UPDATE prosp_mensagens SET texto = NULL WHERE lead_id = ANY (v_ids) AND texto IS NOT NULL;
  DELETE FROM prosp_leads WHERE id = ANY (v_ids);
  GET DIAGNOSTICS k_leads = ROW_COUNT;
  -- sql/036: o contato que nunca virou lead sai 90 dias depois de encontrado, mesmo num público; o que virou lead fica
  -- enquanto o lead existir (e sai na limpeza seguinte à do lead).
  DELETE FROM prosp_contatos c WHERE c.apagar_em <= v_hoje AND NOT EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone);
  GET DIAGNOSTICS k_contatos = ROW_COUNT;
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
  RETURN jsonb_build_object('leads', k_leads, 'contatos', k_contatos, 'mensagens', k_msg, 'outros', k_outros);
END $$;

-- Relatório (cópia do sql/032). sql/036: nível e filtro "público"; os créditos do SerpAPI são rateados pelos envios de
-- cada público (antes, de cada campanha).
CREATE OR REPLACE FUNCTION rx_prosp_relatorio(d jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_hoje date := rx_prosp_hoje(); v_de date; v_ate date; v_nivel text := COALESCE(NULLIF(d->>'nivel', ''), 'campanha'); v_det text := COALESCE(d->>'detalhar', '');
  v_cmp text := COALESCE(d->>'campanha_id', ''); v_cj text := COALESCE(d->>'conjunto_id', ''); v_pb text := COALESCE(d->>'publico_id', ''); v_foto date; v_linhas jsonb; v_venc jsonb; v_cls jsonb;
  v_pc numeric; v_pti numeric; v_pto numeric; v_fixo numeric;
BEGIN
  v_de := CASE WHEN COALESCE(d->>'de', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN (d->>'de')::date ELSE v_hoje - 29 END;
  v_ate := CASE WHEN COALESCE(d->>'ate', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN LEAST((d->>'ate')::date, v_hoje) ELSE v_hoje END;
  IF v_nivel NOT IN ('campanha', 'conjunto', 'anuncio', 'numero', 'publico') OR v_det NOT IN ('', 'dia', 'hora', 'dia_semana', 'nicho', 'cidade', 'faixa_nota', 'categoria')
     OR v_de > v_ate OR v_ate - v_de > 800 THEN
    RETURN jsonb_build_object('erro', 'Período ou detalhamento inválido.');
  END IF;
  SELECT max(dia) INTO v_foto FROM prosp_indicadores_dia;
  v_pc := COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_credito_serpapi'), 0);
  v_pti := COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_entrada'), 0);
  v_pto := COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'preco_mil_tokens_saida'), 0);
  v_fixo := COALESCE((SELECT valor FROM prosp_custos WHERE tipo = 'fixo_mensal'), 0) * (v_ate - v_de + 1) / 30.0;

  WITH base AS (
    SELECT i.dia, i.campanha_id, i.conjunto_id, i.anuncio_id, i.numero_id, i.numeros, i.publico_id FROM prosp_indicadores_dia i
     WHERE v_foto IS NOT NULL AND i.dia BETWEEN v_de AND LEAST(v_ate, v_foto)
    UNION ALL
    SELECT c.dia, c.campanha_id, c.conjunto_id, c.anuncio_id, c.numero_id, c.numeros, c.publico_id FROM rx_prosp_contar(GREATEST(v_de, COALESCE(v_foto + 1, v_de)), v_ate) c
     WHERE GREATEST(v_de, COALESCE(v_foto + 1, v_de)) <= v_ate),
  filtrada AS (SELECT * FROM base WHERE (v_cmp = '' OR campanha_id = v_cmp) AND (v_cj = '' OR conjunto_id = v_cj) AND (v_pb = '' OR publico_id = v_pb)),
  -- uma linha por (chave, valor do detalhamento, campanha, evento)
  ev AS (
    SELECT CASE v_nivel WHEN 'campanha' THEN f.campanha_id WHEN 'conjunto' THEN f.conjunto_id WHEN 'anuncio' THEN f.anuncio_id WHEN 'publico' THEN f.publico_id ELSE f.numero_id::text END AS chave,
           CASE WHEN v_det = '' THEN '' WHEN v_det = 'dia' THEN f.dia::text ELSE dv.key END AS valor, f.publico_id AS grupo, e.key AS evento, sum(e.value::numeric) AS qtd
      FROM filtrada f
      LEFT JOIN LATERAL jsonb_each(CASE WHEN v_det NOT IN ('', 'dia') THEN COALESCE(f.numeros->v_det, '{}') END) dv ON true
      CROSS JOIN LATERAL jsonb_each_text(CASE WHEN v_det IN ('', 'dia') THEN f.numeros->'total' ELSE dv.value END) e
     GROUP BY 1, 2, 3, 4),
  porcmp AS (
    SELECT chave, valor, grupo, jsonb_object_agg(evento, qtd) AS c FROM ev GROUP BY 1, 2, 3),
  creditos AS (
    SELECT COALESCE(b.publico_id, '') AS grupo, sum(b.creditos) AS cr FROM prosp_buscas b   -- sql/036: créditos do público, rateados pelos envios dele
     WHERE (b.pedida_em AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN v_de AND v_ate GROUP BY 1),
  envcmp AS (SELECT grupo, sum(COALESCE((c->>'enviados')::numeric, 0)) AS env FROM porcmp GROUP BY 1),
  envtot AS (SELECT sum(env) AS env FROM envcmp),
  linhas AS (
    SELECT p.chave, p.valor,
           (SELECT jsonb_object_agg(k, s) FROM (SELECT k, sum((x.c->>k)::numeric) AS s FROM porcmp x, jsonb_object_keys(x.c) k
                                                 WHERE x.chave = p.chave AND x.valor = p.valor GROUP BY k) t) AS c,
           sum(COALESCE(cr.cr, 0) * v_pc * CASE WHEN ec.env > 0 THEN COALESCE((p.c->>'enviados')::numeric, 0) / ec.env ELSE 0 END) AS custo_serpapi,
           sum(v_fixo * CASE WHEN et.env > 0 THEN COALESCE((p.c->>'enviados')::numeric, 0) / et.env ELSE 0 END) AS custo_fixo
      FROM porcmp p LEFT JOIN creditos cr ON cr.grupo = p.grupo LEFT JOIN envcmp ec ON ec.grupo = p.grupo CROSS JOIN envtot et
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
    'colunas_salvas', (SELECT COALESCE(jsonb_object_agg(nome, config), '{}') FROM prosp_relatorios),
    'publicos', (SELECT COALESCE(jsonb_object_agg(id, nome), '{}') FROM prosp_publicos));   -- sql/036: nomes para o nível público
END $$;

-- Lead para a tela (cópia do sql/032). sql/036: com o público de onde veio.
CREATE OR REPLACE FUNCTION rx_prosp_lead_tela(l prosp_leads) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', l.id, 'nome', l.nome, 'telefone_fim', CASE WHEN l.telefone <> '' THEN '•••• ' || right(l.telefone, 4) ELSE '' END,
    'cidade', l.cidade, 'bairro', l.bairro, 'nicho', l.nicho, 'nota', l.nota, 'avaliacoes', l.avaliacoes, 'categoria', l.categoria, 'pontos', l.pontos,
    'situacao', l.situacao, 'motivo', l.motivo, 'campanha_id', l.campanha_id, 'conjunto_id', l.conjunto_id, 'anuncio_id', l.anuncio_id, 'anuncio_versao', l.anuncio_versao,
    'numero', (SELECT instancia FROM prosp_numeros WHERE id = l.numero_id), 'numero_revisar', l.numero_revisar, 'origem_telefone', l.origem_telefone,
    'mensagens_enviadas', l.mensagens_enviadas, 'ia_mensagens', l.ia_mensagens, 'proximo_envio_em', l.proximo_envio_em, 'assumido_em', l.assumido_em,
    'cliente_id', l.cliente_id, 'publico_id', l.publico_id, 'criado_em', l.criado_em, 'ultimo_contato_em', l.ultimo_contato_em, 'apagar_em', l.apagar_em,
    'funil', jsonb_build_object('enviada', l.enviada_em, 'entregue', l.entregue_em, 'lida', l.lida_em, 'respondeu', l.respondeu_em, 'positiva', l.positiva_em,
      'pediu_link', l.pediu_link_em, 'abriu_link', l.abriu_link_em, 'cadastrou', l.cadastrou_em, 'pagou', l.pagou_em, 'saiu', l.saiu_em, 'recusou', l.recusou_em));
$$;

-- ============================================================ Central › Prospecção › Públicos (DEC-088)

-- Telas e edições dos públicos. Chamada pela rx_central_prosp, depois da sessão, da chave e do nível. Nunca devolve o
-- telefone inteiro (só os 4 últimos dígitos).
CREATE OR REPLACE FUNCTION rx_central_prosp_publicos(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_id text := btrim(COALESCE(d->>'id', '')); o jsonb; r jsonb; v_pag int; v_filtro text := COALESCE(d->>'filtro', ''); v_busca text := rx_texto_busca(COALESCE(d->>'busca', ''));
  v_valor text := upper(COALESCE(d->>'valor', '')); v_k int := 0; v_ct bigint; pc prosp_publico_contatos; c prosp_contatos; v_txt text; v_num numeric;
BEGIN
  IF p_acao = 'prosp_publicos' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object(
      'publicos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'situacao', p.situacao, 'versao', p.versao, 'atualizado_em', p.atualizado_em,
          'termos', cfg->'busca'->'termos', 'lugares', cfg->'busca'->'lugares', 'fuso', cfg->>'fuso', 'novos_entram', cfg->>'novos_entram',
          'numeros', rx_prosp_publico_numeros(p.id), 'conjuntos', rx_prosp_publico_conjuntos(p.id),
          'creditos', jsonb_build_object('gastos', rx_prosp_creditos_publico_mes(p.id), 'limite', (cfg->>'creditos_mes')::int))
        ORDER BY p.situacao, p.atualizado_em DESC), '[]')
        FROM (SELECT p.*, rx_prosp_config('publico', p.id) AS cfg FROM prosp_publicos p) p),
      'creditos_mes', jsonb_build_object('gastos', rx_prosp_creditos_total_mes(), 'teto', rx_prosp_creditos_teto()),
      'busca_ligada', rx_central_cfg('prosp_busca') = 'SIM', 'fusos', to_jsonb(rx_prosp_fusos()))));

  ELSIF p_acao = 'prosp_publico' THEN
    o := rx_prosp_obj('publico', v_id);
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    v_pag := CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN GREATEST(1, (d->>'pagina')::int) ELSE 1 END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('objeto', o, 'config', rx_prosp_config('publico', v_id), 'travas', rx_prosp_travas(),
      'versoes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('versao', versao, 'criada_em', criada_em, 'criada_por', criada_por, 'motivo', motivo) ORDER BY versao DESC), '[]')
                    FROM prosp_versoes WHERE tipo = 'publico' AND objeto_id = v_id),
      'numeros', rx_prosp_publico_numeros(v_id), 'conjuntos', rx_prosp_publico_conjuntos(v_id), 'em_uso', rx_prosp_publico_em_uso(v_id),
      'creditos', jsonb_build_object('gastos', rx_prosp_creditos_publico_mes(v_id), 'limite', (rx_prosp_config('publico', v_id)->>'creditos_mes')::int,
                                     'total_gastos', rx_prosp_creditos_total_mes(), 'teto', rx_prosp_creditos_teto()),
      'buscas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', b.id, 'termo', b.termo, 'lugar', b.lugar, 'paginas', b.paginas, 'paginas_feitas', b.paginas_feitas,
                    'creditos', b.creditos, 'contagens', b.contagens, 'situacao', b.situacao, 'pedida_por', b.pedida_por, 'pedida_em', b.pedida_em, 'feita_em', b.feita_em) ORDER BY b.id DESC), '[]')
                 FROM (SELECT * FROM prosp_buscas b WHERE b.publico_id = v_id ORDER BY b.id DESC LIMIT 20) b),
      'pagina', v_pag,
      'contatos', (SELECT COALESCE(jsonb_agg(x.tela ORDER BY x.ordem1, x.ordem2 DESC, x.id), '[]') FROM (
          SELECT rx_prosp_contato_tela(ct, m) AS tela, ct.id, ct.apagar_em AS ordem1, ct.pontos AS ordem2, rx_prosp_contato_situacao(ct, m.selecionado) AS sit
            FROM prosp_publico_contatos m JOIN prosp_contatos ct ON ct.id = m.contato_id
           WHERE m.publico_id = v_id
             AND (v_busca = '' OR position(v_busca IN rx_texto_busca(ct.nome || ' ' || ct.cidade || ' ' || ct.bairro)) > 0)) x
         WHERE v_filtro = '' OR x.sit = v_filtro OR (v_filtro = 'bloqueado' AND x.sit IN ('nao_contatar', 'cliente', 'demonstracao', 'orgao_publico'))
            OR (v_filtro = 'expirando' AND x.ordem1 <= rx_prosp_hoje() + 7 AND x.sit NOT IN ('em_conjunto', 'abordado'))
         LIMIT 50 OFFSET (v_pag - 1) * 50))));

  ELSIF p_acao = 'prosp_publico_salvar' THEN
    r := rx_prosp_salvar('publico', d, p_nav);
    IF NOT (r->>'ok')::boolean THEN RETURN rx_prosp_resp(false, r - 'ok'); END IF;
    PERFORM rx_central_registrar('prosp_salvar', jsonb_build_object('tipo', 'publico', 'id', r->>'id', 'versao', (r->>'versao')::int,
      'campos', (SELECT COALESCE(jsonb_agg(m->>0), '[]') FROM jsonb_array_elements(r->'mudancas') m)), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', r->>'id', 'versao', (r->>'versao')::int, 'mudancas', r->'mudancas', 'mensagem', 'Salvo (versão ' || (r->>'versao') || ').'),
      '✏️ Prospecção: público ' || (r->>'id') || ' salvo (versão ' || (r->>'versao') || ').');

  ELSIF p_acao = 'prosp_publico_renomear' THEN
    v_txt := btrim(COALESCE(d->>'nome', ''));
    IF length(v_txt) NOT BETWEEN 3 AND 80 THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Nome: de 3 a 80 letras.')); END IF;
    o := rx_prosp_obj('publico', v_id);
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    UPDATE prosp_publicos SET nome = v_txt, atualizado_em = now() WHERE id = v_id;
    PERFORM rx_central_registrar('prosp_publico', jsonb_build_object('acao', 'renomear', 'id', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', o->>'nome', 'depois', v_txt, 'mensagem', 'Nome trocado.'));

  ELSIF p_acao = 'prosp_publico_duplicar' THEN
    v_txt := rx_prosp_duplicar('publico', v_id, NULL, p_nav);
    IF v_txt IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    PERFORM rx_central_registrar('prosp_duplicar', jsonb_build_object('tipo', 'publico', 'de', v_id, 'para', v_txt), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('id', v_txt, 'mensagem', 'Cópia criada: ' || v_txt || ' (os contatos selecionados vão junto; nada foi buscado).'));

  ELSIF p_acao = 'prosp_publico_buscar' THEN
    IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A busca está desligada (chave "Busca no Google Maps" em Ajustes).')); END IF;
    r := rx_prosp_publico_pedir_buscas(v_id, p_nav);
    IF r ? 'erro' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', r->>'erro')); END IF;
    PERFORM rx_central_registrar('prosp_buscar', jsonb_build_object('publico', v_id, 'buscas', (r->>'pedidas')::int, 'puladas', (r->>'puladas')::int), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp((r->>'pedidas')::int > 0, r || jsonb_build_object('mensagem', CASE WHEN (r->>'pedidas')::int > 0
      THEN (r->>'pedidas') || ' busca(s) na fila; o workflow 50 traz uma página a cada 5 minutos e acrescenta os contatos novos.'
           || CASE WHEN (r->>'puladas')::int > 0 THEN ' ' || (r->>'puladas') || ' pulada(s) (feita há menos de "não repetir").' ELSE '' END
      ELSE 'Nada a buscar: os termos e lugares foram buscados há pouco (veja "não repetir").' END));

  ELSIF p_acao IN ('prosp_publico_contato_marcar', 'prosp_publico_contatos_lote') THEN
    IF v_valor NOT IN ('SIM', 'NAO') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Valor inválido (SIM = pôr de volta, NAO = tirar).')); END IF;
    IF rx_prosp_obj('publico', v_id) IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    IF p_acao = 'prosp_publico_contato_marcar' THEN
      v_ct := CASE WHEN COALESCE(d->>'contato_id', '') ~ '^\d{1,18}$' THEN (d->>'contato_id')::bigint END;
      SELECT * INTO pc FROM prosp_publico_contatos WHERE publico_id = v_id AND contato_id = v_ct FOR UPDATE;
      IF pc.contato_id IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Contato não está neste público.')); END IF;
      SELECT * INTO c FROM prosp_contatos WHERE id = v_ct;
      IF v_valor = 'SIM' AND (rx_prosp_tel_excluido(c.telefone) IS NOT NULL OR rx_prosp_orgao_publico(c.nome, c.categoria)) THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Este contato está bloqueado para sempre (não contatar, cliente, demonstração ou órgão público).'));
      END IF;
      UPDATE prosp_publico_contatos SET selecionado = (v_valor = 'SIM'), mudou_em = now() WHERE publico_id = v_id AND contato_id = v_ct;
      PERFORM rx_central_registrar('prosp_publico', jsonb_build_object('acao', CASE WHEN v_valor = 'SIM' THEN 'por_de_volta' ELSE 'tirar' END, 'id', v_id, 'contato', v_ct), p_ip, p_nav, p_sessao);
      RETURN rx_prosp_resp(true, jsonb_build_object('antes', CASE WHEN pc.selecionado THEN 'SIM' ELSE 'NAO' END, 'depois', v_valor,
        'situacao', rx_prosp_contato_situacao(c, v_valor = 'SIM')));
    END IF;
    -- Em lote: os contatos da lista (até 500) ou, com "todos", o público inteiro. Pôr de volta pula os bloqueados.
    WITH alvo AS (
      SELECT m.contato_id FROM prosp_publico_contatos m JOIN prosp_contatos ct ON ct.id = m.contato_id
       WHERE m.publico_id = v_id AND m.selecionado <> (v_valor = 'SIM')
         AND (COALESCE((d->>'todos')::boolean, false) OR m.contato_id IN (SELECT x::bigint FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'contatos') = 'array' THEN d->'contatos' ELSE '[]' END) x
                                                                           WHERE x ~ '^\d{1,18}$' LIMIT 500))
         AND (v_valor = 'NAO' OR (rx_prosp_tel_excluido(ct.telefone) IS NULL AND NOT rx_prosp_orgao_publico(ct.nome, ct.categoria)))),
    feitos AS (UPDATE prosp_publico_contatos m SET selecionado = (v_valor = 'SIM'), mudou_em = now() FROM alvo
                WHERE m.publico_id = v_id AND m.contato_id = alvo.contato_id RETURNING 1)
    SELECT count(*) INTO v_k FROM feitos;
    PERFORM rx_central_registrar('prosp_publico', jsonb_build_object('acao', CASE WHEN v_valor = 'SIM' THEN 'por_de_volta_lote' ELSE 'tirar_lote' END, 'id', v_id, 'quantos', v_k), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('quantos', v_k, 'mensagem', v_k || CASE WHEN v_valor = 'SIM' THEN ' contato(s) postos de volta.' ELSE ' contato(s) tirados.' END),
      CASE WHEN v_valor = 'SIM' AND v_k > 0 THEN '✅ Prospecção: ' || v_k || ' contato(s) postos de volta no público ' || v_id || '.' ELSE '' END);

  ELSIF p_acao = 'prosp_publico_arquivar' THEN
    o := rx_prosp_obj('publico', v_id);
    IF o IS NULL THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Público não encontrado.')); END IF;
    IF v_valor = 'NAO' THEN
      UPDATE prosp_publicos SET situacao = 'ativo', atualizado_em = now() WHERE id = v_id;
    ELSE
      IF jsonb_array_length(rx_prosp_publico_conjuntos(v_id)) > 0 THEN
        RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Um ou mais conjuntos usam este público: tire-o dos conjuntos antes de arquivar.'));
      END IF;
      UPDATE prosp_publicos SET situacao = 'arquivado', atualizado_em = now() WHERE id = v_id;
      UPDATE prosp_buscas SET situacao = CASE WHEN paginas_feitas > 0 THEN 'feita' ELSE 'falhou' END, feita_em = rx_prosp_agora(), rodando_desde = NULL
       WHERE publico_id = v_id AND situacao IN ('pedida', 'rodando');
    END IF;
    PERFORM rx_central_registrar('prosp_publico', jsonb_build_object('acao', CASE WHEN v_valor = 'NAO' THEN 'desarquivar' ELSE 'arquivar' END, 'id', v_id), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', o->>'situacao', 'depois', CASE WHEN v_valor = 'NAO' THEN 'ativo' ELSE 'arquivado' END,
      'mensagem', CASE WHEN v_valor = 'NAO' THEN 'Público de volta.' ELSE 'Público arquivado: não busca nem entrega. Os contatos seguem o prazo de 90 dias.' END));

  ELSIF p_acao = 'prosp_creditos_teto_salvar' THEN
    v_num := rx_prosp_num(d->'valor');
    IF v_num IS NULL OR v_num < 0 OR v_num > 20000 OR v_num <> trunc(v_num) THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Teto geral: de 0 a 20.000 créditos por mês.')); END IF;
    SELECT valor INTO v_txt FROM prosp_ajustes WHERE chave = 'creditos_mes_total';
    UPDATE prosp_ajustes SET valor = v_num, atualizado_em = now() WHERE chave = 'creditos_mes_total';
    PERFORM rx_central_registrar('prosp_creditos_teto', jsonb_build_object('antes', v_txt, 'depois', v_num), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(true, jsonb_build_object('antes', v_txt, 'depois', v_num, 'mensagem', 'Teto geral do mês: ' || v_num || ' créditos.'),
      '💳 Prospecção: teto geral de créditos do SerpAPI no mês de ' || COALESCE(v_txt, '?') || ' para ' || v_num || '.');
  END IF;
  RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Ação inválida.'));
END $$;

-- ============================================================ Central: níveis e caminhos (cópias)

-- Níveis (cópia do sql/031). sql/036: as ações dos públicos (DEC-088).
CREATE OR REPLACE FUNCTION rx_central_niveis() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'acoes', '{
      "cliente_editar_assistente": 1, "cliente_editar_configuracoes": 1, "cliente_editar_recursos": 1, "editar_limites": 1,
      "franquia_aviso_registrar": 1, "chave_api_limites": 1, "asaas_foto_atualizar": 1,
      "situacao_pausar": 2, "situacao_retomar": 2, "situacao_reativar": 2, "cancelamento_desfazer": 2,
      "link_painel_reenviar": 2, "link_conectar_reenviar": 2, "reenviar_onboarding": 2, "recurso_liberar": 2, "recurso_revogar": 2,
      "cliente_editar_empresa": 2, "chave_api_criar": 2, "aviso_destino_definir": 2, "aviso_destino_desligar": 2, "desfazer": 2,
      "plano_trocar": 3, "situacao_suspender": 3, "cancelamento_agendar": 3, "preco_especial": 3, "cobranca_proxima_data": 3,
      "cobranca_vencimento": 3, "implantacao_isentar": 3, "pagamento_receber_dinheiro": 3, "teste_estender": 3,
      "link_painel_novo": 3, "chave_api_revogar": 3, "cobranca_teste_definir": 3,
      "prosp_campanha_salvar": 1, "prosp_conjunto_salvar": 1, "prosp_anuncio_salvar": 1, "prosp_duplicar": 1, "prosp_regra_salvar": 1,
      "prosp_regra_ligar": 1, "prosp_anotar": 1, "prosp_custos_salvar": 1, "prosp_relatorio_salvar": 1, "prosp_numero_situacao": 1,
      "prosp_lead_aprovar": 1, "prosp_lead_marcar": 1, "prosp_lead_assumir": 1, "prosp_ligar": 2, "prosp_apagar_rascunho": 2,
      "prosp_numero_criar": 2, "prosp_numero_qr": 2, "prosp_numero_desconectar": 2, "prosp_numero_webhook": 2, "prosp_numero_teto": 2,
      "prosp_buscar_agora": 2, "prosp_leads_aprovar_todos": 2, "prosp_lead_nao_contatar": 2, "prosp_lead_devolver": 2, "prosp_exportar": 2,
      "prosp_encerrar": 3, "prosp_numero_apagar": 3,
      "prosp_publico_salvar": 1, "prosp_publico_renomear": 1, "prosp_publico_duplicar": 1, "prosp_publico_contato_marcar": 1,
      "prosp_publico_buscar": 2, "prosp_publico_contatos_lote": 2, "prosp_publico_arquivar": 2, "prosp_creditos_teto_salvar": 2
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave",
      "prosp_ligar": "desligar/pausar = um toque (nível 1); ligar campanha = nível 3 (nome da campanha); ligar conjunto, anúncio ou número = nível 2",
      "prosp_salvar": "salvar uma camada ativa sobe para o nível 2; trocar o número de um conjunto = nível 3 (nome do conjunto)",
      "prosp_regra_ligar": "desligar uma regra sua = nível 2",
      "prosp_encerrar": "nível 3: o nome da campanha, do conjunto ou do anúncio",
      "prosp_numero_apagar": "nível 3: o nome da instância (prospec-…)",
      "prosp_publico_salvar": "nível 2 quando um conjunto ativo usa o público",
      "prosp_publico_contato_marcar": "tirar = um toque; pôr de volta = nível 2 quando um conjunto ativo usa o público",
      "prosp_conjunto_publicos": "pôr um público num conjunto ativo = nível 3 (nome do conjunto)",
      "ligar_chave": "prosp_busca e prosp_ia: ligar = nível 2; prosp_disparo: ligar = nível 3 (\"Disparo de prospecção\") e só com a Política v10 e o balanceamento; desligar = um toque"
    }'::jsonb);
$$;

-- Nível de uma ação (cópia do sql/031). sql/036: público em conjunto ativo.
CREATE OR REPLACE FUNCTION rx_central_nivel(p_acao text, d jsonb) RETURNS int LANGUAGE plpgsql STABLE AS $$
DECLARE o jsonb; v_tipo text; v_novos jsonb;
BEGIN
  IF p_acao = 'editar_limites' AND upper(btrim(COALESCE(d #>> '{campos,limitar_franquia}', ''))) = 'SIM' THEN RETURN 2; END IF;
  IF p_acao = 'cobranca_teste_definir' AND COALESCE(d ->> 'cliente_id', '') = '' THEN RETURN 2; END IF;
  -- Prospecção (sql/031, DEC-078): desligar/pausar é um toque; ligar campanha é nível 3; o resto, nível 2.
  IF p_acao = 'prosp_ligar' THEN
    RETURN CASE WHEN upper(COALESCE(d->>'valor', '')) = 'NAO' THEN 1 WHEN d->>'tipo' = 'campanha' THEN 3 ELSE 2 END;
  END IF;
  IF p_acao = 'prosp_regra_ligar' THEN RETURN CASE WHEN upper(COALESCE(d->>'valor', '')) = 'NAO' THEN 2 ELSE 1 END; END IF;
  IF p_acao IN ('prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar') AND COALESCE(d->>'id', '') <> '' THEN
    v_tipo := split_part(p_acao, '_', 2);
    o := rx_prosp_obj(v_tipo, d->>'id');
    IF o IS NOT NULL THEN
      IF v_tipo = 'conjunto' AND (o->>'numero_id') IS NOT NULL AND (o->>'numero_id') IS DISTINCT FROM NULLIF(d->>'numero_id', '') THEN RETURN 3; END IF;
      -- sql/036: pôr um público num conjunto ativo muda quem vai receber mensagem: nível 3 (o nome do conjunto).
      IF v_tipo = 'conjunto' AND o->>'situacao' = 'ativo' AND EXISTS (
           SELECT 1 FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d #> '{config,publicos}') = 'array' THEN d #> '{config,publicos}' ELSE '[]' END) x
            WHERE NOT (COALESCE(rx_prosp_config('conjunto', o->>'id')->'publicos', '[]') ? x)) THEN RETURN 3; END IF;
      IF o->>'situacao' IN ('ativa', 'ativo') THEN RETURN 2; END IF;
    END IF;
  END IF;
  -- sql/036: públicos em uso por conjunto ativo pedem o nível 2 para mudar a busca ou pôr um contato de volta.
  IF p_acao = 'prosp_publico_salvar' AND COALESCE(d->>'id', '') <> '' AND rx_prosp_publico_em_uso(d->>'id') THEN RETURN 2; END IF;
  IF p_acao = 'prosp_publico_contato_marcar' AND upper(COALESCE(d->>'valor', '')) = 'SIM' AND rx_prosp_publico_em_uso(COALESCE(d->>'id', '')) THEN RETURN 2; END IF;
  RETURN (rx_central_niveis() #>> ARRAY['acoes', p_acao])::int;
END $$;

-- Leituras sem nível (cópia do sql/035). sql/036: as telas dos públicos.
CREATE OR REPLACE FUNCTION rx_central_leituras() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo',
    'registro', 'chaves_api', 'agregados', 'cliente_sensivel',
    'prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
    'prosp_relatorio', 'prosp_buscas', 'prosp_publicos', 'prosp_publico'];   -- sql/036
$$;

-- Telas e edições da prospecção (cópia do sql/032). sql/036: as ações dos públicos vão para a rx_central_prosp_publicos;
-- o conjunto só liga com público; a árvore da tela inicial traz os públicos de cada conjunto.
CREATE OR REPLACE FUNCTION rx_central_prosp(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  TELAS CONSTANT text[] := ARRAY['prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead', 'prosp_relatorio', 'prosp_buscas',
                                 'prosp_publicos', 'prosp_publico'];   -- sql/036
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
  -- sql/036: os públicos (DEC-088).
  IF p_acao LIKE 'prosp\_publico%' OR p_acao = 'prosp_creditos_teto_salvar' THEN
    RETURN rx_central_prosp_publicos(p_acao, d, p_sessao, p_ip, p_nav);
  END IF;
  IF v_tipo = 'publico' AND p_acao NOT IN ('prosp_objeto', 'prosp_historico') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.')); END IF;
  IF p_acao IN ('prosp_ligar', 'prosp_encerrar', 'prosp_apagar_rascunho', 'prosp_duplicar', 'prosp_objeto', 'prosp_historico')
     AND v_tipo NOT IN ('campanha', 'conjunto', 'anuncio', 'numero', 'publico') THEN
    RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.'));
  END IF;
  IF v_tipo = 'numero' AND p_acao NOT IN ('prosp_ligar') THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Tipo inválido.')); END IF;

  -- ---------------------------------------------------------------- telas
  IF p_acao = 'prosp_inicio' THEN
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object(
      'campanhas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'situacao', c.situacao, 'versao', c.versao, 'atualizada_em', c.atualizada_em,
          'conjuntos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', j.id, 'nome', j.nome, 'situacao', j.situacao, 'versao', j.versao, 'pausa_motivo', j.pausa_motivo,
              'publicos', COALESCE(rx_prosp_config('conjunto', j.id)->'publicos', '[]'),   -- sql/036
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
    -- sql/036: o conjunto só liga com pelo menos um público.
    IF v_tipo = 'conjunto' AND v_valor = 'SIM' AND jsonb_array_length(COALESCE(rx_prosp_config('conjunto', o->>'id')->'publicos', '[]')) = 0 THEN
      RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Escolha pelo menos um público para o conjunto antes de ligar.'));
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

-- Telas e ações do motor (cópia do sql/032). sql/036: leads e buscas por público, créditos por público e o teto geral,
-- "buscar agora" pelos públicos.
CREATE OR REPLACE FUNCTION rx_central_prosp_motor(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  l prosp_leads; o jsonb; v_pag int; v_txt text; v_k int := 0; v_pulei int := 0; cfg jsonb; t text; lg text; v_csv text; v_filtro text;
  v_cmp text := COALESCE(d->>'campanha_id', ''); v_cj text := COALESCE(d->>'conjunto_id', ''); v_an text := COALESCE(d->>'anuncio_id', '');
  v_sit text := COALESCE(d->>'situacao', ''); v_busca text := rx_texto_busca(COALESCE(d->>'busca', '')); v_pb text := COALESCE(d->>'publico_id', ''); r jsonb; v_pbs jsonb;
BEGIN
  IF p_acao = 'prosp_leads' THEN
    v_pag := CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN GREATEST(1, (d->>'pagina')::int) ELSE 1 END;
    RETURN rx_prosp_resp(true, jsonb_build_object('dados', jsonb_build_object('pagina', v_pag,
      'total', (SELECT count(*) FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb)
                  AND (v_sit = '' OR x.situacao = v_sit) AND (v_busca = '' OR position(v_busca IN rx_texto_busca(x.nome || ' ' || x.cidade || ' ' || x.bairro || ' ' || x.id)) > 0)),
      'por_situacao', (SELECT COALESCE(jsonb_object_agg(situacao, q), '{}') FROM (SELECT x.situacao, count(*) AS q FROM prosp_leads x
                        WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb) GROUP BY 1) s),
      'leads', (SELECT COALESCE(jsonb_agg(rx_prosp_lead_tela(x) ORDER BY x.ultimo_contato_em DESC NULLS LAST, x.pontos DESC, x.id), '[]') FROM (
                  SELECT * FROM prosp_leads x WHERE (v_cmp = '' OR x.campanha_id = v_cmp) AND (v_cj = '' OR x.conjunto_id = v_cj) AND (v_an = '' OR x.anuncio_id = v_an) AND (v_pb = '' OR x.publico_id = v_pb)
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
      'buscas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', b.id, 'publico_id', b.publico_id, 'conjunto_id', b.conjunto_id, 'versao', b.versao, 'termo', b.termo, 'lugar', b.lugar,
                   'paginas', b.paginas, 'paginas_feitas', b.paginas_feitas, 'creditos', b.creditos, 'contagens', b.contagens, 'situacao', b.situacao,
                   'pedida_por', b.pedida_por, 'pedida_em', b.pedida_em, 'feita_em', b.feita_em) ORDER BY b.id DESC), '[]')
                 FROM (SELECT * FROM prosp_buscas b WHERE (v_pb = '' OR b.publico_id = v_pb) ORDER BY b.id DESC LIMIT 50) b),
      -- sql/036: créditos por público (no mês) e o teto geral do mês.
      'creditos_mes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('publico_id', p.id, 'gastos', rx_prosp_creditos_publico_mes(p.id),
                         'limite', (rx_prosp_config('publico', p.id)->>'creditos_mes')::int) ORDER BY p.id), '[]') FROM prosp_publicos p WHERE p.situacao = 'ativo'),
      'creditos_total', jsonb_build_object('gastos', rx_prosp_creditos_total_mes(), 'teto', rx_prosp_creditos_teto()),
      'busca_ligada', rx_central_cfg('prosp_busca') = 'SIM')));

  ELSIF p_acao = 'prosp_buscar_agora' THEN
    -- sql/036: busca do público (publico_id) ou de todos os públicos do conjunto (conjunto_id).
    IF rx_central_cfg('prosp_busca') <> 'SIM' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'A busca está desligada (chave "prosp_busca" em Configurações).')); END IF;
    IF v_pb <> '' THEN v_pbs := jsonb_build_array(v_pb);
    ELSE
      o := rx_prosp_obj('conjunto', v_cj);
      IF o IS NULL OR o->>'situacao' = 'encerrado' THEN RETURN rx_prosp_resp(false, jsonb_build_object('mensagem', 'Conjunto não encontrado ou encerrado.')); END IF;
      v_pbs := COALESCE(rx_prosp_config('conjunto', v_cj)->'publicos', '[]');
    END IF;
    FOR t IN SELECT jsonb_array_elements_text(v_pbs) LOOP
      r := rx_prosp_publico_pedir_buscas(t, p_nav);
      v_k := v_k + COALESCE((r->>'pedidas')::int, 0); v_pulei := v_pulei + COALESCE((r->>'puladas')::int, 0);
    END LOOP;
    PERFORM rx_central_registrar('prosp_buscar', jsonb_build_object('conjunto', v_cj, 'publico', v_pb, 'buscas', v_k, 'puladas', v_pulei), p_ip, p_nav, p_sessao);
    RETURN rx_prosp_resp(v_k > 0, jsonb_build_object('pedidas', v_k, 'puladas', v_pulei, 'mensagem', CASE WHEN v_k > 0
      THEN v_k || ' busca(s) na fila; o workflow 50 traz uma página a cada 5 minutos.' || CASE WHEN v_pulei > 0 THEN ' ' || v_pulei || ' pulada(s) (feita há menos de "não repetir").' ELSE '' END
      WHEN jsonb_array_length(v_pbs) = 0 THEN 'O conjunto não tem público: a busca agora fica em Prospecção › Públicos.'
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

-- rx_central (cópia do sql/035). sql/036: as ações dos públicos vão para a rx_central_prosp.
CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_nivel int;
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL));

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');

  ELSIF p_acao = 'senha_nova' THEN
    -- A senha é conferida antes do código: senha curta não gasta tentativa.
    IF length(COALESCE(d->>'senha', '')) < 12 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 12 caracteres.'));
    END IF;
    r := rx_central_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    v_primeira := a.senha_hash IS NULL;
    UPDATE central_acesso SET senha_hash = crypt(d->>'senha', gen_salt('bf', 12)), senha_trocada_em = now(), atualizado_em = now() WHERE id = 1;
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE encerrada_em IS NULL;
    UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;   -- códigos de entrada pendentes também caem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  ELSIF p_acao = 'config' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'chaves', (SELECT jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'descricao', descricao, 'fase', fase, 'so_por_sql', so_por_sql) ORDER BY fase, chave) FROM central_config),
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao),
      'niveis', rx_central_niveis(),
      'prosp_motor', rx_prosp_motor()));   -- sql/035: sinal de vida do 52 e do 53 nos Ajustes

  ELSIF p_acao = 'ligar_chave' THEN
    -- Num toque (DEC-066, substitui o CONFIRMAR da DEC-062): registro, aviso no Telegram e "Desfazer" na página (que é
    -- mudar de novo). Chave "só por SQL" continua recusada (DEC-057).
    SELECT * INTO k FROM central_config WHERE chave = d->>'chave' FOR UPDATE;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave desconhecida.'));
    END IF;
    IF k.so_por_sql THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta chave só muda por SQL num pull request (DEC-057).'));
    END IF;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    -- Prospecção (DEC-078, DEC-072): desligar é um toque; ligar a busca e a IA é nível 2; ligar o disparo é nível 3 (digitar
    -- "Disparo de prospecção") e só depois da Política v10 publicada e do teste de balanceamento (chaves só por SQL).
    IF k.chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_' || k.chave, d, CASE WHEN k.chave = 'prosp_disparo' THEN 3 ELSE 2 END);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF k.chave = 'prosp_disparo' AND (rx_central_cfg('prosp_politica_v10') <> 'SIM' OR rx_central_cfg('prosp_balanceamento') <> 'SIM') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'O disparo só liga depois da Política de Privacidade v10 publicada e do teste de balanceamento (DEC-072).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  -- Níveis de confirmação (DEC-066, sql/030): conferidos aqui, antes de qualquer edição. Passou: o pedido segue para as
  -- funções de sempre (rx_central_cliente e rx_central_editar, sem mudança), com o "CONFIRMAR" e o código da clínica que
  -- elas esperam.
  v_nivel := rx_central_nivel(p_acao, d);
  -- sql/035 (DEC-085): ação sem nível só passa se for uma leitura da lista fixa; edição sem nível é recusada (antes seguia
  -- como nível 1). Ação desconhecida também para aqui.
  IF v_nivel IS NULL AND NOT (p_acao = ANY (rx_central_leituras())) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sem_nivel', true,
      'mensagem', 'Ação inválida ou sem nível de confirmação: recusada.'));
  END IF;
  IF v_nivel IS NOT NULL THEN
    r := rx_central_conferir_nivel(p_acao, d, v_nivel);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
  END IF;

  -- Prospecção (sql/031, DEC-069 a DEC-079): telas e edições de Marketing › Prospecção. A chave de cada parte e as regras
  -- ficam na rx_central_prosp; o nível já foi conferido acima.
  IF p_acao IN ('prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
                'prosp_relatorio', 'prosp_buscas', 'prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar',
                'prosp_duplicar', 'prosp_regra_salvar', 'prosp_regra_ligar', 'prosp_anotar', 'prosp_custos_salvar',
                'prosp_relatorio_salvar', 'prosp_numero_situacao', 'prosp_lead_aprovar', 'prosp_lead_marcar', 'prosp_lead_assumir',
                'prosp_ligar', 'prosp_apagar_rascunho', 'prosp_numero_criar', 'prosp_numero_qr', 'prosp_numero_desconectar',
                'prosp_numero_webhook', 'prosp_numero_teto', 'prosp_buscar_agora', 'prosp_leads_aprovar_todos',
                'prosp_lead_nao_contatar', 'prosp_lead_devolver', 'prosp_exportar', 'prosp_encerrar', 'prosp_numero_apagar',
                'prosp_publicos', 'prosp_publico', 'prosp_publico_salvar', 'prosp_publico_renomear', 'prosp_publico_duplicar', 'prosp_publico_buscar', 'prosp_publico_contato_marcar', 'prosp_publico_contatos_lote', 'prosp_publico_arquivar', 'prosp_creditos_teto_salvar') THEN   -- sql/036: públicos
    BEGIN
      RETURN rx_central_prosp(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Aba Clientes (sql/029): ações novas e os limites (com as regras da cláusula 11.4). O desfazer das edições novas
  -- fica aqui; o das antigas continua na rx_central_editar.
  IF p_acao IN ('cliente_sensivel', 'cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes',
                'cliente_editar_recursos', 'editar_limites', 'franquia_aviso_registrar', 'recurso_liberar', 'recurso_revogar',
                'plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                'pagamento_receber_dinheiro', 'asaas_foto_atualizar', 'teste_estender', 'cobranca_teste_definir', 'situacao_suspender',
                'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer',
                'link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar', 'chave_api_limites')
     OR (p_acao = 'desfazer' AND EXISTS (SELECT 1 FROM central_registro rg WHERE rg.id = NULLIF(d->>'registro_id', '')::bigint
                                          AND rg.evento = ANY (rx_central_desfaziveis()))) THEN
    BEGIN
      RETURN rx_central_cliente(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Edições (fase 3)
  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'chave_api_revogar', 'aviso_destino_definir',
                'aviso_destino_desligar', 'desfazer') THEN
    BEGIN
      RETURN rx_central_editar(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Telas (leitura)
  v_tela := CASE p_acao WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
    WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
    WHEN 'funil' THEN 'tela_funil' WHEN 'sessoes' THEN 'tela_sessoes' WHEN 'funil_completo' THEN 'tela_funil_completo'
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes' END;
  IF v_tela IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF rx_central_cfg(v_tela) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_tela, 'mensagem', 'Esta tela está desligada.'));
  END IF;
  r := CASE p_acao
    WHEN 'inicio' THEN rx_central_tela_inicio()
    WHEN 'clientes' THEN rx_central_tela_clientes()
    WHEN 'cliente' THEN rx_central_tela_cliente(d->>'cliente_id')
    WHEN 'dinheiro' THEN rx_central_tela_dinheiro()
    WHEN 'uso' THEN rx_central_tela_uso()
    WHEN 'sistema' THEN rx_central_tela_sistema()
    WHEN 'avisos' THEN rx_central_tela_avisos(d)
    WHEN 'funil' THEN rx_central_tela_funil()
    WHEN 'sessoes' THEN rx_central_tela_sessoes(v_sessao)
    WHEN 'funil_completo' THEN rx_central_tela_funil_completo()
    WHEN 'registro' THEN rx_central_tela_registro()
    WHEN 'chaves_api' THEN rx_central_tela_chaves_api()
    WHEN 'agregados' THEN rx_central_tela_agregados() END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;

-- ============================================================ migração (só o que ainda está no formato antigo)

-- Cada conjunto que tem busca na versão em uso ganha um público com ela ("<nome do conjunto> (busca)"), e uma versão nova
-- sem a busca, usando o público (a versão antiga fica no histórico; versões não mudam). Os leads que nunca receberam
-- mensagem viram contatos do público, com a mesma data e o mesmo prazo (na fila = selecionado; para aprovar ou
-- descartado = tirado). Os outros leads, as buscas, as mensagens e a foto do dia ganham o público. Nada é apagado: o lead
-- só sai depois que o contato dele foi gravado. Rodar de novo não faz nada (nenhum conjunto tem mais busca).
-- Fica como função (rx_prosp_migrar_publicos) para os cenários de teste migrarem os dados deles do mesmo jeito.
CREATE OR REPLACE FUNCTION rx_prosp_migrar_publicos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE j record; cfg jsonb; ncfg jsonb; pcfg jsonb; v_pb text; l prosp_leads; v_ct bigint; v_camp jsonb; k_pb int := 0; k_ct int := 0; k_ld int := 0;
BEGIN
  FOR j IN SELECT * FROM prosp_conjuntos ORDER BY id LOOP
    cfg := rx_prosp_config('conjunto', j.id);
    CONTINUE WHEN cfg IS NULL OR NOT (cfg ? 'busca');
    v_camp := rx_prosp_config('campanha', j.campanha_id);
    v_pb := 'PB-' || lpad(nextval('prosp_seq_publico')::text, 4, '0');
    pcfg := rx_prosp_padrao('publico') || jsonb_build_object(
      'busca', (rx_prosp_padrao('publico')->'busca') || COALESCE(cfg->'busca', '{}'),
      'qualificacao', ((rx_prosp_padrao('publico')->'qualificacao') || COALESCE(cfg->'qualificacao', '{}')) - 'revisao_manual',
      'exclusoes', jsonb_build_object('redes_palavras', COALESCE(cfg #> '{exclusoes,redes_palavras}', '[]'),
                                      'rede_min_enderecos', COALESCE(cfg #> '{exclusoes,rede_min_enderecos}', '3'::jsonb),
                                      'concorrentes', COALESCE(cfg #> '{exclusoes,concorrentes}', '[]')),
      'fuso', COALESCE(cfg #>> '{entrega,fuso}', 'America/Sao_Paulo'),
      'creditos_mes', COALESCE(v_camp->'creditos_mes', '120'::jsonb),
      'novos_entram', CASE WHEN COALESCE((cfg #>> '{qualificacao,revisao_manual}')::boolean, false) THEN 'tirados' ELSE 'selecionados' END);
    INSERT INTO prosp_publicos (id, nome, situacao, versao, criado_em)
    VALUES (v_pb, left(j.nome || ' (busca)', 80), CASE WHEN j.situacao = 'encerrado' THEN 'arquivado' ELSE 'ativo' END, 1, j.criado_em);
    INSERT INTO prosp_versoes (tipo, objeto_id, versao, config, motivo, criada_por)
    VALUES ('publico', v_pb, 1, pcfg, 'migração do conjunto ' || j.id || ' (versão ' || j.versao || ', sql/036)', 'sistema');
    ncfg := (cfg - 'busca' - 'qualificacao') || jsonb_build_object('publicos', jsonb_build_array(v_pb),
      'exclusoes', jsonb_build_object('outra_campanha_dias', COALESCE(cfg #> '{exclusoes,outra_campanha_dias}', '90'::jsonb)));
    INSERT INTO prosp_versoes (tipo, objeto_id, versao, config, motivo, criada_por)
    VALUES ('conjunto', j.id, j.versao + 1, ncfg, 'migração: a busca foi para o público ' || v_pb || ' (sql/036)', 'sistema');
    UPDATE prosp_conjuntos SET versao = j.versao + 1 WHERE id = j.id;
    -- Buscas: as que ainda vão rodar passam a usar a versão 1 do público; as feitas só ganham o público (histórico).
    UPDATE prosp_buscas SET publico_id = v_pb, versao = CASE WHEN situacao IN ('pedida', 'rodando') THEN 1 ELSE versao END
     WHERE conjunto_id = j.id AND publico_id IS NULL;
    k_pb := k_pb + 1;
  END LOOP;
  -- Leads antigos de cada conjunto que já usa público: os que nunca receberam mensagem viram contatos do primeiro público.
  FOR j IN SELECT * FROM prosp_conjuntos ORDER BY id LOOP
    v_pb := rx_prosp_config('conjunto', j.id) #>> '{publicos,0}';
    CONTINUE WHEN v_pb IS NULL;
    FOR l IN SELECT * FROM prosp_leads x WHERE x.conjunto_id = j.id AND x.situacao IN ('na_fila', 'para_aprovar', 'descartado') AND x.enviada_em IS NULL
               AND x.telefone <> '' AND NOT EXISTS (SELECT 1 FROM prosp_mensagens m WHERE m.lead_id = x.id) ORDER BY x.id LOOP
      INSERT INTO prosp_contatos (place_id, nome, telefone, cidade, bairro, uf, nicho, nota, avaliacoes, categoria, pontos, numero_revisar, origem_telefone, encontrado_em, apagar_em)
      VALUES (l.place_id, l.nome, l.telefone, l.cidade, l.bairro, '', l.nicho, l.nota, l.avaliacoes, l.categoria, l.pontos, l.numero_revisar, l.origem_telefone,
              l.criado_em, COALESCE(l.apagar_em, (l.criado_em AT TIME ZONE 'America/Sao_Paulo')::date + 90))
      ON CONFLICT DO NOTHING RETURNING id INTO v_ct;
      IF v_ct IS NULL THEN SELECT id INTO v_ct FROM prosp_contatos WHERE telefone = l.telefone; END IF;
      CONTINUE WHEN v_ct IS NULL;   -- não deu para gravar o contato: o lead fica como está
      INSERT INTO prosp_publico_contatos (publico_id, contato_id, selecionado, busca_id, entrou_em)
      VALUES (v_pb, v_ct, l.situacao = 'na_fila', l.busca_id, l.criado_em) ON CONFLICT DO NOTHING;
      DELETE FROM prosp_leads WHERE id = l.id;
      k_ct := k_ct + 1;
    END LOOP;
    UPDATE prosp_leads SET publico_id = v_pb WHERE conjunto_id = j.id AND publico_id = '';
    GET DIAGNOSTICS v_ct = ROW_COUNT; k_ld := k_ld + v_ct;
    UPDATE prosp_mensagens SET publico_id = v_pb WHERE conjunto_id = j.id AND publico_id = '';
    UPDATE prosp_indicadores_dia SET publico_id = v_pb WHERE conjunto_id = j.id AND publico_id = '';
  END LOOP;
  RAISE NOTICE 'sql/036: % público(s) criados dos conjuntos, % lead(s) que nunca receberam mensagem viraram contatos, % lead(s) ganharam o público.', k_pb, k_ct, k_ld;
  RETURN jsonb_build_object('publicos', k_pb, 'contatos', k_ct, 'leads', k_ld);
END $$;

SELECT rx_prosp_migrar_publicos();
