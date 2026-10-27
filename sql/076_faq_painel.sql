-- RXSync: as perguntas frequentes da assistente editáveis pelo painel, em Assistente › O que ela sabe (S2 da #203).
-- O que é:
--   1) rx_faq_painel(clínica): as perguntas da clínica, as linhas da tabela faq com o marcador onb-<clínica>- (as do
--      onboarding, que o workflow 10 já usa no teste e depois do go-live), sem as apagadas (pergunta vazia), e quantas
--      perguntas antigas presas só às caixas da clínica, sem o marcador, continuam valendo (essas o painel não muda);
--   2) rx_faq_salvar(clínica, itens): grava a lista inteira que a tela mandou. Cada item é {id, pergunta, resposta}; id é o
--      row_number de uma linha da própria clínica (outro id é recusado). Limites: até 20 perguntas, pergunta com até 200
--      letras e resposta com até 800 (os mesmos do onboarding), as duas preenchidas. A pergunta que saiu da lista fica
--      vazia e desligada (como o workflow 25 apaga), e o workflow 10 ignora linha vazia; a nova reaproveita uma linha
--      vazia da clínica ou entra com o próximo marcador, desligada e sem caixa antes do go-live e ligada na caixa da
--      clínica depois (como o workflow 23 deixa). Grava pela rx_tabela_atualizar e pela rx_tabela_inserir;
--   3) rx_painel_acao_nivel com as duas ações novas do workflow 24 (faq_listar e faq_salvar), para todos (equipe e dono),
--      como os campos de conteúdo de "O que ela sabe" (só os de contato são do dono).
-- Quem usa: workflow 24 (Montar consulta agenda) e o banco (rx_painel_pode, pela rx_painel_acao_nivel).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE. Não cria tabela nem coluna.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_painel_acao_nivel (sql/075); só as duas ações
--   marcadas "sql/076" entram.
-- Revert: rodar de novo a rx_painel_acao_nivel do sql/075 (as funções novas podem ficar; o 24 antigo não as chama).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) ler

CREATE OR REPLACE FUNCTION rx_faq_painel(p_cliente text) RETURNS json LANGUAGE sql STABLE AS $$
  WITH c AS (SELECT cliente_id, 'onb-' || cliente_id || '-' AS marca,
                    array_remove(ARRAY[NULLIF(btrim(inbox_id), ''), NULLIF(btrim(inbox_id_whatsapp), ''), NULLIF(btrim(inbox_id_teste), '')], NULL) AS caixas
               FROM cadastro WHERE cliente_id = btrim(COALESCE(p_cliente, '')) AND btrim(COALESCE(p_cliente, '')) <> '' LIMIT 1)
  SELECT json_build_object('ok', EXISTS (SELECT 1 FROM c),
    'itens', COALESCE((SELECT json_agg(json_build_object('id', f.row_number, 'pergunta', f.pergunta, 'resposta', f.resposta) ORDER BY f.row_number)
                         FROM faq f, c WHERE left(f.categoria, length(c.marca)) = c.marca AND btrim(f.pergunta) <> ''), '[]'::json),
    'antigas', (SELECT count(*) FROM faq f, c WHERE left(f.categoria, length(c.marca)) <> c.marca AND upper(btrim(f.ativo)) = 'SIM'
                  AND btrim(f.inbox_id) = ANY (c.caixas) AND btrim(f.pergunta) <> '' AND btrim(f.resposta) <> ''),
    'limite', 20, 'limite_pergunta', 200, 'limite_resposta', 800);
$$;

-- ============================================================ 2) gravar a lista inteira

-- Devolve {ok: true, itens: N} ou {ok: false, mensagem}.
CREATE OR REPLACE FUNCTION rx_faq_salvar(p_cliente text, p_itens jsonb) RETURNS json LANGUAGE plpgsql AS $$
DECLARE v_cli text := btrim(COALESCE(p_cliente, '')); v_marca text; v_caixa text := ''; v_ativo text := 'NAO';
  it jsonb; v_id bigint; v_p text; v_r text; v_cat text; v_n int := 0; v_ids bigint[] := '{}'; v_prox int;
