-- sql/083: a Implantação completa opcional, o consentimento dos e-mails de novidades, o "Pagamento confirmado" com o
-- formulário ali mesmo, os Termos v8 e a entrada da Central sem o Telegram (#225, itens 13, 14, 15 e 26).
-- O que é:
--   1) cadastro: implantacao_completa e implantacao_suporte_ate (o serviço opcional, DEC-182), aceite_novidades,
--      aceite_novidades_em e aceite_novidades_texto (o consentimento separado, DEC-183) e a chave de uso único da
--      contratação (contratacao_chave_hash, contratacao_chave_ate), que deixa a página da contratação abrir o formulário
--      depois do pagamento (rx_contratacao_chave_nova, rx_contratacao_link);
--   2) quem já tem a taxa de implantação criada no Asaas passa a ter a Implantação completa, com 1 ano de suporte a partir
--      de hoje (D6); a taxa em aberto de quem não quer o serviço é cancelada pela Central ("Cancelar a cobrança da
--      implantação", a ação implantacao_isentar de antes);
--   3) a chave termos_v8 (começa NAO; ligar é nível 3, "Termos v8", e grava a data uma vez, como a termos_v7):
--      rx_termos_vigente aceita a v8 nas contratações novas desde já e, depois de ligada, dá 30 dias a quem já é cliente;
--   4) a prospecção diz que a Implantação completa é opcional (rx_prosp_regras_fixas, cópia do sql/058);
--   5) cópias: rx_central_conferir_nivel (do sql/063, com "Termos v8"), rx_central_extra (do sql/082, com a chave termos_v8
--      e sem o app autenticador);
--   7) correção das notificações (sql/082): a rx_push_publica_gravar só aceitava 86 letras, mas a chave pública VAPID
--      (65 bytes, base64url sem "=") tem 87; a chave nunca era gravada. Cópia com a regra certa ('^B' + 86 letras).
--   6) a entrada da Central pelo e-mail (DEC-186, decisão do Jean na parada 1): o código de 6 dígitos vai só para o
--      e-mail de cadastro da Central (central_acesso.usuario), pelo workflow 04 (nó "Mandar código por e-mail"); nada vai
--      ao Telegram e o app autenticador sai (rx_central_totp_ativo passa a ser sempre falso, o segredo e os códigos de
--      recuperação são apagados). Cópias: rx_central_preparar e rx_central_msg_codigo (do sql/082) e rx_central_envio
--      (do sql/028).
-- Quem usa: workflows 04, 20, 21, 25, 30, 31, 51 e 52 (pela rx_prosp_regras_fixas).
-- Trava (DEC-186): para com erro se a Central não tiver um e-mail de cadastro válido (parte 0).
-- Pode rodar de novo: ADD COLUMN IF NOT EXISTS, ON CONFLICT DO NOTHING, UPDATE só de quem ainda não tem e CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 0) trava: sem o e-mail de cadastro, nada deste PR vai ao ar
-- Depois deste PR, o código de entrada da Central vai só para o e-mail de cadastro (central_acesso.usuario, DEC-186). Sem
-- um e-mail válido ali, o Jean ficaria trancado fora. Então o arquivo para aqui, com erro, e nada dele fica no banco (o
-- arquivo roda numa transação só). No GitHub, o "Publicar" aplica o SQL (passo 2) antes dos workflows (passo 3) e para no
-- primeiro erro: os workflows sem Telegram também não vão ao ar.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM central_acesso WHERE id = 1 AND btrim(usuario) ~ '^[^\s@]+@[^\s@]+\.[^\s@]+$') THEN
    RAISE EXCEPTION 'A Central precisa de um e-mail de cadastro válido antes deste PR (o código de entrada vai para ele). Nada do sql/083 foi aplicado, e os workflows sem Telegram também não vão ao ar.';
  END IF;
END $$;

