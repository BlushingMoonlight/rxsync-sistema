-- sql/093: grupo B do plano de 10/11/2026 (DEC-205 e DEC-206): excluir a clínica na hora, congelar e reativar, a lista
-- da Central sem as clínicas que saíram, o cadastro numa folha só e os dados (pacientes e agenda) junto com as conversas.
-- O que é:
--   1) cadastro: as colunas do congelamento (congelado_em, congelado_ate, congelado_status_antes, congelado_proximo_venc,
--      congelado_dias_total);
--   2) rx_dados_clinica_csv: a agenda e os pacientes da clínica em planilha (CSV), as mesmas colunas do "Baixar meus
--      dados" do painel, para o 31 mandar junto com as conversas ao e-mail do cadastro (cláusula 19.2: o histórico das
--      conversas e os registros de contatos). Vale também com a clínica congelada (pedido do Jean);
--   3) rx_painel_aberto (copiada do sql/059): a clínica congelada não entra no painel; as sessões dela acabam no próximo
--      toque (a rx_painel_sessao_cliente já confere a rx_painel_aberto);
--   4) rx_asaas_pedido_resultado (copiada do sql/029): o pedido "assinatura_recriar" grava no cadastro o código da
--      assinatura nova que o Asaas devolveu (o efeito fixo do pedido não tem como saber o código);
--   5) rx_central_tela_clientes (copiada do sql/027): cada clínica leva também o cancelar_em, o congelado_ate e se ela
--      saiu (cancelada, com os dados apagados, sendo excluída ou com o encerramento marcado para hoje ou antes). A lista
--      "Todas" da Central deixa essas de fora (elas ficam no filtro "Canceladas e excluídas");
--   6) rx_clinica_apagar_ja: apaga na hora o que é do banco de qualquer clínica (de teste ou de verdade a pedido dela) e
--      marca "Excluir agora"; a Central chama o 31 na hora para apagar a Evolution e o Chatwoot (antes, só na rodada das
--      8h10). Substitui a rx_clinica_teste_apagar_ja (sql/086), que fica sem uso;
--   7) rx_central_clinicas (copiada do sql/086) com:
--      - cliente_excluir: clínica de teste, como antes, mas o WhatsApp e o Chatwoot saem na hora; clínica de verdade A
--        PEDIDO DELA (a_pedido = true, com o pedido escrito no motivo e como ela pediu): apaga tudo na hora e guarda só
--        o mínimo (o cadastro, o aceite, o pedido em combinados_comerciais e o registro da Central); clínica de verdade
--        sem o pedido: encerra hoje como antes, mas a assistente para e o WhatsApp desconecta na hora (cláusula 19.1);
--      - cliente_congelar (nível 3): para a cobrança (cancela a assinatura no Asaas pela fila), o painel, a assistente e
--        as rotinas, desconecta o WhatsApp e guarda os dados, por 90 dias;
--      - cliente_congelar_renovar (nível 2): mais 90 dias;
--      - cliente_descongelar (nível 3, "Reativar"): volta ao que era, recria a assinatura no Asaas (pela fila) com o
--        próximo vencimento escolhido (o sugerido é o antigo mais os dias congelados: o fim do ano contratado anda junto)
--        e soma os dias congelados (congelado_dias_total);
--      - cliente_editar_cadastro (nível 2; 3 quando o e-mail de entrada do dono muda): o contato, a empresa, o e-mail de
--        entrada do dono e, na clínica de teste, a modalidade, numa folha só (antes eram três botões);
--   8) rx_central_niveis (copiada do sql/086) com as ações novas;
--   9) rx_central_ia_acoes (copiada do sql/090): as ações novas ficam fora do assistente da Central, como as da DEC-190;
--  10) rx_central_tela_cliente (copiada do sql/071): o congelamento e o e-mail de entrada do dono na ficha.
-- Quem usa: workflows 04 (Executar ação e o "Chamar o 31 agora"), 29 e 24 (rx_painel_aberto), 31 (Ler a clínica (agora),
-- Ler pacientes e agenda, Registrar resultado (Asaas)) e a Central (Clientes).
-- Pode rodar de novo: ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) o congelamento no cadastro
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS congelado_em text NOT NULL DEFAULT '';            -- dia em que a clínica foi congelada (AAAA-MM-DD)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS congelado_ate text NOT NULL DEFAULT '';           -- até quando vale o congelamento (90 dias, renovável)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS congelado_status_antes text NOT NULL DEFAULT '';  -- a situação antes de congelar (volta a ela ao reativar)
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS congelado_proximo_venc text NOT NULL DEFAULT '';  -- o próximo vencimento que a assinatura tinha ao congelar
ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS congelado_dias_total text NOT NULL DEFAULT '';    -- dias congelados somados (o fim do ano contratado anda junto)
COMMENT ON COLUMN cadastro.congelado_em IS 'Dia em que a Central congelou a clínica (AAAA-MM-DD; sql/093, DEC-206). Vazio: não está congelada.';
COMMENT ON COLUMN cadastro.congelado_ate IS 'Até quando vale o congelamento (90 dias, renovável pela Central; o 31 avisa 7 dias antes e no dia). sql/093, DEC-206.';
COMMENT ON COLUMN cadastro.congelado_status_antes IS 'A situação antes de congelar (Ativo ou Pago); "Reativar" volta a ela (sql/093, DEC-206).';
COMMENT ON COLUMN cadastro.congelado_proximo_venc IS 'O próximo vencimento da assinatura no dia do congelamento (da foto do Asaas); a Central sugere este dia mais os dias congelados ao reativar (sql/093, DEC-206).';
COMMENT ON COLUMN cadastro.congelado_dias_total IS 'Soma dos dias que a clínica ficou congelada; no plano anual, o fim dos 12 meses anda o mesmo tanto (sql/093, DEC-206).';

