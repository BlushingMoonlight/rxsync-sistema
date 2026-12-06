SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/137 · O cadastro progressivo, o pagar (o PR CP-4 do docs/planos/2026-12-05-cadastro-progressivo.md; DEC-263,
-- DEC-265, DEC-270, DEC-280 e DEC-283).
-- O que é: a conta que nasceu pelo caminho novo (DEC-280) fica "Em teste", sem plano e sem os dados da cobrança. No
-- painel, em Conta › Plano e pagamento › Escolher o plano (o D6 do desenho aprovado), o dono escolhe o plano, o ciclo, a
-- Implantação completa e passa o CPF ou o CNPJ, o nome de quem paga (a razão social, no CNPJ), o CEP e o número. A
-- rx_conta_pagar confere tudo, grava no cadastro os mesmos campos que o contratar de hoje grava no aceite (o plano, o
-- valor da tabela precos, o ciclo, a forma, a Implantação completa, o documento, a razão social e o endereço, só com
-- dígitos no documento e no CEP) e marca o pedido de pagamento como o "pagar o teste" de hoje (trial_aviso = "painel
-- <hora>"). Daí o workflow 24 chama o /cobrar-agora do 30, que cria o cliente e a assinatura no Asaas como já faz no
-- teste (o primeiro vencimento no fim do teste). Nenhuma lógica de cobrança nova: só o caminho até ela.
--   1) rx_cpf_cnpj_ok: o dígito verificador do CPF e do CNPJ (a mesma conta do 20, auditoria #20);
--   2) rx_conta_pagar(sessão, dados): só o dono, pela sessão do painel; só a conta "Em teste" sem plano, depois de a
--      assistente ir ao ar (o teste começa no go-live) e até 15 dias depois do fim do teste (depois, os dados são apagados);
--      sem cobrança já gerada nem pedida há menos de 15 minutos;
--   3) rx_painel_acao_nivel (copiada do sql/136): a ação nova assinatura_escolher_plano, na lista do dono.
--   4) rx_central_ia_prompt (copiada do sql/133): o assistente da Central (06) passa a conhecer o lugar novo, gerado pelo
--      scripts/ia_listas.mjs da lista dos caminhos de toque. Nada mais muda nela.
-- O que não muda: o contratar de hoje (o faturamento no aceite, pelo 20), o "pagar o teste" de quem já tem plano, o 30, o
-- 31 e o onboarding de quem está no meio do cadastro antigo (o 21 e o 22). A conta com plano recebe a recusa desta ação.
-- Quem usa: workflow 24 (ação assinatura_escolher_plano) e workflow 06 (a rx_central_ia_prompt, pela rx_central_ia_pegar).
-- Pode rodar de novo: sim (só CREATE OR REPLACE e COMMENT).
-- =====================================================================================================================