-- ============================================================ 1) as colunas novas do cadastro
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS implantacao_completa text NOT NULL DEFAULT '';    -- SIM = contratou a Implantação completa (DEC-182)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS implantacao_suporte_ate text NOT NULL DEFAULT ''; -- AAAA-MM-DD: até quando vai o suporte no WhatsApp da Implantação completa
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aceite_novidades text NOT NULL DEFAULT '';        -- SIM = aceitou receber e-mails de novidades e promoções (DEC-183)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aceite_novidades_em text NOT NULL DEFAULT '';     -- quando aceitou (ou quando tirou o aceite)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aceite_novidades_texto text NOT NULL DEFAULT '';  -- o texto exato que a pessoa viu ao marcar
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS contratacao_chave_hash text NOT NULL DEFAULT '';  -- SHA-256 da chave de uso único da página de contratação
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS contratacao_chave_ate timestamptz;                -- até quando a chave vale (2 horas)
COMMENT ON COLUMN cadastro.implantacao_completa IS 'SIM = contratou a Implantação completa (serviço opcional, R$ 999, DEC-182, sql/083).';
COMMENT ON COLUMN cadastro.aceite_novidades IS 'SIM = aceitou receber e-mails de novidades e promoções, consentimento separado dos Termos (DEC-183, sql/083).';
COMMENT ON COLUMN cadastro.contratacao_chave_hash IS 'SHA-256 da chave de uso único que a página de contratação guarda na aba para abrir o formulário depois do pagamento (sql/083).';

-- ============================================================ 2) quem já tem a taxa criada no Asaas (D6)
UPDATE cadastro SET implantacao_completa = 'SIM', implantacao_suporte_ate = to_char((now() AT TIME ZONE 'America/Sao_Paulo')::date + 365, 'YYYY-MM-DD')
 WHERE btrim(COALESCE(asaas_taxa_id, '')) <> '' AND implantacao_completa = '' AND btrim(COALESCE(status, '')) NOT IN ('Cancelado', 'Dados apagados');

-- ============================================================ 3) a chave da contratação ("Pagamento confirmado")
CREATE OR REPLACE FUNCTION rx_contratacao_chave_nova(p_cliente text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := rx_central_sorteio(24);
BEGIN
  UPDATE cadastro SET contratacao_chave_hash = rx_central_sha(v), contratacao_chave_ate = now() + interval '2 hours' WHERE cliente_id = p_cliente;
  IF NOT FOUND THEN RETURN ''; END IF;
  RETURN v;
END $$;
COMMENT ON FUNCTION rx_contratacao_chave_nova(text) IS 'Sorteia a chave de uso único da página de contratação (2 horas; o banco guarda só o SHA-256). Quem usa: workflow 20 (sql/083).';
-- Com a chave certa e o pagamento confirmado, devolve o link do formulário de configuração (e gasta a chave).
CREATE OR REPLACE FUNCTION rx_contratacao_link(p_cliente text, p_chave text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE c cadastro;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF NOT FOUND OR COALESCE(p_chave, '') = '' OR c.contratacao_chave_hash = '' OR c.contratacao_chave_hash <> rx_central_sha(p_chave)
     OR c.contratacao_chave_ate IS NULL OR c.contratacao_chave_ate < now() OR btrim(COALESCE(c.token_onboarding, '')) = '' THEN
    RETURN '';
  END IF;
  UPDATE cadastro SET contratacao_chave_hash = '', contratacao_chave_ate = NULL WHERE cliente_id = p_cliente;
  RETURN 'https://rxsync.com.br/onboarding.html?t=' || btrim(c.token_onboarding);
END $$;
COMMENT ON FUNCTION rx_contratacao_link(text, text) IS 'O link do formulário de configuração para a página de contratação, só com a chave de uso único e o formulário liberado (pagamento confirmado). Quem usa: workflow 30, /link-pagamento (sql/083).';

-- ============================================================ 4) os Termos v8 para quem já é cliente
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('termos_v8', 'NAO', 'Termos de Uso v8 para quem já é cliente: ligue no dia em que mandar o e-mail às clínicas (os 30 dias contam desse dia). Depois de ligada, desligar não volta a v7 nem muda a data (sql/083)', 2, false)
ON CONFLICT (chave) DO NOTHING;
CREATE OR REPLACE FUNCTION rx_termos_v8_data() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.chave = 'termos_v8' AND NEW.valor = 'SIM' THEN
    INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('termos', 'v8_ligada_em', jsonb_build_object('em', now())) ON CONFLICT (workflow, chave) DO NOTHING;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS central_config_termos_v8 ON central_config;
CREATE TRIGGER central_config_termos_v8 AFTER INSERT OR UPDATE OF valor ON central_config
  FOR EACH ROW WHEN (NEW.chave = 'termos_v8') EXECUTE FUNCTION rx_termos_v8_data();

-- A regra da v7 (sql/063) continua igual enquanto a termos_v8 não for ligada; a v8 já vale nas contratações novas.
CREATE OR REPLACE FUNCTION rx_termos_vigente_v7() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro',
    'outubro', 'novembro', 'dezembro'];