-- ============================================================ 2) a agenda e os pacientes em planilha (CSV)
-- As mesmas colunas e o mesmo cuidado do "Baixar meus dados" do painel (painel/fonte/11_conta.js): separador vírgula, a
-- célula que começa com = + - @ ganha um apóstrofo (a planilha não executa fórmula vinda de um campo) e o BOM do UTF-8.
CREATE OR REPLACE FUNCTION rx_csv_celula(v text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN t ~ '[",;\n\r]' THEN '"' || replace(t, '"', '""') || '"' ELSE t END
    FROM (SELECT CASE WHEN COALESCE(v, '') ~ '^[=+\-@\t\r]' THEN '''' || v ELSE COALESCE(v, '') END AS t) x;
$$;
COMMENT ON FUNCTION rx_csv_celula(text) IS 'Uma célula de planilha (CSV), como o painel faz: aspas quando precisa e um apóstrofo antes de fórmula (sql/093).';

CREATE OR REPLACE FUNCTION rx_dados_clinica_csv(p_cliente text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v_fuso text; v_agenda text; v_pac text; n_ag int; n_pac int;
  bom CONSTANT text := chr(65279);
BEGIN
  SELECT COALESCE(NULLIF(btrim(fuso_horario), ''), 'America/Sao_Paulo') INTO v_fuso FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1;
  IF v_fuso IS NULL OR v_fuso NOT IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha') THEN v_fuso := 'America/Sao_Paulo'; END IF;
  SELECT count(*), string_agg(linha, E'\r\n' ORDER BY a_inicio, a_id) INTO n_ag, v_agenda FROM (
    SELECT a.inicio AS a_inicio, a.id AS a_id, concat_ws(',', rx_csv_celula(a.id::text),
      rx_csv_celula(to_char(a.inicio AT TIME ZONE v_fuso, 'YYYY-MM-DD HH24:MI')), rx_csv_celula(to_char(a.fim AT TIME ZONE v_fuso, 'YYYY-MM-DD HH24:MI')),
      rx_csv_celula(a.status), rx_csv_celula(a.nome_paciente), rx_csv_celula(a.telefone_paciente), rx_csv_celula(a.paciente_id),
      rx_csv_celula(a.servico), rx_csv_celula(COALESCE(m.nome, '')), rx_csv_celula(a.observacoes),
      rx_csv_celula(CASE WHEN a.presenca_confirmada IS TRUE THEN 'sim' WHEN a.presenca_confirmada IS FALSE THEN 'não' ELSE '' END),
      rx_csv_celula(to_char(a.pago_em AT TIME ZONE v_fuso, 'YYYY-MM-DD HH24:MI')), rx_csv_celula(a.criado_por),
      rx_csv_celula(to_char(a.criado_em AT TIME ZONE v_fuso, 'YYYY-MM-DD HH24:MI')), rx_csv_celula(a.pesquisa_nota::text)) AS linha
    FROM agendamentos a LEFT JOIN medicos m ON m.id = a.medico_id AND m.cliente_id = a.cliente_id
   WHERE a.cliente_id = p_cliente) x;
  SELECT count(*), string_agg(linha, E'\r\n' ORDER BY p_criado, p_id) INTO n_pac, v_pac FROM (
    SELECT p.criado_em AS p_criado, p.paciente_id AS p_id, concat_ws(',', rx_csv_celula(p.paciente_id), rx_csv_celula(p.nome),
      rx_csv_celula(p.telefone), rx_csv_celula(p.email), rx_csv_celula(p.data_nascimento::text), rx_csv_celula(p.observacao),
      rx_csv_celula(p.origem), rx_csv_celula(to_char(p.criado_em AT TIME ZONE v_fuso, 'YYYY-MM-DD')),
      rx_csv_celula(to_char(p.ultima_consulta AT TIME ZONE v_fuso, 'YYYY-MM-DD')),
      rx_csv_celula(to_char(p.nao_contatar_em AT TIME ZONE v_fuso, 'YYYY-MM-DD'))) AS linha
    FROM pacientes p WHERE p.cliente_id = p_cliente) x;
  RETURN jsonb_build_object(
    'agenda', bom || 'Código,Início,Fim,Situação,Paciente,Telefone,Código do paciente,Serviço,Médico,Observações,Presença confirmada,Paga em,Marcada por,Criada em,Nota da pesquisa'
              || CASE WHEN n_ag > 0 THEN E'\r\n' || v_agenda ELSE '' END,
    'pacientes', bom || 'Código,Nome,Telefone,E-mail,Nascimento,Observação,Origem,Cadastrado em,Última consulta,Não contatar desde'
              || CASE WHEN n_pac > 0 THEN E'\r\n' || v_pac ELSE '' END,
    'n_agenda', n_ag, 'n_pacientes', n_pac);
END $$;
COMMENT ON FUNCTION rx_dados_clinica_csv(text) IS 'A agenda e os pacientes da clínica em CSV (as colunas do "Baixar meus dados" do painel), para o 31 mandar com as conversas ao e-mail do cadastro (cláusula 19.2; sql/093, DEC-206). O arquivo não fica no banco.';

-- ============================================================ 3) o painel fecha na clínica congelada
-- rx_painel_aberto copiada do sql/059. Mudança (sql/093, DEC-206): a clínica congelada não abre o painel.
CREATE OR REPLACE FUNCTION rx_painel_aberto(p_cliente text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(COALESCE(status, '')) = 'Congelado')
     AND (EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(token_autoedicao) <> '') OR rx_painel_so_baixar(p_cliente));
$$;

-- ============================================================ 4) a assinatura recriada ao reativar
-- rx_asaas_pedido_resultado copiada do sql/029. Mudança (sql/093, DEC-206): no pedido "assinatura_recriar", o código da
-- assinatura nova (sub_…) vem no resumo da resposta e vai para o cadastro, junto com o valor.
CREATE OR REPLACE FUNCTION rx_asaas_pedido_resultado(p_id bigint, p_ok boolean, p_resumo text, p_cobrancas jsonb)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p central_pedidos_asaas; c cadastro; v_nome text; v_sub text;
BEGIN
  SELECT * INTO p FROM central_pedidos_asaas WHERE id = p_id FOR UPDATE;
  IF NOT FOUND OR p.status <> 'enviando' THEN RETURN jsonb_build_object('telegram', ''); END IF;
  UPDATE central_pedidos_asaas SET status = CASE WHEN p_ok THEN 'feito' ELSE 'falhou' END, feito_em = now(),
         resposta = left(COALESCE(p_resumo, ''), 300) WHERE id = p_id;
  SELECT * INTO c FROM cadastro WHERE cliente_id = p.cliente_id ORDER BY row_number LIMIT 1;
  v_nome := CASE WHEN c.cliente_id IS NULL THEN p.cliente_id ELSE rx_central_nome(c) END;
  IF p_ok AND p.tipo = 'foto' THEN
    PERFORM rx_asaas_foto_gravar(p.cliente_id, true, p_cobrancas);
    RETURN jsonb_build_object('telegram', '');
  END IF;
  IF p_ok AND p.efeito <> '{}' THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', p.efeito || jsonb_build_object('cliente_id', p.cliente_id));
  END IF;
  -- sql/093: a assinatura recriada ao reativar (o resumo é "ok ACTIVE sub_…")
  IF p_ok AND p.tipo = 'assinatura_recriar' THEN
    v_sub := substring(COALESCE(p_resumo, '') FROM '(sub_[A-Za-z0-9_-]{3,60})');
    IF v_sub IS NOT NULL THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', p.cliente_id, 'asaas_assinatura_id', v_sub,
        'asaas_valor', COALESCE(p.corpo ->> 'value', '')));
    END IF;
  END IF;
  PERFORM rx_central_registrar('pedido_asaas_' || CASE WHEN p_ok THEN 'feito' ELSE 'falhou' END,
    jsonb_build_object('cliente_id', p.cliente_id, 'pedido_id', p.id, 'tipo', p.tipo), '', '31', NULL);
  RETURN jsonb_build_object('telegram',
    CASE WHEN p_ok THEN '💳 Central RXSync: pedido ao Asaas feito (' || p.tipo || ') para ' || v_nome || ' (' || p.cliente_id || ').'
         ELSE '⚠️ Central RXSync: pedido ao Asaas FALHOU (' || p.tipo || ') para ' || v_nome || ' (' || p.cliente_id || '). Veja a ficha da clínica.' END);
END $$;

-- ============================================================ 5) a lista da Central
-- rx_central_tela_clientes copiada do sql/027. Mudança (sql/093, DEC-206): o cancelar_em, o congelado_ate e "saiu" (a
-- clínica cancelada, com os dados apagados, sendo excluída ou com o encerramento marcado para hoje ou antes). A Central
-- tira essas de "Todas" e mostra no filtro "Canceladas e excluídas".
CREATE OR REPLACE FUNCTION rx_central_tela_clientes() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH mes AS (
    SELECT cliente_id, sum(recebidas + enviadas)::int AS n FROM uso_mensagens
     WHERE dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date GROUP BY 1)
  SELECT jsonb_build_object('clientes', COALESCE(jsonb_agg(jsonb_build_object(
      'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'plano', btrim(c.plano), 'status', btrim(c.status),
      'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
      'aceite', rx_central_dia(c.data_aceite), 'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim),
      'onboarding', btrim(c.onboarding_status), 'mensagens_mes', COALESCE(m.n, 0),
      'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
      'whatsapp', (SELECT w.estado FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id),
      'cancelar_em', rx_central_dia(c.cancelar_em), 'congelado_ate', rx_central_dia(c.congelado_ate),
      'saiu', btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Dados apagados', 'Excluir agora')
              OR COALESCE(rx_central_dia(c.cancelar_em) <= rx_central_hoje(), false))
      ORDER BY btrim(c.status) = 'Dados apagados', rx_central_nome(c)), '[]'))
  FROM cadastro c LEFT JOIN mes m USING (cliente_id);
$$;

-- ============================================================ 6) apagar já o que é do banco
-- Antes era só da clínica de teste (rx_clinica_teste_apagar_ja, sql/086). Agora vale também para a clínica de verdade que
-- pediu para apagar na hora e abriu mão dos 15 dias (DEC-205). O que fica fora do banco (Evolution e Chatwoot) sai pelo 31,
-- chamado na hora pela Central; a linha da clínica de teste sai depois disso (rx_clinica_teste_remover). Na clínica de
-- verdade, a linha fica (o cadastro e o aceite ficam 5 anos, DEC-168), e o Asaas só tem a assinatura cancelada: o cliente
-- do Asaas e as cobranças pagas ficam (registro fiscal).
CREATE OR REPLACE FUNCTION rx_clinica_apagar_ja(c cadastro, p_sessao bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb; n int; v_ped bigint; v_teste boolean := btrim(COALESCE(c.interna, '')) = 'SIM';
BEGIN
  r := rx_clinica_apagar(c.cliente_id)::jsonb;
  DELETE FROM faq WHERE left(categoria, length('onb-' || c.cliente_id || '-')) = 'onb-' || c.cliente_id || '-';
  GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('faq', n);
  -- o painel: sessões, aparelhos lembrados, desafios e a conta (dono e equipe)
  UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
  DELETE FROM painel_aparelhos a USING painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = c.cliente_id;
  DELETE FROM painel_desafios z USING painel_usuarios u WHERE u.id = z.usuario_id AND u.cliente_id = c.cliente_id;
  DELETE FROM painel_usuarios WHERE cliente_id = c.cliente_id;
  GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('usuarios_painel', n);
  DELETE FROM central_pedidos_asaas WHERE cliente_id = c.cliente_id AND status = 'pendente';
  IF v_teste THEN
    -- clínica de teste: a foto e, se houver, o cliente do sandbox (apaga também as assinaturas dele)
    DELETE FROM asaas_fotos WHERE cliente_id = c.cliente_id;
    IF rx_asaas_id_ok(btrim(COALESCE(c.asaas_cliente_id, ''))) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'apagar_cliente', 'DELETE', '/customers/' || btrim(c.asaas_cliente_id), '{}', '{}',
                 'Clínica de teste excluída pela Central', p_sessao);
      r := r || jsonb_build_object('pedido_asaas', v_ped);
    END IF;
  ELSIF rx_asaas_id_ok(btrim(COALESCE(c.asaas_assinatura_id, ''))) THEN
    -- clínica de verdade: só a assinatura é cancelada (as cobranças pagas e o cliente ficam, registro fiscal)
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'cancelar_assinatura', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}',
               jsonb_build_object('asaas_assinatura_id', '', 'asaas_valor', ''), 'Clínica excluída a pedido dela pela Central', p_sessao);
    r := r || jsonb_build_object('pedido_asaas', v_ped);
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Excluir agora', 'ativo', 'NAO',
    'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')));
  RETURN r;
END $$;
COMMENT ON FUNCTION rx_clinica_apagar_ja(cadastro, bigint) IS 'Apaga na hora os dados de uma clínica que estão no banco e marca "Excluir agora" para o 31 terminar fora do banco, chamado na hora pela Central (sql/093, DEC-205). Clínica de teste: também o cliente do sandbox. Clínica de verdade (a pedido dela): só a assinatura do Asaas é cancelada; o cadastro e o aceite ficam 5 anos (DEC-168).';

-- ============================================================ 7) as ações da Central sobre uma clínica
-- rx_central_clinicas copiada do sql/086. Mudanças (sql/093, marcadas no texto): o excluir a pedido da clínica e o
-- WhatsApp e o Chatwoot na hora ("agora": o 04 chama o 31 com a lista), congelar, renovar e reativar, e o cadastro numa
-- folha só (cliente_editar_cadastro), que substitui o cliente_editar_login e o cliente_editar_modalidade (saem).
CREATE OR REPLACE FUNCTION rx_central_clinicas(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        c cadastro; r jsonb; v_nome text; v_id bigint; v_res jsonb; v_email jsonb; v_novo text; v_antigo text; u painel_usuarios;
        v_ids text[]; v_nivel int; n int := 0; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
        v_login_muda boolean := false; v_mod text; v_campos jsonb; v_partes text[] := '{}'; v_tg text[] := '{}';
        v_prox date; v_venc date; v_ate date; v_dias int; v_valor numeric; v_ciclo text; v_desc text; v_ped bigint; v_antes text;
        v_agora text := to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  -- sql/093 (DEC-205 e DEC-206): congelar, renovar, reativar e o cadastro numa folha só; o e-mail de entrada e a modalidade
  -- (cliente_editar_login e cliente_editar_modalidade, sql/086) saem: passam pelo cliente_editar_cadastro.
  IF p_acao NOT IN ('cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste',
                    'cliente_congelar', 'cliente_congelar_renovar', 'cliente_descongelar', 'cliente_editar_cadastro') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  -- A chave de sempre da situação da clínica (Ajustes da Central); a modalidade e o login são do Cadastro.
  IF rx_central_cfg(CASE WHEN p_acao = 'cliente_editar_cadastro' THEN 'editar_empresa' ELSE 'editar_situacao' END) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true,
      'chave', CASE WHEN p_acao = 'cliente_editar_cadastro' THEN 'editar_empresa' ELSE 'editar_situacao' END, 'mensagem', 'Edição desligada.'));
  END IF;

  -- ---- várias clínicas de teste de uma vez: "EXCLUIR" e o número de clínicas
  IF p_acao = 'cliente_excluir_lote' THEN
    v_ids := ARRAY(SELECT DISTINCT x FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(d->'ids') = 'array' THEN d->'ids' ELSE '[]' END) x WHERE x <> '');
    IF cardinality(v_ids) = 0 OR cardinality(v_ids) > 50 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha de 1 a 50 clínicas de teste.'));
    END IF;
    IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'mensagem', 'Toque em Confirmar para seguir.'));
    END IF;
    IF upper(btrim(COALESCE(d->>'confirmacao_nome', ''))) <> 'EXCLUIR' OR COALESCE(d->>'quantas', '') <> cardinality(v_ids)::text THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3,
        'mensagem', 'Para confirmar, digite EXCLUIR e o número de clínicas (' || cardinality(v_ids) || ').'));
    END IF;
    IF NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
        'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
    IF EXISTS (SELECT 1 FROM unnest(v_ids) i WHERE NOT EXISTS (SELECT 1 FROM cadastro k WHERE k.cliente_id = i AND btrim(COALESCE(k.interna, '')) = 'SIM')) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só clínicas de teste podem ser excluídas de uma vez. Nada foi apagado.'));
    END IF;
    FOR c IN SELECT * FROM cadastro WHERE cliente_id = ANY (v_ids) AND btrim(COALESCE(status, '')) NOT IN ('Excluir agora', 'Dados apagados') ORDER BY row_number LOOP
      PERFORM rx_clinica_apagar_ja(c, v_sessao);
      n := n + 1;
    END LOOP;
    v_id := rx_central_registrar('clinicas_teste_excluidas', jsonb_build_object('clientes', to_jsonb(v_ids), 'quantas', n), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluidas', n,
        'mensagem', CASE WHEN n = 1 THEN '1 clínica de teste excluída.' ELSE n || ' clínicas de teste excluídas.' END
          || ' O WhatsApp e o Chatwoot delas saem agora.'),
      -- sql/093 (DEC-205): o 04 chama o 31 na hora para apagar o que fica fora do banco
      'agora', (SELECT jsonb_agg(jsonb_build_object('cliente_id', i, 'acao', 'apagar')) FROM unnest(v_ids) i),
      'telegram', '🗑️ Central RXSync: ' || n || ' clínica(s) de teste excluída(s) (' || array_to_string(v_ids, ', ') || ').');
  END IF;

  -- ---- uma clínica
  SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1;
  IF c.cliente_id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  v_nome := rx_central_nome(c);
  v_nivel := (rx_central_niveis() #>> ARRAY['acoes', p_acao])::int;
  -- sql/093 (DEC-206): no cadastro numa folha só, trocar o e-mail de entrada do dono sobe para o nível 3 (o nome da clínica),
  -- como era no botão sozinho. O e-mail é conferido antes de qualquer gravação.
  IF p_acao = 'cliente_editar_cadastro' THEN
    v_novo := lower(btrim(COALESCE(d->>'login_email', '')));
    IF v_novo <> '' THEN
      SELECT * INTO u FROM painel_usuarios WHERE cliente_id = c.cliente_id AND papel = 'dono' ORDER BY id LIMIT 1;
      IF u.id IS NULL THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica ainda não tem conta no painel (ela nasce no go-live): o e-mail de entrada não muda agora.'));
      END IF;
      IF u.email <> v_novo THEN
        IF v_novo !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' OR length(v_novo) > 200 THEN
          RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'E-mail de entrada inválido.'));
        END IF;
        IF EXISTS (SELECT 1 FROM painel_usuarios WHERE email = v_novo) THEN
          RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este e-mail de entrada já entra em outro painel.'));
        END IF;
        v_login_muda := true; v_nivel := 3;
      END IF;
    END IF;
    v_mod := COALESCE(d->>'modalidade', '');
    IF v_mod <> '' AND v_mod <> lower(btrim(COALESCE(c.modalidade, ''))) THEN
      IF btrim(COALESCE(c.interna, '')) <> 'SIM' THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A modalidade só muda na clínica de teste.'));
      END IF;
      IF v_mod NOT IN ('teste', 'contratado') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Modalidade: teste ou contratado.'));
      END IF;
    ELSE v_mod := '';
    END IF;
    v_campos := CASE WHEN jsonb_typeof(d->'campos') = 'object' THEN d->'campos' ELSE '{}' END;
    IF v_campos = '{}' AND NOT v_login_muda AND v_mod = '' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Nada mudou.'));
    END IF;
  END IF;
  r := rx_central_conferir_nivel(p_acao, d, v_nivel);
  IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
  IF v_nivel = 3 AND NOT rx_central_senha_recente(v_sessao) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
      'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
  END IF;

  IF p_acao = 'cliente_excluir' THEN
    IF btrim(COALESCE(c.status, '')) IN ('Excluir agora', 'Dados apagados') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta clínica já foi excluída.'));
    END IF;
    IF btrim(COALESCE(c.interna, '')) = 'SIM' THEN
      v_res := rx_clinica_apagar_ja(c, v_sessao);
      v_id := rx_central_registrar('clinica_teste_excluida', jsonb_build_object('cliente_id', c.cliente_id), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluida', true,
          'mensagem', 'Clínica de teste excluída. O WhatsApp e o Chatwoot dela saem agora.'),
        'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'apagar')),
        'telegram', '🗑️ Central RXSync: clínica de teste ' || v_nome || ' (' || c.cliente_id || ') excluída.');
    END IF;
    IF length(btrim(COALESCE(d->>'motivo', ''))) < 5 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo (5 letras ou mais).'));
    END IF;
    -- sql/093 (DEC-205): a clínica pediu para apagar agora e abriu mão dos 15 dias da cláusula 19.2. Apaga tudo na hora
    -- (o banco aqui; a Evolution e o Chatwoot pelo 31, chamado na hora) e guarda só o mínimo: o cadastro e o aceite (5
    -- anos, DEC-168), o pedido (combinados_comerciais) e o registro da Central.
    IF COALESCE(d->>'a_pedido', '') = 'true' THEN
      IF length(btrim(COALESCE(d->>'combinado', ''))) < 5 THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva como a clínica pediu para apagar agora (por exemplo, "e-mail de 10/11 do dono").'));
      END IF;
      INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
      VALUES (c.cliente_id, 'exclusao_a_pedido', jsonb_build_object('status_antes', btrim(COALESCE(c.status, '')), 'abriu_mao_15_dias', true),
              left(btrim(d->>'motivo'), 300), left(btrim(d->>'combinado'), 300), v_sessao);
      v_email := rx_central_email(c, 'Seus dados na RXSync foram apagados',
        '<p>Como você pediu, a conta de <strong>' || rx_html(v_nome) || '</strong> foi encerrada e os dados de atendimento foram apagados hoje, '
        || '<strong>' || to_char(v_hoje, 'DD/MM/YYYY') || '</strong>: agenda, pacientes, conversas, o painel e a conexão do WhatsApp.</p>'
        || '<p>Ficam guardados só o cadastro do contrato, o registro do aceite dos Termos e o seu pedido, por 5 anos, como a lei pede. '
        || 'O número do WhatsApp continua sendo seu.</p>');
      v_res := rx_clinica_apagar_ja(c, v_sessao);
      v_id := rx_central_registrar('clinica_excluida_a_pedido', jsonb_build_object('cliente_id', c.cliente_id, 'motivo', left(btrim(d->>'motivo'), 300)), v_ip, v_nav, v_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluida', true,
          'mensagem', 'Clínica excluída a pedido dela. Os dados saíram agora; o WhatsApp e o Chatwoot saem em seguida. O cadastro e o aceite ficam guardados 5 anos.'),
        'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'apagar')),
        'email_clinica', v_email,
        'telegram', '🗑️ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') excluída a pedido dela (dados apagados agora).');
    END IF;
    -- clínica de verdade, sem o pedido: encerra o contrato hoje; os dados saem em 15 dias (cláusula 19.3). Desde o sql/093,
    -- a assistente para e o WhatsApp desconecta na hora (cláusula 19.1); o 31 cancela a assinatura na rodada das 8h10.
    IF btrim(COALESCE(c.status, '')) = 'Cancelado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O contrato desta clínica já foi encerrado. Os dados saem 15 dias depois do encerramento.'));
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'cancelar_em', v_hoje::text, 'ativo', 'NAO', 'atualizado_em', v_agora));
    v_email := rx_central_email(c, 'Encerramento da assinatura RXSync',
      '<p>A assinatura de <strong>' || rx_html(v_nome) || '</strong> foi encerrada hoje, <strong>' || to_char(v_hoje, 'DD/MM/YYYY') || '</strong>.</p>'
      || '<p>A assistente parou de atender e o WhatsApp foi desconectado da RXSync. Nos próximos 15 dias, até <strong>' || to_char(v_hoje + 15, 'DD/MM/YYYY')
      || '</strong>, você pode pedir o histórico das conversas, a agenda e os pacientes respondendo este e-mail. Depois disso, os dados de atendimento '
      || 'são apagados. O cadastro e o aceite dos Termos ficam guardados por 5 anos, como a lei pede.</p>');
    v_id := rx_central_registrar('cancelamento_hoje', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('cancelar_em', c.cancelar_em),
              'depois', jsonb_build_object('cancelar_em', v_hoje::text), 'motivo', left(btrim(d->>'motivo'), 300)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'encerrada', true,
        'mensagem', 'Contrato encerrado hoje: a assistente parou e o WhatsApp desconecta agora. Os dados saem em ' || to_char(v_hoje + 15, 'DD/MM/YYYY') || '.'),
      'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'desconectar')),
      'email_clinica', v_email,
      'telegram', '🛑 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') encerrada hoje pela Central (WhatsApp desconectado agora; dados saem em '
        || to_char(v_hoje + 15, 'DD/MM/YYYY') || ').');
  END IF;

  -- ---- sql/093 (DEC-206): congelar, renovar e reativar
  IF p_acao = 'cliente_congelar' THEN
    IF lower(btrim(COALESCE(c.modalidade, ''))) <> 'contratado' OR btrim(COALESCE(c.status, '')) <> 'Ativo' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só dá para congelar uma clínica contratada e no ar (situação Ativo).'));
    END IF;
    IF btrim(COALESCE(c.cancelar_em, '')) <> '' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O cancelamento está agendado: desfaça antes de congelar.'));
    END IF;
    IF EXISTS (SELECT 1 FROM asaas_fotos f, jsonb_array_elements(CASE WHEN jsonb_typeof(f.cobrancas) = 'array' THEN f.cobrancas ELSE '[]' END) x
                WHERE f.cliente_id = c.cliente_id AND x->>'status' = 'OVERDUE') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Há cobrança vencida: receba ou combine antes de congelar.'));
    END IF;
    IF length(btrim(COALESCE(d->>'motivo', ''))) < 5 OR length(btrim(COALESCE(d->>'combinado', ''))) < 5 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo e como foi combinado com a clínica (5 letras ou mais em cada).'));
    END IF;
    SELECT min((x->>'vencimento')::date) INTO v_prox FROM asaas_fotos f,
           jsonb_array_elements(CASE WHEN jsonb_typeof(f.cobrancas) = 'array' THEN f.cobrancas ELSE '[]' END) x
     WHERE f.cliente_id = c.cliente_id AND x->>'status' = 'PENDING' AND COALESCE(x->>'taxa', 'false') <> 'true'
       AND COALESCE(x->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$';
    v_ate := v_hoje + 90;
    IF rx_asaas_id_ok(btrim(COALESCE(c.asaas_assinatura_id, ''))) THEN
      v_ped := rx_asaas_pedido_criar(c.cliente_id, 'cancelar_assinatura', 'DELETE', '/subscriptions/' || btrim(c.asaas_assinatura_id), '{}',
                 jsonb_build_object('asaas_assinatura_id', '', 'asaas_valor', ''), 'Clínica congelada pela Central', v_sessao);
    END IF;
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'congelamento', jsonb_build_object('de', v_hoje, 'ate', v_ate, 'proximo_vencimento', v_prox),
            left(btrim(d->>'motivo'), 300), left(btrim(d->>'combinado'), 300), v_sessao);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'status', 'Congelado', 'ativo', 'NAO',
      'congelado_em', v_hoje::text, 'congelado_ate', v_ate::text, 'congelado_status_antes', btrim(c.status),
      'congelado_proximo_venc', COALESCE(v_prox::text, ''), 'atualizado_em', v_agora));
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
    v_email := rx_central_email(c, 'Sua conta RXSync foi congelada',
      '<p>Como combinado, a conta de <strong>' || rx_html(v_nome) || '</strong> está congelada desde hoje, <strong>' || to_char(v_hoje, 'DD/MM/YYYY')
      || '</strong>, até <strong>' || to_char(v_ate, 'DD/MM/YYYY') || '</strong>.</p>'
      || '<p>Enquanto ela estiver congelada, não há cobrança, a assistente não atende, o painel fica fechado e o WhatsApp é desconectado da RXSync '
      || '(o número continua seu e funciona normalmente no celular). A agenda, os pacientes, as conversas e a configuração ficam guardados.</p>'
      || '<p>Se precisar dos seus dados nesse período, responda este e-mail: mandamos o histórico das conversas, a agenda e os pacientes em planilha. '
      || 'Para voltar, também é só responder.</p>');
    v_id := rx_central_registrar('clinica_congelada', jsonb_build_object('cliente_id', c.cliente_id, 'ate', v_ate, 'pedido_asaas', v_ped,
              'motivo', left(btrim(d->>'motivo'), 300)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Clínica congelada até ' || to_char(v_ate, 'DD/MM/YYYY') || '. A assinatura do Asaas é cancelada em até 15 minutos e o WhatsApp desconecta agora.'),
      'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'desconectar')),
      'email_clinica', v_email,
      'telegram', '🧊 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') congelada até ' || to_char(v_ate, 'DD/MM/YYYY') || '.');
  END IF;

  IF p_acao = 'cliente_congelar_renovar' THEN
    IF btrim(COALESCE(c.status, '')) <> 'Congelado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não está congelada.'));
    END IF;
    v_ate := GREATEST(COALESCE(rx_central_dia(c.congelado_ate), v_hoje), v_hoje) + 90;
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'congelamento_renovado', jsonb_build_object('antes', c.congelado_ate, 'depois', v_ate),
            COALESCE(NULLIF(left(btrim(COALESCE(d->>'motivo', '')), 300), ''), 'Renovado pela Central'), left(btrim(COALESCE(d->>'combinado', '')), 300), v_sessao);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'congelado_ate', v_ate::text, 'atualizado_em', v_agora));
    v_id := rx_central_registrar('congelamento_renovado', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('congelado_ate', c.congelado_ate),
              'depois', jsonb_build_object('congelado_ate', v_ate::text)), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'mensagem', 'Congelamento renovado até ' || to_char(v_ate, 'DD/MM/YYYY') || '.'),
      'telegram', '🧊 Central RXSync: congelamento de ' || v_nome || ' (' || c.cliente_id || ') renovado até ' || to_char(v_ate, 'DD/MM/YYYY') || '.');
  END IF;

  IF p_acao = 'cliente_descongelar' THEN
    IF btrim(COALESCE(c.status, '')) <> 'Congelado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não está congelada.'));
    END IF;
    v_venc := CASE WHEN COALESCE(d->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN (d->>'vencimento')::date END;
    IF v_venc IS NULL OR v_venc <= v_hoje OR v_venc > v_hoje + 90 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o próximo vencimento: depois de hoje e em até 90 dias.'));
    END IF;
    v_valor := rx_central_valor(c.valor_mensal);
    IF COALESCE(v_valor, 0) <= 0 OR NOT rx_asaas_id_ok(btrim(COALESCE(c.asaas_cliente_id, ''))) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não tem valor ou cliente no Asaas: confira a aba Cobrança antes de reativar.'));
    END IF;
    v_dias := GREATEST(v_hoje - COALESCE(rx_central_dia(c.congelado_em), v_hoje), 0);
    v_ciclo := CASE WHEN lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' AND lower(btrim(COALESCE(c._forma_pagamento, ''))) = 'avista' THEN 'YEARLY' ELSE 'MONTHLY' END;
    v_desc := 'RXSync — Plano ' || COALESCE(NULLIF(btrim(c.plano), ''), 'RXSync') || ' ('
      || CASE WHEN v_ciclo = 'YEARLY' THEN 'anual à vista' WHEN lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' THEN 'anual em 12x' ELSE 'mensal' END || ')';
    v_ped := rx_asaas_pedido_criar(c.cliente_id, 'assinatura_recriar', 'POST', '/subscriptions',
               jsonb_build_object('customer', btrim(c.asaas_cliente_id), 'billingType', 'UNDEFINED', 'value', v_valor, 'nextDueDate', v_venc::text,
                 'cycle', v_ciclo, 'description', v_desc, 'externalReference', c.cliente_id),
               '{}', 'Clínica reativada pela Central (assinatura nova)', v_sessao);
    v_antes := COALESCE(NULLIF(btrim(c.congelado_status_antes), ''), 'Ativo');
    INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
    VALUES (c.cliente_id, 'congelamento_fim', jsonb_build_object('de', c.congelado_em, 'ate', v_hoje, 'dias', v_dias, 'proximo_vencimento', v_venc),
            COALESCE(NULLIF(left(btrim(COALESCE(d->>'motivo', '')), 300), ''), 'Reativada pela Central'), left(btrim(COALESCE(d->>'combinado', '')), 300), v_sessao);
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'status', v_antes,
      'ativo', CASE WHEN v_antes = 'Ativo' THEN 'SIM' ELSE 'NAO' END,
      'congelado_em', '', 'congelado_ate', '', 'congelado_status_antes', '', 'congelado_proximo_venc', '',
      'congelado_dias_total', (COALESCE(NULLIF(regexp_replace(c.congelado_dias_total, '\D', '', 'g'), '')::int, 0) + v_dias)::text,
      'atualizado_em', v_agora));
    v_email := rx_central_email(c, 'Sua conta RXSync foi reativada',
      '<p>A conta de <strong>' || rx_html(v_nome) || '</strong> foi reativada hoje, <strong>' || to_char(v_hoje, 'DD/MM/YYYY') || '</strong>. '
      || 'A próxima mensalidade vence em <strong>' || to_char(v_venc, 'DD/MM/YYYY') || '</strong>: o link de pagamento chega por e-mail.</p>'
      || '<p>O painel já abre de novo. Para a assistente voltar a atender, conecte o WhatsApp no painel: '
      || 'Conta › WhatsApp da clínica › "Reconectar ou trocar o número", e leia o código com o celular da clínica.</p>');
    v_id := rx_central_registrar('clinica_reativada', jsonb_build_object('cliente_id', c.cliente_id, 'dias_congelada', v_dias,
              'proximo_vencimento', v_venc, 'pedido_asaas', v_ped), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Clínica reativada. A assinatura nova é criada no Asaas em até 15 minutos, com vencimento em ' || to_char(v_venc, 'DD/MM/YYYY')
          || '. A clínica conecta o WhatsApp de novo pelo painel.'),
      'email_clinica', v_email,
      'telegram', '♻️ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') reativada depois de ' || v_dias || ' dia(s) congelada.');
  END IF;

  -- ---- sql/093 (DEC-206): o cadastro numa folha só (contato e empresa, e-mail de entrada do dono e a modalidade da de teste)
  IF p_acao = 'cliente_editar_cadastro' THEN
    IF v_campos <> '{}' THEN
      -- a mesma regra da edição da empresa (rx_central, sql/029): a cópia fixa do aceite antes da 1ª edição
      r := rx_central('cliente_editar_empresa', p_sessao, jsonb_build_object('cliente_id', c.cliente_id, 'campos', v_campos,
             'confirmacao', d->>'confirmacao', 'confirmacao_nome', d->>'confirmacao_nome'), p_ip, p_nav);
      IF COALESCE((r #>> '{resposta,ok}')::boolean, false) IS NOT TRUE THEN RETURN r; END IF;
      v_partes := array_append(v_partes, 'os dados da empresa e do contato'::text);
      IF COALESCE(r->>'telegram', '') <> '' THEN v_tg := array_append(v_tg, r->>'telegram'); END IF;
    END IF;
    IF v_login_muda THEN
      v_antigo := u.email;
      UPDATE painel_usuarios SET email = v_novo WHERE id = u.id;
      UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE usuario_id = u.id AND encerrada_em IS NULL;
      DELETE FROM painel_aparelhos WHERE usuario_id = u.id;
      UPDATE painel_desafios SET usado_em = now() WHERE usuario_id = u.id AND usado_em IS NULL;
      v_email := rx_central_email(c, 'O e-mail de entrada no Painel RXSync mudou',
        '<p>O e-mail de entrada do painel de <strong>' || rx_html(v_nome) || '</strong> mudou de <strong>' || rx_html(v_antigo)
        || '</strong> para <strong>' || rx_html(v_novo) || '</strong>, a pedido da clínica.</p>'
        || '<p>A senha continua a mesma. Os aparelhos lembrados saíram: entre de novo com o e-mail novo. Se você não pediu esta troca, responda este e-mail.</p>');
      IF v_email IS NOT NULL THEN v_email := v_email || jsonb_build_object('para', v_antigo, 'cc', v_novo); END IF;
      PERFORM rx_central_registrar('login_dono_trocado', jsonb_build_object('cliente_id', c.cliente_id), v_ip, v_nav, v_sessao);
      v_partes := array_append(v_partes, 'o e-mail de entrada do dono (o aviso vai ao antigo e ao novo)'::text);
      v_tg := array_append(v_tg, ('🔑 Central RXSync: e-mail de entrada do painel de ' || v_nome || ' (' || c.cliente_id || ') trocado.')::text);
    END IF;
    IF v_mod <> '' THEN
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'modalidade', v_mod, 'atualizado_em', v_agora));
      PERFORM rx_central_registrar('modalidade_trocada', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('modalidade', c.modalidade),
                'depois', jsonb_build_object('modalidade', v_mod)), v_ip, v_nav, v_sessao);
      v_partes := array_append(v_partes, 'a modalidade'::text);
    END IF;
    v_id := rx_central_registrar('cadastro_editado', jsonb_build_object('cliente_id', c.cliente_id, 'partes', to_jsonb(v_partes)), v_ip, v_nav, v_sessao);
    -- a resposta da empresa (antes e depois mascarados, o pedido ao Asaas) segue junto, com a mensagem do que mudou
    RETURN jsonb_build_object('resposta', COALESCE(r->'resposta', '{}') || jsonb_build_object('ok', true, 'registro_id', COALESCE((r #>> '{resposta,registro_id}')::bigint, v_id),
        'mensagem', 'Salvo: ' || array_to_string(v_partes, ', ', '') || '.'),
      'email_clinica', v_email,
      'telegram', array_to_string(v_tg, E'\n'));
  END IF;

  IF p_acao = 'cliente_marcar_teste' THEN
    IF btrim(COALESCE(c.interna, '')) = 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ela já é uma clínica de teste.'));
    END IF;
    IF NOT rx_clinica_nunca_pagou(c) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta clínica já pagou alguma vez: ela não pode virar teste. Para encerrar, use "Excluir a clínica".'));
    END IF;
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'interna', 'SIM', 'atualizado_em', v_agora));
    v_id := rx_central_registrar('clinica_marcada_teste', jsonb_build_object('cliente_id', c.cliente_id, 'antes', jsonb_build_object('interna', c.interna),
              'depois', jsonb_build_object('interna', 'SIM')), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Marcada como clínica de teste: ela sai dos números e pode ser excluída na hora.'),
      'telegram', '🧪 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') marcada como clínica de teste.');
  END IF;

  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

COMMENT ON FUNCTION rx_central_clinicas(text, text, jsonb, text, text) IS 'Ações da Central sobre uma clínica (sql/086, DEC-190; sql/093, DEC-205 e DEC-206): excluir (de teste ou a pedido dela, na hora; sem o pedido, encerra hoje), excluir várias de teste, marcar como teste, congelar, renovar e reativar, e o cadastro numa folha só (contato e empresa, e-mail de entrada do dono e a modalidade da de teste). "agora" leva ao 04 a lista do que o 31 faz na hora (apagar ou desconectar). Quem usa: workflow 04.';

-- ============================================================ 8) os níveis
-- rx_central_niveis copiada do sql/086. Mudança (sql/093): cliente_congelar e cliente_descongelar (nível 3),
-- cliente_congelar_renovar e cliente_editar_cadastro (nível 2), as regras do excluir e do envio dos dados; saem o
-- cliente_editar_login e o cliente_editar_modalidade (vão pelo cliente_editar_cadastro).
CREATE OR REPLACE FUNCTION rx_central_niveis() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'acoes', '{
      "cliente_editar_assistente": 1, "cliente_editar_configuracoes": 1, "cliente_editar_recursos": 1, "editar_limites": 1,
      "franquia_aviso_registrar": 1, "chave_api_limites": 1, "asaas_foto_atualizar": 1,
      "situacao_pausar": 2, "situacao_retomar": 2, "situacao_reativar": 2, "cancelamento_desfazer": 2,
      "link_painel_reenviar": 2, "link_conectar_reenviar": 2, "reenviar_onboarding": 2, "recurso_liberar": 2, "recurso_revogar": 2,
      "cliente_editar_empresa": 2, "chave_api_criar": 2, "aviso_destino_definir": 2, "aviso_destino_desligar": 2, "desfazer": 2,
      "plano_trocar": 3, "situacao_suspender": 3, "cancelamento_agendar": 3, "preco_especial": 3, "cobranca_proxima_data": 3,
      "cobranca_vencimento": 3, "implantacao_isentar": 3, "pagamento_receber_dinheiro": 3, "teste_estender": 3,
      "link_painel_novo": 3, "chave_api_revogar": 3, "cobranca_teste_definir": 3,
      "cliente_excluir": 3, "cliente_excluir_lote": 3, "cliente_marcar_teste": 3,
      "cliente_congelar": 3, "cliente_congelar_renovar": 2, "cliente_descongelar": 3, "cliente_editar_cadastro": 2,
      "prosp_campanha_salvar": 1, "prosp_conjunto_salvar": 1, "prosp_anuncio_salvar": 1, "prosp_duplicar": 1, "prosp_regra_salvar": 1,
      "prosp_regra_ligar": 1, "prosp_anotar": 1, "prosp_custos_salvar": 1, "prosp_relatorio_salvar": 1, "prosp_numero_situacao": 1,
      "prosp_lead_aprovar": 1, "prosp_lead_marcar": 1, "prosp_lead_assumir": 1, "prosp_ligar": 2, "prosp_apagar_rascunho": 2,
      "prosp_numero_criar": 2, "prosp_numero_qr": 2, "prosp_numero_desconectar": 2, "prosp_numero_webhook": 2, "prosp_numero_teto": 2,
      "prosp_buscar_agora": 2, "prosp_leads_aprovar_todos": 2, "prosp_lead_nao_contatar": 2, "prosp_lead_devolver": 2, "prosp_exportar": 2,
      "prosp_encerrar": 3, "prosp_numero_apagar": 3,
      "prosp_publico_salvar": 1, "prosp_publico_renomear": 1, "prosp_publico_duplicar": 1, "prosp_publico_contato_marcar": 1,
      "prosp_publico_buscar": 2, "prosp_publico_contatos_lote": 2, "prosp_publico_arquivar": 2, "prosp_creditos_teto_salvar": 2,
      "prosp_simular": 1,
      "prosp_sugerir": 2,
      "dem_criar": 1, "dem_desativar": 1, "dem_reativar": 1, "dem_ver": 1, "dem_editar": 2, "dem_apagar": 3,
      "conversas_enviar": 2
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave",
      "prosp_ligar": "desligar/pausar = um toque (nível 1); ligar campanha = nível 3 (nome da campanha); ligar conjunto, anúncio ou número = nível 2",
      "prosp_salvar": "salvar uma camada ativa sobe para o nível 2; trocar o número de um conjunto = nível 3 (nome do conjunto)",
      "prosp_regra_ligar": "desligar uma regra sua = nível 2",
      "prosp_encerrar": "nível 3: o nome da campanha, do conjunto ou do anúncio",
      "prosp_numero_apagar": "nível 3: o nome da instância (prospec-…)",
      "prosp_publico_salvar": "nível 2 quando um conjunto ativo usa o público",
      "prosp_publico_contato_marcar": "tirar = um toque; pôr de volta = nível 2 quando um conjunto ativo usa o público",
      "prosp_conjunto_publicos": "pôr um público num conjunto ativo = nível 3 (nome do conjunto)",
      "ligar_chave": "prosp_busca e prosp_ia: ligar = nível 2; prosp_disparo: ligar = nível 3 (\"Disparo de prospecção\") e só com a Política v10 e o balanceamento; desligar = um toque",
      "nivel_3_senha": "nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas (DEC-095)",
      "prosp_sugerir": "nível 2; só com a chave prosp_politica_sugestoes (só por SQL, DEC-098)",
      "dem_apagar": "nível 3: o nome da clínica do link (apaga o link e todo o uso dele)",
      "conversas_enviar": "nível 2: as conversas, a agenda e os pacientes vão só para o e-mail do cadastro da clínica, também com ela congelada (DEC-131, DEC-206)",
      "ligar_chave_demo": "demo_links: ligar = nível 2 e só com a Política v17 publicada (chave demo_politica_v17, só por SQL, DEC-125); desligar = um toque",
      "cliente_excluir": "nível 3: o nome da clínica. Clínica de teste: apaga na hora. Clínica de verdade: a pedido dela (a_pedido, com o motivo e como ela pediu), apaga na hora e guarda só o mínimo; sem o pedido, encerra hoje (o WhatsApp desconecta na hora) e os dados saem em 15 dias (DEC-190, DEC-205)",
      "cliente_congelar": "nível 3: o nome da clínica; só contratada e no ar, sem cobrança vencida; motivo e combinado obrigatórios; 90 dias (DEC-206)",
      "cliente_congelar_renovar": "nível 2: mais 90 dias (DEC-206)",
      "cliente_descongelar": "nível 3: o nome da clínica; o próximo vencimento (depois de hoje, até 90 dias) e a assinatura nova pela fila (DEC-206)",
      "cliente_editar_cadastro": "nível 2; nível 3 (o nome da clínica) quando o e-mail de entrada do dono muda, com o aviso ao e-mail antigo e ao novo; a modalidade só na clínica de teste (DEC-206, no lugar do cliente_editar_login e do cliente_editar_modalidade da DEC-190)",
      "cliente_excluir_lote": "nível 3: digitar EXCLUIR e o número de clínicas; só clínicas de teste, até 50 (DEC-190)",
      "cliente_marcar_teste": "nível 3: o nome da clínica; só quem nunca pagou (DEC-190)"
    }'::jsonb);
$$;

-- ============================================================ 9) o assistente da Central
-- rx_central_ia_acoes copiada do sql/090. Mudança (sql/093): as ações novas ficam só na tela, como as da DEC-190.
CREATE OR REPLACE FUNCTION rx_central_ia_acoes() RETURNS text[] LANGUAGE sql STABLE AS $$
  SELECT ARRAY(SELECT k FROM jsonb_object_keys(rx_central_niveis()->'acoes') k
                WHERE k <> ALL (ARRAY['cliente_editar_empresa', 'chave_api_criar', 'chave_api_revogar', 'chave_api_limites',
                  'aviso_destino_definir', 'aviso_destino_desligar', 'cobranca_teste_definir', 'link_painel_reenviar', 'link_painel_novo',
                  'link_conectar_reenviar', 'prosp_exportar', 'prosp_simular', 'prosp_sugerir', 'dem_ver',
                  -- sql/090 (DEC-193): as ações da DEC-190 rodam pela rx_central_clinicas, só pela tela
                  'cliente_excluir', 'cliente_excluir_lote', 'cliente_marcar_teste', 'cliente_editar_login', 'cliente_editar_modalidade',
                  -- sql/093 (DEC-205, DEC-206): as ações novas da rx_central_clinicas também só pela tela
                  'cliente_congelar', 'cliente_congelar_renovar', 'cliente_descongelar', 'cliente_editar_cadastro'])
                  AND k NOT LIKE 'prosp\_numero\_%'
                ORDER BY k) || ARRAY['ligar_chave'];
$$;

-- ============================================================ 10) a ficha da clínica na Central
-- rx_central_tela_cliente copiada do sql/071. Mudança (sql/093, DEC-206): o congelamento (desde, até, o próximo vencimento
-- antigo e o sugerido para reativar: o antigo mais os dias congelados), os dias congelados somados e o e-mail de entrada
-- do dono no painel (a folha "Editar o cadastro").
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
    -- sql/093 (DEC-206): o congelamento (90 dias, renovável) e os dias congelados somados (o fim do ano contratado anda
    -- junto), e o e-mail de entrada do dono no painel, para a folha "Editar o cadastro".
    'congelado', CASE WHEN btrim(COALESCE(c.status, '')) = 'Congelado' THEN jsonb_build_object('desde', rx_central_dia(c.congelado_em),
      'ate', rx_central_dia(c.congelado_ate), 'proximo_vencimento', rx_central_dia(c.congelado_proximo_venc),
      'sugerido', (SELECT CASE WHEN s.dia > rx_central_hoje() THEN s.dia ELSE rx_central_hoje() + 1 END
                     FROM (SELECT COALESCE(rx_central_dia(c.congelado_proximo_venc) + (rx_central_hoje() - rx_central_dia(c.congelado_em)), rx_central_hoje() + 1) AS dia) s)) END,
    'dias_congelada', COALESCE(NULLIF(regexp_replace(c.congelado_dias_total, '\D', '', 'g'), '')::int, 0),
    'email_entrada', (SELECT u.email FROM painel_usuarios u WHERE u.cliente_id = c.cliente_id AND u.papel = 'dono' ORDER BY u.id LIMIT 1),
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
