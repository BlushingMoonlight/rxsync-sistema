SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/149 · O programa de indicação, parte 3 (DEC-299): o código no criar a conta, a conferência no pagar, a página
-- "Indicar uma clínica" e o mês grátis em Plano e pagamento (o 24), os Termos v13 e a Política v32. Tudo desligado.
-- O que é:
--   1) rx_indicacao_vale_para: o código de uma clínica vale? Só com a chave indicacao_ligada (sql/147) ou, no Asaas de
--      testes, para a clínica de teste da cobrança (cobranca_teste_cliente): é o plano de testes do sandbox. Nenhuma
--      clínica de verdade ganha indicação antes de ligar;
--   2) rx_conta_pedir (o 20, conta_pedir): o código do link (dados.indicacao) fica no lead (cadastro.indicacao_recebida),
--      se for de uma clínica que pode indicar; fica o primeiro (Q-IND-16); código errado não dá erro (Q-IND-8);
--   3) rx_conta_confirmar (o 20, conta_confirmar): a conta nasce com a indicação (Em teste) ou, se o WhatsApp ou o e-mail
--      batem com os de quem indicou, Para conferir, com o aviso (Q-IND-1);
--   4) rx_conta_pagar (o 24, assinatura_escolher_plano): o CPF ou CNPJ de quem paga bate com o de quem indicou? Para
--      conferir, com o aviso; o pagar segue igual;
--   5) rx_indicacao_painel: o que o painel mostra (só o dono): o link, os meses grátis e as indicações (o nome e a data só
--      depois do pagamento; o motivo do Não valeu nunca, Q-IND-7); o 24 lê no "Ler cadastros";
--   6) os Termos v13 (termos_versoes: o 25 avisa os clientes por e-mail, 30 dias antes de valer; o Anexo V e, pela
--      DEC-302, a desistência em 7 dias por liberalidade e o "Sobre a clínica" na 9.2) e a Política v32
--      (rx_politica_vigente);
--   5b) rx_painel_acao_nivel: a assinatura_indicacao só para o dono;
--   7) os lugares do painel do assistente da Central, com Conta › Indicar uma clínica (gerados).
-- Quem usa: o workflow 20 (rx_conta, sem mudar nó) e o 24 ("Ler cadastros", "Achar pelo token", "Preparar assinatura",
--   "Resumo da assinatura" e "Porteiro": a ação assinatura_indicacao, só o dono); o 06 (o prompt).
-- Pode rodar de novo: sim (CREATE OR REPLACE, ON CONFLICT e a troca de nome feita uma vez só).
-- =====================================================================================================================