BEGIN
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v7_ligada_em';
  IF v_em IS NULL THEN
    RETURN jsonb_build_object('versao', '2026-10-v6', 'aceitas', jsonb_build_array('2026-10-v6', '2026-10-v7'),
      'aceitas_contrato', jsonb_build_array('2026-10-v6', '2026-10-v7'), 'recusadas_contrato', '[]'::jsonb,
      'clientes_desde', '2026-11-20', 'clientes_desde_texto', '20 de novembro de 2026', 'troca', false);
  END IF;
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  RETURN jsonb_build_object('versao', '2026-10-v7',
    'aceitas', CASE WHEN v_hoje < v_desde THEN jsonb_build_array('2026-10-v6', '2026-10-v7') ELSE jsonb_build_array('2026-10-v7') END,
    'aceitas_contrato', jsonb_build_array('2026-10-v7'), 'recusadas_contrato', jsonb_build_array('2026-10-v6'),
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;

CREATE OR REPLACE FUNCTION rx_termos_vigente() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_em timestamptz; v_desde date; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; r jsonb;
  MESES CONSTANT text[] := ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
BEGIN
  SELECT (valor->>'em')::timestamptz INTO v_em FROM estado_workflows WHERE workflow = 'termos' AND chave = 'v8_ligada_em';
  IF v_em IS NULL THEN
    r := rx_termos_vigente_v7();
    RETURN r || jsonb_build_object('aceitas_contrato', (r->'aceitas_contrato') || '["2026-11-v8"]'::jsonb);
  END IF;
  v_desde := (v_em AT TIME ZONE 'America/Sao_Paulo')::date + 30;
  RETURN jsonb_build_object('versao', '2026-11-v8',
    'aceitas', CASE WHEN v_hoje < v_desde THEN jsonb_build_array('2026-10-v7', '2026-11-v8') ELSE jsonb_build_array('2026-11-v8') END,
    'aceitas_contrato', jsonb_build_array('2026-11-v8'), 'recusadas_contrato', jsonb_build_array('2026-10-v6', '2026-10-v7'),
    'clientes_desde', to_char(v_desde, 'YYYY-MM-DD'),
    'clientes_desde_texto', extract(day FROM v_desde)::int || ' de ' || MESES[extract(month FROM v_desde)::int] || ' de ' || extract(year FROM v_desde)::int,
    'troca', true, 'troca_em', v_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente() IS 'Termos vigentes (sql/083): a regra da v7 (rx_termos_vigente_v7, do sql/063) até a chave termos_v8 ser ligada; a v8 vale nas contratações novas desde já e, depois de ligada, dá 30 dias a quem já é cliente.';

-- ============================================================ 5) cópias
-- rx_prosp_regras_fixas copiada do sql/058. Mudança (sql/083, DEC-182): a Implantação completa é opcional.
CREATE OR REPLACE FUNCTION rx_prosp_regras_fixas(camp jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT E'\n\nREGRAS QUE NUNCA MUDAM:'
    || E'\n- Você é uma assistente virtual (inteligência artificial). Nunca diga nem dê a entender que é uma pessoa. Se perguntarem, diga que é a assistente virtual.'
    || E'\n- Preços oficiais (nunca dê outro preço, desconto ou condição): Essencial R$ ' || rx_preco_oficial('essencial', 'mensal', '') || '/mês ou, no plano anual, R$ '
    || rx_preco_oficial('essencial', 'anual', 'parcelado') || '/mês (R$ ' || rx_preco_oficial('essencial', 'anual', 'avista') || ' à vista); Gestão R$ '
    || rx_preco_oficial('gestao', 'mensal', '') || '/mês ou, no plano anual, R$ ' || rx_preco_oficial('gestao', 'anual', 'parcelado') || '/mês (R$ '
    || rx_preco_oficial('gestao', 'anual', 'avista') || ' à vista). Enterprise: sob consulta (passe para uma pessoa).'
    -- sql/049: a implantação e o teste grátis (DEC-110)
    -- sql/083 (DEC-182): a Implantação completa é opcional, nos dois planos
    || E'\n- Implantação completa (opcional, nos planos mensal e anual): R$ ' || rx_taxa_implantacao() || ', uma vez só. Fazemos as perguntas, configuramos a assistente com o médico, conectamos o WhatsApp e damos 1 ano de suporte no WhatsApp para mudanças na configuração. Sem ela, a própria clínica configura pelo formulário e pelo painel. No teste grátis, só é cobrada se o cliente continuar. O plano anual tem permanência de 12 meses.'
    || E'\n- Teste grátis: 7 dias, sem cartão, contados a partir do dia em que a assistente entra no ar no WhatsApp do cliente. Nada é cobrado sem o cliente confirmar.'
    || E'\n- Link: só o link de contratação que vem nos dados do contato. Nenhum outro link.'
    || E'\n- Nunca diga: ' || (SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(camp #> '{ia,nunca_dizer}', '[]')) x) || '.'
    || E'\n- Escrita: ' || COALESCE((SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(camp #> '{ia,regras_escrita}', '[]')) x), '') || '. No máximo '
    || COALESCE(camp #>> '{ia,tamanho_max}', '350') || ' letras.'
    || E'\n- Se a pessoa pedir para não receber mais mensagens, responda só [SAIR].'
    || E'\n- No fim da resposta, quando couber, ponha UMA marca: [INTERESSE] quando mostrar interesse; [FECHOU] quando disser que vai contratar ou pedir o link;'
    || ' [HUMANO] quando pedir uma pessoa ou quando a conversa precisar de uma pessoa; [RECUSOU] quando recusar. A marca não aparece para a pessoa.';
$$;

-- rx_central_conferir_nivel copiada do sql/063. Mudança (sql/083): "Termos v8" no nível 3 da chave termos_v8.
CREATE OR REPLACE FUNCTION rx_central_conferir_nivel(p_acao text, d jsonb, p_nivel int) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_nome text;
BEGIN
  IF p_nivel IS NULL OR p_nivel <= 1 THEN RETURN NULL; END IF;
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('ok', false, 'nivel', p_nivel, 'mensagem', 'Toque em Confirmar para seguir.');
  END IF;
  IF p_nivel = 2 THEN RETURN NULL; END IF;
  -- Prospecção (sql/031): no nível 3 se digita o nome da campanha, do conjunto, do anúncio, da instância ou da chave.
  IF p_acao LIKE 'prosp\_%' OR p_acao LIKE 'ligar\_chave\_prosp%' THEN
    v_nome := rx_prosp_nome_nivel3(p_acao, d);
    IF v_nome IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Não encontrei o que confirmar.'); END IF;
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (' || v_nome || ').');
    END IF;
    RETURN NULL;
  END IF;
  -- sql/083: os Termos v8, do mesmo jeito ("Termos v8").
  IF p_acao = 'ligar_chave_termos_v8' THEN
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca('Termos v8') THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v8).');
    END IF;
    RETURN NULL;
  END IF;
  -- sql/063 (DEC-150): ligar os Termos v7 pede o nome da troca, "Termos v7" (não é de uma clínica).
  IF p_acao = 'ligar_chave_termos_v7' THEN
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca('Termos v7') THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome (Termos v7).');
    END IF;
    RETURN NULL;
  END IF;
  -- sql/056 (DEC-125): apagar um link de demonstração pede o nome da clínica do link (não é cliente).
  IF p_acao = 'dem_apagar' THEN
    SELECT clinica INTO v_nome FROM demonstracoes WHERE id = CASE WHEN COALESCE(d ->> 'id', '') ~ '^\d{1,18}$' THEN (d ->> 'id')::bigint END;
    IF v_nome IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Link não encontrado.'); END IF;
    IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
      RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome da clínica (' || v_nome || ').');
    END IF;
    RETURN NULL;
  END IF;
  -- Nível 3: o nome da clínica que a ação muda (na chave da API, a clínica dona da chave).
  IF p_acao = 'chave_api_revogar' THEN
    SELECT x.* INTO c FROM api_chaves k JOIN cadastro x ON x.cliente_id = k.cliente_id
     WHERE k.id = CASE WHEN COALESCE(d ->> 'id', '') ~ '^\d{1,18}$' THEN (d ->> 'id')::bigint END ORDER BY x.row_number LIMIT 1;
  ELSE
    SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d ->> 'cliente_id', '') ORDER BY row_number LIMIT 1;
  END IF;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Clínica não encontrada.'); END IF;
  v_nome := rx_central_nome(c);
  IF rx_texto_busca(COALESCE(d ->> 'confirmacao_nome', '')) <> rx_texto_busca(v_nome) THEN
    RETURN jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Para confirmar, digite o nome da clínica (' || v_nome || ').');
  END IF;
  RETURN NULL;
END $$;

-- rx_central_extra copiada do sql/082. Mudanças (sql/083): a chave termos_v8 (nível 3, como a termos_v7) e as ações do app
-- autenticador recusadas (DEC-186).
CREATE OR REPLACE FUNCTION rx_central_extra(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        a central_acesso; r jsonb; seg bytea; v_b32 text; v_cods text[] := '{}'; v_c text; i int; n int; ep text := COALESCE(d->>'endpoint', '');
        v_cats text[] := ARRAY['vendas', 'clientes', 'financeiro', 'alertas', 'suporte', 'painel', 'sistema', 'entradas', 'falhas', 'avx'];
BEGIN
  -- O aparelho pergunta o que há de novo (o service worker, sem sessão): só com a chave da inscrição; só números.
  IF p_acao = 'push_resumo' THEN
    IF NOT EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep AND chave_hash = rx_central_sha(COALESCE(d->>'chave', ''))) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL AND recebido_em > now() - interval '7 days'),
      'por_assunto', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos
                       WHERE lido_em IS NULL AND recebido_em > now() - interval '1 day' GROUP BY 1) t)));
  END IF;
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  -- ---- os Termos v8 para quem já é cliente (sql/083, como a termos_v7 do sql/063): ligar é nível 3 e não tem volta.
  IF p_acao = 'ligar_chave' AND d->>'chave' = 'termos_v8' THEN
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).')); END IF;
    IF d->>'valor' = 'SIM' AND rx_central_cfg('termos_v8') <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_termos_v8', d, 3);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF NOT rx_central_senha_recente(v_sessao) THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true, 'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
    END IF;
    r := jsonb_build_object('antes', rx_central_cfg('termos_v8'), 'depois', d->>'valor');
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = 'termos_v8';
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', 'termos_v8') || r, v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', 'termos_v8') || r, 'telegram', '🎚️ Central RXSync: chave "termos_v8" de ' || (r->>'antes') || ' para ' || (r->>'depois') || '.');
  END IF;
  -- ---- a central de avisos (DEC-179)
  IF p_acao = 'avisos_ver' THEN
    IF rx_central_cfg('tela_avisos') <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_avisos', 'mensagem', 'Esta tela está desligada.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', x.id, 'recebido_em', x.recebido_em, 'categoria', x.categoria, 'tipo', x.tipo,
                   'cliente_id', x.cliente_id, 'nome', (SELECT rx_central_nome(k) FROM cadastro k WHERE k.cliente_id = x.cliente_id LIMIT 1),
                   'texto', x.texto, 'lido', x.lido_em IS NOT NULL) ORDER BY x.recebido_em DESC), '[]')
                 FROM (SELECT * FROM central_avisos
                        WHERE (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria')
                          AND (COALESCE((d->>'nao_lidos')::boolean, false) IS FALSE OR lido_em IS NULL)
                          AND (COALESCE(d->>'busca', '') = '' OR rx_texto_busca(texto || ' ' || tipo) LIKE '%' || rx_texto_busca(d->>'busca') || '%')
                        ORDER BY recebido_em DESC LIMIT 300) x),
      'nao_lidos', (SELECT COALESCE(jsonb_object_agg(categoria, qt), '{}') FROM (SELECT categoria, count(*) AS qt FROM central_avisos WHERE lido_em IS NULL GROUP BY 1) t),
      'total_nao_lidos', (SELECT count(*) FROM central_avisos WHERE lido_em IS NULL)));
  ELSIF p_acao = 'avisos_lidos' THEN
    UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL
       AND (jsonb_typeof(d->'ids') IS DISTINCT FROM 'array' OR id IN (SELECT x::bigint FROM jsonb_array_elements_text(d->'ids') x WHERE x ~ '^\d{1,18}$'))
       AND (COALESCE(d->>'categoria', '') = '' OR categoria = d->>'categoria');
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'marcados', n));
  ELSIF p_acao = 'aviso_apagar' THEN
    DELETE FROM central_avisos WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END;
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', n = 1, 'mensagem', CASE WHEN n = 1 THEN 'Aviso apagado.' ELSE 'Aviso não encontrado.' END));
  ELSIF p_acao = 'avisos_apagar_lidos' THEN
    r := rx_central_conferir_nivel('avisos_apagar_lidos', d, 2);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    DELETE FROM central_avisos WHERE lido_em IS NOT NULL;
    GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM rx_central_registrar('avisos_apagados', jsonb_build_object('quantos', n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'apagados', n, 'mensagem', n || CASE WHEN n = 1 THEN ' aviso apagado.' ELSE ' avisos apagados.' END));
  ELSIF p_acao = 'aviso_teste' THEN
    -- "Mandar alerta de teste": o 04 manda ao 02 como um alerta de verdade (Central, notificação e e-mail dos urgentes).
    PERFORM rx_central_registrar('aviso_teste', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Alerta de teste enviado. Ele chega em Avisos, como notificação e por e-mail.'),
      'aviso_categoria', 'alertas', 'telegram', '🧪 Alerta de teste da Central (pedido em ' || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') || '). Pode apagar.');

  -- ---- o app autenticador saiu (DEC-186): o código de entrada vai para o e-mail de cadastro.
  ELSIF p_acao IN ('totp_estado', 'totp_iniciar', 'totp_codigos_novos', 'totp_ativar') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'ativo', false,
      'mensagem', 'A Central não usa mais app autenticador: o código de entrada chega no e-mail de cadastro.'));
  ELSE
    -- ---- notificações no aparelho (DEC-181)
    IF p_acao = 'push_chave' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', rx_central_cfg('push_vapid_publica') <> '', 'publica', rx_central_cfg('push_vapid_publica'),
        'inscrito', EXISTS (SELECT 1 FROM central_push WHERE endpoint = ep), 'assuntos', (SELECT to_jsonb(assuntos) FROM central_push WHERE endpoint = ep),
        'mensagem', CASE WHEN rx_central_cfg('push_vapid_publica') = '' THEN 'As notificações ficam prontas em até 1 hora (o servidor prepara a chave). Tente de novo depois.' END));
    ELSIF p_acao = 'push_inscrever' THEN
      IF NOT rx_push_endpoint_ok(ep) OR COALESCE(d->>'chave', '') !~ '^[A-Za-z0-9_-]{32,64}$' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este aparelho não aceita notificações daqui.'));
      END IF;
      INSERT INTO central_push (endpoint, chave_hash, aparelho, assuntos, sessao_id)
      VALUES (ep, rx_central_sha(d->>'chave'), v_nav,
              ARRAY(SELECT x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'assuntos') = 'array' THEN d->'assuntos' ELSE '[]' END) x WHERE x = ANY (v_cats)), v_sessao)
      ON CONFLICT (endpoint) DO UPDATE SET chave_hash = EXCLUDED.chave_hash, aparelho = EXCLUDED.aparelho, assuntos = EXCLUDED.assuntos, sessao_id = EXCLUDED.sessao_id, falhas = 0;
      PERFORM rx_central_registrar('notificacoes_ligadas', jsonb_build_object('aparelho', v_nav), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações ligadas neste aparelho.'));
    ELSIF p_acao = 'push_sair' THEN
      DELETE FROM central_push WHERE endpoint = ep;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Notificações desligadas neste aparelho.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
END $$;


-- rx_central_envio copiada do sql/028. Mudança (sql/083, DEC-186): o código vai por e-mail; se o e-mail não sair, o código
-- é cancelado (sem contar tentativa errada) e a Central ganha um aviso.
CREATE OR REPLACE FUNCTION rx_central_envio(p_desafio text, p_ok boolean, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE dz central_desafios; v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80);
BEGIN
  SELECT * INTO dz FROM central_desafios WHERE hash = rx_central_sha(p_desafio) AND usado_em IS NULL FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui mandar o código. Tente de novo.'));
  END IF;
  IF p_ok THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', p_desafio, 'mensagem', rx_central_msg_codigo(dz.finalidade)));
  END IF;
  UPDATE central_desafios SET usado_em = now() WHERE id = dz.id;
  PERFORM rx_central_registrar('codigo_nao_enviado', jsonb_build_object('finalidade', dz.finalidade), v_ip, v_nav, NULL);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui mandar o código por e-mail. Tente de novo em instantes.'),
    'telegram', '⚠️ Central RXSync: o código de entrada não saiu por e-mail (workflow 04). Confira a credencial do Resend no n8n.');
