-- RXSync: correções da auditoria de 23/10/2026 (#189) no PR B da #191.
-- O que é (cada parte com o seu título abaixo):
--   1) link de pagamento pela equipe (#139, item 2): a rx_pagamento_equipe_soltar solta a reserva do envio quando o
--      pedido para antes do WhatsApp (o Asaas não criou o link, o paciente não tem contato ou conversa na caixa da clínica).
--      Antes, a reserva ficava presa 2 minutos e o "Enviar link agora" respondia "já está sendo enviado".
--   2) prazos (N-35): a rx_limpeza_prazos (cópia do sql/059) passa a apagar também o mini teste do site com mais de 90 dias,
--      todo dia. Antes, isso só acontecia quando alguém criava um teste novo (rx_mini_teste_criar);
--   3) Asaas da RXSync (#66, preparo): a rx_asaas_api devolve o endereço da API conforme a central_config.asaas_ambiente
--      (sandbox ou producao). Continua no sandbox: a troca é a tarefa J-03 do Jean (chave de produção junto);
--   4) contatos do Chatwoot (N-33, DEC-149): a rx_chatwoot_contatos_filtrar decide quais contatos de uma clínica que sai
--      podem ser apagados (nunca quem tem o telefone de paciente de outra clínica, de dono, de equipe ou de um número da
--      clínica); a chave chatwoot_contatos_antigos (começa NAO) e a rotina dos contatos que sobraram das clínicas que já
--      saíram (rx_chatwoot_antigos_estado e rx_chatwoot_antigos_registrar, workflow 03): primeiro só a contagem; apagar,
--      só com a chave ligada pelo Jean, e a partir do dia seguinte;
--   5) código de uso único entre os workflows (N-52, DEC-148): a tabela painel_codigos e as funções rx_painel_codigo_criar,
--      rx_painel_codigo_usar e rx_painel_cliente (o 10 → 13, cada ferramenta do 13 → 24 e o 26 → 24, sem o token do link
--      antigo e sem depender da chave painel_link_antigo); rx_cadastro_sem_token e rx_cadastro_painel_aberto (a linha do
--      cadastro sem o token, para o 10, o 13 e o 26).
-- Quem usa: workflow 24 (Soltar reserva (equipe)); workflow 03 (rx_limpeza_prazos, todo dia às 3h13); workflows 24, 25, 30
--   e 31 (rx_asaas_api, nas leituras que alimentam os nós do Asaas da RXSync); workflows 25 e 31 (rx_chatwoot_contatos_filtrar)
--   e 03 (rx_chatwoot_antigos_*); workflows 10, 13, 24 e 26 (parte 5).
-- Pode rodar de novo sem problema: CREATE TABLE IF NOT EXISTS, CREATE OR REPLACE FUNCTION e INSERT ... ON CONFLICT DO NOTHING; não muda dado na hora (o mini teste velho sai na
--   limpeza do dia seguinte).
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão; só os trechos marcados "sql/062" mudam):
--   rx_limpeza_prazos (sql/059).
-- Revert: os workflows de antes deste PR não chamam nada daqui; com este arquivo aplicado, eles continuam funcionando.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ========== 1) Soltar a reserva do link de pagamento (#139, item 2) ==========
-- Só solta a reserva que ESTE pedido fez: o 24 só chama quando a rx_pagamento_equipe devolveu ok (reservou) e o envio
-- parou antes do WhatsApp. Consulta já enviada não muda. Devolve true se soltou.
CREATE OR REPLACE FUNCTION rx_pagamento_equipe_soltar(p_cliente text, p_agendamento bigint) RETURNS boolean
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE agendamentos SET pagamento_link_reservado_em = NULL
  WHERE cliente_id = p_cliente AND id = p_agendamento AND pagamento_link_enviado_em IS NULL
    AND pagamento_link_reservado_em IS NOT NULL;
  RETURN FOUND;
END $$;
COMMENT ON FUNCTION rx_pagamento_equipe_soltar(text, bigint) IS 'Solta a reserva do envio do link de pagamento quando o pedido da equipe parou antes do WhatsApp (#139, item 2; sql/062). Quem usa: workflow 24.';

-- ========== 2) Prazos: o mini teste de 90 dias sai todo dia (N-35) ==========
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int;
BEGIN
  DELETE FROM pacientes_exclusoes x
   WHERE x.excluido_em < now() - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = x.cliente_id
                      AND (btrim(COALESCE(c.status, '')) <> 'Dados apagados' OR COALESCE(rx_data_segura(c.expurgo_em), v_hoje) > v_hoje - interval '5 years'));
  GET DIAGNOSTICS n = ROW_COUNT;
  -- Os pedidos de envio das conversas (#67, sql/059): 12 meses, como o registro da Central.
  DELETE FROM conversas_envios WHERE pedido_em < now() - interval '12 months';
  -- sql/062 (N-35): o mini teste do site (telefone e conversa do visitante) sai 90 dias depois, todo dia, como diz a
  -- Política; antes, só saía quando alguém criava um teste novo.
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  GET DIAGNOSTICS v_mini = ROW_COUNT;
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'demo', demo_limpar());
END $$;

