-- sql/107: sai do banco a demonstração sob medida do antigo cliente, com as 5 tabelas e as 8 funções demo_* (DEC-221, par 3 da #267).
-- O que é, em 3 passos, nesta ordem:
--   1) a rx_limpeza_prazos (workflow 03, todo dia às 3h13) é recriada SEM a chamada à demo_limpar. Mesma assinatura
--      (sem argumentos) e o mesmo tipo de retorno (jsonb); o objeto devolvido só perde a chave "demo". Ninguém lê essa
--      chave: o nó "Apagar prazos do sistema" só confere que a consulta deu certo. Cópia do sql/067 (a versão valendo);
--      só a linha do RETURN muda;
--   2) saem as 8 funções demo_*, primeiro as que chamam as outras (demo_limpar, demo_gravar_eventos, demo_salvar,
--      demo_ler) e depois as auxiliares (demo_texto, demo_codigo, demo_usuario, demo_ip_resumo);
--   3) saem as 5 tabelas demo_* (os índices, as chaves e as sequências delas saem junto, por serem da própria tabela).
--   Sem CASCADE: se algo fora das demo_* ainda dependesse delas, o DROP falharia e nada seria aplicado.
--   Os dados não são exportados (decisão do Jean, DEC-221): escopos salvos, respostas do questionário, registro de uso e a
--   chave de leitura do datalog (demo_config) somem com as tabelas.
-- Rastreio de 30/11/2026, no banco-modelo com todos os sql/ até o 106: nenhuma visão, gatilho, chave estrangeira, política
--   ou permissão própria aponta para as demo_*; a única função de fora que as cita é a rx_limpeza_prazos (passo 1). O
--   workflow 42, que gravava nelas, saiu no par 2 (#287) e foi apagado no n8n; nenhum outro workflow nem script as cita.
-- Fica tudo do plano Enterprise e da API: workflows 26 a 28, api_chaves, rx_plano_enterprise, Central › API (Enterprise).
-- Quem usa: o workflow 03 (rx_limpeza_prazos).
-- Pode rodar de novo sem problema: CREATE OR REPLACE e DROP ... IF EXISTS; a conferência do fim vale nas duas vezes.
-- Revert: não tem (os dados não voltam). Para só a função, rodar a rx_limpeza_prazos do sql/067 depois de recriar a
--   demo_limpar do sql/059.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) rx_limpeza_prazos sem a demo_limpar
-- Prazos do sistema que o workflow 03 apaga todo dia.
-- (cópia do sql/067; sql/107: sai a chave "demo", com a demo_limpar)
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int; v_cad int; v_cham int;
BEGIN
  DELETE FROM pacientes_exclusoes x
   WHERE x.excluido_em < now() - interval '5 years'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = x.cliente_id
                      AND (btrim(COALESCE(c.status, '')) <> 'Dados apagados' OR COALESCE(rx_data_segura(c.expurgo_em), v_hoje) > v_hoje - interval '5 years'));
  GET DIAGNOSTICS n = ROW_COUNT;
  -- Os pedidos de envio das conversas (#67, sql/059): 12 meses, como o registro da Central.
  DELETE FROM conversas_envios WHERE pedido_em < now() - interval '12 months';
  -- sql/062 (N-35): o mini teste do site (telefone e conversa do visitante) sai 90 dias depois, todo dia, como diz a
  -- Política; antes, só saía quando alguém criava um teste novo.
  DELETE FROM mini_teste WHERE criado_em < now() - interval '90 days';
  GET DIAGNOSTICS v_mini = ROW_COUNT;
  -- sql/065 (#190, DEC-168): os dados pessoais do cadastro, 5 anos depois do fim do contrato ou do teste.
  v_cad := rx_cadastro_cinco_anos();
  -- sql/067 (S3): os chamados de "Precisam de você" saem 30 dias depois, e na hora em que a clínica fica com os dados apagados.
  DELETE FROM atendimento_chamados h WHERE h.criado_em < now() - interval '30 days'
     OR EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = h.cliente_id AND btrim(COALESCE(c.status, '')) = 'Dados apagados');
  GET DIAGNOSTICS v_cham = ROW_COUNT;
  -- sql/107 (DEC-221): sai a chave "demo" (a limpeza da demonstração saiu com as tabelas dela).
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'chamados', v_cham);
END $$;
COMMENT ON FUNCTION rx_limpeza_prazos() IS 'Prazos do sistema que o workflow 03 apaga todo dia: exclusões do titular (5 anos), pedidos de envio das conversas (12 meses), mini teste (90 dias), cadastro 5 anos depois do fim e chamados de "Precisam de você" (30 dias). sql/059, 062, 065, 067; sql/107 (DEC-221): sem a demo_limpar.';

