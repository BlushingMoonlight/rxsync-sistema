-- sql/142: os Termos sem chave na Central (DEC-290, decisão do Jean de 06/12/2026). A versão nova dos Termos passa a valer
-- sozinha: na contratação nova, na hora (como já era); para quem já é cliente, 30 dias depois do aviso por e-mail
-- àquela clínica, que o workflow 25 manda sozinho a partir do dia da publicação (a data escrita no próprio documento);
-- antes disso, o aceite pela faixa "Termos atualizados" do painel continua.
-- O que é:
--   1) termos_versoes: as versões dos Termos com a data de publicação escrita em cada documento e o que muda (para o
--      e-mail). A versão nova entra aqui, num SQL do PR dela, com a mesma data do documento: é isso que a publica;
--   2) termos_avisos: o registro de cada aviso de 30 dias (quem, para qual e-mail, qual versão, quando o Resend aceitou,
--      o id do envio no Resend e o dia em que a versão passa a valer, o mesmo escrito no e-mail). É a prova da cláusula
--      20 dos Termos. Envio que falhou não conta: fica sem enviado_em, com a tentativa e o motivo;
--   3) a regra: rx_termos_atual (a versão publicada mais nova), rx_termos_vigente_clinica (a regra de uma clínica) e a
--      rx_termos_vigente reescrita sem chave, no mesmo formato de resposta (quem chama: o 20, o 29, o 32, a rx_painel e a
--      rx_conta_pedir); a rx_painel_termos (a faixa do painel e o aceite tácito) passa a usar a regra da clínica;
--   4) o envio: rx_termos_avisos_reservar (as clínicas com conta ainda sem aviso, até 40 por rodada, das 8h às 20h, com
--      o e-mail montado) e rx_termos_aviso_gravar (grava o envio só com o id do Resend; sem ele, conta a falha), que o
--      workflow 25 chama de hora em hora;
--   5) rx_termos_aviso_manual: registra um aviso mandado à mão (a Q-TSC-1: os Termos v12 por e-mail em 06/12/2026, só
--      se o Jean confirmar). Este arquivo não a chama;
--   6) saem as chaves termos_v7 a termos_v12 da central_config (configuração, não dado de cliente), os gatilhos e as
--      funções delas (rx_termos_v7_data a rx_termos_v12_data, rx_central_termos_v9 a rx_central_termos_v12 e a parte da
--      termos_v8 na rx_central_extra e na rx_central_conferir_nivel) e a cadeia da regra antiga (rx_termos_vigente_v7 a
--      rx_termos_vigente_v11). Nada se apaga dos aceites (aceites_documentos, cadastro.versao_termos) nem das datas de
--      troca guardadas em estado_workflows ('termos', 'v7_ligada_em' a 'v12_ligada_em'), que ficam como registro.
--      O ramo da termos_v7 que ainda está dentro da rx_central (sql/111) fica sem uso: ele só roda para a linha
--      termos_v7 da central_config, que sai aqui, e a função inteira não é copiada só por isso.
-- Quem usa: workflows 20 (contratação e conta), 25 (o aviso de 30 dias), 29 (painel: senha e Termos), 32 (conectar o
--   Asaas) e 04 (Central, sem os ramos das chaves).
-- Pode rodar de novo: CREATE TABLE IF NOT EXISTS, ON CONFLICT, CREATE OR REPLACE, DROP ... IF EXISTS e DELETE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) as versões
CREATE TABLE IF NOT EXISTS termos_versoes (
  versao        text        PRIMARY KEY,                      -- a versão, como no endereço (2026-12-v12)
  publicada_em  date        NOT NULL,                         -- a data escrita no próprio documento ("Publicada em ...")
  mudancas      jsonb       NOT NULL DEFAULT '[]'::jsonb,     -- o que muda, para o e-mail: [{"titulo": "...", "texto": "..."}]
  nota          text        NOT NULL DEFAULT '',              -- frase do e-mail antes das cláusulas 20.3 e 20.4 (ex.: nada muda na cobrança)
  criado_em     timestamptz NOT NULL DEFAULT now()            -- quando a linha entrou (o Merge do PR da versão)
);
COMMENT ON TABLE termos_versoes IS 'As versões dos Termos de Uso (sql/142, DEC-290): a data de publicação escrita no documento e o que muda, para o e-mail de 30 dias. Versão nova entra num SQL do PR dela, com a mesma data do documento.';
COMMENT ON COLUMN termos_versoes.versao IS 'A versão, como no endereço https://rxsync.com.br/termos/<versao>.html.';
COMMENT ON COLUMN termos_versoes.publicada_em IS 'A data escrita no próprio documento ("Publicada em"). A versão vale para as contratações e começa a ser avisada a partir desse dia.';
COMMENT ON COLUMN termos_versoes.mudancas IS 'O que muda nesta versão, para o e-mail de 30 dias: lista de {"titulo", "texto"} (o título pode ser vazio).';
COMMENT ON COLUMN termos_versoes.nota IS 'Frase do e-mail de 30 dias antes das cláusulas 20.3 e 20.4 (vazia: sem frase).';
COMMENT ON COLUMN termos_versoes.criado_em IS 'Quando a linha entrou no banco (o Merge do PR da versão).';

