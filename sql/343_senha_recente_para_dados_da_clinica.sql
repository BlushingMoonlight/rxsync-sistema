-- =====================================================================================================================
-- sql/343 · A Central pede a senha de novo antes de os dados de uma clínica saírem (DEC-576).
-- O que é: três ações de nível 2 passam a pedir a senha digitada nas últimas 12 horas, como o nível 3 (DEC-095). O nível, a
--   confirmação e os toques não mudam; com a senha recente, nada aparece:
--     - conversas_enviar: as conversas, a agenda e os pacientes vão ao e-mail do cadastro;
--     - cliente_editar_empresa com o e-mail do cadastro diferente do de hoje (também por "Editar o cadastro", que passa por ela);
--     - chave_api_criar: a chave lê a agenda e os pacientes da clínica.
--   1) rx_central_pede_senha(acao, dados, nivel): a regra, num lugar só;
--   2) rx_central: a conferência da senha usa a regra (só no trecho).
-- Quem usa: o workflow 04 (a Central).
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não.
-- Mudada só no trecho (um SQL futuro parte desta versão): rx_central.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_central_pede_senha(p_acao text, d jsonb, p_nivel int) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT COALESCE(p_nivel, 0) = 3
      OR p_acao IN ('conversas_enviar', 'chave_api_criar')
      OR (p_acao = 'cliente_editar_empresa' AND COALESCE(d->'campos', '{}') ? 'email'
          AND lower(btrim(COALESCE(d #>> '{campos,email}', ''))) IS DISTINCT FROM
              (SELECT lower(btrim(COALESCE(c.email, ''))) FROM cadastro c WHERE c.cliente_id = d->>'cliente_id' ORDER BY c.row_number LIMIT 1));
$$;
COMMENT ON FUNCTION rx_central_pede_senha(text, jsonb, int) IS 'A ação da Central que pede a senha digitada nas últimas 12 horas (sql/343, DEC-576): todo o nível 3, o envio das conversas, a chave nova da API e a troca do e-mail do cadastro. Quem usa: rx_central.';

DO $do$
DECLARE v text := pg_get_functiondef((SELECT p.oid FROM pg_proc p WHERE p.proname = 'rx_central'));
        antes text := $a$IF v_nivel = 3 AND NOT rx_central_senha_recente(v_sessao) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', 3, 'pedir_senha', true,$a$;
BEGIN
  IF strpos(v, 'sql/343') > 0 THEN RETURN; END IF;
  IF strpos(v, antes) = 0 THEN RAISE EXCEPTION 'sql/343: a rx_central mudou; nada foi alterado.'; END IF;
  EXECUTE replace(v, antes, $a$IF rx_central_pede_senha(p_acao, d, v_nivel) AND NOT rx_central_senha_recente(v_sessao) THEN   -- sql/343 (DEC-576)
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'nivel', v_nivel, 'pedir_senha', true,$a$);
END $do$;
