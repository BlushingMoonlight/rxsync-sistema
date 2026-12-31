-- RXSync: pacote final do painel (DEC-114, DEC-115 e DEC-116): exclusão da conta com confirmação por e-mail, "Baixar
-- meus dados", a equipe no painel (o que só o dono faz, conferido no banco) e a consulta importada ligada à reserva.
-- O que é:
--   1) exclusão da conta (DEC-114): o dono pede no painel; o banco manda um link (24 horas, uma vez só) para o e-mail de
--      entrada do dono. Abrir o link só mostra o que vai acontecer; confirmar é outro pedido (POST). Na confirmação:
--      mensal no ar = cancelar_em daqui a 30 dias (o 31 encerra e apaga os dados 15 dias depois, como já fazia);
--      anual = pedido para a equipe (cláusula 18.4); contratado sem go-live = encerra hoje (o 31 cancela a assinatura
--      no Asaas pela fila em até 15 minutos e conclui na rodada das 8h10); teste grátis = encerra hoje (o 25 apaga os
--      dados 15 dias depois); clínica interna (DEC-020) = só registra, "simulado". Limites: 3 pedidos por clínica e 3 por
--      e-mail em 24 horas, 10 por IP em 1 hora; um pedido novo anula o anterior. A prova do pedido (conta_exclusoes,
--      sem o link) fica fora do rx_clinica_apagar e é apagada 5 anos depois do fim do contrato (rx_painel_limpar, 03);
--   2) "Baixar meus dados" (parte da #67): a agenda e os pacientes da clínica em páginas de 2.000 linhas (o CSV é
--      montado no aparelho). Só o dono. Fica no painel_registro;
--   3) equipe (DEC-115): o dono convida até 3 pessoas (papel equipe) pelo e-mail. O convite é a pessoa na lista, ainda
--      sem senha, por 7 dias: ela cria a senha pelo "Criar senha" do painel (código no e-mail, como o dono). O e-mail
--      continua único em todo o sistema (uma pessoa, uma clínica). O dono remove: as sessões e os aparelhos dela acabam;
--   4) o que só o dono faz, em TODOS os planos (sem conferir o plano, DEC-063): rx_painel_acao_nivel é a lista fechada
--      das ações dos workflows 24, 12, 23, 29 e 32 ("todos" ou "dono"; ação fora da lista = só o dono). No "salvar", a
--      equipe não muda os campos de rx_painel_campos_so_dono (Conta › Contato e responsável técnico e Conta ›
--      Assistente de gestão): trocar o e-mail do cadastro ou o dono_whatsapp daria a conta a ela. Quem decide é
--      rx_painel_pode, chamada pelos workflows antes da ação, e rx_painel_cadastro_gravar recusa de novo na gravação;
--   5) registro (ajuste 3 do Jean): rx_painel_acao grava a pessoa (usuario_id) e o papel dela (dono ou equipe) em cada
--      ação. Pelo link antigo, o papel é dono (o link só vale antes da primeira senha do dono, e só o dono convida);
--   6) Reservio (DEC-116, ponto em aberto da DEC-093): quando o 12 deixa de criar uma consulta do Reservio porque a
--      RXSync já tem uma com o mesmo início e o mesmo telefone (DDD + 8), rx_agenda_ligar_reserva grava nela o código da
--      reserva (só se ainda estiver vazio). Daí em diante, cancelar ou remarcar no Reservio acompanha.
-- Quem usa: workflow 29 (rx_painel e rx_painel_preparar: equipe, exclusão, exportar), 24 (rx_painel_pode,
--   rx_painel_papel, rx_painel_cadastro_gravar), 12, 23 e 32 (rx_painel_pode), 24, 12, 23 e 32 (rx_painel_acao), 12
--   (rx_agenda_ligar_reserva), 03 (rx_painel_limpar).
-- Pode rodar de novo sem problema: CREATE TABLE/INDEX IF NOT EXISTS, ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE
--   FUNCTION; não apaga nem muda dado que já existe.
-- Funções copiadas (só os trechos marcados "sql/051" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_painel (sql/050), rx_painel_preparar (sql/042), rx_painel_limpar (sql/042), rx_painel_acao (sql/045).
SET client_min_messages = warning;

-- ============================================================ 1) tabelas

-- Pedidos de exclusão da conta (DEC-114). O link não é guardado, só o SHA-256. A linha é a prova do pedido: fica depois
-- de os dados da clínica serem apagados e sai 5 anos depois do fim do contrato (rx_painel_limpar).
CREATE TABLE IF NOT EXISTS conta_exclusoes (
  id             bigserial   PRIMARY KEY,                 -- número do pedido
  cliente_id     text        NOT NULL,                    -- a clínica
  usuario_id     bigint      NOT NULL,                    -- quem pediu (o dono, painel_usuarios)
  email          text        NOT NULL,                    -- para onde foi o link (o e-mail de entrada do dono)
  link_hash      text        NOT NULL UNIQUE,             -- SHA-256 do link (o link não é guardado)
  pedido_em      timestamptz NOT NULL DEFAULT now(),      -- quando foi pedido
  pedido_ip      text        NOT NULL DEFAULT '',         -- IP do pedido
  pedido_nav     text        NOT NULL DEFAULT '',         -- aparelho e navegador do pedido, resumido
  expira_em      timestamptz NOT NULL,                    -- pedido_em + 24 horas
  visto_em       timestamptz,                             -- a primeira vez que o link foi aberto (abrir não confirma)
  anulado_em     timestamptz,                             -- anulado por um pedido novo
  confirmado_em  timestamptz,                             -- quando o link foi confirmado (uso único)
  confirmado_ip  text        NOT NULL DEFAULT '',         -- IP da confirmação
  confirmado_ua  text        NOT NULL DEFAULT '',         -- navegador inteiro da confirmação
  caso           text        NOT NULL DEFAULT '',         -- mensal, anual, sem_golive, teste ou interna (na confirmação)
  resultado      text        NOT NULL DEFAULT '',         -- cancelar_em, pedido_equipe, encerrado_agora, teste_encerrado ou interna_simulado
  fim_contrato   date,                                    -- o último dia do contrato (no anual, vazio até a equipe combinar)
  apagar_em      date                                     -- a partir de quando os dados são apagados (fim + 15 dias)
);
CREATE INDEX IF NOT EXISTS conta_exclusoes_cliente ON conta_exclusoes (cliente_id, pedido_em);
CREATE INDEX IF NOT EXISTS conta_exclusoes_email ON conta_exclusoes (email, pedido_em);
CREATE INDEX IF NOT EXISTS conta_exclusoes_ip ON conta_exclusoes (pedido_ip, pedido_em);
COMMENT ON TABLE conta_exclusoes IS 'Pedidos de exclusão da conta pelo painel (DEC-114): a prova do pedido e da confirmação; 5 anos depois do fim do contrato.';

-- Equipe (DEC-115): quem convidou a pessoa.
ALTER TABLE painel_usuarios ADD COLUMN IF NOT EXISTS convidado_por bigint;   -- o dono que convidou (vazio = o próprio dono)
COMMENT ON TABLE painel_usuarios IS 'Quem entra no painel (DEC-097, DEC-115): uma pessoa por e-mail, presa a uma clínica; papel dono (um por clínica) ou equipe (até 3, convidadas pelo dono).';
COMMENT ON COLUMN painel_usuarios.papel IS 'dono ou equipe (sql/051). A equipe não faz o que rx_painel_acao_nivel marca como "dono".';

-- ============================================================ 2) o que só o dono faz (DEC-115)

