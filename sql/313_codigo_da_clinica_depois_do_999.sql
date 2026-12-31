SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/313 · O código da clínica nova passa do CLI-999 sem cortar (DEC-537).
-- O defeito: a rx_cadastro_novo (sql/045) completava o número com lpad(n, 3, '0'), que também corta: depois do CLI-999 viria o CLI-100, que já existe,
--   e nenhum cadastro novo entraria no site.
-- O que é: o número tem no mínimo 3 algarismos, e mais quando precisar (CLI-007, CLI-999, CLI-1000). Muda também a conta do próximo: só olha o código
--   inteiro no formato CLI-<número>. A trava (uma clínica nova por vez), o e-mail repetido e o resto não mudam.
-- Quem usa: a rx_conta_pedir_ind (o 20). Pode rodar de novo: sim. Apaga dado: não. Nenhum código que já existe muda.
-- =====================================================================================================================
DO $troca$
DECLARE v text := pg_get_functiondef('rx_cadastro_novo(jsonb)'::regprocedure); t record;
BEGIN
  IF v ~ 'sql/313' THEN RETURN; END IF;
  FOR t IN SELECT * FROM (VALUES
    (1, $a$(substring(cliente_id FROM 'CLI-(\d+)'))::int), 0) + 1 INTO n FROM cadastro WHERE cliente_id ~ 'CLI-\d+';$a$,
        $b$(substring(cliente_id FROM '^CLI-(\d{1,9})$'))::int), 0) + 1 INTO n FROM cadastro WHERE cliente_id ~ '^CLI-\d{1,9}$';$b$),
    (2, $a$  v_id := 'CLI-' || lpad(n::text, 3, '0');$a$,
        $b$  -- sql/313 (DEC-537): no mínimo 3 algarismos; o lpad corta o que passa do tamanho, por isso o tamanho cresce com o número.
  v_id := 'CLI-' || lpad(n::text, GREATEST(3, length(n::text)), '0');$b$)
  ) x(n, de, para) ORDER BY n LOOP
    IF (length(v) - length(replace(v, t.de, ''))) / length(t.de) <> 1 THEN RAISE EXCEPTION 'sql/313: o trecho % não apareceu uma vez na rx_cadastro_novo; nada foi mudado', t.n; END IF;
    v := replace(v, t.de, t.para);
  END LOOP;
  EXECUTE v;
END $troca$;
COMMENT ON FUNCTION rx_cadastro_novo(jsonb) IS 'A clínica nova do cadastro do site (sql/045, #72): o próximo CLI-<número> (no mínimo 3 algarismos, mais quando precisar: sql/313, DEC-537), com a trava de uma por vez; o e-mail que já tem linha devolve a linha. Quem usa: rx_conta_pedir_ind.';
