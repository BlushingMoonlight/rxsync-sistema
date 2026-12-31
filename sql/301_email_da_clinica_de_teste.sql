SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/301 · O e-mail da clínica de teste RX-TESTE passa a ser o institucional (DEC-523).
-- O que é: troca o e-mail do cadastro e o de entrada do dono no painel, os dois postos pelo sql/299 (DEC-521), por
--   acesso@rxsync.com.br. As sessões, os aparelhos lembrados e os códigos ainda abertos dela caem, como quando a Central troca o
--   e-mail de entrada (sql/213): quem estava dentro entra de novo, com o código que vai ao endereço novo.
-- O que não muda: a senha (se houver), o número, a agenda, os contatos de aviso (continuam como estão) e as outras clínicas.
--   Não manda e-mail nem WhatsApp, e nada vai à Maria nem ao Asaas: ela é interna.
-- Quando para com erro, sem mudar nada: se a RX-TESTE não estiver marcada como interna, se não tiver um dono só, ou se o
--   endereço já for de outra conta. Sem a RX-TESTE no cadastro, só um aviso (WARNING): não há o que trocar.
-- Quem usa: o painel (a entrada). Apaga dado: só os aparelhos lembrados da RX-TESTE. Nenhuma tabela, coluna nem função nova.
-- Pode rodar de novo: sim. Com o endereço novo já nos dois lugares, nada muda, e a sessão aberta fica.
-- =====================================================================================================================
SET client_min_messages = warning;

DO $$
DECLARE v_novo text := 'acesso@rxsync.com.br'; v_interna text; v_email text; v_dono bigint; v_entrada text; v_donos int;
BEGIN
  SELECT upper(btrim(COALESCE(interna, ''))), email INTO v_interna, v_email FROM cadastro WHERE cliente_id = 'RX-TESTE' FOR UPDATE;
  IF NOT FOUND THEN
    RAISE WARNING 'sql/301: a RX-TESTE não está no cadastro; nada mudou (DEC-523).';
    RETURN;
  END IF;
  IF v_interna <> 'SIM' THEN RAISE EXCEPTION 'sql/301: a RX-TESTE não está marcada como interna; nada mudou (DEC-523).'; END IF;

  SELECT count(*), min(id), min(email) INTO v_donos, v_dono, v_entrada
    FROM painel_usuarios WHERE cliente_id = 'RX-TESTE' AND papel = 'dono' AND desativado_em IS NULL;
  IF v_donos <> 1 THEN RAISE EXCEPTION 'sql/301: a RX-TESTE tem % dono(s) no painel, e devia ter um; nada mudou (DEC-523).', v_donos; END IF;

  -- O e-mail do painel é único no sistema (painel_usuarios_email, sql/042); o do cadastro não é, e por isso conta aqui também.
  IF EXISTS (SELECT 1 FROM painel_usuarios WHERE lower(btrim(email)) = v_novo AND id <> v_dono)
     OR EXISTS (SELECT 1 FROM cadastro WHERE lower(btrim(email)) = v_novo AND cliente_id <> 'RX-TESTE') THEN
    RAISE EXCEPTION 'sql/301: o endereço novo já é de outra conta; nada mudou (DEC-523).';
  END IF;

  IF v_email = v_novo AND v_entrada = v_novo THEN RETURN; END IF;

  UPDATE cadastro SET email = v_novo, atualizado_em = to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD') WHERE cliente_id = 'RX-TESTE';
  UPDATE painel_usuarios SET email = v_novo WHERE id = v_dono;

  -- Quem estava dentro sai: as sessões, os aparelhos lembrados (que abririam outra sem código) e os códigos ainda abertos.
  UPDATE painel_sessoes SET encerrada_em = now(), motivo_fim = 'central' WHERE cliente_id = 'RX-TESTE' AND encerrada_em IS NULL;
  DELETE FROM painel_aparelhos a USING painel_usuarios u WHERE u.id = a.usuario_id AND u.cliente_id = 'RX-TESTE';
  UPDATE painel_desafios d SET usado_em = now() FROM painel_usuarios u WHERE u.id = d.usuario_id AND u.cliente_id = 'RX-TESTE' AND d.usado_em IS NULL;
  UPDATE painel_codigos SET usado_em = now() WHERE cliente_id = 'RX-TESTE' AND usado_em IS NULL;
END $$;
