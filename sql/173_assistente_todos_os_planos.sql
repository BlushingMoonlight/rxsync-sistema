-- sql/173: o assistente de gestão no painel em todos os planos, com o "Desfazer" de 24 horas (DEC-326).
-- O que é:
--   1) rx_recursos (cópia da do sql/068) com duas chaves novas, sem nome de plano: assistente_painel, sempre verdadeira
--      (o assistente de gestão no painel, em todos os planos e no teste), e assistente_limite_dia, as perguntas por dia
--      ao assistente (20 no Essencial e no teste, 60 nos outros; o cadastro.dono_limite_dia da clínica vale por cima,
--      no workflow 13). O assistente_dono continua como era (Gestão, Enterprise, liberação e teste) e passa a querer
--      dizer só o assistente pelo WhatsApp (os números autorizados) e o resumo do dia;
--   2) nasce ligado: o assistente_dono_ativa e o dono_pode_editar com 'SIM' nas contas novas, inclusive no teste (o
--      DEFAULT das duas colunas; a rx_cadastro_novo grava só o que recebe). As contas que já existem ficam como estão;
--   3) rx_cadastro_plano_desce (cópia da do sql/046): descer para o Essencial não desliga mais o assistente de gestão
--      (o do painel continua; o WhatsApp e o resumo param pelo recurso);
--   4) rx_central_validar (cópia da do sql/029): na Central, ligar o assistente e o "pode fazer alterações" pede o
--      assistente_painel (todos os planos), e o texto do limite de perguntas diz o do plano;
--   5) o "Desfazer": assistente_propostas ganha o retrato do ajuste antes e depois da gravação e a hora de cada passo;
--      rx_assistente_ajuste_foto (o retrato só do que a ação mexe), rx_assistente_ajuste_propor e
--      rx_assistente_ajuste_confirmar (cópias das do sql/094: conferem o assistente_painel no pedido do painel e o
--      assistente_dono no do WhatsApp; a confirmação guarda o retrato de antes), rx_assistente_ajuste_gravada (o 13 avisa
--      que o 24 gravou: guarda o retrato de depois; ou que o desfazer gravou, ou não, e aí o pedido sai),
--      rx_assistente_ajuste_desfazer (devolve o pedido que volta o ajuste: qualquer pessoa da clínica pelo painel, e pelo
--      WhatsApp a última mudança de lá ou o "não" à proposta esperando; uma vez, só dentro de 24 horas da confirmação, só
--      o que a própria proposta mudou, não a criação de item novo, só se ninguém mudou o ajuste depois e sem um segundo
--      pedido em 2 minutos; guarda quem pediu), rx_assistente_ajuste_desfaziveis (o que ainda pode ser desfeito, para o
--      painel mostrar ao abrir a conversa) e rx_assistente_quando (a hora no fuso da clínica). As propostas passam a sair
--      2 dias depois (antes, 1), pela rx_assistente_propostas_limpar, todo dia no workflow 03 e a cada proposta nova;
--   6) os Termos 2026-12-v15 (publicados em 10/12/2026): o assistente de gestão no Painel de Configuração em todos os
--      planos, com o limite de perguntas e o "Desfazer"; o aviso de 30 dias sai a partir do dia seguinte (sql/168).
--   7) rx_politica_vigente: a Política v36 (aceita também a v35), que diz as conversas com o assistente de gestão no
--      painel em todos os planos.
-- Quem usa: workflow 13 (rx_recursos, propor, confirmar, gravada, desfazer e desfaziveis), workflow 03
--   (rx_assistente_propostas_limpar), workflow 24 (rx_recursos), a Central
--   (rx_central_validar), o painel (pela rx_recursos que o 24 devolve), os Termos (rx_termos_vigente, sql/142) e a página
--   de criar a conta (rx_politica_vigente, pela rx_conta_pedir).
-- Pode rodar de novo: sim (CREATE OR REPLACE, ADD COLUMN IF NOT EXISTS, DROP CONSTRAINT IF EXISTS e ADD CONSTRAINT,
--   ALTER ... SET DEFAULT, ON CONFLICT DO NOTHING; a v15 só entra uma vez).
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_recursos (sql/068), rx_cadastro_plano_desce
--   (sql/046), rx_central_validar (sql/029), rx_assistente_ajuste_propor e rx_assistente_ajuste_confirmar (sql/094); só os
--   trechos marcados "sql/173" mudam.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) rx_recursos com o assistente no painel e o limite
-- (cópia do sql/068; sql/173: assistente_painel e assistente_limite_dia)
CREATE OR REPLACE FUNCTION rx_recursos(c cadastro) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_teste boolean := rx_teste_libera(c);
  g boolean := NOT rx_plano_essencial(c.plano) OR v_teste; lib text[]; r jsonb := '{}'; k text; v_ent boolean := rx_plano_enterprise(c.plano);
