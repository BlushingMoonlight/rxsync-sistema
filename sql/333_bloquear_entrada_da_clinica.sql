-- sql/333_bloquear_entrada_da_clinica.sql (DEC-570)
-- O que é: "Bloquear a entrada" e "Liberar a entrada", na Central › Clientes › a clínica › Ações. Bloquear tira do painel, na hora, quem está
--   dentro, desativa os aparelhos lembrados, anula os códigos já pedidos e não deixa ninguém da clínica entrar até a Central liberar.
--   Não apaga nada, não manda e-mail à clínica e não mexe na assistente, na cobrança nem na situação.
-- Quem usa: o workflow 04 (`cliente_bloquear` e `cliente_desbloquear`, pela rx_central_entrada) e a rx_painel_aberto, que o 29 e a sessão do painel
--   já perguntam a cada entrada e a cada uso.
-- Pode rodar de novo: sim (coluna com IF NOT EXISTS, funções com CREATE OR REPLACE, trechos trocados só uma vez).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS entrada_bloqueada_em timestamptz;
COMMENT ON COLUMN cadastro.entrada_bloqueada_em IS 'Desde quando ninguém da clínica entra no painel (Central, "Bloquear a entrada", sql/333, DEC-570); nulo = a entrada está liberada.';

-- copiada do sql/093. Mudança: a clínica com a entrada bloqueada não abre o painel (nem para baixar os dados).
CREATE OR REPLACE FUNCTION rx_painel_aberto(p_cliente text) RETURNS boolean
LANGUAGE sql STABLE AS $f$
  SELECT NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND (btrim(COALESCE(status, '')) = 'Congelado' OR entrada_bloqueada_em IS NOT NULL))
     AND (EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = p_cliente AND btrim(chave_interna) <> '') OR rx_painel_so_baixar(p_cliente));
$f$;

-- Bloquear e liberar (nível 2: dá para desfazer, e nada se apaga).
CREATE OR REPLACE FUNCTION rx_central_entrada(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb
LANGUAGE plpgsql AS $f$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; r jsonb; c cadastro; v_id bigint; v_bloquear boolean := p_acao = 'cliente_bloquear';
        v_motivo text := left(btrim(COALESCE(d->>'motivo', '')), 300); v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav);
BEGIN
  v_sessao := rx_central_sessao(p_sessao);
  IF v_sessao IS NULL THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.'));
  END IF;
  IF COALESCE(p_acao, '') NOT IN ('cliente_bloquear', 'cliente_desbloquear') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
  END IF;
  r := rx_central_conferir_nivel(p_acao, d, 2);
  IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = COALESCE(d->>'cliente_id', '') ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  IF btrim(COALESCE(c.status, '')) IN ('Excluir agora', 'Dados apagados') THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta clínica já foi excluída.'));
  END IF;
  IF (c.entrada_bloqueada_em IS NOT NULL) = v_bloquear THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false,
      'mensagem', CASE WHEN v_bloquear THEN 'A entrada desta clínica já está bloqueada.' ELSE 'A entrada desta clínica já está liberada.' END));
  END IF;
  UPDATE cadastro SET entrada_bloqueada_em = CASE WHEN v_bloquear THEN now() END,
         atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
   WHERE cliente_id = c.cliente_id;
  IF v_bloquear THEN
    UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = c.cliente_id AND encerrada_em IS NULL;
    UPDATE painel_aparelhos a SET desativado_em = now(), motivo_fim = 'central'
      FROM painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = c.cliente_id AND a.desativado_em IS NULL;
    UPDATE painel_desafios z SET usado_em = now()
      FROM painel_usuarios u WHERE u.id = z.usuario_id AND u.cliente_id = c.cliente_id AND z.usado_em IS NULL;
  END IF;
  v_id := rx_central_registrar(CASE WHEN v_bloquear THEN 'entrada_bloqueada' ELSE 'entrada_liberada' END,
            jsonb_strip_nulls(jsonb_build_object('cliente_id', c.cliente_id, 'motivo', NULLIF(v_motivo, ''))), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id,
      'mensagem', CASE WHEN v_bloquear THEN 'Entrada bloqueada: quem estava no painel saiu e ninguém da clínica entra.'
                       ELSE 'Entrada liberada: a clínica entra de novo com o e-mail e o código.' END),
    'aviso_equipe', CASE WHEN v_bloquear THEN '🔒 Central RXSync: entrada no painel bloqueada — ' ELSE '🔓 Central RXSync: entrada no painel liberada — ' END
      || rx_central_nome(c) || ' (' || c.cliente_id || ').');
