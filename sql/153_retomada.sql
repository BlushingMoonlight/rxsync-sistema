SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/153 · A retomada do cadastro progressivo (o CP-6 do docs/planos/2026-12-05-cadastro-progressivo.md, seção 5;
-- DEC-263, DEC-265, DEC-281 e DEC-303).
-- O que é, do lado da RXSync:
--   1) o e-mail da retomada a quem parou no meio do cadastro (o workflow 47, de 15 em 15 minutos), com o link que volta
--      ao ponto onde a pessoa parou: o criar a conta ("Lead sem aceite"), "Sobre a clínica" ou "Conectar o WhatsApp"
--      (pela rx_painel_primeiro, que já leva quem está no meio do cadastro antigo ao passo em que parou, DEC-301).
--      Um e-mail só, 1 hora depois do começo, junto do 1º contato da Maria; a quem não tem um WhatsApp válido, o e-mail
--      faz a cadência inteira (1 hora; às 9h do dia útil seguinte; às 9h do 4º dia corrido ou, se ele não for dia útil,
--      do dia útil seguinte). O teto é por cadastro, somando antes e depois da conta: um e-mail a quem tem WhatsApp
--      válido, até 3 a quem não tem, todos em até 5 dias do primeiro; a 2ª e a 3ª vez só em dia útil, das 9h às 21h
--      (fora disso, esperam as 9h do dia útil seguinte). Quem está no meio do cadastro antigo vem primeiro (DEC-281) e
--      conta o começo do dia em que a retomada ligou;
--   2) a regra da Maria, uma lista de permissão: antes de cada e-mail, a consulta /webhook/api/v1/leads dela, pelo código
--      da clínica e, se ela não achar por ele e houver WhatsApp válido, de novo pelo WhatsApp (nunca pelo e-mail). Achou:
--      só manda se a etapa for a_contatar, contatado ou sem_resposta e o último contato tiver mais de 72 horas (na
--      a_contatar, também sem contato nenhum); qualquer outra etapa (interessado, lead, agora_nao, sem_interesse, as de
--      conversa e a desconhecida) não manda; quem parou com ela não recebe mais, para sempre; a consulta que falha não
--      manda (rx_retomada_decidir). Sem a consulta (sem a URL ou a chave da Maria na config_segredos, ou com a chave
--      retomada_consulta_maria desligada), nenhum e-mail sai: sem saber se a pessoa conversa com ela, a RXSync não escreve;
--   3) o "não quero receber" (o rodapé do e-mail e o List-Unsubscribe): a página parar-de-receber.html do site e o
--      webhook POST /webhook/retomada/parar do 47 (rx_retomada_parar); vale na hora e para sempre, pelo resumo SHA-256
--      do e-mail (nunca o e-mail); quem parou com a Maria (maria_bloqueados) também não recebe, e o aviso de que a pessoa
--      saiu (o pessoa.saiu do 46) grava também o resumo do e-mail do cadastro no "parar" da retomada (o gatilho
--      rx_retomada_maria_saiu), para um cadastro novo com o mesmo e-mail e outro telefone não receber nada;
--   4) o gatilho novo da Maria, a conta criada que não conectou o WhatsApp (o abandono mais caro): um onboarding.parado
--      com a etapa conectar_whatsapp, uma vez por conta, 1 hora depois de a conta nascer (o contrato da seção 8.4 do
--      plano da Maria, sem campo novo; o texto da ajuda é da Maria);
--   5) o cadastro parado antes da conta que a retomada alcançou: os dados pessoais saem 30 dias depois do último contato
--      que a RXSync conhece, pelo e-mail (o último da retomada) ou pelo WhatsApp (o último aviso à Maria e o último
--      contato que a consulta dela contou) (a Política v33, seção 8), uma vez por dia; antes disso, a regra dos 12 meses
--      (sql/121) segue valendo;
--   6) o aviso interno (o Notificar (retomada) do 47, pelo 02): 3 falhas (a consulta à Maria ou o Resend) numa hora, no
--      máximo um aviso a cada 3 horas, sem dado pessoal (rx_retomada_alerta).
-- NASCE DESLIGADO, em três chaves da central_config, só por SQL num PR:
--   retomada_email            o e-mail da retomada (vazio = nada sai; "SIM" = liga);
--   retomada_consulta_maria   a consulta à Maria antes do e-mail; liga quando a sessão da Maria confirmar que a chave da
--                             RXSync tem o direito "consulta" e a regra acima;
--   retomada_maria_conectar   o gatilho da conta sem WhatsApp à Maria (precisa também do onboarding.parado na
--                             maria_eventos e do touch point rxsync.onboarding ligado do lado dela).
-- Quem usa: o workflow 47 (Site - Retomada do cadastro): rx_retomada_lote, rx_retomada_decidir, rx_retomada_gravar e
-- rx_retomada_parar e rx_retomada_alerta; o gatilho rx_retomada_maria_saiu, na maria_bloqueados (o 46). A medição do CP-7 (sql/155) lê a retomada_envios.
-- Pode rodar de novo: sim (IF NOT EXISTS, CREATE OR REPLACE e as chaves só entram se faltarem).
-- =====================================================================================================================

-- ============================================================ 1) as chaves (desligadas)
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('retomada_email', '', 'O e-mail da retomada a quem parou no meio do cadastro (workflow 47): vazio = nada sai; SIM = liga. Muda por SQL num PR (sql/153, DEC-303)', 2, true),
  ('retomada_consulta_maria', '', 'A consulta à Maria (/leads) antes de cada e-mail da retomada: vazio = desligada (com a fila da Maria ligada, nenhum e-mail sai); SIM = liga, depois de a Maria confirmar o direito "consulta" da chave da RXSync. Muda por SQL num PR (sql/153, DEC-303)', 2, true),
  ('retomada_maria_conectar', '', 'O onboarding.parado (etapa conectar_whatsapp) à Maria, para a conta criada que não conectou o WhatsApp: vazio = desligado; SIM = liga (precisa também do onboarding.parado na maria_eventos). Muda por SQL num PR (sql/153, DEC-303)', 2, true)