END $$;

-- ============================================================ 6) a entrada pelo e-mail (DEC-186)
-- O app autenticador sai: nunca mais ativo, sem segredo e sem códigos de recuperação. As funções dele (sql/082) ficam,
-- sem uso, até um SQL futuro tirá-las.
UPDATE central_acesso SET totp_segredo = '', totp_pendente = '', totp_pendente_em = NULL, atualizado_em = now()
WHERE id = 1 AND (totp_segredo <> '' OR totp_pendente <> '');
DELETE FROM central_recuperacao;
CREATE OR REPLACE FUNCTION rx_central_totp_ativo() RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT false; $$;
COMMENT ON FUNCTION rx_central_totp_ativo() IS 'Sempre falso desde o sql/083: a Central não usa app autenticador; o código de entrada vai para o e-mail de cadastro (DEC-186).';

-- O e-mail com o código: o destino é sempre o e-mail de cadastro da Central (central_acesso.usuario), nunca o da página.
CREATE OR REPLACE FUNCTION rx_central_codigo_email(p_finalidade text, p_codigo text, p_nav text, p_ip text, p_criar boolean)
RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('para', lower(btrim(a.usuario)),
    'assunto', CASE WHEN p_finalidade = 'entrar' THEN 'Código de entrada na Central: ' || p_codigo
                    ELSE 'Código para ' || CASE WHEN p_criar THEN 'criar' ELSE 'trocar' END || ' a senha da Central: ' || p_codigo END,
    'html', rx_email_moldura(
      '<p>' || CASE WHEN p_finalidade = 'entrar' THEN 'O seu código de entrada na Central RXSync é:'
                    ELSE 'O seu código para ' || CASE WHEN p_criar THEN 'criar' ELSE 'trocar' END || ' a senha da Central RXSync é:' END || '</p>'
      || '<p style="font-size:28px;font-weight:bold;letter-spacing:4px;margin:16px 0">' || p_codigo || '</p>'
      || '<p>Ele vale 10 minutos e só uma vez. Pedido de ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'aparelho ?')) || ' · IP '
      || rx_html(COALESCE(NULLIF(p_ip, ''), '?')) || '.</p>'
      || '<p style="color:#4A545A;font-size:13px;margin-top:32px;border-top:1px solid #E3E7E8;padding-top:16px">Não passe este código a ninguém. '
      || CASE WHEN p_finalidade = 'entrar' THEN 'Se não foi você, alguém sabe a sua senha: troque-a em "Esqueci a senha".'
              ELSE 'Se não foi você, ignore: sem o código a senha não muda.' END || '</p>'))
  FROM central_acesso a WHERE a.id = 1 AND btrim(a.usuario) <> '';
