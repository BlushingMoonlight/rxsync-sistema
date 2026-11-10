-- sql/094: grupo C do plano de 10/11/2026 (DEC-207 a DEC-209): o assistente de gestão muda os ajustes com proposta e
-- confirmação, e as respostas das duas assistentes (workflows 06 e 13) têm os caminhos conferidos antes de sair.
-- O que é:
--   1) assistente_propostas: a proposta de ajuste do assistente de gestão (o que muda, antes e depois), válida por 10
--      minutos. Só é gravada no painel (pelo workflow 24) depois de a pessoa responder DEPOIS da proposta;
--   2) rx_assistente_ajuste_fora: os campos do cadastro que o assistente nunca muda (decisão do Jean, DEC-209). A lista
--      oficial é a scripts/ajustes_assistente.json; o verificar.mjs confere que as duas batem;
--   3) rx_assistente_ajuste_propor e rx_assistente_ajuste_confirmar: guardam a proposta e a entregam para gravar. A
--      confirmação só vale em outra rodada da conversa (outra mensagem da pessoa), nunca na mesma em que foi proposta;
--      rx_assistente_ajuste_estado: como os ajustes estão hoje (para o "ver" e para o antes e o depois);
--   4) rx_painel_acessos (copiada do sql/060): o que veio pelo assistente aparece como "pelo assistente de gestão";
--   5) rx_central_ia_caminho_aviso: o aviso "a assistente escreveu um caminho que não existe", no máximo um por dia por
--      assistente (avisos_internos_dia), sem nada da conversa;
--   6) rx_central_ia_prompt (copiada do sql/087): a lista dos lugares passa a ser gerada da lista oficial dos caminhos
--      (scripts/ia_listas.mjs), com o que fica em cada lugar, e o assistente da Central passa a conhecer também os
--      lugares do painel da clínica.
-- Quem usa: workflow 13 (1 a 3 e 5), workflow 24 e a Central (4), workflow 06 (5 e 6).
-- Pode rodar de novo: CREATE TABLE IF NOT EXISTS e CREATE OR REPLACE FUNCTION.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) a proposta de ajuste
CREATE TABLE IF NOT EXISTS assistente_propostas (
  id          bigserial   PRIMARY KEY,                    -- número da proposta
  cliente_id  text        NOT NULL,                       -- a clínica (do "Achar cliente" do 13, nunca da IA)
  quem        text        NOT NULL,                       -- quem conversa: o resumo (md5) da sessão do painel, ou "whatsapp"
  rodada      text        NOT NULL,                       -- a rodada da conversa em que foi proposta (a execução do 13)
  acao        text        NOT NULL,                       -- a ação do painel (workflow 24) que grava
  dados       jsonb       NOT NULL DEFAULT '{}',          -- o pedido da ação, como o painel mandaria
  o_que       text        NOT NULL DEFAULT '',            -- o nome do ajuste, como está no painel
  antes       text        NOT NULL DEFAULT '',            -- como está hoje (texto para a pessoa ler)
  depois      text        NOT NULL DEFAULT '',            -- como fica
  criada_em   timestamptz NOT NULL DEFAULT now(),         -- quando
  vale_ate    timestamptz NOT NULL DEFAULT now() + interval '10 minutes',  -- depois disso, não grava mais
  situacao    text        NOT NULL DEFAULT 'aberta' CHECK (situacao IN ('aberta', 'confirmada', 'trocada')),  -- aberta, confirmada ou trocada por outra
  decidida_em timestamptz                                 -- quando foi confirmada ou trocada
);
CREATE INDEX IF NOT EXISTS assistente_propostas_clinica ON assistente_propostas (cliente_id, quem, id DESC);
COMMENT ON TABLE assistente_propostas IS 'Assistente de gestão (workflow 13, DEC-209): a proposta de mudança de um ajuste (antes e depois), válida por 10 minutos; só grava depois da confirmação da pessoa, numa mensagem posterior. Sai 1 dia depois (na proposta seguinte de qualquer clínica).';