BEGIN
  SELECT COALESCE(array_agg(l.recurso ORDER BY l.recurso), '{}') INTO lib FROM recursos_liberados l
   WHERE l.cliente_id = c.cliente_id AND l.revogado_em IS NULL AND (l.ate IS NULL OR l.ate >= rx_central_hoje());
  FOREACH k IN ARRAY rx_recursos_liberaveis() LOOP
    r := r || jsonb_build_object(k, g OR k = ANY (lib));
  END LOOP;
  RETURN r || jsonb_build_object(
    'enterprise', v_ent,
    'avisos_eventos', v_ent OR btrim(COALESCE(c.interna, '')) = 'SIM',
    -- Informações extras: o limite da clínica, ou o do plano pela rx_plano (sql/046); no teste novo, o do Gestão (sql/068).
    'info_extra', COALESCE(CASE WHEN btrim(COALESCE(c.limite_info_extra, '')) ~ '^\d{3,5}$' THEN btrim(c.limite_info_extra)::int END,
                           CASE WHEN rx_plano(c.plano) = 'enterprise' THEN 10000
                                WHEN rx_plano(c.plano) = 'gestao' OR v_teste THEN 2000 ELSE 500 END),
    -- sql/173 (DEC-326): o assistente de gestão no painel vale em todos os planos e no teste; o assistente_dono (acima)
    -- fica só para o WhatsApp e o resumo do dia. O limite de perguntas por dia: 20 no Essencial e no teste, 60 nos outros
    -- (o cadastro.dono_limite_dia da clínica vale por cima, no workflow 13).
    'assistente_painel', true,
    'assistente_limite_dia', CASE WHEN rx_plano_essencial(c.plano) OR v_teste THEN 20 ELSE 60 END,
    'teste_gestao', v_teste,
    'liberados', to_jsonb(lib));
END $$;
COMMENT ON FUNCTION rx_recursos(cadastro) IS 'O que vale para a clínica (sql/046, sql/068, sql/173): cada recurso do Gestão (plano acima do Essencial, liberação em vigor ou teste novo), enterprise, avisos_eventos, info_extra, assistente_painel (sempre: o assistente de gestão no painel, DEC-326), assistente_limite_dia (20 no Essencial e no teste, 60 nos outros), teste_gestao e os liberados. Nunca pelo nome do plano fora da rx_plano.';

-- ============================================================ 2) nasce ligado
-- As contas novas (rx_cadastro_novo grava só o que recebe; o resto vem do DEFAULT) nascem com o assistente de gestão e o
-- "pode fazer alterações" ligados, inclusive no teste (DEC-326). As contas que já existem não mudam.
ALTER TABLE cadastro ALTER COLUMN assistente_dono_ativa SET DEFAULT 'SIM';
ALTER TABLE cadastro ALTER COLUMN dono_pode_editar SET DEFAULT 'SIM';
COMMENT ON COLUMN cadastro.assistente_dono_ativa IS 'O assistente de gestão ligado (SIM) ou desligado (vazio). Nasce ligado nas contas novas (sql/173, DEC-326); no painel, vale em todos os planos (rx_recursos.assistente_painel); pelo WhatsApp e no resumo do dia, só com o recurso assistente_dono.';
COMMENT ON COLUMN cadastro.dono_pode_editar IS 'O assistente de gestão pode fazer alterações (SIM) ou só responde (vazio). Nasce ligado nas contas novas (sql/173, DEC-326); cada mudança pede o "sim" da pessoa (DEC-209) e pode ser desfeita por 24 horas.';

-- ============================================================ 3) descer para o Essencial não desliga o assistente
-- (cópia do sql/046; sql/173: sai a linha que apagava o assistente_dono_ativa)
-- Desceu para o Essencial: desliga os botões do Gestão (menos os de recurso liberado em vigor). Só quando o plano MUDA
-- de outro para o Essencial; salvar o cadastro sem mexer no plano não desliga nada.
CREATE OR REPLACE FUNCTION rx_cadastro_plano_desce() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE lib text[];
BEGIN
  IF rx_plano(NEW.plano) <> 'essencial' OR rx_plano(OLD.plano) = 'essencial' THEN RETURN NEW; END IF;
  SELECT COALESCE(array_agg(l.recurso), '{}') INTO lib FROM recursos_liberados l
   WHERE l.cliente_id = NEW.cliente_id AND l.revogado_em IS NULL AND (l.ate IS NULL OR l.ate >= rx_central_hoje());
  IF NOT 'documentos' = ANY (lib) THEN NEW.func_documentos := ''; END IF;
  IF NOT 'fila' = ANY (lib) THEN NEW.func_fila := ''; END IF;
  IF NOT 'pesquisa' = ANY (lib) THEN NEW.pesquisa_ativa := ''; END IF;
  IF NOT 'reconhecer' = ANY (lib) THEN NEW.func_reconhecer := ''; END IF;
  IF NOT 'tipo_visita' = ANY (lib) THEN NEW.func_tipo_visita := ''; END IF;
  IF NOT 'empilhamento' = ANY (lib) THEN NEW.func_empilhamento := ''; END IF;
  IF NOT 'preconsulta' = ANY (lib) THEN NEW.func_preconsulta := ''; END IF;
  IF NOT 'medicos' = ANY (lib) THEN NEW.func_medicos := ''; END IF;
  IF NOT 'relacionamento' = ANY (lib) THEN NEW.func_retorno := ''; NEW.func_reativacao := ''; END IF;
  -- sql/173 (DEC-326): o assistente de gestão fica como está (no painel, ele vale em todos os planos; pelo WhatsApp e no
  -- resumo do dia, o recurso assistente_dono já para sozinho).
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_cadastro_plano_desce() IS 'Gatilho do cadastro (sql/046, sql/173): ao descer para o Essencial, desliga os botões do Gestão que não têm liberação em vigor. O assistente de gestão fica como está (DEC-326).';

-- ============================================================ 4) a Central liga o assistente em todos os planos
-- (cópia do sql/029; sql/173: o assistente_dono_ativa e o dono_pode_editar pedem o assistente_painel, e o texto do
-- limite de perguntas por dia)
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
COMMENT ON FUNCTION rx_central_validar(text, text, cadastro, jsonb) IS 'Central (sql/029, sql/173): confere e normaliza um valor do cadastro. O assistente de gestão e o "pode fazer alterações" ligam em todos os planos (assistente_painel, DEC-326); os outros botões do Gestão só com o recurso.';