-- ========== 3) Asaas da RXSync: o endereço num lugar só (#66, preparo) ==========
-- Lida pelos workflows 24, 25, 30 e 31. Sem a chave (ou com outro valor), é o sandbox: só 'producao' leva à produção.
CREATE OR REPLACE FUNCTION rx_asaas_api() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN COALESCE(rx_central_cfg('asaas_ambiente'), '') = 'producao' THEN 'https://api.asaas.com/v3'
              ELSE 'https://api-sandbox.asaas.com/v3' END;
$$;
COMMENT ON FUNCTION rx_asaas_api() IS 'Endereço da API do Asaas da RXSync conforme central_config.asaas_ambiente (sandbox ou producao; #66, sql/062). Quem usa: workflows 24, 25, 30 e 31.';

-- ========== 4) Contatos do Chatwoot de quem sai (N-33, DEC-149) ==========
-- Começa NAO: o 03 só conta os contatos que sobraram das clínicas que já saíram e manda o número ao Telegram. Ligada pelo
-- Jean (Central › Ajustes), o 03 avisa e só começa a apagar na limpeza do dia seguinte (dá tempo de desligar).
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('chatwoot_contatos_antigos', 'NAO', 'Chatwoot: apagar os contatos sem conversa que sobraram das clínicas que já saíram (N-33); ligue só depois de ver a contagem no Telegram. Começa no dia seguinte', 2, false)
ON CONFLICT (chave) DO NOTHING;

