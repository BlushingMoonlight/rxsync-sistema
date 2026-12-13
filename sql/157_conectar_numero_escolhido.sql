SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/157 · O número que vai atender, escolhido no "Conectar o WhatsApp" do primeiro acesso (DEC-310).
-- O que é: o conserto de um caso real. A conta nova copiava o WhatsApp do criar a conta (o `telefone`, que muitas vezes é
-- o celular pessoal de quem cria a conta) para o WhatsApp da clínica (`numero_whatsapp`, a rx_conta_minimo do sql/136),
-- e o workflow 23 pedia o código de pareamento para esse número. Agora o painel pergunta antes do código "Qual número vai
-- atender os pacientes?", com o do cadastro como sugestão, e manda o número escolhido junto do pedido do código ao 23.
--   rx_conexao_numero(sessao, numero) (nova, volátil): o 23 chama no pedido do código (acao "qr") quando o painel manda o
--   número. Só o dono, pela sessão do painel, e só antes do go-live. Confere o número (o DDD e o número, 10 ou 11 dígitos,
--   com ou sem o 55; o DDD sem zero e, com 11 dígitos, o 9 na frente), conta o pedido (cada número escolhido é um
--   pedido de código que sai à Evolution: até 5 por hora e 10 por dia por clínica, no painel_registro, evento
--   "conexao_numero", com só os 4 últimos dígitos; passado o limite, a recusa no campo do número, antes da regra do
--   teste, para não servir para descobrir quais números já testaram nem para mandar código sem parar a números de
--   terceiros) e a regra de um teste por WhatsApp (DEC-280: na conta em teste, o número que já está noutro cadastro
--   que testou, foi ao ar, teve os dados apagados ou passou do lead é recusado com a mesma frase do criar a conta, sem
--   dizer de quem é) e grava o número escolhido, com o 55, como o WhatsApp da clínica (`numero_whatsapp`). O `telefone`
--   do cadastro (o "Telefone do responsável" do painel) não muda: fica como o contato de quem criou a conta.
--   Devolve {ok, numero} ou {ok: false, campo, mensagem}; sem número, NULL (nada muda, o pedido segue como antes).
-- Quem usa: o workflow 23 ("Ler cadastros (link)", com o número que o Porteiro aceitou).
-- Pode rodar de novo: sim (CREATE OR REPLACE; nenhuma linha é criada aqui).
-- =====================================================================================================================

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
  -- Um teste por WhatsApp (DEC-280): conta o número que vai atender, não só o do criar a conta.
  IF lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' AND rx_conta_whatsapp_usado(v_d, c.cliente_id) THEN
    RETURN jsonb_build_object('ok', false, 'campo', 'numero', 'whatsapp_repetido', true,
      'mensagem', 'Não deu para começar um teste novo com este WhatsApp. Escolha outro número ou toque em Preciso de ajuda.');
  END IF;
  PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', c.cliente_id, 'numero_whatsapp', '55' || v_d,
    'atualizado_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD')));
  RETURN jsonb_build_object('ok', true, 'numero', '55' || v_d);
END $$;
COMMENT ON FUNCTION rx_conexao_numero(text, text) IS 'O número que vai atender, escolhido no "Conectar o WhatsApp" do primeiro acesso (sql/157, DEC-310): só o dono, pela sessão, antes do go-live; até 5 pedidos por hora e 10 por dia por clínica (painel_registro, conexao_numero); confere o número e a regra de um teste por WhatsApp (DEC-280) e grava o WhatsApp da clínica (numero_whatsapp, com o 55). O telefone do cadastro fica como o contato de quem criou a conta. Quem usa: workflow 23 (Ler cadastros (link)).';