-- ============================================================ 1) o código vale?
CREATE OR REPLACE FUNCTION rx_indicacao_vale_para(p_quem text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_indicacao_ligada()
      OR (COALESCE(rx_central_cfg('asaas_ambiente'), '') <> 'producao' AND COALESCE(p_quem, '') <> ''
          AND p_quem = COALESCE(rx_central_cfg('cobranca_teste_cliente'), ''));
$$;
COMMENT ON FUNCTION rx_indicacao_vale_para(text) IS 'A indicação vale para esta clínica (quem indica)? A chave indicacao_ligada ou, no Asaas de testes, só a clínica de teste da cobrança (sql/149).';

-- A clínica dona de um código, se ela pode indicar e o programa vale para ela.
CREATE OR REPLACE FUNCTION rx_indicacao_quem(p_codigo text) RETURNS cadastro LANGUAGE sql STABLE AS $$
  SELECT q.* FROM cadastro q
   WHERE upper(regexp_replace(COALESCE(p_codigo, ''), '[^A-Za-z0-9]', '', 'g')) ~ '^[A-HJ-NP-Z2-9]{6}$'
     AND q.indicacao_codigo = upper(regexp_replace(p_codigo, '[^A-Za-z0-9]', '', 'g'))
     AND rx_indicacao_pode_indicar(q) AND rx_indicacao_vale_para(q.cliente_id)
   ORDER BY q.row_number LIMIT 1;
$$;
COMMENT ON FUNCTION rx_indicacao_quem(text) IS 'A clínica dona do código de indicação, se ela pode indicar e a indicação vale para ela; senão, uma linha vazia (sql/149).';

-- Para conferir: grava o estado, o motivo e o que bate, e avisa na Central (Financeiro).
CREATE OR REPLACE FUNCTION rx_indicacao_para_conferir(p_id bigint, p_bate jsonb, p_onde text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i indicacoes; v_motivo text := rx_indicacao_motivo_bate(p_bate); b cadastro;
BEGIN
  IF v_motivo IS NULL THEN RETURN; END IF;
  UPDATE indicacoes SET estado = 'conferir', motivo = v_motivo, conferir_desde = now(), detalhe = detalhe || jsonb_build_object('bate', p_bate)
   WHERE id = p_id AND estado = 'em_teste' RETURNING * INTO i;
  IF i.id IS NULL THEN RETURN; END IF;
  SELECT * INTO b FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
  PERFORM rx_central_aviso_gravar('financeiro', 'indicacao_conferir', i.indicado,
    '🔎 Indicação para conferir: ' || COALESCE(rx_central_nome(b), i.indicado) || ' (' || i.indicado || ') tem ' || CASE v_motivo WHEN 'mesmo_documento' THEN 'o mesmo CNPJ ou CPF'
      WHEN 'mesmo_whatsapp' THEN 'o mesmo WhatsApp' WHEN 'mesmo_email' THEN 'o mesmo e-mail' ELSE 'o mesmo cliente no Asaas' END
      || ' de quem indicou (' || p_onde || '). Veja em Financeiro › "Ver as indicações".');
END $$;
COMMENT ON FUNCTION rx_indicacao_para_conferir(bigint, jsonb, text) IS 'Passa a indicação em teste a Para conferir quando algo bate com quem indicou, com o aviso na Central (sql/149, Q-IND-1).';

-- ============================================================ 2) a 3) e 4): as funções de antes com outro nome (uma vez só)
DO $$ BEGIN
  IF to_regprocedure('rx_conta_pedir_ind(jsonb, text, text)') IS NULL THEN
    ALTER FUNCTION rx_conta_pedir(jsonb, text, text) RENAME TO rx_conta_pedir_ind;
  END IF;
  IF to_regprocedure('rx_conta_confirmar_ind(jsonb, text, text)') IS NULL THEN
    ALTER FUNCTION rx_conta_confirmar(jsonb, text, text) RENAME TO rx_conta_confirmar_ind;
  END IF;
  IF to_regprocedure('rx_conta_pagar_ind(text, jsonb)') IS NULL THEN
    ALTER FUNCTION rx_conta_pagar(text, jsonb) RENAME TO rx_conta_pagar_ind;
  END IF;
END $$;
COMMENT ON FUNCTION rx_conta_pedir_ind(jsonb, text, text) IS 'O criar a conta, passo 1, até o sql/139 (sem mudança, com outro nome desde o sql/149): a rx_conta_pedir parte dele.';
COMMENT ON FUNCTION rx_conta_confirmar_ind(jsonb, text, text) IS 'O criar a conta, passo 2, até o sql/139 (sem mudança, com outro nome desde o sql/149): a rx_conta_confirmar parte dele.';
COMMENT ON FUNCTION rx_conta_pagar_ind(text, jsonb) IS 'O pagar do cadastro progressivo até o sql/137 (sem mudança, com outro nome desde o sql/149): a rx_conta_pagar parte dele.';

