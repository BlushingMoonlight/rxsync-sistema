-- RXSync: tabelas cadastro, faq e nichos (vieram das abas da antiga planilha Base_RXSync) e as funções de gravação.
-- Todas as colunas são texto, como na planilha (vazio = ''). row_number guarda a ordem das linhas.
-- As funções rx_planilha_* foram trocadas por rx_tabela_* em sql/002 e ficam aqui só como registro.
-- Usada por quase todos os workflows.
-- Pode rodar de novo sem problema: não apaga nada.
SET client_min_messages = warning;

CREATE TABLE IF NOT EXISTS cadastro (
  row_number serial,
  cliente_id text PRIMARY KEY CHECK (cliente_id <> ''),
  inbox_id text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT '',
  plano text NOT NULL DEFAULT '',
  razao_social text NOT NULL DEFAULT '',
  cnpj text NOT NULL DEFAULT '',
  endereco_faturamento text NOT NULL DEFAULT '',
  representante_nome text NOT NULL DEFAULT '',
  representante_cpf text NOT NULL DEFAULT '',
  email text NOT NULL DEFAULT '',
  telefone text NOT NULL DEFAULT '',
  data_aceite text NOT NULL DEFAULT '',
  versao_termos text NOT NULL DEFAULT '',
  ip_aceite text NOT NULL DEFAULT '',
  aceite_dpa text NOT NULL DEFAULT '',
  valor_mensal text NOT NULL DEFAULT '',
  valor_setup text NOT NULL DEFAULT '',
  data_golive text NOT NULL DEFAULT '',
  resp_tecnico_nome text NOT NULL DEFAULT '',
  resp_tecnico_conselho text NOT NULL DEFAULT '',
  numero_whatsapp text NOT NULL DEFAULT '',
  numero_reserva text NOT NULL DEFAULT '',
  sistema_gestao text NOT NULL DEFAULT '',
  usuarios_painel text NOT NULL DEFAULT '',
  website_token text NOT NULL DEFAULT '',
  aprovacao_conteudo text NOT NULL DEFAULT '',
  data_aprovacao text NOT NULL DEFAULT '',
  observacoes text NOT NULL DEFAULT '',
  endereco_atendimento text NOT NULL DEFAULT '',
  ativo text NOT NULL DEFAULT '',
  atualizado_em text NOT NULL DEFAULT '',
  nome_exibicao text NOT NULL DEFAULT '',
  tipo_negocio text NOT NULL DEFAULT '',
  descricao_curta text NOT NULL DEFAULT '',
  servicos text NOT NULL DEFAULT '',
  nao_oferecemos text NOT NULL DEFAULT '',
  profissionais text NOT NULL DEFAULT '',
  como_chegar text NOT NULL DEFAULT '',
  horario_funcionamento text NOT NULL DEFAULT '',
  horario_humano text NOT NULL DEFAULT '',
  formas_pagamento text NOT NULL DEFAULT '',
  convenios_parcerias text NOT NULL DEFAULT '',
  politica_agendamento text NOT NULL DEFAULT '',
  politica_precos text NOT NULL DEFAULT '',
  tom_de_voz text NOT NULL DEFAULT '',
  saudacao text NOT NULL DEFAULT '',
  restricoes text NOT NULL DEFAULT '',
  nunca_dizer text NOT NULL DEFAULT '',
  gatilhos_escalonamento text NOT NULL DEFAULT '',
  gatilhos_urgencia text NOT NULL DEFAULT '',
  resposta_urgencia text NOT NULL DEFAULT '',
  mensagem_fora_horario text NOT NULL DEFAULT '',
  telefone_urgencia text NOT NULL DEFAULT '',
  whatsapp_alerta text NOT NULL DEFAULT '',
  termo_profissional text NOT NULL DEFAULT '',
  catalogo_de_vendas text NOT NULL DEFAULT '',
  dados_obrigatorios_agendamento text NOT NULL DEFAULT '',
  _tipo_pessoa text NOT NULL DEFAULT '',
  _ciclo text NOT NULL DEFAULT '',
  _forma_pagamento text NOT NULL DEFAULT '',
  _nome_fantasia text NOT NULL DEFAULT '',
  _cep text NOT NULL DEFAULT '',
  _logradouro text NOT NULL DEFAULT '',
  _numero text NOT NULL DEFAULT '',
  _complemento text NOT NULL DEFAULT '',
  _bairro text NOT NULL DEFAULT '',
  _cidade text NOT NULL DEFAULT '',
  _uf text NOT NULL DEFAULT '',
  _aceite_termos text NOT NULL DEFAULT '',
  _origem text NOT NULL DEFAULT '',
  _user_agent text NOT NULL DEFAULT '',
  duracao_padrao_min text NOT NULL DEFAULT '',
  antecedencia_minima_h text NOT NULL DEFAULT '',
  janela_agendamento_dias text NOT NULL DEFAULT '',
  buffer_min text NOT NULL DEFAULT '',
  token_conexao text NOT NULL DEFAULT '',
  instancia_evolution text NOT NULL DEFAULT '',
  produto text NOT NULL DEFAULT '',
  token_onboarding text NOT NULL DEFAULT '',
  onboarding_status text NOT NULL DEFAULT '',
  onboarding_expira text NOT NULL DEFAULT '',
  numeros_sem_ia text NOT NULL DEFAULT '',
  token_autoedicao text NOT NULL DEFAULT '',
  inbox_id_whatsapp text NOT NULL DEFAULT '',
  inbox_id_teste text NOT NULL DEFAULT '',
  fuso_horario text NOT NULL DEFAULT '',
  modalidade text NOT NULL DEFAULT '',
  trial_fim text NOT NULL DEFAULT '',
  trial_aviso text NOT NULL DEFAULT '',
  lembrete_horarios text NOT NULL DEFAULT '',
  followup_horas text NOT NULL DEFAULT '',
  inadimplencia_aviso text NOT NULL DEFAULT '',
  suspenso_em text NOT NULL DEFAULT '',
  cancelar_em text NOT NULL DEFAULT '',
  asaas_valor text NOT NULL DEFAULT '',
  asaas_cliente_id text NOT NULL DEFAULT '',
  asaas_assinatura_id text NOT NULL DEFAULT '',
  asaas_taxa_id text NOT NULL DEFAULT '',
  asaas_link text NOT NULL DEFAULT '',
  asaas_cobranca_em text NOT NULL DEFAULT '',
  asaas_taxa_em text NOT NULL DEFAULT '',
  asaas_ultimo_pagamento text NOT NULL DEFAULT '',
  link_privacidade text NOT NULL DEFAULT '',
  expurgo_em text NOT NULL DEFAULT '',
  expurgo_aviso text NOT NULL DEFAULT '',
  parado_aviso text NOT NULL DEFAULT '',
  pausa_humano_horas text NOT NULL DEFAULT '',
  aprovacao_registro text NOT NULL DEFAULT '',
  franquia_mensagens text NOT NULL DEFAULT '',
  limitar_franquia text NOT NULL DEFAULT '',
  pesquisa_ativa text NOT NULL DEFAULT '',
  pesquisa_horas text NOT NULL DEFAULT '',
  pesquisa_nota_minima text NOT NULL DEFAULT '',
  link_avaliacao_google text NOT NULL DEFAULT '',
  assistente_dono_ativa text NOT NULL DEFAULT '',
  dono_whatsapp text NOT NULL DEFAULT '',
  dono_pode_editar text NOT NULL DEFAULT '',
  briefing_horario text NOT NULL DEFAULT '',
  briefing_dias text NOT NULL DEFAULT '',
  dono_limite_dia text NOT NULL DEFAULT '',
  link_agendamento_ativo text NOT NULL DEFAULT '',
  link_agendamento text NOT NULL DEFAULT ''
);
-- (colunas que faltarem numa tabela criada antes)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS inbox_id text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS plano text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS razao_social text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS cnpj text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS endereco_faturamento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS representante_nome text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS representante_cpf text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS email text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS telefone text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS data_aceite text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS versao_termos text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS ip_aceite text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aceite_dpa text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS valor_mensal text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS valor_setup text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS data_golive text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS resp_tecnico_nome text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS resp_tecnico_conselho text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS numero_whatsapp text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS numero_reserva text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS sistema_gestao text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS usuarios_painel text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS website_token text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aprovacao_conteudo text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS data_aprovacao text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS observacoes text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS endereco_atendimento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS ativo text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS atualizado_em text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS nome_exibicao text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS tipo_negocio text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS descricao_curta text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS servicos text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS nao_oferecemos text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS profissionais text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS como_chegar text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS horario_funcionamento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS horario_humano text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS formas_pagamento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS convenios_parcerias text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS politica_agendamento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS politica_precos text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS tom_de_voz text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS saudacao text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS restricoes text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS nunca_dizer text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS gatilhos_escalonamento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS gatilhos_urgencia text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS resposta_urgencia text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS mensagem_fora_horario text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS telefone_urgencia text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS whatsapp_alerta text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS termo_profissional text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS catalogo_de_vendas text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS dados_obrigatorios_agendamento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _tipo_pessoa text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _ciclo text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _forma_pagamento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _nome_fantasia text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _cep text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _logradouro text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _numero text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _complemento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _bairro text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _cidade text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _uf text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _aceite_termos text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _origem text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS _user_agent text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS duracao_padrao_min text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS antecedencia_minima_h text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS janela_agendamento_dias text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS buffer_min text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS token_conexao text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS instancia_evolution text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS produto text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS token_onboarding text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS onboarding_status text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS onboarding_expira text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS numeros_sem_ia text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS token_autoedicao text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS inbox_id_whatsapp text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS inbox_id_teste text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS fuso_horario text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS modalidade text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS trial_fim text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS trial_aviso text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS lembrete_horarios text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS followup_horas text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS inadimplencia_aviso text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS suspenso_em text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS cancelar_em text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_valor text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_cliente_id text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_assinatura_id text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_taxa_id text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_link text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_cobranca_em text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_taxa_em text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS asaas_ultimo_pagamento text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS link_privacidade text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS expurgo_em text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS expurgo_aviso text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS parado_aviso text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pausa_humano_horas text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS aprovacao_registro text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS franquia_mensagens text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS limitar_franquia text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pesquisa_ativa text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pesquisa_horas text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS pesquisa_nota_minima text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS link_avaliacao_google text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS assistente_dono_ativa text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS dono_whatsapp text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS dono_pode_editar text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS briefing_horario text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS briefing_dias text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS dono_limite_dia text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS link_agendamento_ativo text NOT NULL DEFAULT '';
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS link_agendamento text NOT NULL DEFAULT '';

