-- RXSync: o endereço do painel nos e-mails do banco (S14 da #203) e o prazo de 5 anos do cadastro da clínica (#190, DEC-168).
-- O que é:
--   1) S14: os e-mails montados pelo banco (rx_painel_email e rx_central_email, pela rx_email_moldura do sql/064) passam a
--      escrever rxsync.com.br/painel/ no lugar de rxsync.com.br/autoedicao.html. A troca fica num lugar só
--      (rx_email_painel_novo, chamada pela rx_email_moldura), em vez de copiar as funções que montam cada e-mail
--      (rx_painel do sql/060, rx_painel_equipe_convidar do sql/051 e rx_central_cliente do sql/042). O link antigo com o
--      token (autoedicao.html?t=…) e o com # não mudam (J-23, DEC-159): só o endereço sem nada depois;
--   2) #190 (DEC-168): 5 anos depois do fim do contrato ou do teste, saem os dados pessoais do cadastro (nome, CPF ou CNPJ,
--      razão social, telefones, e-mail, endereços, representante, responsável técnico e o que identifica a clínica);
--      ficam o código da clínica, as datas, o plano, a situação e o registro dos aceites. Antes de limpar, a cópia fixa
--      do aceite (aceites_registro, sql/029) é feita se ainda não existir, para a prova do aceite ficar (Termos 1.3).
--      O fim é contado pelo expurgo_em (gravado pelo 25 e pelo 31 quando os dados são apagados, 15 dias depois do fim)
--      menos 15 dias. Roda todo dia pelo workflow 03, dentro da rx_limpeza_prazos.
-- Quem usa: workflows 04 e 29 (e-mails, pela rx_central_email e pela rx_painel_email) e 03 (rx_limpeza_prazos).
-- Pode rodar de novo sem problema: só CREATE OR REPLACE. Não cria tabela nem coluna. A limpeza só roda quando o 03
--   chama a rx_limpeza_prazos (este arquivo não apaga nada sozinho).
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_email_moldura (sql/064) e rx_limpeza_prazos
--   (sql/062); só os trechos marcados "sql/065" mudam.
-- Revert: rodar de novo a rx_email_moldura do sql/064 e a rx_limpeza_prazos do sql/062 (as funções novas podem ficar).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) S14: rxsync.com.br/painel/ nos e-mails do banco