-- ============================================================ 1) o CPF e o CNPJ
CREATE OR REPLACE FUNCTION rx_cpf_cnpj_ok(p_doc text) RETURNS boolean LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE d text := regexp_replace(COALESCE(p_doc, ''), '\D', '', 'g'); s int; r int; i int; p int[];
BEGIN
  IF length(d) = 11 THEN
    IF d ~ '^(\d)\1{10}$' THEN RETURN false; END IF;
    s := 0; FOR i IN 1..9 LOOP s := s + substr(d, i, 1)::int * (11 - i); END LOOP;
    r := 11 - s % 11; IF r >= 10 THEN r := 0; END IF;
    IF r <> substr(d, 10, 1)::int THEN RETURN false; END IF;
    s := 0; FOR i IN 1..10 LOOP s := s + substr(d, i, 1)::int * (12 - i); END LOOP;
    r := 11 - s % 11; IF r >= 10 THEN r := 0; END IF;
    RETURN r = substr(d, 11, 1)::int;
  ELSIF length(d) = 14 THEN
    IF d ~ '^(\d)\1{13}$' THEN RETURN false; END IF;
    p := ARRAY[5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    s := 0; FOR i IN 1..12 LOOP s := s + substr(d, i, 1)::int * p[i]; END LOOP;
    r := s % 11; r := CASE WHEN r < 2 THEN 0 ELSE 11 - r END;
    IF r <> substr(d, 13, 1)::int THEN RETURN false; END IF;
    p := ARRAY[6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    s := 0; FOR i IN 1..13 LOOP s := s + substr(d, i, 1)::int * p[i]; END LOOP;
    r := s % 11; r := CASE WHEN r < 2 THEN 0 ELSE 11 - r END;
    RETURN r = substr(d, 14, 1)::int;
  END IF;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_cpf_cnpj_ok(text) IS 'O dígito verificador do CPF (11 dígitos) ou do CNPJ (14 dígitos), sem a máscara (sql/137, DEC-283; a mesma conta do workflow 20).';

-- ============================================================ 2) o pagar
-- A data de um texto do cadastro (AAAA-MM-DD ou DD/MM/AAAA, como o 25 e o 30 leem).
CREATE OR REPLACE FUNCTION rx_dia_texto(p text) RETURNS date LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE m text[];
BEGIN
  m := regexp_match(btrim(COALESCE(p, '')), '^(\d{4})-(\d{2})-(\d{2})');
  IF m IS NOT NULL THEN RETURN make_date(m[1]::int, m[2]::int, m[3]::int); END IF;
  m := regexp_match(btrim(COALESCE(p, '')), '^(\d{1,2})/(\d{1,2})/(\d{4})');
  IF m IS NOT NULL THEN RETURN make_date(m[3]::int, m[2]::int, m[1]::int); END IF;
  RETURN NULL;
EXCEPTION WHEN others THEN RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_dia_texto(text) IS 'A data de um texto do cadastro, em AAAA-MM-DD ou DD/MM/AAAA (sql/137); NULL quando não é data.';

-- dados (a página, Conta › Plano e pagamento › Escolher o plano):
--   plano  essencial ou gestao;  forma  mensal, parcelado (anual em 12x) ou avista (anual à vista);
--   documento  o CPF ou o CNPJ de quem paga;  nome  a razão social (CNPJ) ou o nome de quem paga (CPF);
--   cep, logradouro, numero, complemento, bairro, cidade, uf  o endereço (a página preenche pela consulta do CNPJ e do CEP);
--   implantacao  true para a Implantação completa (opcional, uma vez só).
-- Devolve {ok, mensagem, campo (o campo com erro)} ou {ok: true, cliente_id, plano, valor, forma, implantacao, vencimento}.
CREATE OR REPLACE FUNCTION rx_conta_pagar(p_sessao text, p_dados jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  u painel_usuarios := rx_painel_pessoa(p_sessao);
  c cadastro;
  d jsonb := CASE WHEN jsonb_typeof(p_dados) = 'object' THEN p_dados ELSE '{}'::jsonb END;
  v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
  v_fim date; v_painel timestamptz;
  v_plano text; v_forma text; v_doc text; v_nome text; v_cep text; v_log text; v_num text; v_comp text; v_bairro text;
  v_cidade text; v_uf text; v_impl boolean; v_precos jsonb := rx_precos(); v_valor text; v_setup text; v_venc date;
  v_end text;
  t text;
  erro CONSTANT text := 'Não deu para escolher o plano agora. Fale com a nossa equipe.';
BEGIN
  IF u.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'entrar', true, 'mensagem', 'Sua entrada no painel venceu. Entre de novo.'); END IF;
  IF u.papel <> 'dono' THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta pode fazer isso. A sua entrada no painel é da equipe.'); END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = u.cliente_id ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', erro); END IF;

  -- Só a conta em teste sem plano (a do caminho novo, DEC-280). Quem já tem plano usa o "pagar o teste" de hoje.
  IF lower(btrim(COALESCE(c.modalidade, ''))) <> 'teste' OR btrim(COALESCE(c.plano, '')) <> '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'O plano desta conta já está escolhido. Atualize a página para ver o pagamento.');
  END IF;
  IF btrim(COALESCE(c.status, '')) IN ('Pago', 'Dados apagados', 'Cancelado', 'Suspenso') OR btrim(COALESCE(c.cancelar_em, '')) <> '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', erro);
  END IF;
  IF btrim(COALESCE(c.asaas_cobranca_em, '')) <> '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'O pagamento já foi gerado. Atualize a página para ver o link.');
  END IF;
  IF COALESCE(c.trial_aviso, '') ~ '^painel \d{4}-\d{2}-\d{2}T\d{2}:\d{2}' THEN
    BEGIN v_painel := substring(c.trial_aviso FROM 8)::timestamptz; EXCEPTION WHEN others THEN v_painel := NULL; END;
    IF v_painel > now() - interval '15 minutes' THEN
      RETURN jsonb_build_object('ok', false, 'mensagem', 'O pagamento já está sendo gerado. Atualize a página em instantes.');
    END IF;
  END IF;
  -- O teste começa no go-live (o 23 grava o último dia em trial_fim). Antes, não há o que cobrar ainda.
  v_fim := rx_dia_texto(c.trial_fim);
  IF v_fim IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'O plano é escolhido depois que a assistente entrar no ar: os 7 dias grátis começam nesse dia. Conecte o WhatsApp primeiro.');
  END IF;
  IF v_fim + 15 < v_hoje THEN RETURN jsonb_build_object('ok', false, 'mensagem', erro); END IF;

  -- O plano e o ciclo: o valor é sempre o da tabela precos (rx_precos), nunca o da página.
  v_plano := lower(btrim(COALESCE(d->>'plano', '')));
  IF v_plano NOT IN ('essencial', 'gestao') THEN RETURN jsonb_build_object('ok', false, 'campo', 'plano', 'mensagem', 'Escolha o plano.'); END IF;
  v_forma := lower(btrim(COALESCE(d->>'forma', '')));
  IF v_forma NOT IN ('mensal', 'parcelado', 'avista') THEN RETURN jsonb_build_object('ok', false, 'campo', 'forma', 'mensagem', 'Escolha o ciclo.'); END IF;
  v_valor := v_precos->v_plano->>v_forma;
  IF COALESCE(v_valor, '') = '' OR COALESCE(v_precos->>'implantacao', '') = '' THEN RETURN jsonb_build_object('ok', false, 'mensagem', erro); END IF;
  v_impl := COALESCE(d->'implantacao' = 'true'::jsonb, false) OR lower(COALESCE(d->>'implantacao', '')) IN ('sim', 'true');
  v_setup := CASE WHEN v_impl THEN v_precos->>'implantacao' ELSE '0' END;

  -- Quem paga: o CPF ou o CNPJ (só dígitos), com o dígito verificador; o nome (a razão social no CNPJ).
  v_doc := regexp_replace(COALESCE(d->>'documento', ''), '\D', '', 'g');
  IF length(v_doc) NOT IN (11, 14) THEN RETURN jsonb_build_object('ok', false, 'campo', 'documento', 'mensagem', 'O CPF tem 11 números, e o CNPJ, 14. Confira.'); END IF;
  IF NOT rx_cpf_cnpj_ok(v_doc) THEN
    RETURN jsonb_build_object('ok', false, 'campo', 'documento', 'mensagem', CASE WHEN length(v_doc) = 14 THEN 'Este CNPJ não existe. Confira os números.' ELSE 'Este CPF não existe. Confira os números.' END);
  END IF;
  v_nome := left(regexp_replace(btrim(COALESCE(d->>'nome', '')), '\s+', ' ', 'g'), 120);
  IF length(v_nome) < 3 THEN
    RETURN jsonb_build_object('ok', false, 'campo', 'nome', 'mensagem', CASE WHEN length(v_doc) = 14 THEN 'Escreva a razão social.' ELSE 'Escreva o nome de quem paga.' END);
  END IF;

  -- O endereço da cobrança: o CEP com 8 dígitos, a rua e o número.
  v_cep := regexp_replace(COALESCE(d->>'cep', ''), '\D', '', 'g');
  IF length(v_cep) <> 8 THEN RETURN jsonb_build_object('ok', false, 'campo', 'cep', 'mensagem', 'O CEP tem 8 números. Confira.'); END IF;
  v_log := left(btrim(COALESCE(d->>'logradouro', '')), 120);
  IF v_log = '' THEN RETURN jsonb_build_object('ok', false, 'campo', 'logradouro', 'mensagem', 'Escreva a rua do endereço.'); END IF;
  v_num := left(btrim(COALESCE(d->>'numero', '')), 10);
  IF v_num = '' THEN RETURN jsonb_build_object('ok', false, 'campo', 'numero', 'mensagem', 'Escreva o número do endereço (ou "s/n").'); END IF;
  v_comp := left(btrim(COALESCE(d->>'complemento', '')), 60);
  v_bairro := left(btrim(COALESCE(d->>'bairro', '')), 80);
  v_cidade := left(btrim(COALESCE(d->>'cidade', '')), 80);
  v_uf := upper(left(regexp_replace(COALESCE(d->>'uf', ''), '[^A-Za-z]', '', 'g'), 2));
  v_end := concat_ws(', ', v_log || ', ' || v_num, NULLIF(v_comp, ''), NULLIF(v_bairro, ''),
    NULLIF(v_cidade || CASE WHEN v_uf <> '' THEN '/' || v_uf ELSE '' END, ''), 'CEP ' || substr(v_cep, 1, 5) || '-' || substr(v_cep, 6));

  -- O primeiro vencimento, como o 30 decide para o teste: o último dia do teste, ou daqui a 2 dias se ele já passou.
  v_venc := greatest(v_fim, v_hoje + 2);
  t := to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"');
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object(
    'cliente_id', c.cliente_id,
    'plano', CASE v_plano WHEN 'gestao' THEN 'Gestao' ELSE 'Essencial' END,
    'valor_mensal', v_valor, 'valor_setup', v_setup, 'implantacao_completa', CASE WHEN v_impl THEN 'SIM' ELSE '' END,
    '_ciclo', CASE WHEN v_forma = 'mensal' THEN 'mensal' ELSE 'anual' END, '_forma_pagamento', v_forma,
    '_tipo_pessoa', CASE WHEN length(v_doc) = 14 THEN 'pj' ELSE 'pf' END,
    'cnpj', CASE WHEN length(v_doc) = 14 THEN v_doc ELSE '' END,
    'representante_cpf', CASE WHEN length(v_doc) = 11 THEN v_doc ELSE COALESCE(c.representante_cpf, '') END,
    'razao_social', v_nome, 'endereco_faturamento', v_end,
    '_cep', v_cep, '_logradouro', v_log, '_numero', v_num, '_complemento', v_comp, '_bairro', v_bairro, '_cidade', v_cidade, '_uf', v_uf,
    -- o mesmo pedido do "pagar o teste" de hoje: o /cobrar-agora vale por 15 minutos, e o relógio do 30 espera 10
    'trial_aviso', 'painel ' || t,
    'atualizado_em', to_char(v_hoje, 'YYYY-MM-DD')));
  RETURN jsonb_build_object('ok', true, 'cliente_id', c.cliente_id,
    'plano', CASE v_plano WHEN 'gestao' THEN 'Gestão Inteligente' ELSE 'Essencial' END, 'valor', v_valor, 'forma', v_forma,
    'implantacao', CASE WHEN v_impl THEN v_precos->>'implantacao' ELSE '' END, 'vencimento', to_char(v_venc, 'DD/MM/YYYY'),
    'documento', CASE WHEN length(v_doc) = 14 THEN 'CNPJ' ELSE 'CPF' END);