-- ============================================================ 5) o "Desfazer" de 24 horas
ALTER TABLE assistente_propostas ADD COLUMN IF NOT EXISTS foto_antes jsonb;           -- sql/173: o retrato do ajuste na confirmação, só do que a ação mexe (vazio: a ação cria um item novo e não se desfaz por aqui)
ALTER TABLE assistente_propostas ADD COLUMN IF NOT EXISTS foto_depois jsonb;          -- sql/173: o retrato logo depois de o workflow 24 gravar (o "Desfazer" só vale enquanto o ajuste continua assim)
ALTER TABLE assistente_propostas ADD COLUMN IF NOT EXISTS gravada_em timestamptz;     -- sql/173: quando o workflow 24 gravou a mudança confirmada
ALTER TABLE assistente_propostas ADD COLUMN IF NOT EXISTS desfeita_em timestamptz;    -- sql/173: quando a mudança foi desfeita (uma vez só)
COMMENT ON COLUMN assistente_propostas.foto_antes IS 'O retrato do ajuste na confirmação, só do que a ação mexe (rx_assistente_ajuste_foto). Vazio quando a ação cria um item novo (médico, tipo de consulta, pergunta): esse não se desfaz pelo assistente (sql/173, DEC-326).';
COMMENT ON COLUMN assistente_propostas.foto_depois IS 'O retrato do ajuste logo depois de o workflow 24 gravar. O "Desfazer" só vale enquanto o ajuste continua igual a este retrato: se alguém mudou depois, não desfaz (sql/173, DEC-326).';
COMMENT ON COLUMN assistente_propostas.gravada_em IS 'Quando o workflow 24 gravou a mudança confirmada (o 13 avisa pela rx_assistente_ajuste_gravada). Vazio: não gravou, e não há o que desfazer (sql/173).';
COMMENT ON COLUMN assistente_propostas.desfeita_em IS 'Quando a mudança foi desfeita pelo "Desfazer" do painel ou pelo "desfaz" do WhatsApp. Uma vez só, até 24 horas depois da confirmação (sql/173, DEC-326).';
ALTER TABLE assistente_propostas ADD COLUMN IF NOT EXISTS desfazer_pedido_em timestamptz;   -- sql/173: quando o "Desfazer" foi pedido (segura um segundo pedido por 2 minutos; sai se o 24 não gravou)
ALTER TABLE assistente_propostas ADD COLUMN IF NOT EXISTS desfeita_por text;               -- sql/173: quem pediu o "Desfazer": o número da pessoa do painel (painel_usuarios.id) ou 'whatsapp'
COMMENT ON COLUMN assistente_propostas.desfazer_pedido_em IS 'Quando o "Desfazer" foi pedido. Um segundo pedido da mesma mudança em menos de 2 minutos é recusado; se o workflow 24 não gravou, volta a vazio (sql/173, DEC-326).';
COMMENT ON COLUMN assistente_propostas.desfeita_por IS 'Quem pediu o "Desfazer": o número da pessoa do painel (painel_usuarios.id, qualquer pessoa da clínica que pode mudar o ajuste) ou ''whatsapp'' (o dono pelo WhatsApp). Vazio se o workflow 24 não gravou (sql/173, DEC-326).';
-- A proposta que a pessoa recusou ("desfaz" pelo WhatsApp com uma proposta esperando a confirmação) fica como 'recusada'.
ALTER TABLE assistente_propostas DROP CONSTRAINT IF EXISTS assistente_propostas_situacao_check;
ALTER TABLE assistente_propostas ADD CONSTRAINT assistente_propostas_situacao_check CHECK (situacao IN ('aberta', 'confirmada', 'trocada', 'recusada'));
COMMENT ON COLUMN assistente_propostas.situacao IS 'aberta (esperando a confirmação), confirmada, trocada por outra proposta da mesma pessoa ou recusada (o "desfaz" do WhatsApp com a proposta esperando; sql/173).';
COMMENT ON TABLE assistente_propostas IS 'Assistente de gestão (workflow 13, DEC-209, DEC-326): a proposta de mudança de um ajuste (antes e depois), válida por 10 minutos; só grava depois da confirmação da pessoa, numa mensagem posterior; a mudança gravada pode ser desfeita por 24 horas. Sai 2 dias depois da criação, na limpeza de todo dia (workflow 03) ou na proposta seguinte: no máximo 3 dias (sql/173).';

