SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/314 · Duas confirmações do mesmo WhatsApp no mesmo instante não criam duas contas de teste (DEC-538).
-- O defeito: a rx_conta_confirmar conferia o número sem trava. Duas ao mesmo tempo, com e-mails diferentes, não se viam, e as duas criavam a conta.
-- O que é: na rx_conta_confirmar_ind (o corpo do sql/139, com o nome do sql/149), dois trechos:
--   1) o cadastro é travado antes do código. É a ordem do pedido (sql/312), do "pare" (sql/307) e das limpezas: na contrária, um podia esperar o outro
--      para sempre, e o banco derrubava um dos dois;
--   2) antes de conferir o número, uma trava por ele, com a chave da própria conferência (rx_tel_chave: o DDD e os 8 últimos dígitos). A segunda espera a
--      primeira gravar e recebe a recusa de sempre. Quem segura esta trava já tem as linhas de que precisa e não espera mais ninguém: não há impasse.
-- Não muda: os textos, os limites e a resposta de quem confirma sozinho. Quem usa: o 20 (conta_confirmar), pela rx_conta_confirmar.
-- Pode rodar de novo: sim. Apaga dado: não.
-- =====================================================================================================================
DO $troca$
DECLARE v text := pg_get_functiondef('rx_conta_confirmar_ind(jsonb, text, text)'::regprocedure); t record;
BEGIN
  IF v ~ 'sql/314' THEN RETURN; END IF;
  FOR t IN SELECT * FROM (VALUES
    (1, $a$  FOR k IN SELECT * FROM conta_codigos WHERE email_hash = rx_central_sha(v_email) AND fim = '' AND expira_em > now() ORDER BY id DESC FOR UPDATE LOOP
$a$, $b$  -- sql/314 (DEC-538): o cadastro antes do código, a ordem do pedido, do "pare" e das limpezas.
  PERFORM 1 FROM cadastro WHERE cliente_id IN (SELECT x.cliente_id FROM conta_codigos x WHERE x.email_hash = rx_central_sha(v_email) AND x.fim = '' AND x.expira_em > now())
   ORDER BY row_number FOR UPDATE;
  FOR k IN SELECT * FROM conta_codigos WHERE email_hash = rx_central_sha(v_email) AND fim = '' AND expira_em > now() ORDER BY id DESC FOR UPDATE LOOP
$b$),
    (2, $a$  IF rx_conta_whatsapp_usado(v_tel_aceite, c.cliente_id) THEN
$a$, $b$  -- sql/314 (DEC-538): uma confirmação por vez com o mesmo número; a segunda só confere depois de a primeira gravar.
  PERFORM pg_advisory_xact_lock(hashtext('conta_whatsapp:' || COALESCE(rx_tel_chave(v_tel_aceite), v_tel_aceite)));
  IF rx_conta_whatsapp_usado(v_tel_aceite, c.cliente_id) THEN
$b$)
  ) x(n, de, para) ORDER BY n LOOP
    IF (length(v) - length(replace(v, t.de, ''))) / length(t.de) <> 1 THEN RAISE EXCEPTION 'sql/314: o trecho % não apareceu uma vez na rx_conta_confirmar_ind; nada foi mudado', t.n; END IF;
    v := replace(v, t.de, t.para);
  END LOOP;
  EXECUTE v;
END $troca$;
