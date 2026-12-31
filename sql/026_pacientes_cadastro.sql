-- RXSync: cadastro de pacientes no painel e importação de pacientes (Projeto 1, itens 210 e 211; aba Pacientes, plano
--   Gestão Inteligente) e "só manda mensagem de relacionamento a quem já conversou" (decisão do Jean, 14/10/2026).
-- O que é:
--   1) dados novos do paciente (e-mail, nascimento, observação administrativa), de onde ele veio (origem e importação) e
--      quando o telefone dele conversou com a clínica no WhatsApp (conversou_em);
--   2) conversou_em preenchido nos pacientes que já existem, a partir das conversas que o banco conhece (consultas,
--      lista de espera e documentos com conversa do Chatwoot), com a contagem antes e depois em conferencias_sql
--      (só números por clínica, sem nome nem telefone): SELECT * FROM conferencias_sql WHERE arquivo = '026';
--   3) o registro das importações (só contagens), dos pacientes juntados (o código antigo continua levando ao que ficou)
--      e das exclusões (só código, data e origem: prova do atendimento ao pedido do titular);
--   4) as funções da aba Pacientes (rx_paciente_painel e as que ela chama), a que marca quem conversou
--      (rx_marcar_conversou) e a que apaga tudo da clínica que sai (rx_clinica_apagar).
--   Regra de nome (ajuste 1 do Jean):
--     - SEM acento e sem diferença de maiúsculas/espaços (rx_texto_busca) na aba Pacientes: "já cadastrado" da
--       importação, "duplicado" ao salvar e a lista de possíveis duplicados. "José  Silva" = "jose silva".
--     - COM acento (só minúsculas e espaços das pontas: lower(btrim)) onde a consulta é ligada ao paciente: IA (workflow
--       10), agenda do painel (workflow 24) e rx_paciente_achar_criar (Reservio). Essas buscas não mudam (decisão P5):
--       se a IA marcar "José Silva" para quem foi importado como "Jose Silva", nasce um paciente novo, e a clínica junta.
-- Quem usa: workflow 24 (aba Pacientes: rx_paciente_painel; agenda: rx_tel_conversou_em no paciente novo); workflow 10
--   (rx_marcar_conversou a cada mensagem do paciente; paciente novo da IA já nasce com conversou_em); workflow 14 (só
--   avisa quem tem conversou_em); workflow 12 (rx_paciente_achar_criar, que passa a preencher conversou_em); workflows
--   25 e 31 (rx_clinica_apagar no fim do teste e do contrato).
-- Pode rodar de novo sem problema: só ADD COLUMN / CREATE ... IF NOT EXISTS / CREATE OR REPLACE FUNCTION; o
--   preenchimento só mexe em paciente com conversou_em vazio e não apaga nada. Rodar de novo só acrescenta outra linha
--   de conferência.
SET client_min_messages = warning;

-- 1) Dados novos do paciente (todos opcionais).
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS email           text;                     -- e-mail, em minúsculas; vazio = não informado
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS data_nascimento date;                     -- data de nascimento; vazio = não informada
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS observacao      text NOT NULL DEFAULT ''; -- observação ADMINISTRATIVA, até 300 letras (nunca conteúdo clínico)
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS origem          text;                     -- vazio = atendimento (IA, agenda, Reservio); 'painel' (criado na aba), 'planilha' ou 'reservio_clientes' (importação)
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS importado_em    timestamptz;              -- quando foi importado; vazio = não veio de importação
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS importacao_id   bigint;                   -- de qual importação veio (importacoes_pacientes.id)
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS externo_id      text;                     -- código no sistema de origem (ex.: cliente do Reservio)
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS conversou_em    timestamptz;              -- quando o telefone dele conversou com a clínica pela 1ª vez que sabemos; vazio = nunca (não recebe aviso de retorno, convite nem convite do Google)
ALTER TABLE pacientes ADD COLUMN IF NOT EXISTS atualizado_em   timestamptz;              -- última alteração feita na aba Pacientes; vazio = nunca alterado

-- Texto para comparar e buscar nomes: minúsculas, sem acento e com espaços simples ("José  Antônio" = "jose antonio").
CREATE OR REPLACE FUNCTION rx_texto_busca(t text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT btrim(regexp_replace(lower(translate(COALESCE(t, ''),
    'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ',
    'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN')), '\s+', ' ', 'g'))
$$;

-- Lê 'AAAA-MM-DD' como data entre 1900 e hoje. Qualquer outra coisa devolve NULL. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_data_segura(t text) RETURNS date LANGUAGE plpgsql STABLE AS $$
DECLARE d date;
BEGIN
  IF COALESCE(t, '') !~ '^\d{4}-\d{2}-\d{2}$' THEN RETURN NULL; END IF;
  d := t::date;
  RETURN CASE WHEN d BETWEEN DATE '1900-01-01' AND current_date THEN d END;
EXCEPTION WHEN others THEN
  RETURN NULL;
END $$;

-- Busca por telefone (DDD + 8 finais) e por nome sem acento, dentro da clínica.
CREATE INDEX IF NOT EXISTS pacientes_cliente_telchave ON pacientes (cliente_id, rx_tel_chave(telefone));
CREATE INDEX IF NOT EXISTS pacientes_cliente_nome     ON pacientes (cliente_id, rx_texto_busca(nome));
CREATE INDEX IF NOT EXISTS pacientes_importacao       ON pacientes (importacao_id) WHERE importacao_id IS NOT NULL;

-- 3) Importações (só contagens: sem nome de arquivo e sem dado de paciente).
CREATE TABLE IF NOT EXISTS importacoes_pacientes (
  id            bigserial   PRIMARY KEY,               -- código da importação
  cliente_id    text        NOT NULL,                  -- a clínica
  origem        text        NOT NULL,                  -- 'planilha' ou 'reservio_clientes'
  linhas        int         NOT NULL DEFAULT 0,        -- linhas recebidas (somando os lotes)
  novos         int         NOT NULL DEFAULT 0,        -- pacientes criados
  existentes    int         NOT NULL DEFAULT 0,        -- linhas que já eram pacientes (nada criado)
  completados   int         NOT NULL DEFAULT 0,        -- pacientes que já existiam e ganharam e-mail, nascimento, observação ou código externo que faltava (desfazer não tira)
  repetidas     int         NOT NULL DEFAULT 0,        -- linhas repetidas dentro do mesmo lote
  erros         int         NOT NULL DEFAULT 0,        -- linhas recusadas (sem nome, telefone sem DDD, e-mail ou data inválidos)
  criado_em     timestamptz NOT NULL DEFAULT now(),    -- quando começou
  concluida_em  timestamptz,                           -- quando o último lote foi gravado
  desfeita_em   timestamptz                            -- quando a clínica desfez; vazio = valendo
);
CREATE INDEX IF NOT EXISTS importacoes_pacientes_cliente ON importacoes_pacientes (cliente_id, criado_em);

