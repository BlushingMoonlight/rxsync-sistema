SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/176 · O resumo do teste grátis com frequência por clínica: diário (o padrão) ou semanal (DEC-330, completa a
-- DEC-166).
-- O que é:
--   1) cadastro.resumo_teste_frequencia (nova): 'diario' (o padrão de todas as clínicas, também das que já existem) ou
--      'semanal'; vazio vale como diário. Muda pela Central, na página da clínica (Cadastro › Editar › Configurações,
--      "Frequência do resumo do teste"); nenhum workflow tem código de clínica;
--   2) rx_central_campos (cópia da do sql/029): o campo entra no grupo das configurações, que a ficha mostra
--      (rx_central_ficha_completa) e a Central salva (cliente_editar_configuracoes);
--   3) rx_central_validar (cópia da do sql/173): o campo é uma lista fechada ('diario' ou 'semanal'; vazio grava
--      'diario'), como o briefing_dias;
--   4) rx_teste_jornada (cópia da do sql/068): devolve também a frequencia e, na semanal, a semana: o período (de o dia do
--      último resumo, ou do go-live se nunca saiu um, até ontem) e os números dele (rx_teste_numeros). O go-live é lido
--      pelos 10 primeiros caracteres do data_golive (o cadastro grava "AAAA-MM-DD HH:MM"; antes, com a hora, os números do
--      teste no aviso de 2 dias antes contavam só o dia de hoje). O workflow 25 decide quando o semanal sai (7 dias ou
--      mais desde o começo do período), com os números e as datas da semana;
--   5) a CLI-914 fica no semanal (decisão do Jean de 10/12/2026: ela está num teste de 30 dias, sql/170).
-- Quem usa: o workflow 25 (Ler cadastros e Classificar, pela rx_teste_jornada) e a Central (workflow 04:
--   rx_central_cliente → rx_central_campos e rx_central_validar; a ficha pela rx_central_ficha_completa).
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_central_campos (sql/029), rx_central_validar
--   (sql/173) e rx_teste_jornada (sql/068); só os trechos marcados "sql/176" mudam.
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS, CREATE OR REPLACE; o UPDATE da CLI-914 grava o mesmo valor e não
--   faz nada se ela não existir).
-- Revert: rodar de novo as três funções dos SQL de origem (a coluna pode ficar: sem a rx_teste_jornada nova, o 25 manda
--   o diário).
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) a coluna

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS resumo_teste_frequencia text NOT NULL DEFAULT 'diario';   -- a frequência do resumo do teste grátis por e-mail (workflow 25): 'diario' (o padrão) ou 'semanal'; vazio = diário
COMMENT ON COLUMN cadastro.resumo_teste_frequencia IS 'Frequência do resumo do teste grátis por e-mail (workflow 25, DEC-166 e DEC-330): ''diario'' (o padrão; o de ontem, todo dia) ou ''semanal'' (um por semana, com a semana toda). Vazio = diário. Muda pela Central (Configurações da clínica). sql/176.';