-- ============================================================ 2) o que o assistente nunca muda
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_fora() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY[
    'assistente_dono_ativa', 'dono_whatsapp', 'dono_pode_editar',            -- o próprio assistente de gestão
    'pagamento_link', 'telefone_urgencia', 'whatsapp_alerta',                -- leva dinheiro ou socorro para outro lugar
    'email', 'resp_tecnico_nome', 'resp_tecnico_conselho'];                  -- do contrato ou da segurança
$$;
COMMENT ON FUNCTION rx_assistente_ajuste_fora() IS 'Campos do cadastro que o assistente de gestão nunca muda (DEC-209): o próprio assistente, o que leva dinheiro ou socorro para outro lugar e o que é do contrato ou da segurança. A mesma lista da scripts/ajustes_assistente.json (o verificar.mjs confere).';

-- ============================================================ 3) propor e confirmar
-- Guarda a proposta. Recusa sem o "pode fazer alterações", ação fora da lista, campo de fora e o link de pagamento do
-- tipo de consulta. A proposta aberta anterior da mesma pessoa é trocada por esta (só a última pode ser confirmada).
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_propor(p_cliente text, p_sessao text, p_rodada text, p_acao text, p_dados jsonb,
                                                        p_o_que text, p_antes text, p_depois text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_quem text := CASE WHEN COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN md5(p_sessao) ELSE 'whatsapp' END;
  v_dados jsonb := COALESCE(p_dados, '{}'::jsonb); v_id bigint;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(COALESCE(p_cliente, '')) <> '' ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada. Entre de novo no painel.'); END IF;
  IF (rx_recursos(c)->>'assistente_dono') IS DISTINCT FROM 'true' OR upper(btrim(COALESCE(c.dono_pode_editar, ''))) <> 'SIM' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Alterações pelo assistente estão desligadas. Ligue "O assistente pode fazer alterações" em Conta › Assistente de gestão, no painel.');
  END IF;
  IF length(COALESCE(p_rodada, '')) < 8 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Não consegui preparar a mudança agora. Tente de novo.'); END IF;
  IF COALESCE(p_acao, '') <> ALL (ARRAY['salvar', 'faq_salvar', 'agenda_feriados_salvar', 'agenda_medico_salvar', 'agenda_medico_ativo', 'agenda_tipo_salvar',
       'agenda_tipo_ativo', 'agenda_grade_medico_salvar', 'agenda_medico_funcao', 'agenda_pergunta_salvar', 'agenda_pergunta_ativo'])
     OR jsonb_typeof(v_dados) <> 'object' OR v_dados = '{}'::jsonb THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Esse ajuste não muda pelo assistente. Use o painel.');
  END IF;
  IF p_acao = 'salvar' AND EXISTS (SELECT 1 FROM jsonb_object_keys(v_dados) k WHERE k = ANY (rx_assistente_ajuste_fora())) THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'fora', 'mensagem', 'Esse ajuste só muda pelo painel, por segurança.');
  END IF;
  -- O link de pagamento do tipo de consulta leva dinheiro para outro lugar: nunca pelo assistente (sem o campo, o 24 mantém o link).
  IF p_acao = 'agenda_tipo_salvar' THEN v_dados := v_dados - 'link_pagamento'; END IF;
  DELETE FROM assistente_propostas WHERE criada_em < now() - interval '1 day';
  UPDATE assistente_propostas SET situacao = 'trocada', decidida_em = now() WHERE cliente_id = c.cliente_id AND quem = v_quem AND situacao = 'aberta';
  INSERT INTO assistente_propostas (cliente_id, quem, rodada, acao, dados, o_que, antes, depois)
  VALUES (c.cliente_id, v_quem, p_rodada, p_acao, v_dados, left(COALESCE(p_o_que, ''), 200), left(COALESCE(p_antes, ''), 3000), left(COALESCE(p_depois, ''), 3000))
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('ok', true, 'proposta', jsonb_build_object('o_que', left(COALESCE(p_o_que, ''), 200), 'antes', left(COALESCE(p_antes, ''), 3000), 'depois', left(COALESCE(p_depois, ''), 3000)),
    'validade_minutos', 10,
    'instrucao', 'Nada mudou ainda. Mostre à pessoa: "Vai mudar <o que>: de <antes> para <depois>. Confirma?" e espere a resposta dela. Só depois do sim dela, na próxima mensagem, chame confirmar_ajuste.');