-- Pacientes juntados: o código que saiu continua levando ao que ficou.
CREATE TABLE IF NOT EXISTS pacientes_juntados (
  de_id       text        PRIMARY KEY,                 -- código do paciente que deixou de existir
  cliente_id  text        NOT NULL,                    -- a clínica
  para_id     text        NOT NULL,                    -- código do paciente que ficou
  juntado_em  timestamptz NOT NULL DEFAULT now()       -- quando foi juntado
);
CREATE INDEX IF NOT EXISTS pacientes_juntados_para ON pacientes_juntados (cliente_id, para_id);

-- Exclusões (pedido do titular, LGPD): prova de que o pedido foi atendido, sem nenhum dado do paciente.
CREATE TABLE IF NOT EXISTS pacientes_exclusoes (
  id           bigserial   PRIMARY KEY,                -- número interno
  cliente_id   text        NOT NULL,                   -- a clínica
  paciente_id  text        NOT NULL,                   -- código do paciente excluído (o código não identifica a pessoa)
  origem       text        NOT NULL DEFAULT 'painel',  -- quem excluiu: painel (por enquanto, só a aba Pacientes)
  excluido_em  timestamptz NOT NULL DEFAULT now()      -- quando
);
CREATE INDEX IF NOT EXISTS pacientes_exclusoes_cliente ON pacientes_exclusoes (cliente_id, excluido_em);

-- Quando o telefone (DDD + 8 finais) conversou com a clínica pela primeira vez que o banco sabe: outro paciente do mesmo
-- telefone que já conversou, consulta com conversa do Chatwoot, lista de espera (sempre vem de conversa) ou documento
-- recebido na conversa. Vazio = nunca. Usada no paciente novo (painel, importação, Reservio).
CREATE OR REPLACE FUNCTION rx_tel_conversou_em(p_cliente_id text, p_telefone text) RETURNS timestamptz LANGUAGE sql STABLE AS $$
  WITH k AS (SELECT rx_tel_chave(p_telefone) AS c)
  SELECT CASE WHEN (SELECT c FROM k) IS NULL THEN NULL ELSE LEAST(
    (SELECT min(p.conversou_em) FROM pacientes p WHERE p.cliente_id = p_cliente_id AND rx_tel_chave(p.telefone) = (SELECT c FROM k)),
    (SELECT min(a.criado_em) FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.conversa_id IS NOT NULL
       AND rx_tel_chave(a.telefone_paciente) = (SELECT c FROM k)),
    (SELECT min(f.criado_em) FROM fila_espera f WHERE f.cliente_id = p_cliente_id AND rx_tel_chave(f.telefone) = (SELECT c FROM k)),
    (SELECT min(d.recebido_em) FROM documentos_recebidos d WHERE d.cliente_id = p_cliente_id AND d.conversa_id IS NOT NULL
       AND rx_tel_chave(d.telefone) = (SELECT c FROM k))) END;
$$;

-- Workflow 10: chegou mensagem deste telefone. Marca todos os pacientes do telefone na clínica que ainda não tinham
-- conversado (as mensagens da clínica vão para o telefone, então vale para mãe e filho no mesmo número). Devolve quantos.
CREATE OR REPLACE FUNCTION rx_marcar_conversou(p_cliente_id text, p_telefone text) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  UPDATE pacientes SET conversou_em = now()
  WHERE cliente_id = p_cliente_id AND conversou_em IS NULL
    AND rx_tel_chave(telefone) IS NOT NULL AND rx_tel_chave(telefone) = rx_tel_chave(p_telefone);
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
EXCEPTION WHEN OTHERS THEN
  -- Nunca atrapalha o atendimento.
  RAISE WARNING 'rx_marcar_conversou: %', SQLERRM;
  RETURN 0;
END $$;

-- Igual ao sql/023 (mesma busca, com acento), mas o paciente novo já nasce com conversou_em, se o telefone já conversou.
CREATE OR REPLACE FUNCTION rx_paciente_achar_criar(p_cliente_id text, p_nome text, p_telefone text)
RETURNS text LANGUAGE plpgsql VOLATILE AS $f$
DECLARE v_chave text := rx_tel_chave(p_telefone);
        v_id    text;
BEGIN
  IF COALESCE(p_cliente_id, '') = '' OR v_chave IS NULL OR btrim(COALESCE(p_nome, '')) = '' THEN
    RETURN NULL;
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));
  SELECT p.paciente_id INTO v_id FROM pacientes p
  WHERE p.cliente_id = p_cliente_id
    AND lower(btrim(p.nome)) = lower(btrim(p_nome))
    AND rx_tel_chave(p.telefone) = v_chave
  ORDER BY p.criado_em, p.paciente_id LIMIT 1;
  IF v_id IS NULL THEN
    v_id := rx_novo_paciente_id();
    INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome, conversou_em)
    VALUES (v_id, p_cliente_id, regexp_replace(p_telefone, '\D', '', 'g'), btrim(p_nome), rx_tel_conversou_em(p_cliente_id, p_telefone));
  END IF;
  RETURN v_id;
END $f$;

-- 2) Preenche conversou_em dos pacientes que já existem (decisão P7). Contagem ANTES, por clínica.
INSERT INTO conferencias_sql (arquivo, etapa, dados)
SELECT '026', 'antes', jsonb_build_object(
  'pacientes', COALESCE(sum(total), 0), 'sem_conversou_em', COALESCE(sum(sem), 0),
  'por_clinica', COALESCE(jsonb_object_agg(cliente_id, jsonb_build_object('pacientes', total, 'sem_conversou_em', sem)), '{}'::jsonb))
FROM (SELECT cliente_id, count(*) AS total, count(*) FILTER (WHERE conversou_em IS NULL) AS sem FROM pacientes GROUP BY cliente_id) c;

-- Pelo telefone: a primeira conversa conhecida de cada telefone (DDD + 8) em cada clínica.
WITH conv AS (
  SELECT cliente_id, chave, min(em) AS em FROM (
    SELECT a.cliente_id, rx_tel_chave(a.telefone_paciente) AS chave, a.criado_em AS em FROM agendamentos a WHERE a.conversa_id IS NOT NULL
    UNION ALL
    SELECT f.cliente_id, rx_tel_chave(f.telefone), f.criado_em FROM fila_espera f
    UNION ALL
    SELECT d.cliente_id, rx_tel_chave(d.telefone), d.recebido_em FROM documentos_recebidos d WHERE d.conversa_id IS NOT NULL
  ) x WHERE chave IS NOT NULL GROUP BY cliente_id, chave
)
UPDATE pacientes p SET conversou_em = conv.em
FROM conv
WHERE p.conversou_em IS NULL AND p.cliente_id = conv.cliente_id AND rx_tel_chave(p.telefone) = conv.chave;