ON CONFLICT (chave) DO NOTHING;

-- ============================================================ 2) as tabelas
CREATE TABLE IF NOT EXISTS retomada_envios (
  id          bigserial   PRIMARY KEY,                    -- número (vai na chave de idempotência do Resend)
  cliente_id  text        NOT NULL,                       -- o cadastro (o lead ou a conta)
  fase        text        NOT NULL,                       -- lead (antes de a conta nascer) ou conta (depois)
  n           int         NOT NULL,                       -- 1, 2 ou 3: a vez na cadência
  etapa       text        NOT NULL,                       -- onde parou: conta (criar a conta), clinica (Sobre a clínica) ou whatsapp (Conectar o WhatsApp)
  antigo      boolean     NOT NULL DEFAULT false,         -- do cadastro antigo (o contratar de antes do CP-3, DEC-281)
  resultado   text        NOT NULL DEFAULT 'reservado',   -- reservado, enviado, falhou, em_conversa, parou, consulta_falhou ou jornada_25
  resend_id   text        NOT NULL DEFAULT '',            -- o id do envio no Resend (a prova do envio)
  maria_contato_em timestamptz,                           -- o último contato da Maria que a consulta contou (a limpeza conta dele)
  criado_em   timestamptz NOT NULL DEFAULT now(),         -- quando o 47 reservou
  fim_em      timestamptz                                 -- quando o resultado foi gravado
);
CREATE UNIQUE INDEX IF NOT EXISTS retomada_envios_ux ON retomada_envios (cliente_id, fase, n);
CREATE INDEX IF NOT EXISTS retomada_envios_criado_ix ON retomada_envios (criado_em);
COMMENT ON TABLE retomada_envios IS 'Cada vez da cadência do e-mail da retomada (sql/153, DEC-303): um por cadastro, fase e vez; só o código da clínica, nunca o e-mail. Sai 12 meses depois (a medição do CP-7 conta por semana).';
COMMENT ON COLUMN retomada_envios.id IS 'Número; vai na chave de idempotência do Resend (retomada-<id>).';
COMMENT ON COLUMN retomada_envios.cliente_id IS 'O cadastro (o lead ou a conta).';
COMMENT ON COLUMN retomada_envios.fase IS 'lead (antes de a conta nascer) ou conta (depois): a cadência recomeça quando a conta nasce.';
COMMENT ON COLUMN retomada_envios.n IS '1, 2 ou 3: a vez na cadência (2 e 3 só a quem não tem WhatsApp válido).';
COMMENT ON COLUMN retomada_envios.etapa IS 'Onde a pessoa parou quando o e-mail saiu: conta, clinica ou whatsapp.';
COMMENT ON COLUMN retomada_envios.antigo IS 'true = cadastro antigo, que está no meio desde antes do CP-3 (DEC-281).';
COMMENT ON COLUMN retomada_envios.resultado IS 'reservado (o 47 vai mandar), enviado (com o id do Resend), falhou, em_conversa (a Maria achou e a etapa não está na lista de permissão ou o contato tem menos de 72 horas), parou (com a Maria), consulta_falhou (não mandou) ou jornada_25 (o 25 já tinha mandado o lembrete de conectar).';
COMMENT ON COLUMN retomada_envios.resend_id IS 'O id do envio no Resend.';
COMMENT ON COLUMN retomada_envios.maria_contato_em IS 'O último contato da Maria que a consulta devolveu (ultimo_contato_em); a limpeza dos 30 dias conta também dele.';
COMMENT ON COLUMN retomada_envios.criado_em IS 'Quando o 47 reservou a vez.';
COMMENT ON COLUMN retomada_envios.fim_em IS 'Quando o resultado foi gravado.';

CREATE TABLE IF NOT EXISTS retomada_links (
  token_hash  text        PRIMARY KEY,                    -- SHA-256 do token do "não quero receber" (o token só vai no e-mail)
  cliente_id  text        NOT NULL,                       -- o cadastro do e-mail
  email_hash  text        NOT NULL,                       -- SHA-256 do e-mail em minúsculas
  criado_em   timestamptz NOT NULL DEFAULT now()          -- quando o e-mail saiu; o link vale 60 dias
);
COMMENT ON TABLE retomada_links IS 'O link do "não quero receber" de cada e-mail da retomada (sql/153, DEC-303): só os resumos SHA-256 do token e do e-mail; sai em 60 dias.';
COMMENT ON COLUMN retomada_links.token_hash IS 'SHA-256 do token (64 caracteres hexadecimais) que vai no link do e-mail.';
COMMENT ON COLUMN retomada_links.cliente_id IS 'O cadastro a que o e-mail foi.';
COMMENT ON COLUMN retomada_links.email_hash IS 'SHA-256 do e-mail em minúsculas.';
COMMENT ON COLUMN retomada_links.criado_em IS 'Quando o link foi criado; vale 60 dias.';

