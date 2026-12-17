SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/231 · O registro do painel com a tela e os campos (DEC-419).
-- O que é: até aqui, o "salvar" do painel entrava no painel_registro só como "acao: salvar", sem dizer a tela nem o que
-- mudou. Daqui em diante, cada ação guarda também a tela (o caminho do painel, com os nomes da lista dos caminhos) e, no
-- "salvar", os campos que vieram: o nome de cada um e, só nos ajustes que não são dado pessoal (as chaves, as escolhas,
-- os números e os horários dos lembretes), o valor. Texto digitado, telefone, e-mail e endereço nunca entram (só o nome
-- do campo), e nada de paciente.
--   1) rx_painel_campos(): o catálogo dos campos do painel (a chave, o nome, a tela e se o valor pode ir ao registro),
--      GERADO pelo scripts/ia_listas.mjs --gravar da scripts/caminhos_validos.json (não edite o bloco à mão);
--   2) rx_painel_acao_tela(acao): a tela de cada ação que não é o "salvar" (vazia quando não há uma tela só), e
--      rx_painel_acao_rotulo(acao): o que a ação fez, em palavras de gente ("salvou as perguntas"), para Acessos recentes;
--   3) rx_painel_acao (copiada do sql/100) com o 7º parâmetro, os dados do "salvar" (o 24 manda; os outros não mandam
--      nada e continuam iguais). A de 6 parâmetros sai: a nova, com o padrão, atende as mesmas chamadas;
--   4) rx_painel_acessos (copiada do sql/094): "Mudou em (tela): (campos)" quando a linha tem a tela; as linhas antigas
--      seguem "Mudou: (ação)".
-- O número: o sql/206 está reservado para o #429; o 207 ao 230 já entraram.
-- Quem usa: o workflow 24 (Registrar ação (painel)); o 12, o 13, o 23 e o 32 (as mesmas chamadas de antes); o 29 e a
-- Central (Acessos recentes, rx_painel_acessos).
-- Pode rodar de novo: sim (DROP IF EXISTS e CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================

-- ============================================================ 1) o catálogo dos campos (gerado)
CREATE OR REPLACE FUNCTION rx_painel_campos() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT
    -- campos-painel: começo (gerado pelo scripts/ia_listas.mjs --gravar; não edite à mão)
    '{"nome_exibicao":{"n":"Nome da clínica","l":"Assistente › Sua clínica"},"descricao_curta":{"n":"Apresentação","l":"Assistente › Sua clínica"},"servicos":{"n":"Serviços e consultas","l":"Assistente › Sua clínica"},"nao_oferecemos":{"n":"O que vocês não fazem","l":"Assistente › Sua clínica"},"profissionais":{"n":"Profissionais","l":"Assistente › Sua clínica"},"endereco_atendimento":{"n":"Endereço","l":"Assistente › Sua clínica"},"como_chegar":{"n":"Como chegar","l":"Assistente › Sua clínica"},"saudacao":{"n":"Primeira mensagem","l":"Assistente › Jeito de conversar"},"tom_de_voz":{"n":"Tom de voz","l":"Assistente › Jeito de conversar"},"horario_funcionamento":{"n":"Horário de funcionamento","l":"Assistente › Jeito de conversar"},"horario_humano":{"n":"Horário da equipe","l":"Assistente › Jeito de conversar"},"mensagem_fora_horario":{"n":"Fora do horário da equipe","l":"Assistente › Jeito de conversar"},"link_privacidade":{"n":"Política de privacidade da clínica","l":"Assistente › Jeito de conversar"},"politica_precos":{"n":"Preços","l":"Assistente › Valores, convênios e regras"},"formas_pagamento":{"n":"Formas de pagamento","l":"Assistente › Valores, convênios e regras"},"convenios_parcerias":{"n":"Convênios","l":"Assistente › Valores, convênios e regras"},"politica_agendamento":{"n":"Regras de agendamento","l":"Assistente › Valores, convênios e regras"},"gatilhos_urgencia":{"n":"O que é urgência","l":"Assistente › Urgência e equipe"},"resposta_urgencia":{"n":"Resposta de urgência","l":"Assistente › Urgência e equipe"},"telefone_urgencia":{"n":"Telefone de urgência","l":"Assistente › Urgência e equipe"},"gatilhos_escalonamento":{"n":"Quando chamar alguém da equipe","l":"Assistente › Urgência e equipe"},"whatsapp_alerta":{"n":"WhatsApp que recebe os avisos","l":"Assistente › Urgência e equipe"},"pausa_humano_horas":{"n":"Pausa quando a equipe responde","l":"Assistente › Urgência e equipe","v":"ajuste"},"lembrete_horarios":{"n":"Lembretes de consulta","l":"Assistente › Mensagens automáticas","v":"ajuste"},"pesquisa_ativa":{"n":"Pesquisa de satisfação","l":"Assistente › Mensagens automáticas","v":"chave"},"pesquisa_horas":{"n":"Quando perguntar","l":"Assistente › Mensagens automáticas","v":"ajuste"},"link_avaliacao_google":{"n":"Link de avaliação no Google","l":"Assistente › Mensagens automáticas"},"restricoes":{"n":"Assuntos que ela evita","l":"Assistente › Limites"},"nunca_dizer":{"n":"Palavras proibidas","l":"Assistente › Limites"},"numeros_sem_ia":{"n":"Números que ela não responde","l":"Assistente › Limites"},"catalogo_de_vendas":{"n":"Informações extras","l":"Assistente › Informações extras"},"duracao_padrao_min":{"n":"Duração da consulta","l":"Agenda › Ajustes da agenda › Regras da agenda","v":"ajuste"},"buffer_min":{"n":"Intervalo entre consultas","l":"Agenda › Ajustes da agenda › Regras da agenda","v":"ajuste"},"antecedencia_minima_h":{"n":"Antecedência mínima","l":"Agenda › Ajustes da agenda › Regras da agenda","v":"ajuste"},"janela_agendamento_dias":{"n":"Marcar com até quantos dias","l":"Agenda › Ajustes da agenda › Regras da agenda","v":"ajuste"},"fuso_horario":{"n":"Fuso horário","l":"Agenda › Ajustes da agenda › Regras da agenda","v":"ajuste"},"func_empilhamento":{"n":"Agrupar pacientes","l":"Agenda › Ajustes da agenda › Regras da agenda","v":"chave"},"func_pagamento_link":{"n":"Mandar o link de pagamento depois de marcar","l":"Agenda › Ajustes da agenda › Receber dos pacientes","v":"chave"},"pagamento_link":{"n":"Link de pagamento da clínica","l":"Agenda › Ajustes da agenda › Receber dos pacientes"},"pagamento_texto":{"n":"Frase que vai junto","l":"Agenda › Ajustes da agenda › Receber dos pacientes"},"pagamento_valor_padrao":{"n":"Valor da consulta, para o Asaas","l":"Agenda › Ajustes da agenda › Receber dos pacientes"},"pagamento_no_lembrete":{"n":"Mandar também no lembrete","l":"Agenda › Ajustes da agenda › Receber dos pacientes","v":"chave"},"link_agendamento_ativo":{"n":"Enviar link de agendamento","l":"Agenda › Ajustes da agenda › Link de agendamento do seu sistema","v":"chave"},"link_agendamento":{"n":"Link de agendamento","l":"Agenda › Ajustes da agenda › Link de agendamento do seu sistema"},"email":{"n":"E-mail da conta","l":"Conta › Contato e responsável técnico"},"telefone":{"n":"Telefone do responsável","l":"Conta › Contato e responsável técnico"},"numero_reserva":{"n":"Telefone da recepção","l":"Conta › Contato e responsável técnico"},"resp_tecnico_nome":{"n":"Responsável técnico","l":"Conta › Contato e responsável técnico"},"resp_tecnico_conselho":{"n":"Registro no conselho","l":"Conta › Contato e responsável técnico"},"usuarios_painel":{"n":"Quem atende no WhatsApp","l":"Conta › Contato e responsável técnico"},"sistema_gestao":{"n":"Sistema de gestão que vocês usam","l":"Conta › Contato e responsável técnico"},"assistente_dono_ativa":{"n":"Assistente de gestão","l":"Conta › Assistente de gestão","v":"chave"},"dono_whatsapp":{"n":"Números autorizados","l":"Conta › Assistente de gestão"},"dono_pode_editar":{"n":"Pode fazer alterações","l":"Conta › Assistente de gestão","v":"chave"},"briefing_horario":{"n":"Resumo da agenda no WhatsApp","l":"Conta › Assistente de gestão","v":"ajuste"},"briefing_dias":{"n":"Dias do resumo","l":"Conta › Assistente de gestão","v":"ajuste"},"func_documentos":{"n":"Leitura de fotos e PDFs","l":"Assistente › O que ela faz","v":"chave"},"func_agendamento":{"n":"Agendamento pela assistente","l":"Assistente › O que ela faz","v":"chave"},"func_medicos":{"n":"Agenda por médico","l":"Agenda › Ajustes da agenda › Médicos e tipos","v":"chave"},"func_briefing":{"n":"Resumo do paciente","l":"Assistente › O que ela faz","v":"chave"},"func_lembretes":{"n":"Lembretes de consulta","l":"Assistente › Mensagens automáticas","v":"chave"},"func_fila":{"n":"Lista de espera","l":"Assistente › O que ela faz","v":"chave"},"func_feriados":{"n":"Não atender em feriados","l":"Agenda › Ajustes da agenda › Feriados","v":"chave"},"func_reservio":{"n":"Integração com o Reservio","l":"Agenda › Ajustes da agenda › Reservio","v":"chave"},"func_regras_linguagem":{"n":"Regras de linguagem","l":"Assistente › Limites","v":"chave"},"func_reconhecer":{"n":"Reconhecer quem volta","l":"Assistente › O que ela faz","v":"chave"},"func_tipo_visita":{"n":"1ª vez ou retorno no resumo","l":"Assistente › O que ela faz","v":"chave"},"func_preconsulta":{"n":"Perguntas antes de agendar","l":"Agenda › Ajustes da agenda › Perguntas antes de agendar","v":"chave"},"func_preconsulta_reservio":{"n":"Também com o Reservio","l":"Agenda › Ajustes da agenda › Perguntas antes de agendar","v":"chave"},"func_retorno":{"n":"Avisar retorno vencido","l":"Assistente › Mensagens automáticas","v":"chave"},"retorno_prazo_dias":{"n":"Prazo de retorno padrão","l":"Assistente › Mensagens automáticas","v":"ajuste"},"func_reativacao":{"n":"Convidar quem sumiu","l":"Assistente › Mensagens automáticas","v":"chave"},"reativacao_dias":{"n":"Convidar depois de","l":"Assistente › Mensagens automáticas","v":"ajuste"},"relac_limite_dia":{"n":"Limite de avisos por dia","l":"Assistente › Mensagens automáticas","v":"ajuste"}}'
    -- campos-painel: fim
    ::jsonb;