CREATE INDEX IF NOT EXISTS cadastro_inbox_idx ON cadastro (inbox_id);
CREATE INDEX IF NOT EXISTS cadastro_token_autoedicao_idx ON cadastro (token_autoedicao);

CREATE TABLE IF NOT EXISTS faq (
  row_number serial,
  inbox_id text NOT NULL DEFAULT '',
  ativo text NOT NULL DEFAULT '',
  pergunta text NOT NULL DEFAULT '',
  resposta text NOT NULL DEFAULT '',
  categoria text NOT NULL DEFAULT ''
);
-- (colunas que faltarem numa tabela criada antes)
ALTER TABLE faq ADD COLUMN IF NOT EXISTS inbox_id text NOT NULL DEFAULT '';
ALTER TABLE faq ADD COLUMN IF NOT EXISTS ativo text NOT NULL DEFAULT '';
ALTER TABLE faq ADD COLUMN IF NOT EXISTS pergunta text NOT NULL DEFAULT '';
ALTER TABLE faq ADD COLUMN IF NOT EXISTS resposta text NOT NULL DEFAULT '';
ALTER TABLE faq ADD COLUMN IF NOT EXISTS categoria text NOT NULL DEFAULT '';

CREATE INDEX IF NOT EXISTS faq_categoria_idx ON faq (categoria);
CREATE INDEX IF NOT EXISTS faq_inbox_idx ON faq (inbox_id);