CREATE TABLE IF NOT EXISTS retomada_parar (
  email_hash  text        PRIMARY KEY,                    -- SHA-256 do e-mail em minúsculas (nunca o e-mail)
  cliente_id  text        NOT NULL DEFAULT '',            -- o cadastro de onde veio o pedido
  origem      text        NOT NULL DEFAULT 'email',       -- email (o "não quero receber") ou maria (parou com a Maria)
  parou_em    timestamptz NOT NULL DEFAULT now()          -- quando
);
COMMENT ON TABLE retomada_parar IS 'Quem não recebe mais o e-mail da retomada (sql/153, DEC-303): para sempre, só o resumo SHA-256 do e-mail.';
COMMENT ON COLUMN retomada_parar.email_hash IS 'SHA-256 do e-mail em minúsculas.';
COMMENT ON COLUMN retomada_parar.cliente_id IS 'O cadastro de onde veio o pedido.';
COMMENT ON COLUMN retomada_parar.origem IS 'email (o "não quero receber" do e-mail) ou maria (a consulta disse que a pessoa parou com a Maria).';
COMMENT ON COLUMN retomada_parar.parou_em IS 'Quando parou.';

-- ============================================================ 3) onde parou e quando começou
-- conta (o criar a conta: "Lead sem aceite", do contratar novo ou do antigo), clinica ou whatsapp (o primeiro acesso do
-- painel, rx_painel_primeiro, DEC-301); vazio para todo o resto (o "Aceite registrado" tem o link de pagamento do Asaas e
-- segue pelo 30; no ar, encerrado ou apagado não é retomada).
CREATE OR REPLACE FUNCTION rx_retomada_etapa(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN c.cliente_id IS NULL OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN ''
    WHEN btrim(COALESCE(c.status, '')) = 'Lead sem aceite' THEN 'conta'
    ELSE COALESCE(NULLIF(rx_painel_primeiro(c.cliente_id), ''), '') END
  FROM (SELECT 1) x LEFT JOIN cadastro c ON c.cliente_id = p_cliente;
$$;
COMMENT ON FUNCTION rx_retomada_etapa(text) IS 'Onde o cadastro parou, para a retomada: conta, clinica, whatsapp ou vazio (sql/153, DEC-303).';

-- O começo da fase: no lead, o último código pedido (o contratar novo) ou o dia do cadastro (meio-dia); na conta, o aceite.
CREATE OR REPLACE FUNCTION rx_retomada_inicio(p_cliente text) RETURNS timestamptz LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN btrim(COALESCE(c.status, '')) = 'Lead sem aceite'
    THEN COALESCE((SELECT max(k.criado_em) FROM conta_codigos k WHERE k.cliente_id = c.cliente_id),
                  rx_lead_quando(c.atualizado_em) + CASE WHEN btrim(COALESCE(c.atualizado_em, '')) ~ '^\d{4}-\d{2}-\d{2}$' THEN interval '12 hours' ELSE interval '0' END)
    ELSE rx_lead_quando(c.data_aceite) END
  FROM cadastro c WHERE c.cliente_id = p_cliente;
$$;
COMMENT ON FUNCTION rx_retomada_inicio(text) IS 'Quando a fase começou: o último código pedido ou o dia do lead; o aceite da conta (sql/153, DEC-303).';

-- O dia útil (segunda a sexta, fora os feriados nacionais) em ou depois de p.
CREATE OR REPLACE FUNCTION rx_retomada_dia_util(p date) RETURNS date LANGUAGE plpgsql STABLE AS $$
DECLARE d date := p;
BEGIN
  WHILE extract(isodow FROM d) > 5 OR feriado_nome('', d) IS NOT NULL LOOP d := d + 1; END LOOP;
  RETURN d;
END $$;
COMMENT ON FUNCTION rx_retomada_dia_util(date) IS 'O primeiro dia útil em ou depois da data (sql/153, DEC-303).';

-- Quando cada vez da cadência pode sair: a 1ª, 1 hora depois do começo; a 2ª, às 9h do dia útil seguinte; a 3ª, às 9h do
-- 4º dia corrido ou, se ele não for dia útil, do dia útil seguinte. Horário de Brasília. A janela das 9h às 21h em dia
-- útil, para a 2ª e a 3ª, fica no lote (rx_retomada_janela).
CREATE OR REPLACE FUNCTION rx_retomada_quando(p_inicio timestamptz, p_n int) RETURNS timestamptz LANGUAGE sql STABLE AS $$
  SELECT CASE p_n
    WHEN 1 THEN p_inicio + interval '1 hour'
    WHEN 2 THEN (rx_retomada_dia_util((p_inicio AT TIME ZONE 'America/Sao_Paulo')::date + 1) + time '09:00') AT TIME ZONE 'America/Sao_Paulo'
    WHEN 3 THEN (rx_retomada_dia_util((p_inicio AT TIME ZONE 'America/Sao_Paulo')::date + 3) + time '09:00') AT TIME ZONE 'America/Sao_Paulo'
  END;
$$;
COMMENT ON FUNCTION rx_retomada_quando(timestamptz, int) IS 'A hora mínima de cada vez da cadência (1 hora; 9h do dia útil seguinte; 9h do 4º dia corrido ou do dia útil seguinte) (sql/153, DEC-303).';

-- A 2ª e a 3ª vez só saem em dia útil, das 9h às 21h (horário de Brasília); fora disso, esperam as 9h do dia útil seguinte.
CREATE OR REPLACE FUNCTION rx_retomada_janela(p timestamptz) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_retomada_dia_util((p AT TIME ZONE 'America/Sao_Paulo')::date) = (p AT TIME ZONE 'America/Sao_Paulo')::date
     AND (p AT TIME ZONE 'America/Sao_Paulo')::time >= time '09:00' AND (p AT TIME ZONE 'America/Sao_Paulo')::time < time '21:00';
$$;
COMMENT ON FUNCTION rx_retomada_janela(timestamptz) IS 'Se a hora está na janela da 2ª e da 3ª vez da retomada: dia útil, das 9h às 21h (sql/153, DEC-303).';

-- ============================================================ 4) o e-mail
CREATE OR REPLACE FUNCTION rx_retomada_email(p_cliente text, p_etapa text, p_token text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_ola text; v_clinica text; v_assunto text; v_corpo text; v_link text; v_botao text;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente;
  v_ola := COALESCE(NULLIF(split_part(btrim(COALESCE(c.representante_nome, '')), ' ', 1), ''), 'Olá');
  v_clinica := COALESCE(NULLIF(btrim(COALESCE(c.nome_exibicao, '')), ''), NULLIF(btrim(COALESCE(c._nome_fantasia, '')), ''), 'a sua clínica');
  IF p_etapa = 'conta' THEN
    v_assunto := 'Sua conta na RXSync ficou pela metade';
    v_link := 'https://rxsync.com.br/contratar.html'; v_botao := 'Criar a conta';
    v_corpo := '<p>Você começou a criar a conta da RXSync e parou antes de confirmar o código do e-mail. Leva um minuto: é só começar de novo, com o mesmo e-mail.</p>'
      || '<p>Os 7 dias grátis começam quando a assistente entra no ar, sem cartão.</p>';
  ELSIF p_etapa = 'clinica' THEN
    v_assunto := 'Falta contar sobre a clínica';
    v_link := 'https://rxsync.com.br/painel/#codigo'; v_botao := 'Entrar no painel';
    v_corpo := '<p>A conta de ' || rx_html(v_clinica) || ' está criada. Falta o passo "Sobre a clínica": o nome, o que vocês atendem, o endereço, os horários e o responsável técnico. Com isso, a assistente já sabe o que responder.</p>'
      || '<p>Entre no painel só com um código no e-mail: você continua de onde parou.</p>';
  ELSE
    v_assunto := 'Falta conectar o WhatsApp da clínica';
    v_link := 'https://rxsync.com.br/painel/#codigo'; v_botao := 'Entrar no painel';
    v_corpo := '<p>Falta conectar o WhatsApp de ' || rx_html(v_clinica) || '. No painel, em "Conectar o WhatsApp", leia o código com o celular da clínica. Os 7 dias grátis começam quando a assistente entra no ar.</p>'
      || '<p>Entre no painel só com um código no e-mail: você continua de onde parou.</p>';
  END IF;
  RETURN jsonb_build_object('assunto', v_assunto, 'html', rx_email_moldura(
    '<p style="font-size:18px;color:#15191C"><strong>' || rx_html(v_ola) || ', falta pouco.</strong></p>' || v_corpo
    || '<p style="margin:24px 0"><a href="' || v_link || '" style="background:#0A5148;color:#FFFFFF;padding:14px 24px;border-radius:8px;text-decoration:none;font-weight:bold">' || v_botao || '</a></p>'
    || '<p>Qualquer dúvida, é só responder este e-mail.</p><p>Equipe RXSync</p>'
    || '<p style="font-size:13px;color:#4A545A;border-top:1px solid #E3E7E8;padding-top:12px;margin-top:24px">Você recebe este e-mail porque começou o cadastro na RXSync. '
    || '<a href="https://rxsync.com.br/parar-de-receber.html#' || p_token || '">Não quero receber</a> estes lembretes.</p>'),
    'parar', 'https://rxsync-n8nwithpostgres-a30144-187-127-49-110.sslip.io/webhook/retomada/parar?t=' || p_token);
END $$;
COMMENT ON FUNCTION rx_retomada_email(text, text, text) IS 'O e-mail da retomada pronto (o assunto, o HTML na moldura da P12 e o endereço do List-Unsubscribe), pela etapa (sql/153, DEC-303).';

-- ============================================================ 5) o gatilho da conta sem WhatsApp (Maria)
CREATE OR REPLACE FUNCTION rx_retomada_maria_conectar() RETURNS integer LANGUAGE plpgsql AS $$
DECLARE r record; n integer := 0;
BEGIN
  IF COALESCE((SELECT upper(btrim(valor)) FROM central_config WHERE chave = 'retomada_maria_conectar'), '') <> 'SIM' THEN RETURN 0; END IF;
  FOR r IN
    SELECT c.cliente_id, rx_retomada_inicio(c.cliente_id) AS inicio FROM cadastro c
     WHERE btrim(COALESCE(c.status, '')) = 'Em implantação' AND btrim(COALESCE(c.data_golive, '')) = ''
       AND EXISTS (SELECT 1 FROM aceites_documentos a WHERE a.cliente_id = c.cliente_id AND a.contexto = 'cadastro_conta')
       AND NOT EXISTS (SELECT 1 FROM maria_saida s WHERE s.tipo = 'onboarding.parado' AND s.ref_externa = c.cliente_id AND s.ocorrencia = 'conectar')
  LOOP
    CONTINUE WHEN r.inicio IS NULL OR r.inicio > now() - interval '1 hour' OR r.inicio < now() - interval '5 days'
              OR rx_retomada_etapa(r.cliente_id) <> 'whatsapp';
    IF rx_maria_evento_cliente('onboarding.parado', r.cliente_id, 'conectar',
         jsonb_build_object('etapa', 'conectar_whatsapp', 'dias_parado', (now()::date - r.inicio::date))) IS NOT NULL THEN
      n := n + 1;
    END IF;
  END LOOP;
  RETURN n;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'rx_retomada_maria_conectar: %', SQLSTATE;
  RETURN 0;
