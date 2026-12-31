SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/305 · Sai o e-mail a quem parou o cadastro no meio, e a consulta à Maria antes dele; a Política 2026-12-v45 (DEC-528).
-- O e-mail (sql/153, DEC-303) nasceu desligado e nunca saiu: a Maria já fala com essas pessoas pelo WhatsApp.
-- O que é:
--   1) a trava: para com erro, sem mudar nada, se uma das duas chaves do e-mail estiver preenchida ou se uma das 3 tabelas tiver linha;
--   2) saem os trechos que liam a retomada_envios: na medição do cadastro (rx_central_cadastro_medicao: os "retomados" da semana e o
--      indicador "Parados que voltaram") e nas leituras do orquestrador (rx_leitura_clinica e rx_leitura_cadastros_parados: "retomadas");
--   3) saem 11 funções: rx_retomada_lote, _decidir, _gravar, _alerta, _email, _quando, _janela, _dia_util, _limpar, _parar e _maria_saiu, esta com o
--      gatilho dela na maria_bloqueados (guardava o resumo do e-mail só para o e-mail não sair). O "pare" dito à Maria continua na maria_bloqueados;
--   4) saem as tabelas retomada_envios, retomada_links e retomada_parar (vazias, pela trava), as chaves retomada_email e retomada_consulta_maria e a
--      marca do dia da limpeza (estado_workflows, 47_retomada). Sem o e-mail, nenhum link do "não quero receber" existe nem nasce;
--   5) a rx_politica_vigente na v45, com a v44 aceita de quem abriu a página antes da troca.
-- Fica: o aviso à Maria da conta sem WhatsApp (rx_retomada_maria_conectar, com a rx_retomada_etapa, a rx_retomada_inicio e a chave
--   retomada_maria_conectar).
-- A rx_retomada_limpar apagava também os dados do cadastro parado, mas só do que tinha linha na retomada_envios: nunca apagou ninguém.
-- Apaga dado: não (as tabelas que saem estão vazias, e a trava para se não estiverem). Nenhum e-mail sai por causa deste arquivo.
-- Quem usa: o 47, o 04 (a Central), o 07 (a leitura), o 20 e o 40 (a Política). Entra antes da página do rxsync-website, no mesmo dia.
-- Pode rodar de novo: sim. Sem CASCADE: se algo ainda depender do que sai, para com erro.
-- Voltar atrás: o sql/153 (as funções, a tabela e as chaves), com o trecho do sql/253 na rx_retomada_lote.
-- =====================================================================================================================
SET LOCAL client_min_messages = warning;

-- ============================================================ 1) a trava
DO $trava$
DECLARE t text; n bigint;
BEGIN
  IF EXISTS (SELECT 1 FROM central_config WHERE chave IN ('retomada_email', 'retomada_consulta_maria') AND btrim(COALESCE(valor, '')) <> '') THEN
    RAISE EXCEPTION 'sql/305: o e-mail da retomada ou a consulta à Maria está ligado na central_config; nada foi mudado';
  END IF;
  FOREACH t IN ARRAY ARRAY['retomada_envios', 'retomada_links', 'retomada_parar'] LOOP
    CONTINUE WHEN to_regclass('public.' || t) IS NULL;
    EXECUTE format('LOCK TABLE public.%I IN ACCESS EXCLUSIVE MODE', t);
    EXECUTE format('SELECT count(*) FROM public.%I', t) INTO n;
    IF n > 0 THEN RAISE EXCEPTION 'sql/305: a % tem % linha(s), e devia estar vazia; nada foi mudado', t, n; END IF;
  END LOOP;
END $trava$;

-- ============================================================ 2) os trechos que saem das funções que ficam
-- Cada linha: a função, o trecho que sai e o que entra no lugar. Função que não cita mais a retomada já foi refeita: passa.
DO $troca$
DECLARE f text; t record; v text;
BEGIN
  FOREACH f IN ARRAY ARRAY['rx_central_cadastro_medicao(integer)', 'rx_leitura_clinica(text)', 'rx_leitura_cadastros_parados()'] LOOP
    v := pg_get_functiondef(f::regprocedure);
    CONTINUE WHEN v !~ 'retomad[ao]';
    FOR t IN SELECT * FROM (VALUES
      (1, 'rx_central_cadastro_medicao(integer)', $a$ AS m_pago,
           (SELECT min(r.criado_em) FROM retomada_envios r WHERE r.cliente_id = c.cliente_id AND r.fase = 'lead' AND r.resultado = 'enviado') AS m_retomada$a$, ' AS m_pago'),
      (2, 'rx_central_cadastro_medicao(integer)', $a$ AS codigos_usados,
           count(*) FILTER (WHERE m_retomada IS NOT NULL) AS retomados,
           count(*) FILTER (WHERE m_retomada IS NOT NULL AND conta AND COALESCE(m_conta, em) > m_retomada) AS retomados_voltaram$a$, ' AS codigos_usados'),
      (3, 'rx_central_cadastro_medicao(integer)', $a$ AS pagaram, COALESCE(sum(retomados), 0) AS retomados,
           COALESCE(sum(retomados_voltaram), 0) AS retomados_voltaram, count(*) AS semanas$a$, $b$ AS pagaram, count(*) AS semanas$b$),
      (4, 'rx_central_cadastro_medicao(integer)', $a$
                 'retomados', retomados, 'retomados_voltaram', retomados_voltaram,$a$, ''),
      (5, 'rx_central_cadastro_medicao(integer)', $a$, 'meta', 6),
                   jsonb_build_object('id', 'retomada', 'nome', 'Parados que voltaram', 'parte', r.retomados_voltaram, 'total', r.retomados, 'meta', 10)),$a$, $b$, 'meta', 6)),$b$),
      (6, 'rx_leitura_clinica(text)', $a$
    'retomadas', rx_leitura_linhas('retomada_envios', 'cliente_id', v_cli, 'criado_em DESC', 10),$a$, ''),
      (7, 'rx_leitura_cadastros_parados()', $a$ LIMIT 1),
           'retomadas', (SELECT jsonb_build_object('vezes', count(*), 'ultima_em', max(r.criado_em)) FROM retomada_envios r WHERE r.cliente_id = c.cliente_id))$a$, ' LIMIT 1))')
    ) x(n, fn, sai, entra) WHERE x.fn = f ORDER BY n LOOP
      IF (length(v) - length(replace(v, t.sai, ''))) / length(t.sai) <> 1 THEN
        RAISE EXCEPTION 'sql/305: o trecho % não apareceu uma vez na %; nada foi mudado', t.n, f;
      END IF;
      v := replace(v, t.sai, t.entra);
    END LOOP;
    IF v ~ 'retomad[ao]' THEN RAISE EXCEPTION 'sql/305: a % ainda cita a retomada; nada foi mudado', f; END IF;
    EXECUTE v;
  END LOOP;