-- Dos contatos candidatos [{id, telefone}], quais podem ser apagados. Nunca apaga quem tem o telefone (DDD + 8 finais) de:
--   - paciente de outra clínica que não foi apagada;
--   - um número de qualquer clínica que não foi apagada (inclusive a que sai): telefone, WhatsApp, reserva, urgência, alerta
--     e os números do dono e da equipe (dono_whatsapp).
-- p_cliente = a clínica que sai ('' = nenhuma: todas as clínicas protegem). Contato sem telefone válido pode ser apagado.
-- Devolve {apagar: [ids], protegidos, paciente_de_outra_clinica, dono_equipe_ou_clinica}.
CREATE OR REPLACE FUNCTION rx_chatwoot_contatos_filtrar(p_cliente text, p_candidatos jsonb) RETURNS jsonb
LANGUAGE sql STABLE AS $$
  WITH cand AS (
    SELECT DISTINCT e ->> 'id' AS id, rx_tel_chave(e ->> 'telefone') AS chave
    FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_candidatos) = 'array' THEN p_candidatos ELSE '[]'::jsonb END) e
    WHERE (e ->> 'id') ~ '^[0-9]{1,18}$'),
  vivas AS (SELECT * FROM cadastro c WHERE btrim(COALESCE(c.status, '')) <> 'Dados apagados'),
  fones_clinicas AS (
    SELECT DISTINCT rx_tel_chave(x) AS chave
    FROM vivas c, LATERAL unnest(ARRAY[c.telefone, c.numero_whatsapp, c.numero_reserva, c.telefone_urgencia, c.whatsapp_alerta]
                                  || regexp_split_to_array(COALESCE(c.dono_whatsapp, ''), '[,;/]')) x),
  fones_pacientes AS (
    SELECT DISTINCT rx_tel_chave(p.telefone) AS chave
    FROM pacientes p JOIN vivas c ON c.cliente_id = p.cliente_id
    WHERE p.cliente_id <> COALESCE(p_cliente, '')),
  marcados AS (
    SELECT c.id,
           (c.chave IS NOT NULL AND EXISTS (SELECT 1 FROM fones_pacientes f WHERE f.chave = c.chave)) AS paciente,
           (c.chave IS NOT NULL AND EXISTS (SELECT 1 FROM fones_clinicas f WHERE f.chave = c.chave)) AS clinica
    FROM cand c)
  SELECT jsonb_build_object(
    'apagar', COALESCE(jsonb_agg(id ORDER BY id) FILTER (WHERE NOT paciente AND NOT clinica), '[]'::jsonb),
    'protegidos', count(*) FILTER (WHERE paciente OR clinica),
    'paciente_de_outra_clinica', count(*) FILTER (WHERE paciente),
    'dono_equipe_ou_clinica', count(*) FILTER (WHERE clinica AND NOT paciente))
  FROM marcados;
$$;
COMMENT ON FUNCTION rx_chatwoot_contatos_filtrar(text, jsonb) IS 'Quais contatos do Chatwoot podem ser apagados: nunca o telefone de paciente de outra clínica, de dono, de equipe ou de número de clínica (N-33, DEC-149, sql/062). Quem usa: workflows 25, 31 e 03.';

-- Rotina dos contatos que sobraram das clínicas que já saíram (workflow 03, todo dia). O estado fica em estado_workflows
-- ('03_contatos_antigos', 'chatwoot'): pagina, contados, protegidos, paciente, clinica, fim_em (contagem), ligada_vista_em,
-- pagina_apagar, passada_apagou, apagados e concluido. Modos:
--   'contar': lê a próxima leva de contatos e soma (o aviso com os números sai uma vez, quando a lista acaba);
--   'apagar': chave ligada há pelo menos 20 horas: lê a próxima leva e apaga os sem conversa que não são protegidos; ao fim
--     da lista, recomeça da página 1 (apagar desloca as páginas) até uma passada inteira não achar mais nada;
--   'parado': contagem feita e chave desligada, ou chave ligada há menos de 20 horas, ou tudo apagado.
CREATE OR REPLACE FUNCTION rx_chatwoot_antigos_estado() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE e jsonb; v_ligada boolean := COALESCE(rx_central_cfg('chatwoot_contatos_antigos'), '') = 'SIM';
BEGIN
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('03_contatos_antigos', 'chatwoot', '{"pagina": 1}')
  ON CONFLICT (workflow, chave) DO NOTHING;
  SELECT valor INTO e FROM estado_workflows WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot' FOR UPDATE;
  IF NOT v_ligada THEN
    -- Desligada: se for ligada de novo, a espera de um dia recomeça.
    IF e ? 'ligada_vista_em' THEN
      UPDATE estado_workflows SET valor = e - 'ligada_vista_em', atualizado_em = now() WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot';
    END IF;
    RETURN jsonb_build_object('modo', CASE WHEN e ? 'fim_em' THEN 'parado' ELSE 'contar' END, 'pagina', COALESCE((e ->> 'pagina')::int, 1));
  END IF;
  IF COALESCE((e ->> 'concluido')::boolean, false) THEN RETURN jsonb_build_object('modo', 'parado'); END IF;
  IF NOT (e ? 'ligada_vista_em') THEN
    UPDATE estado_workflows SET valor = e || jsonb_build_object('ligada_vista_em', now()), atualizado_em = now()
     WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot';
    RETURN jsonb_build_object('modo', 'parado', 'aviso', 'Chatwoot: a chave chatwoot_contatos_antigos foi ligada. Os contatos sem conversa que sobraram das clínicas que já saíram começam a ser apagados na limpeza de amanhã (3h13), sem nunca apagar o telefone de um paciente de outra clínica, de dono, de equipe ou de número de clínica. Para não apagar, desligue a chave em Central › Ajustes até lá.');
  END IF;
  IF (e ->> 'ligada_vista_em')::timestamptz > now() - interval '20 hours' THEN RETURN jsonb_build_object('modo', 'parado'); END IF;
  RETURN jsonb_build_object('modo', 'apagar', 'pagina', COALESCE((e ->> 'pagina_apagar')::int, 1));