END $$;
COMMENT ON FUNCTION rx_conta_pagar(text, jsonb) IS 'O pagar do cadastro progressivo (sql/137, DEC-283): o dono da conta em teste sem plano escolhe o plano e passa os dados da cobrança; grava como o contratar de hoje e pede a cobrança ao 30 como o "pagar o teste" (trial_aviso = painel <hora>).';

-- ============================================================ 3) a ação nova, só do dono
-- rx_painel_acao_nivel copiada do sql/136; só a ação nova assinatura_escolher_plano, na lista do dono (um SQL futuro que
-- mexer nela parte desta versão).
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
COMMENT ON FUNCTION rx_painel_acao_nivel(text) IS 'Quem pode cada ação do painel: todos (dono e equipe) ou só o dono (DEC-115). Desde o sql/137, também a assinatura_escolher_plano (DEC-283).';

-- ============================================================ 4) o assistente da Central
-- rx_central_ia_prompt copiada do sql/133. Mudança (sql/137, DEC-283): os lugares do painel com Conta › Plano e pagamento › Escolher o plano.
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
    || '- Lugares do painel da clínica (o que a clínica vê em /painel/): quando disser onde a clínica muda algo, use só um destes caminhos (entre parênteses, o que fica em cada lugar): Agenda; Agenda › Ajustes da agenda; Agenda › Ajustes da agenda › Feriados (Não atender em feriados); Agenda › Ajustes da agenda › Horários de atendimento; Agenda › Ajustes da agenda › Importações da agenda; Agenda › Ajustes da agenda › Importar a agenda de outro sistema; Agenda › Ajustes da agenda › Link de agendamento do seu sistema (Enviar link de agendamento, Link de agendamento); Agenda › Ajustes da agenda › Médicos e tipos (Agenda por médico); Agenda › Ajustes da agenda › Perguntas antes de agendar (Perguntas antes de agendar); Agenda › Ajustes da agenda › Receber dos pacientes (Mandar o link de pagamento depois de marcar, Link de pagamento da clínica, Frase que vai junto, Valor da consulta, para o Asaas, Mandar também no lembrete); Agenda › Ajustes da agenda › Regras da agenda (Duração da consulta, Intervalo entre consultas, Antecedência mínima, Marcar com até quantos dias, Fuso horário, Agrupar pacientes); Agenda › Ajustes da agenda › Reservio (Integração com o Reservio); Agenda › Documentos; Agenda › Lista de espera; Agenda › Mais › Bloquear horário; Agenda › Nova consulta; Assistente; Assistente › Informações extras (Informações extras); Assistente › Jeito de conversar (Primeira mensagem, Tom de voz, Horário de funcionamento, Horário da equipe, Fora do horário da equipe, Política de privacidade da clínica); Assistente › Limites (Assuntos que ela evita, Palavras proibidas, Números que ela não responde, Regras de linguagem); Assistente › Mensagens automáticas (Lembretes de consulta, Pesquisa de satisfação, Quando perguntar, Link de avaliação no Google, Avisar retorno vencido, Prazo de retorno padrão, Convidar quem sumiu, Convidar depois de, Limite de avisos por dia); Assistente › O que ela faz (Leitura de fotos e PDFs, Agendamento pela assistente, Resumo do paciente, Lista de espera, Reconhecer quem volta, 1ª vez ou retorno no resumo); Assistente › Perguntas frequentes; Assistente › Sua clínica (Nome da clínica, Apresentação, Serviços e consultas, O que vocês não fazem, Profissionais, Endereço, Como chegar); Assistente › Urgência e equipe (O que é urgência, Resposta de urgência, Telefone de urgência, Quando chamar alguém da equipe, WhatsApp que recebe os avisos, Pausa quando a equipe responde); Assistente › Valores, convênios e regras (Preços, Formas de pagamento, Convênios, Regras de agendamento); Conta; Conta › Acessos recentes; Conta › Assistente de gestão (Assistente de gestão, Números autorizados, Pode fazer alterações, Resumo da agenda no WhatsApp, Dias do resumo); Conta › Baixar meus dados; Conta › Contato e responsável técnico (E-mail da conta, Telefone do responsável, Telefone da recepção, Responsável técnico, Registro no conselho, Quem atende no WhatsApp, Sistema de gestão que vocês usam); Conta › Dados do contrato; Conta › Equipe; Conta › O que mudou no painel; Conta › Plano e pagamento; Conta › Plano e pagamento › Escolher o plano; Conta › WhatsApp da clínica; Hoje; Hoje › Ver resultados; Pacientes; Pacientes › Novo paciente; Pacientes › Organizar; Pacientes › Organizar › Importações; Pacientes › Organizar › Importar pacientes; Pacientes › Organizar › Possíveis duplicados. Nunca invente outro caminho; se o assunto não estiver nesta lista, diga para a clínica procurar pelo nome na lupa do painel.'
    -- lugares-ia: fim
    ;
$$;