-- ============================================================ 2) a Central: o campo nas configurações
-- (cópia do sql/029; sql/176: resumo_teste_frequencia no grupo configuracoes)
CREATE OR REPLACE FUNCTION rx_central_campos(p_grupo text) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE p_grupo
    WHEN 'empresa' THEN ARRAY['razao_social', 'cnpj', '_tipo_pessoa', '_nome_fantasia', 'representante_nome', 'representante_cpf',
      'endereco_faturamento', '_cep', '_logradouro', '_numero', '_complemento', '_bairro', '_cidade', '_uf', 'email', 'telefone']
    WHEN 'assistente' THEN ARRAY['nome_exibicao', 'descricao_curta', 'servicos', 'nao_oferecemos', 'profissionais', 'como_chegar',
      'endereco_atendimento', 'horario_funcionamento', 'horario_humano', 'formas_pagamento', 'convenios_parcerias', 'politica_agendamento',
      'politica_precos', 'tom_de_voz', 'saudacao', 'restricoes', 'nunca_dizer', 'gatilhos_escalonamento', 'gatilhos_urgencia',
      'resposta_urgencia', 'mensagem_fora_horario', 'telefone_urgencia', 'whatsapp_alerta', 'catalogo_de_vendas', 'resp_tecnico_nome',
      'resp_tecnico_conselho', 'sistema_gestao', 'usuarios_painel', 'numero_reserva']
    WHEN 'configuracoes' THEN ARRAY['pausa_humano_horas', 'fuso_horario', 'duracao_padrao_min', 'antecedencia_minima_h',
      'janela_agendamento_dias', 'buffer_min', 'numeros_sem_ia', 'lembrete_horarios', 'followup_horas', 'link_privacidade',
      'pesquisa_horas', 'pesquisa_nota_minima', 'link_avaliacao_google', 'dono_whatsapp', 'briefing_horario', 'briefing_dias',
      'link_agendamento', 'retorno_prazo_dias', 'reativacao_dias',
      'resumo_teste_frequencia']   -- sql/176: a frequência do resumo do teste grátis (DEC-330)
    WHEN 'recursos' THEN ARRAY['func_documentos', 'func_agendamento', 'func_briefing', 'func_lembretes', 'func_fila', 'func_feriados',
      'func_reservio', 'func_regras_linguagem', 'func_reconhecer', 'func_tipo_visita', 'func_empilhamento', 'func_medicos',
      'func_preconsulta', 'func_retorno', 'func_reativacao', 'pesquisa_ativa', 'assistente_dono_ativa', 'dono_pode_editar',
      'link_agendamento_ativo']
    WHEN 'limites' THEN ARRAY['franquia_mensagens', 'limitar_franquia', 'dono_limite_dia', 'relac_limite_dia', 'limite_info_extra',
      'envio_limite_dia']
  END;
$$;

COMMENT ON FUNCTION rx_central_campos(text) IS 'Central (sql/029, sql/176): os campos que cada grupo da ficha mostra e salva. Nunca entram o registro do aceite, o plano, os valores, os tokens, os ids do Asaas, o número do WhatsApp, as caixas e a instância.';