END $$;
COMMENT ON FUNCTION rx_assistente_ajuste_propor(text, text, text, text, jsonb, text, text, text) IS 'Assistente de gestão (workflow 13, DEC-209): guarda a proposta de mudança de um ajuste (10 minutos). Recusa sem o "pode fazer alterações", ação fora da lista e campo de fora (rx_assistente_ajuste_fora).';

-- Entrega a proposta para gravar. Só a última proposta aberta da pessoa, dentro dos 10 minutos e de OUTRA rodada: se a
-- IA chamar a confirmação na mesma mensagem em que propôs, a pessoa ainda não respondeu e nada é gravado.
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_confirmar(p_cliente text, p_sessao text, p_rodada text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; p assistente_propostas; v_quem text := CASE WHEN COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN md5(p_sessao) ELSE 'whatsapp' END;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(COALESCE(p_cliente, '')) <> '' ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada. Entre de novo no painel.'); END IF;
  IF (rx_recursos(c)->>'assistente_dono') IS DISTINCT FROM 'true' OR upper(btrim(COALESCE(c.dono_pode_editar, ''))) <> 'SIM' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Alterações pelo assistente estão desligadas. Ligue "O assistente pode fazer alterações" em Conta › Assistente de gestão, no painel.');
  END IF;
  SELECT * INTO p FROM assistente_propostas WHERE cliente_id = c.cliente_id AND quem = v_quem AND situacao = 'aberta' ORDER BY id DESC LIMIT 1 FOR UPDATE;
  IF p.id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'sem_proposta', 'mensagem', 'Não há mudança esperando confirmação. Use propor_ajuste, mostre o antes e o depois e peça a confirmação.');
  END IF;
  IF p.vale_ate < now() THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'vencida', 'mensagem', 'A proposta passou de 10 minutos e não vale mais. Proponha de novo, mostre o antes e o depois e peça a confirmação.');
  END IF;
  IF p.rodada = COALESCE(p_rodada, '') OR length(COALESCE(p_rodada, '')) < 8 THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'sem_confirmacao', 'mensagem', 'A pessoa ainda não respondeu a esta proposta. Nada foi mudado. Mostre "Vai mudar… Confirma?" e espere a resposta dela na próxima mensagem.');
  END IF;
  UPDATE assistente_propostas SET situacao = 'confirmada', decidida_em = now() WHERE id = p.id;
  RETURN jsonb_build_object('ok', true, 'acao', p.acao, 'dados', p.dados, 'o_que', p.o_que);
END $$;
COMMENT ON FUNCTION rx_assistente_ajuste_confirmar(text, text, text) IS 'Assistente de gestão (workflow 13, DEC-209): entrega a última proposta aberta da pessoa para o workflow 24 gravar; só em outra rodada da conversa (a resposta da pessoa veio depois da proposta) e dentro dos 10 minutos.';