END $$;

-- Depois de ler uma leva (p_candidatos: os contatos sem nenhuma conversa, [{id, telefone}]; p_proxima: a próxima página;
-- p_fim: a lista acabou). Filtra os protegidos, soma no estado e devolve {apagar: [ids] (só no modo apagar, com a chave
-- ainda ligada), aviso: texto para o Telegram ou null}.
CREATE OR REPLACE FUNCTION rx_chatwoot_antigos_registrar(p_modo text, p_candidatos jsonb, p_proxima int, p_fim boolean)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE e jsonb; f jsonb := rx_chatwoot_contatos_filtrar('', p_candidatos); v_aviso text; n int; v_passada int;
BEGIN
  SELECT valor INTO e FROM estado_workflows WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot' FOR UPDATE;
  IF e IS NULL THEN RETURN jsonb_build_object('apagar', '[]'::jsonb, 'aviso', NULL); END IF;
  n := jsonb_array_length(f -> 'apagar');
  IF p_modo = 'contar' AND NOT (e ? 'fim_em') THEN
    e := e || jsonb_build_object('pagina', GREATEST(COALESCE(p_proxima, 1), 1),
      'contados', COALESCE((e ->> 'contados')::int, 0) + n,
      'protegidos', COALESCE((e ->> 'protegidos')::int, 0) + (f ->> 'protegidos')::int,
      'paciente', COALESCE((e ->> 'paciente')::int, 0) + (f ->> 'paciente_de_outra_clinica')::int,
      'clinica', COALESCE((e ->> 'clinica')::int, 0) + (f ->> 'dono_equipe_ou_clinica')::int);
    IF p_fim THEN
      e := e || jsonb_build_object('fim_em', now());
      v_aviso := 'Chatwoot (contatos que sobraram das clínicas que já saíram): ' || (e ->> 'contados')
        || ' contato(s) sem nenhuma conversa podem ser apagados. ' || (e ->> 'protegidos')
        || ' ficariam de fora por serem o telefone de um paciente de outra clínica (' || (e ->> 'paciente')
        || ') ou de dono, equipe ou número de clínica (' || (e ->> 'clinica')
        || '). Nada foi apagado. Para apagar, ligue a chave chatwoot_contatos_antigos em Central › Ajustes.';
    END IF;
    UPDATE estado_workflows SET valor = e, atualizado_em = now() WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot';
    RETURN jsonb_build_object('apagar', '[]'::jsonb, 'aviso', v_aviso);
  END IF;
  IF p_modo = 'apagar' AND COALESCE(rx_central_cfg('chatwoot_contatos_antigos'), '') = 'SIM' AND NOT COALESCE((e ->> 'concluido')::boolean, false) THEN
    v_passada := COALESCE((e ->> 'passada_apagou')::int, 0) + n;
    IF p_fim THEN
      IF v_passada = 0 THEN
        e := e || jsonb_build_object('concluido', true, 'pagina_apagar', 1, 'passada_apagou', 0);
        v_aviso := 'Chatwoot: terminou de apagar os contatos sem conversa que sobraram das clínicas que já saíram ('
          || COALESCE(e ->> 'apagados', '0') || ' no total). Pode desligar a chave chatwoot_contatos_antigos.';
      ELSE
        e := e || jsonb_build_object('pagina_apagar', 1, 'passada_apagou', 0);   -- apagar desloca as páginas: recomeça
      END IF;
    ELSE
      e := e || jsonb_build_object('pagina_apagar', GREATEST(COALESCE(p_proxima, 1), 1), 'passada_apagou', v_passada);
    END IF;
    UPDATE estado_workflows SET valor = e, atualizado_em = now() WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot';
    RETURN jsonb_build_object('apagar', f -> 'apagar', 'aviso', v_aviso);
  END IF;
  RETURN jsonb_build_object('apagar', '[]'::jsonb, 'aviso', NULL);