$$;
COMMENT ON FUNCTION rx_central_codigo_email(text, text, text, text, boolean) IS 'O e-mail com o código de entrada ou de criar/trocar a senha da Central, para o e-mail de cadastro (DEC-186, sql/083). Quem usa: rx_central_preparar (workflow 04, "Mandar código por e-mail").';

-- rx_central_msg_codigo copiada do sql/082. Mudança (sql/083, DEC-186): o código chega no e-mail de cadastro.
CREATE OR REPLACE FUNCTION rx_central_msg_codigo(p_finalidade text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN p_finalidade = 'entrar' THEN 'Mandei um código de 6 dígitos para o e-mail de cadastro da Central. Ele vale 10 minutos.'
    ELSE 'Se o e-mail estiver certo, o código chega nele em instantes. Ele vale 10 minutos.' END;
$$;

-- rx_central_preparar copiada do sql/082. Mudança (sql/083, DEC-186): sem o app autenticador; o código vai por e-mail
-- (codigo_email, para o e-mail de cadastro) em vez do Telegram.
CREATE OR REPLACE FUNCTION rx_central_preparar(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  a central_acesso; d jsonb := COALESCE(p_dados, '{}'); r jsonb; c jsonb; v_msg text;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80);
  v_email text := lower(btrim(COALESCE(d->>'email', '')));
BEGIN
  -- sql/059 (S-04): um pedido de código por vez (entrar, criar ou trocar a senha). Dois pedidos ao mesmo tempo passavam
  -- os dois pelo limite e deixavam dois códigos valendo; agora o segundo espera o primeiro e vê o limite dele.
  SELECT * INTO a FROM central_acesso WHERE id = 1 FOR UPDATE;
  r := rx_central_resposta_bloqueio(v_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;

  IF p_acao = 'entrar' THEN
    IF a.senha_hash IS NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'criar_senha', true,
        'mensagem', 'A Central ainda não tem senha. Toque em "Criar senha".'));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN RETURN rx_central_errou('email', v_ip, v_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    c := rx_central_novo_codigo('entrar', v_ip, v_nav);
    -- sql/083 (DEC-186): o código vai para o e-mail de cadastro (workflow 04, "Mandar código por e-mail").
    RETURN jsonb_build_object('desafio', c->>'desafio', 'codigo_email', rx_central_codigo_email('entrar', c->>'codigo', v_nav, v_ip, false));

  ELSIF p_acao = 'senha_pedir' THEN
    v_msg := rx_central_senha_limite();
    IF v_msg IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg));
    END IF;
    IF a.usuario = '' OR v_email <> a.usuario THEN
      -- Conta como tentativa errada, mas responde igual ao e-mail certo (com um desafio que não vale nada).
      r := rx_central_errou('email', v_ip, v_nav);
      IF r ? 'telegram' THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', rx_central_msg_codigo('senha')));
    END IF;
    c := rx_central_novo_codigo('senha', v_ip, v_nav);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'codigo_email', rx_central_codigo_email('senha', c->>'codigo', v_nav, v_ip, a.senha_hash IS NULL));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- ============================================================ 7) a chave pública das notificações (correção do sql/082)
