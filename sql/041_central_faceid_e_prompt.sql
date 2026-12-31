-- RXSync: Lote A do plano de login. Central com Face ID (DEC-095), prompt da prospecção inteiro, editável e testável, com
--   a trava de preço (DEC-096), e o fim da transição do link de conexão (PR 0.3 da DEC-094).
-- O que é:
--   1) Face ID na Central (passkey, WebAuthn): depois de entrar com senha + código no Telegram, o Jean ativa o Face ID no
--      aparelho (central_aparelhos guarda só a chave PÚBLICA). Daí em diante, abrir a Central pede só o rosto: o
--      workflow 04 confere a assinatura (nó "Conferir Face ID", crypto do Node) e o banco confere o desafio (2 minutos,
--      uma vez só), o contador e os prazos (30 dias sem uso; 90 dias desde a ativação, depois senha + código de novo).
--      São dois fatores em toda entrada (aparelho + rosto), como pede o Anexo II, item 7, dos Termos. Sem o crypto no
--      n8n, a Central continua com senha + código e avisa no Telegram uma vez por dia;
--   2) ações de nível 3 pedem a senha de novo quando a última senha digitada passou de 12 horas (senha_reconfirmar);
--   3) aviso de entrada pelo Face ID no Telegram só quando o IP ou o aparelho mudam; "Sair de todos", senha nova e
--      rx_central_reiniciar desativam também os aparelhos com Face ID;
--   4) prospecção: o prompt passa a ser montado em partes (rx_prosp_prompt_base + rx_prosp_regras_fixas), com o MESMO
--      texto de antes para quem não mexeu (o resumo SHA não muda); a campanha ganha o texto inteiro editável
--      (ia.prompt_texto), na ordem: prompt do anúncio, texto da campanha, texto montado pelos campos; "Ver prompt"
--      (prosp_prompt_ver, prosp_prompt_texto) e "Testar conversa" (prosp_simular: a mesma montagem e a mesma limpeza
--      das respostas reais, pelo workflow 52, sem WhatsApp e sem lead; até 100 respostas por dia);
--   5) trava de preço: resposta da IA com valor em reais fora dos preços oficiais não sai (a conversa passa para o Jean),
--      e o texto da campanha ou do anúncio não pode citar valor em reais nem link fora do rxsync.com.br;
--   6) PR 0.3 (DEC-094): rx_painel_reenvio sem limite por IP quando o IP não chega ("sem-ip"), com um aviso por dia.
-- Quem usa: workflow 04 (rx_central e as ações novas), 52 (rx_prosp_ia_preparar, rx_prosp_ia_resultado e a simulação),
--   53 e 03 (rx_central_limpar), 24 (rx_painel_reenvio).
-- Pode rodar de novo sem problema: CREATE ... IF NOT EXISTS, ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE FUNCTION; não
--   apaga nada nem muda dado que já existe.
-- Funções copiadas (só os trechos marcados "sql/041" mudam; um SQL futuro que mexer nelas parte desta versão):
--   rx_central (sql/036), rx_central_niveis e rx_central_leituras (sql/036), rx_central_abrir_sessao (sql/027),
--   rx_central_tela_sessoes e rx_central_reiniciar (sql/028), rx_central_limpar (sql/029), rx_prosp_prompt e
--   rx_prosp_ia_resultado (sql/034), rx_prosp_ia_preparar (sql/032), rx_prosp_validar (sql/036), rx_painel_reenvio (sql/040).
SET client_min_messages = warning;

-- ============================================================ 1) Face ID: aparelhos e sessões

-- Aparelhos com Face ID (passkey). Só a chave PÚBLICA fica aqui; a chave privada nunca sai do aparelho do Jean.
CREATE TABLE IF NOT EXISTS central_aparelhos (
  id                bigserial   PRIMARY KEY,                 -- número do aparelho (aparece em Segurança › Aparelhos)
  credencial_id     text        NOT NULL UNIQUE,             -- identificador da passkey (base64url), mandado pelo aparelho
  chave_publica     text        NOT NULL,                    -- chave pública da passkey (SPKI em base64; ES256)
  contador          bigint      NOT NULL DEFAULT 0,          -- contador de uso da passkey (0 nas que se copiam pelo iCloud)
  nome              text        NOT NULL DEFAULT '',         -- aparelho e navegador na ativação (ex.: iPad · Safari (app))
  criado_em         timestamptz NOT NULL DEFAULT now(),      -- ativação (logo depois de uma entrada com senha + código)
  vence_em          timestamptz NOT NULL,                    -- criado_em + 90 dias: depois, senha + código de novo
  ativado_na_sessao bigint,                                  -- sessão em que foi ativado
  ultimo_uso_em     timestamptz NOT NULL DEFAULT now(),      -- última entrada pelo Face ID (30 dias sem uso = vencido)
  ultimo_ip         text        NOT NULL DEFAULT '',         -- IP da última entrada (para o aviso de IP novo)
  ultimo_nav        text        NOT NULL DEFAULT '',         -- aparelho e navegador da última entrada (para o aviso de aparelho novo)
  senha_em          timestamptz,                             -- última vez que a senha foi digitada neste aparelho (nível 3, 12 horas)
  desativado_em     timestamptz,                             -- esquecido, "Sair de todos", senha nova, contador suspeito ou reinício
  motivo_fim        text        NOT NULL DEFAULT ''          -- esquecido, sair_todos, senha_nova, contador, reinicio
);
COMMENT ON TABLE central_aparelhos IS 'Aparelhos com Face ID na Central (DEC-095): só a chave pública da passkey; a linha sai 30 dias depois de vencer ou ser desativada.';

ALTER TABLE central_sessoes ADD COLUMN IF NOT EXISTS aparelho_id bigint;        -- aparelho com Face ID que abriu a sessão (vazio = senha + código)
ALTER TABLE central_sessoes ADD COLUMN IF NOT EXISTS senha_em    timestamptz;   -- última vez que a senha foi digitada (entrada, senha nova ou reconfirmação)
COMMENT ON COLUMN central_sessoes.aparelho_id IS 'Aparelho com Face ID que abriu a sessão (DEC-095); vazio = entrada com senha + código.';
COMMENT ON COLUMN central_sessoes.senha_em IS 'Última vez que a senha foi digitada nesta sessão ou no aparelho (nível 3 pede de novo depois de 12 horas, DEC-095).';

-- Desafio do Face ID preso à sessão que pediu (na ativação). A coluna saiu no sql/028 e volta aqui com outro uso.
ALTER TABLE central_desafios ADD COLUMN IF NOT EXISTS sessao_id bigint;   -- sessão que pediu o desafio (só na finalidade faceid_novo, DEC-095)
COMMENT ON COLUMN central_desafios.sessao_id IS 'Sessão que pediu o desafio (só na finalidade faceid_novo, ativar o Face ID; DEC-095).';

-- Domínio da passkey e endereço da página (o 04 confere os dois; o caminho /central/ não vai na assinatura).
CREATE OR REPLACE FUNCTION rx_central_faceid_rp() RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('rp_id', 'rxsync.com.br', 'rp_nome', 'Central RXSync', 'origem', 'https://rxsync.com.br',
                            'usuario_id', 'Y2VudHJhbC1yeHN5bmMtamVhbg', 'usuario_nome', 'Central RXSync');
$$;

-- Desafio do Face ID (entrar ou ativar): 32 bytes sorteados, em base64url; o banco guarda só o SHA-256. Vale 2 minutos e
-- uma vez só. Na ativação, fica preso à sessão que pediu.
CREATE OR REPLACE FUNCTION rx_central_faceid_desafio(p_finalidade text, p_sessao bigint) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := rtrim(translate(encode(gen_random_bytes(32), 'base64'), '+/', '-_'), '=');
BEGIN
  INSERT INTO central_desafios (hash, finalidade, sessao_id, expira_em) VALUES (rx_central_sha(v), p_finalidade, p_sessao, now() + interval '2 minutes');
  RETURN v;
END $$;

-- Gasta o desafio que veio dentro da assinatura (o 04 tira do clientDataJSON). true = valia.
CREATE OR REPLACE FUNCTION rx_central_faceid_gastar(p_finalidade text, p_desafio text, p_sessao bigint) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_id bigint;
BEGIN
  UPDATE central_desafios SET usado_em = now()
   WHERE hash = rx_central_sha(COALESCE(p_desafio, '')) AND finalidade = p_finalidade AND usado_em IS NULL AND expira_em > now()
     AND (p_sessao IS NULL OR sessao_id = p_sessao)
  RETURNING id INTO v_id;
  RETURN v_id IS NOT NULL;
END $$;

-- Chave pública do aparelho para o nó "Conferir Face ID" do 04 (só de aparelho ativo). NULL = não existe ou desativado.
CREATE OR REPLACE FUNCTION rx_central_aparelho_chave(p_credencial text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('chave_publica', chave_publica, 'contador', contador)
    FROM central_aparelhos WHERE credencial_id = COALESCE(p_credencial, '') AND desativado_em IS NULL AND COALESCE(p_credencial, '') <> '';
$$;

-- A senha foi digitada nas últimas 12 horas nesta sessão (ou no aparelho que a abriu)? Nível 3 exige (DEC-095).
CREATE OR REPLACE FUNCTION rx_central_senha_recente(p_sessao bigint) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT GREATEST(s.senha_em, a.senha_em) > now() - interval '12 hours'
                     FROM central_sessoes s LEFT JOIN central_aparelhos a ON a.id = s.aparelho_id WHERE s.id = p_sessao), false);
$$;

-- Desativa todos os aparelhos com Face ID (Sair de todos, senha nova, reinício).
CREATE OR REPLACE FUNCTION rx_central_aparelhos_desativar(p_motivo text) RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  UPDATE central_aparelhos SET desativado_em = now(), motivo_fim = p_motivo WHERE desativado_em IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;

-- Lista para Segurança › Aparelhos (sem a chave).
CREATE OR REPLACE FUNCTION rx_central_aparelhos_lista() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'criado_em', criado_em, 'ultimo_uso_em', ultimo_uso_em,
           'vence_em', LEAST(vence_em, ultimo_uso_em + interval '30 days'), 'ultimo_ip', ultimo_ip, 'ultimo_nav', ultimo_nav) ORDER BY ultimo_uso_em DESC), '[]')
    FROM central_aparelhos WHERE desativado_em IS NULL AND vence_em > now() AND ultimo_uso_em > now() - interval '30 days';
$$;