END $f$;
COMMENT ON FUNCTION rx_central_entrada(text, text, jsonb, text, text) IS 'Central: "Bloquear a entrada" e "Liberar a entrada" da clínica no painel (sql/333, DEC-570; nível 2). Não apaga nada e não manda e-mail à clínica.';

-- rx_central_niveis copiada do sql/111. Mudança: os níveis das duas ações.
CREATE OR REPLACE FUNCTION rx_central_niveis()
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE
AS $$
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
      "cliente_bloquear": 2, "cliente_desbloquear": 2,
      "custo_ia_preco_salvar": 1,
      "conversas_enviar": 2, "cobranca_pix_combinado": 3
    }'::jsonb,
    'regras', '{
      "editar_limites": "nível 2 quando campos.limitar_franquia = SIM",
      "cobranca_teste_definir": "nível 2 para limpar (cliente_id vazio)",
      "chave_api_revogar": "o nome é o da clínica dona da chave",
      "nivel_3_senha": "nível 3 pede a senha de novo quando a última senha digitada passou de 12 horas (DEC-095)",
      "conversas_enviar": "nível 2: as conversas, a agenda e os pacientes vão só para o e-mail do cadastro da clínica, também com ela congelada (DEC-131, DEC-206)",
      "cliente_excluir": "nível 3: o nome da clínica. Clínica de teste: apaga na hora. Clínica de verdade: a pedido dela (a_pedido, com o motivo e como ela pediu), apaga na hora e guarda só o mínimo; sem o pedido, encerra hoje (o WhatsApp desconecta na hora) e os dados saem em 15 dias (DEC-190, DEC-205)",
      "cliente_congelar": "nível 3: o nome da clínica; só contratada e no ar, sem cobrança vencida; motivo e combinado obrigatórios; 90 dias (DEC-206)",
      "cliente_congelar_renovar": "nível 2: mais 90 dias (DEC-206)",
      "cliente_descongelar": "nível 3: o nome da clínica; o próximo vencimento (depois de hoje, até 90 dias) e a assinatura nova pela fila (DEC-206)",
      "cliente_editar_cadastro": "nível 2; nível 3 (o nome da clínica) quando o e-mail de entrada do dono muda, com o aviso ao e-mail antigo e ao novo; a modalidade só na clínica de teste (DEC-206, no lugar do cliente_editar_login e do cliente_editar_modalidade da DEC-190)",
      "cliente_excluir_lote": "nível 3: digitar EXCLUIR e o número de clínicas; só clínicas de teste, até 50 (DEC-190)",
      "cliente_marcar_teste": "nível 3: o nome da clínica; só quem nunca pagou (DEC-190)",
      "cobranca_pix_combinado": "nível 3: o nome da clínica, para marcar e para desmarcar; marcar só em clínica contratada (DEC-223, DEC-226)"
    }'::jsonb);
$$;

-- As duas ficam fora do assistente da Central: só a pessoa, pelo botão (só o trecho).
DO $do$
DECLARE v text := pg_get_functiondef((SELECT p.oid FROM pg_proc p WHERE p.proname = 'rx_central_ia_acoes'));
        antes text := $a$'cliente_editar_cadastro',$a$;
BEGIN
  IF strpos(v, 'cliente_desbloquear') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/333: a rx_central_ia_acoes mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, antes || $a$ 'cliente_bloquear', 'cliente_desbloquear',   -- sql/333 (DEC-570)
                 $a$);
END $do$;

-- A ficha da clínica diz desde quando a entrada está bloqueada (só o trecho).
DO $do$
DECLARE v text := pg_get_functiondef((SELECT p.oid FROM pg_proc p WHERE p.proname = 'rx_central_tela_cliente_ind'));
        antes text := $a$  v := jsonb_build_object($a$;
BEGIN
  IF strpos(v, 'entrada_bloqueada_em') > 0 THEN RETURN; END IF;
  IF (length(v) - length(replace(v, antes, ''))) <> length(antes) THEN RAISE EXCEPTION 'sql/333: a rx_central_tela_cliente_ind mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$  v := jsonb_build_object('entrada_bloqueada_em', c.entrada_bloqueada_em) || jsonb_build_object($a$);   -- à parte: a lista de baixo já tem 100 itens
END $do$;

SELECT rx_leitura_liberar();