-- 2) O código fica no lead (o primeiro fica, Q-IND-16). A resposta da página não muda: nada diz se o código vale.
CREATE OR REPLACE FUNCTION rx_conta_pedir(p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := rx_conta_pedir_ind(p_dados, p_ip, p_nav); k conta_codigos; q cadastro;
BEGIN
  IF COALESCE((r->'resposta'->>'ok')::boolean, false) AND COALESCE(r->>'codigo_id', '') ~ '^\d+$'
     AND COALESCE(p_dados->>'indicacao', '') <> '' THEN
    SELECT * INTO k FROM conta_codigos WHERE id = (r->>'codigo_id')::bigint AND fim = '';
    q := rx_indicacao_quem(p_dados->>'indicacao');
    IF k.id IS NOT NULL AND q.cliente_id IS NOT NULL AND q.cliente_id <> k.cliente_id THEN
      UPDATE cadastro SET indicacao_recebida = q.indicacao_codigo
       WHERE cliente_id = k.cliente_id AND indicacao_recebida = '';
    END IF;
  END IF;
  RETURN r;
END $$;
COMMENT ON FUNCTION rx_conta_pedir(jsonb, text, text) IS 'Criar a conta, passo 1 (workflow 20, conta_pedir): a rx_conta_pedir_ind e, desde o sql/149 (DEC-299), o código de indicação do link (dados.indicacao) no lead, se vale (rx_indicacao_quem); fica o primeiro; a resposta não muda.';

-- 3) A conta nasce com a indicação.
CREATE OR REPLACE FUNCTION rx_conta_confirmar(p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := rx_conta_confirmar_ind(p_dados, p_ip, p_nav); c cadastro; q cadastro; v_id bigint;
BEGIN
  IF COALESCE((r->'resposta'->>'ok')::boolean, false) AND COALESCE(r->'resposta'->>'cliente_id', '') <> '' THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = r->'resposta'->>'cliente_id' ORDER BY row_number LIMIT 1;
    IF COALESCE(c.indicacao_recebida, '') <> '' THEN
      q := rx_indicacao_quem(c.indicacao_recebida);
      IF q.cliente_id IS NOT NULL AND q.cliente_id <> c.cliente_id THEN
        INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado)
        VALUES (q.cliente_id, c.cliente_id, q.indicacao_codigo, 'em_teste')
        ON CONFLICT (indicado) DO NOTHING RETURNING id INTO v_id;
        IF v_id IS NOT NULL THEN PERFORM rx_indicacao_para_conferir(v_id, rx_indicacao_bate(q, c), 'ao criar a conta'); END IF;
      END IF;
    END IF;
  END IF;
  RETURN r;
END $$;
COMMENT ON FUNCTION rx_conta_confirmar(jsonb, text, text) IS 'Criar a conta, passo 2 (workflow 20, conta_confirmar): a rx_conta_confirmar_ind e, desde o sql/149 (DEC-299), a indicação do lead (Em teste, ou Para conferir se o WhatsApp ou o e-mail batem com os de quem indicou).';