-- Pelo código: consulta com conversa ligada ao paciente (cobre quem trocou de telefone).
UPDATE pacientes p SET conversou_em = c.em
FROM (SELECT a.cliente_id, a.paciente_id, min(a.criado_em) AS em FROM agendamentos a
      WHERE a.conversa_id IS NOT NULL AND a.paciente_id IS NOT NULL GROUP BY a.cliente_id, a.paciente_id) c
WHERE p.conversou_em IS NULL AND p.cliente_id = c.cliente_id AND p.paciente_id = c.paciente_id;

-- Contagem DEPOIS.
INSERT INTO conferencias_sql (arquivo, etapa, dados)
SELECT '026', 'depois', jsonb_build_object(
  'pacientes', COALESCE(sum(total), 0), 'sem_conversou_em', COALESCE(sum(sem), 0),
  'por_clinica', COALESCE(jsonb_object_agg(cliente_id, jsonb_build_object('pacientes', total, 'sem_conversou_em', sem)), '{}'::jsonb))
FROM (SELECT cliente_id, count(*) AS total, count(*) FILTER (WHERE conversou_em IS NULL) AS sem FROM pacientes GROUP BY cliente_id) c;

-- Importa até 500 linhas. p_gravar = false só conta (prévia). Linha: {linha, nome, telefone, email, nascimento
-- (AAAA-MM-DD), observacao, externo_id}. "Já cadastrado" = mesmo telefone (DDD + 8) + mesmo nome SEM acento: só completa
-- o que está vazio (conta em "completados"). "Parecido" = telefone de outro paciente com outro nome: cria assim mesmo
-- (mãe e filho) e conta à parte. Paciente novo nasce com conversou_em se o telefone já conversou.
-- Devolve {ok, importacao_id, linhas, novos, existentes, completados, parecidos, repetidas, erros, lista_erros: [{linha,
-- motivo}] (até 200)} ou {ok: false, erro: dados | limite | importacao | interno}. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_paciente_importar(p_cliente_id text, p_origem text, p_linhas jsonb, p_gravar boolean,
                                                p_importacao_id bigint DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  r record; v_imp bigint := p_importacao_id; v_id text; v_nome text; v_tel text; v_chave text; v_email text;
  v_nasc date; v_obs text; v_ext text; v_motivo text; v_vistos text[] := '{}'; v_conv jsonb; v_n int;
  n_lin int := 0; n_nov int := 0; n_exi int := 0; n_cpl int := 0; n_par int := 0; n_rep int := 0; n_err int := 0;
  v_erros jsonb := '[]';
BEGIN
  IF COALESCE(p_cliente_id, '') = '' OR COALESCE(p_origem, '') NOT IN ('planilha', 'reservio_clientes') OR p_gravar IS NULL
     OR jsonb_typeof(p_linhas) IS DISTINCT FROM 'array' OR jsonb_array_length(p_linhas) > 500 THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'dados');
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));   -- a mesma trava do rx_paciente_achar_criar
  IF p_gravar THEN
    IF (SELECT count(*) FROM pacientes WHERE cliente_id = p_cliente_id) + jsonb_array_length(p_linhas) > 50000 THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'limite');
    END IF;
    IF v_imp IS NULL THEN
      INSERT INTO importacoes_pacientes (cliente_id, origem) VALUES (p_cliente_id, p_origem) RETURNING id INTO v_imp;
    ELSIF NOT EXISTS (SELECT 1 FROM importacoes_pacientes WHERE id = v_imp AND cliente_id = p_cliente_id AND origem = p_origem
                        AND desfeita_em IS NULL AND criado_em > now() - interval '1 day') THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'importacao');
    END IF;
  END IF;
  -- Primeira conversa conhecida de cada telefone da clínica, calculada uma vez por lote (e não uma vez por linha).
  SELECT jsonb_object_agg(chave, em) INTO v_conv FROM (
    SELECT chave, min(em) AS em FROM (
      SELECT rx_tel_chave(p.telefone) AS chave, p.conversou_em AS em FROM pacientes p WHERE p.cliente_id = p_cliente_id AND p.conversou_em IS NOT NULL
      UNION ALL SELECT rx_tel_chave(a.telefone_paciente), a.criado_em FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.conversa_id IS NOT NULL
      UNION ALL SELECT rx_tel_chave(f.telefone), f.criado_em FROM fila_espera f WHERE f.cliente_id = p_cliente_id
      UNION ALL SELECT rx_tel_chave(d.telefone), d.recebido_em FROM documentos_recebidos d WHERE d.cliente_id = p_cliente_id AND d.conversa_id IS NOT NULL
    ) x WHERE chave IS NOT NULL GROUP BY chave) y;
  v_conv := COALESCE(v_conv, '{}'::jsonb);

  FOR r IN SELECT e, n FROM jsonb_array_elements(p_linhas) WITH ORDINALITY AS x(e, n) LOOP
    n_lin := n_lin + 1;
    IF jsonb_typeof(r.e) IS DISTINCT FROM 'object' THEN
      v_motivo := 'linha inválida';
    ELSE
      v_nome  := left(btrim(regexp_replace(COALESCE(r.e->>'nome', ''), '\s+', ' ', 'g')), 120);
      v_tel   := regexp_replace(COALESCE(r.e->>'telefone', ''), '\D', '', 'g');
      v_chave := rx_tel_chave(v_tel);
      v_email := NULLIF(lower(btrim(COALESCE(r.e->>'email', ''))), '');
      v_nasc  := rx_data_segura(btrim(COALESCE(r.e->>'nascimento', '')));
      v_obs   := left(btrim(COALESCE(r.e->>'observacao', '')), 300);
      v_ext   := NULLIF(left(btrim(COALESCE(r.e->>'externo_id', '')), 80), '');
      v_motivo := CASE
        WHEN v_nome = '' THEN 'sem nome'
        WHEN v_chave IS NULL OR length(v_tel) > 13 THEN 'telefone sem DDD'
        WHEN v_email IS NOT NULL AND (length(v_email) > 120 OR v_email !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$') THEN 'e-mail inválido'
        WHEN btrim(COALESCE(r.e->>'nascimento', '')) <> '' AND v_nasc IS NULL THEN 'data de nascimento inválida' END;
    END IF;
    IF v_motivo IS NOT NULL THEN
      n_err := n_err + 1;
      IF jsonb_array_length(v_erros) < 200 THEN
        v_erros := v_erros || jsonb_build_object('linha', left(COALESCE(r.e->>'linha', r.n::text), 10), 'motivo', v_motivo);
      END IF;
      CONTINUE;
    END IF;
    IF (v_chave || '|' || rx_texto_busca(v_nome)) = ANY (v_vistos) THEN n_rep := n_rep + 1; CONTINUE; END IF;
    v_vistos := v_vistos || (v_chave || '|' || rx_texto_busca(v_nome));

    v_id := NULL;
    SELECT p.paciente_id INTO v_id FROM pacientes p
    WHERE p.cliente_id = p_cliente_id AND rx_tel_chave(p.telefone) = v_chave AND rx_texto_busca(p.nome) = rx_texto_busca(v_nome)
    ORDER BY p.criado_em, p.paciente_id LIMIT 1;
    IF v_id IS NOT NULL THEN
      n_exi := n_exi + 1;
      IF p_gravar THEN
        UPDATE pacientes SET email = COALESCE(email, v_email), data_nascimento = COALESCE(data_nascimento, v_nasc),
               observacao = CASE WHEN observacao = '' THEN v_obs ELSE observacao END, externo_id = COALESCE(externo_id, v_ext)
        WHERE paciente_id = v_id
          AND ((email IS NULL AND v_email IS NOT NULL) OR (data_nascimento IS NULL AND v_nasc IS NOT NULL)
            OR (observacao = '' AND v_obs <> '') OR (externo_id IS NULL AND v_ext IS NOT NULL));
        GET DIAGNOSTICS v_n = ROW_COUNT;
        n_cpl := n_cpl + v_n;
      END IF;
    ELSE
      n_nov := n_nov + 1;
      IF EXISTS (SELECT 1 FROM pacientes p WHERE p.cliente_id = p_cliente_id AND rx_tel_chave(p.telefone) = v_chave) THEN n_par := n_par + 1; END IF;
      IF p_gravar THEN
        INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome, email, data_nascimento, observacao, origem,
                               importado_em, importacao_id, externo_id, conversou_em)
        VALUES (rx_novo_paciente_id(), p_cliente_id, v_tel, v_nome, v_email, v_nasc, v_obs, p_origem, now(), v_imp, v_ext,
                (v_conv->>v_chave)::timestamptz);
      END IF;
    END IF;
  END LOOP;

  IF p_gravar THEN
    UPDATE importacoes_pacientes SET linhas = linhas + n_lin, novos = novos + n_nov, existentes = existentes + n_exi,
           completados = completados + n_cpl, repetidas = repetidas + n_rep, erros = erros + n_err, concluida_em = now()
    WHERE id = v_imp;
  END IF;
  RETURN jsonb_build_object('ok', true, 'importacao_id', v_imp, 'linhas', n_lin, 'novos', n_nov, 'existentes', n_exi,
                            'completados', n_cpl, 'parecidos', n_par, 'repetidas', n_rep, 'erros', n_err, 'lista_erros', v_erros);
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_paciente_importar: %', SQLERRM;
  RETURN jsonb_build_object('ok', false, 'erro', 'interno');
