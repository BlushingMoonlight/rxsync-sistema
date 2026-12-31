-- RXSync: o "Pedir ajuda para configurar" aparece na ficha da clínica na Central (S9 da #203).
-- O que é: o botão do fim de Agenda › Horários, no painel, manda o pedido ao Telegram pelo workflow 24, e o workflow 02 já
--   guarda o aviso para a Central (central_avisos, tipo ajuda_agenda, com o código da clínica). Na ficha, ele aparecia só
--   no meio dos "Últimos avisos desta clínica" e sumia com os movimentos do painel. Agora a ficha recebe a hora do último
--   pedido dos últimos 30 dias (pedido_ajuda_agenda), e a Central mostra um aviso no alto da ficha.
-- Quem usa: workflow 04 (a ficha da Central, rx_central_tela_cliente).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE. Não cria tabela nem coluna.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_central_tela_cliente (sql/061); só o trecho
--   marcado "sql/071" entra.
-- Revert: rodar de novo a rx_central_tela_cliente do sql/061.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- (cópia do sql/061; sql/071: pedido_ajuda_agenda, S9)
CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; v jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  v := jsonb_build_object(
    'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'razao_social', c.razao_social, 'representante', c.representante_nome,
    'email', c.email, 'telefone', c.telefone, 'plano', btrim(c.plano), 'status', btrim(c.status),
    'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
    'valor_mensal', rx_central_valor(c.valor_mensal), 'valor_setup', rx_central_valor(c.valor_setup), 'ciclo', c._ciclo,
    'forma_pagamento', c._forma_pagamento, 'aceite', rx_central_dia(c.data_aceite), 'versao_termos', c.versao_termos,
    'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim), 'onboarding', btrim(c.onboarding_status),
    'onboarding_expira', rx_central_dia(c.onboarding_expira), 'cancelar_em', rx_central_dia(c.cancelar_em),
    'suspenso_em', rx_central_dia(c.suspenso_em), 'aviso_atraso_em', rx_central_dia(c.inadimplencia_aviso),
    'ultimo_pagamento', rx_central_dia(c.asaas_ultimo_pagamento), 'origem', c._origem, 'sistema_gestao', c.sistema_gestao,
    'cidade', btrim(c._cidade) || CASE WHEN btrim(c._uf) <> '' THEN '/' || btrim(c._uf) ELSE '' END,
    'limites', jsonb_build_object('franquia_mensagens', c.franquia_mensagens, 'limitar_franquia', c.limitar_franquia,
                                  'dono_limite_dia', c.dono_limite_dia, 'relac_limite_dia', c.relac_limite_dia),
    'funcoes', jsonb_build_object('documentos', c.func_documentos, 'agendamento', c.func_agendamento, 'briefing', c.func_briefing,
      'lembretes', c.func_lembretes, 'fila', c.func_fila, 'feriados', c.func_feriados, 'reservio', c.func_reservio,
      'regras_linguagem', c.func_regras_linguagem, 'reconhecer', c.func_reconhecer, 'tipo_visita', c.func_tipo_visita,
      'empilhamento', c.func_empilhamento, 'medicos', c.func_medicos, 'preconsulta', c.func_preconsulta,
      'retorno', c.func_retorno, 'reativacao', c.func_reativacao, 'pesquisa', c.pesquisa_ativa,
      'assistente_dono', c.assistente_dono_ativa, 'link_agendamento', c.link_agendamento_ativo),
    'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
    'mensagens_mes', (SELECT COALESCE(sum(recebidas + enviadas), 0) FROM uso_mensagens WHERE cliente_id = c.cliente_id
                        AND dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date),
    'uso_30d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('dia', dia, 'recebidas', recebidas, 'enviadas', enviadas) ORDER BY dia), '[]')
                  FROM uso_mensagens WHERE cliente_id = c.cliente_id AND dia > rx_central_hoje() - 30),
    'medicos_ativos', (SELECT count(*) FROM medicos WHERE cliente_id = c.cliente_id AND ativo),
    'whatsapp', (SELECT to_jsonb(w) - 'cliente_id' FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id),
    'integracao', (SELECT jsonb_build_object('plataforma', plataforma, 'ativo', ativo, 'status', status, 'ultima_sync', ultima_sync,
                                             'ultimo_erro', ultimo_erro) FROM integracoes_agenda WHERE cliente_id = c.cliente_id LIMIT 1),
    'chaves_api_ativas', (SELECT count(*) FROM api_chaves WHERE cliente_id = c.cliente_id AND revogada_em IS NULL),
    'avisos_eventos', (SELECT jsonb_build_object('ativo', ativo, 'servidor', substring(url FROM '^https://([^/]+)'), 'atualizado_em', atualizado_em)
                         FROM avisos_destinos WHERE cliente_id = c.cliente_id),
    'ultimos_avisos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('recebido_em', recebido_em, 'categoria', categoria, 'tipo', tipo) ORDER BY recebido_em DESC), '[]')
                         FROM (SELECT * FROM central_avisos WHERE cliente_id = c.cliente_id ORDER BY recebido_em DESC LIMIT 20) t),
    -- sql/071 (S9 da #203): o último pedido de ajuda para configurar a agenda (o botão do fim de Agenda › Horários, no
    -- painel), dos últimos 30 dias. Vem do aviso que o 24 já manda (tipo ajuda_agenda em central_avisos); nenhum dado novo.
    'pedido_ajuda_agenda', (SELECT max(a.recebido_em) FROM central_avisos a WHERE a.cliente_id = c.cliente_id AND a.tipo = 'ajuda_agenda'
                              AND a.recebido_em > now() - interval '30 days'),
    'pode_reenviar_onboarding', btrim(c.status) = 'Aguardando dados' AND btrim(c.interna) <> 'SIM',
    -- sql/061 (N-23, DEC-147): a pausa feita pelo painel (quando e o papel de quem pausou; nunca o nome nem o e-mail) e os
    -- 5 pedidos mais recentes de envio das conversas ao e-mail do cadastro (situação e quantidade; nunca o arquivo).
    'pausa_painel', CASE WHEN btrim(c.pausa_painel_em) <> '' THEN jsonb_build_object('em', btrim(c.pausa_painel_em),
                      'por', COALESCE((SELECT u.papel FROM painel_usuarios u WHERE u.id::text = btrim(c.pausa_painel_por)), '?')) END,
    'conversas_envios', (SELECT COALESCE(jsonb_agg(jsonb_build_object('pedido_em', e.pedido_em, 'situacao', e.situacao, 'enviado_em', e.enviado_em,
                           'mensagens', e.mensagens, 'erro', e.erro) ORDER BY e.id DESC), '[]')
                           FROM (SELECT * FROM conversas_envios x WHERE x.cliente_id = c.cliente_id ORDER BY x.id DESC LIMIT 5) e));
  -- Aba Clientes (sql/029): a parte completa só com a chave tela_cliente_completa (começa desligada).
  v := v || jsonb_build_object('suspensao_motivo', c.suspensao_motivo);
  IF rx_central_cfg('tela_cliente_completa') = 'SIM' THEN
    v := v || jsonb_build_object('completa', rx_central_ficha_completa(c));
  END IF;
  IF rx_central_cfg('tela_agregados_pacientes') = 'SIM' THEN
    v := v || jsonb_build_object('pacientes', (SELECT count(*) FROM pacientes WHERE cliente_id = c.cliente_id));
  END IF;
  RETURN jsonb_build_object('ok', true, 'cliente', v);
END $$;