-- O retrato de um ajuste, só do que a ação mexe, tirado da rx_assistente_ajuste_estado (sql/094): os campos do "salvar",
-- a lista inteira das perguntas frequentes, os feriados, um médico, um tipo de consulta, os horários de um médico, uma
-- função de um médico ou uma pergunta antes de agendar. No mesmo formato do pedido ao workflow 24, para o "Desfazer"
-- mandar o retrato de antes como o pedido que volta. Vazio quando a ação cria um item novo ou o item não existe.
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_foto(p_cliente text, p_acao text, p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE e jsonb := rx_assistente_ajuste_estado(p_cliente); d jsonb := COALESCE(p_dados, '{}'::jsonb);
  v_id text := NULLIF(btrim(COALESCE(p_dados->>'id', '')), ''); v_med text := NULLIF(btrim(COALESCE(p_dados->>'medico_id', '')), '');
  m jsonb; x jsonb; k text; r jsonb := '{}'::jsonb;
BEGIN
  IF e IS NULL OR jsonb_typeof(d) <> 'object' THEN RETURN NULL; END IF;
  IF p_acao = 'salvar' THEN
    FOR k IN SELECT jsonb_object_keys(d) LOOP r := r || jsonb_build_object(k, COALESCE(e->'cadastro'->>k, '')); END LOOP;
    RETURN r;
  ELSIF p_acao = 'faq_salvar' THEN
    RETURN jsonb_build_object('itens', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', COALESCE(i->>'id', ''), 'pergunta', COALESCE(i->>'pergunta', ''),
        'resposta', COALESCE(i->>'resposta', '')) ORDER BY n)
      FROM jsonb_array_elements(CASE WHEN jsonb_typeof(e->'faq') = 'array' THEN e->'faq' ELSE '[]'::jsonb END) WITH ORDINALITY q(i, n)), '[]'::jsonb));
  ELSIF p_acao = 'agenda_feriados_salvar' THEN
    x := COALESCE(e->'feriados', '{}'::jsonb);
    RETURN jsonb_build_object('uf', COALESCE(x->>'uf', ''), 'codigo_ibge', COALESCE(x->>'codigo_ibge', ''), 'cidade', COALESCE(x->>'cidade', ''),
      'facultativos', CASE WHEN jsonb_typeof(x->'facultativos') = 'array' THEN x->'facultativos' ELSE '[]'::jsonb END,
      'atende_em', CASE WHEN jsonb_typeof(x->'atende_em') = 'array' THEN x->'atende_em' ELSE '[]'::jsonb END,
      'ativo', COALESCE((x->>'ativo')::boolean, true));
  ELSIF p_acao IN ('agenda_medico_salvar', 'agenda_medico_ativo') THEN
    IF v_id IS NULL THEN RETURN NULL; END IF;   -- médico novo: não volta pelo assistente
    SELECT y INTO m FROM jsonb_array_elements(COALESCE(e->'medicos', '[]'::jsonb)) y WHERE y->>'id' = v_id LIMIT 1;
    IF m IS NULL THEN RETURN NULL; END IF;
    IF p_acao = 'agenda_medico_salvar' THEN RETURN jsonb_build_object('id', v_id, 'nome', COALESCE(m->>'nome', '')); END IF;
    RETURN jsonb_build_object('id', v_id, 'ativo', COALESCE((m->>'ativo')::boolean, true));
  ELSIF p_acao IN ('agenda_tipo_salvar', 'agenda_tipo_ativo') THEN
    IF v_id IS NULL THEN RETURN NULL; END IF;   -- tipo novo: não volta pelo assistente
    SELECT t INTO x FROM jsonb_array_elements(COALESCE(e->'medicos', '[]'::jsonb)) y, jsonb_array_elements(COALESCE(y->'tipos', '[]'::jsonb)) t
     WHERE t->>'id' = v_id LIMIT 1;
    IF x IS NULL THEN RETURN NULL; END IF;
    -- Sem o link de pagamento (o assistente nunca mexe nele; sem o campo, o 24 mantém o link).
    IF p_acao = 'agenda_tipo_salvar' THEN
      RETURN jsonb_build_object('id', v_id, 'nome', COALESCE(x->>'nome', ''), 'duracao_min', COALESCE(x->'duracao_min', 'null'::jsonb),
        'prazo_retorno_dias', COALESCE(x->>'prazo_retorno_dias', ''), 'valor', COALESCE(x->>'valor', ''));
    END IF;
    RETURN jsonb_build_object('id', v_id, 'ativo', COALESCE((x->>'ativo')::boolean, true));
  ELSIF p_acao IN ('agenda_grade_medico_salvar', 'agenda_medico_funcao') THEN
    IF v_med IS NULL THEN RETURN NULL; END IF;
    SELECT y INTO m FROM jsonb_array_elements(COALESCE(e->'medicos', '[]'::jsonb)) y WHERE y->>'id' = v_med LIMIT 1;
    IF m IS NULL THEN RETURN NULL; END IF;
    IF p_acao = 'agenda_grade_medico_salvar' THEN
      RETURN jsonb_build_object('medico_id', v_med, 'grade', COALESCE((SELECT jsonb_agg(jsonb_build_object('dia', (h->>'dia')::int, 'inicio', h->>'inicio', 'fim', h->>'fim') ORDER BY n)
        FROM jsonb_array_elements(COALESCE(m->'horarios', '[]'::jsonb)) WITH ORDINALITY q(h, n)), '[]'::jsonb));
    END IF;
    k := COALESCE(d->>'funcao', '');
    -- Sem registro, a função vale como no painel: "a assistente marca" ligada, "paga no consultório" desligada.
    RETURN jsonb_build_object('medico_id', v_med, 'funcao', k,
      'ligado', CASE WHEN COALESCE(m->'funcoes', '{}'::jsonb) ? k THEN COALESCE((m->'funcoes'->>k)::boolean, false) ELSE k = 'agendamento' END);
  ELSIF p_acao IN ('agenda_pergunta_salvar', 'agenda_pergunta_ativo') THEN
    IF v_id IS NULL THEN RETURN NULL; END IF;   -- pergunta nova: não volta pelo assistente
    SELECT y INTO x FROM jsonb_array_elements(COALESCE(e->'perguntas', '[]'::jsonb)) y WHERE y->>'id' = v_id LIMIT 1;
    IF x IS NULL THEN RETURN NULL; END IF;
    IF p_acao = 'agenda_pergunta_salvar' THEN
      RETURN jsonb_build_object('id', v_id, 'texto', COALESCE(x->>'texto', ''), 'tipo_consulta_id', COALESCE(x->>'tipo_consulta_id', ''),
        'obrigatoria', COALESCE((x->>'obrigatoria')::boolean, false), 'ordem', COALESCE((x->>'ordem')::int, 0));
    END IF;
    RETURN jsonb_build_object('id', v_id, 'ativo', COALESCE((x->>'ativo')::boolean, true));
  END IF;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_assistente_ajuste_foto(text, text, jsonb) IS 'Assistente de gestão (sql/173, DEC-326): o retrato de um ajuste, só do que a ação mexe, no formato do pedido ao workflow 24 (para o "Desfazer" mandar o de antes). Vazio quando a ação cria um item novo ou o item não existe.';