-- 4) O CPF ou CNPJ de quem paga.
CREATE OR REPLACE FUNCTION rx_conta_pagar(p_sessao text, p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := rx_conta_pagar_ind(p_sessao, p_dados); i indicacoes; a cadastro; b cadastro;
BEGIN
  IF COALESCE((r->>'ok')::boolean, false) AND COALESCE(r->>'cliente_id', '') <> '' THEN
    SELECT * INTO i FROM indicacoes WHERE indicado = r->>'cliente_id' AND estado = 'em_teste';
    IF i.id IS NOT NULL THEN
      SELECT * INTO a FROM cadastro WHERE cliente_id = i.quem_indicou ORDER BY row_number LIMIT 1;
      SELECT * INTO b FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1;
      PERFORM rx_indicacao_para_conferir(i.id, rx_indicacao_bate(a, b), 'ao escolher o plano');
    END IF;
  END IF;
  RETURN r;
END $$;
COMMENT ON FUNCTION rx_conta_pagar(text, jsonb) IS 'O pagar do cadastro progressivo (workflow 24, assinatura_escolher_plano): a rx_conta_pagar_ind e, desde o sql/149 (DEC-299), a conferência do CPF ou CNPJ de quem paga com o de quem indicou (Para conferir).';

-- ============================================================ 5) o painel (só o dono; o 24 tira da resposta da equipe)
CREATE OR REPLACE FUNCTION rx_indicacao_painel(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v_hoje date := rx_indicacao_hoje(); v_ganhos int; v_usados int; v_gratis jsonb; v_lista jsonb;
BEGIN
  IF NOT rx_indicacao_vale_para(p_cliente) THEN RETURN NULL; END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL OR upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
  IF NOT rx_indicacao_pode_indicar(c) OR COALESCE(c.indicacao_codigo, '') = '' THEN
    RETURN jsonb_build_object('pode', false, 'trial_fim', NULLIF(btrim(COALESCE(c.trial_fim, '')), ''));
  END IF;
  SELECT count(*) FILTER (WHERE estado IN ('mes_ganho', 'usando', 'mes_usado')),
         count(*) FILTER (WHERE estado = 'mes_usado' AND (vencimento_removido IS NULL OR vencimento_removido < v_hoje))
    INTO v_ganhos, v_usados FROM indicacoes WHERE quem_indicou = p_cliente;
  SELECT COALESCE(jsonb_agg(to_char(vencimento_removido, 'DD/MM/YYYY') ORDER BY vencimento_removido), '[]') INTO v_gratis
    FROM indicacoes WHERE quem_indicou = p_cliente AND estado = 'mes_usado' AND vencimento_removido >= v_hoje;
  SELECT COALESCE(jsonb_agg(x.j ORDER BY x.criada_em DESC), '[]') INTO v_lista FROM (
    SELECT i.criada_em, jsonb_build_object(
      'nome', CASE WHEN i.pago_em IS NOT NULL AND i.estado <> 'nao_valeu' THEN rx_central_nome(b) END,
      'estado', CASE WHEN i.estado = 'nao_valeu' THEN 'nao_valeu' WHEN i.estado IN ('mes_ganho', 'usando', 'mes_usado') THEN 'mes_ganho'
                     WHEN i.pago_em IS NOT NULL THEN 'aguardando' ELSE 'em_teste' END,
      'pago_em', to_char(i.pago_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM'),
      'libera_em', to_char(i.libera_em, 'DD/MM'),
      'ganho_em', to_char(i.mes_ganho_em AT TIME ZONE 'America/Sao_Paulo', 'DD/MM')) AS j
      FROM indicacoes i LEFT JOIN LATERAL (SELECT * FROM cadastro WHERE cliente_id = i.indicado ORDER BY row_number LIMIT 1) b ON true
     WHERE i.quem_indicou = p_cliente LIMIT 100) x;
  RETURN jsonb_build_object('pode', true, 'codigo', c.indicacao_codigo,
    'link', 'https://rxsync.com.br/contratar.html?indicacao=' || c.indicacao_codigo,
    'meses', jsonb_build_object('ganhos', v_ganhos, 'usados', v_usados, 'a_usar', v_ganhos - v_usados),
    'gratis', v_gratis, 'lista', v_lista);
END $$;
COMMENT ON FUNCTION rx_indicacao_painel(text) IS 'O que o painel mostra da indicação (sql/149, DEC-299; só o dono): pode indicar, o código e o link, os meses (ganhos, usados, a usar), as cobranças que não vão sair e as indicações (o nome e a data só depois do pagamento, Q-IND-7). Nulo com o programa desligado para a clínica.';

-- 5b) A ação nova do painel, só o dono: rx_painel_acao_nivel copiada do sql/137, com a assinatura_indicacao.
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
      -- 12: o "Desfazer" do "Já fiz" (sql/118, DEC-248)
      'integracao_pendencia_reabrir',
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
      'tour_ler', 'tour_marcar',
      -- 29: as notificações de "Precisam de você" neste aparelho (sql/082, DEC-181)
      'push_chave', 'push_inscrever', 'push_sair', 'push_resumo'
    ]) THEN 'todos'
    WHEN p_acao = ANY (ARRAY[
      -- 24: Conta › Plano e pagamento e o link de conexão do WhatsApp
      'assinatura_ver', 'assinatura_trocar_plano', 'assinatura_cancelar', 'assinatura_desistir', 'assinatura_pedido',
      'assinatura_pagar_teste', 'conexao_pedir',
      -- 24: o pagar do cadastro progressivo, Conta › Plano e pagamento › Escolher o plano (sql/137, DEC-283)
      'assinatura_escolher_plano',
      -- 24: Conta › Indicar uma clínica (sql/149, DEC-299)
      'assinatura_indicacao',
      -- 23: o código para conectar o WhatsApp e o aviso de que ele não veio (sql/116, DEC-243)
      'conexao_qr', 'conexao_qr_nao_veio',
      -- 29: Conta › Acessos recentes (sql/060, #184, DEC-136)
      'acessos_recentes',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar',
      -- 29: o mínimo do cadastro progressivo (sql/136, DEC-280)
      'conta_minimo'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;
COMMENT ON FUNCTION rx_painel_acao_nivel(text) IS 'Quem pode cada ação do painel: todos (dono e equipe) ou só o dono (DEC-115). Desde o sql/137, também a assinatura_escolher_plano (DEC-283); desde o sql/149, a assinatura_indicacao (DEC-299).';

-- ============================================================ 6) os Termos v13 e a Política v32
INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-12-v13', '2026-12-09', jsonb_build_array(
     jsonb_build_object('titulo', 'O programa de indicação (Anexo V, novo):', 'texto', 'a clínica que já pagou a primeira mensalidade ganha um link de indicação no Painel de Configuração. A clínica indicada ganha 15% de desconto na primeira mensalidade, se continuar depois do teste; quem indicou ganha 1 mês grátis quando a indicada pagar e passarem os 7 dias para desistir: a próxima mensalidade dela não sai. Os meses se somam, não viram dinheiro e acabam com o contrato. A indicação da própria clínica é conferida pela RXSync.'),
     jsonb_build_object('titulo', 'A desistência em 7 dias (cláusulas 3.4 e 4.8):', 'texto', 'a desistência em 7 dias corridos, com a devolução do que foi pago, passa a ser uma concessão da RXSync a todos os clientes, inclusive a quem contrata como pessoa jurídica ou para a sua atividade profissional; as normas de proteção ao consumidor valem só quando a legislação assim determinar.'),
     jsonb_build_object('titulo', 'A aprovação do responsável técnico (cláusula 9.2):', 'texto', 'o responsável técnico, o registro no conselho e a declaração de aprovação passam a ser informados no painel, em "Sobre a clínica", e não mais num formulário de coleta.')),
   'Nada muda no seu plano, no valor nem na cobrança. O programa começa depois que esta versão valer para todos.')
