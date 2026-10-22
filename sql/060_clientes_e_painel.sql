-- RXSync: clientes e painel (#183, #184, #139, #71, #160, #82, #144, #148 e #169; DEC-136 a DEC-141; pacote 5 do PR 1 de
--   22/10/2026).
-- O que é (cada parte com o seu título abaixo):
--   1) "Pausar a assistente" pelo painel (#183, N-11; DEC-136): o dono e a equipe pausam e retomam a assistente da clínica
--      (cadastro.ativo, como a pausa da Central, cláusula 8.4), com o registro de quem fez e o aviso no Telegram. O painel só
--      retoma a pausa que o próprio painel fez; a pausa e a suspensão da Central só a Central desfaz;
--   2) acessos recentes do painel (#184, N-14; DEC-136): o dono vê em Conta › Acessos recentes (sem o IP) e o Jean, na
--      ficha da clínica › Histórico do painel (com o IP), pela rx_painel_acessos;
--   3) fim do link antigo (?t=) por uma chave (#139; DEC-137): painel_link_antigo começa SIM; com NAO, a rx_painel_token
--      recusa o token do link e só a sessão abre o painel (24, 12, 13, 23 e 32);
--   4) assinatura do Resend no /email-recebido (#71; DEC-138): rx_resend_assinatura confere o svix no banco (segredo e modo
--      em config_segredos: resend_webhook_segredo e resend_webhook_modo, observar ou recusar);
--   5) limite da API com trava (C-09, #160; DEC-139): rx_api_autorizar (cópia do sql/029) trava a chave;
--   6) intervalo mínimo de 90 s entre mensagens iniciadas pela clínica (#82; DEC-140): rx_reservar_envio (cópia do sql/022);
--   7) publicação (#144; DEC-141): rx_publicacao guarda o último commit publicado e devolve os SQL já aplicados;
--   8) Termos: só a v6 (#169; DEC-142): rx_termos_vigente (cópia do sql/050).
-- Quem usa: workflows 00 (rx_publicacao), 04 (rx_central), 14 e 28 (rx_reservar_envio), 26 (rx_api_autorizar), 29 (rx_painel) e 41
--   (rx_resend_assinatura).
-- Pode rodar de novo sem problema: CREATE OR REPLACE, ADD COLUMN IF NOT EXISTS, CREATE TABLE IF NOT EXISTS e DROP TRIGGER IF
--   EXISTS antes de CREATE TRIGGER.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão; só os trechos marcados "sql/060" mudam):
--   rx_painel e rx_central (sql/059); rx_painel_acao_nivel (sql/052); rx_central_leituras (sql/056); rx_painel_token (sql/042); rx_api_autorizar (sql/029); rx_reservar_envio (sql/022); rx_termos_vigente (sql/050).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) pausar a assistente pelo painel (#183, DEC-136)

-- Quem pausou pelo painel. Vazio = a assistente não está pausada pelo painel (está no ar, ou parada pela Central, pela
-- suspensão, pelo fim do teste ou do contrato). O gatilho abaixo limpa as duas colunas sempre que a assistente volta a
-- atender (ativo vira SIM), por qualquer caminho: assim uma pausa antiga do painel nunca deixa o painel desfazer uma
-- pausa posterior da Central.
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pausa_painel_em text NOT NULL DEFAULT '';   -- quando o painel pausou (AAAA-MM-DD HH:MM, São Paulo)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pausa_painel_por text NOT NULL DEFAULT '';  -- o número da pessoa (painel_usuarios.id) que pausou

CREATE OR REPLACE FUNCTION rx_cadastro_pausa_limpar() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF upper(btrim(COALESCE(NEW.ativo, ''))) = 'SIM' AND upper(btrim(COALESCE(OLD.ativo, ''))) <> 'SIM' THEN
    NEW.pausa_painel_em := ''; NEW.pausa_painel_por := '';
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS cadastro_pausa_limpar ON cadastro;
CREATE TRIGGER cadastro_pausa_limpar BEFORE UPDATE OF ativo ON cadastro FOR EACH ROW EXECUTE FUNCTION rx_cadastro_pausa_limpar();

-- Estado, pausar e retomar (29). Só com a clínica "Ativo" (no ar): em teste, suspensa ou encerrada, a situação é da Central.
CREATE OR REPLACE FUNCTION rx_painel_pausa(p_acao text, u painel_usuarios, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_nome text; v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI'); v_quem text;
        v_estado jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = u.cliente_id ORDER BY row_number LIMIT 1 FOR UPDATE;
  v_nome := rx_painel_nome(u.cliente_id);
  v_quem := CASE WHEN u.papel = 'equipe' THEN 'uma pessoa da equipe' ELSE 'o dono' END;
  v_estado := jsonb_build_object('ativo', upper(btrim(c.ativo)) = 'SIM', 'pausada_pelo_painel', btrim(c.pausa_painel_em) <> '',
    'pausada_em', NULLIF(btrim(c.pausa_painel_em), ''), 'status', btrim(c.status),
    'pode_pausar', upper(btrim(c.ativo)) = 'SIM' AND btrim(c.status) = 'Ativo',
    'pode_retomar', upper(btrim(c.ativo)) <> 'SIM' AND btrim(c.pausa_painel_em) <> '' AND btrim(c.status) = 'Ativo');
  IF p_acao = 'assistente_estado' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || v_estado);
  END IF;
  IF btrim(c.status) <> 'Ativo' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      'A assistente ainda não está no ar (ou a conta está ' || lower(COALESCE(NULLIF(btrim(c.status), ''), 'sem situação')) || '): fale com a RXSync respondendo um e-mail nosso.') || v_estado);
  END IF;
  IF p_acao = 'assistente_pausar' THEN
    IF upper(btrim(c.ativo)) <> 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está pausada.') || v_estado);
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'NAO',
      'pausa_painel_em', v_agora, 'pausa_painel_por', u.id::text, 'atualizado_em', v_agora));
    PERFORM rx_painel_registrar('assistente_pausada', '{}', u.id, u.cliente_id, p_ip, p_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ativo', false, 'pausada_pelo_painel', true, 'pausada_em', v_agora,
        'pode_pausar', false, 'pode_retomar', true,
        'mensagem', 'Assistente pausada. As mensagens dos pacientes continuam chegando para a equipe responder; lembretes e avisos automáticos também param. A mensalidade continua (cláusula 8.4).'),
      'telegram', '⏸️ Painel: a assistente de ' || v_nome || ' (' || c.cliente_id || ') foi PAUSADA pelo painel (' || v_quem || ').');
  END IF;
  -- assistente_retomar
  IF upper(btrim(c.ativo)) = 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A assistente já está atendendo.') || v_estado);
  END IF;
  IF btrim(c.pausa_painel_em) = '' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem',
      'A assistente foi pausada pela RXSync, não pelo painel: para ela voltar, fale com a RXSync respondendo um e-mail nosso.') || v_estado);
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'ativo', 'SIM', 'atualizado_em', v_agora));
  PERFORM rx_painel_registrar('assistente_retomada', '{}', u.id, u.cliente_id, p_ip, p_nav);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'ativo', true, 'pausada_pelo_painel', false, 'pode_pausar', true, 'pode_retomar', false,
      'mensagem', 'A assistente voltou a atender.'),
    'telegram', '▶️ Painel: a assistente de ' || v_nome || ' (' || c.cliente_id || ') voltou a atender pelo painel (' || v_quem || ').');
