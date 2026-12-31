-- RXSync: "Precisam de você" em Hoje (S3 da #203): o paciente que pediu uma pessoa ou teve urgência aparece no painel.
-- O que é:
--   1) atendimento_chamados: cada vez que a assistente aciona a equipe (ferramenta acionar_equipe do workflow 10), uma
--      linha com a conversa, o tipo (urgência ou pediu uma pessoa), o nome que o paciente disse, o telefone (só dígitos),
--      o motivo em 1 ou 2 frases (o mesmo do aviso no WhatsApp de avisos, sem diagnóstico) e se o aviso chegou. Uma linha
--      aberta por conversa: se o paciente chamar de novo, a mesma linha é atualizada (urgência nunca volta a atendimento).
--      O ambiente de teste do painel não grava;
--   2) rx_chamado_registrar (workflow 10, nunca dá erro), rx_chamados_painel (os abertos das últimas 48 horas, até 20) e
--      rx_chamado_resolver (a equipe toca em "Resolvido"; guarda quem e quando), chamadas pelo workflow 24 nas ações
--      agenda_chamados e agenda_chamado_resolver;
--   3) rx_painel_acao_nivel com as duas ações novas, para todos (equipe e dono);
--   4) rx_limpeza_prazos (workflow 03): os chamados saem 30 dias depois e na hora em que a clínica fica com os dados
--      apagados. O aviso no WhatsApp de avisos continua igual.
-- Quem usa: workflows 10 (grava), 24 (lê e resolve) e 03 (limpa).
-- Pode rodar de novo sem problema: CREATE TABLE/INDEX IF NOT EXISTS e CREATE OR REPLACE FUNCTION.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_painel_acao_nivel (sql/066) e
--   rx_limpeza_prazos (sql/065); só os trechos marcados "sql/067" mudam.
-- Revert: rodar de novo a rx_painel_acao_nivel do sql/066 e a rx_limpeza_prazos do sql/065 (a tabela e as funções novas
--   podem ficar; o 10 e o 24 antigos não as usam).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) a tabela

CREATE TABLE IF NOT EXISTS atendimento_chamados (
  id            bigserial   PRIMARY KEY,                -- número do chamado
  cliente_id    text        NOT NULL,                   -- a clínica
  conversa_id   bigint,                                 -- a conversa no Chatwoot (para não repetir a linha)
  conta_id      bigint      NOT NULL DEFAULT 1,         -- a conta do Chatwoot
  urgente       boolean     NOT NULL DEFAULT false,     -- true = sinal de urgência; false = pediu uma pessoa (ou assunto da equipe)
  nome_paciente text        NOT NULL DEFAULT '',        -- o nome que o paciente disse na conversa (pode ser vazio)
  telefone      text        NOT NULL DEFAULT '',        -- o telefone do paciente, só dígitos
  motivo        text        NOT NULL DEFAULT '',        -- 1 ou 2 frases, as mesmas do aviso no WhatsApp de avisos (até 300 letras)
  aviso_enviado boolean     NOT NULL DEFAULT true,      -- o aviso chegou ao WhatsApp de avisos?
  criado_em     timestamptz NOT NULL DEFAULT now(),     -- o primeiro pedido desta conversa
  atualizado_em timestamptz NOT NULL DEFAULT now(),     -- o último pedido (o paciente chamou de novo)
  resolvido_em  timestamptz,                            -- quando a equipe tocou em "Resolvido" (vazio = aberto)
  resolvido_por bigint                                  -- quem tocou (painel_usuarios.id; vazio = pelo link antigo)
);
COMMENT ON TABLE atendimento_chamados IS 'Pedidos de uma pessoa e urgências que a assistente passou à equipe (S3, sql/067): "Precisam de você" em Hoje. Gravados pelo 10, lidos e resolvidos pelo 24; saem em 30 dias (03).';
COMMENT ON COLUMN atendimento_chamados.id IS 'Número do chamado.';
COMMENT ON COLUMN atendimento_chamados.cliente_id IS 'A clínica.';
COMMENT ON COLUMN atendimento_chamados.conversa_id IS 'A conversa no Chatwoot; uma linha aberta por conversa.';
COMMENT ON COLUMN atendimento_chamados.conta_id IS 'A conta do Chatwoot.';
COMMENT ON COLUMN atendimento_chamados.urgente IS 'true = sinal de urgência; false = pediu uma pessoa ou assunto que exige a equipe.';
COMMENT ON COLUMN atendimento_chamados.nome_paciente IS 'O nome que o paciente disse na conversa (pode ser vazio).';
COMMENT ON COLUMN atendimento_chamados.telefone IS 'O telefone do paciente, só dígitos.';
COMMENT ON COLUMN atendimento_chamados.motivo IS 'O motivo em 1 ou 2 frases, o mesmo do aviso no WhatsApp de avisos (sem diagnóstico; até 300 letras).';
COMMENT ON COLUMN atendimento_chamados.aviso_enviado IS 'Se o aviso chegou ao WhatsApp de avisos da clínica.';
COMMENT ON COLUMN atendimento_chamados.criado_em IS 'O primeiro pedido desta conversa.';
COMMENT ON COLUMN atendimento_chamados.atualizado_em IS 'O último pedido (o paciente chamou de novo).';
COMMENT ON COLUMN atendimento_chamados.resolvido_em IS 'Quando a equipe tocou em "Resolvido" no painel (vazio = aberto).';
COMMENT ON COLUMN atendimento_chamados.resolvido_por IS 'Quem tocou em "Resolvido" (painel_usuarios.id; vazio = pelo link antigo).';
CREATE INDEX IF NOT EXISTS atendimento_chamados_abertos ON atendimento_chamados (cliente_id, criado_em) WHERE resolvido_em IS NULL;

