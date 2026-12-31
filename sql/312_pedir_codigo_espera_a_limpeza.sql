SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/312 · Quem pede o código enquanto a limpeza apaga o cadastro dela ganha um cadastro novo (DEC-536).
-- O defeito: a rx_conta_pedir lia o cadastro do e-mail sem travar a linha. Se uma limpeza a apagasse naquele instante, o nome, o e-mail e o telefone iam
--   para uma linha já "Dados apagados", e a pessoa lia "Este cadastro já tem conta" toda vez que tentava.
-- O que é: na rx_conta_pedir_ind (o corpo do sql/139, com o nome do sql/149), dois trechos:
--   1) a linha é lida com FOR UPDATE: espera a limpeza terminar e, se ela apagou o e-mail, a pessoa segue como quem nunca pediu;
--   2) a linha de quem parou antes da conta e já foi apagada (com a data, sem aceite, sem teste e sem go-live) conta como inexistente. Se o e-mail tiver
--      ficado preso numa delas, o que a pessoa escreveu de novo sai dali antes, também o telefone, que a barraria como WhatsApp repetido.
-- Não muda: quem teve conta e teve os dados apagados continua ouvindo que já tem cadastro (um teste por clínica), e a linha apagada sem a data é reaproveitada.
-- Quem usa: o 20 (conta_pedir). Pode rodar de novo: sim. Apaga dado: não ao rodar.
-- =====================================================================================================================
DO $troca$
DECLARE v text := pg_get_functiondef('rx_conta_pedir_ind(jsonb, text, text)'::regprocedure);
        v_de text := $a$  SELECT * INTO c FROM cadastro WHERE lower(btrim(email)) = v_email ORDER BY row_number LIMIT 1;
$a$;
        v_para text := $b$  -- sql/312 (DEC-536): o que ficou preso numa linha já apagada de quem parou antes da conta sai dela, e a linha não conta.
  UPDATE cadastro SET representante_nome = '', email = '', telefone = '', aceite_whatsapp = '', aceite_whatsapp_em = '', aceite_whatsapp_texto = ''
   WHERE lower(btrim(email)) = v_email AND btrim(COALESCE(status, '')) = 'Dados apagados' AND btrim(COALESCE(expurgo_em, '')) <> ''
     AND btrim(COALESCE(data_aceite, '')) = '' AND lower(btrim(COALESCE(modalidade, ''))) <> 'teste' AND btrim(COALESCE(data_golive, '')) = '';
  -- A linha fica travada até o fim: a limpeza que estiver apagando termina antes, e a que vier depois vê a data de hoje.
  SELECT * INTO c FROM cadastro WHERE lower(btrim(email)) = v_email ORDER BY row_number LIMIT 1 FOR UPDATE;
$b$;
BEGIN
  IF v ~ 'sql/312' THEN RETURN; END IF;
  IF (length(v) - length(replace(v, v_de, ''))) / length(v_de) <> 1 THEN RAISE EXCEPTION 'sql/312: o trecho não apareceu uma vez na rx_conta_pedir_ind; nada foi mudado'; END IF;
  EXECUTE replace(v, v_de, v_para);
END $troca$;
