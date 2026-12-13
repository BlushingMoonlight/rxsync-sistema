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
--   3) a regra: rx_termos_atual (a versão publicada mais nova), rx_termos_vigente_clinica (a regra de uma clínica: a
--      data, a faixa, o tácito depois do vale_em e as versões que a senha nova e o Asaas aceitam para ela) e a
--      rx_termos_vigente reescrita sem chave, no mesmo formato de resposta (a regra do contrato novo: o 20 e a
--      rx_conta_pedir); a rx_painel_termos (a faixa do painel e o aceite tácito) e a rx_painel (a senha nova) passam a
--      usar a regra da clínica; rx_termos_com_conta (Q-TSC-2: uma versão aceita, não interna, numa situação de
--      contrato) e rx_termos_email_valido;
--   4) o envio: rx_termos_avisos_reservar (uma rodada por vez; a clínica com conta sem e-mail válido vira um aviso ao
--      Jean, uma vez; as clínicas com conta ainda sem aviso, até 40 por rodada, das 8h às 20h, com o e-mail montado e o
--      dia em que a versão passa a valer, que entra na chave de idempotência do Resend) e rx_termos_aviso_gravar (grava o envio só com o id
--      do Resend; sem ele, conta a falha), que o workflow 25 chama de hora em hora;
--   5) rx_termos_aviso_manual(versão, dia, clínicas): registra um aviso mandado à mão, só para a lista de clínicas que
--      de fato receberam (a Q-TSC-1). Este arquivo não a chama. As datas de troca já gravadas ('v11_ligada_em' e
--      'v12_ligada_em') viram avisos manuais (5b), como registro de que o aviso saiu; a data da v11 deixa de ser
--      aplicada: a clínica avisada da v11 passa direto à v12, na data do aviso da v12 dela (mais tarde do que o
--      prometido, sem prejuízo para ela); a v12 convertida segue valendo;
--   6) saem as chaves termos_v7 a termos_v12 da central_config (configuração, não dado de cliente), os gatilhos e as
--      funções delas (rx_termos_v7_data a rx_termos_v12_data, rx_central_termos_v9 a rx_central_termos_v12 e a parte da
--      termos_v8 na rx_central_extra e na rx_central_conferir_nivel) e a cadeia da regra antiga (rx_termos_vigente_v7 a
--      rx_termos_vigente_v11). Nada se apaga dos aceites (aceites_documentos, cadastro.versao_termos) nem das datas de
--      troca guardadas em estado_workflows ('termos', 'v7_ligada_em' a 'v12_ligada_em'), que ficam como registro.
--      O ramo da termos_v7 que ainda está dentro da rx_central (sql/111) fica sem uso: ele só roda para a linha
--      termos_v7 da central_config, que sai aqui, e a função inteira não é copiada só por isso;
--   7) a rx_cadastro_cinco_anos apaga também o e-mail guardado em termos_avisos (a Política v30);
--   8) a rx_painel: a senha nova pela regra da clínica.
-- Quem usa: workflows 20 (contratação e conta), 25 (o aviso de 30 dias), 29 (painel: senha e Termos), 32 (conectar o
--   Asaas) e 04 (Central, sem os ramos das chaves).
-- Pode rodar de novo: CREATE TABLE IF NOT EXISTS, ON CONFLICT, CREATE OR REPLACE, DROP ... IF EXISTS e DELETE.
-- Publicação: a Action aplica este SQL (passo 2) antes de publicar o 25, o 29 e o 32 novos (passo 3).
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

