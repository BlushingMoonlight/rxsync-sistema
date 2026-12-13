SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/152 · O "Reenviar o onboarding" da Central sem o link (a revisão do CP-5 do cadastro progressivo, DEC-301).
-- Desde o CP-5, o workflow 21 manda o e-mail "Entrar no painel" (sem o link do formulário do onboarding.html, que só leva
-- ao painel); a resposta da ação ainda dizia "o link novo" e "o link antigo deixou de valer".
-- O que é: rx_central_editar (cópia da do sql/110): só a mensagem do 'reenviar_onboarding' ("Pronto. O workflow 21 manda
-- o e-mail "Entrar no painel" em até 10 minutos.") e o comentário; o resto igual.
-- Quem usa: o 04 (Central › Clientes › (a clínica) › Ações).
-- Pode rodar de novo: sim (CREATE OR REPLACE).
-- =====================================================================================================================

-- (cópia da versão valendo, do sql/110, com a mensagem do reenviar_onboarding sem o link)
CREATE OR REPLACE FUNCTION rx_central_editar(p_acao text, p_dados jsonb, p_sessao bigint, p_ip text, p_nav text)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $$
DECLARE
  d jsonb := COALESCE(p_dados, '{}'); c cadastro; v_antes jsonb; v_depois jsonb; v_id bigint; v_txt text; v_n int; k api_chaves;
  rg central_registro;
BEGIN
  IF COALESCE(d->>'confirmacao', '') <> 'CONFIRMAR' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Digite CONFIRMAR para confirmar.'));
  END IF;

  IF p_acao IN ('editar_limites', 'reenviar_onboarding', 'chave_api_criar', 'aviso_destino_definir', 'aviso_destino_desligar') THEN
    SELECT * INTO c FROM cadastro WHERE cliente_id = d->>'cliente_id' ORDER BY row_number LIMIT 1;
    IF NOT FOUND THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.')); END IF;
  END IF;

  IF p_acao = 'editar_limites' THEN
    IF rx_central_cfg('editar_limites') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    IF COALESCE(d->>'franquia_mensagens', '') !~ '^\d{0,7}$' OR COALESCE(d->>'dono_limite_dia', '') !~ '^\d{0,4}$'
       OR COALESCE(d->>'limitar_franquia', '') NOT IN ('', 'SIM', 'NAO') THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Use só números (ou vazio) e SIM/NAO.'));
    END IF;
    v_antes := jsonb_build_object('franquia_mensagens', c.franquia_mensagens, 'limitar_franquia', c.limitar_franquia, 'dono_limite_dia', c.dono_limite_dia);
    v_depois := jsonb_build_object('franquia_mensagens', COALESCE(d->>'franquia_mensagens', ''), 'limitar_franquia', COALESCE(d->>'limitar_franquia', ''),
                                   'dono_limite_dia', COALESCE(d->>'dono_limite_dia', ''));
    UPDATE cadastro SET franquia_mensagens = v_depois->>'franquia_mensagens', limitar_franquia = v_depois->>'limitar_franquia',
                        dono_limite_dia = v_depois->>'dono_limite_dia', atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
     WHERE cliente_id = c.cliente_id;
    v_id := rx_central_registrar('edicao_limites', jsonb_build_object('cliente_id', c.cliente_id, 'antes', v_antes, 'depois', v_depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', v_antes, 'depois', v_depois, 'registro_id', v_id, 'pode_desfazer', true),
      'aviso_equipe', '✏️ Central RXSync: limites de ' || rx_central_nome(c) || ' (' || c.cliente_id || ') mudaram.');

  ELSIF p_acao = 'reenviar_onboarding' THEN
    -- Volta a clínica ao estado que o workflow 20 (ou o pagamento, no 30) deixa: "Em teste" ou "Pago", sem token. O
    -- workflow 21 manda de novo o e-mail "Entrar no painel" em até 10 minutos (desde o CP-5, DEC-301, o e-mail não leva
    -- mais o link do formulário: a clínica entra no painel pelo código no e-mail e continua de onde parou).
    IF rx_central_cfg('editar_onboarding') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    IF btrim(c.status) <> 'Aguardando dados' OR btrim(c.interna) = 'SIM' THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Só dá para reenviar quando a clínica está em "Aguardando dados".'));
    END IF;
    v_antes := jsonb_build_object('status', c.status, 'onboarding_status', c.onboarding_status, 'onboarding_expira', c.onboarding_expira, 'tinha_link', btrim(c.token_onboarding) <> '');
    v_txt := CASE WHEN lower(btrim(c.modalidade)) = 'teste' THEN 'Em teste' ELSE 'Pago' END;
    UPDATE cadastro SET status = v_txt, token_onboarding = '', onboarding_status = 'Nao enviado', onboarding_expira = '',
                        atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS')
     WHERE cliente_id = c.cliente_id;
    v_depois := jsonb_build_object('status', v_txt, 'onboarding_status', 'Nao enviado', 'onboarding_expira', '', 'tinha_link', false);
    v_id := rx_central_registrar('reenvio_onboarding', jsonb_build_object('cliente_id', c.cliente_id, 'antes', v_antes, 'depois', v_depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'antes', v_antes, 'depois', v_depois, 'registro_id', v_id, 'pode_desfazer', false,
        'mensagem', 'Pronto. O workflow 21 manda o e-mail "Entrar no painel" em até 10 minutos.'),
      'aviso_equipe', '✏️ Central RXSync: onboarding de ' || rx_central_nome(c) || ' (' || c.cliente_id || ') será reenviado.');

  ELSIF p_acao = 'chave_api_criar' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    v_txt := rx_api_chave_criar(c.cliente_id, left(COALESCE(d->>'nome', ''), 60));
    v_id := rx_central_registrar('chave_api_criada', jsonb_build_object('cliente_id', c.cliente_id, 'prefixo', left(v_txt, 10), 'nome', d->>'nome'), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'chave', v_txt, 'prefixo', left(v_txt, 10), 'registro_id', v_id, 'pode_desfazer', true,
        'mensagem', 'Copie a chave agora: ela não aparece de novo.'),
      'aviso_equipe', '🔑 Central RXSync: chave da API criada para ' || rx_central_nome(c) || ' (' || left(v_txt, 10) || '…).');

  ELSIF p_acao = 'chave_api_revogar' THEN
    IF rx_central_cfg('editar_chaves_api') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    SELECT * INTO k FROM api_chaves WHERE id = NULLIF(d->>'id', '')::bigint;
    IF NOT FOUND OR k.revogada_em IS NOT NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Chave não encontrada ou já revogada.')); END IF;
    v_n := rx_api_chave_revogar(k.prefixo);
    v_id := rx_central_registrar('chave_api_revogada', jsonb_build_object('cliente_id', k.cliente_id, 'prefixo', k.prefixo), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'revogadas', v_n, 'registro_id', v_id, 'pode_desfazer', false),
      'aviso_equipe', '🔑 Central RXSync: chave da API ' || k.prefixo || '… revogada (' || k.cliente_id || ').');

  ELSIF p_acao = 'aviso_destino_definir' THEN
    IF rx_central_cfg('editar_avisos_eventos') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    SELECT jsonb_build_object('servidor', substring(url FROM '^https://([^/]+)'), 'ativo', ativo) INTO v_antes FROM avisos_destinos WHERE cliente_id = c.cliente_id;
    v_txt := rx_aviso_destino_definir(c.cliente_id, d->>'url');
    v_depois := jsonb_build_object('servidor', substring(btrim(d->>'url') FROM '^https://([^/]+)'), 'ativo', true);
    v_id := rx_central_registrar('avisos_eventos_destino', jsonb_build_object('cliente_id', c.cliente_id, 'antes', v_antes, 'depois', v_depois), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'segredo', v_txt, 'antes', v_antes, 'depois', v_depois, 'registro_id', v_id, 'pode_desfazer', false,
        'mensagem', 'Copie o segredo agora e passe ao sistema da clínica: ele não aparece de novo.'),
      'aviso_equipe', '📡 Central RXSync: endereço dos avisos de eventos de ' || rx_central_nome(c) || ' definido (' || COALESCE(v_depois->>'servidor', '?') || ').');

  ELSIF p_acao = 'aviso_destino_desligar' THEN
    IF rx_central_cfg('editar_avisos_eventos') <> 'SIM' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'mensagem', 'Edição desligada.')); END IF;
    IF NOT rx_aviso_destino_desligar(c.cliente_id) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Os avisos dessa clínica já estavam desligados.'));
    END IF;
    v_id := rx_central_registrar('avisos_eventos_desligados', jsonb_build_object('cliente_id', c.cliente_id), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'pode_desfazer', false,
        'mensagem', 'Desligado. Para ligar de novo, defina o endereço (gera um segredo novo).'),
      'aviso_equipe', '📡 Central RXSync: avisos de eventos de ' || rx_central_nome(c) || ' desligados.');

  ELSIF p_acao = 'desfazer' THEN
    SELECT * INTO rg FROM central_registro WHERE id = NULLIF(d->>'registro_id', '')::bigint FOR UPDATE;
    IF NOT FOUND OR rg.desfeito_em IS NOT NULL THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Nada para desfazer.'));
    END IF;
    IF rg.evento = 'edicao_limites' AND rx_central_cfg('editar_limites') = 'SIM' THEN
      UPDATE cadastro SET franquia_mensagens = rg.detalhe#>>'{antes,franquia_mensagens}', limitar_franquia = rg.detalhe#>>'{antes,limitar_franquia}',
                          dono_limite_dia = rg.detalhe#>>'{antes,dono_limite_dia}' WHERE cliente_id = rg.detalhe->>'cliente_id';
    ELSIF rg.evento = 'chave_api_criada' AND rx_central_cfg('editar_chaves_api') = 'SIM' THEN
      PERFORM rx_api_chave_revogar(rg.detalhe->>'prefixo');
    ELSE
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta edição não pode ser desfeita.'));
    END IF;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    v_id := rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento, 'cliente_id', rg.detalhe->>'cliente_id'), p_ip, p_nav, p_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id),
      'aviso_equipe', '↩️ Central RXSync: edição desfeita (' || rg.evento || ', ' || COALESCE(rg.detalhe->>'cliente_id', '') || ').');
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.'));
END $$;