END $$;

-- Desfaz uma importação em até 7 dias: apaga só os pacientes criados por ela que ainda não têm consulta, não conversaram,
-- não foram editados na aba nem receberam outro paciente juntado. Os pacientes que já existiam e foram completados
-- (e-mail, nascimento etc.) NÃO voltam atrás. Devolve {ok, removidos, mantidos, completados_mantidos} ou
-- {ok: false, erro: prazo}.
CREATE OR REPLACE FUNCTION rx_importacao_desfazer(p_cliente_id text, p_importacao_id bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_rem int; v_tot int; v_cpl int;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));
  SELECT completados INTO v_cpl FROM importacoes_pacientes
  WHERE id = p_importacao_id AND cliente_id = p_cliente_id AND desfeita_em IS NULL AND criado_em > now() - interval '7 days';
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'prazo'); END IF;
  SELECT count(*) INTO v_tot FROM pacientes WHERE cliente_id = p_cliente_id AND importacao_id = p_importacao_id;
  DELETE FROM pacientes p WHERE p.cliente_id = p_cliente_id AND p.importacao_id = p_importacao_id
    AND p.conversou_em IS NULL AND p.atualizado_em IS NULL AND p.nao_contatar_em IS NULL
    AND NOT EXISTS (SELECT 1 FROM agendamentos a WHERE a.cliente_id = p.cliente_id AND a.paciente_id = p.paciente_id)
    AND NOT EXISTS (SELECT 1 FROM pacientes_juntados j WHERE j.cliente_id = p.cliente_id AND j.para_id = p.paciente_id);
  GET DIAGNOSTICS v_rem = ROW_COUNT;
  UPDATE importacoes_pacientes SET desfeita_em = now() WHERE id = p_importacao_id;
  RETURN jsonb_build_object('ok', true, 'removidos', v_rem, 'mantidos', v_tot - v_rem, 'completados_mantidos', v_cpl);
END $$;