-- As datas são as de cada documento; o que muda é o do e-mail da v12 (pr: termos12-email), que vale para a v11 e a v12.
INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-10-v6', '2026-10-20', '[]', ''),
  ('2026-10-v7', '2026-10-24', '[]', ''),
  ('2026-11-v8', '2026-11-01', '[]', ''),
  ('2026-11-v9', '2026-11-19', '[]', ''),
  ('2026-12-v10', '2026-12-02', '[]', ''),
  ('2026-12-v11', '2026-12-05', jsonb_build_array(
     jsonb_build_object('titulo', '', 'texto', 'a assistente não manda mais mensagem para retomar uma conversa parada;'),
     jsonb_build_object('titulo', '', 'texto', 'depois de a equipe responder, a assistente fica em silêncio por 12, 24 ou 48 horas;'),
     jsonb_build_object('titulo', '', 'texto', 'o suporte é pelo WhatsApp de atendimento da RXSync;'),
     jsonb_build_object('titulo', '', 'texto', 'a assistente virtual da RXSync pode falar com o responsável pela conta durante o contrato.')),
   'Nada muda no seu plano, no valor nem na cobrança.'),
  ('2026-12-v12', '2026-12-06', jsonb_build_array(
     jsonb_build_object('titulo', 'Entrar no painel:', 'texto', 'além do e-mail, da senha e do código, o painel também abre só com um código de uso único enviado ao seu e-mail. Por isso, cuide do acesso ao e-mail da conta como cuida da senha.'),
     jsonb_build_object('titulo', 'Criar uma conta nova:', 'texto', 'a página de contratação pede só o nome, o e-mail e o WhatsApp da clínica, com um aceite único e um código no e-mail. CPF ou CNPJ, plano e pagamento são escolhidos depois, no painel.'),
     jsonb_build_object('titulo', 'Teste grátis:', 'texto', 'é um por número de WhatsApp.'),
     jsonb_build_object('titulo', 'Implantação Completa:', 'texto', 'é contratada ao escolher o plano no painel e inclui a revisão do que a clínica já configurou.')),
   'Nada muda no seu plano, no valor nem na cobrança.')
ON CONFLICT (versao) DO NOTHING;

-- ============================================================ 2) os avisos
CREATE TABLE IF NOT EXISTS termos_avisos (
  id            bigserial   PRIMARY KEY,                      -- número do aviso
  cliente_id    text        NOT NULL,                         -- a clínica avisada
  versao        text        NOT NULL REFERENCES termos_versoes (versao),   -- a versão avisada
  email         text        NOT NULL DEFAULT '',              -- o e-mail cadastrado para onde o aviso foi
  versao_antes  text        NOT NULL DEFAULT '',              -- a última versão que a clínica tinha aceitado quando o aviso saiu
  reservado_em  timestamptz,                                  -- a rodada do 25 que pegou o envio (outra rodada só tenta 30 minutos depois)
  tentativas    integer     NOT NULL DEFAULT 0,               -- quantas vezes o envio foi tentado
  ultimo_erro   text        NOT NULL DEFAULT '',              -- o motivo da última falha, sem o conteúdo do e-mail
  enviado_em    timestamptz,                                  -- quando o Resend aceitou o envio; vazio = ainda não avisada
  vale_em       date,                                         -- o dia em que a versão passa a valer para a clínica, o mesmo escrito no e-mail
  resend_id     text        NOT NULL DEFAULT '',              -- o id do envio no Resend (vazio só no aviso mandado à mão)
  origem        text        NOT NULL DEFAULT 'automatico',    -- automatico (o 25) ou manual (rx_termos_aviso_manual)
  criado_em     timestamptz NOT NULL DEFAULT now(),           -- quando a linha nasceu (a primeira tentativa)
  UNIQUE (cliente_id, versao)
);
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'termos_avisos_origem_check') THEN
    ALTER TABLE termos_avisos ADD CONSTRAINT termos_avisos_origem_check CHECK (origem IN ('automatico', 'manual'));
  END IF;