END $troca$;
COMMENT ON FUNCTION rx_central_cadastro_medicao(int) IS 'A medição do cadastro progressivo por coorte de semana (sql/155, DEC-304; o plano, seção 6): começou (o primeiro código pedido), conta, WhatsApp em 24 horas, primeira resposta em 7 dias, plano, pagou e os códigos; e o resumo das 4 últimas semanas fechadas com as metas. Os "parados que voltaram" saíram com o e-mail da retomada (sql/305, DEC-528). Quem usa: rx_central_tela_funil.';
COMMENT ON FUNCTION rx_leitura_clinica(text) IS 'A leitura do orquestrador (sql/194, DEC-353; sem as retomadas desde o sql/305, DEC-528): o estado de uma clínica pelo código (CLI-NNN): o cadastro sem as colunas secretas, o teste aberto, o WhatsApp, as contagens de uso, os marcos, as integrações e os últimos avisos.';
COMMENT ON FUNCTION rx_leitura_cadastros_parados() IS 'A leitura do orquestrador (sql/194, DEC-353; sem as retomadas desde o sql/305, DEC-528): o cadastro que não chegou ao go-live (sem a interna, a cancelada, a apagada e o teste encerrado), com o último marco, o mais parado primeiro.';

-- ============================================================ 3) as funções que saem
DROP TRIGGER IF EXISTS retomada_maria_saiu_gatilho ON maria_bloqueados;
DROP FUNCTION IF EXISTS rx_retomada_maria_saiu();
DROP FUNCTION IF EXISTS rx_retomada_lote(integer);
DROP FUNCTION IF EXISTS rx_retomada_limpar();
DROP FUNCTION IF EXISTS rx_retomada_parar(text);
DROP FUNCTION IF EXISTS rx_retomada_decidir(bigint, jsonb);
DROP FUNCTION IF EXISTS rx_retomada_gravar(bigint, text);
DROP FUNCTION IF EXISTS rx_retomada_alerta();
DROP FUNCTION IF EXISTS rx_retomada_email(text, text, text);
DROP FUNCTION IF EXISTS rx_retomada_quando(timestamptz, integer);
DROP FUNCTION IF EXISTS rx_retomada_janela(timestamptz);
DROP FUNCTION IF EXISTS rx_retomada_dia_util(date);

-- ============================================================ 4) as tabelas vazias, as duas chaves e a marca do dia
DROP TABLE IF EXISTS retomada_envios, retomada_links, retomada_parar;
DELETE FROM estado_workflows WHERE workflow = '47_retomada';
DELETE FROM central_config WHERE chave IN ('retomada_email', 'retomada_consulta_maria');
COMMENT ON FUNCTION rx_retomada_etapa(text) IS 'Onde o cadastro parou: conta, clinica, whatsapp ou vazio (sql/153, DEC-303). Quem usa: rx_retomada_maria_conectar.';
COMMENT ON FUNCTION rx_teste_espera_inicio(cadastro) IS 'A clínica em teste que ainda não foi ao ar, com o teste marcado na Central para contar da volta e a volta ainda por vir: o aviso à Maria não cobra o WhatsApp dela (sql/253, DEC-451).';

-- ============================================================ 5) a Política v45
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v45', 'aceitas', '["2026-12-v44", "2026-12-v45"]'::jsonb);
$$;
COMMENT ON FUNCTION rx_politica_vigente() IS 'A Política de Privacidade vigente (sql/138, DEC-285; as versões, cada uma no SQL dela: a v43 no sql/276, a v44 no sql/284, a v45 no sql/305, DEC-528): a versão e as que as páginas ainda podem mandar (a anterior, de quem abriu a página antes da troca). Muda junto com a próxima versão da Política, num SQL novo. Quem usa: rx_conta_pedir e rx_mini_teste_criar.';