-- ============================================================ 2) as 8 funções demo_* (sem CASCADE)
-- Primeiro as que chamam as outras; depois as auxiliares.
DROP FUNCTION IF EXISTS demo_limpar();
DROP FUNCTION IF EXISTS demo_gravar_eventos(jsonb, text, text);
DROP FUNCTION IF EXISTS demo_salvar(jsonb, text, text);
DROP FUNCTION IF EXISTS demo_ler(text);
DROP FUNCTION IF EXISTS demo_texto(text, integer);
DROP FUNCTION IF EXISTS demo_codigo(text);
DROP FUNCTION IF EXISTS demo_usuario(text);
DROP FUNCTION IF EXISTS demo_ip_resumo(text);

-- ============================================================ 3) as 5 tabelas demo_* (sem CASCADE)
-- Nenhuma tem chave estrangeira para outra; a ordem segue a do próprio sql/025 (eventos primeiro, config por último).
DROP TABLE IF EXISTS demo_eventos;
DROP TABLE IF EXISTS demo_dispositivos;
DROP TABLE IF EXISTS demo_escopo;
DROP TABLE IF EXISTS demo_respostas;
DROP TABLE IF EXISTS demo_config;

-- ============================================================ 4) conferência (desfaz tudo se falhar)
-- O arquivo inteiro roda numa transação: um RAISE EXCEPTION aqui desfaz os passos 1 a 3 e nada vai ao ar.
DO $$
DECLARE v_sobra text;
BEGIN
  SELECT string_agg(c.relname, ', ' ORDER BY c.relname) INTO v_sobra
    FROM pg_class c JOIN pg_namespace s ON s.oid = c.relnamespace
   WHERE s.nspname = 'public' AND c.relname LIKE 'demo\_%';
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/107: sobrou tabela, índice ou sequência demo_*: %. Nada foi aplicado.', v_sobra; END IF;

  SELECT string_agg(p.oid::regprocedure::text, ', ' ORDER BY 1) INTO v_sobra
    FROM pg_proc p JOIN pg_namespace s ON s.oid = p.pronamespace
   WHERE s.nspname = 'public' AND p.proname LIKE 'demo\_%';
  IF v_sobra IS NOT NULL THEN RAISE EXCEPTION 'sql/107: sobrou função demo_*: %. Nada foi aplicado.', v_sobra; END IF;

  -- O plano Enterprise e a API continuam.
  IF to_regclass('public.api_chaves') IS NULL THEN
    RAISE EXCEPTION 'sql/107: a tabela api_chaves não existe (a API Enterprise fica). Nada foi aplicado.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace s ON s.oid = p.pronamespace
                  WHERE s.nspname = 'public' AND p.proname = 'rx_plano_enterprise') THEN
    RAISE EXCEPTION 'sql/107: a função rx_plano_enterprise não existe (o plano Enterprise fica). Nada foi aplicado.';
  END IF;

  -- A limpeza do workflow 03 continua: mesma assinatura, retorno jsonb e sem citar as demo_*.
  IF to_regprocedure('public.rx_limpeza_prazos()') IS NULL THEN
    RAISE EXCEPTION 'sql/107: a função rx_limpeza_prazos() não existe (o workflow 03 a chama todo dia). Nada foi aplicado.';
  END IF;
  IF (SELECT prorettype FROM pg_proc WHERE oid = to_regprocedure('public.rx_limpeza_prazos()')) <> 'jsonb'::regtype THEN
    RAISE EXCEPTION 'sql/107: a rx_limpeza_prazos() não devolve mais jsonb. Nada foi aplicado.';
  END IF;
  IF (SELECT prosrc FROM pg_proc WHERE oid = to_regprocedure('public.rx_limpeza_prazos()')) ~ 'demo_' THEN
    RAISE EXCEPTION 'sql/107: a rx_limpeza_prazos() ainda cita uma demo_*. Nada foi aplicado.';
  END IF;
END $$;
