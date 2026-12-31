-- sql/081: o onboarding em listas, o painel pronto no fim do onboarding e o tour do painel (#225, itens 18, 21 e 23).
-- O que é:
--   1) cadastro.onboarding_listas: as listas do formulário de configuração (tipos de consulta com duração e valor, formas
--      de pagamento, convênios, quem atende, o que atendem e o que não fazem), guardadas como vieram. O workflow 22 monta
--      com elas os mesmos textos de antes (a assistente continua lendo os textos);
--   2) rx_onboarding_preparar: no fim do onboarding, o painel fica pronto para a clínica criar a senha (o token do painel,
--      que antes só nascia no workflow 23, no teste ou no go-live, e o dono em painel_usuarios). Sem o token, "Criar a
--      senha" respondia como se o e-mail não existisse e nenhum e-mail saía (#225, item 21). Com a "Agenda por médico"
--      liberada (Gestão e o teste grátis, rx_recursos), cria os médicos de "Quem atende" e os tipos de consulta
--      (DEC-177, decisão do Jean D8);
--   3) painel_usuarios.tour e rx_painel_tour: o tour guiado do painel, por pessoa (o que cada uma já viu, pulou ou deixou
--      para depois), lido e gravado pela sessão (workflow 29, ações tour_ler e tour_marcar; DEC-178).
--   4) rx_painel_acao_nivel de novo (copiada do sql/078, a versão em vigor), com tour_ler e tour_marcar para todos.
-- Quem usa: workflow 22 (rx_onboarding_preparar) e workflow 29 (rx_painel_tour, rx_painel_acao_nivel).
-- Pode rodar de novo: ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS onboarding_listas text NOT NULL DEFAULT ''; -- as listas do formulário de configuração, em JSON (vazio = formulário antigo, só texto)
COMMENT ON COLUMN cadastro.onboarding_listas IS 'As listas do formulário de configuração (tipos de consulta, formas de pagamento, convênios, quem atende, o que atendem e o que não fazem), em JSON, como vieram; os textos que a assistente lê são montados delas pelo workflow 22 (sql/081, #225).';

ALTER TABLE painel_usuarios ADD COLUMN IF NOT EXISTS tour jsonb NOT NULL DEFAULT '{}'; -- o tour do painel desta pessoa: {"tela": "visto" | "pulado" | "depois"}
COMMENT ON COLUMN painel_usuarios.tour IS 'Tour guiado do painel (DEC-178): para cada tela, "visto", "pulado" ou "depois". Gravado pela rx_painel_tour (workflow 29). Vazio = nunca viu.';

-- O painel pronto no fim do onboarding (#225, item 21) e os médicos e tipos (item 18, DEC-177).
CREATE OR REPLACE FUNCTION rx_onboarding_preparar(p_cliente text, p_listas jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; dono jsonb; v_med int := 0; v_tip int := 0; nomes text[]; nm text; m bigint; t jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false); END IF;
  IF btrim(COALESCE(c.token_autoedicao, '')) = '' THEN
    UPDATE cadastro SET token_autoedicao = rx_token_28() WHERE cliente_id = p_cliente;
  END IF;
  dono := rx_painel_dono(p_cliente);
  IF COALESCE((rx_recursos(c) ->> 'medicos')::boolean, false) AND jsonb_typeof(p_listas -> 'tipos') = 'array'
     AND jsonb_array_length(p_listas -> 'tipos') > 0 THEN
    nomes := ARRAY(SELECT left(btrim(x), 120) FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(p_listas -> 'profissionais') = 'array' THEN p_listas -> 'profissionais' ELSE '[]' END) x
                    WHERE btrim(x) <> '' LIMIT 30);
    IF cardinality(nomes) = 0 THEN nomes := ARRAY[COALESCE(NULLIF(left(btrim(c.nome_exibicao), 120), ''), 'Atendimento')]; END IF;
    FOREACH nm IN ARRAY nomes LOOP
      m := NULL;
      SELECT id INTO m FROM medicos WHERE cliente_id = p_cliente AND ativo AND lower(nome) = lower(nm) ORDER BY id LIMIT 1;
      IF m IS NULL THEN
        INSERT INTO medicos (cliente_id, nome) VALUES (p_cliente, nm) RETURNING id INTO m;
        v_med := v_med + 1;
      END IF;
      FOR t IN SELECT * FROM jsonb_array_elements(p_listas -> 'tipos') LOOP
        CONTINUE WHEN btrim(COALESCE(t ->> 'nome', '')) = '' OR COALESCE(t ->> 'duracao_min', '') !~ '^\d{1,3}$'
                  OR (t ->> 'duracao_min')::int NOT BETWEEN 5 AND 480;
        CONTINUE WHEN EXISTS (SELECT 1 FROM tipos_consulta WHERE medico_id = m AND ativo AND lower(nome) = lower(btrim(t ->> 'nome')));
        INSERT INTO tipos_consulta (cliente_id, medico_id, nome, duracao_min, valor)
        VALUES (p_cliente, m, left(btrim(t ->> 'nome'), 80), (t ->> 'duracao_min')::int,
                CASE WHEN COALESCE(t ->> 'valor', '') ~ '^\d{1,6}(\.\d{1,2})?$' AND (t ->> 'valor')::numeric > 0 AND (t ->> 'valor')::numeric <= 100000
                     THEN (t ->> 'valor')::numeric END);
        v_tip := v_tip + 1;
      END LOOP;
    END LOOP;
    IF v_med + v_tip > 0 THEN UPDATE cadastro SET func_medicos = 'SIM' WHERE cliente_id = p_cliente; END IF;
  END IF;
  RETURN jsonb_build_object('ok', true, 'painel', NOT (dono ? 'motivo'), 'motivo', dono ->> 'motivo', 'email', dono ->> 'email',
                            'medicos', v_med, 'tipos', v_tip);