-- As datas são as de cada documento; o que muda é o do topo dos Termos v12 ("O que mudou"), resumido para o e-mail.
INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-10-v6', '2026-10-20', '[]', ''),
  ('2026-10-v7', '2026-10-24', '[]', ''),
  ('2026-11-v8', '2026-11-01', '[]', ''),
  ('2026-11-v9', '2026-11-19', '[]', ''),
  ('2026-12-v10', '2026-12-02', jsonb_build_array(
     jsonb_build_object('titulo', '', 'texto', 'entram a BrasilAPI e o sslip.io entre os suboperadores (Anexo II, item 9);'),
     jsonb_build_object('titulo', '', 'texto', 'a linha do Sistema de Gestão do Cliente passa a citar o Reservio, na integração da agenda (Anexo II, item 9).')), ''),
  ('2026-12-v11', '2026-12-05', jsonb_build_array(
     jsonb_build_object('titulo', '', 'texto', 'sai a retomada de conversa: a assistente não manda mais mensagem para retomar uma conversa parada;'),
     jsonb_build_object('titulo', '', 'texto', 'depois de a equipe responder, a assistente fica em silêncio por 12, 24 ou 48 horas (padrão: 12 horas), sem como desativar;'),
     jsonb_build_object('titulo', '', 'texto', 'o Anexo I diz o que o Assistente Virtual responde;'),
     jsonb_build_object('titulo', '', 'texto', 'o suporte direto é pelo WhatsApp de atendimento da RXSync;'),
     jsonb_build_object('titulo', '', 'texto', 'a assistente virtual da RXSync pode falar com o responsável pela conta durante o contrato (cláusula 5.2.1).')),
   'Nada muda no seu plano, no valor nem na cobrança.'),
  ('2026-12-v12', '2026-12-06', jsonb_build_array(
     jsonb_build_object('titulo', 'Como se contrata (cláusula 1.1):', 'texto', 'a contratação se fecha com o nome de quem contrata, o e-mail e o WhatsApp da clínica, uma caixa de aceite única e a confirmação do e-mail por um código de uso único. CNPJ, CPF, endereço e dados de pagamento são informados depois, no painel, quando a clínica escolhe o plano.'),
     jsonb_build_object('titulo', 'O registro do aceite (cláusula 1.3):', 'texto', 'a RXSync guarda o nome, o e-mail e o WhatsApp informados, a data e a hora, o endereço IP, o navegador e a versão aceita; não guarda mais a razão social, o CNPJ nem o CPF de quem aceitou.'),
     jsonb_build_object('titulo', 'Teste grátis (cláusula 4.13):', 'texto', 'é um por número de WhatsApp, e não mais por CNPJ ou CPF.'),
     jsonb_build_object('titulo', 'Entrar no painel (Definições, Anexo I e Anexo II, item 7):', 'texto', 'além do e-mail, da senha e do código, o painel também abre só com um código de uso único enviado ao seu e-mail; a conta criada pela página de contratação não tem senha. Por isso, cuide do acesso ao e-mail da conta como cuida da senha.'),
     jsonb_build_object('titulo', 'A clínica, o representante e o plano (topo e cláusulas 1.2, 1.6, 4.5, 4.9, 4.11 e 7.8):', 'texto', 'a conta criada pela página de contratação começa no teste grátis; o plano, a modalidade e a forma de pagamento são escolhidos no painel, depois do Go-live; a confirmação por e-mail traz a data do aceite e o link da versão aceita.'),
     jsonb_build_object('titulo', 'Implantação Completa (cláusulas 4.5 e 4.11):', 'texto', 'é contratada ao escolher o plano no painel, depois do Go-live, inclui a revisão e o ajuste do que a clínica já configurou e é cobrada junto com a primeira mensalidade.'),
     jsonb_build_object('titulo', 'BrasilAPI (Anexo II, item 9):', 'texto', 'a busca do endereço pelo CEP e da razão social pelo CNPJ passa a ser feita no painel, quando a clínica escolhe o plano, e não mais na página de contratação.')),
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
  vale_em       date,                                         -- a data escrita no e-mail; a versão vale para a clínica no dia seguinte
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
COMMENT ON COLUMN termos_avisos.email IS 'O e-mail cadastrado para onde o aviso foi (cadastro.email na hora do envio; vazio na clínica sem e-mail válido). Sai nos 5 anos, com o do cadastro (rx_cadastro_cinco_anos).';
COMMENT ON COLUMN termos_avisos.versao_antes IS 'A última versão que a clínica tinha aceitado quando o aviso saiu (vazia se nenhuma registrada).';
COMMENT ON COLUMN termos_avisos.reservado_em IS 'Quando a rodada do workflow 25 pegou este envio; outra rodada só tenta de novo 30 minutos depois. Vazio depois do envio.';
COMMENT ON COLUMN termos_avisos.tentativas IS 'Quantas vezes o envio foi tentado (com e sem sucesso).';
COMMENT ON COLUMN termos_avisos.ultimo_erro IS 'O motivo da última falha (até 300 letras, sem o conteúdo do e-mail) ou "sem e-mail válido no cadastro" (o aviso ao Jean já saiu).';
COMMENT ON COLUMN termos_avisos.enviado_em IS 'Quando o Resend aceitou o envio (ou o dia do aviso mandado à mão). Vazio: a clínica ainda não foi avisada e segue na versão anterior.';
COMMENT ON COLUMN termos_avisos.vale_em IS 'A data escrita no e-mail (o dia do envio mais 30): a versão passa a valer para a clínica no dia seguinte (cláusulas 20.3 e 20.4).';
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

-- Clínica com conta, para o aviso de 30 dias: uma versão dos Termos aceita, fora das clínicas internas (interna = SIM)
-- e numa situação de contrato (Q-TSC-2, respondida pelo Jean em 06/12/2026): Ativo, Em teste, Atrasado, Suspenso,
-- Congelado, Aceite registrado, Pago, Aguardando dados e Em implantação. Ficam de fora "Teste encerrado" (testou, não
-- contratou e o contrato terminou), "Dados apagados", "Excluir agora", "Cancelado" e qualquer situação fora da lista. Quem volta (reativada) entra de novo na hora.
-- O e-mail é conferido à parte (rx_termos_email_valido): a clínica com conta sem e-mail válido vira um aviso ao Jean.
CREATE OR REPLACE FUNCTION rx_termos_email_valido(p_email text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT lower(btrim(COALESCE(p_email, ''))) ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$';
$$;
COMMENT ON FUNCTION rx_termos_email_valido(text) IS 'O e-mail serve para o aviso de 30 dias dos Termos? (sql/142, DEC-290).';
CREATE OR REPLACE FUNCTION rx_termos_com_conta(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT btrim(COALESCE(c.cliente_id, '')) <> ''
     AND COALESCE(btrim(c.interna), '') <> 'SIM'
     AND btrim(COALESCE(c.status, '')) IN ('Ativo', 'Em teste', 'Atrasado', 'Suspenso', 'Congelado',
                                           'Aceite registrado', 'Pago', 'Aguardando dados', 'Em implantação')
     AND rx_termos_ultima_aceita(c.cliente_id) IS NOT NULL;
$$;
COMMENT ON FUNCTION rx_termos_com_conta(cadastro) IS 'Clínica com conta para o aviso de 30 dias dos Termos (sql/142, DEC-290, Q-TSC-2): uma versão aceita, não interna e numa situação de contrato (Ativo, Em teste, Atrasado, Suspenso, Congelado, Aceite registrado, Pago, Aguardando dados, Em implantação; Teste encerrado fica de fora). O e-mail é conferido à parte.';

-- A regra de uma clínica, no formato da rx_termos_vigente. A versão publicada mais nova vale para ela se ela aceitou, ou
-- depois do vale_em do aviso dela (o dia do envio mais 30: a partir do dia seguinte, como no e-mail, "continuar usando
-- depois de [DATA]", e a recusa sem custo "até essa data"). Sem aviso, ou até o dia, ela segue na que aceitou.
-- "aceitas" (a senha nova do painel, o 29, e o conectar do Asaas, o 32): só a mais nova, se já vale para ela ou se ela
-- nunca aceitou nenhuma (contrato novo); senão, a que ela aceitou por último e as mais novas publicadas (a página antiga
-- aberta ainda passa durante os 30 dias dela).
CREATE OR REPLACE FUNCTION rx_termos_vigente_clinica(p_cliente text, p_hoje date DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_hoje date := COALESCE(p_hoje, (now() AT TIME ZONE 'America/Sao_Paulo')::date); a termos_versoes; av termos_avisos;
  v_ult text := rx_termos_ultima_aceita(COALESCE(p_cliente, '')); v_desde jsonb; v_outras jsonb; v_valendo boolean;
BEGIN
  a := rx_termos_atual(v_hoje);
  SELECT COALESCE(jsonb_agg(versao ORDER BY publicada_em, rx_termos_num(versao)), '[]'::jsonb) INTO v_desde FROM termos_versoes
   WHERE publicada_em <= v_hoje AND rx_termos_num(versao) >= COALESCE(rx_termos_num(v_ult), 0);
  SELECT COALESCE(jsonb_agg(versao ORDER BY publicada_em, rx_termos_num(versao)), '[]'::jsonb) INTO v_outras FROM termos_versoes WHERE versao <> a.versao;
  SELECT * INTO av FROM termos_avisos WHERE cliente_id = COALESCE(p_cliente, '') AND versao = a.versao AND enviado_em IS NOT NULL;
  v_valendo := rx_termos_aceitou(COALESCE(p_cliente, ''), a.versao) OR (av.vale_em IS NOT NULL AND v_hoje > av.vale_em);
  RETURN jsonb_build_object('versao', a.versao, 'publicada_em', a.publicada_em,
    'aceitas', CASE WHEN v_valendo OR v_ult IS NULL THEN jsonb_build_array(a.versao) ELSE v_desde END,
    'aceitas_contrato', jsonb_build_array(a.versao), 'recusadas_contrato', v_outras, 'novas', '[]'::jsonb,
    'clientes_desde', to_char(av.vale_em, 'YYYY-MM-DD'), 'clientes_desde_texto', rx_termos_data_texto(av.vale_em),
    'aviso_em', av.enviado_em, 'valendo', v_valendo, 'troca', true, 'troca_em', av.enviado_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente_clinica(text, date) IS 'Os Termos de uma clínica (sql/142, DEC-290), no formato da rx_termos_vigente: a versão publicada mais nova vale se ela aceitou ou depois do vale_em do aviso dela (envio + 30 dias; a partir do dia seguinte); antes, ela segue na que aceitou. "aceitas": as que a senha nova do painel (29) e o conectar do Asaas (32) aceitam para ela.';

-- A regra geral, sem chave e no mesmo formato de antes: a contratação nova aceita só a versão publicada mais nova, e as
-- outras são recusadas (a página antiga pede para recarregar). Quem já é cliente segue a rx_termos_vigente_clinica.
CREATE OR REPLACE FUNCTION rx_termos_vigente() RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; a termos_versoes; v_outras jsonb;
BEGIN
  a := rx_termos_atual(v_hoje);
  SELECT COALESCE(jsonb_agg(versao ORDER BY publicada_em, rx_termos_num(versao)), '[]'::jsonb) INTO v_outras FROM termos_versoes WHERE versao <> a.versao;
  RETURN jsonb_build_object('versao', a.versao, 'publicada_em', a.publicada_em,
    'aceitas', jsonb_build_array(a.versao),
    'aceitas_contrato', jsonb_build_array(a.versao), 'recusadas_contrato', v_outras, 'novas', '[]'::jsonb,
    'clientes_desde', NULL, 'clientes_desde_texto', NULL, 'troca', true, 'troca_em', a.publicada_em);
END $$;
COMMENT ON FUNCTION rx_termos_vigente() IS 'Termos vigentes (sql/142, DEC-290, sem chave): a versão publicada mais nova (termos_versoes) vale na contratação nova; as outras são recusadas. Quem já é cliente: rx_termos_vigente_clinica (a data, a faixa, o tácito e as versões aceitas na senha e no Asaas).';

-- A faixa "Termos atualizados" do painel e o aceite tácito, pela regra da clínica. Aceitou a mais nova: nada pendente.
-- Passou o vale_em dela: grava o aceite tácito (uso_apos_vigencia, cláusula 20.4), a partir do dia seguinte. Antes:
-- pendente, com a data do aviso (sem aviso ainda, sem data: a faixa diz que a versão nova está disponível para aceite)
-- e o aceite antecipado.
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
  IF (v->>'clientes_desde') IS NOT NULL AND (now() AT TIME ZONE 'America/Sao_Paulo')::date > (v->>'clientes_desde')::date THEN
    INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
    VALUES (p_cliente, 'termos', v_versao, 'uso_apos_vigencia', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 300));
    PERFORM rx_painel_registrar('termos_aceite_tacito', jsonb_build_object('versao', v_versao), NULL, p_cliente, left(COALESCE(p_ip, ''), 80), p_nav);
    RETURN jsonb_build_object('pendente', false, 'versao', v_versao, 'tacito', true) || v_prim;
  END IF;
  RETURN jsonb_build_object('pendente', true, 'versao', v_versao, 'link', 'https://rxsync.com.br/termos/' || v_versao || '.html',
    'clientes_desde_texto', v->>'clientes_desde_texto') || v_prim;
END $function$;
COMMENT ON FUNCTION rx_painel_termos(text, text, text) IS 'A faixa "Termos atualizados" do painel (sql/142, DEC-290): pela regra da clínica (rx_termos_vigente_clinica); grava o aceite tácito depois do vale_em do aviso dela. Quem usa: rx_painel (termos_estado, workflow 29).';

-- ============================================================ 4) o envio (workflow 25, de hora em hora)
-- Das 8h às 20h (Brasília), uma rodada por vez (a trava pg_try_advisory_xact_lock: a segunda rodada ao mesmo tempo sai
-- vazia). Primeiro, a clínica com conta sem e-mail válido: uma linha sem envio e um aviso ao Jean, uma vez por versão,
-- só com o código da clínica e o motivo (quando o e-mail for corrigido, ela entra no envio normal). Depois, até p_limite
-- clínicas com conta, com e-mail, que ainda não aceitaram a versão mais nova nem foram avisadas dela: devolve o e-mail
-- de cada uma, com a data em que a versão passa a valer para ela (o dia de hoje mais 30, nunca antes da publicação mais
-- 30), que o workflow 25 usa na chave de idempotência do Resend (a mesma em toda nova tentativa do dia). A reserva segura a clínica por 30 minutos: só a linha
-- que de fato mudou volta. Um aviso por clínica e por versão; o que passar do limite vai na rodada seguinte.
DROP FUNCTION IF EXISTS rx_termos_avisos_reservar(integer, timestamptz);
CREATE OR REPLACE FUNCTION rx_termos_avisos_reservar(p_limite integer DEFAULT 40, p_agora timestamptz DEFAULT now())
 RETURNS TABLE (cliente_id text, versao text, para text, assunto text, html text, vale_em text, tentativa integer, aviso_equipe text)
 LANGUAGE plpgsql
AS $function$
#variable_conflict use_column
DECLARE
  v_local timestamp := p_agora AT TIME ZONE 'America/Sao_Paulo'; v_hoje date := v_local::date; a termos_versoes; c cadastro;
  v_vale date; v_antes text; v_corpo text; v_lista text; v_extra text; e jsonb; x termos_versoes; v_tent integer;
BEGIN
  IF extract(hour FROM v_local) < 8 OR extract(hour FROM v_local) >= 20 THEN RETURN; END IF;
  IF NOT pg_try_advisory_xact_lock(hashtext('rx_termos_avisos_reservar')) THEN RETURN; END IF;
  a := rx_termos_atual(v_hoje);
  IF a.versao IS NULL THEN RETURN; END IF;
  v_vale := GREATEST(v_hoje, a.publicada_em) + 30;
  -- Sem e-mail válido: o aviso ao Jean, uma vez por clínica e por versão.
  FOR c IN
    SELECT k.* FROM cadastro k
     WHERE rx_termos_com_conta(k) AND NOT rx_termos_email_valido(k.email) AND NOT rx_termos_aceitou(k.cliente_id, a.versao)
       AND NOT EXISTS (SELECT 1 FROM termos_avisos t WHERE t.cliente_id = k.cliente_id AND t.versao = a.versao)
     ORDER BY k.row_number
  LOOP
    INSERT INTO termos_avisos AS t (cliente_id, versao, email, versao_antes, ultimo_erro)
    VALUES (c.cliente_id, a.versao, '', COALESCE(rx_termos_ultima_aceita(c.cliente_id), ''), 'sem e-mail válido no cadastro')
    ON CONFLICT ON CONSTRAINT termos_avisos_cliente_id_versao_key DO NOTHING;
    IF FOUND THEN
      cliente_id := c.cliente_id; versao := a.versao; para := ''; assunto := ''; html := ''; vale_em := ''; tentativa := 0;
      aviso_equipe := 'A clínica ' || c.cliente_id || ' não tem e-mail válido no cadastro: o aviso de 30 dias dos Termos ' || a.versao
        || ' não saiu. Ela segue na versão anterior; corrigido o e-mail, o aviso sai na rodada seguinte.';
      RETURN NEXT;
    END IF;
  END LOOP;
  FOR c IN
    SELECT k.* FROM cadastro k
     WHERE rx_termos_com_conta(k) AND rx_termos_email_valido(k.email) AND NOT rx_termos_aceitou(k.cliente_id, a.versao)
       AND NOT EXISTS (SELECT 1 FROM termos_avisos t WHERE t.cliente_id = k.cliente_id AND t.versao = a.versao
                        AND (t.enviado_em IS NOT NULL OR t.reservado_em > p_agora - interval '30 minutes'))
     ORDER BY k.row_number LIMIT GREATEST(COALESCE(p_limite, 40), 0)
  LOOP
    v_antes := COALESCE(rx_termos_ultima_aceita(c.cliente_id), '');
    INSERT INTO termos_avisos AS t (cliente_id, versao, email, versao_antes, reservado_em)
    VALUES (c.cliente_id, a.versao, lower(btrim(c.email)), v_antes, p_agora)
    ON CONFLICT ON CONSTRAINT termos_avisos_cliente_id_versao_key DO UPDATE
      SET reservado_em = EXCLUDED.reservado_em, email = EXCLUDED.email, versao_antes = EXCLUDED.versao_antes
      WHERE t.enviado_em IS NULL AND (t.reservado_em IS NULL OR t.reservado_em <= p_agora - interval '30 minutes')
    RETURNING t.tentativas INTO v_tent;
    IF NOT FOUND THEN CONTINUE; END IF;   -- outra rodada pegou ou o aviso já saiu: não devolve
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
      || '<p>Publicamos uma versão nova dos Termos de Uso da RXSync, a ' || rx_html(a.versao) || '. Ela passa a valer para a sua clínica depois de <strong>'
      || rx_termos_data_texto(v_vale) || '</strong> (30 dias depois deste aviso). Se preferir, você pode aceitar antes, pela faixa "Termos atualizados" do painel.</p>'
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
    tentativa := COALESCE(v_tent, 0) + 1; aviso_equipe := '';
    RETURN NEXT;
  END LOOP;
END $function$;
COMMENT ON FUNCTION rx_termos_avisos_reservar(integer, timestamptz) IS 'O aviso de 30 dias dos Termos (sql/142, DEC-290): uma rodada por vez (trava de transação); a clínica com conta sem e-mail válido vira um aviso ao Jean (uma vez por versão); até p_limite clínicas com conta ainda sem aviso da versão mais nova, das 8h às 20h, com o e-mail montado, a data (hoje + 30, que entra na chave de idempotência) e o número da tentativa; reserva por 30 minutos e só devolve a linha que mudou. Quem usa: workflow 25 ("Reservar avisos dos Termos").';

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
-- Só se o Jean confirmar que mandou à mão o e-mail de uma versão (a v12, em 06/12/2026), e só para as clínicas que de
-- fato receberam: registra esse dia como o aviso delas (p_clientes, os códigos das clínicas), com o vale_em no dia mais
-- 30, para quem tem conta, e-mail e ainda não aceitou a versão. Não muda aviso que já saiu. Uso, num SQL seguinte, só
-- para quem de fato recebeu o e-mail à mão: SELECT rx_termos_aviso_manual('2026-12-v12', '2026-12-06', ARRAY['CLI-…']);
DROP FUNCTION IF EXISTS rx_termos_aviso_manual(text, date);
CREATE OR REPLACE FUNCTION rx_termos_aviso_manual(p_versao text, p_dia date, p_clientes text[])
 RETURNS integer
 LANGUAGE plpgsql
AS $function$
DECLARE n integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM termos_versoes WHERE versao = p_versao AND publicada_em <= p_dia) THEN
    RAISE EXCEPTION 'Versão % não publicada até %', p_versao, p_dia;
  END IF;
  INSERT INTO termos_avisos AS t (cliente_id, versao, email, versao_antes, enviado_em, vale_em, origem)
  SELECT DISTINCT ON (c.cliente_id) c.cliente_id, p_versao, lower(btrim(c.email)), COALESCE(rx_termos_ultima_aceita(c.cliente_id), ''),
         (p_dia + time '12:00') AT TIME ZONE 'America/Sao_Paulo', p_dia + 30, 'manual'
    FROM cadastro c
   WHERE c.cliente_id = ANY(COALESCE(p_clientes, ARRAY[]::text[])) AND rx_termos_com_conta(c) AND rx_termos_email_valido(c.email)
     AND NOT rx_termos_aceitou(c.cliente_id, p_versao)
   ORDER BY c.cliente_id, c.row_number
  ON CONFLICT ON CONSTRAINT termos_avisos_cliente_id_versao_key DO UPDATE
    SET enviado_em = EXCLUDED.enviado_em, vale_em = EXCLUDED.vale_em, email = EXCLUDED.email, origem = 'manual', reservado_em = NULL, ultimo_erro = ''
    WHERE t.enviado_em IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $function$;
COMMENT ON FUNCTION rx_termos_aviso_manual(text, date, text[]) IS 'Registra um aviso de 30 dias dos Termos mandado à mão (sql/142, Q-TSC-1): só para as clínicas da lista, que de fato receberam o e-mail, e só se o Jean confirmar. Não muda aviso que já saiu.';

-- ============================================================ 5b) as datas de troca já gravadas viram avisos
-- Se a chave termos_v11 ou termos_v12 chegou a ser ligada (estado_workflows 'termos', 'v11_ligada_em' ou
-- 'v12_ligada_em'), o Jean mandou o e-mail à mão naquele dia (DEC-276, DEC-286): vira o aviso manual de cada clínica com
-- conta e e-mail que ainda não aceitou aquela versão, com enviado_em na data gravada e vale_em na data mais 30. Não
-- muda aviso que já existe. As datas ficam em estado_workflows, como registro. O aviso da v11 convertido fica só como
-- registro de que saiu: a v11 já não é a mais nova, e a clínica avisada dela passa direto à v12, na data do aviso da v12
-- dela (mais tarde do que o prometido, sem prejuízo para ela). O aviso da v12 convertido segue valendo.
INSERT INTO termos_avisos AS t (cliente_id, versao, email, versao_antes, enviado_em, vale_em, origem)
SELECT c.cliente_id, d.versao, lower(btrim(c.email)), COALESCE(rx_termos_ultima_aceita(c.cliente_id), ''),
       d.em, (d.em AT TIME ZONE 'America/Sao_Paulo')::date + 30, 'manual'
  FROM (SELECT v.versao, (w.valor->>'em')::timestamptz AS em
          FROM estado_workflows w
          JOIN (VALUES ('v11_ligada_em', '2026-12-v11'), ('v12_ligada_em', '2026-12-v12')) AS v(chave, versao)
            ON w.workflow = 'termos' AND w.chave = v.chave
         WHERE COALESCE(w.valor->>'em', '') <> '') d
  CROSS JOIN cadastro c
 WHERE rx_termos_com_conta(c) AND rx_termos_email_valido(c.email) AND NOT rx_termos_aceitou(c.cliente_id, d.versao)
ON CONFLICT ON CONSTRAINT termos_avisos_cliente_id_versao_key DO NOTHING;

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

-- ============================================================ 7) a anonimização dos 5 anos leva o e-mail do aviso
-- rx_cadastro_cinco_anos: o corpo de antes (sql/065) e, no fim, o e-mail guardado em termos_avisos sai junto com o do
-- cadastro (a Política v30: o cadastro e o aceite ficam 5 anos depois do fim do contrato). No "Dados apagados" o e-mail
-- do cadastro fica (é a prova do contrato e do aceite), e o do aviso também.
CREATE OR REPLACE FUNCTION public.rx_cadastro_cinco_anos()
 RETURNS integer
 LANGUAGE plpgsql
AS $function$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_ids text[]; v_set text; v_tem text; n int;
BEGIN
  SELECT string_agg(format('%I <> %L', k, ''), ' OR ') INTO v_tem FROM unnest(rx_cadastro_campos_pessoais()) k;
  EXECUTE 'SELECT array_agg(cliente_id) FROM cadastro c'
       || ' WHERE btrim(COALESCE(c.status, '''')) = ''Dados apagados'' AND COALESCE(btrim(c.interna), '''') <> ''SIM'''
       || ' AND btrim(COALESCE(c.cliente_id, '''')) <> '''''
       || ' AND rx_data_segura(btrim(c.expurgo_em)) - 15 <= $1 - interval ''5 years'''
       || ' AND (' || v_tem || ')'
    INTO v_ids USING v_hoje;
  IF v_ids IS NULL THEN RETURN 0; END IF;
  -- A prova do aceite fica (Termos 1.3): a cópia fixa, para quem ainda não tem (a mesma do sql/029).
  INSERT INTO aceites_registro (cliente_id, razao_social, cnpj, tipo_pessoa, representante_nome, representante_cpf, email, telefone,
                                endereco_faturamento, data_aceite, versao_termos, ip_aceite, aceite_dpa, aceite_termos, user_agent,
                                plano, valor_mensal, valor_setup, ciclo, forma_pagamento)
  SELECT DISTINCT ON (c.cliente_id) c.cliente_id, c.razao_social, c.cnpj, c._tipo_pessoa, c.representante_nome, c.representante_cpf, c.email, c.telefone,
         c.endereco_faturamento, c.data_aceite, c.versao_termos, c.ip_aceite, c.aceite_dpa, c._aceite_termos, c._user_agent,
         c.plano, c.valor_mensal, c.valor_setup, c._ciclo, c._forma_pagamento
    FROM cadastro c WHERE c.cliente_id = ANY(v_ids) AND btrim(COALESCE(c.data_aceite, '')) <> '' ORDER BY c.cliente_id, c.row_number
  ON CONFLICT (cliente_id) DO NOTHING;
  SELECT string_agg(format('%I = %L', k, ''), ', ') INTO v_set FROM unnest(rx_cadastro_campos_pessoais()) k;
  EXECUTE 'UPDATE cadastro SET ' || v_set || ' WHERE cliente_id = ANY($1)' USING v_ids;
  GET DIAGNOSTICS n = ROW_COUNT;
  -- sql/142 (DEC-290): o e-mail guardado no aviso de 30 dias dos Termos sai junto com o do cadastro.
  UPDATE termos_avisos SET email = '' WHERE cliente_id = ANY(v_ids) AND email <> '';
  RETURN n;
END $function$;

-- ============================================================ 8) a senha nova do painel pela regra da clínica
-- rx_painel: o corpo de antes (sql/136), só com a troca da rx_termos_vigente() pela rx_termos_vigente_clinica(cliente)
-- no bloco da senha nova (as versões que a clínica pode aceitar ali são as dela).
CREATE OR REPLACE FUNCTION public.rx_painel(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE d jsonb := COALESCE(p_dados, '{}'); r jsonb; u painel_usuarios; ap painel_aparelhos; s painel_sessoes; v_sessao text; v_lembr text;
        v_tipo text := split_part(COALESCE(p_nav, ''), ' · ', 1); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_equipe boolean;
BEGIN
  -- sql/136 (DEC-280): o mínimo do cadastro progressivo; a rx_conta_minimo confere a sessão e o papel.
  IF p_acao = 'conta_minimo' THEN RETURN rx_conta_minimo(p_sessao, p_dados, p_ip, p_nav); END IF;
  IF p_acao = 'entrar_codigo' THEN
    r := rx_painel_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint;
    v_sessao := rx_painel_abrir_sessao(u.id, 'codigo', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
      'email_aviso', rx_painel_email(u.email, 'Novo acesso ao painel — ' || rx_painel_nome(u.cliente_id),
        '<p>Houve uma entrada no painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> com o código mandado a este e-mail, em ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho'))
        || ' (IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?')) || ').</p><p>Se não foi você, responda este e-mail.</p>'));

  ELSIF p_acao = 'senha_nova' THEN
    IF length(COALESCE(d->>'senha', '')) < 10 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 10 caracteres.'));
    END IF;
    -- Termos: aceitos na primeira senha (e por quem ainda não aceitou). Conferido antes de gastar o código.
    -- sql/050: vale a versão vigente ou a anterior que a página ainda mostra (rx_termos_vigente_clinica(u.cliente_id)->'aceitas'; sql/142: a regra da clínica); grava a que veio.
    SELECT p.* INTO u FROM painel_desafios z JOIN painel_usuarios p ON p.id = z.usuario_id WHERE z.hash = rx_central_sha(COALESCE(d->>'desafio', '')) AND z.finalidade = 'senha';
    -- sql/051: a pessoa da equipe, na primeira senha, marca que leu os Termos (fica no painel_registro, não em
    -- aceites_documentos: quem contrata é a clínica, pelo dono).
    -- sql/059 (N-05): no fim do contrato (só baixar e sair), a senha não pede os Termos.
    IF u.id IS NOT NULL AND NOT rx_painel_so_baixar(u.cliente_id) AND ((u.papel = 'equipe' AND u.senha_hash IS NULL) OR (u.papel <> 'equipe' AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao IN (SELECT jsonb_array_elements_text(rx_termos_vigente_clinica(u.cliente_id)->'aceitas')))))
       AND (COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR NOT (rx_termos_vigente_clinica(u.cliente_id)->'aceitas') ? COALESCE(d->>'versao_termos', '')) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'termos', true, 'mensagem', 'Para criar a senha, marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente_clinica(u.cliente_id)->>'versao') || ').'));
    END IF;
    r := rx_painel_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint FOR UPDATE;
    v_primeira := u.senha_hash IS NULL;
    v_equipe := u.papel = 'equipe';   -- sql/051
    UPDATE painel_usuarios SET senha_hash = crypt(d->>'senha', gen_salt('bf', 10)), senha_em = now() WHERE id = u.id;
    -- sql/050: grava a versão que a pessoa aceitou na tela (a vigente ou a anterior), se ainda não estiver gravada.
    IF v_equipe AND v_primeira THEN
      PERFORM rx_painel_registrar('termos_ciente', jsonb_build_object('versao', d->>'versao_termos'), u.id, u.cliente_id, v_ip, p_nav);   -- sql/051
    ELSIF NOT v_equipe AND COALESCE((d->>'aceite_termos')::boolean, false) AND (rx_termos_vigente_clinica(u.cliente_id)->'aceitas') ? COALESCE(d->>'versao_termos', '')
       AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (u.cliente_id, 'termos', d->>'versao_termos', 'painel_senha', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
    END IF;
    -- A senha nova encerra as outras sessões e lembranças da pessoa; a primeira senha troca o token do painel (o link
    -- antigo para na hora; os workflows 10, 13 e 26 leem o token novo do banco).
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND encerrada_em IS NULL;
    UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND desativado_em IS NULL;
    IF v_primeira AND NOT v_equipe AND NOT rx_painel_so_baixar(u.cliente_id) THEN   -- sql/051: só a primeira senha do dono troca o token; sql/059: nunca no fim do contrato
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', u.cliente_id, 'token_autoedicao', rx_token_28()));
    END IF;
    PERFORM rx_painel_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', u.id, u.cliente_id, v_ip, p_nav);
    v_sessao := rx_painel_abrir_sessao(u.id, 'senha_nova', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'primeira', v_primeira, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
      'email_aviso', rx_painel_email(u.email, CASE WHEN v_primeira THEN 'Senha do painel criada — ' ELSE 'Senha do painel trocada — ' END || rx_painel_nome(u.cliente_id),
        '<p>A senha do painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> foi ' || CASE WHEN v_primeira THEN 'criada' ELSE 'trocada' END
        || '. A partir de agora, entre em <a href="https://rxsync.com.br/painel/">rxsync.com.br/painel/</a> com este e-mail e a senha (ou só com o código mandado a este e-mail)'
        || CASE WHEN v_primeira THEN '' ELSE '; os outros aparelhos saíram do painel' END || '.</p>'
        || '<p>Se não foi você, responda este e-mail.</p>'),
      'aviso_equipe', CASE WHEN v_primeira AND v_equipe THEN '👥 Painel: uma pessoa da equipe de ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.'
                       WHEN v_primeira THEN '🔐 Painel: ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.' END);

  ELSIF p_acao = 'retomar' THEN
    -- Aparelho lembrado. Folga de rede: enquanto a lembrança nova nunca foi usada, a anterior vale por 24 horas, do mesmo
    -- tipo de aparelho, e devolve a MESMA nova. Fora disso, a anterior é cópia: desativa e avisa.
    r := rx_painel_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF COALESCE(d->>'lembranca', '') !~ '^[0-9a-f]{64}$' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true)); END IF;
    SELECT * INTO ap FROM painel_aparelhos WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
    IF FOUND THEN
      v_lembr := rx_central_sorteio(32);
      UPDATE painel_aparelhos SET anterior_hash = atual_hash, anterior_ate = now() + interval '24 hours', atual_hash = rx_central_sha(v_lembr), atual_pendente = v_lembr
       WHERE id = ap.id;
    ELSE
      SELECT * INTO ap FROM painel_aparelhos WHERE anterior_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL FOR UPDATE;
      IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre de novo com o seu e-mail.')); END IF;
      IF ap.atual_pendente IS NULL OR ap.anterior_ate <= now() OR ap.tipo_aparelho <> v_tipo THEN
        UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'copia' WHERE id = ap.id;
        SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
        PERFORM rx_painel_registrar('aparelho_copia', jsonb_build_object('aparelho', ap.id), u.id, u.cliente_id, v_ip, p_nav);
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Por segurança, entre de novo com o seu e-mail.'),
          'email_aviso', rx_painel_email(u.email, 'Acesso bloqueado num aparelho — ' || rx_painel_nome(u.cliente_id),
            '<p>Um aparelho tentou entrar no painel com uma lembrança antiga (' || rx_html(COALESCE(NULLIF(p_nav, ''), '?')) || ', IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?'))
            || '). Por segurança, o "Lembrar este aparelho" foi desligado nele: entre de novo com o seu e-mail.</p><p>Se não foi você, responda este e-mail.</p>'));
      END IF;
      v_lembr := ap.atual_pendente;   -- a mesma nova (a página não recebeu a resposta anterior)
    END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
    IF u.desativado_em IS NOT NULL OR NOT rx_painel_aberto(u.cliente_id) THEN   -- sql/136: sem exigir senha (a entrada só com o código, DEC-270)
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'O painel desta conta está fechado.'));
    END IF;
    IF ap.vence_em <= now() OR ap.ultimo_uso_em <= now() - interval '30 days' OR rx_painel_conta_presa(u.id) THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'vencido' WHERE id = ap.id;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre de novo com o seu e-mail (o aparelho lembrado venceu).'));
    END IF;
    UPDATE painel_aparelhos SET ultimo_uso_em = now(), ultimo_ip = v_ip WHERE id = ap.id;
    v_sessao := rx_painel_abrir_sessao(u.id, 'lembranca', ap.id, v_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)));   -- sql/059

  ELSIF p_acao = 'lembranca_usada' THEN
    -- A página guardou a lembrança nova: daí em diante a anterior não vale mais (fim da folga).
    UPDATE painel_aparelhos SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  -- sql/050: Termos novos para quem já é cliente (DEC-107, DEC-113). Só com a sessão do painel.
  ELSIF p_acao = 'termos_estado' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);   -- aqui, o cliente da sessão
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    -- sql/059 (N-05, DEC-131): contrato ou teste encerrado: o painel só baixa os dados e sai (nada de Termos).
    IF rx_painel_so_baixar(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'so_baixar', true, 'papel', u.papel,
        'mensagem', 'O contrato terminou. Até os dados serem apagados (15 dias depois do fim), o painel só baixa a agenda e os pacientes, em Conta › Baixar meus dados.'));
    END IF;
    -- sql/051: a equipe não aceita os Termos pela clínica (nem o aceite tácito): para ela, nada pendente. O papel vai
    -- junto, para o painel esconder o que é só do dono.
    IF u.papel = 'equipe' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'versao', rx_termos_vigente()->>'versao', 'papel', 'equipe'));
    END IF;
    r := rx_painel_termos(v_sessao, v_ip, p_nav);
    IF r IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    RETURN jsonb_build_object('resposta', r || jsonb_build_object('ok', true, 'papel', 'dono'));

  ELSIF p_acao = 'termos_aceitar' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);   -- aqui, o cliente da sessão
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF rx_painel_so_baixar(v_sessao) THEN   -- sql/059
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    IF u.papel = 'equipe' THEN   -- sql/051: só o dono aceita os Termos pela clínica
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta aceita os Termos pela clínica.'));
    END IF;
    IF COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR COALESCE(d->>'versao_termos', '') <> (rx_termos_vigente()->>'versao') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente()->>'versao') || ').'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = v_sessao AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (v_sessao, 'termos', d->>'versao_termos', 'painel_nova_versao', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
      PERFORM rx_painel_registrar('termos_aceitos', jsonb_build_object('versao', d->>'versao_termos'), u.id, v_sessao, v_ip, p_nav);   -- sql/051: a pessoa
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pendente', false, 'versao', d->>'versao_termos'));

  -- sql/051: só com a sessão do dono: equipe (DEC-115), pedido de exclusão da conta (DEC-114) e "Baixar meus dados".
  ELSIF p_acao IN ('equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar') THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF u.id IS NULL OR (u.papel <> 'dono' AND rx_painel_acao_nivel(p_acao) <> 'todos') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
    END IF;
    -- sql/059 (N-05): no fim do contrato, só o "Baixar meus dados".
    IF rx_painel_so_baixar(v_sessao) AND p_acao <> 'dados_exportar' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    IF p_acao = 'equipe_listar' THEN RETURN jsonb_build_object('resposta', rx_painel_equipe_listar(u)); END IF;
    IF p_acao = 'equipe_convidar' THEN RETURN rx_painel_equipe_convidar(u, d->>'email', v_ip, p_nav); END IF;
    IF p_acao = 'equipe_remover' THEN
      RETURN rx_painel_equipe_remover(u, CASE WHEN COALESCE(d->>'pessoa', '') ~ '^\d{1,18}$' THEN (d->>'pessoa')::bigint END, v_ip, p_nav);
    END IF;
    IF p_acao = 'conta_exclusao_pedir' THEN RETURN rx_conta_exclusao_pedir(u, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', rx_painel_dados_exportar(u, d->>'parte', CASE WHEN COALESCE(d->>'pagina', '') ~ '^\d{1,4}$' THEN (d->>'pagina')::int ELSE 0 END, v_ip, p_nav));

  -- sql/051: o link de exclusão da conta (sem sessão; vem do e-mail). Link que não existe conta como tentativa errada do IP.
  ELSIF p_acao IN ('conta_exclusao_ver', 'conta_exclusao_confirmar') THEN
    r := rx_painel_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF (rx_conta_exclusao_achar(d->>'link')).id IS NULL THEN
      PERFORM rx_painel_errou('exclusao_link', NULL, v_ip, p_nav);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale. Peça outro no painel: Conta › Plano e pagamento.'));
    END IF;
    IF p_acao = 'conta_exclusao_ver' THEN RETURN rx_conta_exclusao_ver(d->>'link'); END IF;
    RETURN rx_conta_exclusao_confirmar(d->>'link', v_ip, p_nav, COALESCE(d->>'_ua', p_nav));

  -- sql/060 (#183, N-11, DEC-136): "Pausar a assistente" pelo painel, para o dono e a equipe (Termos, Anexo I, item 1).
  -- sql/060 (#184, N-14, DEC-136): Conta › Acessos recentes, só o dono, sem o IP.
  ELSIF p_acao = 'acessos_recentes' THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF u.papel <> 'dono' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'acessos', rx_painel_acessos(v_sessao, false)));

  ELSIF p_acao IN ('assistente_estado', 'assistente_pausar', 'assistente_retomar') THEN
    v_sessao := rx_painel_sessao_cliente(p_sessao);
    IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
    u := rx_painel_pessoa(p_sessao);
    IF rx_painel_so_baixar(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'so_baixar', true, 'mensagem', 'O contrato terminou: o painel só baixa os dados.'));
    END IF;
    RETURN rx_painel_pausa(p_acao, u, v_ip, p_nav);

  ELSIF p_acao = 'sair' THEN
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE token_hash = rx_central_sha(COALESCE(p_sessao, '')) AND encerrada_em IS NULL RETURNING * INTO s;
    IF COALESCE((d->>'esquecer')::boolean, false) AND COALESCE(d->>'lembranca', '') <> '' THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'sair' WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL;
    END IF;
    IF s.id IS NOT NULL THEN PERFORM rx_painel_registrar('saida', '{}', s.usuario_id, s.cliente_id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'));
END $function$;