-- Junta p_sai em p_fica (mesma clínica). Consultas, respostas da pré-consulta, registro de avisos e pedidos da API passam
-- para p_fica; as consultas FUTURAS confirmadas passam a usar o nome e o telefone de p_fica (decisão P4); dados vazios de
-- p_fica são completados com os de p_sai; "não contatar" e "conversou" ficam com a data mais antiga (basta um dos dois);
-- p_sai é apagado e o código dele passa a levar a p_fica. Lista de espera e documentos não têm código de paciente (são
-- pelo telefone): não mudam. Telefones diferentes: o de p_sai deixa de ser reconhecido (telefone_descartado = true).
-- Aviso 'paciente_juntado' para o Enterprise (só códigos). Devolve {ok, paciente_id, consultas, consultas_futuras,
-- respostas, telefone_descartado} ou {ok: false, erro: dados | nao_encontrado}.
CREATE OR REPLACE FUNCTION rx_paciente_juntar(p_cliente_id text, p_fica text, p_sai text, p_origem text DEFAULT 'painel')
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE f pacientes%ROWTYPE; s pacientes%ROWTYPE; n_cons int; n_fut int; n_resp int;
BEGIN
  IF COALESCE(p_fica, '') = '' OR COALESCE(p_sai, '') = '' OR p_fica = p_sai THEN RETURN jsonb_build_object('ok', false, 'erro', 'dados'); END IF;
  PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));
  SELECT * INTO f FROM pacientes WHERE cliente_id = p_cliente_id AND paciente_id = p_fica;
  SELECT * INTO s FROM pacientes WHERE cliente_id = p_cliente_id AND paciente_id = p_sai;
  IF f.paciente_id IS NULL OR s.paciente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'nao_encontrado'); END IF;

  UPDATE agendamentos SET paciente_id = p_fica WHERE cliente_id = p_cliente_id AND paciente_id = p_sai;
  GET DIAGNOSTICS n_cons = ROW_COUNT;
  UPDATE agendamentos SET nome_paciente = f.nome, telefone_paciente = f.telefone
  WHERE cliente_id = p_cliente_id AND paciente_id = p_fica AND status = 'confirmado' AND inicio > now()
    AND (nome_paciente IS DISTINCT FROM f.nome OR telefone_paciente IS DISTINCT FROM f.telefone);
  GET DIAGNOSTICS n_fut = ROW_COUNT;
  UPDATE respostas_preconsulta SET paciente_id = p_fica WHERE cliente_id = p_cliente_id AND paciente_id = p_sai;
  GET DIAGNOSTICS n_resp = ROW_COUNT;
  UPDATE relacionamento_envios SET paciente_id = p_fica WHERE cliente_id = p_cliente_id AND paciente_id = p_sai;
  UPDATE api_envios SET paciente_id = p_fica WHERE cliente_id = p_cliente_id AND paciente_id = p_sai;

  UPDATE pacientes SET
    email = COALESCE(f.email, s.email), data_nascimento = COALESCE(f.data_nascimento, s.data_nascimento),
    observacao = CASE WHEN f.observacao = '' THEN s.observacao WHEN s.observacao IN ('', f.observacao) THEN f.observacao
                      ELSE left(f.observacao || ' | ' || s.observacao, 300) END,
    externo_id = COALESCE(f.externo_id, s.externo_id),
    nao_contatar_em = LEAST(f.nao_contatar_em, s.nao_contatar_em),
    conversou_em = LEAST(f.conversou_em, s.conversou_em),
    importado_em = CASE WHEN f.importado_em IS NULL OR s.importado_em IS NULL THEN NULL ELSE LEAST(f.importado_em, s.importado_em) END,
    criado_em = LEAST(f.criado_em, s.criado_em), atualizado_em = now()
  WHERE paciente_id = p_fica;

  UPDATE pacientes_juntados SET para_id = p_fica WHERE cliente_id = p_cliente_id AND para_id = p_sai;
  INSERT INTO pacientes_juntados (de_id, cliente_id, para_id) VALUES (p_sai, p_cliente_id, p_fica)
  ON CONFLICT (de_id) DO UPDATE SET para_id = EXCLUDED.para_id, juntado_em = now();
  DELETE FROM pacientes WHERE paciente_id = p_sai;
  PERFORM rx_aviso_registrar(p_cliente_id, 'paciente_juntado', p_origem, jsonb_build_object('paciente_id', p_fica, 'juntado_de', p_sai));
  RETURN jsonb_build_object('ok', true, 'paciente_id', p_fica, 'consultas', n_cons, 'consultas_futuras', n_fut, 'respostas', n_resp,
    'telefone_descartado', rx_tel_chave(s.telefone) IS DISTINCT FROM rx_tel_chave(f.telefone));
END $$;

-- Exclui o paciente (pedido do titular, LGPD). Recusa se houver consulta futura confirmada (cancele antes).
-- Consultas que ficam ficam ANONIMIZADAS (nome 'Paciente excluído', sem telefone, resumo, observação, comentário da
-- pesquisa, conversa e código), para não quebrar os números de Resultados. Apaga as respostas da pré-consulta, o registro
-- de avisos, o lugar na lista de espera (mesmo telefone + nome sem acento), os códigos juntados nele e, se nenhum outro
-- paciente da clínica usa o mesmo telefone, os documentos lidos desse telefone. Nada é apagado no Chatwoot nem no
-- WhatsApp da clínica (decisão P6). Guarda em pacientes_exclusoes só o código, a data e a origem (decisão P3).
-- Devolve {ok, consultas_anonimizadas, documentos_apagados, documentos_mantidos} ou {ok: false, erro: nao_encontrado |
-- consulta_futura, consultas_futuras}.
CREATE OR REPLACE FUNCTION rx_paciente_excluir(p_cliente_id text, p_paciente_id text, p_origem text DEFAULT 'painel')
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p pacientes%ROWTYPE; v_chave text; n_fut int; n_cons int; n_docs int := 0; n_docs_ficam int := 0;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));
  SELECT * INTO p FROM pacientes WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
  IF p.paciente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'nao_encontrado'); END IF;
  SELECT count(*) INTO n_fut FROM agendamentos WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id
    AND status = 'confirmado' AND inicio > now() AND COALESCE(servico, '') <> 'BLOQUEIO';
  IF n_fut > 0 THEN RETURN jsonb_build_object('ok', false, 'erro', 'consulta_futura', 'consultas_futuras', n_fut); END IF;
  v_chave := rx_tel_chave(p.telefone);

  DELETE FROM respostas_preconsulta WHERE cliente_id = p_cliente_id AND (paciente_id = p_paciente_id
    OR agendamento_id IN (SELECT id FROM agendamentos WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id));
  UPDATE agendamentos SET nome_paciente = 'Paciente excluído', telefone_paciente = '', briefing = NULL, observacoes = NULL,
         pesquisa_comentario = NULL, conversa_id = NULL, conta_id = NULL, paciente_id = NULL
  WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
  GET DIAGNOSTICS n_cons = ROW_COUNT;
  DELETE FROM relacionamento_envios WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
  UPDATE api_envios SET paciente_id = NULL, telefone = '', texto = '' WHERE cliente_id = p_cliente_id AND paciente_id = p_paciente_id;
  IF v_chave IS NOT NULL THEN
    DELETE FROM fila_espera WHERE cliente_id = p_cliente_id AND rx_tel_chave(telefone) = v_chave AND rx_texto_busca(nome) = rx_texto_busca(p.nome);
    IF NOT EXISTS (SELECT 1 FROM pacientes q WHERE q.cliente_id = p_cliente_id AND q.paciente_id <> p_paciente_id AND rx_tel_chave(q.telefone) = v_chave) THEN
      DELETE FROM documentos_recebidos WHERE cliente_id = p_cliente_id AND rx_tel_chave(telefone) = v_chave;
      GET DIAGNOSTICS n_docs = ROW_COUNT;
    ELSE
      SELECT count(*) INTO n_docs_ficam FROM documentos_recebidos WHERE cliente_id = p_cliente_id AND rx_tel_chave(telefone) = v_chave;
    END IF;
  END IF;
  DELETE FROM pacientes_juntados WHERE cliente_id = p_cliente_id AND para_id = p_paciente_id;
  DELETE FROM pacientes WHERE paciente_id = p_paciente_id;
  INSERT INTO pacientes_exclusoes (cliente_id, paciente_id, origem) VALUES (p_cliente_id, p_paciente_id, COALESCE(NULLIF(btrim(p_origem), ''), 'painel'));
  PERFORM rx_aviso_registrar(p_cliente_id, 'paciente_excluido', p_origem, jsonb_build_object('paciente_id', p_paciente_id));
  RETURN jsonb_build_object('ok', true, 'consultas_anonimizadas', n_cons, 'documentos_apagados', n_docs, 'documentos_mantidos', n_docs_ficam);