END $$;
COMMENT ON FUNCTION rx_retomada_maria_conectar() IS 'O onboarding.parado (etapa conectar_whatsapp) à Maria, uma vez por conta criada que não conectou o WhatsApp em 1 hora (até 5 dias), com a chave retomada_maria_conectar (sql/153, DEC-303).';

-- ============================================================ 6) a limpeza (uma vez por dia)
CREATE OR REPLACE FUNCTION rx_retomada_limpar() RETURNS integer LANGUAGE plpgsql AS $$
DECLARE v_hoje text := to_char(rx_central_hoje(), 'YYYY-MM-DD'); v_set text; n integer := 0;
BEGIN
  IF EXISTS (SELECT 1 FROM estado_workflows WHERE workflow = '47_retomada' AND chave = 'limpeza' AND valor->>'dia' = v_hoje) THEN RETURN 0; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('47_retomada', 'limpeza', jsonb_build_object('dia', v_hoje))
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
  DELETE FROM retomada_links WHERE criado_em < now() - interval '60 days';
  DELETE FROM retomada_envios WHERE criado_em < now() - interval '12 months';
  -- O cadastro parado antes da conta (sem aceite, fora as internas) que a retomada alcançou: 30 dias depois do último
  -- contato que a RXSync conhece, pelo e-mail (o último da retomada que saiu) ou pelo WhatsApp (o último aviso à Maria, na
  -- maria_saida, e o último contato que a consulta dela contou), sem nada novo depois, os dados pessoais saem (os mesmos
  -- campos do sql/121) e a linha fica "Dados apagados".
  SELECT string_agg(format('%I = %L', k, ''), ', ') INTO v_set
    FROM unnest(rx_cadastro_campos_pessoais() || ARRAY['aceite_whatsapp', 'aceite_whatsapp_em', 'aceite_whatsapp_texto']) k;
  EXECUTE 'UPDATE cadastro c SET ' || v_set || ', status = ''Dados apagados'', expurgo_em = $1'
       || ' WHERE btrim(COALESCE(c.status, '''')) = ''Lead sem aceite'' AND upper(btrim(COALESCE(c.interna, ''''))) <> ''SIM'' AND btrim(COALESCE(c.data_aceite, '''')) = '''''
       || ' AND EXISTS (SELECT 1 FROM retomada_envios e WHERE e.cliente_id = c.cliente_id AND e.fase = ''lead'' AND (e.resultado = ''enviado'' OR e.maria_contato_em IS NOT NULL))'
       || ' AND GREATEST((SELECT max(e.fim_em) FROM retomada_envios e WHERE e.cliente_id = c.cliente_id AND e.resultado = ''enviado''),'
       || '              (SELECT max(e.maria_contato_em) FROM retomada_envios e WHERE e.cliente_id = c.cliente_id),'
       || '              (SELECT max(s.criado_em) FROM maria_saida s WHERE s.ref_externa = c.cliente_id)) < now() - interval ''30 days'''
       || ' AND COALESCE(rx_retomada_inicio(c.cliente_id), now()) < now() - interval ''30 days'''
    USING v_hoje;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_retomada_limpar() IS 'Uma vez por dia (estado_workflows 47_retomada): os links de mais de 60 dias, as vezes de mais de 12 meses e os dados pessoais do cadastro parado antes da conta que a retomada alcançou, 30 dias depois do último contato conhecido, pelo e-mail ou pelo WhatsApp da Maria (Política v33, seção 8) (sql/153, DEC-303).';