-- Entrar pelo Face ID. d._face_id vem do nó "Conferir Face ID" do 04 (o Porteiro apaga qualquer chave que comece com "_"
-- vinda da página): {ok, motivo?, desafio, contador, credencial_id}. Devolve {resposta, telegram?}.
CREATE OR REPLACE FUNCTION rx_central_retomar(d jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE f jsonb := COALESCE(d->'_face_id', '{}'); ap central_aparelhos; r jsonb; v_token text := rx_central_sorteio(32); v_id bigint;
        v_cont bigint; v_mudou text := '';
BEGIN
  r := rx_central_resposta_bloqueio(p_ip);
  IF r IS NOT NULL THEN RETURN r; END IF;
  IF f->>'motivo' = 'crypto' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sem_face_id', true,
      'mensagem', 'O Face ID está indisponível agora. Entre com a senha e o código.'));
  END IF;
  IF COALESCE((f->>'ok')::boolean, false) IS NOT TRUE THEN RETURN rx_central_errou('face_id', p_ip, p_nav); END IF;
  IF NOT rx_central_faceid_gastar('retomar', f->>'desafio', NULL) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O pedido do Face ID venceu. Toque em "Entrar com Face ID" de novo.'));
  END IF;
  SELECT * INTO ap FROM central_aparelhos WHERE credencial_id = COALESCE(f->>'credencial_id', '') AND desativado_em IS NULL FOR UPDATE;
  IF NOT FOUND THEN RETURN rx_central_errou('face_id', p_ip, p_nav); END IF;
  IF ap.vence_em <= now() OR ap.ultimo_uso_em <= now() - interval '30 days' THEN
    UPDATE central_aparelhos SET desativado_em = now(), motivo_fim = 'vencido' WHERE id = ap.id;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sem_face_id', true,
      'mensagem', 'O Face ID deste aparelho venceu. Entre com a senha e o código e ative de novo.'));
  END IF;
  -- Contador: passkey que conta (contador > 0) tem de subir; se voltar, alguém copiou a passkey: desativa e avisa.
  v_cont := COALESCE(NULLIF(f->>'contador', '')::bigint, 0);
  IF ap.contador > 0 AND v_cont <= ap.contador THEN
    UPDATE central_aparelhos SET desativado_em = now(), motivo_fim = 'contador' WHERE id = ap.id;
    PERFORM rx_central_registrar('face_id_contador', jsonb_build_object('aparelho', ap.id), p_ip, p_nav, NULL);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sem_face_id', true,
        'mensagem', 'Este Face ID foi desativado por segurança. Entre com a senha e o código.'),
      'telegram', '🛑 Central RXSync: o Face ID do aparelho "' || ap.nome || '" foi desativado (contador da passkey voltou). '
        || 'Se não foi você, troque a senha em "Esqueci a senha".');
  END IF;
  IF ap.ultimo_ip <> left(COALESCE(p_ip, ''), 80) THEN v_mudou := 'IP novo'; END IF;
  IF ap.ultimo_nav <> left(COALESCE(p_nav, ''), 80) THEN v_mudou := CASE WHEN v_mudou = '' THEN 'aparelho novo' ELSE 'IP e aparelho novos' END; END IF;
  UPDATE central_aparelhos SET contador = GREATEST(contador, v_cont), ultimo_uso_em = now(), ultimo_ip = left(COALESCE(p_ip, ''), 80),
         ultimo_nav = left(COALESCE(p_nav, ''), 80) WHERE id = ap.id;
  INSERT INTO central_sessoes (token_hash, expira_em, ip, navegador, como, aparelho_id, senha_em)
  VALUES (rx_central_sha(v_token), now() + interval '8 hours', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 80), 'face_id', ap.id, ap.senha_em)
  RETURNING id INTO v_id;
  PERFORM rx_central_registrar('entrada', jsonb_build_object('como', 'face_id', 'aparelho', ap.id), p_ip, p_nav, v_id);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', v_token),
    'telegram', CASE WHEN v_mudou <> '' THEN '🔑 Entrada na Central RXSync pelo Face ID (' || v_mudou || '): ' || rx_central_quando(now()) || E'\n'
      || COALESCE(NULLIF(p_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(p_ip, ''), '?') || ' · Face ID "' || ap.nome || '"'
      || E'\n\n' || 'Se não foi você, abra a Central › Segurança › "Sair de todos os aparelhos" e troque a senha.' ELSE '' END);
END $$;

-- Aviso de Face ID indisponível (o n8n não liberou o crypto): no máximo um por dia.
CREATE OR REPLACE FUNCTION rx_central_faceid_falta() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_ok boolean;
BEGIN
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('central_face_id_indisponivel', rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING true INTO v_ok;
  IF v_ok THEN
    RETURN '⚠️ Central RXSync: Face ID indisponível, porque o n8n não liberou o crypto (NODE_FUNCTION_ALLOW_BUILTIN=crypto no Dokploy; '
      || 'se o n8n usa um serviço à parte para os nós Code, a variável vai também nele). A Central segue com senha + código.';
  END IF;
  RETURN '';
END $$;

-- Abre uma sessão (cópia do sql/027). sql/041: grava senha_em.
CREATE OR REPLACE FUNCTION rx_central_abrir_sessao(p_como text, p_ip text, p_nav text, p_extra text DEFAULT '')
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_token text := rx_central_sorteio(32); v_id bigint;
BEGIN
  -- sql/041 (DEC-095): toda entrada por aqui teve a senha digitada (senha + código, ou senha nova): marca senha_em.
  INSERT INTO central_sessoes (token_hash, expira_em, ip, navegador, como, senha_em)
  VALUES (rx_central_sha(v_token), now() + interval '8 hours', left(COALESCE(p_ip, ''), 80), left(COALESCE(p_nav, ''), 80), p_como, now())
  RETURNING id INTO v_id;
  PERFORM rx_central_registrar('entrada', jsonb_build_object('como', p_como), p_ip, p_nav, v_id);
  RETURN jsonb_build_object('sessao', v_token, 'sessao_id', v_id,
    'telegram', '🔑 Entrada na Central RXSync: ' || rx_central_quando(now()) || E'\n'
      || COALESCE(NULLIF(p_nav, ''), 'aparelho ?') || ' · IP ' || COALESCE(NULLIF(p_ip, ''), '?')
      || CASE WHEN p_extra <> '' THEN E'\n' || p_extra ELSE '' END
      || E'\n\n' || 'Se não foi você, abra a Central › Segurança › "Sair de todos os aparelhos" e troque a senha.');
END $$;

-- Segurança (cópia do sql/028). sql/041: os aparelhos com Face ID.
CREATE OR REPLACE FUNCTION rx_central_tela_sessoes(p_sessao bigint) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('sessoes', COALESCE(jsonb_agg(jsonb_build_object('id', id, 'criada_em', criada_em, 'ultimo_uso_em', ultimo_uso_em,
           'expira_em', LEAST(expira_em, ultimo_uso_em + interval '30 minutes'), 'ip', ip, 'navegador', navegador, 'como', como,
           'esta', id = p_sessao) ORDER BY criada_em DESC), '[]'),
         'senha_trocada_em', (SELECT senha_trocada_em FROM central_acesso WHERE id = 1),
         'aparelhos', rx_central_aparelhos_lista(),   -- sql/041: aparelhos com Face ID (DEC-095)
         'face_id_esta', (SELECT aparelho_id FROM central_sessoes WHERE id = p_sessao))
  FROM central_sessoes WHERE encerrada_em IS NULL AND expira_em > now() AND ultimo_uso_em > now() - interval '30 minutes';
$$;

-- Desbloqueio de emergência (cópia do sql/028). sql/041: desativa também os aparelhos com Face ID.
CREATE OR REPLACE FUNCTION rx_central_reiniciar() RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  UPDATE central_acesso SET senha_hash = NULL, atualizado_em = now() WHERE id = 1;
  UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'reinicio' WHERE encerrada_em IS NULL;
  UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;
  PERFORM rx_central_aparelhos_desativar('reinicio');   -- sql/041
  PERFORM rx_central_registrar('reinicio_por_sql', '{}', '', 'SQL', NULL);
  RETURN true;
END $$;

-- Limpeza da Central (cópia do sql/029). sql/041: aparelhos com Face ID e pedidos de teste da IA.
CREATE OR REPLACE FUNCTION rx_central_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'; n int;
BEGIN
  DELETE FROM central_registro WHERE quando < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('registro', n);
  DELETE FROM central_avisos WHERE recebido_em < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos', n);
  DELETE FROM central_falhas WHERE quando < now() - interval '90 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('falhas', n);
  DELETE FROM pedidos_demonstracao WHERE criado_em < now() - interval '180 days'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_demonstracao', n);
  DELETE FROM indicadores_dia WHERE dia < rx_central_hoje() - interval '25 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('indicadores', n);
  DELETE FROM central_desafios WHERE expira_em < now() - interval '1 day';
  -- Aba Clientes (sql/029): pedidos ao Asaas 12 meses; foto e liberações de clínica com os dados apagados (DEC-038).
  DELETE FROM central_pedidos_asaas WHERE criado_em < now() - interval '12 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pedidos_asaas', n);
  DELETE FROM asaas_fotos f USING cadastro c WHERE c.cliente_id = f.cliente_id AND btrim(c.status) = 'Dados apagados';
  DELETE FROM recursos_liberados l USING cadastro c WHERE c.cliente_id = l.cliente_id AND btrim(c.status) = 'Dados apagados';
  -- Sessões: a linha sai 30 dias depois do fim (a entrada e a saída continuam no registro, 12 meses).
  DELETE FROM central_sessoes WHERE COALESCE(encerrada_em, LEAST(expira_em, ultimo_uso_em + interval '30 minutes')) < now() - interval '30 days';
  -- sql/041: aparelhos com Face ID 30 dias depois de vencer ou de serem desativados; pedidos de teste da IA com 1 hora.
  DELETE FROM central_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
  DELETE FROM prosp_simulacoes WHERE criado_em < now() - interval '1 hour';
  RETURN r;
END $$;

-- Níveis (cópia do sql/036). sql/041: prosp_simular (nível 1) e a regra da senha no nível 3.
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
      "prosp_campanha_salvar": 1, "prosp_conjunto_salvar": 1, "prosp_anuncio_salvar": 1, "prosp_duplicar": 1, "prosp_regra_salvar": 1,
      "prosp_regra_ligar": 1, "prosp_anotar": 1, "prosp_custos_salvar": 1, "prosp_relatorio_salvar": 1, "prosp_numero_situacao": 1,
      "prosp_lead_aprovar": 1, "prosp_lead_marcar": 1, "prosp_lead_assumir": 1, "prosp_ligar": 2, "prosp_apagar_rascunho": 2,
      "prosp_numero_criar": 2, "prosp_numero_qr": 2, "prosp_numero_desconectar": 2, "prosp_numero_webhook": 2, "prosp_numero_teto": 2,
      "prosp_buscar_agora": 2, "prosp_leads_aprovar_todos": 2, "prosp_lead_nao_contatar": 2, "prosp_lead_devolver": 2, "prosp_exportar": 2,
      "prosp_encerrar": 3, "prosp_numero_apagar": 3,
      "prosp_publico_salvar": 1, "prosp_publico_renomear": 1, "prosp_publico_duplicar": 1, "prosp_publico_contato_marcar": 1,
      "prosp_publico_buscar": 2, "prosp_publico_contatos_lote": 2, "prosp_publico_arquivar": 2, "prosp_creditos_teto_salvar": 2,
      "prosp_simular": 1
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
      "nivel_3_senha": "nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas (DEC-095)"
    }'::jsonb);
$$;

-- Leituras sem nível (cópia do sql/036). sql/041: ver o prompt.
CREATE OR REPLACE FUNCTION rx_central_leituras() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['inicio', 'clientes', 'cliente', 'dinheiro', 'uso', 'sistema', 'avisos', 'funil', 'sessoes', 'funil_completo',
    'registro', 'chaves_api', 'agregados', 'cliente_sensivel',
    'prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
    'prosp_relatorio', 'prosp_buscas', 'prosp_publicos', 'prosp_publico',   -- sql/036
    'prosp_prompt_ver', 'prosp_prompt_texto'];   -- sql/041
$$;

-- ============================================================ 6) PR 0.3: reenviar sem IP

