SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/213 · O lead repetido (DEC-396): os três pontos do revisor do sql/212.
-- O que é: o "Excluir a clínica" da Central no lead sem aceite repetido de uma conta (sql/212) tinha três furos:
--   a) o nome do representante sozinho casava com um homônimo de outra clínica (ou com a clínica interna): o nome deixa de
--      casar sozinho; casa o telefone ou o e-mail, e o nome igual só entra junto, na resposta da Central;
--   b) um telefone genérico ("00000000000") passava na rx_tel_chave e casaria com outro igual: a rx_cadastro_tel_chave
--      (nova) é a rx_tel_chave sem o telefone de dígitos todos iguais (os 8 do fim, sem o DDD);
--   c) a limpeza apagava a instancia_evolution, o asaas_cliente_id e os tokens sem passar pelo workflow 31: o lead com
--      instância na Evolution, cliente ou assinatura no Asaas ou caixa no Chatwoot (o website_token ou um inbox_id) segue o caminho de antes (o 31 tira o
--      que está lá fora), e a resposta da Central diz que a clínica vai receber o e-mail de encerramento.
--   rx_cadastro_conta_igual: redefinida (a) e (b). rx_central_clinicas: cópia da do sql/212, com o trecho "sql/212"
--     trocado e a frase do (c) na resposta do encerramento; o resto não muda.
-- Quem usa: o workflow 04 (a Central).
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não ao rodar; depois, como no sql/212, o "Excluir a clínica"
--   num lead repetido sem nada fora do banco apaga os dados pessoais dele na hora.
-- =====================================================================================================================
SET client_min_messages = warning;