END $$;
COMMENT ON TABLE termos_avisos IS 'O aviso de 30 dias de cada versão dos Termos a cada clínica com conta (sql/142, DEC-290): a prova da cláusula 20. Um por clínica e por versão; só conta como avisada com enviado_em. Guardado como o registro do aceite (Política: cadastro, contratação, aceite e cobrança).';
COMMENT ON COLUMN termos_avisos.id IS 'Número do aviso.';
COMMENT ON COLUMN termos_avisos.cliente_id IS 'A clínica avisada (cadastro.cliente_id).';
COMMENT ON COLUMN termos_avisos.versao IS 'A versão avisada (termos_versoes).';
COMMENT ON COLUMN termos_avisos.email IS 'O e-mail cadastrado para onde o aviso foi (cadastro.email na hora do envio).';
COMMENT ON COLUMN termos_avisos.versao_antes IS 'A última versão que a clínica tinha aceitado quando o aviso saiu (vazia se nenhuma registrada).';
COMMENT ON COLUMN termos_avisos.reservado_em IS 'Quando a rodada do workflow 25 pegou este envio; outra rodada só tenta de novo 30 minutos depois. Vazio depois do envio.';
COMMENT ON COLUMN termos_avisos.tentativas IS 'Quantas vezes o envio foi tentado (com e sem sucesso).';
COMMENT ON COLUMN termos_avisos.ultimo_erro IS 'O motivo da última falha (até 300 letras, sem o conteúdo do e-mail).';
COMMENT ON COLUMN termos_avisos.enviado_em IS 'Quando o Resend aceitou o envio (ou o dia do aviso mandado à mão). Vazio: a clínica ainda não foi avisada e segue na versão anterior.';
COMMENT ON COLUMN termos_avisos.vale_em IS 'O dia em que a versão passa a valer para a clínica (o dia do envio mais 30), o mesmo escrito no e-mail.';
COMMENT ON COLUMN termos_avisos.resend_id IS 'O id do envio no Resend (a prova do envio). Vazio só no aviso mandado à mão.';
COMMENT ON COLUMN termos_avisos.origem IS 'automatico (o workflow 25) ou manual (rx_termos_aviso_manual, o e-mail mandado pelo Jean).';
COMMENT ON COLUMN termos_avisos.criado_em IS 'Quando a linha nasceu (a primeira tentativa).';
CREATE INDEX IF NOT EXISTS termos_avisos_versao ON termos_avisos (versao, enviado_em);

-- ============================================================ 3) a regra
-- O número da versão ("2026-12-v12" → 12), para ordenar.
CREATE OR REPLACE FUNCTION rx_termos_num(p_versao text) RETURNS integer LANGUAGE sql IMMUTABLE AS $$
  SELECT NULLIF(substring(COALESCE(p_versao, '') FROM '-v(\d{1,4})$'), '')::integer;
$$;
COMMENT ON FUNCTION rx_termos_num(text) IS 'O número da versão dos Termos ("2026-12-v12" → 12), para ordenar (sql/142).';

-- Uma data por extenso ("7 de janeiro de 2027"), como no e-mail e na faixa do painel.
CREATE OR REPLACE FUNCTION rx_termos_data_texto(p date) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p IS NOT NULL THEN extract(day FROM p)::int || ' de ' || (ARRAY['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto',
    'setembro', 'outubro', 'novembro', 'dezembro'])[extract(month FROM p)::int] || ' de ' || extract(year FROM p)::int END;
$$;
COMMENT ON FUNCTION rx_termos_data_texto(date) IS 'Data por extenso ("7 de janeiro de 2027") para o aviso de 30 dias e a faixa do painel (sql/142).';

-- A versão publicada mais nova: a de data de publicação até hoje (Brasília); no mesmo dia, a de número maior.
CREATE OR REPLACE FUNCTION rx_termos_atual(p_hoje date DEFAULT NULL) RETURNS termos_versoes LANGUAGE sql STABLE AS $$
  SELECT * FROM termos_versoes WHERE publicada_em <= COALESCE(p_hoje, (now() AT TIME ZONE 'America/Sao_Paulo')::date)
   ORDER BY publicada_em DESC, rx_termos_num(versao) DESC LIMIT 1;
$$;
COMMENT ON FUNCTION rx_termos_atual(date) IS 'A versão dos Termos publicada mais nova (sql/142): data de publicação até hoje, em Brasília.';

-- A última versão que a clínica aceitou (o registro do aceite ou, nos cadastros antigos, a versão do cadastro).
CREATE OR REPLACE FUNCTION rx_termos_ultima_aceita(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT v FROM (
    SELECT versao AS v FROM aceites_documentos WHERE cliente_id = p_cliente AND documento = 'termos'
    UNION SELECT btrim(versao_termos) FROM cadastro WHERE cliente_id = p_cliente AND btrim(COALESCE(versao_termos, '')) <> '') x
   WHERE rx_termos_num(v) IS NOT NULL ORDER BY rx_termos_num(v) DESC LIMIT 1;
$$;
COMMENT ON FUNCTION rx_termos_ultima_aceita(text) IS 'A última versão dos Termos que a clínica aceitou (aceites_documentos ou cadastro.versao_termos), sql/142.';

-- A clínica aceitou esta versão?
CREATE OR REPLACE FUNCTION rx_termos_aceitou(p_cliente text, p_versao text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = p_cliente AND documento = 'termos' AND versao = p_versao)
      OR EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(COALESCE(versao_termos, '')) = p_versao);