ON CONFLICT (versao) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v32', 'aceitas', '["2026-12-v31", "2026-12-v32"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';

-- ============================================================ 7) o assistente da Central
-- rx_central_ia_prompt copiada do sql/137. Mudança (sql/149, DEC-299): os lugares do painel com Conta › Indicar uma clínica (gerados).
CREATE OR REPLACE FUNCTION rx_central_ia_prompt()
 RETURNS text
 LANGUAGE sql
 STABLE
AS $$
  SELECT 'Você é o assistente da Central RXSync, a ferramenta interna em que o Jean (dono da RXSync) administra as clínicas clientes. '
    || 'Hoje é ' || to_char(rx_central_hoje(), 'DD/MM/YYYY') || ' (horário de Brasília).' || E'\n\n'
    || 'Regras fixas:' || E'\n'
    || '- Responda em português do Brasil, curto e direto, em tópicos quando ajudar.' || E'\n'
    || '- Use só o que as ferramentas devolverem e diga de que tela veio cada número. Se não souber, diga que não sabe.' || E'\n'
    || '- Para mudar qualquer coisa, use a ferramenta "propor". Nada muda sem o Jean tocar em Confirmar na tela; nunca diga que já mudou.' || E'\n'
    || '- Nunca peça, mostre nem tente descobrir CPF, CNPJ, senhas, chaves, tokens, dados de pacientes nem o texto das conversas do teste ao vivo do site. '
    || 'Os e-mails e números aparecem mascarados de propósito: não tente adivinhar o valor completo.' || E'\n'
    || '- Segurança (senha, sair, aparelhos, acessos), chaves da API e exportar ficam fora: diga ao Jean para usar a tela.' || E'\n'
    || '- Você não dá orientação clínica, diagnóstico nem prescrição.' || E'\n'
    || '- Formato: texto simples para ler no celular. Negrito só com um asterisco de cada lado (*assim*), nunca dois; listas com "• "; sem títulos com # e sem tabelas.' || E'\n'
    -- lugares-ia: começo (gerado pelo scripts/ia_listas.mjs --gravar; não edite à mão)
    || '- Lugares da Central: quando indicar onde fazer algo na Central, use só um destes caminhos, escritos assim: Agregados de pacientes; Ajustes da Central; API (Enterprise); Avisos; Clientes; Crescimento; Financeiro; Leads; Métricas; Saúde do sistema; Segurança; Segurança › Registro; Uso e limites. Nunca invente outro caminho; se não souber o lugar, diga para procurar pelo nome na busca da Central.' || E'\n'
    || '- Lugares do painel da clínica (o que a clínica vê em /painel/): quando disser onde a clínica muda algo, use só um destes caminhos (entre parênteses, o que fica em cada lugar): Agenda; Agenda › Ajustes da agenda; Agenda › Ajustes da agenda › Feriados (Não atender em feriados); Agenda › Ajustes da agenda › Horários de atendimento; Agenda › Ajustes da agenda › Importações da agenda; Agenda › Ajustes da agenda › Importar a agenda de outro sistema; Agenda › Ajustes da agenda › Link de agendamento do seu sistema (Enviar link de agendamento, Link de agendamento); Agenda › Ajustes da agenda › Médicos e tipos (Agenda por médico); Agenda › Ajustes da agenda › Perguntas antes de agendar (Perguntas antes de agendar); Agenda › Ajustes da agenda › Receber dos pacientes (Mandar o link de pagamento depois de marcar, Link de pagamento da clínica, Frase que vai junto, Valor da consulta, para o Asaas, Mandar também no lembrete); Agenda › Ajustes da agenda › Regras da agenda (Duração da consulta, Intervalo entre consultas, Antecedência mínima, Marcar com até quantos dias, Fuso horário, Agrupar pacientes); Agenda › Ajustes da agenda › Reservio (Integração com o Reservio); Agenda › Documentos; Agenda › Lista de espera; Agenda › Mais › Bloquear horário; Agenda › Nova consulta; Assistente; Assistente › Informações extras (Informações extras); Assistente › Jeito de conversar (Primeira mensagem, Tom de voz, Horário de funcionamento, Horário da equipe, Fora do horário da equipe, Política de privacidade da clínica); Assistente › Limites (Assuntos que ela evita, Palavras proibidas, Números que ela não responde, Regras de linguagem); Assistente › Mensagens automáticas (Lembretes de consulta, Pesquisa de satisfação, Quando perguntar, Link de avaliação no Google, Avisar retorno vencido, Prazo de retorno padrão, Convidar quem sumiu, Convidar depois de, Limite de avisos por dia); Assistente › O que ela faz (Leitura de fotos e PDFs, Agendamento pela assistente, Resumo do paciente, Lista de espera, Reconhecer quem volta, 1ª vez ou retorno no resumo); Assistente › Perguntas frequentes; Assistente › Sua clínica (Nome da clínica, Apresentação, Serviços e consultas, O que vocês não fazem, Profissionais, Endereço, Como chegar); Assistente › Urgência e equipe (O que é urgência, Resposta de urgência, Telefone de urgência, Quando chamar alguém da equipe, WhatsApp que recebe os avisos, Pausa quando a equipe responde); Assistente › Valores, convênios e regras (Preços, Formas de pagamento, Convênios, Regras de agendamento); Conta; Conta › Acessos recentes; Conta › Assistente de gestão (Assistente de gestão, Números autorizados, Pode fazer alterações, Resumo da agenda no WhatsApp, Dias do resumo); Conta › Baixar meus dados; Conta › Contato e responsável técnico (E-mail da conta, Telefone do responsável, Telefone da recepção, Responsável técnico, Registro no conselho, Quem atende no WhatsApp, Sistema de gestão que vocês usam); Conta › Dados do contrato; Conta › Equipe; Conta › Indicar uma clínica; Conta › O que mudou no painel; Conta › Plano e pagamento; Conta › Plano e pagamento › Escolher o plano; Conta › WhatsApp da clínica; Hoje; Hoje › Ver resultados; Pacientes; Pacientes › Novo paciente; Pacientes › Organizar; Pacientes › Organizar › Importações; Pacientes › Organizar › Importar pacientes; Pacientes › Organizar › Possíveis duplicados. Nunca invente outro caminho; se o assunto não estiver nesta lista, diga para a clínica procurar pelo nome na lupa do painel.'
    -- lugares-ia: fim
    ;
$$;