-- ============================================================ 3) a Central: a validação da lista fechada
-- (cópia do sql/173; sql/176: resumo_teste_frequencia, 'diario' ou 'semanal')
CREATE OR REPLACE FUNCTION rx_central_validar(p_campo text, p_valor text, c cadastro, rec jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v text := btrim(COALESCE(p_valor, '')); atual text := btrim(COALESCE(to_jsonb(c) ->> p_campo, '')); lim int := rx_central_limite_campo(p_campo);
  dig text := regexp_replace(COALESCE(p_valor, ''), '\D', '', 'g'); itens text[]; x text; n int;
  ruim jsonb := jsonb_build_object('ok', false, 'mensagem', 'Valor inválido em "' || p_campo || '". Escolha uma das opções.');
  fora_plano text := ' Este recurso não está liberado para a clínica (plano ' || btrim(c.plano) || '). Troque o plano ou libere o recurso.';
  ok_ boolean := true;
BEGIN
  -- Texto que já passava do limite e não foi mexido continua aceito (como no painel).
  IF lim IS NOT NULL AND length(v) > lim AND v <> atual THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '" tem ' || length(v) || ' letras; o limite é ' || lim || '.');
  END IF;
  CASE p_campo
  -- empresa (CPF, CNPJ e telefones só com dígitos)
  WHEN 'cnpj' THEN IF dig <> '' AND length(dig) <> 14 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CNPJ precisa de 14 dígitos.'); END IF; v := dig;
  WHEN 'representante_cpf' THEN IF dig <> '' AND length(dig) <> 11 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CPF precisa de 11 dígitos.'); END IF; v := dig;
  WHEN '_tipo_pessoa' THEN v := upper(v); IF v NOT IN ('', 'PJ', 'PF') THEN RETURN ruim; END IF;
  WHEN '_cep' THEN IF dig <> '' AND length(dig) <> 8 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O CEP precisa de 8 dígitos.'); END IF; v := dig;
  WHEN '_uf' THEN v := upper(v); IF v <> '' AND v !~ '^[A-Z]{2}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'UF com 2 letras.'); END IF;
  WHEN 'email' THEN v := lower(v); IF v !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'E-mail inválido.'); END IF;
  WHEN 'telefone', 'numero_reserva', 'telefone_urgencia' THEN
    IF dig <> '' AND (length(dig) < 10 OR length(dig) > 13) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Telefone com DDD (10 a 13 dígitos).'); END IF; v := dig;
  WHEN 'whatsapp_alerta' THEN
    IF dig <> '' AND (length(dig) < 10 OR length(dig) > 13) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'WhatsApp com DDD (10 a 13 dígitos).'); END IF;
    IF dig <> '' AND right(dig, 8) = right(regexp_replace(COALESCE(c.numero_whatsapp, ''), '\D', '', 'g'), 8) THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'Esse é o mesmo número que a assistente atende: os avisos de urgência não chegariam a ninguém.');
    END IF; v := dig;
  -- assistente
  WHEN 'catalogo_de_vendas' THEN
    IF length(v) > (rec ->> 'info_extra')::int AND v <> atual THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'As informações extras têm ' || length(v) || ' letras; o limite da clínica é ' || (rec ->> 'info_extra') || '.');
    END IF;
  -- configurações
  WHEN 'numeros_sem_ia' THEN
    SELECT COALESCE(string_agg(t, ','), '') INTO v FROM (SELECT regexp_replace(s, '\D', '', 'g') t FROM unnest(string_to_array(COALESCE(p_valor, ''), ',')) s) z WHERE t <> '';
  WHEN 'fuso_horario' THEN IF v NOT IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha') THEN RETURN ruim; END IF;
  WHEN 'duracao_padrao_min', 'antecedencia_minima_h', 'janela_agendamento_dias', 'buffer_min' THEN
    IF v <> '' AND v !~ '^\d{1,4}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '": use só números (ou vazio).'); END IF;
  WHEN 'lembrete_horarios' THEN
    v := lower(v);
    IF v IN ('nao', 'não', '0') THEN v := 'nao';
    ELSIF v <> '' THEN
      SELECT array_agg(DISTINCT upper(btrim(s))) INTO itens FROM unnest(string_to_array(v, ',')) s WHERE btrim(s) <> '';
      IF array_length(itens, 1) > 5 THEN RETURN ruim; END IF;
      FOREACH x IN ARRAY itens LOOP
        IF NOT (x = 'M' OR (x ~ '^\d{1,2}$' AND x::int BETWEEN 1 AND 72)) THEN ok_ := false; END IF;
      END LOOP;
      IF NOT ok_ THEN RETURN ruim; END IF;
      SELECT string_agg(i, ',' ORDER BY (i = 'M'), CASE WHEN i = 'M' THEN 0 ELSE -i::int END) INTO v FROM unnest(itens) i;
    END IF;
  WHEN 'link_privacidade' THEN IF v <> '' AND v !~* '^https?://[^\s]+\.[^\s]+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 300);
  WHEN 'pausa_humano_horas' THEN IF v NOT IN ('', '5m', '10m', '15m', '30m', '45m', '1', '2', '4', '8', '12', '24', '48', 'nao') THEN RETURN ruim; END IF;
  WHEN 'followup_horas' THEN v := lower(v); IF v NOT IN ('', 'nao', '1', '2', '3', '4', '6', '12', '24') THEN RETURN ruim; END IF;
  WHEN 'pesquisa_horas' THEN IF v NOT IN ('', '1', '2', '6', '12', '24') THEN RETURN ruim; END IF;
  WHEN 'pesquisa_nota_minima' THEN IF v NOT IN ('', '8', '10') THEN RETURN ruim; END IF;
  WHEN 'link_agendamento' THEN IF v <> '' AND v !~* '^https://\S+\.\S+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 400);
  WHEN 'link_avaliacao_google' THEN IF v <> '' AND v !~* '^https://\S+\.\S+$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Link com https:// e endereço completo.'); END IF; v := left(v, 300);
  WHEN 'dono_whatsapp' THEN
    SELECT array_agg(DISTINCT t) INTO itens FROM (SELECT regexp_replace(s, '\D', '', 'g') t FROM regexp_split_to_table(COALESCE(p_valor, ''), '[,;/]') s) z WHERE t <> '';
    IF itens IS NOT NULL THEN
      IF array_length(itens, 1) > 3 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'No máximo 3 números.'); END IF;
      FOREACH x IN ARRAY itens LOOP
        IF length(x) < 10 OR length(x) > 13 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Cada número com DDD, separados por vírgula.'); END IF;
        IF right(x, 8) = right(regexp_replace(COALESCE(c.numero_whatsapp, ''), '\D', '', 'g'), 8) THEN
          RETURN jsonb_build_object('ok', false, 'mensagem', 'Um dos números é o próprio número que a assistente atende.');
        END IF;
      END LOOP;
    END IF;
    v := COALESCE(array_to_string(itens, ', '), '');
  WHEN 'briefing_horario' THEN IF v NOT IN ('', '6', '7', '8', '9', '10', '12', '18', '19', '20', '21') THEN RETURN ruim; END IF;
  WHEN 'briefing_dias' THEN IF v NOT IN ('', 'uteis', 'todos', 'com_consulta') THEN RETURN ruim; END IF;
  WHEN 'retorno_prazo_dias' THEN IF v <> '' AND NOT (v ~ '^\d{1,4}$' AND v::int BETWEEN 1 AND 3650) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Prazo de retorno: 1 a 3650 dias, ou vazio.'); END IF; v := CASE WHEN v = '' THEN '' ELSE v::int::text END;
  WHEN 'reativacao_dias' THEN IF v NOT IN ('', '90', '180', '365') THEN RETURN ruim; END IF;
  -- sql/176: a frequência do resumo do teste grátis (DEC-330); vazio = diário, o padrão
  WHEN 'resumo_teste_frequencia' THEN v := lower(v); IF v = '' THEN v := 'diario'; END IF; IF v NOT IN ('diario', 'semanal') THEN RETURN ruim; END IF;
  -- botões (recursos): 'SIM' ou vazio; os do Gestão só ligam se o recurso valer para a clínica (como no painel); o
  -- assistente de gestão e o "pode fazer alterações" pedem o assistente_painel, de todos os planos (sql/173)
  WHEN 'func_medicos', 'func_preconsulta', 'func_retorno', 'func_reativacao', 'pesquisa_ativa', 'assistente_dono_ativa', 'dono_pode_editar',
       'func_documentos', 'func_fila', 'func_reconhecer', 'func_tipo_visita', 'func_empilhamento' THEN
    v := upper(v); IF v NOT IN ('', 'SIM') THEN RETURN ruim; END IF;
    IF v = 'SIM' AND upper(atual) <> 'SIM' AND (rec ->> CASE p_campo
         WHEN 'func_medicos' THEN 'medicos' WHEN 'func_preconsulta' THEN 'preconsulta' WHEN 'func_retorno' THEN 'relacionamento'
         WHEN 'func_reativacao' THEN 'relacionamento' WHEN 'pesquisa_ativa' THEN 'pesquisa' WHEN 'assistente_dono_ativa' THEN 'assistente_painel'   -- sql/173
         WHEN 'dono_pode_editar' THEN 'assistente_painel' WHEN 'func_documentos' THEN 'documentos' WHEN 'func_fila' THEN 'fila'
         WHEN 'func_reconhecer' THEN 'reconhecer' WHEN 'func_tipo_visita' THEN 'tipo_visita' ELSE 'empilhamento' END)::boolean IS NOT TRUE THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', '"' || p_campo || '" não pode ligar.' || fora_plano);
    END IF;
  WHEN 'func_agendamento', 'func_briefing', 'func_lembretes', 'func_feriados', 'func_reservio', 'func_regras_linguagem', 'link_agendamento_ativo' THEN
    v := upper(v); IF v NOT IN ('', 'SIM') THEN RETURN ruim; END IF;
  -- limites (a franquia nunca abaixo de 5.000: Anexo I; limitar só nas condições da cláusula 11.4, conferidas fora daqui)
  WHEN 'franquia_mensagens' THEN
    IF v <> '' AND NOT (dig = v AND v ~ '^\d{1,7}$') THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Franquia: só números (ou vazio = 5.000).'); END IF;
    IF v <> '' AND v::int < 5000 THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'A franquia não pode ficar abaixo de 5.000 mensagens (Anexo I dos Termos).'); END IF;
  WHEN 'limitar_franquia' THEN v := upper(v); IF v NOT IN ('', 'SIM', 'NAO') THEN RETURN ruim; END IF;
  WHEN 'dono_limite_dia' THEN IF v <> '' AND v !~ '^\d{1,4}$' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Perguntas por dia ao assistente de gestão: só números (ou vazio = pelo plano: 20 no Essencial e no teste, 60 nos outros).'); END IF;
  WHEN 'relac_limite_dia' THEN IF v <> '' AND NOT (v ~ '^\d{1,3}$' AND v::int BETWEEN 10 AND 100) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Avisos por dia: 10 a 100, ou vazio (30).'); END IF;
  WHEN 'limite_info_extra' THEN IF v <> '' AND NOT (v ~ '^\d{3,5}$' AND v::int BETWEEN 100 AND 20000) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Informações extras: 100 a 20.000 letras, ou vazio (pelo plano).'); END IF;
  WHEN 'envio_limite_dia' THEN
    IF v <> '' AND NOT (v ~ '^\d{1,4}$' AND v::int BETWEEN 1 AND 1000) THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Envios por dia: 1 a 1000, ou vazio (regra padrão).'); END IF;
    IF v <> '' AND NOT (rec ->> 'enterprise')::boolean THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Envio de mensagens pela API é só do Enterprise.'); END IF;
  ELSE NULL;  -- texto livre: só tira os espaços das pontas
  END CASE;
  RETURN jsonb_build_object('ok', true, 'valor', v);