-- ============================================================ 7) o lote do 47
-- Devolve as vezes a mandar agora (até p_limite), já reservadas, com o e-mail pronto, a URL e a chave da consulta à Maria e
-- o WhatsApp válido para a segunda consulta (decisao = consultar, sempre). Sem a consulta ligada, não devolve nada.
CREATE OR REPLACE FUNCTION rx_retomada_lote(p_limite integer DEFAULT 30)
RETURNS TABLE (id bigint, cliente_id text, para text, assunto text, html text, parar text, decisao text, consulta_url text, consulta_chave text, consulta_telefone text)
LANGUAGE plpgsql AS $$
DECLARE
  v_ligada timestamptz; v_url text; v_chave text; v_maria boolean; v_consulta boolean; r record; v_n int; v_inicio timestamptz;
  v_zap boolean; v_tel text; v_id bigint; v_token text; v_mail jsonb; v_total int := 0; v_feitos int; v_primeiro timestamptz;
BEGIN
  PERFORM rx_retomada_maria_conectar();
  PERFORM rx_retomada_limpar();
  IF COALESCE((SELECT upper(btrim(valor)) FROM central_config WHERE central_config.chave = 'retomada_email'), '') <> 'SIM' THEN RETURN; END IF;
  -- O dia em que a retomada ligou: o começo de quem está no meio do cadastro antigo (DEC-281).
  SELECT (valor->>'em')::timestamptz INTO v_ligada FROM estado_workflows WHERE workflow = '47_retomada' AND estado_workflows.chave = 'ligada';
  IF v_ligada IS NULL THEN
    v_ligada := now();
    INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('47_retomada', 'ligada', jsonb_build_object('em', v_ligada))
    ON CONFLICT (workflow, chave) DO NOTHING;
  END IF;
  SELECT valor INTO v_url FROM config_segredos WHERE nome = 'maria_url';
  SELECT valor INTO v_chave FROM config_segredos WHERE nome = 'maria_eventos_chave';
  v_maria := COALESCE(btrim(v_url), '') ~ '^https://' AND length(COALESCE(v_chave, '')) >= 32;
  v_consulta := COALESCE((SELECT upper(btrim(valor)) FROM central_config WHERE central_config.chave = 'retomada_consulta_maria'), '') = 'SIM';
  -- Sem a consulta (a URL e a chave da Maria e a chave retomada_consulta_maria), não há como saber se a pessoa conversa
  -- com a Maria. Nada sai (a promessa da Política v33, seção 5).
  IF NOT v_maria OR NOT v_consulta THEN RETURN; END IF;
  FOR r IN
    SELECT c.cliente_id AS cli, lower(btrim(c.email)) AS email, rx_retomada_etapa(c.cliente_id) AS etapa,
           CASE WHEN btrim(COALESCE(c.status, '')) = 'Lead sem aceite' THEN 'lead' ELSE 'conta' END AS fase,
           NOT EXISTS (SELECT 1 FROM aceites_documentos a WHERE a.cliente_id = c.cliente_id AND a.contexto = 'cadastro_conta')
             AND NOT EXISTS (SELECT 1 FROM conta_codigos k WHERE k.cliente_id = c.cliente_id) AS antigo,
           rx_retomada_inicio(c.cliente_id) AS inicio, c.telefone, c.numero_whatsapp
      FROM cadastro c
     WHERE upper(btrim(COALESCE(c.interna, ''))) <> 'SIM'
       AND btrim(COALESCE(c.status, '')) IN ('Lead sem aceite', 'Em teste', 'Aguardando dados', 'Em implantação')
       AND btrim(COALESCE(c.data_golive, '')) = ''
       AND lower(btrim(COALESCE(c.email, ''))) ~ '^[^@\s]+@[^@\s]+\.[a-z]{2,}$'
     ORDER BY 5 DESC, 4, 6   -- o cadastro antigo primeiro (DEC-281); a conta antes do lead; o mais antigo primeiro
  LOOP
    EXIT WHEN v_total >= GREATEST(1, LEAST(COALESCE(p_limite, 30), 100));
    CONTINUE WHEN r.etapa = '' OR r.inicio IS NULL OR r.inicio < now() - interval '30 days';
    CONTINUE WHEN EXISTS (SELECT 1 FROM retomada_parar p WHERE p.email_hash = rx_central_sha(r.email));
    CONTINUE WHEN rx_maria_bloqueado(r.cli, r.telefone);
    v_inicio := GREATEST(r.inicio, v_ligada);
    CONTINUE WHEN now() > v_inicio + interval '5 days';
    SELECT count(*) + 1 INTO v_n FROM retomada_envios e WHERE e.cliente_id = r.cli AND e.fase = r.fase;
    -- Com WhatsApp válido, a Maria faz a cadência e o e-mail vai uma vez só; sem, o e-mail vai até 3 vezes. O teto é do
    -- cadastro, somando antes e depois da conta (o e-mail que saiu, o reservado e o lembrete do 25), em até 5 dias do
    -- primeiro: o que a Política v33 promete.
    v_tel := rx_maria_telefone(COALESCE(NULLIF(btrim(r.numero_whatsapp), ''), r.telefone));
    v_zap := COALESCE(v_tel, '') ~ '^55\d{10,11}$';
    SELECT count(*), min(COALESCE(e.fim_em, e.criado_em)) INTO v_feitos, v_primeiro FROM retomada_envios e
     WHERE e.cliente_id = r.cli AND e.resultado IN ('enviado', 'reservado', 'jornada_25');
    CONTINUE WHEN v_n > 3 OR v_feitos >= CASE WHEN v_zap THEN 1 ELSE 3 END;
    CONTINUE WHEN v_primeiro IS NOT NULL AND now() > v_primeiro + interval '5 days';
    CONTINUE WHEN now() < rx_retomada_quando(v_inicio, v_n);
    -- A 2ª e a 3ª vez (contadas no cadastro todo): só em dia útil, das 9h às 21h, e 12 horas depois da anterior.
    CONTINUE WHEN (v_n > 1 OR v_feitos > 0) AND NOT rx_retomada_janela(now());
    CONTINUE WHEN v_feitos > 0 AND EXISTS (SELECT 1 FROM retomada_envios e WHERE e.cliente_id = r.cli AND e.resultado IN ('enviado', 'reservado', 'jornada_25') AND e.criado_em > now() - interval '12 hours');
    INSERT INTO retomada_envios (cliente_id, fase, n, etapa, antigo) VALUES (r.cli, r.fase, v_n, r.etapa, r.antigo)
    ON CONFLICT DO NOTHING RETURNING retomada_envios.id INTO v_id;
    CONTINUE WHEN v_id IS NULL;
    -- O 25 já mandou o lembrete de conectar (a jornada do teste) antes da 1ª vez: ela conta como feita.
    IF v_n = 1 AND r.etapa IN ('clinica', 'whatsapp') AND EXISTS (SELECT 1 FROM estado_workflows w WHERE w.workflow = '25_jornada' AND w.chave = r.cli AND w.valor ? 'conectar') THEN
      UPDATE retomada_envios SET resultado = 'jornada_25', fim_em = now() WHERE retomada_envios.id = v_id;
      CONTINUE;
    END IF;
    v_token := encode(gen_random_bytes(32), 'hex');
    INSERT INTO retomada_links (token_hash, cliente_id, email_hash) VALUES (rx_central_sha(v_token), r.cli, rx_central_sha(r.email));
    v_mail := rx_retomada_email(r.cli, r.etapa, v_token);
    v_total := v_total + 1;
    id := v_id; cliente_id := r.cli; para := r.email; assunto := v_mail->>'assunto'; html := v_mail->>'html'; parar := v_mail->>'parar';
    decisao := 'consultar';
    consulta_url := rtrim(btrim(v_url), '/') || '/webhook/api/v1/leads';
    consulta_chave := v_chave;
    consulta_telefone := CASE WHEN v_zap THEN v_tel ELSE '' END;
    RETURN NEXT;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_retomada_lote(integer) IS 'O 47: as vezes da retomada a mandar agora, reservadas, com o e-mail pronto e a consulta à Maria (o código e, para a segunda consulta, o WhatsApp válido); desligada (retomada_email) ou sem a consulta à Maria, nada (sql/153, DEC-303).';