$$;
COMMENT ON FUNCTION rx_termos_aceitou(text, text) IS 'A clínica aceitou esta versão dos Termos (aceites_documentos ou cadastro.versao_termos)? sql/142.';

-- Clínica com conta, para o aviso de 30 dias: o cadastro com e-mail, uma versão dos Termos aceita e sem ter saído
-- (nem "Dados apagados", nem "Excluir agora", nem "Cancelado"). Quem volta (reativada) entra de novo na hora.
CREATE OR REPLACE FUNCTION rx_termos_com_conta(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT btrim(COALESCE(c.cliente_id, '')) <> ''
     AND lower(btrim(COALESCE(c.email, ''))) ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
     AND btrim(COALESCE(c.status, '')) NOT IN ('Dados apagados', 'Excluir agora', 'Cancelado')
     AND rx_termos_ultima_aceita(c.cliente_id) IS NOT NULL;
$$;
COMMENT ON FUNCTION rx_termos_com_conta(cadastro) IS 'Clínica com conta para o aviso de 30 dias dos Termos (sql/142, DEC-290): e-mail, uma versão aceita, e sem Dados apagados, Excluir agora ou Cancelado.';

-- A regra de uma clínica, no formato da rx_termos_vigente: a versão publicada mais nova vale para ela se ela aceitou,
-- ou a partir do vale_em do aviso dela (o dia do envio mais 30). Sem aviso, ou antes do dia, ela segue na que aceitou.
CREATE OR REPLACE FUNCTION rx_termos_vigente_clinica(p_cliente text, p_hoje date DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_hoje date := COALESCE(p_hoje, (now() AT TIME ZONE 'America/Sao_Paulo')::date); a termos_versoes; av termos_avisos;
  v_todas jsonb; v_outras jsonb; v_valendo boolean;
BEGIN
  a := rx_termos_atual(v_hoje);
  SELECT COALESCE(jsonb_agg(versao ORDER BY publicada_em, rx_termos_num(versao)), '[]'::jsonb) INTO v_todas FROM termos_versoes WHERE publicada_em <= v_hoje;
  SELECT COALESCE(jsonb_agg(versao ORDER BY publicada_em, rx_termos_num(versao)), '[]'::jsonb) INTO v_outras FROM termos_versoes WHERE versao <> a.versao;
  SELECT * INTO av FROM termos_avisos WHERE cliente_id = COALESCE(p_cliente, '') AND versao = a.versao AND enviado_em IS NOT NULL;
  v_valendo := rx_termos_aceitou(COALESCE(p_cliente, ''), a.versao) OR (av.vale_em IS NOT NULL AND v_hoje >= av.vale_em);
  RETURN jsonb_build_object('versao', a.versao, 'publicada_em', a.publicada_em,
    'aceitas', CASE WHEN v_valendo THEN jsonb_build_array(a.versao) ELSE v_todas END,
    'aceitas_contrato', jsonb_build_array(a.versao), 'recusadas_contrato', v_outras, 'novas', '[]'::jsonb,
    'clientes_desde', to_char(av.vale_em, 'YYYY-MM-DD'), 'clientes_desde_texto', rx_termos_data_texto(av.vale_em),
    'aviso_em', av.enviado_em, 'valendo', v_valendo, 'troca', true, 'troca_em', av.enviado_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente_clinica(text, date) IS 'Os Termos de uma clínica (sql/142, DEC-290), no formato da rx_termos_vigente: a versão publicada mais nova vale se ela aceitou ou a partir do vale_em do aviso dela (envio + 30 dias); antes, ela segue na que aceitou. "valendo": a versão mais nova já vale para ela.';

-- A regra geral, sem chave e no mesmo formato de antes. Contratação nova: só a versão publicada mais nova, e as outras
-- são recusadas (a página antiga pede para recarregar). "aceitas" (quem já é cliente, sem olhar a clínica: a senha
-- nova do painel e o conectar do Asaas): todas as versões enquanto alguma clínica com conta ainda não está na mais
-- nova; depois, só ela. A data de cada clínica é a da rx_termos_vigente_clinica (a faixa e o tácito usam aquela).
CREATE OR REPLACE FUNCTION rx_termos_vigente() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; a termos_versoes; v_todas jsonb; v_outras jsonb; v_transicao boolean;
BEGIN
  a := rx_termos_atual(v_hoje);
  SELECT COALESCE(jsonb_agg(versao ORDER BY publicada_em, rx_termos_num(versao)), '[]'::jsonb) INTO v_todas FROM termos_versoes WHERE publicada_em <= v_hoje;
  SELECT COALESCE(jsonb_agg(versao ORDER BY publicada_em, rx_termos_num(versao)), '[]'::jsonb) INTO v_outras FROM termos_versoes WHERE versao <> a.versao;
  SELECT EXISTS (SELECT 1 FROM cadastro c WHERE rx_termos_com_conta(c) AND NOT rx_termos_aceitou(c.cliente_id, a.versao)
     AND NOT EXISTS (SELECT 1 FROM termos_avisos t WHERE t.cliente_id = c.cliente_id AND t.versao = a.versao AND t.enviado_em IS NOT NULL AND t.vale_em <= v_hoje))
    INTO v_transicao;
  RETURN jsonb_build_object('versao', a.versao, 'publicada_em', a.publicada_em,
    'aceitas', CASE WHEN v_transicao THEN v_todas ELSE jsonb_build_array(a.versao) END,
    'aceitas_contrato', jsonb_build_array(a.versao), 'recusadas_contrato', v_outras, 'novas', '[]'::jsonb,
    'clientes_desde', NULL, 'clientes_desde_texto', NULL, 'troca', true, 'troca_em', a.publicada_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente() IS 'Termos vigentes (sql/142, DEC-290, sem chave): a versão publicada mais nova (termos_versoes) vale na contratação nova (as outras são recusadas); "aceitas": todas enquanto alguma clínica com conta não está na mais nova, depois só ela. A data de cada clínica (clientes_desde) é a da rx_termos_vigente_clinica.';

-- A faixa "Termos atualizados" do painel e o aceite tácito, pela regra da clínica. Aceitou a mais nova: nada pendente.
-- O vale_em dela chegou: grava o aceite tácito (uso_apos_vigencia, cláusula 20.4). Antes: pendente, com a data do
-- aviso (sem aviso ainda, sem data: a faixa diz "30 dias depois do aviso por e-mail") e o aceite antecipado.
CREATE OR REPLACE FUNCTION rx_painel_termos(p_cliente text, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE v jsonb; v_versao text; v_prim jsonb;
BEGIN
  IF COALESCE(p_cliente, '') = '' THEN RETURN NULL; END IF;
  v := rx_termos_vigente_clinica(p_cliente); v_versao := v->>'versao';
  v_prim := jsonb_build_object('primeiro_acesso', rx_painel_primeiro(p_cliente));
  IF rx_termos_aceitou(p_cliente, v_versao) THEN
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao) || v_prim;
  END IF;
  IF (v->>'clientes_desde') IS NOT NULL AND (now() AT TIME ZONE 'America/Sao_Paulo')::date >= (v->>'clientes_desde')::date THEN
    INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
    VALUES (p_cliente, 'termos', v_versao, 'uso_apos_vigencia', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 300));
    PERFORM rx_painel_registrar('termos_aceite_tacito', jsonb_build_object('versao', v_versao), NULL, p_cliente, left(COALESCE(p_ip, ''), 80), p_nav);
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao, 'tacito', true) || v_prim;
  END IF;
  RETURN jsonb_build_object('pendente', true, 'versao', v_versao, 'link', 'https://rxsync.com.br/termos/' || v_versao || '.html',
    'clientes_desde_texto', v->>'clientes_desde_texto') || v_prim;
END $function$;
COMMENT ON FUNCTION rx_painel_termos(text, text, text) IS 'A faixa "Termos atualizados" do painel (sql/142, DEC-290): pela regra da clínica (rx_termos_vigente_clinica); grava o aceite tácito no vale_em do aviso dela. Quem usa: rx_painel (termos_estado, workflow 29).';

-- ============================================================ 4) o envio (workflow 25, de hora em hora)
-- Pega até p_limite clínicas com conta que ainda não aceitaram a versão mais nova nem foram avisadas dela, das 8h às 20h
-- (Brasília), e devolve o e-mail de cada uma, com a data em que a versão passa a valer para ela (o dia de hoje mais 30,
-- nunca antes da publicação mais 30). Marca a reserva: outra rodada só tenta a mesma clínica 30 minutos depois. Um
-- aviso por clínica e por versão (a linha única de termos_avisos); o que passar do limite vai na rodada seguinte.
CREATE OR REPLACE FUNCTION rx_termos_avisos_reservar(p_limite integer DEFAULT 40, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (cliente_id text, versao text, para text, assunto text, html text, vale_em text)
 LANGUAGE plpgsql
AS $function$
#variable_conflict use_column
DECLARE
  v_local timestamp := p_agora AT TIME ZONE 'America/Sao_Paulo'; v_hoje date := v_local::date; a termos_versoes; c cadastro;
  v_vale date; v_antes text; v_corpo text; v_lista text; v_extra text; e jsonb; x termos_versoes;
BEGIN
  IF extract(hour FROM v_local) < 8 OR extract(hour FROM v_local) >= 20 THEN RETURN; END IF;
  a := rx_termos_atual(v_hoje);
  IF a.versao IS NULL THEN RETURN; END IF;
  v_vale := GREATEST(v_hoje, a.publicada_em) + 30;
  FOR c IN
    SELECT k.* FROM cadastro k
     WHERE rx_termos_com_conta(k) AND NOT rx_termos_aceitou(k.cliente_id, a.versao)
       AND NOT EXISTS (SELECT 1 FROM termos_avisos t WHERE t.cliente_id = k.cliente_id AND t.versao = a.versao
                        AND (t.enviado_em IS NOT NULL OR t.reservado_em > p_agora - interval '30 minutes'))
     ORDER BY k.row_number LIMIT GREATEST(COALESCE(p_limite, 40), 0)
  LOOP
    v_antes := COALESCE(rx_termos_ultima_aceita(c.cliente_id), '');
    INSERT INTO termos_avisos AS t (cliente_id, versao, email, versao_antes, reservado_em)
    VALUES (c.cliente_id, a.versao, lower(btrim(c.email)), v_antes, p_agora)
    ON CONFLICT ON CONSTRAINT termos_avisos_cliente_id_versao_key DO UPDATE
      SET reservado_em = EXCLUDED.reservado_em, email = EXCLUDED.email, versao_antes = EXCLUDED.versao_antes
      WHERE t.enviado_em IS NULL;
    -- O que muda nesta versão e, para quem está numa versão mais antiga, o das versões do meio (as que têm o que mudou).
    SELECT string_agg('<li>' || CASE WHEN m->>'titulo' <> '' THEN '<strong>' || rx_html(m->>'titulo') || '</strong> ' ELSE '' END || rx_html(m->>'texto') || '</li>', '' ORDER BY n)
      INTO v_lista FROM jsonb_array_elements(a.mudancas) WITH ORDINALITY AS z(m, n);
    v_extra := '';
    FOR x IN SELECT * FROM termos_versoes v WHERE rx_termos_num(v.versao) < rx_termos_num(a.versao)
               AND rx_termos_num(v.versao) > COALESCE(rx_termos_num(v_antes), 0) AND jsonb_array_length(v.mudancas) > 0
             ORDER BY rx_termos_num(v.versao) DESC LOOP
      SELECT v_extra || '<p>Se a sua clínica está numa versão anterior à ' || rx_html(x.versao) || ', valem também as mudanças dessa versão:</p><ul>'
          || string_agg('<li>' || CASE WHEN m->>'titulo' <> '' THEN '<strong>' || rx_html(m->>'titulo') || '</strong> ' ELSE '' END || rx_html(m->>'texto') || '</li>', '' ORDER BY n) || '</ul>'
        INTO v_extra FROM jsonb_array_elements(x.mudancas) WITH ORDINALITY AS z(m, n);
    END LOOP;
    v_corpo := '<p>Olá,</p>'
      || '<p>Publicamos uma versão nova dos Termos de Uso da RXSync, a ' || rx_html(a.versao) || '. Ela vale para a sua clínica a partir de <strong>'
      || rx_termos_data_texto(v_vale) || '</strong>, 30 dias depois deste aviso. Se preferir, você pode aceitar antes, pela faixa "Termos atualizados" do painel.</p>'
      || CASE WHEN COALESCE(v_lista, '') <> '' THEN '<p>O que muda:</p><ul>' || v_lista || '</ul>' ELSE '' END
      || v_extra
      || '<p>O texto completo, com a lista do que mudou, está em: <a href="https://rxsync.com.br/termos/' || rx_html(a.versao) || '.html">https://rxsync.com.br/termos/'
      || rx_html(a.versao) || '.html</a></p>'
      || '<p>' || CASE WHEN a.nota <> '' THEN rx_html(a.nota) || ' ' ELSE '' END
      || 'Se a clínica continuar usando a RXSync depois de <strong>' || rx_termos_data_texto(v_vale) || '</strong>, a versão nova passa a valer (cláusula 20.4). '
      || 'Se entender que a mudança prejudica a sua clínica, você pode encerrar o contrato sem custo até essa data (cláusula 20.3). '
      || 'Para isso, ou para qualquer dúvida, responda este e-mail.</p>'
      || '<p>Equipe RXSync</p>';
    e := rx_painel_email(c.email, 'Os Termos de Uso da RXSync mudaram (versão ' || a.versao || ')', v_corpo);
    cliente_id := c.cliente_id; versao := a.versao; para := e->>'para'; assunto := e->>'assunto'; html := e->>'html'; vale_em := to_char(v_vale, 'YYYY-MM-DD');
    RETURN NEXT;
  END LOOP;
END $function$;
COMMENT ON FUNCTION rx_termos_avisos_reservar(integer, timestamptz) IS 'O aviso de 30 dias dos Termos (sql/142, DEC-290): até p_limite clínicas com conta ainda sem aviso da versão mais nova, das 8h às 20h, com o e-mail montado e a data (hoje + 30); reserva por 30 minutos. Quem usa: workflow 25 ("Reservar avisos dos Termos").';

-- Grava o resultado do envio. Com o id do Resend: a clínica está avisada (enviado_em, vale_em, o id), uma vez só. Sem
-- ele: não conta como avisada; soma a tentativa, guarda o motivo e, na terceira falha seguida, devolve o aviso à
-- equipe. Não muda um aviso que já saiu.
CREATE OR REPLACE FUNCTION rx_termos_aviso_gravar(p_cliente text, p_versao text, p_vale_em date, p_resend_id text, p_erro text, p_agora timestamptz DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE t termos_avisos; v_id text := left(btrim(COALESCE(p_resend_id, '')), 120);
BEGIN
  SELECT * INTO t FROM termos_avisos WHERE cliente_id = COALESCE(p_cliente, '') AND versao = COALESCE(p_versao, '') FOR UPDATE;
  IF t.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'sem_reserva'); END IF;
  IF t.enviado_em IS NOT NULL THEN RETURN jsonb_build_object('ok', true, 'avisado', true, 'ja_estava', true); END IF;
  IF v_id <> '' THEN
    UPDATE termos_avisos SET enviado_em = p_agora, resend_id = v_id, tentativas = tentativas + 1, reservado_em = NULL, ultimo_erro = '',
           vale_em = GREATEST(COALESCE(p_vale_em, (p_agora AT TIME ZONE 'America/Sao_Paulo')::date + 30), (p_agora AT TIME ZONE 'America/Sao_Paulo')::date + 30)
     WHERE id = t.id RETURNING * INTO t;
    RETURN jsonb_build_object('ok', true, 'avisado', true, 'vale_em', t.vale_em);
  END IF;
  UPDATE termos_avisos SET tentativas = tentativas + 1, ultimo_erro = left(COALESCE(NULLIF(btrim(p_erro), ''), 'o Resend não devolveu o id do envio'), 300)
   WHERE id = t.id RETURNING * INTO t;
  RETURN jsonb_build_object('ok', true, 'avisado', false, 'tentativas', t.tentativas,
    'aviso_equipe', CASE WHEN t.tentativas = 3 THEN 'O aviso de 30 dias dos Termos ' || t.versao || ' não saiu para a clínica ' || t.cliente_id
      || ' em 3 tentativas (' || t.ultimo_erro || '). Ela segue na versão anterior até o aviso sair; o 25 tenta de novo a cada hora.' END);
END $function$;
COMMENT ON FUNCTION rx_termos_aviso_gravar(text, text, date, text, text, timestamptz) IS 'Grava o envio do aviso de 30 dias dos Termos (sql/142, DEC-290): só com o id do Resend a clínica conta como avisada; sem ele, soma a falha (aviso à equipe na terceira). Quem usa: workflow 25 ("Gravar aviso dos Termos").';

-- ============================================================ 5) o aviso mandado à mão (Q-TSC-1)
-- Só se o Jean confirmar que mandou o e-mail de uma versão à mão (a v12, em 06/12/2026): registra esse dia como o
-- aviso das clínicas com conta que ainda não aceitaram a versão nem têm aviso dela, com o vale_em no dia mais 30. Não
-- muda aviso que já saiu. Uso, num SQL do PR que aplicar a resposta (antes do Merge deste, para a rotina não mandar de
-- novo): SELECT rx_termos_aviso_manual('2026-12-v12', '2026-12-06');
CREATE OR REPLACE FUNCTION rx_termos_aviso_manual(p_versao text, p_dia date)
 RETURNS integer
 LANGUAGE plpgsql
AS $function$
DECLARE n integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM termos_versoes WHERE versao = p_versao AND publicada_em <= p_dia) THEN
    RAISE EXCEPTION 'Versão % não publicada até %', p_versao, p_dia;
  END IF;
  INSERT INTO termos_avisos AS t (cliente_id, versao, email, versao_antes, enviado_em, vale_em, origem)
  SELECT c.cliente_id, p_versao, lower(btrim(c.email)), COALESCE(rx_termos_ultima_aceita(c.cliente_id), ''),
         (p_dia + time '12:00') AT TIME ZONE 'America/Sao_Paulo', p_dia + 30, 'manual'
    FROM cadastro c WHERE rx_termos_com_conta(c) AND NOT rx_termos_aceitou(c.cliente_id, p_versao)
  ON CONFLICT ON CONSTRAINT termos_avisos_cliente_id_versao_key DO UPDATE
    SET enviado_em = EXCLUDED.enviado_em, vale_em = EXCLUDED.vale_em, origem = 'manual', reservado_em = NULL
    WHERE t.enviado_em IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $function$;