-- Lista FECHADA das ações do painel. O nome é o do registro: 24 e 29 como vêm; 12 = integracao_*; 23 = conexao_*;
-- 32 = asaas_*. Devolve 'todos' (dono e equipe) ou 'dono'. Ação fora da lista = 'dono'. O verificar.mjs confere que
-- toda ação dos Porteiros do 24, 12, 23, 29 (com sessão) e 32 está numa das duas listas. Vale para todos os planos.
CREATE OR REPLACE FUNCTION rx_painel_acao_nivel(p_acao text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_acao = ANY (ARRAY[
      -- 24: a conta (abrir e salvar; o salvar tem a trava dos campos), a agenda, os pacientes e os resultados
      'abrir', 'salvar', 'reenviar', 'indicadores',
      'agenda_listar', 'agenda_criar', 'agenda_editar', 'agenda_cancelar', 'agenda_excluir', 'agenda_excluir_cancelados',
      'agenda_documentos', 'agenda_documento_excluir', 'agenda_fila', 'agenda_avaliacoes', 'agenda_visto', 'agenda_pago',
      'agenda_pagamento_enviar', 'agenda_importar', 'agenda_importacoes', 'agenda_importacao_desfazer', 'agenda_grade_listar',
      'agenda_grade_salvar', 'agenda_feriados_ver', 'agenda_feriados_salvar', 'agenda_medicos_listar', 'agenda_medico_salvar',
      'agenda_medico_ativo', 'agenda_tipo_salvar', 'agenda_tipo_ativo', 'agenda_grade_medico_salvar', 'agenda_medico_funcao',
      'agenda_preconsulta_listar', 'agenda_pergunta_salvar', 'agenda_pergunta_ativo',
      'paciente_listar', 'paciente_ver', 'paciente_salvar', 'paciente_duplicados', 'paciente_juntar', 'paciente_excluir',
      'paciente_nao_contatar', 'paciente_importar', 'paciente_importacao_desfazer', 'paciente_importacoes',
      -- 12: integração da agenda (Reservio)
      'integracao_status', 'integracao_conectar', 'integracao_configurar', 'integracao_atualizar_opcoes',
      'integracao_sincronizar', 'integracao_desconectar',
      -- 23: situação do WhatsApp e o teste
      'conexao_status', 'conexao_testar', 'conexao_whatsapp',
      -- 32: situação do Asaas da clínica
      'asaas_situacao',
      -- 29: os Termos (a equipe só vê)
      'termos_estado'
    ]) THEN 'todos'
    WHEN p_acao = ANY (ARRAY[
      -- 24: Conta › Plano e pagamento e o link de conexão do WhatsApp
      'assinatura_ver', 'assinatura_trocar_plano', 'assinatura_cancelar', 'assinatura_desistir', 'assinatura_pedido',
      'assinatura_pagar_teste', 'conexao_pedir',
      -- 23: o código para conectar o WhatsApp
      'conexao_qr',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;

-- Campos da Conta que só o dono muda (ajuste 1 do Jean): Contato e responsável técnico e Assistente de gestão.
CREATE OR REPLACE FUNCTION rx_painel_campos_so_dono() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'email', 'E-mail da conta', 'telefone', 'Telefone do responsável', 'numero_reserva', 'Telefone da recepção',
    'resp_tecnico_nome', 'Responsável técnico', 'resp_tecnico_conselho', 'Registro no conselho',
    'assistente_dono_ativa', 'Assistente de gestão', 'dono_whatsapp', 'Números autorizados',
    'dono_pode_editar', 'O assistente pode fazer alterações', 'briefing_horario', 'Horário do resumo', 'briefing_dias', 'Dias do resumo');
$$;

-- Valor comparável de um campo (o mesmo valor escrito de outro jeito não conta como mudança).
CREATE OR REPLACE FUNCTION rx_painel_campo_norm(p_campo text, p_valor text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_campo = 'email' THEN lower(btrim(COALESCE(p_valor, '')))
    WHEN p_campo IN ('telefone', 'numero_reserva') THEN regexp_replace(COALESCE(p_valor, ''), '\D', '', 'g')
    WHEN p_campo = 'dono_whatsapp' THEN COALESCE((SELECT string_agg(DISTINCT n, ',' ORDER BY n) FROM (
           SELECT regexp_replace(x, '\D', '', 'g') AS n FROM regexp_split_to_table(COALESCE(p_valor, ''), '[,;/]') x) y WHERE n <> ''), '')
    WHEN p_campo IN ('assistente_dono_ativa', 'dono_pode_editar') THEN upper(btrim(COALESCE(p_valor, '')))
    ELSE btrim(COALESCE(p_valor, '')) END;
$$;

-- A pessoa da sessão (sem anotar uso; quem anota é rx_painel_sessao_cliente). NULL = sessão que não vale.
CREATE OR REPLACE FUNCTION rx_painel_pessoa(p_sessao text) RETURNS painel_usuarios LANGUAGE sql STABLE AS $$
  SELECT u.* FROM painel_sessoes s JOIN painel_usuarios u ON u.id = s.usuario_id
   WHERE COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' AND s.token_hash = rx_central_sha(p_sessao) AND s.encerrada_em IS NULL
     AND now() <= s.expira_em AND now() <= s.ultimo_uso_em + interval '2 hours' AND u.desativado_em IS NULL AND u.cliente_id = s.cliente_id
   LIMIT 1;
$$;

-- Papel de quem pede: 'dono' ou 'equipe' pela sessão; 'dono' pelo link antigo do painel (ele só vale antes da primeira
-- senha do dono, e só o dono convida); NULL = nenhum dos dois vale.
CREATE OR REPLACE FUNCTION rx_painel_papel(p_sessao text, p_token text) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE u painel_usuarios := rx_painel_pessoa(p_sessao);
BEGIN
  IF u.id IS NOT NULL THEN RETURN CASE WHEN u.papel = 'equipe' THEN 'equipe' ELSE 'dono' END; END IF;
  IF COALESCE(p_sessao, '') = '' AND COALESCE(btrim(p_token), '') ~ '^[A-Za-z0-9]{28}$'
     AND EXISTS (SELECT 1 FROM cadastro WHERE btrim(token_autoedicao) = btrim(p_token)) THEN RETURN 'dono'; END IF;
  RETURN NULL;
END $$;

-- Pode fazer? NULL = pode (ou quem pede não foi reconhecido: aí o workflow já recusa pela sessão ou pelo token).
-- Senão, a mensagem de recusa. Equipe: só as ações 'todos'; no "salvar", nenhum campo de rx_painel_campos_so_dono
-- com valor diferente do que está no cadastro.
CREATE OR REPLACE FUNCTION rx_painel_pode(p_sessao text, p_token text, p_acao text, p_dados jsonb) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE u painel_usuarios := rx_painel_pessoa(p_sessao); c jsonb; k text; v_mudou text[] := '{}'; d jsonb := COALESCE(p_dados, '{}');
BEGIN
  IF u.id IS NULL OR u.papel <> 'equipe' THEN RETURN NULL; END IF;
  IF rx_painel_acao_nivel(COALESCE(p_acao, '')) <> 'todos' THEN
    RETURN 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.';
  END IF;
  IF p_acao = 'salvar' AND jsonb_typeof(d) = 'object' THEN
    SELECT to_jsonb(x) INTO c FROM cadastro x WHERE x.cliente_id = u.cliente_id ORDER BY x.row_number LIMIT 1;
    FOR k IN SELECT jsonb_object_keys(rx_painel_campos_so_dono()) LOOP
      IF d ? k AND rx_painel_campo_norm(k, d->>k) IS DISTINCT FROM rx_painel_campo_norm(k, c->>k) THEN
        v_mudou := v_mudou || (rx_painel_campos_so_dono()->>k);
      END IF;
    END LOOP;
    IF cardinality(v_mudou) > 0 THEN
      RETURN 'Só o dono da conta pode mudar: ' || array_to_string(v_mudou, ', ') || '. Nada foi salvo.';
    END IF;
  END IF;
  RETURN NULL;
END $$;

-- Gravação do cadastro pelo painel (workflow 24: "Atualizar cadastro", "Gravar assinatura" e "Gravar pedido de
-- pagamento"). Confere de novo, no banco, quem pede (rx_painel_pode) e que a linha é da clínica da sessão; recusa = erro
-- (nada é gravado).
CREATE OR REPLACE FUNCTION rx_painel_cadastro_gravar(p_linha jsonb, p_sessao text, p_token text, p_acao text) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE u painel_usuarios := rx_painel_pessoa(p_sessao); v_msg text;
BEGIN
  IF u.id IS NOT NULL AND COALESCE(p_linha->>'cliente_id', '') <> u.cliente_id THEN
    RAISE EXCEPTION 'painel: a linha não é da clínica da sessão';
  END IF;
  v_msg := rx_painel_pode(p_sessao, p_token, p_acao, p_linha);
  IF v_msg IS NOT NULL THEN RAISE EXCEPTION 'painel: %', v_msg; END IF;
  -- A equipe nunca grava os campos do dono, nem iguais (o mesmo e-mail em maiúsculas, por exemplo).
  IF u.papel = 'equipe' THEN
    RETURN rx_tabela_atualizar('cadastro', 'cliente_id', p_linha - ARRAY(SELECT jsonb_object_keys(rx_painel_campos_so_dono())));
  END IF;
  RETURN rx_tabela_atualizar('cadastro', 'cliente_id', p_linha);
END $$;

-- ============================================================ 3) registro com a pessoa e o papel (copiada do sql/045)

-- rx_painel_acao copiada do sql/045. Mudança (sql/051): o papel de quem fez (dono ou equipe) entra no detalhe; pelo
-- link antigo, dono; pela assistente ou pela API, vazio (não é uma pessoa do painel).
-- Ação do painel no registro (12 meses). p_acao vem da lista fechada de cada workflow; p_via: sessao, link,
-- assistente ou api. A pessoa sai da sessão (quando há); com o link antigo, fica só a clínica. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_painel_acao(p_cliente text, p_sessao text, p_acao text, p_via text, p_ip text, p_nav text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_usuario bigint; v_papel text := ''; v_via text := CASE WHEN p_via IN ('sessao', 'link', 'assistente', 'api') THEN p_via ELSE 'link' END;
BEGIN
  IF COALESCE(btrim(p_cliente), '') = '' OR COALESCE(p_acao, '') !~ '^[a-z_]{1,40}$' THEN RETURN; END IF;
  IF COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN
    SELECT s.usuario_id, u.papel INTO v_usuario, v_papel FROM painel_sessoes s LEFT JOIN painel_usuarios u ON u.id = s.usuario_id
     WHERE s.token_hash = rx_central_sha(p_sessao) AND s.cliente_id = btrim(p_cliente);
  ELSIF v_via = 'link' THEN
    v_papel := 'dono';   -- sql/051: o link antigo só vale antes da primeira senha do dono
  END IF;
  PERFORM rx_painel_registrar('acao',
    jsonb_build_object('acao', p_acao, 'via', v_via, 'papel', COALESCE(v_papel, '')),   -- sql/051: papel
    v_usuario, btrim(p_cliente), p_ip, p_nav);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_painel_acao: %', SQLERRM;
END $$;

-- ============================================================ 4) equipe (DEC-115)

-- Situação de uma pessoa da equipe: ativa (tem senha), convite (sem senha, até 7 dias) ou convite_vencido.
CREATE OR REPLACE FUNCTION rx_painel_equipe_situacao(u painel_usuarios) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN u.senha_hash IS NOT NULL THEN 'ativa' WHEN u.criado_em > now() - interval '7 days' THEN 'convite' ELSE 'convite_vencido' END;
$$;

-- Lista da equipe (só o dono chama, pelo rx_painel). As removidas não aparecem.
CREATE OR REPLACE FUNCTION rx_painel_equipe_listar(p_dono painel_usuarios) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('ok', true, 'limite', 3, 'pessoas', COALESCE(jsonb_agg(jsonb_build_object(
      'id', u.id, 'email', u.email, 'papel', u.papel, 'situacao', CASE WHEN u.papel = 'dono' THEN 'ativa' ELSE rx_painel_equipe_situacao(u) END,
      'desde', to_char(u.criado_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY'),
      'convite_ate', CASE WHEN u.papel = 'equipe' AND u.senha_hash IS NULL THEN to_char((u.criado_em + interval '7 days') AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY') END,
      'ultimo_acesso', (SELECT to_char(max(s.ultimo_uso_em) AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY HH24:MI') FROM painel_sessoes s WHERE s.usuario_id = u.id))
    ORDER BY u.papel <> 'dono', u.criado_em), '[]'))
  FROM painel_usuarios u WHERE u.cliente_id = p_dono.cliente_id AND u.desativado_em IS NULL;
$$;

-- Convidar (só o dono): até 3 pessoas da equipe (ativas ou com convite no prazo) e 10 convites por dia por clínica. O
-- e-mail é único em todo o sistema: recusado se já entra no painel de outra clínica ou está no cadastro de outra.
-- Devolve {resposta, email_aviso} (o convite vai para o e-mail convidado; o 29 manda pelo Resend).
CREATE OR REPLACE FUNCTION rx_painel_equipe_convidar(p_dono painel_usuarios, p_email text, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_email text := lower(btrim(COALESCE(p_email, ''))); x painel_usuarios; n int; v_nome text := rx_painel_nome(p_dono.cliente_id);
BEGIN
  IF v_email !~ '^[^[:space:]@#]+@[^[:space:]@#]+\.[^[:space:]@#]+$' OR length(v_email) > 160 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Digite um e-mail válido.'));
  END IF;
  SELECT * INTO x FROM painel_usuarios WHERE email = v_email;
  IF x.id IS NOT NULL AND x.cliente_id <> p_dono.cliente_id THEN
    -- Convite vencido em outra clínica não prende o e-mail: a linha antiga é guardada com outro nome (o registro fica).
    IF x.papel = 'equipe' AND (x.desativado_em IS NOT NULL OR rx_painel_equipe_situacao(x) = 'convite_vencido') THEN
      UPDATE painel_usuarios SET email = email || '#saiu-' || id, desativado_em = COALESCE(desativado_em, now()) WHERE id = x.id;
      x := NULL;
    ELSE
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail já entra no painel de outra clínica. Use outro e-mail.'));
    END IF;
  END IF;
  IF EXISTS (SELECT 1 FROM cadastro c WHERE lower(btrim(c.email)) = v_email AND btrim(COALESCE(c.status, '')) <> 'Dados apagados') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      CASE WHEN EXISTS (SELECT 1 FROM cadastro c WHERE lower(btrim(c.email)) = v_email AND c.cliente_id = p_dono.cliente_id)
           THEN 'Este é o e-mail do cadastro da clínica (o do dono). Convide o e-mail da pessoa.'
           ELSE 'Este e-mail está no cadastro de outra clínica. Use outro e-mail.' END));
  END IF;
  IF x.id IS NOT NULL AND (x.papel = 'dono' OR (x.desativado_em IS NULL AND x.senha_hash IS NOT NULL)) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta pessoa já entra no painel.'));
  END IF;
  SELECT count(*) INTO n FROM painel_usuarios u WHERE u.cliente_id = p_dono.cliente_id AND u.papel = 'equipe' AND u.desativado_em IS NULL
     AND u.id IS DISTINCT FROM x.id AND rx_painel_equipe_situacao(u) <> 'convite_vencido';
  IF n >= 3 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A equipe já tem 3 pessoas. Remova alguém antes de convidar outra.'));
  END IF;
  SELECT count(*) INTO n FROM painel_registro WHERE cliente_id = p_dono.cliente_id AND evento = 'equipe_convite' AND quando > now() - interval '1 day';
  IF n >= 10 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram 10 convites hoje. Tente amanhã.'));
  END IF;
  IF x.id IS NOT NULL THEN
    -- Convite de novo para quem já esteve na lista desta clínica (removida ou com convite vencido): começa do zero.
    UPDATE painel_usuarios SET papel = 'equipe', senha_hash = NULL, senha_em = NULL, desativado_em = NULL, criado_em = now(), convidado_por = p_dono.id
     WHERE id = x.id RETURNING * INTO x;
    UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = x.id AND usado_em IS NULL;
  ELSE
    INSERT INTO painel_usuarios (cliente_id, email, papel, convidado_por) VALUES (p_dono.cliente_id, v_email, 'equipe', p_dono.id) RETURNING * INTO x;
  END IF;
  PERFORM rx_painel_registrar('equipe_convite', jsonb_build_object('pessoa', x.id), p_dono.id, p_dono.cliente_id, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Convite enviado para ' || v_email || '. Ele vale 7 dias.'),
    'email_aviso', rx_painel_email(v_email, 'Convite para o painel da RXSync — ' || v_nome,
      '<p style="font-size:18px;color:#0f172a"><strong>Este e-mail entrou na equipe de ' || rx_html(v_nome) || ' no painel da RXSync.</strong></p>'
      || '<p>Para entrar, abra <a href="https://rxsync.com.br/autoedicao.html">rxsync.com.br/autoedicao.html</a>, toque em "Criar senha" e use este e-mail. '
      || 'Um código de 6 dígitos chega aqui para confirmar. O convite vale 7 dias.</p>'
      || '<p>Na equipe, você cuida da agenda, dos pacientes e das configurações da assistente. Plano e pagamento, equipe, exclusão da conta e os dados de contato ficam só com o dono.</p>'
      || '<p>Se você não esperava este convite, ignore este e-mail.</p>'));
END $$;

-- Remover (só o dono): a pessoa sai da lista, as sessões e os aparelhos lembrados dela acabam na hora. O e-mail fica
-- livre (a linha antiga é guardada com outro nome, para o registro continuar dizendo quem fez o quê).
CREATE OR REPLACE FUNCTION rx_painel_equipe_remover(p_dono painel_usuarios, p_pessoa bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE x painel_usuarios;
BEGIN
  SELECT * INTO x FROM painel_usuarios WHERE id = p_pessoa AND cliente_id = p_dono.cliente_id AND papel = 'equipe' AND desativado_em IS NULL FOR UPDATE;
  IF x.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Pessoa não encontrada na equipe.')); END IF;
  UPDATE painel_usuarios SET desativado_em = now(), email = email || '#saiu-' || id WHERE id = x.id;
  UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'removida' WHERE usuario_id = x.id AND encerrada_em IS NULL;
  UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'removida' WHERE usuario_id = x.id AND desativado_em IS NULL;
  UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = x.id AND usado_em IS NULL;
  PERFORM rx_painel_registrar('equipe_removida', jsonb_build_object('pessoa', x.id), p_dono.id, p_dono.cliente_id, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', x.email || ' saiu da equipe. Se estava no painel, sai no próximo toque.'));
END $$;

-- ============================================================ 5) exclusão da conta (DEC-114)

-- O que acontece se a clínica confirmar agora. Devolve {caso, ...} ou {recusa}. Casos: interna, teste, anual,
-- sem_golive, mensal. Datas no fuso de São Paulo.
CREATE OR REPLACE FUNCTION rx_conta_exclusao_caso(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_status text; v_aceite date; v_fim date;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('recusa', 'Conta não encontrada.'); END IF;
  v_status := btrim(COALESCE(c.status, ''));
  IF v_status IN ('Cancelado', 'Dados apagados') THEN RETURN jsonb_build_object('recusa', 'Esta conta já está encerrada.'); END IF;
  IF upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN
    RETURN jsonb_build_object('caso', 'interna', 'texto', 'Clínica interna da RXSync: a confirmação só é registrada, nada é cancelado (simulado).');
  END IF;
  IF lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' THEN
    IF v_status = 'Teste encerrado' THEN RETURN jsonb_build_object('recusa', 'O teste grátis já foi encerrado. Os dados são apagados 15 dias depois do fim do teste.'); END IF;
    IF v_status = 'Pago' THEN RETURN jsonb_build_object('recusa', 'Seu pagamento acabou de ser confirmado. Atualize a página em alguns minutos e tente de novo.'); END IF;
    RETURN jsonb_build_object('caso', 'teste', 'fim', v_hoje, 'apagar', v_hoje + 16,
      'texto', 'O teste grátis é encerrado hoje e a assistente é desligada. Nada é cobrado. Os dados ficam guardados 15 dias (cláusula 4.12) e depois são apagados.');
  END IF;
  IF btrim(COALESCE(c.cancelar_em, '')) <> '' THEN
    RETURN jsonb_build_object('recusa', 'O cancelamento já está agendado para ' || to_char(rx_central_dia(c.cancelar_em), 'DD/MM/YYYY') || '.');
  END IF;
  IF lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' THEN
    RETURN jsonb_build_object('caso', 'anual',
      'texto', 'Como o plano é anual, o pedido vai para a nossa equipe, que fala com você sobre as condições do encerramento antecipado (cláusula 18.4). Nada muda até combinarmos.');
  END IF;
  IF btrim(COALESCE(c.data_golive, '')) = '' THEN
    v_aceite := rx_central_dia(c.data_aceite);
    RETURN jsonb_build_object('caso', 'sem_golive', 'fim', v_hoje, 'apagar', v_hoje + 15,
      'arrependimento', v_aceite IS NOT NULL AND v_hoje - v_aceite <= 7,
      'texto', 'A assistente ainda não foi ao ar: o contrato é encerrado hoje e não há novas cobranças. '
        || CASE WHEN v_aceite IS NOT NULL AND v_hoje - v_aceite <= 7
                THEN 'Como faz até 7 dias do aceite, o que você pagou é devolvido integralmente em até 10 dias (cláusula 4.8). '
                ELSE 'Sobre o que já foi pago, a nossa equipe fala com você. A taxa de implantação não é devida antes do go-live (cláusula 11.1). ' END
        || 'Os dados são apagados 15 dias depois.');
  END IF;
  v_fim := v_hoje + 30;
  RETURN jsonb_build_object('caso', 'mensal', 'fim', v_fim, 'apagar', v_fim + 15,
    'texto', 'Aviso de 30 dias (cláusula 18.1): a assistente continua funcionando até ' || to_char(v_fim, 'DD/MM/YYYY')
      || '. Nesse dia, o contrato é encerrado, sem novas cobranças (as que vencerem até lá continuam devidas). Os dados são apagados 15 dias depois. '
      || 'Até ' || to_char(v_fim, 'DD/MM/YYYY') || ', dá para desistir em Conta › Plano e pagamento.');
END $$;

-- Pedir (só o dono, pelo rx_painel): manda o link para o e-mail de entrada do dono (o do banco, nunca um da página).
-- Limites: 3 por clínica e 3 por e-mail em 24 horas; 10 por IP em 1 hora. Um pedido novo anula o anterior aberto.
CREATE OR REPLACE FUNCTION rx_conta_exclusao_pedir(p_dono painel_usuarios, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE k jsonb := rx_conta_exclusao_caso(p_dono.cliente_id); v_link text; v_ip text := left(COALESCE(p_ip, ''), 80); v_nome text := rx_painel_nome(p_dono.cliente_id);
BEGIN
  IF k ? 'recusa' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', k->>'recusa')); END IF;
  IF (SELECT count(*) FROM conta_exclusoes WHERE cliente_id = p_dono.cliente_id AND pedido_em > now() - interval '24 hours') >= 3
     OR (SELECT count(*) FROM conta_exclusoes WHERE email = p_dono.email AND pedido_em > now() - interval '24 hours') >= 3 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram pedidos 3 links nas últimas 24 horas. Use o último que chegou ou tente amanhã.'));
  END IF;
  IF v_ip <> '' AND (SELECT count(*) FROM conta_exclusoes WHERE pedido_ip = v_ip AND pedido_em > now() - interval '1 hour') >= 10 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Muitos pedidos agora. Tente de novo em 1 hora.'));
  END IF;
  UPDATE conta_exclusoes SET anulado_em = now() WHERE cliente_id = p_dono.cliente_id AND confirmado_em IS NULL AND anulado_em IS NULL;
  v_link := rx_central_sorteio(32);
  INSERT INTO conta_exclusoes (cliente_id, usuario_id, email, link_hash, pedido_ip, pedido_nav, expira_em)
  VALUES (p_dono.cliente_id, p_dono.id, p_dono.email, rx_central_sha(v_link), v_ip, left(COALESCE(p_nav, ''), 80), now() + interval '24 hours');
  PERFORM rx_painel_registrar('conta_exclusao_pedida', jsonb_build_object('caso', k->>'caso'), p_dono.id, p_dono.cliente_id, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Mandamos um link para ' || rx_painel_mascarar(p_dono.email)
      || '. Abra o e-mail e confirme por lá. O link vale 24 horas e só serve uma vez.'),
    'email_aviso', rx_painel_email(p_dono.email, 'Confirme o cancelamento e a exclusão da conta — ' || v_nome,
      '<p style="font-size:18px;color:#0f172a"><strong>Pedido de cancelamento e exclusão da conta de ' || rx_html(v_nome) || '</strong></p>'
      || '<p>' || rx_html(k->>'texto') || '</p>'
      || '<p>Antes de confirmar, baixe a agenda e os pacientes em Conta › Baixar meus dados, no painel.</p>'
      || '<p style="margin:18px 0"><a href="https://rxsync.com.br/conta-excluir.html#' || v_link || '" style="background:#b91c1c;color:#fff;text-decoration:none;padding:12px 20px;border-radius:10px;font-weight:600;display:inline-block">Ver e confirmar</a></p>'
      || '<p>Abrir o link não confirma nada: a página mostra o que vai acontecer e pede a sua confirmação. Ele vale 24 horas e só serve uma vez.</p>'
      || '<p>Se não foi você, não abra o link e troque a senha do painel em "Esqueci a senha".</p>'));
END $$;

-- O pedido pelo link (ver e confirmar). NULL = link que não existe.
CREATE OR REPLACE FUNCTION rx_conta_exclusao_achar(p_link text) RETURNS conta_exclusoes LANGUAGE sql STABLE AS $$
  SELECT * FROM conta_exclusoes WHERE COALESCE(p_link, '') ~ '^[0-9a-f]{64}$' AND link_hash = rx_central_sha(p_link) LIMIT 1;
$$;

-- Ver (pelo link, sem sessão): só leitura. Diz o que vai acontecer; abrir não confirma.
CREATE OR REPLACE FUNCTION rx_conta_exclusao_ver(p_link text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE e conta_exclusoes := rx_conta_exclusao_achar(p_link); k jsonb;
BEGIN
  IF e.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale. Peça outro no painel: Conta › Plano e pagamento.')); END IF;
  IF e.confirmado_em IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'usado', true, 'mensagem', 'Este link já foi usado. O pedido foi confirmado em ' || to_char(e.confirmado_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY "às" HH24:MI') || '.')); END IF;
  IF e.anulado_em IS NOT NULL OR e.expira_em <= now() THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link venceu (ou um pedido mais novo o substituiu). Peça outro no painel: Conta › Plano e pagamento.'));
  END IF;
  UPDATE conta_exclusoes SET visto_em = COALESCE(visto_em, now()) WHERE id = e.id;
  k := rx_conta_exclusao_caso(e.cliente_id);
  IF k ? 'recusa' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', k->>'recusa')); END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'clinica', rx_painel_nome(e.cliente_id), 'caso', k->>'caso', 'texto', k->>'texto',
    'fim', to_char((k->>'fim')::date, 'DD/MM/YYYY'), 'apagar', to_char((k->>'apagar')::date, 'DD/MM/YYYY'),
    'vale_ate', to_char(e.expira_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY "às" HH24:MI')));
END $$;

-- Confirmar (pelo link, sem sessão, uso único, até 24 horas). Aplica o caso de agora (a situação pode ter mudado desde o
-- pedido). Devolve {resposta, email_aviso, telegram, categoria}. O e-mail de confirmação vai para o e-mail do cadastro
-- (o do contrato; cláusula 21.4).
CREATE OR REPLACE FUNCTION rx_conta_exclusao_confirmar(p_link text, p_ip text, p_nav text, p_ua text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE e conta_exclusoes; k jsonb; c cadastro; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_nome text; v_res text; v_fim date; v_apagar date;
        v_msg text; v_email text; v_tg text; v_ip text := left(COALESCE(p_ip, ''), 80);
BEGIN
  SELECT * INTO e FROM conta_exclusoes WHERE id = (rx_conta_exclusao_achar(p_link)).id FOR UPDATE;
  IF e.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale. Peça outro no painel: Conta › Plano e pagamento.')); END IF;
  IF e.confirmado_em IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'usado', true, 'mensagem', 'Este link já foi usado.')); END IF;
  IF e.anulado_em IS NOT NULL OR e.expira_em <= now() THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link venceu (ou um pedido mais novo o substituiu). Peça outro no painel: Conta › Plano e pagamento.'));
  END IF;
  k := rx_conta_exclusao_caso(e.cliente_id);
  IF k ? 'recusa' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', k->>'recusa')); END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = e.cliente_id ORDER BY row_number LIMIT 1;
  v_nome := rx_painel_nome(e.cliente_id);
  v_fim := (k->>'fim')::date; v_apagar := (k->>'apagar')::date;
  IF k->>'caso' = 'interna' THEN
    v_res := 'interna_simulado';
    v_msg := 'Confirmação registrada (clínica interna: simulado, nada foi cancelado).';
    v_tg := '🧪 Exclusão da conta confirmada (SIMULADO, clínica interna)' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')';
  ELSIF k->>'caso' = 'teste' THEN
    v_res := 'teste_encerrado';
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', e.cliente_id, 'status', 'Teste encerrado', 'ativo', 'NAO',
      'trial_fim', v_hoje::text) || CASE WHEN btrim(COALESCE(c.asaas_cobranca_em, '')) = '' THEN jsonb_build_object('asaas_cobranca_em', 'teste encerrado pelo cliente') ELSE '{}' END);
    -- Pagamento do teste já gerado e ainda não pago: a fila do Asaas (workflow 31, a cada 15 minutos) cancela.
    IF btrim(COALESCE(c.asaas_assinatura_id, '')) ~ '^[A-Za-z0-9_-]{1,64}$' THEN
      PERFORM rx_asaas_pedido_criar(e.cliente_id, 'assinatura_cancelar', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}', '{}', 'exclusão da conta pelo painel (teste)', NULL);
    END IF;
    IF btrim(COALESCE(c.asaas_taxa_id, '')) ~ '^[A-Za-z0-9_-]{1,64}$' THEN
      PERFORM rx_asaas_pedido_criar(e.cliente_id, 'cobranca_cancelar', 'DELETE', '/payments/' || btrim(c.asaas_taxa_id), '{}', '{}', 'exclusão da conta pelo painel (teste)', NULL);
    END IF;
    v_msg := 'Teste encerrado. A assistente foi desligada e nada será cobrado. Os dados são apagados a partir de ' || to_char(v_apagar, 'DD/MM/YYYY') || '.';
    v_tg := '👋 Teste encerrado pelo cliente (exclusão da conta confirmada pelo link)' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')'
      || E'\nAssistente desligada. Nada será cobrado.'
      || CASE WHEN btrim(COALESCE(c.asaas_assinatura_id, '')) <> '' OR btrim(COALESCE(c.asaas_taxa_id, '')) <> '' THEN E'\nCobranças em aberto no Asaas: canceladas pela fila (confira na Central).' ELSE '' END;
  ELSIF k->>'caso' = 'anual' THEN
    v_res := 'pedido_equipe';
    v_msg := 'Pedido confirmado. Como o seu plano é anual, a nossa equipe vai falar com você sobre as condições do encerramento.';
    v_tg := '🚨 Pedido de cancelamento e exclusão da conta (plano ANUAL), confirmado pelo link' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')'
      || E'\n\nPlano anual tem permanência: confira a recomposição da cláusula 18.4 com o cliente. Depois de combinar, escreva a data final em cancelar_em.';
  ELSIF k->>'caso' = 'sem_golive' THEN
    v_res := 'encerrado_agora';
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', e.cliente_id, 'cancelar_em', v_hoje::text, 'ativo', 'NAO'));
    IF btrim(COALESCE(c.asaas_assinatura_id, '')) ~ '^[A-Za-z0-9_-]{1,64}$' THEN
      PERFORM rx_asaas_pedido_criar(e.cliente_id, 'assinatura_cancelar', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}', '{}', 'exclusão da conta pelo painel (sem go-live)', NULL);
    END IF;
    v_msg := 'Contrato encerrado hoje. Não haverá novas cobranças. Os dados são apagados a partir de ' || to_char(v_apagar, 'DD/MM/YYYY') || '.';
    v_tg := '👋 Contratado SEM go-live pediu para sair (exclusão da conta confirmada pelo link)' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')'
      || E'\ncancelar_em = hoje: o 31 encerra na rodada das 8h10; a assinatura no Asaas é cancelada pela fila em até 15 minutos.'
      || CASE WHEN (k->>'arrependimento')::boolean THEN E'\nAté 7 dias do aceite: devolução INTEGRAL do que foi pago em até 10 dias (cláusula 4.8). Estorne no Asaas.'
              ELSE E'\nMais de 7 dias do aceite: decida caso a caso o que foi pago e fale com o cliente (#73).' END;
  ELSE
    v_res := 'cancelar_em';
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', e.cliente_id, 'cancelar_em', v_fim::text));
    v_msg := 'Cancelamento agendado para ' || to_char(v_fim, 'DD/MM/YYYY') || '. Enviamos a confirmação por e-mail.';
    v_tg := '👋 Cancelamento e exclusão da conta confirmados pelo link' || E'\n\n' || v_nome || ' (' || e.cliente_id || ')'
      || E'\nEncerra em ' || to_char(v_fim, 'DD/MM/YYYY') || ' (cancelar_em preenchido; o workflow 31 executa). Dados apagados a partir de ' || to_char(v_apagar, 'DD/MM/YYYY') || '.';
  END IF;
  UPDATE conta_exclusoes SET confirmado_em = now(), confirmado_ip = v_ip, confirmado_ua = left(COALESCE(p_ua, ''), 300), caso = k->>'caso',
         resultado = v_res, fim_contrato = v_fim, apagar_em = v_apagar WHERE id = e.id;
  PERFORM rx_painel_registrar('conta_exclusao_confirmada', jsonb_build_object('caso', k->>'caso', 'resultado', v_res), e.usuario_id, e.cliente_id, p_ip, p_nav);
  v_email := CASE WHEN k->>'caso' = 'interna' THEN NULL ELSE COALESCE(NULLIF(btrim(c.email), ''), e.email) END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'caso', k->>'caso', 'resultado', v_res, 'mensagem', v_msg),
    'categoria', 'clientes', 'telegram', v_tg,
    'email_aviso', CASE WHEN v_email IS NOT NULL THEN rx_painel_email(v_email, CASE WHEN v_res = 'pedido_equipe' THEN 'Recebemos o seu pedido de cancelamento — ' ELSE 'Cancelamento confirmado — ' END || v_nome,
      '<p>Recebemos a confirmação do cancelamento e da exclusão da conta de <strong>' || rx_html(v_nome) || '</strong>, feita em '
      || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM/YYYY "às" HH24:MI') || '.</p><p>' || rx_html(k->>'texto') || '</p>'
      || '<p>Quer uma cópia do histórico de conversas? Responda este e-mail em até 15 dias do encerramento (cláusula 19.2).</p>'
      || '<p>Este e-mail confirma o recebimento do seu pedido (cláusula 21.4). Se não foi você, responda este e-mail agora.</p>') END);
END $$;

-- ============================================================ 6) "Baixar meus dados" (parte da #67)

-- Uma página (2.000 linhas) da agenda ou dos pacientes da clínica do dono. Devolve {ok, parte, pagina, linhas, tem_mais}.
-- O registro guarda só que baixou (na primeira página), nunca o conteúdo.
CREATE OR REPLACE FUNCTION rx_painel_dados_exportar(p_dono painel_usuarios, p_parte text, p_pagina int, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_pag int := GREATEST(COALESCE(p_pagina, 0), 0); v jsonb; n int; v_fuso text;
BEGIN
  IF v_pag > 500 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Página inválida.'); END IF;
  SELECT COALESCE(NULLIF(btrim(fuso_horario), ''), 'America/Sao_Paulo') INTO v_fuso FROM cadastro WHERE cliente_id = p_dono.cliente_id ORDER BY row_number LIMIT 1;
  IF v_fuso NOT IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha') THEN v_fuso := 'America/Sao_Paulo'; END IF;
  IF p_parte = 'agenda' THEN
    SELECT COALESCE(jsonb_agg(l ORDER BY o), '[]'), count(*) INTO v, n FROM (
      SELECT row_number() OVER () AS o, jsonb_build_object('codigo', a.id,
        'inicio', to_char(a.inicio AT TIME ZONE v_fuso, 'YYYY-MM-DD HH24:MI'), 'fim', to_char(a.fim AT TIME ZONE v_fuso, 'YYYY-MM-DD HH24:MI'),
        'situacao', a.status, 'paciente', a.nome_paciente, 'telefone', a.telefone_paciente, 'codigo_paciente', a.paciente_id,
        'servico', a.servico, 'medico', COALESCE(m.nome, ''), 'observacoes', a.observacoes, 'presenca_confirmada', a.presenca_confirmada,
        'paga_em', to_char(a.pago_em AT TIME ZONE v_fuso, 'YYYY-MM-DD HH24:MI'), 'marcada_por', a.criado_por,
        'criada_em', to_char(a.criado_em AT TIME ZONE v_fuso, 'YYYY-MM-DD HH24:MI'), 'nota_pesquisa', a.pesquisa_nota) AS l
      FROM (SELECT * FROM agendamentos WHERE cliente_id = p_dono.cliente_id ORDER BY inicio, id OFFSET v_pag * 2000 LIMIT 2001) a
      LEFT JOIN medicos m ON m.id = a.medico_id AND m.cliente_id = a.cliente_id) x;
  ELSIF p_parte = 'pacientes' THEN
    SELECT COALESCE(jsonb_agg(l ORDER BY o), '[]'), count(*) INTO v, n FROM (
      SELECT row_number() OVER () AS o, jsonb_build_object('codigo', p.paciente_id, 'nome', p.nome, 'telefone', p.telefone, 'email', p.email,
        'nascimento', p.data_nascimento, 'observacao', p.observacao, 'origem', p.origem,
        'criado_em', to_char(p.criado_em AT TIME ZONE v_fuso, 'YYYY-MM-DD'), 'ultima_consulta', to_char(p.ultima_consulta AT TIME ZONE v_fuso, 'YYYY-MM-DD'),
        'nao_contatar_desde', to_char(p.nao_contatar_em AT TIME ZONE v_fuso, 'YYYY-MM-DD')) AS l
      FROM (SELECT * FROM pacientes WHERE cliente_id = p_dono.cliente_id ORDER BY criado_em, paciente_id OFFSET v_pag * 2000 LIMIT 2001) p) x;
  ELSE
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Escolha agenda ou pacientes.');
  END IF;
  IF v_pag = 0 THEN PERFORM rx_painel_registrar('dados_exportados', jsonb_build_object('parte', p_parte), p_dono.id, p_dono.cliente_id, p_ip, p_nav); END IF;
  IF n > 2000 THEN v := v - 2000; END IF;   -- a linha 2.001 só diz que há outra página
  RETURN jsonb_build_object('ok', true, 'parte', p_parte, 'pagina', v_pag, 'linhas', v, 'tem_mais', n > 2000);
END $$;

-- ============================================================ 7) Reservio: consulta importada ligada à reserva (DEC-116)

-- p_dados: a mesma lista que o 12 lê da plataforma (eid, tel, ini, cancelado...). Para cada reserva que o 12 deixaria de
-- criar porque a RXSync já tem uma consulta com o mesmo início e o mesmo telefone (DDD + 8) e sem código de plataforma,
-- grava nela a plataforma e o código da reserva. Uma consulta recebe no máximo uma reserva, e uma reserva vai para no
-- máximo uma consulta; reserva cancelada não liga. Devolve quantas ligou.
CREATE OR REPLACE FUNCTION rx_agenda_ligar_reserva(p_cliente text, p_plataforma text, p_dados jsonb) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  IF COALESCE(p_cliente, '') = '' OR COALESCE(p_plataforma, '') = '' OR jsonb_typeof(p_dados) IS DISTINCT FROM 'array' THEN RETURN 0; END IF;
  WITH d AS (
    SELECT x.eid, x.tel, x.ini FROM jsonb_to_recordset(p_dados) AS x(eid text, tel text, ini timestamptz, cancelado boolean)
     WHERE COALESCE(x.eid, '') <> '' AND x.ini IS NOT NULL AND NOT COALESCE(x.cancelado, false) AND rx_tel_chave(x.tel) IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM agendamentos b WHERE b.cliente_id = p_cliente AND b.externo_plataforma = p_plataforma AND b.externo_id = x.eid)
  ), par AS (
    SELECT DISTINCT ON (a.id) a.id, d.eid FROM d JOIN agendamentos a ON a.cliente_id = p_cliente AND a.inicio = d.ini
       AND a.externo_id IS NULL AND a.externo_plataforma IS NULL AND COALESCE(a.servico, '') <> 'BLOQUEIO'
       AND rx_tel_chave(a.telefone_paciente) = rx_tel_chave(d.tel)
     ORDER BY a.id, d.eid
  ), uma AS (SELECT DISTINCT ON (eid) id, eid FROM par ORDER BY eid, id)
  UPDATE agendamentos a SET externo_plataforma = p_plataforma, externo_id = u.eid, alterado_por = p_plataforma, alterado_em = clock_timestamp()
    FROM uma u WHERE a.id = u.id AND a.cliente_id = p_cliente;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;

-- ============================================================ 8) workflow 29: códigos (copiada do sql/042)

-- rx_painel_preparar copiada do sql/042. Mudança (marcada "sql/051"): "Criar senha" e "Esqueci a senha" valem também
-- para a pessoa da equipe (convite no prazo de 7 dias, ou já com senha).
-- entrar (e-mail + senha), senha_pedir (criar ou trocar a senha pelo e-mail) e senha_pedir_link (criar a senha pela faixa
-- do link antigo: o código vai para o e-mail do cadastro). Devolve {resposta} quando já dá para responder, ou
-- {desafio, email_codigo: {para, assunto, html}} para o 29 mandar o e-mail e depois chamar rx_painel_envio.
CREATE OR REPLACE FUNCTION rx_painel_preparar(p_acao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); u painel_usuarios; r jsonb; c jsonb; v_msg text; v_email text := lower(btrim(COALESCE(d->>'email', '')));
        v_cli text; dono jsonb; v_nome text; n int := 0; eq painel_usuarios;
BEGIN
  PERFORM rx_painel_limpar();
  r := rx_painel_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  IF p_acao = 'entrar' THEN
    SELECT * INTO u FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
    IF NOT FOUND OR u.senha_hash IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN RETURN rx_painel_errou('email', u.id, p_ip, p_nav); END IF;
    IF crypt(COALESCE(d->>'senha', ''), u.senha_hash) <> u.senha_hash THEN RETURN rx_painel_errou('senha', u.id, p_ip, p_nav); END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'entrar', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'mensagem', 'Mandamos um código de 6 dígitos para ' || rx_painel_mascarar(u.email) || '. Ele vale 10 minutos.',
      'email_codigo', rx_painel_email(u.email, 'Código para entrar no painel — ' || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código para entrar no painel: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Ele vale 10 minutos e só serve uma vez. Pedido de ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho')) || '.</p>'
        || '<p>Se não foi você, alguém sabe a sua senha: troque-a em "Esqueci a senha" no painel.</p>'));
  END IF;
  IF p_acao IN ('senha_pedir', 'senha_pedir_link') THEN
    IF p_acao = 'senha_pedir_link' THEN
      SELECT cliente_id INTO v_cli FROM cadastro WHERE btrim(token_autoedicao) = btrim(COALESCE(d->>'token', '')) AND btrim(COALESCE(d->>'token', '')) ~ '^[A-Za-z0-9]{28}$' ORDER BY row_number LIMIT 1;
      IF v_cli IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este link não vale mais. Entre com o e-mail e a senha, ou toque em "Esqueci a senha".')); END IF;
    ELSE
      -- sql/051: a pessoa da equipe cria ou troca a própria senha pelo e-mail dela (o convite vale 7 dias).
      SELECT * INTO eq FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL AND papel = 'equipe';
      IF eq.id IS NULL THEN
        SELECT cliente_id INTO v_cli FROM painel_usuarios WHERE email = v_email AND desativado_em IS NULL;
        IF v_cli IS NULL THEN
          SELECT min(cliente_id), count(*) INTO v_cli, n FROM (SELECT DISTINCT cliente_id FROM cadastro WHERE lower(btrim(email)) = v_email AND v_email <> '' AND btrim(token_autoedicao) <> '') x;
          IF n > 1 THEN
            RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail está no cadastro de mais de uma clínica. Fale com a RXSync para separar.'));
          END IF;
        END IF;
      ELSIF rx_painel_equipe_situacao(eq) <> 'convite_vencido' THEN
        u := eq;
      END IF;
    END IF;
    IF v_cli IS NOT NULL THEN
      dono := rx_painel_dono(v_cli);
      IF dono ? 'motivo' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', dono->>'motivo')); END IF;
      SELECT * INTO u FROM painel_usuarios WHERE id = (dono->>'usuario_id')::bigint;
      -- Pelo e-mail digitado, só o e-mail da própria pessoa recebe o código.
      IF p_acao = 'senha_pedir' AND u.email <> v_email THEN u := NULL; END IF;
    END IF;
    IF u.id IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN
      -- Responde igual ao e-mail certo (com um desafio que não vale nada) e conta como tentativa errada.
      r := rx_painel_errou('email', NULL, p_ip, p_nav);
      IF rx_painel_bloqueado_ate(p_ip) IS NOT NULL THEN RETURN r; END IF;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_sorteio(24),
        'mensagem', 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.'));
    END IF;
    v_msg := rx_painel_codigo_limite(u.id, p_ip);
    IF v_msg IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg)); END IF;
    c := rx_painel_novo_codigo(u.id, 'senha', p_ip, p_nav);
    v_nome := rx_painel_nome(u.cliente_id);
    RETURN jsonb_build_object('desafio', c->>'desafio', 'primeira', u.senha_hash IS NULL,
      'mensagem', CASE WHEN p_acao = 'senha_pedir_link' THEN 'Mandamos um código de 6 dígitos para o e-mail do cadastro (' || rx_painel_mascarar(u.email) || '). Ele vale 10 minutos.'
                       ELSE 'Se o e-mail for de uma clínica com painel, o código chega em instantes. Ele vale 10 minutos.' END,
      'email_codigo', rx_painel_email(u.email, CASE WHEN u.senha_hash IS NULL THEN 'Código para criar a senha do painel — ' ELSE 'Código para trocar a senha do painel — ' END || v_nome,
        '<p style="font-size:18px;color:#0f172a"><strong>Seu código: ' || (c->>'codigo') || '</strong></p>'
        || '<p>Use-o no painel para ' || CASE WHEN u.senha_hash IS NULL THEN 'criar' ELSE 'trocar' END || ' a senha. Ele vale 10 minutos e só serve uma vez.</p>'
        || '<p>Se não foi você, ignore: sem o código, a senha não muda.</p>'));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

-- ============================================================ 9) entrada do painel (copiada do sql/050)

-- rx_painel copiada do sql/050. Mudanças (marcadas "sql/051"): a primeira senha da pessoa da equipe (marca que leu os
-- Termos, sem aceitar pela clínica; não troca o token do painel); termos_estado devolve o papel e não pede nada à
-- equipe; termos_aceitar só o dono; ações novas equipe_listar, equipe_convidar, equipe_remover, conta_exclusao_pedir e
-- dados_exportar (só a sessão do dono) e conta_exclusao_ver e conta_exclusao_confirmar (pelo link do e-mail).
CREATE OR REPLACE FUNCTION rx_painel(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); r jsonb; u painel_usuarios; ap painel_aparelhos; s painel_sessoes; v_sessao text; v_lembr text;
        v_tipo text := split_part(COALESCE(p_nav, ''), ' · ', 1); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_equipe boolean;
BEGIN
  IF p_acao = 'entrar_codigo' THEN
    r := rx_painel_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, p_nav);
    IF r ? 'resposta' THEN RETURN r; END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = (r->>'usuario_id')::bigint;
    v_sessao := rx_painel_abrir_sessao(u.id, 'codigo', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr),
      'email_aviso', rx_painel_email(u.email, 'Novo acesso ao painel — ' || rx_painel_nome(u.cliente_id),
        '<p>Houve uma entrada no painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> com e-mail, senha e código, em ' || rx_html(COALESCE(NULLIF(p_nav, ''), 'um aparelho'))
        || ' (IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?')) || ').</p><p>Se não foi você, troque a senha em "Esqueci a senha" no painel e responda este e-mail.</p>'));

  ELSIF p_acao = 'senha_nova' THEN
    IF length(COALESCE(d->>'senha', '')) < 10 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 10 caracteres.'));
    END IF;
    -- Termos: aceitos na primeira senha (e por quem ainda não aceitou). Conferido antes de gastar o código.
    -- sql/050: vale a versão vigente ou a anterior que a página ainda mostra (rx_termos_vigente()->'aceitas'); grava a que veio.
    SELECT p.* INTO u FROM painel_desafios z JOIN painel_usuarios p ON p.id = z.usuario_id WHERE z.hash = rx_central_sha(COALESCE(d->>'desafio', '')) AND z.finalidade = 'senha';
    -- sql/051: a pessoa da equipe, na primeira senha, marca que leu os Termos (fica no painel_registro, não em
    -- aceites_documentos: quem contrata é a clínica, pelo dono).
    IF u.id IS NOT NULL AND ((u.papel = 'equipe' AND u.senha_hash IS NULL) OR (u.papel <> 'equipe' AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao IN (SELECT jsonb_array_elements_text(rx_termos_vigente()->'aceitas')))))
       AND (COALESCE((d->>'aceite_termos')::boolean, false) IS NOT TRUE OR NOT (rx_termos_vigente()->'aceitas') ? COALESCE(d->>'versao_termos', '')) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'termos', true, 'mensagem', 'Para criar a senha, marque que leu e aceita os Termos de Uso (versão ' || (rx_termos_vigente()->>'versao') || ').'));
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
    ELSIF NOT v_equipe AND COALESCE((d->>'aceite_termos')::boolean, false) AND (rx_termos_vigente()->'aceitas') ? COALESCE(d->>'versao_termos', '')
       AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao = d->>'versao_termos') THEN
      INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent)
      VALUES (u.cliente_id, 'termos', d->>'versao_termos', 'painel_senha', v_ip, left(COALESCE(d->>'_ua', p_nav, ''), 300));
    END IF;
    -- A senha nova encerra as outras sessões e lembranças da pessoa; a primeira senha troca o token do painel (o link
    -- antigo para na hora; os workflows 10, 13 e 26 leem o token novo do banco).
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND encerrada_em IS NULL;
    UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'senha_nova' WHERE usuario_id = u.id AND desativado_em IS NULL;
    IF v_primeira AND NOT v_equipe THEN   -- sql/051: só a primeira senha do dono troca o token
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', u.cliente_id, 'token_autoedicao', rx_token_28()));
    END IF;
    PERFORM rx_painel_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', u.id, u.cliente_id, v_ip, p_nav);
    v_sessao := rx_painel_abrir_sessao(u.id, 'senha_nova', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'primeira', v_primeira),
      'email_aviso', rx_painel_email(u.email, CASE WHEN v_primeira THEN 'Senha do painel criada — ' ELSE 'Senha do painel trocada — ' END || rx_painel_nome(u.cliente_id),
        '<p>A senha do painel de <strong>' || rx_html(rx_painel_nome(u.cliente_id)) || '</strong> foi ' || CASE WHEN v_primeira THEN 'criada' ELSE 'trocada' END
        || '. A partir de agora, entre em <a href="https://rxsync.com.br/autoedicao.html">rxsync.com.br/autoedicao.html</a> com este e-mail e a senha'
        || CASE WHEN v_primeira AND v_equipe THEN '' WHEN v_primeira THEN '; o link antigo do painel deixou de funcionar' ELSE '; os outros aparelhos saíram do painel' END || '.</p>'
        || '<p>Se não foi você, responda este e-mail.</p>'),
      'telegram', CASE WHEN v_primeira AND v_equipe THEN '👥 Painel: uma pessoa da equipe de ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha.'
                       WHEN v_primeira THEN '🔐 Painel: ' || rx_painel_nome(u.cliente_id) || ' (' || u.cliente_id || ') criou a senha; o link antigo parou.' END);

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
      IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre com o e-mail e a senha.')); END IF;
      IF ap.atual_pendente IS NULL OR ap.anterior_ate <= now() OR ap.tipo_aparelho <> v_tipo THEN
        UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'copia' WHERE id = ap.id;
        SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
        PERFORM rx_painel_registrar('aparelho_copia', jsonb_build_object('aparelho', ap.id), u.id, u.cliente_id, v_ip, p_nav);
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Por segurança, entre de novo com o e-mail e a senha.'),
          'email_aviso', rx_painel_email(u.email, 'Acesso bloqueado num aparelho — ' || rx_painel_nome(u.cliente_id),
            '<p>Um aparelho tentou entrar no painel com uma lembrança antiga (' || rx_html(COALESCE(NULLIF(p_nav, ''), '?')) || ', IP ' || rx_html(COALESCE(NULLIF(v_ip, ''), '?'))
            || '). Por segurança, o "Lembrar este aparelho" foi desligado nele: entre de novo com o e-mail e a senha.</p><p>Se não foi você, troque a senha em "Esqueci a senha".</p>'));
      END IF;
      v_lembr := ap.atual_pendente;   -- a mesma nova (a página não recebeu a resposta anterior)
    END IF;
    SELECT * INTO u FROM painel_usuarios WHERE id = ap.usuario_id;
    IF u.desativado_em IS NOT NULL OR u.senha_hash IS NULL OR NOT rx_painel_aberto(u.cliente_id) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'O painel desta conta está fechado.'));
    END IF;
    IF ap.vence_em <= now() OR ap.ultimo_uso_em <= now() - interval '30 days' OR rx_painel_conta_presa(u.id) THEN
      UPDATE painel_aparelhos SET desativado_em = now(), motivo_fim = 'vencido' WHERE id = ap.id;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'esquecer', true, 'mensagem', 'Entre de novo com o e-mail e a senha (o aparelho lembrado venceu).'));
    END IF;
    UPDATE painel_aparelhos SET ultimo_uso_em = now(), ultimo_ip = v_ip WHERE id = ap.id;
    v_sessao := rx_painel_abrir_sessao(u.id, 'lembranca', ap.id, v_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr));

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
END $$;