-- ============================================================ 8) a regra da Maria (lista de permissão)
-- p_resposta: o que o 47 recebeu da última consulta (pelo código ou, se ela não achou por ele, pelo WhatsApp; com
-- fullResponse: statusCode e body; sem resposta: error). Devolve mandar, em_conversa, parou ou consulta_falhou; o que não
-- é mandar fica gravado como resultado da vez. Só manda se:
--   - a Maria não achou a pessoa (nem pelo código, nem pelo WhatsApp); ou
--   - achou, não parou, a etapa é a_contatar, contatado ou sem_resposta e o último contato tem mais de 72 horas (na
--     a_contatar, também sem contato nenhum). Qualquer outra etapa (interessado, lead, agora_nao, sem_interesse, as de
--     conversa e a que esta função não conhece) não manda.
CREATE OR REPLACE FUNCTION rx_retomada_decidir(p_id bigint, p_resposta jsonb) RETURNS text LANGUAGE plpgsql AS $$
DECLARE b jsonb; v_status int; v text; v_quando timestamptz; v_etapa text; e record;
BEGIN
  SELECT * INTO e FROM retomada_envios WHERE id = p_id AND resultado = 'reservado';
  IF NOT FOUND THEN RETURN 'consulta_falhou'; END IF;
  b := CASE WHEN jsonb_typeof(p_resposta->'body') = 'object' THEN p_resposta->'body' ELSE p_resposta END;
  v_status := CASE WHEN COALESCE(p_resposta->>'statusCode', '') ~ '^\d{3}$' THEN (p_resposta->>'statusCode')::int END;
  BEGIN v_quando := (b->>'ultimo_contato_em')::timestamptz; EXCEPTION WHEN OTHERS THEN v_quando := NULL; END;
  v_etapa := lower(btrim(COALESCE(b->>'etapa', '')));
  v := CASE
    WHEN p_resposta IS NULL OR jsonb_typeof(p_resposta) <> 'object' OR p_resposta ? 'error' OR (v_status IS NOT NULL AND v_status NOT BETWEEN 200 AND 299)
         OR jsonb_typeof(b->'achou') IS DISTINCT FROM 'boolean' THEN 'consulta_falhou'
    WHEN NOT (b->>'achou')::boolean THEN 'mandar'
    WHEN jsonb_typeof(b->'parou') = 'boolean' AND (b->>'parou')::boolean THEN 'parou'
    WHEN b ? 'ultimo_contato_em' AND b->>'ultimo_contato_em' IS NOT NULL AND v_quando IS NULL THEN 'consulta_falhou'
    WHEN v_etapa = 'a_contatar' AND (v_quando IS NULL OR v_quando < now() - interval '72 hours') THEN 'mandar'
    WHEN v_etapa IN ('contatado', 'sem_resposta') AND v_quando IS NOT NULL AND v_quando < now() - interval '72 hours' THEN 'mandar'
    ELSE 'em_conversa' END;
  IF v_quando IS NOT NULL THEN
    UPDATE retomada_envios SET maria_contato_em = v_quando WHERE id = p_id;
  END IF;
  IF v <> 'mandar' THEN
    UPDATE retomada_envios SET resultado = v, fim_em = now() WHERE id = p_id;
    IF v = 'parou' THEN
      INSERT INTO retomada_parar (email_hash, cliente_id, origem)
      SELECT rx_central_sha(lower(btrim(c.email))), c.cliente_id, 'maria' FROM cadastro c WHERE c.cliente_id = e.cliente_id AND btrim(COALESCE(c.email, '')) <> ''
      ON CONFLICT (email_hash) DO NOTHING;
    END IF;
  END IF;
  RETURN v;