-- Limite do reenviar (cópia do sql/040). sql/041: sem o IP, só o limite da clínica, e um aviso por dia (aviso_sem_ip).
CREATE OR REPLACE FUNCTION rx_painel_reenvio(p_cliente_id text, p_ip text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_ip text := COALESCE(NULLIF(left(btrim(COALESCE(p_ip, '')), 60), ''), 'sem-ip'); v_cli text := btrim(COALESCE(p_cliente_id, ''));
        v_motivo text; n_min int; n_hora int; n_dia int; v_aviso boolean;
BEGIN
  DELETE FROM painel_reenvios WHERE quando < now() - interval '2 days';
  SELECT count(*) FILTER (WHERE quando > now() - interval '1 minute'), count(*) FILTER (WHERE quando > now() - interval '1 hour'), count(*)
    INTO n_min, n_hora, n_dia FROM painel_reenvios WHERE ip = v_ip AND quando > now() - interval '1 day';
  -- sql/041 (PR 0.3): sem o IP (o proxy não mandou), não há limite por IP; só o da clínica. Um aviso por dia.
  IF v_ip = 'sem-ip' THEN
    INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('painel_reenvio_sem_ip', rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING true INTO v_aviso;
  ELSIF n_min >= 1 OR n_hora >= 3 OR n_dia >= 10 THEN v_motivo := 'ip'; END IF;
  IF v_motivo IS NULL AND v_cli <> '' THEN
    SELECT count(*) FILTER (WHERE quando > now() - interval '1 minute'), count(*) FILTER (WHERE quando > now() - interval '1 hour'), count(*)
      INTO n_min, n_hora, n_dia FROM painel_reenvios WHERE cliente_id = v_cli AND enviou AND quando > now() - interval '1 day';
    IF n_min >= 1 OR n_hora >= 3 OR n_dia >= 10 THEN v_motivo := 'clinica'; END IF;
  END IF;
  INSERT INTO painel_reenvios (ip, cliente_id, enviou) VALUES (v_ip, v_cli, v_motivo IS NULL AND v_cli <> '');
  IF v_motivo IS NULL THEN RETURN jsonb_build_object('enviar', true, 'aviso_sem_ip', COALESCE(v_aviso, false)); END IF;
  RETURN jsonb_build_object('enviar', false, 'motivo', v_motivo, 'aviso_sem_ip', COALESCE(v_aviso, false));
END $$;

-- ============================================================ 4) prompt da prospecção em partes (DEC-096)

-- Texto montado pelos campos da IA da campanha (o mesmo de antes, sql/034). É o que "Começar do texto atual" põe no editor.
CREATE OR REPLACE FUNCTION rx_prosp_prompt_montado(camp jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'Você é a assistente virtual da ' || (camp->>'marca') || '. Você conversa pelo WhatsApp com empresas e profissionais que atendem com hora marcada (como clínicas, consultórios e salões) que receberam '
      || 'uma mensagem nossa e responderam.' || E'\n\nO que oferecemos:\n' || (camp->>'produto')
      || E'\n\nSeu objetivo: ' || COALESCE(camp #>> '{ia,objetivo_texto}', '') || '.'
      || E'\nTom: ' || COALESCE(camp #>> '{ia,tom}', '') || '.'
      || CASE WHEN jsonb_array_length(COALESCE(camp #> '{ia,objecoes}', '[]')) > 0 THEN E'\n\nComo responder às objeções:\n- ' || (SELECT string_agg(x, E'\n- ') FROM jsonb_array_elements_text(camp #> '{ia,objecoes}') x) ELSE '' END
      || E'\n\nPasse a conversa para uma pessoa da equipe ' || COALESCE(camp #>> '{ia,passar_para_voce}', 'quando pedirem uma pessoa') || '.'
      || CASE WHEN COALESCE(camp->>'link_agenda', '') <> '' THEN E'\nSe quiserem conversar com uma pessoa, ofereça a agenda: ' || (camp->>'link_agenda') ELSE '' END;
$$;

-- A parte editável, nesta ordem: o prompt próprio do anúncio, o texto inteiro da campanha (ia.prompt_texto) ou o texto
-- montado pelos campos. Devolve {texto, origem: anuncio | campanha | montado}.
CREATE OR REPLACE FUNCTION rx_prosp_prompt_base(camp jsonb, an jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN COALESCE(an->>'prompt_proprio', '') <> '' THEN jsonb_build_object('texto', an->>'prompt_proprio', 'origem', 'anuncio')
              WHEN COALESCE(camp #>> '{ia,prompt_texto}', '') <> '' THEN jsonb_build_object('texto', camp #>> '{ia,prompt_texto}', 'origem', 'campanha')
              ELSE jsonb_build_object('texto', rx_prosp_prompt_montado(camp), 'origem', 'montado') END;
$$;

-- As regras que nunca mudam (Política v10): a página mostra travadas e nunca as manda. "Nunca diga", "Escrita" e o
-- tamanho vêm dos campos da campanha; os preços, de rx_preco_oficial (DEC-048).
CREATE OR REPLACE FUNCTION rx_prosp_regras_fixas(camp jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT E'\n\nREGRAS QUE NUNCA MUDAM:'
    || E'\n- Você é uma assistente virtual (inteligência artificial). Nunca diga nem dê a entender que é uma pessoa. Se perguntarem, diga que é a assistente virtual.'
    || E'\n- Preços oficiais (nunca dê outro preço, desconto ou condição): Essencial R$ ' || rx_preco_oficial('essencial', 'mensal', '') || '/mês ou, no plano anual, R$ '
    || rx_preco_oficial('essencial', 'anual', 'parcelado') || '/mês (R$ ' || rx_preco_oficial('essencial', 'anual', 'avista') || ' à vista); Gestão R$ '
    || rx_preco_oficial('gestao', 'mensal', '') || '/mês ou, no plano anual, R$ ' || rx_preco_oficial('gestao', 'anual', 'parcelado') || '/mês (R$ '
    || rx_preco_oficial('gestao', 'anual', 'avista') || ' à vista). Enterprise: sob consulta (passe para uma pessoa).'
    || E'\n- Link: só o link de contratação que vem nos dados do contato. Nenhum outro link.'
    || E'\n- Nunca diga: ' || (SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(camp #> '{ia,nunca_dizer}', '[]')) x) || '.'
    || E'\n- Escrita: ' || COALESCE((SELECT string_agg(x, '; ') FROM jsonb_array_elements_text(COALESCE(camp #> '{ia,regras_escrita}', '[]')) x), '') || '. No máximo '
    || COALESCE(camp #>> '{ia,tamanho_max}', '350') || ' letras.'
    || E'\n- Se a pessoa pedir para não receber mais mensagens, responda só [SAIR].'
    || E'\n- No fim da resposta, quando couber, ponha UMA marca: [INTERESSE] quando mostrar interesse; [FECHOU] quando disser que vai contratar ou pedir o link;'
    || ' [HUMANO] quando pedir uma pessoa ou quando a conversa precisar de uma pessoa; [RECUSOU] quando recusar. A marca não aparece para a pessoa.';
$$;

-- Os dados do contato, na segunda mensagem (fora do prompt; o prompt não tem dado de lead).
CREATE OR REPLACE FUNCTION rx_prosp_contato_texto(p_nome text, p_nicho text, p_cidade text, p_lead text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'Dados do contato: negócio "' || p_nome || '"' || CASE WHEN p_nicho <> '' THEN ' (' || p_nicho || ')' ELSE '' END
      || CASE WHEN p_cidade <> '' THEN ', em ' || p_cidade ELSE '' END || '. Link de contratação deste contato: '
      || replace(rx_prosp_travas()->>'link_contratacao', '{lead}', p_lead);
$$;

-- O pedido à OpenAI: o mesmo para a resposta de verdade e para o "Testar conversa".
CREATE OR REPLACE FUNCTION rx_prosp_ia_pedido(p_prompt text, p_contato text, p_hist jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('model', rx_prosp_modelo_ia(), 'reasoning_effort', 'none', 'max_completion_tokens', 400,
    'messages', jsonb_build_array(jsonb_build_object('role', 'system', 'content', p_prompt), jsonb_build_object('role', 'system', 'content', p_contato))
                || COALESCE(p_hist, '[]'));
$$;

-- ============================================================ 5) trava de preço (DEC-096)

-- Valor em reais escrito num texto ("R$ 1.234,56", "299 reais") como número; NULL se não der para ler.
CREATE OR REPLACE FUNCTION rx_prosp_valor_reais(p text) RETURNS numeric LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE v text := btrim(COALESCE(p, ''));
BEGIN
  IF v ~ '^\d{1,3}(\.\d{3})+(,\d{1,2})?$' THEN v := replace(v, '.', ''); END IF;
  v := replace(v, ',', '.');
  IF v !~ '^\d{1,7}(\.\d{1,2})?$' THEN RETURN NULL; END IF;
  RETURN round(v::numeric, 2);
END $$;

-- Os preços oficiais (os mesmos das regras fixas).
CREATE OR REPLACE FUNCTION rx_prosp_precos_oficiais() RETURNS numeric[] LANGUAGE sql STABLE AS $$
  SELECT array_agg(rx_prosp_valor_reais(rx_preco_oficial(p, c, f)))
    FROM (VALUES ('essencial', 'mensal', ''), ('essencial', 'anual', 'parcelado'), ('essencial', 'anual', 'avista'),
                 ('gestao', 'mensal', ''), ('gestao', 'anual', 'parcelado'), ('gestao', 'anual', 'avista')) x(p, c, f);
$$;

-- O texto cita um valor em reais que não é um preço oficial? (resposta da IA: true = não sai).
CREATE OR REPLACE FUNCTION rx_prosp_preco_fora(p_texto text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM (
      SELECT (regexp_matches(COALESCE(p_texto, ''), 'R\$\s*(\d[\d.]*(?:,\d{1,2})?)', 'gi'))[1] AS v
      UNION ALL
      SELECT (regexp_matches(COALESCE(p_texto, ''), '(\d[\d.]*(?:,\d{1,2})?)\s*(?:reais|real)\M', 'gi'))[1]) m
     WHERE rx_prosp_valor_reais(m.v) IS NULL OR NOT (rx_prosp_valor_reais(m.v) = ANY (rx_prosp_precos_oficiais())));
$$;

-- Limpeza da resposta da IA (a mesma da resposta de verdade, sql/034, e do "Testar conversa"): lê a marca, tira as marcas
-- e os links de fora, corta no tamanho da campanha e diz se ela seria barrada. Devolve {marca, texto, barrada}.
CREATE OR REPLACE FUNCTION rx_prosp_ia_limpar(p_bruto text, camp jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v_bruto text := btrim(COALESCE(p_bruto, '')); v_txt text; v_marca text; v_max int; v_corte int;
BEGIN
  v_marca := CASE WHEN v_bruto ~* '\[SAIR\]' THEN 'SAIR' WHEN v_bruto ~* '\[RECUSOU\]' THEN 'RECUSOU' WHEN v_bruto ~* '\[HUMANO\]' THEN 'HUMANO'
                  WHEN v_bruto ~* '\[FECHOU\]' THEN 'FECHOU' WHEN v_bruto ~* '\[INTERESSE\]' THEN 'INTERESSE' ELSE '' END;
  v_txt := regexp_replace(v_bruto, '\[(SAIR|RECUSOU|HUMANO|FECHOU|INTERESSE)\]', '', 'gi');
  v_txt := regexp_replace(v_txt, '(https?://|www\.)(?!(www\.)?rxsync\.com\.br)[^[:space:]]+', '', 'gi');
  v_txt := btrim(regexp_replace(regexp_replace(v_txt, '[ \t]{2,}', ' ', 'g'), '\n{3,}', E'\n\n', 'g'));
  v_max := LEAST(COALESCE((camp #>> '{ia,tamanho_max}')::int, 350), (rx_prosp_travas()->>'resposta_max')::int);
  IF length(v_txt) > v_max THEN
    v_corte := length(substring(left(v_txt, v_max) from '^(.*[.!?])'));
    v_txt := CASE WHEN v_corte >= v_max / 2 THEN left(v_txt, v_corte) ELSE left(v_txt, v_max) END;
  END IF;
  RETURN jsonb_build_object('marca', v_marca, 'texto', v_txt,
    'barrada', CASE WHEN rx_prosp_diz_ser_pessoa(v_txt) THEN 'diz_ser_pessoa' WHEN rx_prosp_preco_fora(v_txt) THEN 'preco' END);
END $$;

-- Conferência dos textos livres do prompt (texto da campanha e prompt próprio do anúncio): nada de valor em reais (o preço
-- só vem das regras fixas) nem de link fora do rxsync.com.br. Devolve a mensagem de recusa ou ''.
CREATE OR REPLACE FUNCTION rx_prosp_prompt_conferir(p_rotulo text, p_texto text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN COALESCE(p_texto, '') = '' THEN ''
              WHEN length(p_texto) NOT BETWEEN 50 AND 8000 THEN p_rotulo || ': de 50 a 8.000 letras (ou vazio).'
              WHEN p_texto ~* '(R\$|\d\s*(reais|real)\M)' THEN p_rotulo || ': não escreva preço nem valor em reais (os preços oficiais entram nas regras fixas).'
              WHEN p_texto ~* '(https?://|www\.)(?!(www\.)?rxsync\.com\.br)' THEN p_rotulo || ': só links do rxsync.com.br.'
              ELSE '' END;
$$;

-- ============================================================ 4b) Ver prompt e Testar conversa (Central)

-- Pedidos do "Testar conversa" para o workflow 52: só o pedido montado aqui (sem lead, sem telefone). A linha sai quando o
-- 52 devolve o resultado (ou em 1 hora, pela rx_central_limpar).
CREATE TABLE IF NOT EXISTS prosp_simulacoes (
  id          bigserial   PRIMARY KEY,                 -- número do pedido (o único dado que vai do 04 ao 52)
  campanha_id text        NOT NULL,                    -- campanha testada
  anuncio_id  text        NOT NULL DEFAULT '',         -- anúncio testado (vazio = só a campanha)
  pedido      jsonb       NOT NULL,                    -- o pedido à OpenAI (rx_prosp_ia_pedido), com a conversa de teste
  sessao_id   bigint,                                  -- sessão da Central que pediu
  criado_em   timestamptz NOT NULL DEFAULT now()       -- quando foi pedido
);

-- Configuração da campanha e do anúncio para ver ou testar o prompt, com o rascunho da tela por cima (o que ainda não foi
-- salvo): {campanha, anuncio} ou NULL.
CREATE OR REPLACE FUNCTION rx_prosp_prompt_alvo(d jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE camp jsonb; an jsonb := '{}'; r jsonb := COALESCE(d->'rascunho', '{}');
BEGIN
  camp := rx_prosp_config('campanha', COALESCE(d->>'campanha_id', ''));
  IF camp IS NULL THEN RETURN NULL; END IF;
  IF COALESCE(d->>'anuncio_id', '') <> '' THEN
    an := rx_prosp_config('anuncio', d->>'anuncio_id');
    IF an IS NULL THEN RETURN NULL; END IF;
  END IF;
  IF jsonb_typeof(r->'ia') = 'object' THEN camp := jsonb_set(camp, '{ia}', COALESCE(camp->'ia', '{}') || (r->'ia')); END IF;
  IF r ? 'prompt_proprio' THEN an := an || jsonb_build_object('prompt_proprio', COALESCE(r->>'prompt_proprio', '')); END IF;
  RETURN jsonb_build_object('campanha', camp, 'anuncio', an);
END $$;

-- Ver prompt, o prompt que uma resposta usou e Testar conversa. Chaves: tela_prospeccao (ver) e editar_prospeccao (testar).
CREATE OR REPLACE FUNCTION rx_central_prosp_prompt(p_acao text, d jsonb, p_sessao bigint, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE alvo jsonb; camp jsonb; an jsonb; b jsonb; v_prompt text; v_hist jsonb := '[]'; m jsonb; n int := 0; v_id bigint; v_usadas int;
        v_contato text; ct jsonb := COALESCE(d->'contato', '{}');
BEGIN
  IF rx_central_cfg('tela_prospeccao') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_prospeccao', 'mensagem', 'A prospecção está desligada na Central.'));
  END IF;
  IF p_acao = 'prosp_prompt_texto' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'texto',
      (SELECT texto FROM prosp_prompts WHERE id = CASE WHEN COALESCE(d->>'prompt_id', '') ~ '^\d{1,12}$' THEN (d->>'prompt_id')::bigint END)));
  END IF;
  alvo := rx_prosp_prompt_alvo(d);
  IF alvo IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Campanha ou anúncio não encontrado.')); END IF;
  camp := alvo->'campanha'; an := alvo->'anuncio';
  b := rx_prosp_prompt_base(camp, an);
  IF p_acao = 'prosp_prompt_ver' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'editavel', b, 'montado', rx_prosp_prompt_montado(camp), 'fixas', ltrim(rx_prosp_regras_fixas(camp), E'\n'),
      'completo', rx_prosp_prompt(camp, an),
      'contato_modelo', rx_prosp_contato_texto('[negócio]', '[nicho]', '[cidade]', '[código do contato]'),
      'modelo', rx_prosp_modelo_ia(), 'max_tokens', 400, 'memoria', 20,
      'aviso', '"Nunca diga", "Escrita" e o tamanho, dentro das regras fixas, vêm dos campos da campanha; os preços, dos preços oficiais.'));
  END IF;
  -- prosp_simular: a conversa de teste fica só na página; aqui só passa para montar o pedido.
  IF rx_central_cfg('editar_prospeccao') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'editar_prospeccao', 'mensagem', 'As edições da prospecção estão desligadas.'));
  END IF;
  SELECT count(*) INTO v_usadas FROM central_registro WHERE evento = 'prosp_simulacao' AND quando > date_trunc('day', now() AT TIME ZONE 'America/Sao_Paulo') AT TIME ZONE 'America/Sao_Paulo';
  IF v_usadas >= 100 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Já foram 100 respostas de teste hoje. Tente amanhã.'));
  END IF;
  IF jsonb_typeof(d->'historico') <> 'array' OR jsonb_array_length(d->'historico') NOT BETWEEN 1 AND 30 THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A conversa de teste precisa ter de 1 a 30 mensagens.'));
  END IF;
  FOR m IN SELECT x FROM jsonb_array_elements(d->'historico') x LOOP
    IF COALESCE(m->>'role', '') NOT IN ('user', 'assistant') OR length(COALESCE(m->>'content', '')) NOT BETWEEN 1 AND 600 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Cada mensagem de teste tem de 1 a 600 letras.'));
    END IF;
    IF m->>'role' = 'user' THEN n := n + 1; END IF;
    v_hist := v_hist || jsonb_build_array(jsonb_build_object('role', m->>'role', 'content', m->>'content'));
  END LOOP;
  IF n > 15 OR (d->'historico'->-1->>'role') <> 'user' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'No máximo 15 mensagens do contato, e a última precisa ser dele.'));
  END IF;
  v_prompt := rx_prosp_prompt(camp, an);
  v_contato := rx_prosp_contato_texto(left(btrim(COALESCE(NULLIF(ct->>'nome', ''), 'Clínica Exemplo')), 80), left(btrim(COALESCE(ct->>'nicho', '')), 60),
                                      left(btrim(COALESCE(ct->>'cidade', '')), 60), 'PX-TESTE');
  INSERT INTO prosp_simulacoes (campanha_id, anuncio_id, pedido, sessao_id)
  VALUES (d->>'campanha_id', COALESCE(d->>'anuncio_id', ''), rx_prosp_ia_pedido(v_prompt, v_contato, v_hist), p_sessao) RETURNING id INTO v_id;
  PERFORM rx_central_registrar('prosp_simulacao', jsonb_build_object('campanha', d->>'campanha_id', 'anuncio', COALESCE(d->>'anuncio_id', ''), 'origem', b->>'origem'), p_ip, p_nav, p_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'origem', b->>'origem'), 'pedido_simulacao', v_id);
END $$;

-- Workflow 52 (sub-workflow da Central): pega o pedido do "Testar conversa".
CREATE OR REPLACE FUNCTION rx_prosp_simulacao_pegar(p_id bigint) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT pedido FROM prosp_simulacoes WHERE id = p_id AND criado_em > now() - interval '5 minutes';
$$;

-- Workflow 52: resultado da OpenAI no "Testar conversa", com a mesma limpeza da resposta de verdade. Apaga o pedido.
-- Devolve {ok, texto, marca, barrada, tokens_entrada, tokens_saida} ou {ok: false, mensagem}.
CREATE OR REPLACE FUNCTION rx_prosp_simulacao_resultado(p_id bigint, p_resposta jsonb, p_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE s prosp_simulacoes; camp jsonb; lim jsonb;
BEGIN
  DELETE FROM prosp_simulacoes WHERE id = p_id RETURNING * INTO s;
  IF s.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'O pedido de teste venceu. Tente de novo.'); END IF;
  IF COALESCE(p_erro, '') <> '' OR btrim(COALESCE(p_resposta #>> '{choices,0,message,content}', '')) = '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'A IA não respondeu. Tente de novo em instantes.');
  END IF;
  camp := rx_prosp_config('campanha', s.campanha_id);
  lim := rx_prosp_ia_limpar(p_resposta #>> '{choices,0,message,content}', camp);
  RETURN jsonb_build_object('ok', true, 'texto', lim->>'texto', 'marca', lim->>'marca', 'barrada', lim->'barrada',
    'tokens_entrada', (p_resposta #>> '{usage,prompt_tokens}')::int, 'tokens_saida', (p_resposta #>> '{usage,completion_tokens}')::int);
END $$;

-- Prompt da IA (antes no sql/034, numa função só). sql/041: base + regras fixas; mesmo texto para quem não mexeu.
CREATE OR REPLACE FUNCTION rx_prosp_prompt(camp jsonb, an jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  -- sql/041 (DEC-096): o mesmo texto de antes, em partes; a parte editável pode ser o texto inteiro da campanha.
  SELECT (rx_prosp_prompt_base(camp, an)->>'texto') || rx_prosp_regras_fixas(camp);
$$;

-- Prepara a chamada à OpenAI de um lead (cópia do sql/032). sql/041: o pedido pelas funções comuns.
CREATE OR REPLACE FUNCTION rx_prosp_ia_preparar(p_lead text, p_msg bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE l prosp_leads; camp jsonb; an jsonb; v_prompt text; v_pid bigint; v_hora int; agora timestamptz := rx_prosp_agora(); v_hist jsonb; n prosp_numeros;
BEGIN
  SELECT * INTO l FROM prosp_leads WHERE id = p_lead FOR UPDATE;
  IF l.id IS NULL OR l.ia_pendente_desde IS NULL OR l.situacao NOT IN ('respondeu', 'positivo') OR l.assumido_em IS NOT NULL OR rx_central_cfg('prosp_ia') <> 'SIM' THEN
    RETURN jsonb_build_object('pedido', NULL);
  END IF;
  IF EXISTS (SELECT 1 FROM prosp_mensagens WHERE lead_id = l.id AND direcao = 'entrou' AND id > COALESCE(p_msg, 0)) THEN RETURN jsonb_build_object('pedido', NULL, 'motivo', 'mais_nova'); END IF;
  IF l.ia_trabalhando_desde > agora - interval '3 minutes' THEN RETURN jsonb_build_object('pedido', NULL, 'motivo', 'andamento'); END IF;
  camp := rx_prosp_config('campanha', l.campanha_id);
  v_hora := extract(hour FROM agora AT TIME ZONE 'America/Sao_Paulo');
  IF v_hora < GREATEST((camp #>> '{ia,hora_inicio}')::int, (rx_prosp_travas()->>'ia_hora_inicio_min')::int)
     OR v_hora >= LEAST((camp #>> '{ia,hora_fim}')::int, (rx_prosp_travas()->>'ia_hora_fim_max')::int) THEN
    RETURN jsonb_build_object('pedido', NULL, 'motivo', 'fora_do_horario');
  END IF;
  SELECT * INTO n FROM prosp_numeros WHERE id = l.numero_id;
  IF n.situacao IS DISTINCT FROM 'conectado' THEN RETURN jsonb_build_object('pedido', NULL, 'motivo', 'numero'); END IF;
  an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
  v_prompt := rx_prosp_prompt(camp, an);
  INSERT INTO prosp_prompts (sha, texto) VALUES (rx_central_sha(v_prompt), v_prompt) ON CONFLICT (sha) DO NOTHING;
  SELECT id INTO v_pid FROM prosp_prompts WHERE sha = rx_central_sha(v_prompt);
  -- Memória: as últimas 20 mensagens da conversa (do banco; nada fica no n8n).
  SELECT COALESCE(jsonb_agg(jsonb_build_object('role', CASE WHEN direcao = 'entrou' THEN 'user' ELSE 'assistant' END, 'content', texto) ORDER BY id), '[]')
    INTO v_hist FROM (SELECT id, direcao, texto FROM prosp_mensagens WHERE lead_id = l.id AND texto IS NOT NULL AND situacao IN ('enviada', 'recebida', 'pendente')
                        AND autor <> 'sistema' ORDER BY id DESC LIMIT 20) x;
  UPDATE prosp_leads SET ia_trabalhando_desde = agora, ia_pendente_desde = NULL WHERE id = l.id;
  -- sql/041 (DEC-096): o pedido sai das funções comuns com o "Testar conversa" (o mesmo pedido de antes).
  RETURN jsonb_build_object('lead_id', l.id, 'prompt_id', v_pid,
    'pedido', rx_prosp_ia_pedido(v_prompt, rx_prosp_contato_texto(l.nome, l.nicho, l.cidade, l.id), v_hist));
END $$;

-- Resposta da OpenAI (cópia do sql/034). sql/041: limpeza comum e a trava de preço.
CREATE OR REPLACE FUNCTION rx_prosp_ia_resultado(p_lead text, p_prompt bigint, p_resposta jsonb, p_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  l prosp_leads; camp jsonb; an jsonb; v_txt text; v_bruto text; v_in int; v_out int; v_marca text := ''; v_env jsonb; agora timestamptz := rx_prosp_agora();
  lim jsonb;
BEGIN
  SELECT * INTO l FROM prosp_leads WHERE id = p_lead FOR UPDATE;
  IF l.id IS NULL THEN RETURN jsonb_build_object('envio', NULL); END IF;
  camp := rx_prosp_config('campanha', l.campanha_id);
  an := (SELECT config FROM prosp_versoes WHERE tipo = 'anuncio' AND objeto_id = l.anuncio_id AND versao = l.anuncio_versao);
  v_bruto := btrim(COALESCE(p_resposta #>> '{choices,0,message,content}', ''));
  v_in := (p_resposta #>> '{usage,prompt_tokens}')::int; v_out := (p_resposta #>> '{usage,completion_tokens}')::int;
  IF COALESCE(p_erro, '') <> '' OR v_bruto = '' THEN
    UPDATE prosp_leads SET ia_trabalhando_desde = NULL, ia_falhas = ia_falhas + 1,
      ia_pendente_desde = CASE WHEN ia_falhas + 1 < 3 THEN agora END,
      situacao = CASE WHEN ia_falhas + 1 >= 3 THEN 'com_voce' ELSE situacao END WHERE id = l.id RETURNING * INTO l;
    IF l.situacao = 'com_voce' THEN PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '⚠️ Prospecção: a IA falhou 3 vezes; a conversa passou para você.'); END IF;
    RETURN jsonb_build_object('envio', NULL);
  END IF;
  -- sql/041 (DEC-096): a limpeza (marcas, links de fora, tamanho) é a mesma do "Testar conversa" (rx_prosp_ia_limpar).
  lim := rx_prosp_ia_limpar(v_bruto, camp);
  v_marca := lim->>'marca'; v_txt := lim->>'texto';
  UPDATE prosp_leads SET ia_trabalhando_desde = NULL, ia_falhas = 0, ia_mensagens = ia_mensagens + 1 WHERE id = l.id RETURNING * INTO l;
  IF v_marca = 'SAIR' THEN
    l := rx_prosp_sair(l.id, 'pediu_na_conversa');
    PERFORM rx_prosp_avisar_lead(l, 'saiu', '🚫 Prospecção: pediu para sair (não contatar, para sempre).');
    RETURN jsonb_build_object('marca', v_marca, 'envio', rx_prosp_reservar(l, 'sistema', COALESCE(NULLIF(btrim(an->>'texto_confirmacao'), ''), 'Pronto, não vou mais escrever para este número.'), NULL, NULL, NULL));
  ELSIF v_marca = 'RECUSOU' THEN
    UPDATE prosp_leads SET situacao = 'recusou', recusou_em = COALESCE(recusou_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'recusou', '👋 Prospecção: recusou.');
  ELSIF v_marca = 'HUMANO' THEN
    UPDATE prosp_leads SET situacao = 'com_voce', pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: pediu uma pessoa; a conversa passou para você.');
  ELSIF v_marca = 'FECHOU' THEN
    UPDATE prosp_leads SET situacao = 'positivo', positiva_em = COALESCE(positiva_em, agora), pediu_link_em = COALESCE(pediu_link_em, agora) WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'fechou', '🎯 Prospecção: quer contratar (recebeu o link).');
  ELSIF v_marca = 'INTERESSE' AND l.positiva_em IS NULL THEN
    UPDATE prosp_leads SET situacao = 'positivo', positiva_em = agora WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'interessado', '✨ Prospecção: mostrou interesse.');
  END IF;
  -- Chegou ao limite de mensagens da IA: esta é a última; a conversa passa para o Jean.
  IF l.situacao IN ('respondeu', 'positivo') AND l.ia_mensagens >= LEAST((camp #>> '{ia,max_mensagens}')::int, (rx_prosp_travas()->>'ia_mensagens_max')::int) THEN
    UPDATE prosp_leads SET situacao = 'com_voce' WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🙋 Prospecção: a IA chegou ao limite de mensagens; a conversa passou para você.');
  END IF;
  -- Política v10 (seção 3.1): a resposta que diz (ou dá a entender) que é uma pessoa não sai; a conversa passa para o Jean (sql/034).
  IF rx_prosp_diz_ser_pessoa(v_txt) THEN
    UPDATE prosp_leads SET situacao = CASE WHEN situacao IN ('respondeu', 'positivo') THEN 'com_voce' ELSE situacao END, ia_pendente_desde = NULL WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🛑 Prospecção: a resposta da IA dizia ser uma pessoa e não foi enviada; a conversa passou para você.');
    RETURN jsonb_build_object('marca', v_marca, 'envio', NULL, 'barrada', 'diz_ser_pessoa');
  END IF;
  -- sql/041 (DEC-096): resposta com valor em reais fora dos preços oficiais não sai; a conversa passa para o Jean.
  IF rx_prosp_preco_fora(v_txt) THEN
    UPDATE prosp_leads SET situacao = CASE WHEN situacao IN ('respondeu', 'positivo') THEN 'com_voce' ELSE situacao END, ia_pendente_desde = NULL WHERE id = l.id RETURNING * INTO l;
    PERFORM rx_prosp_avisar_lead(l, 'pediu_voce', '🛑 Prospecção: a resposta da IA citava um preço fora dos oficiais e não foi enviada; a conversa passou para você.');
    RETURN jsonb_build_object('marca', v_marca, 'envio', NULL, 'barrada', 'preco');
  END IF;
  v_env := rx_prosp_reservar(l, 'ia', v_txt, p_prompt, v_in, v_out);
  RETURN jsonb_build_object('marca', v_marca, 'envio', v_env);
END $$;

-- Confere cada configuração (cópia do sql/036). sql/041: o texto do prompt da campanha e as regras dos textos livres.
CREATE OR REPLACE FUNCTION rx_prosp_validar(p_tipo text, p_cfg jsonb, p_campanha jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  t jsonb := rx_prosp_travas(); c jsonb; e text[] := '{}'; v numeric; v2 numeric; j jsonb; i int; s text; ia jsonb;
  b jsonb; q jsonb; en jsonb; fq jsonb; ex jsonb; f jsonb; marca text; pb prosp_publicos; v_pbs jsonb;
BEGIN
  IF p_tipo NOT IN ('campanha', 'conjunto', 'anuncio', 'publico') THEN RETURN jsonb_build_object('erros', jsonb_build_array('tipo inválido'), 'config', '{}'::jsonb); END IF;
  c := rx_prosp_juntar(rx_prosp_padrao(p_tipo), CASE WHEN jsonb_typeof(p_cfg) = 'object' THEN p_cfg ELSE '{}'::jsonb END);

  IF p_tipo = 'campanha' THEN
    marca := btrim(COALESCE(c->>'marca', ''));
    IF length(marca) NOT BETWEEN 1 AND 40 THEN e := array_append(e, 'Marca: de 1 a 40 letras.'); END IF;
    IF length(btrim(COALESCE(c->>'produto', ''))) NOT BETWEEN 20 AND 1500 THEN e := array_append(e, 'Produto: de 20 a 1.500 letras (é o que a IA conta).'); END IF;
    IF COALESCE(c->>'objetivo', '') NOT IN ('resposta', 'positiva', 'cadastro', 'pagamento') THEN e := array_append(e, 'Objetivo: resposta, positiva, cadastro ou pagamento.'); END IF;
    IF COALESCE(c->>'link_agenda', '') <> '' AND c->>'link_agenda' !~ '^https://[^[:space:]]{4,300}$' THEN e := array_append(e, 'Link da agenda: começa com https://.'); END IF;
    v := rx_prosp_num(c->'orcamento_msgs_dia'); IF v IS NULL OR v NOT BETWEEN 1 AND 400 THEN e := array_append(e, 'Mensagens por dia: de 1 a 400 (o teto de cada número vale por cima).'); END IF;
    v := rx_prosp_num(c->'creditos_mes'); IF v IS NULL OR v NOT BETWEEN 0 AND 5000 THEN e := array_append(e, 'Créditos do SerpAPI no mês: de 0 a 5.000.'); END IF;
    v := rx_prosp_num(c->'limite_total'); IF v IS NULL OR v NOT BETWEEN 0 AND 100000 THEN e := array_append(e, 'Limite total de mensagens: de 0 a 100.000.'); END IF;
    v := rx_prosp_num(c->'atribuicao_dias'); IF v IS NULL OR v NOT BETWEEN 1 AND 90 THEN e := array_append(e, 'Janela de atribuição: de 1 a 90 dias.'); END IF;
    IF COALESCE(c->>'inicio', '') <> '' AND c->>'inicio' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Início: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'fim', '') <> '' AND c->>'fim' !~ '^\d{4}-\d{2}-\d{2}$' THEN e := array_append(e, 'Fim: data (aaaa-mm-dd).'); END IF;
    IF COALESCE(c->>'inicio', '') ~ '^\d{4}-\d{2}-\d{2}$' AND COALESCE(c->>'fim', '') ~ '^\d{4}-\d{2}-\d{2}$' AND (c->>'fim')::date < (c->>'inicio')::date THEN e := array_append(e, 'O fim vem antes do início.'); END IF;
    ia := c->'ia';
    v := rx_prosp_num(ia->'tamanho_max'); IF v IS NULL OR v < 50 OR v > (t->>'resposta_max')::int THEN e := array_append(e, ('IA: tamanho máximo de 50 a ' || (t->>'resposta_max') || ' letras.')); END IF;
    v := rx_prosp_num(ia->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'ia_mensagens_max')::int THEN e := array_append(e, ('IA: de 1 a ' || (t->>'ia_mensagens_max') || ' mensagens antes de passar para você.')); END IF;
    v := rx_prosp_num(ia->'hora_inicio'); v2 := rx_prosp_num(ia->'hora_fim');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'ia_hora_inicio_min')::int OR v2 > (t->>'ia_hora_fim_max')::int OR v >= v2 THEN
      e := array_append(e, ('IA: horário entre ' || (t->>'ia_hora_inicio_min') || 'h e ' || (t->>'ia_hora_fim_max') || 'h (nunca de madrugada).'));
    END IF;
    -- sql/041 (DEC-096): o texto inteiro do prompt da campanha (vazio = o texto montado pelos campos).
    s := rx_prosp_prompt_conferir('Texto do prompt da campanha', ia->>'prompt_texto');
    IF s <> '' THEN e := array_append(e, s); END IF;
    ia := ia || jsonb_build_object('prompt_texto', COALESCE(ia->>'prompt_texto', ''),
      'palavras_saida', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'palavras_saida_fixas') || rx_prosp_lista(ia->'palavras_saida', 40, 40)) w),
      'nunca_dizer', (SELECT jsonb_agg(DISTINCT w) FROM jsonb_array_elements_text((t->'nunca_dizer_fixo') || rx_prosp_lista(ia->'nunca_dizer', 30, 200)) w),
      'objecoes', rx_prosp_lista(ia->'objecoes', 15, 400), 'regras_escrita', rx_prosp_lista(ia->'regras_escrita', 20, 200),
      'ligada', COALESCE((ia->>'ligada')::boolean, true));
    c := c || jsonb_build_object('ia', ia, 'marca', marca, 'produto', left(btrim(COALESCE(c->>'produto', '')), 1500));

  ELSIF p_tipo = 'publico' THEN   -- sql/036: a busca, os filtros e a qualificação que ficavam no conjunto
    b := c->'busca';
    b := b || jsonb_build_object('termos', rx_prosp_lista(b->'termos', 10, 60), 'lugares', rx_prosp_lista(b->'lugares', 20, 80),
      'categorias_aceitas', rx_prosp_lista(b->'categorias_aceitas', 30, 80), 'categorias_excluidas', rx_prosp_lista(b->'categorias_excluidas', 30, 80),
      'palavras_excluem', rx_prosp_lista(b->'palavras_excluem', 50, 60));
    IF jsonb_array_length(b->'termos') = 0 THEN e := array_append(e, 'Busca: pelo menos um termo.'); END IF;
    IF jsonb_array_length(b->'lugares') = 0 AND COALESCE(b->>'coordenadas', '') = '' THEN e := array_append(e, 'Busca: pelo menos uma cidade ou bairro (ou coordenadas).'); END IF;
    IF COALESCE(b->>'coordenadas', '') <> '' AND b->>'coordenadas' !~ '^-?\d{1,2}\.\d+,-?\d{1,3}\.\d+$' THEN e := array_append(e, 'Busca: coordenadas no formato -25.43,-49.27.'); END IF;
    v := rx_prosp_num(b->'zoom'); IF v IS NULL OR v NOT BETWEEN 10 AND 18 THEN e := array_append(e, 'Busca: zoom de 10 (cidade) a 18 (quarteirão).'); END IF;
    v := rx_prosp_num(b->'paginas'); IF v IS NULL OR v < 1 OR v > (t->>'paginas_max')::int THEN e := array_append(e, ('Busca: de 1 a ' || (t->>'paginas_max') || ' páginas.')); END IF;
    v := rx_prosp_num(b->'nota_min'); v2 := rx_prosp_num(b->'nota_max');
    IF v IS NULL OR v2 IS NULL OR v < 0 OR v2 > 5 OR v > v2 THEN e := array_append(e, 'Busca: nota mínima e máxima entre 0 e 5.'); END IF;
    IF COALESCE(b->>'sem_nota', '') NOT IN ('aceitar', 'descartar') THEN e := array_append(e, 'Busca: sem nota = aceitar ou descartar.'); END IF;
    v := rx_prosp_num(b->'avaliacoes_min'); IF v IS NULL OR v < 0 OR v > 10000 THEN e := array_append(e, 'Busca: avaliações mínimas de 0 a 10.000.'); END IF;
    IF COALESCE(b->>'tem_site', '') NOT IN ('sim', 'nao', 'tanto_faz') THEN e := array_append(e, 'Busca: tem site = sim, não ou tanto faz.'); END IF;
    IF COALESCE(b #>> '{repetir,tipo}', '') NOT IN ('uma_vez', 'semanal') THEN e := array_append(e, 'Busca: repetir = uma vez ou toda semana.'); END IF;
    v := rx_prosp_num(b->'creditos_busca'); IF v IS NULL OR v NOT BETWEEN 1 AND 60 THEN e := array_append(e, 'Busca: de 1 a 60 créditos por busca.'); END IF;
    v := rx_prosp_num(b->'nao_repetir_dias'); IF v IS NULL OR v < 7 THEN e := array_append(e, 'Busca: não repetir o mesmo termo e lugar antes de 7 dias.'); END IF;
    q := c->'qualificacao';
    SELECT sum(rx_prosp_num(value)) INTO v FROM jsonb_each(q->'pesos');
    IF v IS DISTINCT FROM 100 THEN e := array_append(e, 'Qualificação: os pesos da pontuação somam 100.'); END IF;
    v := rx_prosp_num(q->'pontos_min'); IF v IS NULL OR v NOT BETWEEN 0 AND 100 THEN e := array_append(e, 'Qualificação: pontuação mínima de 0 a 100.'); END IF;
    IF COALESCE(q->>'revisar_numero', '') NOT IN ('whatsapp', 'manual', 'descartar') THEN e := array_append(e, 'Qualificação: número "revisar" = conferir no WhatsApp, deixar tirado ou descartar.'); END IF;
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'rede_min_enderecos'); IF v IS NULL OR v NOT BETWEEN 2 AND 50 THEN e := array_append(e, 'Exclusões: rede = o mesmo nome em 2 a 50 endereços.'); END IF;
    ex := ex || jsonb_build_object('redes_palavras', rx_prosp_lista(ex->'redes_palavras', 50, 60), 'concorrentes', rx_prosp_lista(ex->'concorrentes', 100, 120));
    IF NOT (COALESCE(c->>'fuso', '') = ANY (rx_prosp_fusos())) THEN e := array_append(e, 'Fuso do Brasil (o público só junta cidades de um fuso).'); END IF;
    v := rx_prosp_num(c->'creditos_mes'); IF v IS NULL OR v NOT BETWEEN 0 AND 5000 THEN e := array_append(e, 'Créditos do SerpAPI no mês (este público): de 0 a 5.000.'); END IF;
    IF COALESCE(c->>'novos_entram', '') NOT IN ('selecionados', 'tirados') THEN e := array_append(e, 'Contatos novos entram selecionados ou tirados.'); END IF;
    c := c || jsonb_build_object('busca', b, 'exclusoes', ex);

  ELSIF p_tipo = 'conjunto' THEN
    ex := c->'exclusoes';
    v := rx_prosp_num(ex->'outra_campanha_dias'); IF v IS NULL OR v < (t->>'outra_campanha_dias_min')::int THEN e := array_append(e, ('Exclusões: abordado por outra campanha há pelo menos ' || (t->>'outra_campanha_dias_min') || ' dias.')); END IF;
    en := c->'entrega';
    IF jsonb_typeof(en->'dias') <> 'array' OR jsonb_array_length(en->'dias') = 0
       OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(en->'dias') d WHERE NOT (t->'dias') ? d) THEN
      e := array_append(e, 'Entrega: só dias úteis (seg a sex).');
    END IF;
    IF jsonb_typeof(en->'janelas') <> 'array' OR jsonb_array_length(en->'janelas') = 0 THEN e := array_append(e, 'Entrega: pelo menos uma janela de horário.');
    ELSE
      FOR j IN SELECT value FROM jsonb_array_elements(en->'janelas') LOOP
        IF jsonb_typeof(j) <> 'array' OR (j->>0) !~ '^\d{2}:\d{2}$' OR (j->>1) !~ '^\d{2}:\d{2}$' OR (j->>0) >= (j->>1)
           OR (j->>0) < lpad((t->>'janela_inicio'), 2, '0') || ':00' OR (j->>1) > lpad((t->>'janela_fim'), 2, '0') || ':00' THEN
          e := array_append(e, ('Entrega: janelas dentro de ' || (t->>'janela_inicio') || 'h–' || (t->>'janela_fim') || 'h, no formato 09:00–11:30.')); EXIT;
        END IF;
      END LOOP;
    END IF;
    IF NOT (COALESCE(en->>'fuso', '') = ANY (rx_prosp_fusos())) THEN e := array_append(e, 'Entrega: fuso do Brasil.'); END IF;
    v := rx_prosp_num(en->'lote'); IF v IS NULL OR v < 1 OR v > (t->>'lote_max')::int THEN e := array_append(e, ('Entrega: lote de 1 a ' || (t->>'lote_max') || '.')); END IF;
    v := rx_prosp_num(en->'pausa_min_s'); v2 := rx_prosp_num(en->'pausa_max_s');
    IF v IS NULL OR v2 IS NULL OR v < (t->>'pausa_min_s')::int OR v2 < v OR v2 > 3600 THEN e := array_append(e, ('Entrega: pausa sorteada de ' || (t->>'pausa_min_s') || ' s a 1 hora.')); END IF;
    v := rx_prosp_num(en->'teto_dia'); IF v IS NULL OR v < 1 OR v > (t->>'teto_numero_dia')::int THEN e := array_append(e, ('Entrega: teto do conjunto de 1 a ' || (t->>'teto_numero_dia') || ' (o do número vale por cima).')); END IF;
    IF COALESCE(en->>'ordem', '') NOT IN ('pontuacao', 'sorteio') THEN e := array_append(e, 'Entrega: ordem = pontuação ou sorteio.'); END IF;
    v := rx_prosp_num(en->'tentativas'); IF v IS NULL OR v < 0 OR v > (t->>'tentativas_max')::int THEN e := array_append(e, ('Entrega: de 0 a ' || (t->>'tentativas_max') || ' tentativas.')); END IF;
    fq := c->'frequencia';
    v := rx_prosp_num(fq->'max_mensagens'); IF v IS NULL OR v < 1 OR v > (t->>'frequencia_max')::int THEN e := array_append(e, ('Frequência: de 1 a ' || (t->>'frequencia_max') || ' mensagens por lead.')); END IF;
    v := rx_prosp_num(fq->'intervalo_dias_uteis'); IF v IS NULL OR v < (t->>'intervalo_lead_dias_uteis')::int THEN e := array_append(e, ('Frequência: pelo menos ' || (t->>'intervalo_lead_dias_uteis') || ' dias úteis entre mensagens ao mesmo lead.')); END IF;
    v := rx_prosp_num(c->'aprendizado_min'); IF v IS NULL OR v NOT BETWEEN 30 AND 2000 THEN e := array_append(e, 'Fase de aprendizado: de 30 a 2.000 envios por anúncio.'); END IF;
    -- sql/036: os públicos (até 10), cada um existente, ativo e do fuso da entrega (DEC-088, opção A do fuso).
    v_pbs := (SELECT COALESCE(jsonb_agg(DISTINCT x), '[]') FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(c->'publicos') = 'array' THEN c->'publicos' ELSE '[]' END) x WHERE btrim(x) <> '');
    IF jsonb_array_length(v_pbs) > 10 THEN e := array_append(e, 'Públicos: no máximo 10 por conjunto.'); END IF;
    FOR s IN SELECT jsonb_array_elements_text(v_pbs) LOOP
      SELECT * INTO pb FROM prosp_publicos WHERE id = s;
      IF pb.id IS NULL THEN e := array_append(e, ('Público ' || s || ' não existe.')); CONTINUE; END IF;
      IF pb.situacao <> 'ativo' THEN e := array_append(e, ('O público ' || s || ' está arquivado.')); END IF;
      IF rx_prosp_fuso_grupo(rx_prosp_config('publico', s)->>'fuso') <> rx_prosp_fuso_grupo(en->>'fuso') THEN
        e := array_append(e, ('O público ' || s || ' é de outro fuso: o conjunto só usa públicos do fuso da entrega.'));
      END IF;
    END LOOP;
    c := c || jsonb_build_object('publicos', v_pbs, 'exclusoes', jsonb_build_object('outra_campanha_dias', ex->'outra_campanha_dias'));

  ELSE -- anúncio (revisão automática)
    v := rx_prosp_num(c->'tamanho_max'); IF v IS NULL OR v < 100 OR v > (t->>'mensagem_max')::int THEN e := array_append(e, ('Tamanho máximo de 100 a ' || (t->>'mensagem_max') || ' letras.')); v := (t->>'mensagem_max')::int; END IF;
    IF btrim(COALESCE(c->>'texto_saida', '')) !~ '\mSAIR\M' THEN e := array_append(e, 'O texto de saída precisa ter a palavra SAIR (não dá para tirar).'); END IF;
    IF length(btrim(COALESCE(c->>'texto_confirmacao', ''))) NOT BETWEEN 10 AND 300 THEN e := array_append(e, 'Confirmação do descadastro: de 10 a 300 letras.'); END IF;
    s := rx_prosp_revisar_texto(c->>'abordagem', c->>'texto_saida', v::int, c->'palavras_proibidas');
    IF s <> '' THEN e := array_append(e, ('Abordagem recusada: ' || s || '.')); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ 'assistente virtual' THEN e := array_append(e, 'Abordagem recusada: precisa dizer que é a assistente virtual.'); END IF;
    IF lower(COALESCE(c->>'abordagem', '')) !~ '(google|maps)' THEN e := array_append(e, 'Abordagem recusada: precisa dizer de onde veio o contato (ex.: "vi no Google Maps").'); END IF;
    marca := btrim(COALESCE(p_campanha->>'marca', ''));
    IF COALESCE(c->>'abordagem', '') !~ '\{marca\}' AND (marca = '' OR position(lower(marca) IN lower(COALESCE(c->>'abordagem', ''))) = 0) THEN
      e := array_append(e, 'Abordagem recusada: precisa ter a marca ({marca} ou o nome dela).');
    END IF;
    IF jsonb_typeof(c->'followups') <> 'array' OR jsonb_array_length(c->'followups') > (t->>'followups_max')::int THEN
      e := array_append(e, ('No máximo ' || (t->>'followups_max') || ' follow-ups.'));
    ELSE
      i := 0;
      FOR f IN SELECT value FROM jsonb_array_elements(c->'followups') LOOP
        i := i + 1;
        v2 := rx_prosp_num(f->'dias_uteis');
        IF v2 IS NULL OR v2 < (t->>'intervalo_lead_dias_uteis')::int OR v2 > 30 THEN e := array_append(e, ('Follow-up ' || i || ': de ' || (t->>'intervalo_lead_dias_uteis') || ' a 30 dias úteis.')); END IF;
        s := rx_prosp_revisar_texto(f->>'texto', c->>'texto_saida', v::int, c->'palavras_proibidas');
        IF s <> '' THEN e := array_append(e, ('Follow-up ' || i || ' recusado: ' || s || '.')); END IF;
      END LOOP;
    END IF;
    IF COALESCE(c->>'prompt_proprio', '') <> '' AND length(c->>'prompt_proprio') NOT BETWEEN 50 AND 8000 THEN e := array_append(e, 'Prompt próprio: de 50 a 8.000 letras (ou vazio para usar o da campanha).'); END IF;
    -- sql/041 (DEC-096): sem valor em reais e sem link de fora, como o texto da campanha.
    s := rx_prosp_prompt_conferir('Prompt próprio', c->>'prompt_proprio');
    IF s <> '' AND length(COALESCE(c->>'prompt_proprio', '')) BETWEEN 50 AND 8000 THEN e := array_append(e, s); END IF;
    c := c || jsonb_build_object('palavras_proibidas', rx_prosp_lista(c->'palavras_proibidas', 50, 60));
  END IF;
  RETURN jsonb_build_object('erros', to_jsonb(e), 'config', c);
END $$;

-- ============================================================ a função que o workflow 04 chama

-- rx_central (cópia do sql/036). sql/041: Face ID (estado, retomar_desafio, retomar, aparelho_desafio, aparelho_ativar,
-- aparelho_esquecer), senha de novo no nível 3 (senha_reconfirmar), "Sair de todos" e senha nova desativam os
-- aparelhos, e as ações do prompt (prosp_prompt_ver, prosp_prompt_texto, prosp_simular).
CREATE OR REPLACE FUNCTION rx_central(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); a central_acesso; v_sessao bigint; v_tela text; r jsonb; s jsonb; k central_config;
  v_nav text := rx_central_nav(p_nav); v_ip text := left(COALESCE(p_ip, ''), 80); v_primeira boolean; v_nivel int;
  f jsonb := COALESCE(p_dados -> '_face_id', '{}'); v_tg text; v_rp jsonb := rx_central_faceid_rp();   -- sql/041
BEGIN
  SELECT * INTO a FROM central_acesso WHERE id = 1;

  -- ---------- sem sessão
  IF p_acao = 'estado' THEN
    -- sql/041 (DEC-095): o 04 diz se o crypto está liberado (_crypto); sem ele, nada de Face ID e um aviso por dia.
    v_tg := CASE WHEN COALESCE((d->>'_crypto')::boolean, false) THEN '' ELSE rx_central_faceid_falta() END;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'tem_senha', a.senha_hash IS NOT NULL,
      'face_id', COALESCE((d->>'_crypto')::boolean, false) AND a.senha_hash IS NOT NULL), 'telegram', v_tg);

  -- sql/041 (DEC-095): entrar pelo Face ID. Primeiro o desafio (2 minutos); depois a assinatura, conferida no 04.
  ELSIF p_acao = 'retomar_desafio' THEN
    r := rx_central_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    -- Sem sessão, qualquer um pede: no máximo 30 desafios por minuto (o desafio sozinho não abre nada).
    IF (SELECT count(*) FROM central_desafios WHERE finalidade = 'retomar' AND criado_em > now() - interval '1 minute') >= 30 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Muitos pedidos de Face ID agora. Espere um minuto.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_faceid_desafio('retomar', NULL), 'rp_id', v_rp->>'rp_id'));
  ELSIF p_acao = 'retomar' THEN
    RETURN rx_central_retomar(d, v_ip, v_nav);

  ELSIF p_acao = 'entrar_codigo' THEN
    r := rx_central_codigo_conferir('entrar', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    s := rx_central_abrir_sessao('telegram', v_ip, v_nav);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');

  ELSIF p_acao = 'senha_nova' THEN
    -- A senha é conferida antes do código: senha curta não gasta tentativa.
    IF length(COALESCE(d->>'senha', '')) < 12 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'A senha precisa ter pelo menos 12 caracteres.'));
    END IF;
    r := rx_central_codigo_conferir('senha', d->>'desafio', d->>'codigo', v_ip, v_nav);
    IF r IS NOT NULL THEN RETURN r; END IF;
    v_primeira := a.senha_hash IS NULL;
    UPDATE central_acesso SET senha_hash = crypt(d->>'senha', gen_salt('bf', 12)), senha_trocada_em = now(), atualizado_em = now() WHERE id = 1;
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'senha_nova' WHERE encerrada_em IS NULL;
    UPDATE central_desafios SET usado_em = now() WHERE usado_em IS NULL;   -- códigos de entrada pendentes também caem
    PERFORM rx_central_aparelhos_desativar('senha_nova');   -- sql/041: os aparelhos com Face ID também saem
    PERFORM rx_central_registrar(CASE WHEN v_primeira THEN 'senha_criada' ELSE 'senha_trocada' END, '{}', v_ip, v_nav, NULL);
    s := rx_central_abrir_sessao('senha_nova', v_ip, v_nav,
      CASE WHEN v_primeira THEN 'Senha da Central criada.' ELSE 'Senha da Central trocada; todas as outras sessões foram encerradas.' END);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sessao', s->>'sessao'), 'telegram', s->>'telegram');
  END IF;

  -- ---------- com sessão
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;

  IF p_acao = 'sair' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair' WHERE id = v_sessao;
    PERFORM rx_central_registrar('saida', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true));
  ELSIF p_acao = 'sair_todos' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'sair_todos' WHERE encerrada_em IS NULL;
    PERFORM rx_central_aparelhos_desativar('sair_todos');   -- sql/041: os aparelhos com Face ID também saem
    PERFORM rx_central_registrar('saida_todos', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'sair', true),
      'telegram', '🚪 Central RXSync: "Sair de todos os aparelhos" usado em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'encerrar_sessao' THEN
    UPDATE central_sessoes SET encerrada_em = now(), motivo_fim = 'encerrada'
     WHERE id = NULLIF(d->>'id', '')::bigint AND id <> v_sessao AND encerrada_em IS NULL;
    PERFORM rx_central_registrar('sessao_encerrada', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));
  -- sql/041 (DEC-095): ativar o Face ID neste aparelho (só com a senha digitada há menos de 12 horas), esquecer um
  -- aparelho e digitar a senha de novo (nível 3).
  ELSIF p_acao = 'aparelho_desafio' THEN
    IF NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'pedir_senha', true, 'mensagem', 'Digite a senha para ativar o Face ID.'));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'desafio', rx_central_faceid_desafio('faceid_novo', v_sessao),
      'rp_id', v_rp->>'rp_id', 'rp_nome', v_rp->>'rp_nome', 'usuario_id', v_rp->>'usuario_id', 'usuario_nome', v_rp->>'usuario_nome'));
  ELSIF p_acao = 'aparelho_ativar' THEN
    IF f->>'motivo' = 'crypto' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O Face ID está indisponível agora. Continue com a senha e o código.'));
    END IF;
    IF COALESCE((f->>'ok')::boolean, false) IS NOT TRUE OR COALESCE(f->>'chave_publica', '') = '' OR length(COALESCE(f->>'credencial_id', '')) NOT BETWEEN 16 AND 400 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui ativar o Face ID neste aparelho.'));
    END IF;
    IF NOT rx_central_senha_recente(v_sessao) OR NOT rx_central_faceid_gastar('faceid_novo', f->>'desafio', v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O pedido para ativar venceu. Tente de novo.'));
    END IF;
    INSERT INTO central_aparelhos (credencial_id, chave_publica, contador, nome, vence_em, ativado_na_sessao, ultimo_ip, ultimo_nav, senha_em)
    VALUES (f->>'credencial_id', f->>'chave_publica', COALESCE(NULLIF(f->>'contador', '')::bigint, 0), v_nav, now() + interval '90 days', v_sessao,
            v_ip, v_nav, (SELECT senha_em FROM central_sessoes WHERE id = v_sessao))
    ON CONFLICT (credencial_id) DO UPDATE SET chave_publica = EXCLUDED.chave_publica, contador = EXCLUDED.contador, nome = EXCLUDED.nome,
      criado_em = now(), vence_em = EXCLUDED.vence_em, ativado_na_sessao = EXCLUDED.ativado_na_sessao, ultimo_uso_em = now(),
      ultimo_ip = EXCLUDED.ultimo_ip, ultimo_nav = EXCLUDED.ultimo_nav, senha_em = EXCLUDED.senha_em, desativado_em = NULL, motivo_fim = '';
    UPDATE central_sessoes SET aparelho_id = (SELECT id FROM central_aparelhos WHERE credencial_id = f->>'credencial_id') WHERE id = v_sessao;
    PERFORM rx_central_registrar('face_id_ativado', jsonb_build_object('nome', v_nav), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true),
      'telegram', '📱 Central RXSync: Face ID ativado em ' || COALESCE(NULLIF(v_nav, ''), '?') || ' · IP ' || COALESCE(NULLIF(v_ip, ''), '?')
        || '. Vale 90 dias (30 sem uso). Se não foi você, abra Segurança › "Sair de todos os aparelhos".');
  ELSIF p_acao = 'aparelho_esquecer' THEN
    UPDATE central_aparelhos SET desativado_em = now(), motivo_fim = 'esquecido'
     WHERE id = CASE WHEN COALESCE(d->>'id', '') ~ '^\d{1,18}$' THEN (d->>'id')::bigint END AND desativado_em IS NULL;
    PERFORM rx_central_registrar('face_id_esquecido', jsonb_build_object('id', d->>'id'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true),
      'telegram', '📱 Central RXSync: um aparelho com Face ID foi esquecido (Segurança), em ' || COALESCE(NULLIF(v_nav, ''), '?') || '.');
  ELSIF p_acao = 'senha_reconfirmar' THEN
    r := rx_central_resposta_bloqueio(v_ip);
    IF r IS NOT NULL THEN RETURN r; END IF;
    IF a.senha_hash IS NULL OR crypt(COALESCE(d->>'senha', ''), a.senha_hash) <> a.senha_hash THEN RETURN rx_central_errou('senha', v_ip, v_nav); END IF;
    UPDATE central_sessoes SET senha_em = now() WHERE id = v_sessao;
    UPDATE central_aparelhos SET senha_em = now() WHERE id = (SELECT aparelho_id FROM central_sessoes WHERE id = v_sessao);
    PERFORM rx_central_registrar('senha_reconfirmada', '{}', v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true));

  ELSIF p_acao = 'config' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true,
      'chaves', (SELECT jsonb_agg(jsonb_build_object('chave', chave, 'valor', valor, 'descricao', descricao, 'fase', fase, 'so_por_sql', so_por_sql) ORDER BY fase, chave) FROM central_config),
      'sessao', (SELECT jsonb_build_object('id', id, 'criada_em', criada_em, 'expira_em', expira_em) FROM central_sessoes WHERE id = v_sessao),
      'niveis', rx_central_niveis(),
      'prosp_motor', rx_prosp_motor()));   -- sql/035: sinal de vida do 52 e do 53 nos Ajustes

  ELSIF p_acao = 'ligar_chave' THEN
    -- Num toque (DEC-066, substitui o CONFIRMAR da DEC-062): registro, aviso no Telegram e "Desfazer" na página (que é
    -- mudar de novo). Chave "só por SQL" continua recusada (DEC-057).
    SELECT * INTO k FROM central_config WHERE chave = d->>'chave' FOR UPDATE;
    IF NOT FOUND THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave desconhecida.'));
    END IF;
    IF k.so_por_sql THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
        'mensagem', 'Esta chave só muda por SQL num pull request (DEC-057).'));
    END IF;
    IF COALESCE(d->>'valor', '') NOT IN ('SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Valor inválido (SIM ou NAO).'));
    END IF;
    -- Prospecção (DEC-078, DEC-072): desligar é um toque; ligar a busca e a IA é nível 2; ligar o disparo é nível 3 (digitar
    -- "Disparo de prospecção") e só depois da Política v10 publicada e do teste de balanceamento (chaves só por SQL).
    IF k.chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo') AND d->>'valor' = 'SIM' AND k.valor <> 'SIM' THEN
      r := rx_central_conferir_nivel('ligar_chave_' || k.chave, d, CASE WHEN k.chave = 'prosp_disparo' THEN 3 ELSE 2 END);
      IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
      IF k.chave = 'prosp_disparo' AND NOT rx_central_senha_recente(v_sessao) THEN   -- sql/041 (DEC-095)
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
          'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
      END IF;
      IF k.chave = 'prosp_disparo' AND (rx_central_cfg('prosp_politica_v10') <> 'SIM' OR rx_central_cfg('prosp_balanceamento') <> 'SIM') THEN
        RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
          'mensagem', 'O disparo só liga depois da Política de Privacidade v10 publicada e do teste de balanceamento (DEC-072).'));
      END IF;
    END IF;
    UPDATE central_config SET valor = d->>'valor', atualizado_em = now() WHERE chave = k.chave;
    PERFORM rx_central_registrar('chave', jsonb_build_object('chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', k.chave, 'antes', k.valor, 'depois', d->>'valor'),
      'telegram', '🎚️ Central RXSync: chave "' || k.chave || '" de ' || k.valor || ' para ' || (d->>'valor') || '.');
  END IF;

  -- Níveis de confirmação (DEC-066, sql/030): conferidos aqui, antes de qualquer edição. Passou: o pedido segue para as
  -- funções de sempre (rx_central_cliente e rx_central_editar, sem mudança), com o "CONFIRMAR" e o código da clínica que
  -- elas esperam.
  v_nivel := rx_central_nivel(p_acao, d);
  -- sql/035 (DEC-085): ação sem nível só passa se for uma leitura da lista fixa; edição sem nível é recusada (antes seguia
  -- como nível 1). Ação desconhecida também para aqui.
  IF v_nivel IS NULL AND NOT (p_acao = ANY (rx_central_leituras())) THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sem_nivel', true,
      'mensagem', 'Ação inválida ou sem nível de confirmação: recusada.'));
  END IF;
  IF v_nivel IS NOT NULL THEN
    r := rx_central_conferir_nivel(p_acao, d, v_nivel);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    -- sql/041 (DEC-095): nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas.
    IF v_nivel = 3 AND NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,
        'mensagem', 'Para esta confirmação, digite a senha de novo (a última foi há mais de 12 horas).'));
    END IF;
    d := d || jsonb_build_object('confirmacao', 'CONFIRMAR')
           || CASE WHEN v_nivel = 3 AND COALESCE(d->>'cliente_id', '') <> '' THEN jsonb_build_object('confirmacao_cliente', d->>'cliente_id') ELSE '{}' END;
  END IF;

  -- sql/041 (DEC-096): ver o prompt inteiro, o prompt que uma resposta usou e "Testar conversa".
  IF p_acao IN ('prosp_prompt_ver', 'prosp_prompt_texto', 'prosp_simular') THEN
    RETURN rx_central_prosp_prompt(p_acao, d, v_sessao, v_ip, v_nav);
  END IF;

  -- Prospecção (sql/031, DEC-069 a DEC-079): telas e edições de Marketing › Prospecção. A chave de cada parte e as regras
  -- ficam na rx_central_prosp; o nível já foi conferido acima.
  IF p_acao IN ('prosp_inicio', 'prosp_objeto', 'prosp_historico', 'prosp_numeros', 'prosp_regras', 'prosp_leads', 'prosp_lead',
                'prosp_relatorio', 'prosp_buscas', 'prosp_campanha_salvar', 'prosp_conjunto_salvar', 'prosp_anuncio_salvar',
                'prosp_duplicar', 'prosp_regra_salvar', 'prosp_regra_ligar', 'prosp_anotar', 'prosp_custos_salvar',
                'prosp_relatorio_salvar', 'prosp_numero_situacao', 'prosp_lead_aprovar', 'prosp_lead_marcar', 'prosp_lead_assumir',
                'prosp_ligar', 'prosp_apagar_rascunho', 'prosp_numero_criar', 'prosp_numero_qr', 'prosp_numero_desconectar',
                'prosp_numero_webhook', 'prosp_numero_teto', 'prosp_buscar_agora', 'prosp_leads_aprovar_todos',
                'prosp_lead_nao_contatar', 'prosp_lead_devolver', 'prosp_exportar', 'prosp_encerrar', 'prosp_numero_apagar',
                'prosp_publicos', 'prosp_publico', 'prosp_publico_salvar', 'prosp_publico_renomear', 'prosp_publico_duplicar', 'prosp_publico_buscar', 'prosp_publico_contato_marcar', 'prosp_publico_contatos_lote', 'prosp_publico_arquivar', 'prosp_creditos_teto_salvar') THEN   -- sql/036: públicos
    BEGIN
      RETURN rx_central_prosp(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Aba Clientes (sql/029): ações novas e os limites (com as regras da cláusula 11.4). O desfazer das edições novas
  -- fica aqui; o das antigas continua na rx_central_editar.
  IF p_acao IN ('cliente_sensivel', 'cliente_editar_empresa', 'cliente_editar_assistente', 'cliente_editar_configuracoes',
                'cliente_editar_recursos', 'editar_limites', 'franquia_aviso_registrar', 'recurso_liberar', 'recurso_revogar',
                'plano_trocar', 'preco_especial', 'cobranca_proxima_data', 'cobranca_vencimento', 'implantacao_isentar',
                'pagamento_receber_dinheiro', 'asaas_foto_atualizar', 'teste_estender', 'cobranca_teste_definir', 'situacao_suspender',
                'situacao_reativar', 'situacao_pausar', 'situacao_retomar', 'cancelamento_agendar', 'cancelamento_desfazer',
                'link_painel_reenviar', 'link_painel_novo', 'link_conectar_reenviar', 'chave_api_limites')
     OR (p_acao = 'desfazer' AND EXISTS (SELECT 1 FROM central_registro rg WHERE rg.id = NULLIF(d->>'registro_id', '')::bigint
                                          AND rg.evento = ANY (rx_central_desfaziveis()))) THEN
    BEGIN
      RETURN rx_central_cliente(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Edições (fase 3)
  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'chave_api_revogar', 'aviso_destino_definir',
                'aviso_destino_desligar', 'desfazer') THEN
    BEGIN
      RETURN rx_central_editar(p_acao, d, v_sessao, v_ip, v_nav);
    EXCEPTION WHEN raise_exception THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', SQLERRM));
    END;
  END IF;

  -- Telas (leitura)
  v_tela := CASE p_acao WHEN 'inicio' THEN 'tela_inicio' WHEN 'clientes' THEN 'tela_clientes' WHEN 'cliente' THEN 'tela_clientes'
    WHEN 'dinheiro' THEN 'tela_dinheiro' WHEN 'uso' THEN 'tela_uso' WHEN 'sistema' THEN 'tela_sistema' WHEN 'avisos' THEN 'tela_avisos'
    WHEN 'funil' THEN 'tela_funil' WHEN 'sessoes' THEN 'tela_sessoes' WHEN 'funil_completo' THEN 'tela_funil_completo'
    WHEN 'registro' THEN 'tela_registro' WHEN 'chaves_api' THEN 'tela_chaves_api' WHEN 'agregados' THEN 'tela_agregados_pacientes' END;
  IF v_tela IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  IF rx_central_cfg(v_tela) <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', v_tela, 'mensagem', 'Esta tela está desligada.'));
  END IF;
  r := CASE p_acao
    WHEN 'inicio' THEN rx_central_tela_inicio()
    WHEN 'clientes' THEN rx_central_tela_clientes()
    WHEN 'cliente' THEN rx_central_tela_cliente(d->>'cliente_id')
    WHEN 'dinheiro' THEN rx_central_tela_dinheiro()
    WHEN 'uso' THEN rx_central_tela_uso()
    WHEN 'sistema' THEN rx_central_tela_sistema()
    WHEN 'avisos' THEN rx_central_tela_avisos(d)
    WHEN 'funil' THEN rx_central_tela_funil()
    WHEN 'sessoes' THEN rx_central_tela_sessoes(v_sessao)
    WHEN 'funil_completo' THEN rx_central_tela_funil_completo()
    WHEN 'registro' THEN rx_central_tela_registro()
    WHEN 'chaves_api' THEN rx_central_tela_chaves_api()
    WHEN 'agregados' THEN rx_central_tela_agregados() END;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true) || CASE WHEN r ? 'ok' THEN r ELSE jsonb_build_object('dados', r) END);
EXCEPTION WHEN others THEN
  -- Erro inesperado: não devolve o texto do erro (pode citar dados) e não derruba o 04 (que não guarda execuções).
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'telegram', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