-- rx_push_publica_gravar copiada do sql/082. Mudança (sql/083): a chave pública VAPID é o ponto P-256 sem compressão
-- (65 bytes, começa com 0x04); em base64url sem "=" ela tem 87 letras e começa com "B". O sql/082 pedia 86 ({85}) e
-- recusava toda chave de verdade: a Central dizia sempre "As notificações ficam prontas em até 1 hora". O 02 grava a
-- chave no primeiro aviso que passar por ele, ou na rotina "A cada hora (chave das notificações)". O vapid_teste.mjs
-- confere que a chave que o 02 calcula passa nesta regra.
CREATE OR REPLACE FUNCTION rx_push_publica_gravar(p_publica text) RETURNS boolean LANGUAGE sql AS $$
  UPDATE central_config SET valor = p_publica, atualizado_em = now()
   WHERE chave = 'push_vapid_publica' AND COALESCE(p_publica, '') ~ '^B[A-Za-z0-9_-]{86}$' AND valor IS DISTINCT FROM p_publica
  RETURNING true;
$$;
COMMENT ON FUNCTION rx_push_publica_gravar(text) IS 'Grava a chave pública VAPID (87 letras, base64url) calculada pelo workflow 02 (sql/082; regra do tamanho corrigida no sql/083, DEC-181).';