-- Como estão hoje os ajustes que o assistente pode mudar: a linha do cadastro (sem o token do painel), o que o plano
-- libera, as perguntas frequentes, os feriados, os médicos com os tipos (SEM o link de pagamento do tipo) e as perguntas
-- antes de agendar. O "Validar ação" do 13 usa para mostrar o valor atual (ver_ajuste) e montar o antes e o depois.
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_estado(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'cadastro', to_jsonb(rx_cadastro_sem_token(c)),
    'recursos', rx_recursos(c),
    'faq', COALESCE((rx_faq_painel(c.cliente_id)::jsonb)->'itens', '[]'::jsonb),
    'feriados', COALESCE((SELECT jsonb_build_object('uf', f.uf, 'codigo_ibge', f.codigo_ibge, 'cidade', f.cidade, 'facultativos', to_jsonb(f.facultativos),
                            'atende_em', to_jsonb(f.atende_em)) FROM feriados_config f WHERE f.cliente_id = c.cliente_id), '{}'::jsonb)
                || jsonb_build_object('ativo', upper(btrim(COALESCE(c.func_feriados, 'SIM'))) = 'SIM'),
    'medicos', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', m.id, 'nome', m.nome, 'ativo', m.ativo,
        'tipos', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', t.id, 'nome', t.nome, 'duracao_min', t.duracao_min, 'prazo_retorno_dias', t.prazo_retorno_dias,
                             'valor', t.valor, 'ativo', t.ativo) ORDER BY t.ativo DESC, t.nome, t.id)
                           FROM tipos_consulta t WHERE t.cliente_id = m.cliente_id AND t.medico_id = m.id), '[]'::jsonb),
        'horarios', COALESCE((SELECT jsonb_agg(jsonb_build_object('dia', g.dia_semana, 'inicio', to_char(g.hora_inicio, 'HH24:MI'), 'fim', to_char(g.hora_fim, 'HH24:MI')) ORDER BY g.dia_semana, g.hora_inicio)
                              FROM grade_medicos g WHERE g.cliente_id = m.cliente_id AND g.medico_id = m.id), '[]'::jsonb),
        'funcoes', COALESCE((SELECT jsonb_object_agg(fm.funcao, fm.ligado) FROM funcoes_medico fm WHERE fm.cliente_id = m.cliente_id AND fm.medico_id = m.id), '{}'::jsonb))
      ORDER BY m.ativo DESC, m.nome, m.id) FROM medicos m WHERE m.cliente_id = c.cliente_id), '[]'::jsonb),
    'perguntas', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', p.id, 'texto', p.texto, 'tipo_consulta_id', p.tipo_consulta_id, 'obrigatoria', p.obrigatoria,
        'ordem', p.ordem, 'ativo', p.ativo) ORDER BY p.ativo DESC, p.ordem, p.id) FROM perguntas_preconsulta p WHERE p.cliente_id = c.cliente_id), '[]'::jsonb))
    FROM cadastro c WHERE c.cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(COALESCE(p_cliente, '')) <> '' ORDER BY c.row_number LIMIT 1;
$$;
COMMENT ON FUNCTION rx_assistente_ajuste_estado(text) IS 'Assistente de gestão (workflow 13, DEC-209): como estão hoje os ajustes que ele pode mudar (cadastro sem o token, recursos do plano, perguntas frequentes, feriados, médicos e tipos sem o link de pagamento, perguntas antes de agendar).';

-- ============================================================ 4) acessos recentes: "pelo assistente de gestão"
-- rx_painel_acessos copiada do sql/060. Mudança (sql/094, DEC-209): a ação que veio pelo assistente de gestão diz isso.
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
             WHEN 'acao' THEN 'Mudou: ' || COALESCE(r.detalhe->>'acao', '?')
                  || CASE WHEN r.detalhe->>'via' = 'assistente' THEN ' (pelo assistente de gestão)' ELSE '' END   -- sql/094
             ELSE r.evento END,
           'quem', CASE WHEN u.id IS NULL THEN '' WHEN u.desativado_em IS NOT NULL THEN 'pessoa que saiu da equipe'
                        ELSE u.papel || ' · ' || rx_painel_mascarar(u.email) END,
           'aparelho', r.navegador)
         || CASE WHEN p_ip THEN jsonb_build_object('ip', r.ip, 'quem_email', COALESCE(u.email, '')) ELSE '{}'::jsonb END
         ORDER BY r.id DESC), '[]')
    FROM (SELECT * FROM painel_registro WHERE cliente_id = p_cliente ORDER BY id DESC LIMIT 100) r
    LEFT JOIN painel_usuarios u ON u.id = r.usuario_id;
$$;