END $$;

-- Aba Pacientes (workflow 24). O cliente vem do token do painel, nunca do navegador; o plano é conferido no workflow.
-- Ações: listar, ver, salvar, duplicados, juntar, excluir, nao_contatar, importar, importacao_desfazer, importacoes.
-- Devolve sempre um objeto com ok; erro de dado volta como {ok: false, erro}. Nunca dá erro: falha volta como 'interno'.
CREATE OR REPLACE FUNCTION rx_paciente_painel(p_cliente_id text, p_acao text, p_dados jsonb, p_origem text DEFAULT 'painel')
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'::jsonb);
  v_pid text := upper(btrim(COALESCE(d->>'paciente_id', '')));
  v_busca text; v_dig text; v_like text; v_filtro text; v_pag int; v_total int; v_lista jsonb;
  v_nome text; v_tel text; v_email text; v_nasc date; v_obs text; v_dup text; v_n int;
  p pacientes%ROWTYPE; v_juntado_de text;
  FRASE_VOLTAR constant text := 'O paciente pediu para voltar a receber os avisos';
BEGIN
  IF COALESCE(p_cliente_id, '') = '' THEN RETURN jsonb_build_object('ok', false, 'erro', 'dados'); END IF;

  IF p_acao = 'listar' THEN
    -- Busca: "P-..." = código; só dígitos (4 ou mais) = telefone; o resto = pedaço do nome, sem acento. 50 por página.
    v_busca := left(btrim(COALESCE(d->>'busca', '')), 80);
    v_dig := regexp_replace(v_busca, '\D', '', 'g');
    IF length(v_dig) >= 12 AND left(v_dig, 2) = '55' THEN v_dig := substr(v_dig, 3); END IF;
    v_like := '%' || replace(replace(replace(rx_texto_busca(v_busca), '\', '\\'), '%', '\%'), '_', '\_') || '%';
    v_filtro := COALESCE(d->>'filtro', 'todos');
    v_pag := CASE WHEN COALESCE(d->>'pagina', '0') ~ '^\d{1,4}$' THEN COALESCE(d->>'pagina', '0')::int ELSE 0 END;
    IF v_filtro NOT IN ('todos', 'sem_conversa', 'importados_sem_conversa', 'nao_contatar') THEN v_filtro := 'todos'; END IF;
    WITH base AS (
      SELECT q.* FROM pacientes q
      WHERE q.cliente_id = p_cliente_id
        AND (v_busca = ''
          OR (v_busca ~* '^p-' AND q.paciente_id = upper(v_busca))
          OR (v_busca !~* '^p-' AND v_busca !~ '[[:alpha:]]' AND length(v_dig) >= 4 AND regexp_replace(q.telefone, '\D', '', 'g') LIKE '%' || v_dig || '%')
          OR (v_busca ~ '[[:alpha:]]' AND v_busca !~* '^p-' AND rx_texto_busca(q.nome) LIKE v_like))
        AND (v_filtro = 'todos'
          OR (v_filtro = 'sem_conversa' AND q.conversou_em IS NULL)
          OR (v_filtro = 'importados_sem_conversa' AND q.importado_em IS NOT NULL AND q.conversou_em IS NULL)
          OR (v_filtro = 'nao_contatar' AND q.nao_contatar_em IS NOT NULL))
    ), pag AS (
      SELECT * FROM base ORDER BY rx_texto_busca(nome), paciente_id LIMIT 50 OFFSET v_pag * 50
    )
    SELECT (SELECT count(*) FROM base),
           COALESCE((SELECT jsonb_agg(jsonb_build_object(
             'paciente_id', g.paciente_id, 'nome', g.nome, 'telefone', g.telefone, 'origem', g.origem,
             'importado_em', g.importado_em, 'conversou_em', g.conversou_em, 'nao_contatar_em', g.nao_contatar_em,
             'ultima_consulta', (SELECT max(a.inicio) FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.paciente_id = g.paciente_id
                                   AND a.status = 'confirmado' AND a.inicio <= now() AND COALESCE(a.servico, '') <> 'BLOQUEIO'),
             'proxima_consulta', (SELECT min(a.inicio) FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.paciente_id = g.paciente_id
                                   AND a.status = 'confirmado' AND a.inicio > now() AND COALESCE(a.servico, '') <> 'BLOQUEIO'))
             ORDER BY rx_texto_busca(g.nome), g.paciente_id) FROM pag g), '[]'::jsonb)
      INTO v_total, v_lista;
    RETURN jsonb_build_object('ok', true, 'total', v_total, 'pagina', v_pag, 'por_pagina', 50, 'pacientes', v_lista);
  END IF;

  IF p_acao = 'ver' THEN
    SELECT * INTO p FROM pacientes WHERE cliente_id = p_cliente_id AND paciente_id = v_pid;
    IF NOT FOUND THEN
      -- Código de um paciente juntado: abre o que ficou.
      SELECT j.para_id INTO v_dup FROM pacientes_juntados j WHERE j.cliente_id = p_cliente_id AND j.de_id = v_pid;
      SELECT * INTO p FROM pacientes WHERE cliente_id = p_cliente_id AND paciente_id = v_dup;
      IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'nao_encontrado'); END IF;
      v_juntado_de := v_pid;
    END IF;
    RETURN jsonb_build_object('ok', true, 'juntado_de', v_juntado_de,
      'paciente', jsonb_build_object('paciente_id', p.paciente_id, 'nome', p.nome, 'telefone', p.telefone, 'email', p.email,
        'data_nascimento', p.data_nascimento, 'observacao', p.observacao, 'origem', p.origem, 'importado_em', p.importado_em,
        'conversou_em', p.conversou_em, 'nao_contatar_em', p.nao_contatar_em, 'criado_em', p.criado_em, 'atualizado_em', p.atualizado_em),
      'ultima_consulta', (SELECT max(a.inicio) FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.paciente_id = p.paciente_id
                            AND a.status = 'confirmado' AND a.inicio <= now() AND COALESCE(a.servico, '') <> 'BLOQUEIO'),
      'consultas_futuras', COALESCE((SELECT jsonb_agg(x ORDER BY x.inicio) FROM (
          SELECT a.id, a.inicio, a.fim, a.status, a.servico, m.nome AS medico, t.nome AS tipo, a.presenca_confirmada, a.criado_por
          FROM agendamentos a LEFT JOIN medicos m ON m.id = a.medico_id AND m.cliente_id = a.cliente_id
          LEFT JOIN tipos_consulta t ON t.id = a.tipo_consulta_id AND t.cliente_id = a.cliente_id
          WHERE a.cliente_id = p_cliente_id AND a.paciente_id = p.paciente_id AND a.inicio > now() AND COALESCE(a.servico, '') <> 'BLOQUEIO'
          ORDER BY a.inicio LIMIT 50) x), '[]'::jsonb),
      'consultas_passadas', COALESCE((SELECT jsonb_agg(x ORDER BY x.inicio DESC) FROM (
          SELECT a.id, a.inicio, a.fim, a.status, a.servico, m.nome AS medico, t.nome AS tipo, a.presenca_confirmada, a.criado_por, a.pesquisa_nota
          FROM agendamentos a LEFT JOIN medicos m ON m.id = a.medico_id AND m.cliente_id = a.cliente_id
          LEFT JOIN tipos_consulta t ON t.id = a.tipo_consulta_id AND t.cliente_id = a.cliente_id
          WHERE a.cliente_id = p_cliente_id AND a.paciente_id = p.paciente_id AND a.inicio <= now() AND COALESCE(a.servico, '') <> 'BLOQUEIO'
          ORDER BY a.inicio DESC LIMIT 50) x), '[]'::jsonb),
      'total_passadas', (SELECT count(*) FROM agendamentos a WHERE a.cliente_id = p_cliente_id AND a.paciente_id = p.paciente_id
                           AND a.inicio <= now() AND COALESCE(a.servico, '') <> 'BLOQUEIO'),
      -- Mesma regra do "duplicado": mesmo nome sem acento (com qualquer telefone).
      'possiveis_duplicados', COALESCE((SELECT jsonb_agg(jsonb_build_object('paciente_id', q.paciente_id, 'nome', q.nome, 'telefone', q.telefone,
            'mesmo_telefone', rx_tel_chave(q.telefone) IS NOT DISTINCT FROM rx_tel_chave(p.telefone)) ORDER BY q.criado_em)
          FROM (SELECT * FROM pacientes q WHERE q.cliente_id = p_cliente_id AND q.paciente_id <> p.paciente_id
                  AND rx_texto_busca(q.nome) = rx_texto_busca(p.nome) ORDER BY q.criado_em LIMIT 10) q), '[]'::jsonb));
  END IF;

  IF p_acao = 'salvar' THEN
    v_nome  := btrim(regexp_replace(COALESCE(d->>'nome', ''), '\s+', ' ', 'g'));
    v_tel   := regexp_replace(COALESCE(d->>'telefone', ''), '\D', '', 'g');
    v_email := NULLIF(lower(btrim(COALESCE(d->>'email', ''))), '');
    v_nasc  := rx_data_segura(btrim(COALESCE(d->>'data_nascimento', '')));
    v_obs   := btrim(COALESCE(d->>'observacao', ''));
    IF v_nome = '' OR char_length(v_nome) > 120 THEN RETURN jsonb_build_object('ok', false, 'erro', 'nome'); END IF;
    IF rx_tel_chave(v_tel) IS NULL OR length(v_tel) > 13 THEN RETURN jsonb_build_object('ok', false, 'erro', 'telefone'); END IF;
    IF v_email IS NOT NULL AND (length(v_email) > 120 OR v_email !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$') THEN RETURN jsonb_build_object('ok', false, 'erro', 'email'); END IF;
    IF btrim(COALESCE(d->>'data_nascimento', '')) <> '' AND v_nasc IS NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'nascimento'); END IF;
    IF char_length(v_obs) > 300 THEN RETURN jsonb_build_object('ok', false, 'erro', 'observacao'); END IF;
    PERFORM pg_advisory_xact_lock(hashtext('rx_paciente:' || p_cliente_id));
    IF v_pid <> '' AND NOT EXISTS (SELECT 1 FROM pacientes WHERE cliente_id = p_cliente_id AND paciente_id = v_pid) THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'nao_encontrado');
    END IF;
    -- Duplicado: outro paciente com o mesmo telefone (DDD + 8) e o mesmo nome sem acento (a tela oferece juntar).
    SELECT q.paciente_id INTO v_dup FROM pacientes q
    WHERE q.cliente_id = p_cliente_id AND q.paciente_id <> v_pid AND rx_tel_chave(q.telefone) = rx_tel_chave(v_tel)
      AND rx_texto_busca(q.nome) = rx_texto_busca(v_nome)
    ORDER BY q.criado_em LIMIT 1;
    IF v_dup IS NOT NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'duplicado', 'paciente_id_existente', v_dup); END IF;
    IF v_pid = '' THEN
      v_pid := rx_novo_paciente_id();
      INSERT INTO pacientes (paciente_id, cliente_id, telefone, nome, email, data_nascimento, observacao, origem, conversou_em)
      VALUES (v_pid, p_cliente_id, v_tel, v_nome, v_email, v_nasc, v_obs, 'painel', rx_tel_conversou_em(p_cliente_id, v_tel));
      RETURN jsonb_build_object('ok', true, 'paciente_id', v_pid, 'novo', true, 'consultas_futuras_atualizadas', 0);
    END IF;
    -- Telefone trocado: "conversou" passa a ser o do telefone novo (as mensagens vão para ele).
    UPDATE pacientes SET nome = v_nome, telefone = v_tel, email = v_email, data_nascimento = v_nasc, observacao = v_obs,
           conversou_em = CASE WHEN rx_tel_chave(telefone) = rx_tel_chave(v_tel) THEN conversou_em
                               ELSE rx_tel_conversou_em(p_cliente_id, v_tel) END,
           atualizado_em = now()
    WHERE cliente_id = p_cliente_id AND paciente_id = v_pid;
    -- Decisão P4: as consultas futuras confirmadas passam a usar o nome e o telefone novos; as passadas ficam como estão.
    UPDATE agendamentos SET nome_paciente = v_nome, telefone_paciente = v_tel
    WHERE cliente_id = p_cliente_id AND paciente_id = v_pid AND status = 'confirmado' AND inicio > now()
      AND (nome_paciente IS DISTINCT FROM v_nome OR telefone_paciente IS DISTINCT FROM v_tel);
    GET DIAGNOSTICS v_n = ROW_COUNT;
    RETURN jsonb_build_object('ok', true, 'paciente_id', v_pid, 'novo', false, 'consultas_futuras_atualizadas', v_n);
  END IF;

  IF p_acao = 'duplicados' THEN
    -- Mesma regra do "duplicado": nome sem acento. "iguais" = também o mesmo telefone; "mesmo_nome" = telefones diferentes.
    RETURN jsonb_build_object('ok', true, 'grupos', COALESCE((SELECT jsonb_agg(g ORDER BY g->>'nome') FROM (
      SELECT jsonb_build_object('nome', min(q.nome), 'mesmo_telefone', count(DISTINCT rx_tel_chave(q.telefone)) = 1,
               'pacientes', jsonb_agg(jsonb_build_object('paciente_id', q.paciente_id, 'nome', q.nome, 'telefone', q.telefone,
                 'origem', q.origem, 'criado_em', q.criado_em) ORDER BY q.criado_em)) AS g
      FROM pacientes q WHERE q.cliente_id = p_cliente_id
      GROUP BY rx_texto_busca(q.nome) HAVING count(*) > 1
      ORDER BY rx_texto_busca(q.nome) LIMIT 200) x), '[]'::jsonb));
  END IF;

  IF p_acao = 'juntar' THEN
    RETURN rx_paciente_juntar(p_cliente_id, upper(btrim(COALESCE(d->>'fica', ''))), upper(btrim(COALESCE(d->>'sai', ''))), p_origem);
  END IF;

  IF p_acao = 'excluir' THEN
    IF COALESCE(d->>'confirmar', '') <> 'true' THEN RETURN jsonb_build_object('ok', false, 'erro', 'confirmar'); END IF;
    RETURN rx_paciente_excluir(p_cliente_id, v_pid, p_origem);
  END IF;

  IF p_acao = 'nao_contatar' THEN
    -- Marca (ou desmarca) todos os pacientes do mesmo telefone, como a IA (as mensagens vão para o telefone).
    -- Desmarcar só com a frase exata de confirmação (decisão P8).
    IF COALESCE(d->>'marcar', '') NOT IN ('true', 'false') THEN RETURN jsonb_build_object('ok', false, 'erro', 'dados'); END IF;
    IF d->>'marcar' = 'false' AND btrim(COALESCE(d->>'frase', '')) <> FRASE_VOLTAR THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'frase', 'frase', FRASE_VOLTAR);
    END IF;
    SELECT * INTO p FROM pacientes WHERE cliente_id = p_cliente_id AND paciente_id = v_pid;
    IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'nao_encontrado'); END IF;
    UPDATE pacientes SET nao_contatar_em = CASE WHEN d->>'marcar' = 'true' THEN COALESCE(nao_contatar_em, now()) END, atualizado_em = now()
    WHERE cliente_id = p_cliente_id
      AND (paciente_id = v_pid OR (rx_tel_chave(p.telefone) IS NOT NULL AND rx_tel_chave(telefone) = rx_tel_chave(p.telefone)));
    GET DIAGNOSTICS v_n = ROW_COUNT;
    RETURN jsonb_build_object('ok', true, 'pacientes', v_n);
  END IF;

  IF p_acao = 'importar' THEN
    RETURN rx_paciente_importar(p_cliente_id, COALESCE(d->>'origem', ''), d->'linhas',
      CASE d->>'gravar' WHEN 'true' THEN true WHEN 'false' THEN false END,
      CASE WHEN COALESCE(d->>'importacao_id', '') ~ '^\d{1,15}$' THEN (d->>'importacao_id')::bigint END);
  END IF;

  IF p_acao = 'importacao_desfazer' THEN
    IF COALESCE(d->>'importacao_id', '') !~ '^\d{1,15}$' THEN RETURN jsonb_build_object('ok', false, 'erro', 'dados'); END IF;
    RETURN rx_importacao_desfazer(p_cliente_id, (d->>'importacao_id')::bigint);
  END IF;

  IF p_acao = 'importacoes' THEN
    RETURN jsonb_build_object('ok', true, 'importacoes', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', i.id, 'origem', i.origem,
        'linhas', i.linhas, 'novos', i.novos, 'existentes', i.existentes, 'completados', i.completados, 'erros', i.erros,
        'criado_em', i.criado_em, 'concluida_em', i.concluida_em, 'desfeita_em', i.desfeita_em,
        'pode_desfazer', i.desfeita_em IS NULL AND i.criado_em > now() - interval '7 days') ORDER BY i.id DESC)
      FROM (SELECT * FROM importacoes_pacientes WHERE cliente_id = p_cliente_id ORDER BY id DESC LIMIT 10) i), '[]'::jsonb));
  END IF;

  RETURN jsonb_build_object('ok', false, 'erro', 'acao');
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_paciente_painel (%): %', p_acao, SQLERRM;
  RETURN jsonb_build_object('ok', false, 'erro', 'interno');