END $$;
COMMENT ON FUNCTION rx_retomada_decidir(bigint, jsonb) IS 'A regra da Maria antes do e-mail da retomada, uma lista de permissão: manda se ela não achou a pessoa, ou se achou na etapa a_contatar, contatado ou sem_resposta com o último contato há mais de 72 horas (a_contatar também sem contato); qualquer outra etapa não manda; quem parou fica parado para sempre; a consulta que falha não manda (sql/153, DEC-303).';

-- ============================================================ 8a) o aviso interno das falhas
-- 3 falhas (a consulta à Maria ou o Resend) na última hora: devolve o texto do aviso (sem dado pessoal), no máximo um a
-- cada 3 horas; senão, nada. O 47 manda pelo Notificar (retomada), no 02.
CREATE OR REPLACE FUNCTION rx_retomada_alerta() RETURNS TABLE (texto text) LANGUAGE plpgsql AS $$
DECLARE v_consulta int; v_resend int; v_ultimo timestamptz;
BEGIN
  SELECT count(*) FILTER (WHERE resultado = 'consulta_falhou'), count(*) FILTER (WHERE resultado = 'falhou')
    INTO v_consulta, v_resend FROM retomada_envios WHERE fim_em > now() - interval '1 hour';
  IF v_consulta + v_resend < 3 THEN RETURN; END IF;
  SELECT (valor->>'em')::timestamptz INTO v_ultimo FROM estado_workflows WHERE workflow = '47_retomada' AND chave = 'alerta';
  IF v_ultimo IS NOT NULL AND v_ultimo > now() - interval '3 hours' THEN RETURN; END IF;
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('47_retomada', 'alerta', jsonb_build_object('em', now()))
  ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
  texto := '⚠️ A retomada do cadastro (workflow 47) falhou ' || (v_consulta + v_resend) || ' vezes na última hora: '
    || v_consulta || CASE WHEN v_consulta = 1 THEN ' consulta à Maria' ELSE ' consultas à Maria' END || ' e '
    || v_resend || CASE WHEN v_resend = 1 THEN ' envio pelo Resend' ELSE ' envios pelo Resend' END
    || '. Nenhum e-mail sai sem a resposta da Maria. Confira a chave e a API da Maria e a credencial do Resend. Sem dado pessoal aqui; o registro é a retomada_envios. No máximo um aviso a cada 3 horas.';
  RETURN NEXT;