CREATE OR REPLACE FUNCTION rx_cadastro_tel_chave(t text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN right(k, 8) ~ '^(\d)\1*$' THEN NULL ELSE k END FROM (SELECT rx_tel_chave(t) AS k) x
$$;
COMMENT ON FUNCTION rx_cadastro_tel_chave(text) IS 'A chave do telefone (rx_tel_chave) para casar dois cadastros: nula também quando o número (os 8 dígitos do fim, sem o DDD) tem todos os dígitos iguais: um telefone genérico, como "00000000000" ou "(41) 99999-9999", não casa com outro igual. sql/213, DEC-396. Quem usa: rx_cadastro_conta_igual e rx_central_clinicas.';

CREATE OR REPLACE FUNCTION rx_cadastro_conta_igual(p cadastro) RETURNS cadastro LANGUAGE sql STABLE AS $$
  SELECT x.* FROM cadastro x
   WHERE x.cliente_id <> p.cliente_id
     AND btrim(COALESCE(x.status, '')) NOT IN ('', 'Lead sem aceite', 'Excluir agora', 'Dados apagados', 'Cancelado')
     AND (   (rx_cadastro_tel_chave(p.telefone) IS NOT NULL AND rx_cadastro_tel_chave(p.telefone) IN (rx_cadastro_tel_chave(x.telefone), rx_cadastro_tel_chave(x.numero_whatsapp)))
          OR (rx_cadastro_tel_chave(p.numero_whatsapp) IS NOT NULL AND rx_cadastro_tel_chave(p.numero_whatsapp) IN (rx_cadastro_tel_chave(x.telefone), rx_cadastro_tel_chave(x.numero_whatsapp)))
          OR (btrim(COALESCE(p.email, '')) <> '' AND (lower(btrim(p.email)) = lower(btrim(COALESCE(x.email, '')))
                OR EXISTS (SELECT 1 FROM painel_usuarios u WHERE u.cliente_id = x.cliente_id AND u.papel = 'dono' AND u.email = lower(btrim(p.email))))))
   ORDER BY x.row_number LIMIT 1;
$$;
COMMENT ON FUNCTION rx_cadastro_conta_igual(cadastro) IS 'A conta da mesma clínica de um lead (sql/212 e sql/213, DEC-396): outro cadastro que passou do lead e não saiu (fora "Excluir agora", "Dados apagados" e "Cancelado"), com o mesmo telefone ou WhatsApp da clínica (rx_cadastro_tel_chave: sem o telefone de dígitos todos iguais) ou o mesmo e-mail (do cadastro ou de entrada do dono). O nome do representante não casa sozinho (sql/213). Nula se não houver. Quem usa: rx_central_clinicas (cliente_excluir).';

-- rx_central_clinicas copiada do sql/212. Mudança (sql/213, DEC-396): o trecho do lead repetido e a frase v_fora.
CREATE OR REPLACE FUNCTION rx_central_clinicas(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
        c cadastro; v_dup cadastro; v_set text; v_por text; r jsonb; v_nome text; v_id bigint; v_res jsonb; v_email jsonb; v_novo text; v_antigo text; u painel_usuarios;
        v_ids text[]; v_nivel int; n int := 0; v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
        v_login_muda boolean := false; v_mod text; v_campos jsonb; v_partes text[] := '{}'; v_tg text[] := '{}';
        v_prox date; v_venc date; v_max date; v_ate date; v_dias int; v_valor numeric; v_ciclo text; v_desc text; v_ped bigint; v_antes text; v_fora text := '';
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
      'aviso_equipe', '🗑️ Central RXSync: ' || n || ' clínica(s) de teste excluída(s) (' || array_to_string(v_ids, ', ') || ').');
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
        'aviso_equipe', '🗑️ Central RXSync: clínica de teste ' || v_nome || ' (' || c.cliente_id || ') excluída.');
    END IF;
    -- sql/212 (DEC-396): o lead sem aceite que repete uma conta da mesma clínica não tem contrato a encerrar. Os dados
    -- pessoais saem agora, como na limpeza do lead parado (rx_retomada_limpar, sql/153), e a linha fica "Dados apagados".
    -- Nenhum e-mail à clínica e nada ao 31. sql/213: casa só pelo telefone ou pelo e-mail (o nome só conta junto, na
    -- resposta), e o lead com algo fora do banco (instância na Evolution, cliente no Asaas ou caixa do Chatwoot) segue o
    -- caminho de antes, pelo 31, para nada ficar órfão lá fora; a resposta avisa que a clínica recebe o e-mail.
    IF btrim(COALESCE(c.status, '')) = 'Lead sem aceite' AND btrim(COALESCE(c.data_aceite, '')) = '' THEN
      v_dup := rx_cadastro_conta_igual(c);
      IF v_dup.cliente_id IS NOT NULL AND (btrim(COALESCE(c.instancia_evolution, '')) <> ''
            OR btrim(COALESCE(c.asaas_cliente_id, '')) <> '' OR btrim(COALESCE(c.asaas_assinatura_id, '')) <> ''
            OR btrim(COALESCE(c.website_token, '')) <> '' OR btrim(COALESCE(c.inbox_id, '')) <> ''
            OR btrim(COALESCE(c.inbox_id_whatsapp, '')) <> '' OR btrim(COALESCE(c.inbox_id_teste, '')) <> '') THEN
        v_fora := 'Este lead repete a conta ' || v_dup.cliente_id || ', mas tem '
          || array_to_string(ARRAY_REMOVE(ARRAY[
               CASE WHEN btrim(COALESCE(c.instancia_evolution, '')) <> '' THEN 'instância na Evolution' END,
               CASE WHEN btrim(COALESCE(c.asaas_cliente_id, '')) <> '' OR btrim(COALESCE(c.asaas_assinatura_id, '')) <> '' THEN 'cliente no Asaas' END,
               CASE WHEN btrim(COALESCE(c.website_token, '')) <> '' OR btrim(COALESCE(c.inbox_id, '')) <> ''
                      OR btrim(COALESCE(c.inbox_id_whatsapp, '')) <> '' OR btrim(COALESCE(c.inbox_id_teste, '')) <> '' THEN 'caixa no Chatwoot' END], NULL), ', ')
          || ': seguiu o caminho de sempre, pelo workflow 31, e a clínica vai receber o e-mail de '
          || CASE WHEN COALESCE(d->>'a_pedido', '') = 'true' THEN 'dados apagados' ELSE 'encerramento' END || '. ';
        v_dup := NULL;
      END IF;
      IF v_dup.cliente_id IS NOT NULL THEN
        IF length(btrim(COALESCE(d->>'motivo', ''))) < 5 THEN
          RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva o motivo (5 letras ou mais).'));
        END IF;
        v_por := CASE WHEN rx_cadastro_tel_chave(c.telefone) IN (rx_cadastro_tel_chave(v_dup.telefone), rx_cadastro_tel_chave(v_dup.numero_whatsapp))
                        OR rx_cadastro_tel_chave(c.numero_whatsapp) IN (rx_cadastro_tel_chave(v_dup.telefone), rx_cadastro_tel_chave(v_dup.numero_whatsapp)) THEN 'o mesmo telefone'
                      ELSE 'o mesmo e-mail' END
          || CASE WHEN lower(regexp_replace(btrim(COALESCE(c.representante_nome, '')), '\s+', ' ', 'g')) ~ '^\S+ \S+'
                   AND lower(regexp_replace(btrim(COALESCE(c.representante_nome, '')), '\s+', ' ', 'g'))
                     = lower(regexp_replace(btrim(COALESCE(v_dup.representante_nome, '')), '\s+', ' ', 'g')) THEN ' e o mesmo nome do representante' ELSE '' END;
        SELECT string_agg(format('%I = %L', k, ''), ', ') INTO v_set
          FROM unnest(rx_cadastro_campos_pessoais() || ARRAY['aceite_whatsapp', 'aceite_whatsapp_em', 'aceite_whatsapp_texto']) k;
        EXECUTE 'UPDATE cadastro SET ' || v_set || ', status = ''Dados apagados'', ativo = ''NAO'', expurgo_em = $1, atualizado_em = $2 WHERE cliente_id = $3'
          USING v_hoje::text, v_agora, c.cliente_id;
        v_id := rx_central_registrar('lead_repetido_excluido', jsonb_build_object('cliente_id', c.cliente_id, 'conta', v_dup.cliente_id, 'por', v_por,
                  'motivo', left(btrim(COALESCE(d->>'motivo', '')), 300)), v_ip, v_nav, v_sessao);
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'excluida', true,
            'mensagem', 'Cadastro repetido excluído: era um lead sem aceite com ' || v_por || ' da conta ' || rx_central_nome(v_dup) || ' (' || v_dup.cliente_id
              || '). Os dados dele saíram agora, nenhum e-mail foi para a clínica e a conta ' || v_dup.cliente_id || ' continua igual.'),
          'aviso_equipe', '🗑️ Central RXSync: lead repetido ' || c.cliente_id || ' excluído (a conta ' || v_dup.cliente_id || ' continua igual; nenhum e-mail à clínica).');
      END IF;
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
          'mensagem', v_fora || 'Clínica excluída a pedido dela. Os dados saíram agora; o WhatsApp e o Chatwoot saem em seguida. O cadastro e o aceite ficam guardados 5 anos.'),
        'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'apagar')),
        'email_clinica', v_email,
        'aviso_equipe', '🗑️ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') excluída a pedido dela (dados apagados agora).');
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
        'mensagem', v_fora || 'Contrato encerrado hoje: a assistente parou e o WhatsApp desconecta agora. Os dados saem em ' || to_char(v_hoje + 15, 'DD/MM/YYYY') || '.'),
      'agora', jsonb_build_array(jsonb_build_object('cliente_id', c.cliente_id, 'acao', 'desconectar')),
      'email_clinica', v_email,
      'aviso_equipe', '🛑 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') encerrada hoje pela Central (WhatsApp desconectado agora; dados saem em '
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
      'aviso_equipe', '🧊 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') congelada até ' || to_char(v_ate, 'DD/MM/YYYY') || '.');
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
      'aviso_equipe', '🧊 Central RXSync: congelamento de ' || v_nome || ' (' || c.cliente_id || ') renovado até ' || to_char(v_ate, 'DD/MM/YYYY') || '.');
  END IF;

  IF p_acao = 'cliente_descongelar' THEN
    IF btrim(COALESCE(c.status, '')) <> 'Congelado' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A clínica não está congelada.'));
    END IF;
    v_venc := CASE WHEN COALESCE(d->>'vencimento', '') ~ '^\d{4}-\d{2}-\d{2}$' THEN (d->>'vencimento')::date END;
    -- sql/103 (DEC-215, a D-R1 do pente fino): no plano anual à vista (assinatura anual no Asaas), o limite é o vencimento
    -- sugerido (o que ela tinha mais os dias congelados, a mesma conta da rx_central_tela_cliente), até 12 meses; nos
    -- outros, continua até 90 dias.
    v_max := v_hoje + 90;
    IF lower(btrim(COALESCE(c._ciclo, ''))) = 'anual' AND lower(btrim(COALESCE(c._forma_pagamento, ''))) = 'avista' THEN
      v_max := GREATEST(v_max, LEAST(COALESCE(rx_central_dia(c.congelado_proximo_venc) + (v_hoje - COALESCE(rx_central_dia(c.congelado_em), v_hoje)), v_hoje), v_hoje + 366));
    END IF;
    IF v_venc IS NULL OR v_venc <= v_hoje OR v_venc > v_max THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o próximo vencimento: depois de hoje e até '
        || to_char(v_max, 'DD/MM/YYYY') || CASE WHEN v_max = v_hoje + 90 THEN ' (90 dias).' ELSE ' (o vencimento que ela tinha mais os dias congelados).' END));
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
      || 'a tela Hoje, botão "Reconectar" (no bloco "WhatsApp da clínica"), e leia o código com o celular da clínica.</p>');   -- sql/195 (DEC-352)
    v_id := rx_central_registrar('clinica_reativada', jsonb_build_object('cliente_id', c.cliente_id, 'dias_congelada', v_dias,
              'proximo_vencimento', v_venc, 'pedido_asaas', v_ped), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
        'mensagem', 'Clínica reativada. A assinatura nova é criada no Asaas em até 15 minutos, com vencimento em ' || to_char(v_venc, 'DD/MM/YYYY')
          || '. A clínica conecta o WhatsApp de novo pelo painel.'),
      'email_clinica', v_email,
      'aviso_equipe', '♻️ Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') reativada depois de ' || v_dias || ' dia(s) congelada.');
  END IF;

  -- ---- sql/093 (DEC-206): o cadastro numa folha só (contato e empresa, e-mail de entrada do dono e a modalidade da de teste)
  IF p_acao = 'cliente_editar_cadastro' THEN
    IF v_campos <> '{}' THEN
      -- a mesma regra da edição da empresa (rx_central, sql/029): a cópia fixa do aceite antes da 1ª edição
      r := rx_central('cliente_editar_empresa', p_sessao, jsonb_build_object('cliente_id', c.cliente_id, 'campos', v_campos,
             'confirmacao', d->>'confirmacao', 'confirmacao_nome', d->>'confirmacao_nome'), p_ip, p_nav);
      IF COALESCE((r #>> '{resposta,ok}')::boolean, false) IS NOT TRUE THEN RETURN r; END IF;
      v_partes := array_append(v_partes, 'os dados da empresa e do contato'::text);
      IF COALESCE(r->>'aviso_equipe', '') <> '' THEN v_tg := array_append(v_tg, r->>'aviso_equipe'); END IF;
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
      'aviso_equipe', array_to_string(v_tg, E'\n'));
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
      'aviso_equipe', '🧪 Central RXSync: ' || v_nome || ' (' || c.cliente_id || ') marcada como clínica de teste.');
  END IF;

  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;

COMMENT ON FUNCTION rx_central_clinicas(text, text, jsonb, text, text) IS 'Ações da Central sobre uma clínica (sql/086, DEC-190; sql/093, DEC-205 e DEC-206): excluir (de teste ou a pedido dela, na hora; sem o pedido, encerra hoje; desde o sql/212, DEC-396, o lead sem aceite repetido de uma conta da mesma clínica, pelo telefone ou pelo e-mail (sql/213), sai na hora, sem e-mail, se não tiver nada fora do banco), excluir várias de teste, marcar como teste, congelar, renovar e reativar, e o cadastro numa folha só (contato e empresa, e-mail de entrada do dono e a modalidade da de teste). "agora" leva ao 04 a lista do que o 31 faz na hora (apagar ou desconectar). Quem usa: workflow 04.';