-- ============================================================ 2) gravar, listar e resolver

-- Workflow 10 (depois do aviso à equipe): grava ou atualiza o chamado aberto da conversa. Nunca dá erro (o atendimento
-- do paciente não depende disso). Devolve true quando gravou.
CREATE OR REPLACE FUNCTION rx_chamado_registrar(p_cliente text, p_conversa bigint, p_conta bigint, p_urgente boolean,
  p_nome text, p_telefone text, p_motivo text, p_aviso boolean) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_id bigint; v_cli text := btrim(COALESCE(p_cliente, ''));
BEGIN
  IF v_cli = '' OR NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = v_cli) THEN RETURN false; END IF;
  SELECT id INTO v_id FROM atendimento_chamados
   WHERE cliente_id = v_cli AND resolvido_em IS NULL AND p_conversa IS NOT NULL AND conversa_id = p_conversa
     AND criado_em > now() - interval '48 hours' ORDER BY id DESC LIMIT 1;
  IF v_id IS NOT NULL THEN
    UPDATE atendimento_chamados SET urgente = urgente OR COALESCE(p_urgente, false),
           motivo = COALESCE(NULLIF(left(btrim(COALESCE(p_motivo, '')), 300), ''), motivo),
           nome_paciente = COALESCE(NULLIF(left(btrim(COALESCE(p_nome, '')), 120), ''), nome_paciente),
           aviso_enviado = COALESCE(p_aviso, true), atualizado_em = now()
     WHERE id = v_id;
  ELSE
    INSERT INTO atendimento_chamados (cliente_id, conversa_id, conta_id, urgente, nome_paciente, telefone, motivo, aviso_enviado)
    VALUES (v_cli, p_conversa, COALESCE(p_conta, 1), COALESCE(p_urgente, false), left(btrim(COALESCE(p_nome, '')), 120),
            left(regexp_replace(COALESCE(p_telefone, ''), '\D', '', 'g'), 20), left(btrim(COALESCE(p_motivo, '')), 300), COALESCE(p_aviso, true));
  END IF;
  RETURN true;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_chamado_registrar: %', SQLERRM;
  RETURN false;
END $$;

-- Workflow 24 (agenda_chamados): os chamados abertos das últimas 48 horas, do mais urgente e mais antigo para o mais novo.
CREATE OR REPLACE FUNCTION rx_chamados_painel(p_cliente text) RETURNS json LANGUAGE sql STABLE AS $$
  SELECT COALESCE(json_agg(json_build_object('id', h.id, 'urgente', h.urgente, 'nome_paciente', h.nome_paciente, 'telefone', h.telefone,
           'motivo', h.motivo, 'aviso_enviado', h.aviso_enviado, 'criado_em', h.criado_em, 'atualizado_em', h.atualizado_em)
           ORDER BY h.urgente DESC, h.criado_em), '[]'::json)
    FROM (SELECT * FROM atendimento_chamados WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND resolvido_em IS NULL
            AND criado_em > now() - interval '48 hours' ORDER BY urgente DESC, criado_em LIMIT 20) h;
$$;

-- Workflow 24 (agenda_chamado_resolver): a equipe toca em "Resolvido". Só o chamado aberto da própria clínica; quem
-- resolveu vem da sessão do painel (vazio pelo link antigo).
CREATE OR REPLACE FUNCTION rx_chamado_resolver(p_cliente text, p_id bigint, p_sessao text) RETURNS json LANGUAGE plpgsql AS $$
DECLARE v_quem bigint := (rx_painel_pessoa(p_sessao)).id;
BEGIN
  UPDATE atendimento_chamados SET resolvido_em = now(), resolvido_por = v_quem
   WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND id = p_id AND resolvido_em IS NULL;
  RETURN json_build_object('ok', FOUND);
END $$;

-- ============================================================ 3) as ações novas no nível do painel

-- (cópia do sql/066; sql/067: agenda_chamados e agenda_chamado_resolver, para todos)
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

-- ============================================================ 4) os chamados na limpeza do dia (03)

-- Prazos do sistema que o workflow 03 apaga todo dia.
-- (cópia do sql/065; sql/067: os chamados de "Precisam de você", 30 dias)
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int; v_cad int; v_cham int;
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
  -- sql/065 (#190, DEC-168): os dados pessoais do cadastro, 5 anos depois do fim do contrato ou do teste.
  v_cad := rx_cadastro_cinco_anos();
  -- sql/067 (S3): os chamados de "Precisam de você" saem 30 dias depois, e na hora em que a clínica fica com os dados apagados.
  DELETE FROM atendimento_chamados h WHERE h.criado_em < now() - interval '30 days'
     OR EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = h.cliente_id AND btrim(COALESCE(c.status, '')) = 'Dados apagados');
  GET DIAGNOSTICS v_cham = ROW_COUNT;
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'chamados', v_cham, 'demo', demo_limpar());
END $$;
