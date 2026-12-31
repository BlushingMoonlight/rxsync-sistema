SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/290 · Saem do banco as tabelas, as colunas e as chaves que ninguém lê (DEC-513).
-- APAGA DADO EM PRODUÇÃO: só entra com o ok do Jean e com o snapshot da Hostinger do dia (DEC-222).
-- O que é:
--   1) as duas funções da Central que ainda limpavam a foto do dia e os aparelhos do Face ID deixam de citá-las;
--   2) saem as tabelas indicadores_dia, central_github, crm_passagem_antes, central_aparelhos, conferencias_sql e central_recuperacao;
--   3) saem as colunas cadastro.aceite_novidades_texto e cadastro.onboarding_listas e as do app autenticador na central_acesso;
--   4) saem da config_segredos as chaves prosp_hmac (a prospecção) e central_totp_chave (o app autenticador).
-- Quem usa: ninguém. Pode rodar de novo: sim. Sem CASCADE: se algo ainda depender de uma delas, para com erro e nada muda.
-- Para com erro, dizendo quantas linhas achou, se houver algo nas duas colunas do cadastro, na central_aparelhos, na central_recuperacao ou
-- na conferencias_sql.
-- Voltar atrás: só pelo snapshot ou por uma cópia do banco (docs/copia-do-banco.md).
-- =====================================================================================================================
SET client_min_messages = warning;

DO $do$
DECLARE t record; v text; n bigint; v_tem text[] := '{}';
BEGIN
  -- O que tem de estar vazio. Na conferencias_sql, a contagem zerada (a de um banco montado do zero, nos testes) não conta.
  FOR t IN SELECT * FROM (VALUES
    ('cadastro', 'aceite_novidades_texto', $q$SELECT count(*) FROM cadastro WHERE COALESCE(aceite_novidades_texto, '') <> ''$q$),
    ('cadastro', 'onboarding_listas', $q$SELECT count(*) FROM cadastro WHERE COALESCE(onboarding_listas, '') <> ''$q$),
    ('central_aparelhos', 'id', 'SELECT count(*) FROM central_aparelhos'),
    ('central_recuperacao', 'id', 'SELECT count(*) FROM central_recuperacao'),
    ('conferencias_sql', 'id', 'SELECT count(*) FROM conferencias_sql WHERE dados::text ~ ''[1-9]''')
  ) AS x(tabela, coluna, conta) LOOP
    CONTINUE WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = t.tabela AND column_name = t.coluna);
    EXECUTE t.conta INTO n;
    IF n > 0 THEN v_tem := v_tem || (t.tabela || CASE WHEN t.coluna = 'id' THEN '' ELSE '.' || t.coluna END || ': ' || n); END IF;
  END LOOP;
  IF cardinality(v_tem) > 0 THEN RAISE EXCEPTION 'sql/290: era para estar vazio e não está (%); nada foi alterado.', array_to_string(v_tem, ', '); END IF;
  FOR t IN SELECT * FROM (VALUES
    ('rx_central_limpar()', $a$  DELETE FROM indicadores_dia WHERE dia < rx_central_hoje() - interval '25 months'; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('indicadores', n);
$a$, 'indicadores_dia'),
    ('rx_central_limpar()', $a$  -- sql/041: aparelhos com Face ID (sem uso desde o sql/048) 30 dias depois de desativados; 
  DELETE FROM central_aparelhos WHERE COALESCE(desativado_em, LEAST(vence_em, ultimo_uso_em + interval '30 days')) < now() - interval '30 days';
$a$, 'central_aparelhos '),
    ('rx_central_aparelhos_desativar(text)', $a$  UPDATE central_aparelhos SET desativado_em = now(), motivo_fim = p_motivo WHERE desativado_em IS NULL;
$a$, 'UPDATE central_aparelhos')
  ) AS x(funcao, sai, prova) LOOP
    v := pg_get_functiondef(t.funcao::regprocedure);
    IF strpos(v, t.sai) > 0 THEN EXECUTE replace(v, t.sai, '');
    ELSIF strpos(v, t.prova) > 0 THEN RAISE EXCEPTION 'sql/290: a % mudou; nada foi alterado.', t.funcao;
    END IF;
  END LOOP;
END $do$;

DROP TABLE IF EXISTS indicadores_dia;
DROP TABLE IF EXISTS central_github;
DROP TABLE IF EXISTS crm_passagem_antes;
DROP TABLE IF EXISTS central_aparelhos;
DROP TABLE IF EXISTS conferencias_sql;
DROP TABLE IF EXISTS central_recuperacao;

ALTER TABLE cadastro
  DROP COLUMN IF EXISTS aceite_novidades_texto,
  DROP COLUMN IF EXISTS onboarding_listas;
ALTER TABLE central_acesso
  DROP COLUMN IF EXISTS autenticador_em,
  DROP COLUMN IF EXISTS totp_segredo,
  DROP COLUMN IF EXISTS totp_pendente,
  DROP COLUMN IF EXISTS totp_pendente_em,
  DROP COLUMN IF EXISTS ultimo_passo_totp;

DELETE FROM config_segredos WHERE nome IN ('prosp_hmac', 'central_totp_chave');