COMMENT ON FUNCTION rx_termos_aviso_manual(text, date) IS 'Registra um aviso de 30 dias dos Termos mandado à mão (sql/142, Q-TSC-1): só se o Jean confirmar. Não muda aviso que já saiu.';

-- ============================================================ 6) saem as chaves
-- A configuração das chaves sai (não é dado de cliente); as datas de troca em estado_workflows e os aceites ficam.
DROP TRIGGER IF EXISTS central_config_termos_v7 ON central_config;
DROP TRIGGER IF EXISTS central_config_termos_v8 ON central_config;
DROP TRIGGER IF EXISTS central_config_termos_v9 ON central_config;
DROP TRIGGER IF EXISTS central_config_termos_v10 ON central_config;
DROP TRIGGER IF EXISTS central_config_termos_v11 ON central_config;
DROP TRIGGER IF EXISTS central_config_termos_v12 ON central_config;
DROP FUNCTION IF EXISTS rx_termos_v7_data();
DROP FUNCTION IF EXISTS rx_termos_v8_data();
DROP FUNCTION IF EXISTS rx_termos_v9_data();
DROP FUNCTION IF EXISTS rx_termos_v10_data();
DROP FUNCTION IF EXISTS rx_termos_v11_data();
DROP FUNCTION IF EXISTS rx_termos_v12_data();
DELETE FROM central_config WHERE chave IN ('termos_v7', 'termos_v8', 'termos_v9', 'termos_v10', 'termos_v11', 'termos_v12');
DROP FUNCTION IF EXISTS rx_central_termos_v9(text, text, jsonb, text, text);
DROP FUNCTION IF EXISTS rx_central_termos_v10(text, text, jsonb, text, text);
DROP FUNCTION IF EXISTS rx_central_termos_v11(text, text, jsonb, text, text);
DROP FUNCTION IF EXISTS rx_central_termos_v12(text, text, jsonb, text, text);
DROP FUNCTION IF EXISTS rx_termos_vigente_v11();
DROP FUNCTION IF EXISTS rx_termos_vigente_v10();
DROP FUNCTION IF EXISTS rx_termos_vigente_v9();
DROP FUNCTION IF EXISTS rx_termos_vigente_v8();
DROP FUNCTION IF EXISTS rx_termos_vigente_v7();