-- A limpeza das propostas: 2 dias depois da criação (o "Desfazer" vale 24 horas da confirmação, que vem até 10 minutos
-- depois). Roda todo dia no workflow 03 ("Apagar propostas do assistente") e também a cada proposta nova: cada proposta fica
-- no máximo 3 dias, como diz a Política v36. Devolve quantas saíram.
CREATE OR REPLACE FUNCTION rx_assistente_propostas_limpar() RETURNS int LANGUAGE sql AS $$
  WITH apagadas AS (DELETE FROM assistente_propostas WHERE criada_em < now() - interval '2 days' RETURNING 1)
  SELECT count(*)::int FROM apagadas;
$$;
COMMENT ON FUNCTION rx_assistente_propostas_limpar() IS 'Assistente de gestão (sql/173, DEC-326): apaga as propostas de mudança 2 dias depois da criação (as conversas e o "como estava antes" do "Desfazer"); rodando todo dia, nenhuma fica mais de 3 dias, como diz a Política v36. Quem usa: workflow 03 (todo dia) e rx_assistente_ajuste_propor.';

-- Guarda a proposta. (cópia do sql/094; sql/173: o recurso pelo canal, assistente_painel no painel e assistente_dono no
-- WhatsApp, e a limpeza de 2 dias)
-- Recusa sem o "pode fazer alterações", ação fora da lista, campo de fora e o link de pagamento do tipo de consulta. A
-- proposta aberta anterior da mesma pessoa é trocada por esta (só a última pode ser confirmada).
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_propor(p_cliente text, p_sessao text, p_rodada text, p_acao text, p_dados jsonb,
                                                        p_o_que text, p_antes text, p_depois text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_quem text := CASE WHEN COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN md5(p_sessao) ELSE 'whatsapp' END;
  v_dados jsonb := COALESCE(p_dados, '{}'::jsonb); v_id bigint;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(COALESCE(p_cliente, '')) <> '' ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada. Entre de novo no painel.'); END IF;
  -- sql/173 (DEC-326): pelo painel, o assistente_painel (todos os planos); pelo WhatsApp, o assistente_dono.
  IF (rx_recursos(c)->>CASE WHEN v_quem = 'whatsapp' THEN 'assistente_dono' ELSE 'assistente_painel' END) IS DISTINCT FROM 'true' THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'plano', 'mensagem', 'O assistente de gestão pelo WhatsApp faz parte do plano Gestão Inteligente. Você pode mudar de plano em Conta › Plano e pagamento, no painel.');
  END IF;
  IF upper(btrim(COALESCE(c.dono_pode_editar, ''))) <> 'SIM' THEN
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
  -- sql/173: 2 dias (antes, 1), para a mudança confirmada poder ser desfeita nas 24 horas inteiras (também todo dia, no 03).
  PERFORM rx_assistente_propostas_limpar();
  UPDATE assistente_propostas SET situacao = 'trocada', decidida_em = now() WHERE cliente_id = c.cliente_id AND quem = v_quem AND situacao = 'aberta';
  INSERT INTO assistente_propostas (cliente_id, quem, rodada, acao, dados, o_que, antes, depois)
  VALUES (c.cliente_id, v_quem, p_rodada, p_acao, v_dados, left(COALESCE(p_o_que, ''), 200), left(COALESCE(p_antes, ''), 3000), left(COALESCE(p_depois, ''), 3000))
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('ok', true, 'proposta', jsonb_build_object('o_que', left(COALESCE(p_o_que, ''), 200), 'antes', left(COALESCE(p_antes, ''), 3000), 'depois', left(COALESCE(p_depois, ''), 3000)),
    'validade_minutos', 10,
    'instrucao', 'Nada mudou ainda. Mostre à pessoa: "Vai mudar <o que>: de <antes> para <depois>. Confirma?" e espere a resposta dela. Só depois do sim dela, na próxima mensagem, chame confirmar_ajuste.');
END $$;
COMMENT ON FUNCTION rx_assistente_ajuste_propor(text, text, text, text, jsonb, text, text, text) IS 'Assistente de gestão (workflow 13, DEC-209, DEC-326): guarda a proposta de mudança de um ajuste (10 minutos). Recusa sem o recurso do canal (assistente_painel no painel, assistente_dono no WhatsApp), sem o "pode fazer alterações", ação fora da lista e campo de fora (rx_assistente_ajuste_fora).';

