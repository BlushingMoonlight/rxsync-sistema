SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/161 · O número do Jean e o da Maria nunca viram o WhatsApp de uma clínica (DEC-314).
-- O que é: a trava pedida pelo Jean em 08/12/2026, depois do teste da CLI-916, em que o número pessoal dele foi conectado
-- como o WhatsApp de uma clínica. Com o número dele na clínica, a Rúbia responderia os contatos pessoais do Jean e
-- falaria com a Maria pelo número dele, que a Maria trata como o chefe.
--   Os números ficam só no banco: a linha "numeros_reservados" da config_segredos, que o Jean grava pelo terminal do
--   Postgres (os números separados por vírgula, com ou sem o 55). Nunca no repositório, numa Issue ou num PR. Sem a
--   linha, nenhum número é reservado e nada muda.
--   rx_numero_reservado(numero) (nova, estável): o número é um dos reservados? Compara pela rx_tel_chave (o DDD e os 8
--   últimos dígitos), então vale com ou sem o 55 e com ou sem o 9 da frente.
--   rx_conexao_numero(sessao, numero) (a do sql/157, de novo): no "Conectar o WhatsApp" do primeiro acesso, o número
--   reservado é recusado no campo do número, com uma frase que não diz de quem é, depois do limite de pedidos (conta
--   como um pedido) e antes da regra de um teste por WhatsApp. O resto é igual ao sql/157.
--   rx_golive_numero_reservado(cliente, numero) (nova, volátil): o workflow 23 chama no go-live com o número que a
--   Evolution diz estar conectado (o de verdade, não o escolhido). Reservado: devolve true, o 23 não põe a clínica no ar
--   (tenta de novo no próximo ciclo, de 5 em 5 minutos) e fica um aviso em Alertas da Central, um por dia por clínica,
--   sem o número no texto.
--   O gatilho cadastro_numero_reservado (novo, BEFORE INSERT OR UPDATE OF numero_whatsapp, ativo): a última barreira,
--   para qualquer outro caminho (o terminal, outro workflow). O número reservado não é gravado como o WhatsApp da clínica
--   (fica o de antes, sem erro: o "Sobre a clínica" copia o telefone de quem criou a conta, que pode ser o do Jean, e não
--   pode cair por isso), e ligar (ativo SIM) uma clínica que já tenha um número reservado, ou ligá-la junto com um, dá erro. Só olha quando o número
--   ou o "ativo" mudam: um cadastro antigo com um número reservado continua podendo ser atualizado no resto e desligado.
-- Quem usa: o workflow 23 ("Ler cadastros (link)" e "Conferir o número").
-- Pode rodar de novo: sim (CREATE OR REPLACE e DROP TRIGGER IF EXISTS; nenhuma linha é criada aqui).
-- =====================================================================================================================

-- 1) O número é um dos reservados?
CREATE OR REPLACE FUNCTION rx_numero_reservado(p_numero text) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_tel_chave(p_numero) IS NOT NULL AND EXISTS (
    SELECT 1 FROM config_segredos s, regexp_split_to_table(s.valor, '[,;\n]+') AS t(n)
     WHERE s.nome = 'numeros_reservados' AND rx_tel_chave(t.n) = rx_tel_chave(p_numero));
$$;
COMMENT ON FUNCTION rx_numero_reservado(text) IS 'O número é um dos reservados (o do Jean e o da Maria), que nunca viram o WhatsApp de uma clínica (sql/161, DEC-314)? Os números ficam só na config_segredos (numeros_reservados), gravados pelo Jean no terminal. Quem usa: rx_conexao_numero, rx_golive_numero_reservado e o gatilho cadastro_numero_reservado.';