-- ============================================================ 10) limpeza (copiada do sql/042)

-- rx_painel_limpar copiada do sql/042. Mudança (sql/051): os pedidos de exclusão da conta. Sem confirmação: 12 meses.
-- Confirmados: 5 anos depois do fim do contrato, e só quando a clínica não está mais ativa (desistiu do cancelamento =
-- o contrato continua, e a prova fica).
-- Limpeza do painel (todo dia, workflow 03, e a cada pedido de código): registro 12 meses; desafios 1 dia depois de
-- vencer; sessões e lembranças 30 dias depois do fim; as pessoas (e-mail e senha) de clínica que não existe mais ou com
-- os dados apagados (25 e 31), com os desafios, sessões e lembranças delas.
CREATE OR REPLACE FUNCTION rx_painel_limpar() RETURNS void LANGUAGE sql AS $$
  DELETE FROM painel_usuarios u WHERE NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = u.cliente_id AND btrim(c.status) <> 'Dados apagados');
  DELETE FROM painel_desafios z WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = z.usuario_id);
  DELETE FROM painel_sessoes s WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = s.usuario_id);
  DELETE FROM painel_aparelhos a WHERE NOT EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.id = a.usuario_id);
  DELETE FROM painel_registro WHERE quando < now() - interval '12 months';
  DELETE FROM painel_desafios WHERE expira_em < now() - interval '1 day';
  DELETE FROM painel_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '2 hours')) < now() - interval '30 days';
  DELETE FROM painel_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  -- sql/051: pedidos de exclusão da conta (DEC-114)
  DELETE FROM conta_exclusoes WHERE confirmado_em IS NULL AND pedido_em < now() - interval '12 months';
  DELETE FROM conta_exclusoes e WHERE e.confirmado_em IS NOT NULL
     AND COALESCE(e.fim_contrato, (e.confirmado_em AT TIME ZONE 'America/Sao_Paulo')::date) < (now() AT TIME ZONE 'America/Sao_Paulo')::date - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = e.cliente_id AND btrim(COALESCE(c.status, '')) NOT IN ('Cancelado', 'Dados apagados', 'Teste encerrado'));
$$;