-- rx_central_conferir_nivel: o corpo do sql/109 sem os nomes "Termos v7" e "Termos v8".
CREATE OR REPLACE FUNCTION public.rx_central_conferir_nivel(p_acao text, d jsonb, p_nivel integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
AS $function$
DECLARE c cadastro; v_nome text;
BEGIN
  IF p_nivel IS NULL OR p_nivel <= 1 THEN RETURN NULL; END IF;
  IF COALESCE(d ->> 'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('ok', false, 'nivel', p_nivel, 'mensagem', 'Toque em Confirmar para seguir.');
  END IF;
  IF p_nivel = 2 THEN RETURN NULL; END IF;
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
END $function$;

-- rx_central_extra: o corpo do sql/114 sem a chave termos_v8.
CREATE OR REPLACE FUNCTION public.rx_central_extra(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        a central_acesso; r jsonb; seg bytea; v_b32 text; v_cods text[] := '{}'; v_c text; i int; n int; ep text := COALESCE(d->>'endpoint', '');
        v_cats text[] := ARRAY['vendas', 'clientes', 'financeiro', 'alertas', 'suporte', 'painel', 'sistema', 'entradas', 'falhas'];   -- sql/114 (DEC-229): sem o assunto avx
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
      'aviso_categoria', 'alertas', 'aviso_equipe', '🧪 Alerta de teste da Central (pedido em ' || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI') || '). Pode apagar.');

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
END $function$;
COMMENT ON FUNCTION rx_central_extra(text, text, jsonb, text, text) IS 'Ações novas da Central (sql/082, #225): avisos com texto (DEC-179), app autenticador (DEC-180) e notificações no aparelho (DEC-181); a chave termos_v8 saiu no sql/142 (DEC-290). Quem usa: workflow 04.';