-- Entrega a proposta para gravar. (cópia do sql/094; sql/173: o recurso pelo canal, o retrato de antes e o número da
-- proposta, para o 13 avisar quando o 24 gravou)
-- Só a última proposta aberta da pessoa, dentro dos 10 minutos e de OUTRA rodada: se a IA chamar a confirmação na mesma
-- mensagem em que propôs, a pessoa ainda não respondeu e nada é gravado.
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_confirmar(p_cliente text, p_sessao text, p_rodada text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; p assistente_propostas; v_quem text := CASE WHEN COALESCE(p_sessao, '') ~ '^[0-9a-f]{64}$' THEN md5(p_sessao) ELSE 'whatsapp' END;
  v_foto jsonb;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(COALESCE(p_cliente, '')) <> '' ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada. Entre de novo no painel.'); END IF;
  -- sql/173 (DEC-326): pelo painel, o assistente_painel (todos os planos); pelo WhatsApp, o assistente_dono.
  IF (rx_recursos(c)->>CASE WHEN v_quem = 'whatsapp' THEN 'assistente_dono' ELSE 'assistente_painel' END) IS DISTINCT FROM 'true' THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'plano', 'mensagem', 'O assistente de gestão pelo WhatsApp faz parte do plano Gestão Inteligente. Você pode mudar de plano em Conta › Plano e pagamento, no painel.');
  END IF;
  IF upper(btrim(COALESCE(c.dono_pode_editar, ''))) <> 'SIM' THEN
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
  v_foto := rx_assistente_ajuste_foto(c.cliente_id, p.acao, p.dados);   -- sql/173: como estava, para o "Desfazer"
  UPDATE assistente_propostas SET situacao = 'confirmada', decidida_em = now(), foto_antes = v_foto WHERE id = p.id;
  RETURN jsonb_build_object('ok', true, 'acao', p.acao, 'dados', p.dados, 'o_que', p.o_que, 'proposta', p.id::text, 'desfazer', v_foto IS NOT NULL);
END $$;
COMMENT ON FUNCTION rx_assistente_ajuste_confirmar(text, text, text) IS 'Assistente de gestão (workflow 13, DEC-209, DEC-326): entrega a última proposta aberta da pessoa para o workflow 24 gravar; só em outra rodada da conversa (a resposta da pessoa veio depois da proposta) e dentro dos 10 minutos. Guarda o retrato de antes (o "Desfazer") e devolve o número da proposta.';

-- O 13 avisa o que o workflow 24 gravou: p_passo 'confirmar' guarda o retrato de depois (a partir daí o "Desfazer" vale);
-- 'desfazer' marca a proposta como desfeita. Se o 24 não gravou o desfazer (p_ok falso), o pedido sai (o "Desfazer" volta
-- a valer). Devolve true só quando marcou agora. Nunca dá erro (o aviso é o último passo da ferramenta).
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_gravada(p_cliente text, p_proposta text, p_passo text, p_ok boolean) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE p assistente_propostas;
BEGIN
  IF COALESCE(p_proposta, '') !~ '^\d{1,18}$' THEN RETURN false; END IF;
  SELECT * INTO p FROM assistente_propostas WHERE id = p_proposta::bigint AND cliente_id = btrim(COALESCE(p_cliente, '')) AND situacao = 'confirmada' FOR UPDATE;
  IF p.id IS NULL THEN RETURN false; END IF;
  IF p_ok IS NOT TRUE THEN
    -- O 24 recusou ou falhou: o pedido de desfazer sai, e a mudança pode ser desfeita de novo.
    IF p_passo = 'desfazer' AND p.desfeita_em IS NULL THEN
      UPDATE assistente_propostas SET desfazer_pedido_em = NULL, desfeita_por = NULL WHERE id = p.id;
    END IF;
    RETURN false;
  END IF;
  IF p_passo = 'confirmar' AND p.gravada_em IS NULL THEN
    UPDATE assistente_propostas SET gravada_em = now(), foto_depois = rx_assistente_ajuste_foto(p.cliente_id, p.acao, p.dados) WHERE id = p.id;
    RETURN true;
  ELSIF p_passo = 'desfazer' AND p.gravada_em IS NOT NULL AND p.desfeita_em IS NULL THEN
    UPDATE assistente_propostas SET desfeita_em = now() WHERE id = p.id;
    RETURN true;
  END IF;
  RETURN false;
EXCEPTION WHEN others THEN
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_assistente_ajuste_gravada(text, text, text, boolean) IS 'Assistente de gestão (workflow 13, sql/173, DEC-326): o 24 gravou. ''confirmar'': guarda o retrato de depois (o "Desfazer" passa a valer). ''desfazer'': marca a proposta como desfeita; se o 24 não gravou, tira o pedido (o "Desfazer" volta a valer). Devolve true só quando marcou agora; nunca dá erro.';