END $$;

COMMENT ON FUNCTION rx_central_validar(text, text, cadastro, jsonb) IS 'Central (sql/029, sql/173, sql/176): confere e normaliza um valor do cadastro. O assistente de gestão e o "pode fazer alterações" ligam em todos os planos (assistente_painel, DEC-326); os outros botões do Gestão só com o recurso. A frequência do resumo do teste: diario ou semanal (DEC-330).';

-- ============================================================ 4) a jornada com a frequência
-- (cópia do sql/068; sql/176: a frequencia, a semana e o go-live pelos 10 primeiros caracteres)
CREATE OR REPLACE FUNCTION rx_teste_jornada(c cadastro) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN NOT rx_teste_novo(c) OR lower(btrim(COALESCE(c.modalidade, ''))) <> 'teste' THEN jsonb_build_object('novo', false)
  ELSE jsonb_build_object(
    'novo', true,
    'frequencia', b.freq,                                                                                    -- sql/176
    'ontem', rx_teste_numeros(c.cliente_id, rx_central_hoje() - 1, rx_central_hoje() - 1),
    'no_teste', rx_teste_numeros(c.cliente_id, COALESCE(b.golive, rx_central_hoje()), rx_central_hoje()),
    'enviado', b.enviado,
    'nao_inclui', rx_teste_nao_inclui(c),
    -- sql/176: no semanal, o período do resumo (do último resumo, ou do go-live, até ontem) e os números dele.
    'semana', CASE WHEN b.freq = 'semanal' THEN jsonb_build_object('de', b.de, 'ate', rx_central_hoje() - 1,
                'numeros', rx_teste_numeros(c.cliente_id, COALESCE(b.de, rx_central_hoje()), rx_central_hoje() - 1)) END) END
  FROM (SELECT a.*, GREATEST(a.golive, rx_data_segura(a.enviado ->> 'resumo')) AS de
          FROM (SELECT rx_data_segura(left(btrim(COALESCE(c.data_golive, '')), 10)) AS golive,
                       COALESCE((SELECT valor FROM estado_workflows WHERE workflow = '25_jornada' AND chave = c.cliente_id), '{}'::jsonb) AS enviado,
                       CASE WHEN lower(btrim(COALESCE(c.resumo_teste_frequencia, ''))) = 'semanal' THEN 'semanal' ELSE 'diario' END AS freq) a) b;
$$;
COMMENT ON FUNCTION rx_teste_jornada(cadastro) IS 'Workflow 25 (sql/068, sql/176): a jornada do teste grátis novo: os números de ontem e os do teste, o que já foi mandado (25_jornada), o que o plano escolhido não inclui, a frequência do resumo (diario ou semanal, DEC-330) e, no semanal, a semana (de, ate e os números). Teste antigo: só novo = false.';

-- ============================================================ 5) a CLI-914 no semanal (decisão do Jean, 10/12/2026)
UPDATE cadastro SET resumo_teste_frequencia = 'semanal' WHERE cliente_id = 'CLI-914' AND resumo_teste_frequencia IS DISTINCT FROM 'semanal';