END $$;

-- rx_painel_acao_nivel copiada do sql/052. Mudança (sql/060): as três ações da pausa, para todos (dono e equipe).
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
      'termos_estado',
      -- 13: recado aos pacientes pelo assistente do painel (sql/052, decisão do Jean de 20/10/2026)
      'assistente_recado',
      -- 29: pausar e retomar a assistente (sql/060, #183, DEC-136)
      'assistente_estado', 'assistente_pausar', 'assistente_retomar'
    ]) THEN 'todos'
    WHEN p_acao = ANY (ARRAY[
      -- 24: Conta › Plano e pagamento e o link de conexão do WhatsApp
      'assinatura_ver', 'assinatura_trocar_plano', 'assinatura_cancelar', 'assinatura_desistir', 'assinatura_pedido',
      'assinatura_pagar_teste', 'conexao_pedir',
      -- 23: o código para conectar o WhatsApp
      'conexao_qr',
      -- 29: Conta › Acessos recentes (sql/060, #184, DEC-136)
      'acessos_recentes',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;


-- rx_painel copiada do sql/059. Mudança (sql/060): as ações assistente_estado, assistente_pausar e assistente_retomar.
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
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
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
    -- sql/059 (N-05): no fim do contrato (só baixar e sair), a senha não pede os Termos.
    IF u.id IS NOT NULL AND NOT rx_painel_so_baixar(u.cliente_id) AND ((u.papel = 'equipe' AND u.senha_hash IS NULL) OR (u.papel <> 'equipe' AND NOT EXISTS (SELECT 1 FROM aceites_documentos WHERE cliente_id = u.cliente_id AND documento = 'termos' AND versao IN (SELECT jsonb_array_elements_text(rx_termos_vigente()->'aceitas')))))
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
    IF v_primeira AND NOT v_equipe AND NOT rx_painel_so_baixar(u.cliente_id) THEN   -- sql/051: só a primeira senha do dono troca o token; sql/059: nunca no fim do contrato
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', u.cliente_id, 'token_autoedicao', rx_token_28()));
    END IF;
    PERFORM rx_painel_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', u.id, u.cliente_id, v_ip, p_nav);
    v_sessao := rx_painel_abrir_sessao(u.id, 'senha_nova', NULL, v_ip, p_nav);
    IF COALESCE((d->>'lembrar')::boolean, false) THEN v_lembr := rx_painel_lembrar(u.id, v_ip, p_nav); END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_sessao, 'lembranca', v_lembr, 'primeira', v_primeira, 'so_baixar', rx_painel_so_baixar(u.cliente_id)),   -- sql/059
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
END $$;



-- ============================================================ 2) acessos recentes do painel (#184, N-14; DEC-136)

-- O registro do painel (painel_registro, 12 meses) para quem precisa ver: o dono, em Conta › Acessos recentes (sem o IP;
-- p_ip = false), e o Jean, na ficha da clínica › Histórico do painel (com o IP; p_ip = true). Os 100 mais recentes. A
-- pessoa aparece pelo papel e pelo e-mail (o da equipe que saiu fica "pessoa que saiu da equipe").
CREATE OR REPLACE FUNCTION rx_painel_acessos(p_cliente text, p_ip boolean) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('quando', r.quando, 'evento', r.evento,
           'o_que', CASE r.evento
             WHEN 'entrada' THEN 'Entrou' WHEN 'saida' THEN 'Saiu' WHEN 'entrada_errada' THEN 'Tentativa de entrada errada'
             WHEN 'bloqueio' THEN 'Entrada bloqueada por tentativas' WHEN 'codigo_pedido' THEN 'Pediu um código por e-mail'
             WHEN 'senha_criada' THEN 'Criou a senha' WHEN 'senha_trocada' THEN 'Trocou a senha' WHEN 'aparelho_copia' THEN 'Aparelho lembrado bloqueado' WHEN 'aparelho_lembrado' THEN 'Lembrou um aparelho'
             WHEN 'assistente_pausada' THEN 'Pausou a assistente' WHEN 'assistente_retomada' THEN 'Retomou a assistente'
             WHEN 'equipe_convite' THEN 'Convidou para a equipe' WHEN 'equipe_removida' THEN 'Tirou da equipe'
             WHEN 'dados_exportados' THEN 'Baixou os dados' WHEN 'termos_aceitos' THEN 'Aceitou os Termos' WHEN 'termos_ciente' THEN 'Leu os Termos'
             WHEN 'conta_exclusao_pedida' THEN 'Pediu a exclusão da conta' WHEN 'conta_exclusao_confirmada' THEN 'Confirmou a exclusão da conta'
             WHEN 'acao' THEN 'Mudou: ' || COALESCE(r.detalhe->>'acao', '?') ELSE r.evento END,
           'quem', CASE WHEN u.id IS NULL THEN '' WHEN u.desativado_em IS NOT NULL THEN 'pessoa que saiu da equipe'
                        ELSE u.papel || ' · ' || rx_painel_mascarar(u.email) END,
           'aparelho', r.navegador)
         || CASE WHEN p_ip THEN jsonb_build_object('ip', r.ip, 'quem_email', COALESCE(u.email, '')) ELSE '{}'::jsonb END
         ORDER BY r.id DESC), '[]')
    FROM (SELECT * FROM painel_registro WHERE cliente_id = p_cliente ORDER BY id DESC LIMIT 100) r
    LEFT JOIN painel_usuarios u ON u.id = r.usuario_id;