-- A hora de uma mudança no fuso da clínica, para a resposta ("hoje às 14:32", "ontem às 18:05").
CREATE OR REPLACE FUNCTION rx_assistente_quando(p_fuso text, p_em timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  WITH z AS (SELECT CASE WHEN p_fuso IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha')
                         THEN p_fuso ELSE 'America/Sao_Paulo' END AS tz)
  SELECT CASE WHEN (p_em AT TIME ZONE z.tz)::date = (now() AT TIME ZONE z.tz)::date THEN 'hoje'
              WHEN (p_em AT TIME ZONE z.tz)::date = (now() AT TIME ZONE z.tz)::date - 1 THEN 'ontem'
              ELSE to_char(p_em AT TIME ZONE z.tz, 'DD/MM') END || ' às ' || to_char(p_em AT TIME ZONE z.tz, 'HH24:MI')
    FROM z;
$$;
COMMENT ON FUNCTION rx_assistente_quando(text, timestamptz) IS 'Assistente de gestão (sql/173, DEC-326): a hora de uma mudança no fuso da clínica, como a pessoa lê ("hoje às 14:32", "ontem às 18:05" ou "09/12 às 10:00"). Fuso fora da lista: o de Brasília.';

-- O "Desfazer" (o botão do painel, com o número da proposta, ou o "desfaz" do WhatsApp): devolve o pedido ao workflow 24
-- que volta o ajuste ao retrato de antes.
--   Pelo painel: qualquer mudança do assistente nesta clínica (feita por qualquer pessoa da equipe ou pelo WhatsApp); quem
--     pode mudar o ajuste é conferido pelo 24, com a sessão de quem tocou (as regras da equipe). Fica registrado quem desfez.
--   Pelo WhatsApp ("desfaz", sem número): se há uma proposta esperando a confirmação, ela é recusada e nada é desfeito; se
--     não, a última mudança feita pelo WhatsApp.
-- Sempre: uma vez; até 24 horas da confirmação; só depois de gravada; não a criação de um item novo; só se o ajuste
-- continua igual ao retrato de depois (se alguém mudou depois, não desfaz); um segundo pedido em menos de 2 minutos é
-- recusado (o primeiro ainda está gravando). Nada do ajuste é gravado aqui: o 13 manda ao 24 e avisa pela
-- rx_assistente_ajuste_gravada (que tira o pedido se o 24 não gravou).
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_desfazer(p_cliente text, p_sessao text, p_proposta text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE c cadastro; p assistente_propostas; v_zap boolean := COALESCE(p_sessao, '') !~ '^[0-9a-f]{64}$'; v_por text;
  v_agora jsonb; v_dados jsonb; v_onde text; v_nome text;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(COALESCE(p_cliente, '')) <> '' ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada. Entre de novo no painel.'); END IF;
  IF (rx_recursos(c)->>CASE WHEN v_zap THEN 'assistente_dono' ELSE 'assistente_painel' END) IS DISTINCT FROM 'true' THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'plano', 'mensagem', 'O assistente de gestão pelo WhatsApp faz parte do plano Gestão Inteligente. Você pode mudar de plano em Conta › Plano e pagamento, no painel.');
  END IF;
  IF upper(btrim(COALESCE(c.dono_pode_editar, ''))) <> 'SIM' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Alterações pelo assistente estão desligadas. Ligue "O assistente pode fazer alterações" em Conta › Assistente de gestão, no painel.');
  END IF;
  IF v_zap THEN
    v_por := 'whatsapp';
    -- "desfaz" com uma proposta esperando a confirmação: é um "não" a ela (nada muda, nada é desfeito).
    SELECT * INTO p FROM assistente_propostas WHERE cliente_id = c.cliente_id AND quem = 'whatsapp' AND situacao = 'aberta' AND vale_ate >= now()
     ORDER BY id DESC LIMIT 1 FOR UPDATE;
    IF p.id IS NOT NULL THEN
      UPDATE assistente_propostas SET situacao = 'recusada', decidida_em = now() WHERE id = p.id;
      RETURN jsonb_build_object('ok', false, 'erro', 'recusou', 'mensagem',
        'Certo, não mudei nada: ' || COALESCE(NULLIF(regexp_replace(p.o_que, '\s*\([^()]*\)\s*$', ''), ''), 'o ajuste') || ' continua como estava.');
    END IF;
    SELECT * INTO p FROM assistente_propostas WHERE cliente_id = c.cliente_id AND quem = 'whatsapp' AND situacao = 'confirmada' AND gravada_em IS NOT NULL
     ORDER BY decidida_em DESC, id DESC LIMIT 1 FOR UPDATE;
  ELSE
    SELECT s.usuario_id::text INTO v_por FROM painel_sessoes s WHERE s.token_hash = rx_central_sha(p_sessao) AND s.cliente_id = c.cliente_id;
    IF COALESCE(p_proposta, '') ~ '^\d{1,18}$' THEN
      SELECT * INTO p FROM assistente_propostas WHERE id = p_proposta::bigint AND cliente_id = c.cliente_id AND situacao = 'confirmada' FOR UPDATE;
    END IF;
  END IF;
  IF p.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'sem_mudanca', 'mensagem', 'Não há mudança do assistente para desfazer.'); END IF;
  v_onde := COALESCE(NULLIF(substring(p.o_que FROM '\(([^()]*)\)\s*$'), ''), 'Conta › Acessos recentes');
  v_nome := COALESCE(NULLIF(regexp_replace(p.o_que, '\s*\([^()]*\)\s*$', ''), ''), 'o ajuste');
  IF p.desfeita_em IS NOT NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'ja_desfeita', 'mensagem', 'Essa mudança já foi desfeita.'); END IF;
  IF p.decidida_em < now() - interval '24 hours' THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'vencida', 'mensagem', 'O "Desfazer" vale por 24 horas, e esse prazo passou. Mude em ' || v_onde || '.');
  END IF;
  IF p.gravada_em IS NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'nao_gravada', 'mensagem', 'Essa mudança não chegou a ser gravada: não há o que desfazer.'); END IF;
  IF p.foto_antes IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'criou', 'mensagem', 'Essa mudança criou um item novo, que não se desfaz pelo assistente. Para tirar, use ' || v_onde || '.');
  END IF;
  IF p.desfazer_pedido_em > now() - interval '2 minutes' THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'em_andamento', 'mensagem', 'Essa mudança já está sendo desfeita. Espere um instante e confira em ' || v_onde || '.');
  END IF;
  v_agora := rx_assistente_ajuste_foto(c.cliente_id, p.acao, p.dados);
  IF v_agora IS DISTINCT FROM p.foto_depois THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'mudou_depois', 'mensagem', 'Não dá para desfazer: o ajuste mudou depois. Confira em ' || v_onde || '.');
  END IF;
  v_dados := p.foto_antes;
  -- Perguntas frequentes: a pergunta que saiu volta como nova (sem o número antigo, que não existe mais).
  IF p.acao = 'faq_salvar' THEN
    v_dados := jsonb_build_object('itens', COALESCE((SELECT jsonb_agg(CASE WHEN i->>'id' <> '' AND EXISTS (SELECT 1 FROM jsonb_array_elements(v_agora->'itens') a WHERE a->>'id' = i->>'id')
        THEN i ELSE i - 'id' END ORDER BY n) FROM jsonb_array_elements(p.foto_antes->'itens') WITH ORDINALITY q(i, n)), '[]'::jsonb));
  END IF;
  -- O pedido fica marcado (um segundo pedido espera) com quem pediu; sai se o 24 não gravar (rx_assistente_ajuste_gravada).
  UPDATE assistente_propostas SET desfazer_pedido_em = now(), desfeita_por = COALESCE(v_por, '') WHERE id = p.id;
  RETURN jsonb_build_object('ok', true, 'proposta', p.id::text, 'acao', p.acao, 'dados', v_dados, 'o_que', p.o_que, 'antes', p.depois, 'depois', p.antes,
    'quando', rx_assistente_quando(c.fuso_horario, p.decidida_em));