END $$;

-- Fim do teste (workflow 25) e do contrato (workflow 31): apaga TODOS os dados da clínica (decisão P7), menos o cadastro
-- (registro do contrato e do aceite) e a base de conhecimento (FAQ, que os workflows apagam à parte). Devolve as contagens
-- com os mesmos nomes que os workflows já mostram (agendamentos, grade, fila, documentos, uso, integracao) e as novas.
CREATE OR REPLACE FUNCTION rx_clinica_apagar(p_cliente_id text) RETURNS json LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'::jsonb; n int;
BEGIN
  IF COALESCE(btrim(p_cliente_id), '') = '' THEN RAISE EXCEPTION 'rx_clinica_apagar: cliente vazio'; END IF;
  DELETE FROM respostas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('respostas', n);
  DELETE FROM perguntas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('perguntas', n);
  DELETE FROM agendamentos          WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('agendamentos', n);
  DELETE FROM grade_horarios        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('grade', n);
  DELETE FROM fila_espera           WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('fila', n);
  DELETE FROM documentos_recebidos  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('documentos', n);
  DELETE FROM uso_mensagens         WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('uso', n);
  DELETE FROM integracoes_agenda    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao', n);
  DELETE FROM feriados_config       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('feriados', n);
  DELETE FROM grade_medicos         WHERE cliente_id = p_cliente_id;
  DELETE FROM funcoes_medico        WHERE cliente_id = p_cliente_id;
  DELETE FROM tipos_consulta        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('tipos', n);
  DELETE FROM medicos               WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('medicos', n);
  DELETE FROM relacionamento_envios WHERE cliente_id = p_cliente_id;
  DELETE FROM api_envios            WHERE cliente_id = p_cliente_id;
  DELETE FROM api_uso               WHERE cliente_id = p_cliente_id;
  DELETE FROM api_chaves            WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('chaves', n);
  DELETE FROM avisos_saida          WHERE cliente_id = p_cliente_id;
  DELETE FROM avisos_destinos       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos_destino', n);
  DELETE FROM clinica_ultimo_envio  WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes_juntados    WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes_exclusoes   WHERE cliente_id = p_cliente_id;
  DELETE FROM importacoes_pacientes WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes             WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pacientes', n);
  RETURN r::json;
END $$;