BEGIN
  IF v_cli = '' OR NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = v_cli) THEN
    RETURN json_build_object('ok', false, 'mensagem', 'Não encontrei a clínica.');
  END IF;
  IF p_itens IS NULL OR jsonb_typeof(p_itens) <> 'array' THEN RETURN json_build_object('ok', false, 'mensagem', 'Lista inválida.'); END IF;
  IF jsonb_array_length(p_itens) > 20 THEN RETURN json_build_object('ok', false, 'mensagem', 'São até 20 perguntas.'); END IF;
  v_marca := 'onb-' || v_cli || '-';
  -- conferir tudo antes de gravar: textos, tamanhos, ids da própria clínica e perguntas repetidas
  FOR it IN SELECT * FROM jsonb_array_elements(p_itens) LOOP
    v_p := btrim(regexp_replace(COALESCE(it ->> 'pergunta', ''), '\s+', ' ', 'g')); v_r := btrim(COALESCE(it ->> 'resposta', ''));
    IF v_p = '' OR v_r = '' THEN RETURN json_build_object('ok', false, 'mensagem', 'Toda pergunta precisa de uma resposta.'); END IF;
    IF length(v_p) > 200 THEN RETURN json_build_object('ok', false, 'mensagem', 'A pergunta tem até 200 letras.'); END IF;
    IF length(v_r) > 800 THEN RETURN json_build_object('ok', false, 'mensagem', 'A resposta tem até 800 letras.'); END IF;
    IF COALESCE(it ->> 'id', '') <> '' THEN
      IF (it ->> 'id') !~ '^\d{1,15}$' OR NOT EXISTS (SELECT 1 FROM faq WHERE row_number = (it ->> 'id')::bigint AND left(categoria, length(v_marca)) = v_marca) THEN
        RETURN json_build_object('ok', false, 'mensagem', 'Uma das perguntas não é desta clínica. Abra a tela de novo.');
      END IF;
      v_ids := v_ids || (it ->> 'id')::bigint;
    END IF;
  END LOOP;
  IF (SELECT count(DISTINCT lower(btrim(regexp_replace(e ->> 'pergunta', '\s+', ' ', 'g')))) FROM jsonb_array_elements(p_itens) e) < jsonb_array_length(p_itens) THEN
    RETURN json_build_object('ok', false, 'mensagem', 'Há perguntas repetidas.');
  END IF;
  IF (SELECT count(DISTINCT x) FROM unnest(v_ids) x) < cardinality(v_ids) THEN RETURN json_build_object('ok', false, 'mensagem', 'Lista inválida.'); END IF;
  -- depois do go-live, as linhas da clínica estão ligadas numa caixa (workflow 23): a nova entra igual
  SELECT btrim(inbox_id), 'SIM' INTO v_caixa, v_ativo FROM faq
   WHERE left(categoria, length(v_marca)) = v_marca AND upper(btrim(ativo)) = 'SIM' AND btrim(inbox_id) <> '' ORDER BY row_number DESC LIMIT 1;
  IF v_ativo IS NULL THEN v_caixa := ''; v_ativo := 'NAO'; END IF;
  -- as que saíram da lista: vazias e desligadas
  FOR v_cat IN SELECT categoria FROM faq WHERE left(categoria, length(v_marca)) = v_marca AND btrim(pergunta) <> '' AND NOT (row_number = ANY (v_ids)) LOOP
    PERFORM rx_tabela_atualizar('faq', 'categoria', jsonb_build_object('categoria', v_cat, 'ativo', 'NAO', 'pergunta', '', 'resposta', ''));
  END LOOP;
  SELECT COALESCE(max(substring(categoria FROM length(v_marca) + 1)::int), 0) + 1 INTO v_prox FROM faq
   WHERE left(categoria, length(v_marca)) = v_marca AND substring(categoria FROM length(v_marca) + 1) ~ '^\d{1,6}$';
  FOR it IN SELECT * FROM jsonb_array_elements(p_itens) LOOP
    v_p := btrim(regexp_replace(it ->> 'pergunta', '\s+', ' ', 'g')); v_r := btrim(it ->> 'resposta');
    IF COALESCE(it ->> 'id', '') <> '' THEN
      SELECT categoria INTO v_cat FROM faq WHERE row_number = (it ->> 'id')::bigint;
      PERFORM rx_tabela_atualizar('faq', 'categoria', jsonb_build_object('categoria', v_cat, 'pergunta', v_p, 'resposta', v_r));
    ELSE
      -- reaproveita uma linha vazia da clínica, ou cria a próxima
      SELECT categoria INTO v_cat FROM faq WHERE left(categoria, length(v_marca)) = v_marca AND btrim(pergunta) = '' AND NOT (row_number = ANY (v_ids))
       ORDER BY row_number LIMIT 1;
      IF v_cat IS NOT NULL THEN
        PERFORM rx_tabela_atualizar('faq', 'categoria', jsonb_build_object('categoria', v_cat, 'pergunta', v_p, 'resposta', v_r, 'ativo', v_ativo, 'inbox_id', v_caixa));
        v_ids := v_ids || (SELECT row_number::bigint FROM faq WHERE categoria = v_cat LIMIT 1);
      ELSE
        PERFORM rx_tabela_inserir('faq', jsonb_build_object('categoria', v_marca || v_prox, 'pergunta', v_p, 'resposta', v_r, 'ativo', v_ativo, 'inbox_id', v_caixa));
        v_prox := v_prox + 1;
      END IF;
    END IF;
    v_n := v_n + 1;
  END LOOP;
  RETURN json_build_object('ok', true, 'itens', v_n);
END $$;

-- ============================================================ 3) as ações novas no nível do painel

-- (cópia do sql/075; sql/076: faq_listar e faq_salvar, para todos)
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