-- ============================================================ 5) aviso de caminho que não existe, uma vez por dia
-- p_origem: 'gestao' (workflow 13) ou 'central' (workflow 06). Devolve true só na primeira vez do dia de cada origem.
-- Não recebe nem guarda nada da conversa: só a origem e o dia.
CREATE OR REPLACE FUNCTION rx_central_ia_caminho_aviso(p_origem text, p_trocas int) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_ok boolean;
BEGIN
  IF COALESCE(p_trocas, 0) < 1 OR COALESCE(p_origem, '') NOT IN ('gestao', 'central') THEN RETURN false; END IF;
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('ia_caminho_' || p_origem, rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING true INTO v_ok;
  RETURN COALESCE(v_ok, false);
EXCEPTION WHEN others THEN
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_central_ia_caminho_aviso(text, int) IS 'Workflows 06 e 13 (DEC-207): a resposta da assistente trazia um caminho que não existe e foi trocado. Devolve true na primeira vez do dia de cada assistente (avisos_internos_dia), para o aviso em Alertas sair uma vez só. Nada da conversa passa por aqui.';

-- ============================================================ 6) as regras do assistente da Central
-- rx_central_ia_prompt copiada do sql/087. Mudança (sql/094, DEC-207): os lugares da Central e do painel da clínica
-- gerados da lista oficial (scripts/ia_listas.mjs; o verificar.mjs confere que o texto bate com a lista).
CREATE OR REPLACE FUNCTION rx_central_ia_prompt() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'Você é o assistente da Central RXSync, a ferramenta interna em que o Jean (dono da RXSync) administra as clínicas clientes. '
    || 'Hoje é ' || to_char(rx_central_hoje(), 'DD/MM/YYYY') || ' (horário de Brasília).' || E'\n\n'
    || 'Regras fixas:' || E'\n'
    || '- Responda em português do Brasil, curto e direto, em tópicos quando ajudar.' || E'\n'
    || '- Use só o que as ferramentas devolverem e diga de que tela veio cada número. Se não souber, diga que não sabe.' || E'\n'
    || '- Para mudar qualquer coisa, use a ferramenta "propor". Nada muda sem o Jean tocar em Confirmar na tela; nunca diga que já mudou.' || E'\n'
    || '- Nunca peça, mostre nem tente descobrir CPF, CNPJ, senhas, chaves, tokens, dados de pacientes, o texto das conversas da prospecção ou do teste ao vivo do site. '
    || 'Os e-mails e números aparecem mascarados de propósito: não tente adivinhar o valor completo.' || E'\n'
    || '- Segurança (senha, sair, aparelhos, acessos), números de WhatsApp da prospecção, chaves da API e exportar ficam fora: diga ao Jean para usar a tela.' || E'\n'
    || '- Você não dá orientação clínica, diagnóstico nem prescrição.' || E'\n'
    || '- Formato: texto simples para ler no celular. Negrito só com um asterisco de cada lado (*assim*), nunca dois; listas com "• "; sem títulos com # e sem tabelas.' || E'\n'
    -- lugares-ia: começo (gerado pelo scripts/ia_listas.mjs --gravar; não edite à mão)
    || '- Lugares da Central: quando indicar onde fazer algo na Central, use só um destes caminhos, escritos assim: Agregados de pacientes; Ajustes da Central; API (Enterprise); Avisos; Clientes; Crescimento; Demonstrações; Demonstrações › Novo link; Financeiro; Métricas; Prospecção; Prospecção › Conversas; Prospecção › Leads; Prospecção › Mais › Buscas; Prospecção › Mais › Custos; Prospecção › Mais › Regras; Prospecção › Mais › Relatórios; Prospecção › Novo anúncio; Prospecção › Novo conjunto; Prospecção › Números; Prospecção › Públicos; Saúde do sistema; Segurança; Segurança › Registro; Uso e limites. Nunca invente outro caminho; se não souber o lugar, diga para procurar pelo nome na busca da Central.' || E'\n'
    || '- Lugares do painel da clínica (o que a clínica vê em /painel/): quando disser onde a clínica muda algo, use só um destes caminhos (entre parênteses, o que fica em cada lugar): Agenda; Agenda › Ajustes da agenda; Agenda › Ajustes da agenda › Feriados (Bloquear feriados); Agenda › Ajustes da agenda › Horários de atendimento; Agenda › Ajustes da agenda › Integração e planilhas; Agenda › Ajustes da agenda › Integração e planilhas › Importações da agenda; Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema; Agenda › Ajustes da agenda › Integração e planilhas › Link de agendamento do seu sistema (Enviar link de agendamento, Link de agendamento); Agenda › Ajustes da agenda › Integração e planilhas › Reservio (Integração com o Reservio); Agenda › Ajustes da agenda › Médicos e tipos (Agenda por médico); Agenda › Ajustes da agenda › Perguntas antes de agendar (Perguntas antes de agendar); Agenda › Ajustes da agenda › Receber dos pacientes (Mandar o link de pagamento depois de marcar, Link de pagamento da clínica, Frase que vai junto, Valor da consulta, para o Asaas, Mandar também no lembrete); Agenda › Ajustes da agenda › Regras da agenda (Duração da consulta, Intervalo entre consultas, Antecedência mínima, Marcar com até quantos dias, Fuso horário, Agrupar pacientes); Agenda › Documentos; Agenda › Lista de espera; Agenda › Mais › Bloquear horário; Agenda › Nova consulta; Assistente; Assistente › Informações extras (Informações extras); Assistente › Jeito de conversar (Primeira mensagem, Tom de voz, Horário de funcionamento, Horário da equipe, Fora do horário da equipe, Política de privacidade da clínica); Assistente › Limites (Assuntos que ela evita, Palavras proibidas, Números que ela não responde, Regras de linguagem); Assistente › Mensagens automáticas (Lembretes de consulta, Retomar conversa parada, Pesquisa de satisfação, Quando perguntar, Link de avaliação no Google, Avisar retorno vencido, Prazo de retorno padrão, Convidar quem sumiu, Convidar depois de, Limite de avisos por dia); Assistente › O que ela faz (Leitura de fotos e PDFs, Agendamento pela assistente, Resumo do paciente, Fila de espera, Reconhecer quem volta, 1ª vez ou retorno no resumo); Assistente › Perguntas frequentes; Assistente › Sua clínica (Nome da clínica, Apresentação, Serviços e consultas, O que vocês não fazem, Profissionais, Endereço, Como chegar); Assistente › Urgência e equipe (O que é urgência, Resposta de urgência, Telefone de urgência, Quando chamar alguém da equipe, WhatsApp que recebe os avisos, Pausa quando a equipe responde); Assistente › Valores, convênios e regras (Preços, Formas de pagamento, Convênios, Regras de agendamento); Conta; Conta › Acessos recentes; Conta › Assistente de gestão (Assistente de gestão, Números autorizados, Pode fazer alterações, Resumo da agenda no WhatsApp, Dias do resumo); Conta › Baixar meus dados; Conta › Contato e responsável técnico (E-mail da conta, Telefone do responsável, Telefone da recepção, Responsável técnico, Registro no conselho, Quem atende no WhatsApp, Sistema de gestão que vocês usam); Conta › Dados do contrato; Conta › Equipe; Conta › O que mudou no painel; Conta › Plano e pagamento; Conta › WhatsApp da clínica; Hoje; Hoje › Ver resultados; Pacientes; Pacientes › Mais › Organizar: duplicados e importação; Pacientes › Mais › Organizar: duplicados e importação › Importações; Pacientes › Mais › Organizar: duplicados e importação › Importar pacientes; Pacientes › Mais › Organizar: duplicados e importação › Possíveis duplicados; Pacientes › Novo paciente. Nunca invente outro caminho; se o assunto não estiver nesta lista, diga para a clínica procurar pelo nome na lupa do painel.'
    -- lugares-ia: fim
    ;
$$;

COMMENT ON FUNCTION rx_central_ia_prompt() IS 'Regras fixas do assistente da Central (workflow 06): o que ele pode ler e propor, o formato (sem Markdown) e os lugares da Central e do painel da clínica, gerados da lista oficial dos caminhos (sql/061; sql/080; sql/087; sql/094, DEC-207).';