CREATE TABLE IF NOT EXISTS nichos (
  row_number serial,
  tipo_negocio text NOT NULL DEFAULT '',
  ativo text NOT NULL DEFAULT '',
  termo_acao_principal text NOT NULL DEFAULT '',
  termo_servico text NOT NULL DEFAULT '',
  termo_profissional text NOT NULL DEFAULT '',
  papel_da_ia text NOT NULL DEFAULT '',
  roteiro text NOT NULL DEFAULT '',
  dados_obrigatorios_padrao text NOT NULL DEFAULT '',
  restricoes_padrao text NOT NULL DEFAULT ''
);
-- (colunas que faltarem numa tabela criada antes)
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS tipo_negocio text NOT NULL DEFAULT '';
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS ativo text NOT NULL DEFAULT '';
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS termo_acao_principal text NOT NULL DEFAULT '';
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS termo_servico text NOT NULL DEFAULT '';
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS termo_profissional text NOT NULL DEFAULT '';
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS papel_da_ia text NOT NULL DEFAULT '';
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS roteiro text NOT NULL DEFAULT '';
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS dados_obrigatorios_padrao text NOT NULL DEFAULT '';
ALTER TABLE nichos ADD COLUMN IF NOT EXISTS restricoes_padrao text NOT NULL DEFAULT '';