-- 2) O "Conectar o WhatsApp" do primeiro acesso recusa o número reservado (o resto como no sql/157).
CREATE OR REPLACE FUNCTION rx_conexao_numero(p_sessao text, p_numero text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE u painel_usuarios; c cadastro; v_d text := regexp_replace(COALESCE(p_numero, ''), '\D', '', 'g'); n_hora int; n_dia int;
BEGIN
  IF v_d = '' THEN RETURN NULL; END IF;
  u := rx_painel_pessoa(NULLIF(btrim(COALESCE(p_sessao, '')), ''));
  IF u.id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Sua entrada no painel venceu. Entre de novo com o seu e-mail.');
  END IF;
  IF u.papel = 'equipe' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Só o dono da conta escolhe o número, pelo painel.');
  END IF;
  -- Com o 55 na frente (12 ou 13 dígitos), fica só o DDD e o número.
  IF length(v_d) IN (12, 13) AND left(v_d, 2) = '55' THEN v_d := substr(v_d, 3); END IF;
  -- O DDD (dois dígitos, sem zero) e o número: 8 dígitos, ou 9 começando com 9 (o celular).
  IF v_d !~ '^[1-9][1-9](9\d{8}|\d{8})$' THEN
    RETURN jsonb_build_object('ok', false, 'campo', 'numero', 'mensagem', 'Confira o número: o DDD e o número, como (41) 99999-0000.');
  END IF;
  SELECT * INTO c FROM cadastro WHERE cliente_id = u.cliente_id ORDER BY row_number LIMIT 1 FOR UPDATE;
  IF c.cliente_id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Sua entrada no painel venceu. Entre de novo com o seu e-mail.');
  END IF;
  -- Depois do go-live, o número que atende é o que está conectado (o 23 grava no go-live); aqui não muda.
  IF btrim(COALESCE(c.data_golive, '')) <> '' THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'O WhatsApp da clínica já está no ar. Para trocar o número, use Conta › WhatsApp da clínica, botão “Reconectar ou trocar o número”.');
  END IF;
  -- O limite: cada número escolhido é um pedido de código à Evolution. Conta por clínica (as pessoas dela, pelo índice
  -- usuario_id, evento, quando), antes da regra do teste, para a recusa do número repetido também contar.
  SELECT count(*) FILTER (WHERE r.quando > now() - interval '1 hour'), count(*) INTO n_hora, n_dia
    FROM painel_registro r
   WHERE r.usuario_id IN (SELECT p.id FROM painel_usuarios p WHERE p.cliente_id = c.cliente_id)
     AND r.evento = 'conexao_numero' AND r.quando > now() - interval '1 day';
  IF n_hora >= 5 THEN
    RETURN jsonb_build_object('ok', false, 'campo', 'numero', 'limite', true, 'mensagem', 'Muitas tentativas. Tente de novo daqui a uma hora.');
  END IF;
  IF n_dia >= 10 THEN
    RETURN jsonb_build_object('ok', false, 'campo', 'numero', 'limite', true, 'mensagem', 'Muitas tentativas hoje. Tente de novo amanhã.');
  END IF;
  PERFORM rx_painel_registrar('conexao_numero', jsonb_build_object('final', right(v_d, 4)), u.id, c.cliente_id, '', '');
  -- DEC-314: o número do Jean ou o da Maria nunca atende uma clínica. A frase não diz de quem é o número.
  IF rx_numero_reservado(v_d) THEN
    RETURN jsonb_build_object('ok', false, 'campo', 'numero', 'numero_reservado', true,
      'mensagem', 'Este número não pode atender os pacientes. Escolha outro número ou toque em Preciso de ajuda.');
  END IF;
  -- Um teste por WhatsApp (DEC-280): conta o número que vai atender, não só o do criar a conta.
  IF lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' AND rx_conta_whatsapp_usado(v_d, c.cliente_id) THEN
    RETURN jsonb_build_object('ok', false, 'campo', 'numero', 'whatsapp_repetido', true,
      'mensagem', 'Não deu para começar um teste novo com este WhatsApp. Escolha outro número ou toque em Preciso de ajuda.');
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'numero_whatsapp', '55' || v_d,
    'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD')));
  RETURN jsonb_build_object('ok', true, 'numero', '55' || v_d);