END $$;

-- Soma os contatos que o 03 conseguiu apagar de verdade (o Chatwoot aceitou).
CREATE OR REPLACE FUNCTION rx_chatwoot_antigos_apagados(p_n int) RETURNS boolean LANGUAGE sql AS $$
  UPDATE estado_workflows SET valor = valor || jsonb_build_object('apagados', COALESCE((valor ->> 'apagados')::int, 0) + GREATEST(COALESCE(p_n, 0), 0)),
         atualizado_em = now()
   WHERE workflow = '03_contatos_antigos' AND chave = 'chatwoot'
  RETURNING true;
$$;

-- ========== 5) Código de uso único entre os workflows (N-52, DEC-148) ==========
-- Quando o 10 passa a pergunta do dono ao 13, quando uma ferramenta do assistente do dono (13) chama o painel (24) e
-- quando a API do Enterprise (26) chama o painel (24), quem chama pede antes um código ao banco: vale uma vez só, por
-- 3 minutos, preso à clínica, a quem chama (dono ou api) e a quem recebe (13 ou 24). O código não depende da chave
-- painel_link_antigo e nunca passa pela IA. O banco guarda só o resumo (SHA-256) do código. Antes, esses caminhos
-- levavam o token do link antigo (token_autoedicao), que para de valer quando o Jean desliga a chave (J-23).
CREATE TABLE IF NOT EXISTS painel_codigos (
  codigo_sha text        PRIMARY KEY,        -- resumo SHA-256 (hex) do código; o código em si nunca fica no banco
  cliente_id text        NOT NULL,           -- a clínica a que o código está preso
  quem       text        NOT NULL            -- quem chama: dono (WhatsApp do dono ou o chat do painel, pelo 13) ou api (26)
             CHECK (quem IN ('dono', 'api')),
  para       text        NOT NULL            -- quem recebe: o workflow 13 ou o 24
             CHECK (para IN ('13', '24')),
  criado_em  timestamptz NOT NULL DEFAULT now(),  -- quando o código foi pedido
  vence_em   timestamptz NOT NULL,           -- até quando vale (3 minutos depois de pedido)
  usado_em   timestamptz                     -- quando foi usado (ou recusado); depois disso, não vale mais
);
COMMENT ON TABLE painel_codigos IS 'Códigos de uso único entre os workflows 10, 13, 26 e 24 (N-52, DEC-148): só o resumo; 3 minutos; apagados 1 dia depois de vencer.';

-- Pede um código. NULL = a clínica não existe, está com os dados apagados ou sem painel (fim do contrato: o 31 apaga o
-- token do painel), ou quem/para inválidos. Apaga os códigos vencidos há mais de 1 dia.
CREATE OR REPLACE FUNCTION rx_painel_codigo_criar(p_cliente text, p_quem text, p_para text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  IF COALESCE(p_quem, '') NOT IN ('dono', 'api') OR COALESCE(p_para, '') NOT IN ('13', '24') THEN RETURN NULL; END IF;
  IF NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(p_cliente) <> ''
                 AND btrim(COALESCE(token_autoedicao, '')) <> '' AND btrim(COALESCE(status, '')) <> 'Dados apagados') THEN
    RETURN NULL;
  END IF;
  DELETE FROM painel_codigos WHERE vence_em < now() - interval '1 day';
  v := rx_central_sorteio(24);
  INSERT INTO painel_codigos (codigo_sha, cliente_id, quem, para, vence_em)
  VALUES (rx_central_sha(v), btrim(p_cliente), p_quem, p_para, now() + interval '3 minutes');
  RETURN v;