$$;

-- rx_central_leituras (cópia do sql/056) e rx_central (cópia do sql/059). Mudança (sql/060): a leitura
-- cliente_painel_historico (ficha da clínica › Histórico do painel, chave tela_cliente_completa).
CREATE OR REPLACE FUNCTION rx_central_leituras() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo',
    'registro', 'chaves_api', 'agregados', 'cliente_sensivel',
    'prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
    'prosp_relatorio', 'prosp_buscas', 'prosp_publicos', 'prosp_publico',   -- sql/036
    'prosp_prompt_ver', 'prosp_prompt_texto',   -- sql/041
    'prosp_conversas',   -- sql/043
    'dem_lista', 'dem_link', 'dem_visita',   -- sql/056
    'cliente_painel_historico'];   -- sql/060
$$;


CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_nivel int;
  v_lembr text;   -- sql/048: lembrança do aparelho (DEC-109), no lugar do Face ID
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    -- sql/048 (DEC-109): sem Face ID. A página diz só se a Central já tem senha; a lembrança do aparelho vai pelo retomar.
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL));

  -- sql/048 (DEC-109): aparelho lembrado. A lembrança muda a cada uso; a página guarda a nova e avisa (lembranca_usada).
  ELSIF p_acao = 'retomar' THEN
    RETURN rx_central_retomar(d, v_ip, v_nav);
  ELSIF p_acao = 'lembranca_usada' THEN
    UPDATE central_lembrancas SET atual_pendente = NULL, anterior_ate = LEAST(anterior_ate, now())
     WHERE atual_hash = rx_central_sha(COALESCE(d->>'lembranca', '')) AND desativado_em IS NULL;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: lembra o aparelho, sem perguntar
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'telegram', s->>'telegram');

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
    PERFORM rx_central_aparelhos_desativar('senha_nova');   -- sql/048: os aparelhos lembrados também saem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    v_lembr := rx_central_lembrar((s->>'sessao_id')::bigint, v_ip, v_nav);   -- sql/048: este aparelho fica lembrado
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao', 'lembranca', v_lembr), 'telegram', s->>'telegram');
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    -- sql/048: "Sair" esquece também este aparelho (a página manda a lembrança dele).
    IF COALESCE((d->>'esquecer')::boolean, false) AND COALESCE(d->>'lembranca', '') <> '' THEN
      UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'sair' WHERE atual_hash = rx_central_sha(d->>'lembranca') AND desativado_em IS NULL;
    END IF;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_aparelhos_desativar('sair_todos');   -- sql/048: os aparelhos lembrados também saem
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  -- sql/048 (DEC-109): esquecer um aparelho lembrado (Segurança) e digitar a senha de novo (nível 3).
  ELSIF p_acao = 'aparelho_esquecer' THEN
    UPDATE central_lembrancas SET desativado_em = now(), motivo_fim = 'esquecido'
     WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END AND desativado_em IS NULL;
    PERFORM rx_central_registrar('aparelho_esquecido', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true),
      'telegram', '📱 Central RXSync: um aparelho lembrado foi esquecido (Segurança), em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'senha_reconfirmar' THEN
    r := rx_central_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF a.senha_hash IS NULL OR crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    UPDATE central_sessoes SET senha_em = now() WHERE id = v_sessao;
    UPDATE central_lembrancas SET senha_em = now() WHERE id = (SELECT lembranca_id FROM central_sessoes WHERE id = v_sessao);   -- sql/048
    PERFORM rx_central_registrar('senha_reconfirmada', '{}', v_ip, v_nav, v_sessao);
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
    -- sql/056 (DEC-125): ligar os links de demonstração é nível 2 e só depois da Política v17 publicada (chave só por SQL).
    IF k.chave = 'demo_links' AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_demo_links', d, 2);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF rx_central_cfg('demo_politica_v17') <> 'SIM' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'Os links de demonstração só ligam depois da Política de Privacidade v17 publicada (DEC-125).'));
      END IF;
    END IF;
    IF k.chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_' || k.chave, d, CASE WHEN k.chave = 'prosp_disparo' THEN 3 ELSE 2 END);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF k.chave = 'prosp_disparo' AND NOT rx_central_senha_recente(v_sessao) THEN   -- sql/041 (DEC-095)
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
          'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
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
    -- sql/041 (DEC-095): nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas.
    IF v_nivel = 3 AND NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
        'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
  END IF;

  -- sql/041 (DEC-096): ver o prompt inteiro, o prompt que uma resposta usou e "Testar conversa".
  IF p_acao IN ('prosp_prompt_ver', 'prosp_prompt_texto', 'prosp_simular') THEN
    RETURN rx_central_prosp_prompt(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/043 (DEC-098): Revisar conversas (leitura) e Sugerir melhorias (nível 2, já conferido acima).
  IF p_acao IN ('prosp_conversas', 'prosp_sugerir') THEN
    RETURN rx_central_prosp_conversas(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/059 (#67, DEC-131): enviar o histórico das conversas ao e-mail do cadastro (nível 2, já conferido acima).
  IF p_acao = 'conversas_enviar' THEN
    RETURN rx_central_conversas_enviar(d, v_sessao, v_ip, v_nav);
  END IF;

  -- sql/056 (DEC-125): Marketing › Demonstrações (as leituras e as edições; o nível já foi conferido acima).
  IF p_acao IN ('dem_lista', 'dem_link', 'dem_visita', 'dem_criar', 'dem_editar', 'dem_desativar', 'dem_reativar', 'dem_ver', 'dem_apagar') THEN
    RETURN rx_central_demonstracoes(p_acao, d, v_sessao, v_ip, v_nav);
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
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes'
    WHEN 'cliente_painel_historico' THEN 'tela_cliente_completa' END;   -- sql/060 (#184)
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
    WHEN 'agregados' THEN rx_central_tela_agregados()
    WHEN 'cliente_painel_historico' THEN jsonb_build_object('acessos', rx_painel_acessos(d->>'cliente_id', true)) END;   -- sql/060 (#184)
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;



-- ============================================================ 3) fim do link antigo do painel por uma chave (#139, DEC-137)

-- Começa SIM (o link antigo continua valendo, como hoje). Desligar é um toque na Central (Ajustes), quando as clínicas que
-- ainda entram pelo link tiverem criado a senha (o Telegram avisa "criou a senha"; J-23). Ligar de novo também é um toque.
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('painel_link_antigo', 'SIM', 'Painel: o link antigo (autoedicao.html?t=) ainda abre; desligue quando todas as clínicas tiverem criado a senha (#139)', 2, false)
ON CONFLICT (chave) DO NOTHING;

-- rx_painel_token copiada do sql/042. Mudança (sql/060): o token do link antigo só vale com a chave ligada. A sessão do
-- painel não muda; os workflows 10, 13 (pelo WhatsApp) e 26 leem o token interno no banco e não passam por aqui.
CREATE OR REPLACE FUNCTION rx_painel_token(p_sessao text, p_token text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_cli text := rx_painel_sessao_cliente(p_sessao); v text;
BEGIN
  IF v_cli IS NOT NULL THEN
    SELECT btrim(token_autoedicao) INTO v FROM cadastro WHERE cliente_id = v_cli AND btrim(token_autoedicao) <> '' ORDER BY row_number LIMIT 1;
    RETURN v;
  END IF;
  IF COALESCE(btrim(p_token), '') !~ '^[A-Za-z0-9]{28}$' THEN RETURN NULL; END IF;
  -- sql/060 (#139, DEC-137): o link antigo (?t=) só vale com a chave painel_link_antigo = SIM. O Jean desliga na Central
  -- quando as clínicas tiverem criado a senha; daí em diante, só a sessão do painel abre.
  IF rx_central_cfg('painel_link_antigo') <> 'SIM' THEN RETURN NULL; END IF;
  SELECT btrim(token_autoedicao) INTO v FROM cadastro WHERE btrim(token_autoedicao) = btrim(p_token) ORDER BY row_number LIMIT 1;
  RETURN v;
END $$;


-- ============================================================ 4) assinatura do Resend no /email-recebido (#71, DEC-138)

-- O Resend assina cada aviso (svix): cabeçalhos svix-id, svix-timestamp e svix-signature ("v1,<base64>", uma ou mais
-- separadas por espaço), HMAC-SHA256 de "id.timestamp.corpo" com o segredo do webhook ("whsec_<base64>"). A conta é feita
-- aqui, sobre o corpo cru (opção "Raw Body" do Webhook do 41), como a do Chatwoot (sql/052, DEC-119): o segredo fica em
-- config_segredos e nunca passa pelo n8n. Começa em "observar" (conta, avisa e segue); o Jean muda para "recusar" depois de
-- ver os e-mails de verdade passarem (README, "Segredo do webhook do Resend"). Avisos no Telegram: 1 vez por dia por motivo.
CREATE OR REPLACE FUNCTION rx_resend_assinatura(p_id text, p_hora text, p_corpo_b64 text, p_assinatura text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE
  v_seg text; v_modo text; v_motivo text; v_corpo bytea; v_chave bytea; v_calc text; v_avisar boolean := false;
  v_dia text := to_char(rx_central_hoje(), 'YYYY-MM-DD'); v_k text; v_seguir boolean;
BEGIN
  SELECT valor INTO v_seg FROM config_segredos WHERE nome = 'resend_webhook_segredo';
  SELECT valor INTO v_modo FROM config_segredos WHERE nome = 'resend_webhook_modo';
  v_modo := CASE WHEN lower(btrim(COALESCE(v_modo, ''))) = 'recusar' THEN 'recusar' ELSE 'observar' END;
  IF btrim(COALESCE(v_seg, '')) = '' THEN v_motivo := 'sem_segredo';
  ELSIF btrim(COALESCE(p_assinatura, '')) = '' OR btrim(COALESCE(p_hora, '')) = '' OR btrim(COALESCE(p_id, '')) = '' THEN v_motivo := 'sem_assinatura';
  ELSIF btrim(p_hora) !~ '^[0-9]{9,11}$' THEN v_motivo := 'hora_invalida';
  ELSIF abs(extract(epoch FROM now())::bigint - btrim(p_hora)::bigint) > 300 THEN v_motivo := 'fora_do_prazo';
  ELSIF COALESCE(p_corpo_b64, '') = '' THEN v_motivo := 'sem_corpo';
  ELSE
    BEGIN
      v_corpo := decode(p_corpo_b64, 'base64');
      v_chave := decode(regexp_replace(btrim(v_seg), '^whsec_', ''), 'base64');
    EXCEPTION WHEN others THEN v_motivo := 'corpo_ilegivel';
    END;
    IF v_motivo IS NULL THEN
      v_calc := encode(hmac(convert_to(btrim(p_id) || '.' || btrim(p_hora) || '.', 'UTF8') || v_corpo, v_chave, 'sha256'), 'base64');
      IF NOT EXISTS (SELECT 1 FROM regexp_split_to_table(btrim(p_assinatura), '\s+') s WHERE s = 'v1,' || v_calc) THEN
        v_motivo := 'assinatura_errada';
      END IF;
    END IF;
  END IF;
  v_seguir := v_motivo IS NULL OR v_motivo = 'sem_segredo' OR v_modo = 'observar';
  -- Contagem do dia (Adminer: SELECT chave, valor FROM estado_workflows WHERE workflow = '41_assinatura').
  v_k := COALESCE(v_motivo, 'ok');
  INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('41_assinatura', v_dia, jsonb_build_object(v_k, 1))
  ON CONFLICT (workflow, chave) DO UPDATE
    SET valor = estado_workflows.valor || jsonb_build_object(v_k, COALESCE((estado_workflows.valor->>v_k)::int, 0) + 1), atualizado_em = now();
  DELETE FROM estado_workflows WHERE workflow = '41_assinatura' AND atualizado_em < now() - interval '30 days';
  IF v_motivo IS NOT NULL THEN
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('resend_' || v_motivo, rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING true INTO v_avisar;
  END IF;
  RETURN jsonb_build_object('seguir', v_seguir, 'motivo', COALESCE(v_motivo, 'ok'), 'modo', v_modo, 'avisar', COALESCE(v_avisar, false),
    'texto', CASE
      WHEN v_motivo IS NULL THEN ''
      WHEN v_motivo = 'sem_segredo' THEN '🔐 Webhook do Resend (workflow 41): o segredo ainda não foi cadastrado (config_segredos, '
        || 'resend_webhook_segredo). Os e-mails seguem sem conferir a assinatura. Roteiro no README ("Segredo do webhook do Resend").'
      ELSE '🔐 Webhook do Resend (workflow 41): aviso de e-mail com ' || CASE v_motivo
          WHEN 'sem_assinatura' THEN 'a assinatura faltando'
          WHEN 'hora_invalida' THEN 'a hora da assinatura ilegível'
          WHEN 'fora_do_prazo' THEN 'a assinatura de mais de 5 minutos'
          WHEN 'sem_corpo' THEN 'o corpo cru faltando (a opção "Raw Body" do Webhook do 41)'
          WHEN 'corpo_ilegivel' THEN 'o corpo ou o segredo ilegível'
          ELSE 'a assinatura errada' END
        || CASE WHEN v_modo = 'recusar' THEN '. Foi descartado.'
                ELSE '. Modo observar: seguiu como antes. Se isso aparecer com os e-mails de verdade, NÃO mude para recusar.' END
        || ' Aviso 1 vez por dia; a contagem do dia está em estado_workflows (41_assinatura).'
    END);
END $$;

-- ============================================================ 5) limite da API com trava (C-09, #160; DEC-139)

-- rx_api_autorizar copiada do sql/029. Mudança (sql/060): a linha da chave travada (FOR UPDATE).
CREATE OR REPLACE FUNCTION rx_api_autorizar(p_chave text, p_acao text) RETURNS json
LANGUAGE plpgsql AS $$
DECLARE
  v_acao   text := left(COALESCE(p_acao, ''), 60);
  v_k      api_chaves%ROWTYPE;
  v_erro   text := '';
  v_uso    bigint;
BEGIN
  -- sql/060 (C-09, DEC-139): a chave fica travada até o fim da transação; dois pedidos ao mesmo tempo contam um depois
  -- do outro e não passam juntos pelo limite por minuto e por dia.
  SELECT * INTO v_k FROM api_chaves k
  WHERE k.hash = encode(sha256(convert_to(COALESCE(p_chave, ''), 'UTF8')), 'hex') AND k.revogada_em IS NULL FOR UPDATE;
  IF NOT FOUND THEN
    INSERT INTO api_uso (chave_id, cliente_id, acao, resultado) VALUES (NULL, NULL, v_acao, 'chave');
    RETURN json_build_object('ok', false, 'erro', 'chave');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = v_k.cliente_id
                   AND rx_plano_enterprise(c.plano) AND upper(btrim(COALESCE(c.ativo, ''))) = 'SIM') THEN
    v_erro := 'plano';
  ELSIF (SELECT count(*) FROM api_uso u WHERE u.chave_id = v_k.id AND u.resultado = 'ok' AND u.criado_em > now() - interval '1 minute') >= v_k.limite_minuto
     OR (SELECT count(*) FROM api_uso u WHERE u.chave_id = v_k.id AND u.resultado = 'ok' AND u.criado_em > now() - interval '1 day') >= v_k.limite_dia THEN
    v_erro := 'limite';
  END IF;

  INSERT INTO api_uso (chave_id, cliente_id, acao, resultado) VALUES (v_k.id, v_k.cliente_id, v_acao, CASE WHEN v_erro = '' THEN 'ok' ELSE v_erro END)
  RETURNING id INTO v_uso;
  IF v_erro <> '' THEN
    RETURN json_build_object('ok', false, 'erro', v_erro);
  END IF;
  UPDATE api_chaves SET ultimo_uso_em = now() WHERE id = v_k.id;
  RETURN json_build_object('ok', true, 'cliente_id', v_k.cliente_id, 'chave_id', v_k.id, 'uso_id', v_uso);
EXCEPTION WHEN others THEN
  RETURN json_build_object('ok', false, 'erro', 'interno');
END;
$$;

-- ============================================================ 6) intervalo entre mensagens da clínica: 90 s, num lugar só (#82, DEC-140)

-- Cópia do sql/022. Mudança (sql/060): o mínimo oficial passa a ser 90 segundos (antes, 60), aqui e só aqui: o 14 pede 90 e
-- o 28, de 90 a 180 (sorteado); nenhum caminho manda duas mensagens iniciadas pela clínica com menos de 90 s.
CREATE OR REPLACE FUNCTION rx_reservar_envio(p_cliente_id text, p_min_seg int) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO clinica_ultimo_envio AS u (cliente_id, enviado_em) VALUES (p_cliente_id, clock_timestamp())
  ON CONFLICT (cliente_id) DO UPDATE SET enviado_em = clock_timestamp()
  WHERE u.enviado_em <= clock_timestamp() - make_interval(secs => GREATEST(COALESCE(p_min_seg, 90), 90));   -- sql/060: 90 s
  RETURN FOUND;
END $$;
COMMENT ON TABLE clinica_ultimo_envio IS 'Quando a clínica mandou a última mensagem iniciada por ela (relacionamento, API): nunca duas com menos de 90 s (rx_reservar_envio, sql/060, DEC-140).';

-- ============================================================ 7) publicação: o último commit publicado e só os SQL que faltam (#144, DEC-141)

-- O workflow 00 (só com o DEPLOY_TOKEN e a prova do GitHub de que vem da main) responde dois pedidos da Action
-- "Publicar no banco e no n8n", além do SQL de sempre:
--   estado: o último commit publicado com sucesso e os SQL já aplicados (nome e resumo md5), para a Action mandar só os
--     SQL que faltam e publicar os workflows que mudaram desde aquele commit (o que ficou para trás numa publicação que
--     falhou entra na seguinte);
--   publicado: grava o commit, só depois de todas as etapas darem certo.
-- O commit fica em estado_workflows ('00_publicacao', 'ultimo_commit'), com a data.
CREATE OR REPLACE FUNCTION rx_publicacao(p_token text, p_acao text, p_commit text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  IF COALESCE(p_token, '') = '' OR NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'deploy_token' AND valor = p_token) THEN
    RAISE EXCEPTION 'Token de publicação inválido (confira o secret DEPLOY_TOKEN no GitHub).';
  END IF;
  IF p_acao = 'estado' THEN
    RETURN jsonb_build_object(
      'ultimo_commit', (SELECT valor->>'commit' FROM estado_workflows WHERE workflow = '00_publicacao' AND chave = 'ultimo_commit'),
      'aplicados', (SELECT COALESCE(jsonb_object_agg(arquivo, hash), '{}'::jsonb) FROM deploy_sql))::text;
  ELSIF p_acao = 'publicado' THEN
    IF COALESCE(p_commit, '') !~ '^[0-9a-f]{40}$' THEN RAISE EXCEPTION 'Commit inválido.'; END IF;
    INSERT INTO estado_workflows (workflow, chave, valor, atualizado_em) VALUES ('00_publicacao', 'ultimo_commit', jsonb_build_object('commit', p_commit), now())
    ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
    RETURN 'gravado';
  END IF;
  RAISE EXCEPTION 'Pedido de publicação inválido.';
END $$;

-- ============================================================ 8) Termos: só a v6 (#169, DEC-142)

-- Cópia do sql/050. Mudança (sql/060): a v5 deixa de ser aceita na senha e no aceite do painel; o site manda a v6 desde o
-- rxsync #59 (#152). Os aceites já gravados com a v5 continuam valendo como prova do que a clínica viu.
CREATE OR REPLACE FUNCTION rx_termos_vigente() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('versao', '2026-10-v6', 'aceitas', jsonb_build_array('2026-10-v6'),   -- sql/060: só a v6
    'clientes_desde', '2026-11-20', 'clientes_desde_texto', '20 de novembro de 2026');
$$;