END $$;
COMMENT ON FUNCTION rx_conexao_numero(text, text) IS 'O número que vai atender, escolhido no "Conectar o WhatsApp" do primeiro acesso (sql/157, DEC-310; o número reservado recusado, sql/161, DEC-314): só o dono, pela sessão, antes do go-live; até 5 pedidos por hora e 10 por dia por clínica (painel_registro, conexao_numero); confere o número, recusa o do Jean e o da Maria (rx_numero_reservado) e a regra de um teste por WhatsApp (DEC-280) e grava o WhatsApp da clínica (numero_whatsapp, com o 55). O telefone do cadastro fica como o contato de quem criou a conta. Quem usa: workflow 23 (Ler cadastros (link)).';

-- 3) O go-live confere o número que a Evolution diz estar conectado.
CREATE OR REPLACE FUNCTION rx_golive_numero_reservado(p_cliente text, p_numero text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  IF NOT rx_numero_reservado(p_numero) THEN RETURN false; END IF;
  -- Um aviso por dia por clínica (o 23 tenta de 5 em 5 minutos). O texto não leva o número.
  IF NOT EXISTS (SELECT 1 FROM central_avisos a
                  WHERE a.cliente_id = left(COALESCE(p_cliente, ''), 40) AND a.tipo = 'numero_reservado'
                    AND a.recebido_em > now() - interval '1 day') THEN
    PERFORM rx_central_aviso_gravar('clientes', 'numero_reservado', p_cliente,
      'A clínica ' || COALESCE(p_cliente, '') || ' conectou ao WhatsApp o número do Jean ou o da Maria. Ela não vai ao ar com esse '
      || 'número (DEC-314): a Rúbia responderia os contatos desse número. Desconecte esse número da clínica e conecte o '
      || 'número da clínica (ou o de um aparelho só de teste).');
  END IF;
  RETURN true;
END $$;
COMMENT ON FUNCTION rx_golive_numero_reservado(text, text) IS 'O go-live do workflow 23 (Conferir o número) com o número que a Evolution diz estar conectado: reservado (o do Jean ou o da Maria), devolve true, a clínica não vai ao ar e fica um aviso em Alertas da Central, um por dia por clínica, sem o número (sql/161, DEC-314).';

-- 4) A última barreira: nenhum caminho grava um número reservado como o WhatsApp da clínica, nem liga uma clínica com ele.
CREATE OR REPLACE FUNCTION rx_cadastro_numero_reservado() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_pedido boolean := false;
BEGIN
  -- O número reservado não é gravado: fica o de antes (vazio, na clínica nova). Sem erro, para não derrubar quem grava o
  -- cadastro junto com outras coisas (o "Sobre a clínica" copia o telefone de quem criou a conta; o onboarding antigo do
  -- 22; o 20). O número que atende é conferido de novo no "Conectar o WhatsApp" e no go-live.
  IF (TG_OP = 'INSERT' OR NEW.numero_whatsapp IS DISTINCT FROM OLD.numero_whatsapp)
     AND rx_numero_reservado(NEW.numero_whatsapp) THEN
    v_pedido := true;
    NEW.numero_whatsapp := CASE WHEN TG_OP = 'INSERT' THEN '' ELSE OLD.numero_whatsapp END;
  END IF;
  IF TG_OP = 'UPDATE' AND upper(btrim(COALESCE(NEW.ativo, ''))) = 'SIM'
     AND upper(btrim(COALESCE(OLD.ativo, ''))) IS DISTINCT FROM 'SIM' AND (v_pedido OR rx_numero_reservado(NEW.numero_whatsapp)) THEN
    RAISE EXCEPTION 'Uma clínica com o número do Jean ou o da Maria não pode ser ligada (DEC-314).' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
COMMENT ON FUNCTION rx_cadastro_numero_reservado() IS 'Gatilho do cadastro (sql/161, DEC-314): não grava um número reservado (o do Jean ou o da Maria) como o WhatsApp da clínica (fica o de antes, sem erro) e recusa ligar uma clínica com ele. Só olha quando o número ou o ativo mudam.';
DROP TRIGGER IF EXISTS cadastro_numero_reservado ON cadastro;
CREATE TRIGGER cadastro_numero_reservado BEFORE INSERT OR UPDATE OF numero_whatsapp, ativo ON cadastro
  FOR EACH ROW EXECUTE FUNCTION rx_cadastro_numero_reservado();