END $$;

-- Usa um código: vale só uma vez (a primeira tentativa já o gasta, mesmo recusada), dentro do prazo, para quem recebe
-- (p_para), de quem chama (p_quem) e da clínica (p_cliente, obrigatória). Devolve o token do painel da clínica (para o
-- 24 seguir pelo mesmo caminho de sempre) ou NULL. Não olha a chave painel_link_antigo.
CREATE OR REPLACE FUNCTION rx_painel_codigo_usar(p_codigo text, p_para text, p_quem text, p_cliente text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE r painel_codigos; v text;
BEGIN
  IF COALESCE(p_codigo, '') !~ '^[0-9a-f]{48}$' THEN RETURN NULL; END IF;
  UPDATE painel_codigos SET usado_em = now() WHERE codigo_sha = rx_central_sha(p_codigo) AND usado_em IS NULL RETURNING * INTO r;
  IF r.codigo_sha IS NULL OR r.vence_em <= now() OR r.para <> COALESCE(p_para, '') OR r.quem <> COALESCE(p_quem, '')
     OR r.cliente_id <> btrim(COALESCE(p_cliente, '')) THEN
    RETURN NULL;
  END IF;
  SELECT btrim(token_autoedicao) INTO v FROM cadastro
   WHERE cliente_id = r.cliente_id AND btrim(COALESCE(token_autoedicao, '')) <> '' AND btrim(COALESCE(status, '')) <> 'Dados apagados'
   ORDER BY row_number LIMIT 1;
  RETURN v;
END $$;

-- A clínica de quem fala com o 13 (o código da clínica, ou NULL): a sessão do painel; senão o código que o 10 pediu
-- (o dono pelo WhatsApp); senão o token do link antigo, que só vale com a chave painel_link_antigo (rx_painel_token).
-- Assim o 13 não precisa ver o token.
CREATE OR REPLACE FUNCTION rx_painel_cliente(p_sessao text, p_token text, p_codigo text, p_cliente text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_tok text;
BEGIN
  IF btrim(COALESCE(p_sessao, '')) <> '' THEN v_tok := rx_painel_token(p_sessao, '');
  ELSIF btrim(COALESCE(p_codigo, '')) <> '' THEN v_tok := rx_painel_codigo_usar(p_codigo, '13', 'dono', p_cliente);
  ELSE v_tok := rx_painel_token('', p_token);
  END IF;
  IF v_tok IS NULL THEN RETURN NULL; END IF;
  RETURN (SELECT cliente_id FROM cadastro WHERE btrim(token_autoedicao) = v_tok ORDER BY row_number LIMIT 1);
END $$;

-- A linha do cadastro sem o token do painel (vazio), para os workflows 10, 13 e 26, que não usam mais o token
-- (o verificar.mjs confere). Mesmas colunas, na mesma ordem.
CREATE OR REPLACE FUNCTION rx_cadastro_sem_token(c cadastro) RETURNS cadastro LANGUAGE sql STABLE AS $$
  SELECT jsonb_populate_record(c, '{"token_autoedicao": ""}'::jsonb);
$$;

-- O painel da clínica está aberto (tem token)? O 10 usa para saber se o dono ainda tem o assistente de gestão (no fim
-- do contrato, o 31 apaga o token e a mensagem do dono segue como antes, para o atendimento).
CREATE OR REPLACE FUNCTION rx_cadastro_painel_aberto(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT btrim(COALESCE(c.token_autoedicao, '')) <> '';
$$;