CREATE INDEX IF NOT EXISTS nichos_tipo_idx ON nichos (tipo_negocio);

-- Converte um valor JSON em texto do jeito que a planilha guardaria (nulo vira vazio).
CREATE OR REPLACE FUNCTION rx_texto(v jsonb) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN v IS NULL OR jsonb_typeof(v) = 'null' THEN ''
              WHEN jsonb_typeof(v) = 'string' THEN v #>> '{}'
              ELSE v::text END
$$;

-- Atualiza as linhas em que <chave> = dados-><chave>. Só mexe nas colunas que vierem em "dados" e existirem na tabela;
-- o resto do objeto é ignorado (como o mapeamento automático do Google Sheets). Devolve quantas linhas mudaram.
CREATE OR REPLACE FUNCTION rx_planilha_atualizar(tabela text, chave text, dados jsonb) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE sets text; valor text; n integer;
BEGIN
  IF tabela NOT IN ('cadastro', 'faq', 'nichos') THEN RAISE EXCEPTION 'tabela não permitida: %', tabela; END IF;
  IF dados IS NULL OR jsonb_typeof(dados) <> 'object' THEN RETURN 0; END IF;
  valor := rx_texto(dados -> chave);
  IF valor = '' THEN RETURN 0; END IF;
  SELECT string_agg(format('%I = %L', e.k, rx_texto(e.v)), ', ') INTO sets
    FROM jsonb_each(dados) e(k, v)
   WHERE e.k <> chave AND e.k <> 'row_number'
     AND e.k IN (SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = tabela);
  IF sets IS NULL THEN RETURN 0; END IF;
  EXECUTE format('UPDATE %I SET %s WHERE %I = %L', tabela, sets, chave, valor);
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;

-- Acrescenta uma linha (como "Append row" do Google Sheets). No cadastro, se o cliente_id já existir, atualiza a linha dele.
CREATE OR REPLACE FUNCTION rx_planilha_inserir(tabela text, dados jsonb) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE nomes text; valores text; sets text;
BEGIN
  IF tabela NOT IN ('cadastro', 'faq', 'nichos') THEN RAISE EXCEPTION 'tabela não permitida: %', tabela; END IF;
  IF dados IS NULL OR jsonb_typeof(dados) <> 'object' THEN RETURN 0; END IF;
  SELECT string_agg(format('%I', e.k), ', '), string_agg(format('%L', rx_texto(e.v)), ', '),
         string_agg(format('%I = EXCLUDED.%I', e.k, e.k), ', ') FILTER (WHERE e.k <> 'cliente_id')
    INTO nomes, valores, sets
    FROM jsonb_each(dados) e(k, v)
   WHERE e.k <> 'row_number'
     AND e.k IN (SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = tabela);
  IF nomes IS NULL THEN RETURN 0; END IF;
  IF tabela = 'cadastro' THEN
    IF rx_texto(dados -> 'cliente_id') = '' THEN RETURN 0; END IF;
    EXECUTE format('INSERT INTO cadastro (%s) VALUES (%s) ON CONFLICT (cliente_id) DO %s', nomes, valores,
                   CASE WHEN sets IS NULL THEN 'NOTHING' ELSE 'UPDATE SET ' || sets END);
  ELSE
    EXECUTE format('INSERT INTO %I (%s) VALUES (%s)', tabela, nomes, valores);
  END IF;
  RETURN 1;
END $$;