END $$;
COMMENT ON FUNCTION rx_retomada_alerta() IS 'O aviso interno da retomada: 3 falhas (a consulta à Maria ou o Resend) na última hora, no máximo um a cada 3 horas, sem dado pessoal (sql/153, DEC-303).';

-- ============================================================ 9) o resultado do envio
CREATE OR REPLACE FUNCTION rx_retomada_gravar(p_id bigint, p_resend_id text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE e record;
BEGIN
  UPDATE retomada_envios SET resultado = CASE WHEN btrim(COALESCE(p_resend_id, '')) <> '' THEN 'enviado' ELSE 'falhou' END,
         resend_id = left(btrim(COALESCE(p_resend_id, '')), 80), fim_em = now()
   WHERE id = p_id AND resultado = 'reservado' RETURNING * INTO e;
  IF NOT FOUND THEN RETURN false; END IF;
  -- O lembrete de conectar do 25 (a jornada do teste) não vai depois deste.
  IF e.resultado = 'enviado' AND e.etapa IN ('clinica', 'whatsapp') THEN
    PERFORM rx_teste_jornada_marcar(e.cliente_id, 'conectar', to_char(rx_central_hoje(), 'YYYY-MM-DD'));
  END IF;
  RETURN e.resultado = 'enviado';
END $$;
COMMENT ON FUNCTION rx_retomada_gravar(bigint, text) IS 'O resultado do e-mail da retomada: enviado (com o id do Resend) ou falhou; o enviado marca o lembrete de conectar do 25 como feito (sql/153, DEC-303).';

-- ============================================================ 10) o "não quero receber"
-- Sempre a mesma resposta, com o token certo ou errado (ninguém descobre por aqui se um link vale).
CREATE OR REPLACE FUNCTION rx_retomada_parar(p_token text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE l record;
BEGIN
  IF lower(btrim(COALESCE(p_token, ''))) ~ '^[0-9a-f]{64}$' THEN
    SELECT * INTO l FROM retomada_links WHERE token_hash = rx_central_sha(lower(btrim(p_token))) AND criado_em > now() - interval '60 days';
    IF FOUND THEN
      INSERT INTO retomada_parar (email_hash, cliente_id, origem) VALUES (l.email_hash, l.cliente_id, 'email')
      ON CONFLICT (email_hash) DO NOTHING;
      UPDATE retomada_envios SET resultado = 'parou', fim_em = now() WHERE cliente_id = l.cliente_id AND resultado = 'reservado';
    END IF;
  END IF;
  RETURN jsonb_build_object('ok', true, 'mensagem', 'Pronto: você não vai mais receber estes lembretes.');
END $$;
COMMENT ON FUNCTION rx_retomada_parar(text) IS 'O "não quero receber" do e-mail da retomada (o 47, POST /webhook/retomada/parar): grava o resumo do e-mail em retomada_parar, para sempre; a resposta é sempre a mesma (sql/153, DEC-303).';

-- ============================================================ 11) o "pare" dito à Maria vale para o e-mail
-- Quando a Maria avisa que a pessoa saiu (o pessoa.saiu do 46 grava a maria_bloqueados, sql/134), o resumo do e-mail do
-- cadastro dessa pessoa entra no "parar" da retomada, para sempre: um cadastro novo com o mesmo e-mail e outro telefone
-- (outro código, outro número) não recebe nada. Pelo código: o cadastro com aquele cliente_id. Pelo telefone (o resumo
-- HMAC): os cadastros com aquele WhatsApp. O e-mail nunca é guardado, só o resumo.
CREATE OR REPLACE FUNCTION rx_retomada_maria_saiu() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO retomada_parar (email_hash, cliente_id, origem)
  SELECT DISTINCT ON (rx_central_sha(lower(btrim(c.email)))) rx_central_sha(lower(btrim(c.email))), c.cliente_id, 'maria'
    FROM cadastro c
   WHERE btrim(COALESCE(c.email, '')) <> ''
     AND ((NEW.tipo = 'ref' AND c.cliente_id = NEW.valor)
       OR (NEW.tipo = 'telefone' AND btrim(COALESCE(c.telefone, '')) <> '' AND rx_maria_telefone_sha(c.telefone) = NEW.valor))
  ON CONFLICT (email_hash) DO NOTHING;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_retomada_maria_saiu() IS 'O gatilho da maria_bloqueados (sql/153, DEC-303): o aviso de que a pessoa saiu da Maria grava o resumo do e-mail do cadastro dela na retomada_parar (origem maria), para sempre.';
DROP TRIGGER IF EXISTS retomada_maria_saiu_gatilho ON maria_bloqueados;
CREATE TRIGGER retomada_maria_saiu_gatilho AFTER INSERT ON maria_bloqueados
  FOR EACH ROW EXECUTE FUNCTION rx_retomada_maria_saiu();
-- Quem já saiu antes deste arquivo: a mesma regra, uma vez.
INSERT INTO retomada_parar (email_hash, cliente_id, origem)
SELECT DISTINCT ON (rx_central_sha(lower(btrim(c.email)))) rx_central_sha(lower(btrim(c.email))), c.cliente_id, 'maria'
  FROM maria_bloqueados b
  JOIN cadastro c ON btrim(COALESCE(c.email, '')) <> ''
   AND ((b.tipo = 'ref' AND c.cliente_id = b.valor)
     OR (b.tipo = 'telefone' AND btrim(COALESCE(c.telefone, '')) <> '' AND rx_maria_telefone_sha(c.telefone) = b.valor))
ON CONFLICT (email_hash) DO NOTHING;