-- Troca o endereço antigo do painel pelo novo, no link e no texto. Só o endereço sem nada depois: com ?t= ou # fica como
-- está (o link antigo é do J-23). Com ou sem https://.
CREATE OR REPLACE FUNCTION rx_email_painel_novo(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(COALESCE(p, ''), '(https://)?rxsync\.com\.br/autoedicao\.html(?![?#])', '\1rxsync.com.br/painel/', 'g');
$$;

-- Moldura de todo e-mail do banco: 600 px, fundo branco, fonte do sistema e o logo em PNG no alto.
-- (cópia do sql/064; sql/065: o corpo passa antes pela rx_email_painel_novo)
CREATE OR REPLACE FUNCTION rx_email_moldura(p_corpo text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT '<div style="font-family:Arial,Helvetica,sans-serif;max-width:600px;margin:0 auto;padding:24px 16px;background:#FFFFFF;color:#15191C;font-size:16px;line-height:1.5">'
    || '<table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin:0 0 24px"><tr>'
    || '<td style="vertical-align:middle;padding:0 10px 0 0"><img src="https://rxsync.com.br/assets/email/rxsync-email.png" width="32" height="32" alt="" style="display:block;border:0"></td>'
    || '<td style="vertical-align:middle;font-family:Arial,Helvetica,sans-serif;font-size:18px;font-weight:bold;color:#15191C">RXSync</td></tr></table>'
    || rx_email_visual(rx_email_painel_novo(p_corpo)) || '</div>';
$$;

-- ============================================================ 2) #190: o cadastro 5 anos depois do fim (DEC-168)

-- Os campos do cadastro que identificam uma pessoa ou a clínica. Saem 5 anos depois do fim; o resto (código, datas,
-- plano, situação, aceite e configuração já zerada pelo 25 e pelo 31) fica.
CREATE OR REPLACE FUNCTION rx_cadastro_campos_pessoais() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['razao_social', 'cnpj', 'endereco_faturamento', 'representante_nome', 'representante_cpf', 'email', 'telefone',
    'ip_aceite', '_user_agent', 'resp_tecnico_nome', 'resp_tecnico_conselho', 'numero_whatsapp', 'numero_reserva', 'usuarios_painel',
    'observacoes', 'endereco_atendimento', 'nome_exibicao', 'profissionais', 'como_chegar', 'telefone_urgencia', 'whatsapp_alerta',
    'aprovacao_conteudo', 'aprovacao_registro', '_nome_fantasia', '_cep', '_logradouro', '_numero', '_complemento', '_bairro',
    '_cidade', '_uf', 'numeros_sem_ia', 'dono_whatsapp', 'link_privacidade', 'link_agendamento', 'link_avaliacao_google',
    'asaas_cliente_id', 'pausa_painel_por', 'token_autoedicao', 'token_conexao', 'token_onboarding', 'website_token',
    'instancia_evolution'];
$$;

-- Limpa os dados pessoais das clínicas com os dados apagados há 5 anos (expurgo_em − 15 dias = o fim do contrato ou do
-- teste). Nunca a clínica interna. Antes, a cópia fixa do aceite (aceites_registro), se ainda não existir. Devolve
-- quantas clínicas foram limpas hoje. Rodar de novo não muda nada (só pega quem ainda tem algum campo preenchido).
CREATE OR REPLACE FUNCTION rx_cadastro_cinco_anos() RETURNS int LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; v_ids text[]; v_set text; v_tem text; n int;
BEGIN
  SELECT string_agg(format('%I <> %L', k, ''), ' OR ') INTO v_tem FROM unnest(rx_cadastro_campos_pessoais()) k;
  EXECUTE 'SELECT array_agg(cliente_id) FROM cadastro c'
       || ' WHERE btrim(COALESCE(c.status, '''')) = ''Dados apagados'' AND COALESCE(btrim(c.interna), '''') <> ''SIM'''
       || ' AND btrim(COALESCE(c.cliente_id, '''')) <> '''''
       || ' AND rx_data_segura(btrim(c.expurgo_em)) - 15 <= $1 - interval ''5 years'''
       || ' AND (' || v_tem || ')'
    INTO v_ids USING v_hoje;
  IF v_ids IS NULL THEN RETURN 0; END IF;
  -- A prova do aceite fica (Termos 1.3): a cópia fixa, para quem ainda não tem (a mesma do sql/029).
  INSERT INTO aceites_registro (cliente_id, razao_social, cnpj, tipo_pessoa, representante_nome, representante_cpf, email, telefone,
                                endereco_faturamento, data_aceite, versao_termos, ip_aceite, aceite_dpa, aceite_termos, user_agent,
                                plano, valor_mensal, valor_setup, ciclo, forma_pagamento)
  SELECT DISTINCT ON (c.cliente_id) c.cliente_id, c.razao_social, c.cnpj, c._tipo_pessoa, c.representante_nome, c.representante_cpf, c.email, c.telefone,
         c.endereco_faturamento, c.data_aceite, c.versao_termos, c.ip_aceite, c.aceite_dpa, c._aceite_termos, c._user_agent,
         c.plano, c.valor_mensal, c.valor_setup, c._ciclo, c._forma_pagamento
    FROM cadastro c WHERE c.cliente_id = ANY(v_ids) AND btrim(COALESCE(c.data_aceite, '')) <> '' ORDER BY c.cliente_id, c.row_number
  ON CONFLICT (cliente_id) DO NOTHING;
  SELECT string_agg(format('%I = %L', k, ''), ', ') INTO v_set FROM unnest(rx_cadastro_campos_pessoais()) k;
  EXECUTE 'UPDATE cadastro SET ' || v_set || ' WHERE cliente_id = ANY($1)' USING v_ids;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;

-- Prazos do sistema que o workflow 03 apaga todo dia.
-- (cópia do sql/062; sql/065: o cadastro 5 anos depois do fim, DEC-168)
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int; v_cad int;
BEGIN
  DELETE FROM pacientes_exclusoes x
   WHERE x.excluido_em < now() - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = x.cliente_id
                      AND (btrim(COALESCE(c.status, '')) <> 'Dados apagados' OR COALESCE(rx_data_segura(c.expurgo_em), v_hoje) > v_hoje - interval '5 years'));
  GET DIAGNOSTICS n = ROW_COUNT;
  -- Os pedidos de envio das conversas (#67, sql/059): 12 meses, como o registro da Central.
  DELETE FROM conversas_envios WHERE pedido_em < now() - interval '12 months';
  -- sql/062 (N-35): o mini teste do site (telefone e conversa do visitante) sai 90 dias depois, todo dia, como diz a
  -- Política; antes, só saía quando alguém criava um teste novo.
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  GET DIAGNOSTICS v_mini = ROW_COUNT;
  -- sql/065 (#190, DEC-168): os dados pessoais do cadastro, 5 anos depois do fim do contrato ou do teste.
  v_cad := rx_cadastro_cinco_anos();
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'demo', demo_limpar());
END $$;