END $$;
COMMENT ON FUNCTION rx_assistente_ajuste_desfazer(text, text, text) IS 'Assistente de gestão (workflow 13, sql/173, DEC-326): o "Desfazer" (painel: qualquer mudança do assistente na clínica, pelo número da proposta; WhatsApp: recusa a proposta esperando ou desfaz a última mudança feita por lá): o pedido ao 24 que volta o ajuste ao retrato de antes. Uma vez, até 24 horas da confirmação, só o que a proposta mudou, não a criação de item novo, só se ninguém mudou o ajuste depois e sem um segundo pedido em 2 minutos. Marca o pedido e quem pediu.';

-- As mudanças do assistente nesta clínica que ainda podem ser desfeitas (o painel mostra ao abrir a conversa, para quem
-- recarregou a página ou é outra pessoa da equipe): confirmadas e gravadas nas últimas 24 horas, não desfeitas, que não
-- criaram item novo e com o ajuste ainda igual ao retrato de depois. Até 5, da mais nova para a mais velha.
CREATE OR REPLACE FUNCTION rx_assistente_ajuste_desfaziveis(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE c cadastro; r jsonb := '[]'::jsonb; p assistente_propostas;
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(COALESCE(p_cliente, '')) <> '' ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL OR upper(btrim(COALESCE(c.dono_pode_editar, ''))) <> 'SIM' THEN RETURN r; END IF;
  FOR p IN SELECT * FROM assistente_propostas WHERE cliente_id = c.cliente_id AND situacao = 'confirmada' AND gravada_em IS NOT NULL
             AND desfeita_em IS NULL AND foto_antes IS NOT NULL AND decidida_em >= now() - interval '24 hours'
           ORDER BY decidida_em DESC, id DESC LIMIT 5 LOOP
    IF rx_assistente_ajuste_foto(c.cliente_id, p.acao, p.dados) IS NOT DISTINCT FROM p.foto_depois THEN
      r := r || jsonb_build_array(jsonb_build_object('proposta', p.id::text, 'o_que', p.o_que, 'quando', rx_assistente_quando(c.fuso_horario, p.decidida_em)));
    END IF;
  END LOOP;
  RETURN r;
END $$;
COMMENT ON FUNCTION rx_assistente_ajuste_desfaziveis(text) IS 'Assistente de gestão (workflow 13, sql/173, DEC-326): as mudanças do assistente na clínica que ainda podem ser desfeitas (últimas 24 horas, gravadas, não desfeitas, sem item novo e sem mudança depois), até 5: o número da proposta, o que mudou e quando. O painel mostra ao abrir a conversa.';

-- ============================================================ 6) os Termos v15
-- O assistente de gestão no Painel de Configuração em todos os planos (DEC-326). O aviso de 30 dias sai a partir do dia
-- seguinte ao da entrada (termos_versoes.mudou_em, sql/168); se a v14 ainda não tiver sido avisada a uma clínica, o
-- aviso dela traz as duas mudanças juntas.
INSERT INTO termos_versoes (versao, publicada_em, mudancas, nota) VALUES
  ('2026-12-v15', '2026-12-10', jsonb_build_array(
     jsonb_build_object('titulo', 'O assistente de gestão no Painel em todos os planos (Anexo I, itens 1 e 3, e Cláusula 4.11):',
       'texto', 'o assistente de gestão no Painel de Configuração passa a fazer parte de todos os planos e do Teste, com até 20 perguntas por dia no Plano Essencial e no Teste e 60 nos outros planos. Cada mudança de ajuste feita por ele continua pedindo a sua confirmação e pode ser desfeita em até 24 horas, menos a criação de um item novo (médico, tipo de consulta ou pergunta) e o ajuste que foi alterado de novo depois, enquanto o assistente estiver ligado e puder fazer alterações. O assistente de gestão pelo Canal de Mensageria (os números autorizados) e o resumo diário da agenda continuam no Plano Gestão Inteligente.')),
   'Nada muda no seu plano, no valor nem na cobrança.')
ON CONFLICT (versao) DO NOTHING;

-- ============================================================ 7) a Política v36
-- A v36 diz que as conversas com o assistente de gestão no painel, e o que ele mudou nos ajustes com como estava antes
-- (para o "Desfazer"), valem para todas as clínicas (DEC-326); a página de criar a conta aceita a v35 e a v36.
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v36', 'aceitas', '["2026-12-v35", "2026-12-v36"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285, Q-CP2-1; v31 no sql/143, DEC-291; v32 no sql/149, DEC-299, a indicação; v33 no sql/154, DEC-303; v34 no sql/168, DEC-321, a Anthropic na IA das clínicas; v35 no sql/172, DEC-325, o domínio de onde a pessoa veio; v36 no sql/173, DEC-326, o assistente de gestão no painel em todos os planos): a versão e as que a página de criar a conta ainda pode mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir.';