END $$;
COMMENT ON FUNCTION rx_onboarding_preparar(text, jsonb) IS 'Fim do onboarding (workflow 22, sql/081, #225): cria o token do painel e o dono (a clínica já pode criar a senha) e, com a Agenda por médico liberada, os médicos e os tipos de consulta das listas (DEC-177). Pode rodar de novo: não repete médico nem tipo com o mesmo nome.';

-- O tour do painel (DEC-178): tour_ler devolve o que a pessoa já viu; tour_marcar grava uma tela ("visto", "pulado",
-- "depois") ou recomeça tudo (tela "*" com "rever").
CREATE OR REPLACE FUNCTION rx_painel_tour(p_acao text, p_sessao text, p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE u painel_usuarios; v_tela text := left(COALESCE(p_dados ->> 'tela', ''), 40); v_estado text := COALESCE(p_dados ->> 'estado', '');
BEGIN
  u := rx_painel_pessoa(p_sessao);
  IF u.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
  IF p_acao = 'tour_ler' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tour', u.tour)); END IF;
  IF p_acao <> 'tour_marcar' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.')); END IF;
  IF v_tela = '*' AND v_estado = 'rever' THEN
    UPDATE painel_usuarios SET tour = '{}' WHERE id = u.id;
  ELSIF v_tela ~ '^[a-z_/]{2,40}$' AND v_estado IN ('visto', 'pulado', 'depois') THEN
    UPDATE painel_usuarios SET tour = tour || jsonb_build_object(v_tela, v_estado) WHERE id = u.id;
  ELSIF v_tela = '*' AND v_estado = 'pulado' THEN
    UPDATE painel_usuarios SET tour = tour || '{"*": "pulado"}' WHERE id = u.id;
  ELSE
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Tela ou estado inválido.'));
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tour', (SELECT tour FROM painel_usuarios WHERE id = u.id)));
END $$;
COMMENT ON FUNCTION rx_painel_tour(text, text, jsonb) IS 'Tour guiado do painel (DEC-178, sql/081): tour_ler e tour_marcar pela sessão da pessoa (workflow 29). Só grava o estado de cada tela; nenhum dado da clínica.';

-- rx_painel_acao_nivel copiada do sql/078; mudança: tour_ler e tour_marcar (todos).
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
      -- 24: desmarcar "vista" e desfazer o cancelamento (sql/066, S10 e S13)
      'agenda_visto_desfazer', 'agenda_cancelar_desfazer',
      -- 24: "Precisam de você" em Hoje (sql/067, S3)
      'agenda_chamados', 'agenda_chamado_resolver',
      -- 24: "Chegou" e "Faltou" numa consulta que já passou (sql/075, S4)
      'agenda_comparecimento',
      -- 24: as perguntas frequentes da assistente (sql/076, S2)
      'faq_listar', 'faq_salvar',
      -- 24: a conversa da consulta, só leitura (sql/077, S5)
      'agenda_conversa',
      'paciente_listar', 'paciente_ver', 'paciente_salvar', 'paciente_duplicados', 'paciente_juntar', 'paciente_excluir',
      'paciente_nao_contatar', 'paciente_importar', 'paciente_importacao_desfazer', 'paciente_importacoes',
      -- 12: integração da agenda (Reservio)
      'integracao_status', 'integracao_conectar', 'integracao_configurar', 'integracao_atualizar_opcoes',
      'integracao_sincronizar', 'integracao_desconectar',
      -- 12: os horários livres do Reservio e "Já fiz no Reservio" (sql/078, DEC-173)
      'integracao_horarios', 'integracao_pendencia_resolver',
      -- 23: situação do WhatsApp e o teste
      'conexao_status', 'conexao_testar', 'conexao_whatsapp',
      -- 32: situação do Asaas da clínica
      'asaas_situacao',
      -- 29: os Termos (a equipe só vê)
      'termos_estado',
      -- 13: recado aos pacientes pelo assistente do painel (sql/052, decisão do Jean de 20/10/2026)
      'assistente_recado',
      -- 29: pausar e retomar a assistente (sql/060, #183, DEC-136)
      'assistente_estado', 'assistente_pausar', 'assistente_retomar',
      -- 29: o tour do painel, por pessoa (sql/081, DEC-178)
      'tour_ler', 'tour_marcar'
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