$$;
COMMENT ON FUNCTION rx_painel_campos() IS 'O catálogo dos campos do painel (sql/231, DEC-419), gerado da scripts/caminhos_validos.json pelo scripts/ia_listas.mjs --gravar: para cada chave do "salvar", o nome (n), a tela (l) e, só nos ajustes que não são dado pessoal, o tipo do valor que pode ir ao registro (v: "chave" ou "ajuste"). Quem usa: rx_painel_acao.';

-- ============================================================ 2) a tela das outras ações
CREATE OR REPLACE FUNCTION rx_painel_acao_tela(p_acao text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_acao = 'faq_salvar' THEN 'Assistente › Perguntas frequentes'
    WHEN p_acao LIKE 'agenda_grade_medico%' OR p_acao LIKE 'agenda_medico%' OR p_acao LIKE 'agenda_tipo%' THEN 'Agenda › Ajustes da agenda › Médicos e tipos'
    WHEN p_acao LIKE 'agenda_grade%' THEN 'Agenda › Ajustes da agenda › Horários de atendimento'
    WHEN p_acao LIKE 'agenda_feriados%' THEN 'Agenda › Ajustes da agenda › Feriados'
    WHEN p_acao LIKE 'agenda_pergunta%' THEN 'Agenda › Ajustes da agenda › Perguntas antes de agendar'
    WHEN p_acao IN ('agenda_importar', 'agenda_importacao_desfazer') THEN 'Agenda › Ajustes da agenda › Importar a agenda de outro sistema'
    WHEN p_acao LIKE 'agenda\_%' THEN 'Agenda'
    WHEN p_acao IN ('paciente_importar', 'paciente_importacao_desfazer') THEN 'Pacientes › Organizar › Importar pacientes'
    WHEN p_acao = 'paciente_juntar' THEN 'Pacientes › Organizar › Possíveis duplicados'
    WHEN p_acao LIKE 'paciente\_%' THEN 'Pacientes'
    WHEN p_acao = 'assinatura_indicacao' THEN 'Conta › Indicar uma clínica'
    WHEN p_acao LIKE 'assinatura\_%' THEN 'Conta › Plano e pagamento'
    WHEN p_acao LIKE 'conexao\_%' THEN 'Conta › WhatsApp da clínica'
    WHEN p_acao LIKE 'integracao\_%' THEN 'Agenda › Ajustes da agenda › Reservio'
    WHEN p_acao LIKE 'asaas\_%' THEN 'Agenda › Ajustes da agenda › Receber dos pacientes'
    ELSE '' END;
$$;
COMMENT ON FUNCTION rx_painel_acao_tela(text) IS 'A tela do painel de cada ação que não é o "salvar" (sql/231, DEC-419), com os nomes da lista dos caminhos; vazia quando a ação não tem uma tela só (o "abrir", o recado do assistente). Quem usa: rx_painel_acao.';

CREATE OR REPLACE FUNCTION rx_painel_acao_rotulo(p_acao text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_acao
    WHEN 'faq_salvar' THEN 'salvou as perguntas'
    WHEN 'agenda_criar' THEN 'marcou uma consulta ou bloqueou um horário' WHEN 'agenda_editar' THEN 'mudou uma consulta'
    WHEN 'agenda_cancelar' THEN 'cancelou uma consulta' WHEN 'agenda_cancelar_desfazer' THEN 'desfez um cancelamento'
    WHEN 'agenda_excluir' THEN 'excluiu uma consulta' WHEN 'agenda_excluir_cancelados' THEN 'excluiu as consultas canceladas'
    WHEN 'agenda_documento_excluir' THEN 'excluiu um documento' WHEN 'agenda_visto' THEN 'marcou uma consulta como vista'
    WHEN 'agenda_visto_desfazer' THEN 'desfez o "Vista"' WHEN 'agenda_comparecimento' THEN 'marcou se o paciente veio'
    WHEN 'agenda_chamado_resolver' THEN 'resolveu um pedido em Precisa de você' WHEN 'agenda_conversa' THEN 'abriu a conversa de uma consulta'
    WHEN 'agenda_pago' THEN 'marcou o pagamento de uma consulta' WHEN 'agenda_pagamento_enviar' THEN 'mandou o link de pagamento'
    WHEN 'agenda_importar' THEN 'importou a agenda' WHEN 'agenda_importacao_desfazer' THEN 'desfez uma importação da agenda'
    WHEN 'agenda_grade_salvar' THEN 'salvou os horários de atendimento' WHEN 'agenda_feriados_salvar' THEN 'salvou os feriados'
    WHEN 'agenda_medico_salvar' THEN 'salvou um médico' WHEN 'agenda_medico_ativo' THEN 'ligou ou desligou um médico'
    WHEN 'agenda_medico_funcao' THEN 'mudou a agenda por médico' WHEN 'agenda_tipo_salvar' THEN 'salvou um tipo de consulta'
    WHEN 'agenda_tipo_ativo' THEN 'ligou ou desligou um tipo de consulta' WHEN 'agenda_grade_medico_salvar' THEN 'salvou os horários de um médico'
    WHEN 'agenda_pergunta_salvar' THEN 'salvou uma pergunta' WHEN 'agenda_pergunta_ativo' THEN 'ligou ou desligou uma pergunta'
    WHEN 'paciente_ver' THEN 'abriu um paciente' WHEN 'paciente_salvar' THEN 'salvou um paciente' WHEN 'paciente_excluir' THEN 'excluiu um paciente'
    WHEN 'paciente_juntar' THEN 'juntou pacientes duplicados' WHEN 'paciente_nao_contatar' THEN 'mudou o "Não contatar" de um paciente'
    WHEN 'paciente_importar' THEN 'importou pacientes' WHEN 'paciente_importacao_desfazer' THEN 'desfez uma importação de pacientes'
    WHEN 'assinatura_trocar_plano' THEN 'pediu para trocar o plano' WHEN 'assinatura_escolher_plano' THEN 'escolheu o plano'
    WHEN 'assinatura_cancelar' THEN 'pediu o cancelamento' WHEN 'assinatura_desistir' THEN 'desistiu do cancelamento'
    WHEN 'assinatura_pedido' THEN 'fez um pedido sobre a assinatura' WHEN 'assinatura_pagar_teste' THEN 'pediu para pagar no teste'
    WHEN 'assinatura_indicacao' THEN 'abriu o link de indicação' WHEN 'conexao_pedir' THEN 'pediu o link de conexão'
    WHEN 'conexao_qr' THEN 'pediu o código para conectar' WHEN 'conexao_qr_nao_veio' THEN 'avisou que o código não veio'
    WHEN 'conexao_testar' THEN 'abriu o teste da assistente' WHEN 'conexao_whatsapp' THEN 'mexeu no WhatsApp da clínica'
    WHEN 'integracao_conectar' THEN 'conectou o Reservio' WHEN 'integracao_desconectar' THEN 'desconectou o Reservio'
    WHEN 'integracao_configurar' THEN 'mudou os ajustes do Reservio' WHEN 'integracao_sincronizar' THEN 'sincronizou com o Reservio'
    WHEN 'asaas_conectar' THEN 'conectou o Asaas da clínica' WHEN 'asaas_desconectar' THEN 'desconectou o Asaas da clínica'
    ELSE 'outra ação' END;
$$;
COMMENT ON FUNCTION rx_painel_acao_rotulo(text) IS 'O que cada ação do painel fez, em palavras de gente, para Acessos recentes (sql/231, DEC-419); "outra ação" quando a ação não está na lista. Quem usa: rx_painel_acessos.';

-- ============================================================ 3) a ação com a tela e os campos
-- rx_painel_acao copiada do sql/100. Mudanças (sql/231): o 7º parâmetro (os dados do "salvar"), a tela e os campos.
DROP FUNCTION IF EXISTS rx_painel_acao(text, text, text, text, text, text);
CREATE OR REPLACE FUNCTION rx_painel_acao(p_cliente text, p_sessao text, p_acao text, p_via text, p_ip text, p_nav text, p_dados jsonb DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_usuario bigint; v_papel text := ''; v_via text := CASE WHEN p_via IN ('sessao', 'assistente', 'api') THEN p_via ELSE 'sessao' END;
        v_cat jsonb := rx_painel_campos(); v_campos jsonb := '[]'; v_telas text[] := '{}'; v_tela text := ''; v_outros int := 0; k text; c jsonb; v_valor text; item jsonb;
BEGIN
  IF COALESCE(btrim(p_cliente), '') = '' OR COALESCE(p_acao, '') !~ '^[a-z_]{1,40}$' THEN RETURN; END IF;
  IF COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN
    SELECT s.usuario_id, u.papel INTO v_usuario, v_papel FROM painel_sessoes s LEFT JOIN painel_usuarios u ON u.id = s.usuario_id
     WHERE s.token_hash = rx_central_sha(p_sessao) AND s.cliente_id = btrim(p_cliente);
  END IF;
  -- sql/231: no "salvar", os campos que vieram (até 80), com a tela de cada um; o valor só nos ajustes que não são dado
  -- pessoal (v no catálogo) e só se for curto e simples. Chave que o catálogo não conhece não entra pelo nome (um nome
  -- de chave pode carregar dígitos de telefone): só a contagem, em "outros_campos".
  IF p_acao = 'salvar' AND jsonb_typeof(p_dados) = 'object' THEN
    FOR k IN SELECT x FROM jsonb_object_keys(p_dados) x ORDER BY x LOOP
      c := v_cat->k;
      IF c IS NULL OR jsonb_array_length(v_campos) >= 80 THEN v_outros := v_outros + 1; CONTINUE; END IF;
      item := jsonb_build_object('campo', k, 'nome', c->>'n');
      IF COALESCE(c->>'l', '') <> '' AND NOT (c->>'l') = ANY(v_telas) THEN v_telas := v_telas || (c->>'l'); END IF;
      IF c ? 'v' AND jsonb_typeof(p_dados->k) IN ('string', 'number', 'boolean', 'null') THEN
        v_valor := COALESCE(p_dados->>k, '');
        IF c->>'v' = 'chave' THEN
          item := item || jsonb_build_object('valor', CASE WHEN upper(v_valor) IN ('SIM', 'TRUE') THEN 'ligou' ELSE 'desligou' END);
        ELSIF v_valor ~ '^[A-Za-z0-9_:,./ -]{0,40}$' THEN
          item := item || jsonb_build_object('valor', v_valor);
        END IF;
      END IF;
      v_campos := v_campos || jsonb_build_array(item);
    END LOOP;
    v_tela := array_to_string(v_telas, '; ');
  ELSE
    v_tela := rx_painel_acao_tela(p_acao);
  END IF;
  PERFORM rx_painel_registrar('acao',
    jsonb_build_object('acao', p_acao, 'via', v_via, 'papel', COALESCE(v_papel, ''))   -- sql/051: papel
      || CASE WHEN v_tela <> '' THEN jsonb_build_object('tela', v_tela) ELSE '{}'::jsonb END   -- sql/231
      || CASE WHEN jsonb_array_length(v_campos) > 0 THEN jsonb_build_object('campos', v_campos) ELSE '{}'::jsonb END   -- sql/231
      || CASE WHEN v_outros > 0 THEN jsonb_build_object('outros_campos', v_outros) ELSE '{}'::jsonb END,   -- sql/231: só a contagem
    v_usuario, btrim(p_cliente), p_ip, p_nav);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_painel_acao: %', SQLERRM;
END $$;
COMMENT ON FUNCTION rx_painel_acao(text, text, text, text, text, text, jsonb) IS 'Grava a ação do painel no painel_registro (#102, sql/045): a ação, por onde veio, o papel (sql/051), a clínica, a pessoa, o IP e o navegador; desde o sql/231 (DEC-419), a tela e, no "salvar", os campos que vieram (o nome; o valor só nos ajustes que não são dado pessoal). Nada do que foi digitado nem de paciente. Nunca dá erro. Quem usa: os workflows 12, 13, 23, 24 e 32.';

-- ============================================================ 4) Acessos recentes com a tela
-- rx_painel_acessos copiada do sql/094. Mudança (sql/231): a linha com a tela diz "Mudou em (tela): (campos)".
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
             WHEN 'acao' THEN
               CASE WHEN COALESCE(r.detalhe->>'tela', '') <> '' THEN   -- sql/231
                 'Mudou em ' || (r.detalhe->>'tela') || ': '
                 || COALESCE(NULLIF(concat_ws(', ',
                      (SELECT string_agg(COALESCE(e->>'nome', 'um campo') || CASE WHEN e ? 'valor' THEN ' (' || (e->>'valor') || ')' ELSE '' END, ', ')
                         FROM jsonb_array_elements(CASE WHEN jsonb_typeof(r.detalhe->'campos') = 'array' THEN r.detalhe->'campos' ELSE '[]'::jsonb END) e),
                      CASE WHEN COALESCE(r.detalhe->>'outros_campos', '') ~ '^\d+$' THEN 'outros campos: ' || (r.detalhe->>'outros_campos') END), ''),
                    rx_painel_acao_rotulo(r.detalhe->>'acao'))
               ELSE 'Mudou: ' || COALESCE(r.detalhe->>'acao', '?') END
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
COMMENT ON FUNCTION rx_painel_acessos(text, boolean) IS 'Os 100 eventos mais recentes do painel_registro de uma clínica (DEC-136): quando, o quê, quem e o aparelho; com p_ip, também o IP e o e-mail (só a Central). O "salvar" e as outras ações dizem a tela e os campos desde o sql/231 (DEC-419); o que veio pelo assistente, "(pelo assistente de gestão)" (sql/094). Quem usa: o 29 (Conta › Acessos recentes) e a Central (ficha › Acessos recentes).';

COMMENT ON COLUMN painel_registro.detalhe IS 'O quê, sem segredo: nas ações (evento acao), o nome da ação, por onde veio, o papel e, desde o sql/231 (DEC-419), a tela e os campos do "salvar" (o nome; o valor só nos ajustes que não são dado pessoal). Nunca texto digitado nem dado de paciente.';
