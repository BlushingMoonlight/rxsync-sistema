SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/287 · Quem sai do teste sem nunca ter pago é lead, não cliente que saiu (DEC-504).
-- O que é: quem apagava a conta no teste ia a Clientes › Saíram, fechado e frio, e ninguém via. Agora fica aberto em Leads, na coluna
--   "Saiu do teste", com o que houve, o dia e até onde chegou.
--   1) rx_clinica_saida: a única conta de quem saiu do teste sem pagar (apagou_conta, teste_acabou ou cancelou), de quando e até onde
--      chegou. Quem já pagou nunca entra: segue em Clientes › Saíram;
--   2) crm_leads: o último retrato da saída, se ela já foi vista e a ação que nasceu dela; rx_crm_coluna_saida: a coluna de quem saiu
--      (saiu_teste; conversa, se respondeu ou o Jean moveu; perdido, se o Jean marcou, se a pessoa disse não ou em 30 dias sem resposta);
--   3) rx_crm_saidas_novas: a ação da Maria (perguntar o que faltou, uma vez) só de quem sai daqui em diante; quem pediu para não ser
--      procurado, não aceitou o WhatsApp ou já disse não fica sem ação;
--   4) rx_crm_saida_prazo: no dia em que os dados da conta saem, quem voltou a conversar fica como contato da Maria (6 meses do último
--      contato), sem a conta; os outros saem do CRM, e fica só a conta de quantos foram (crm_saidas), sem nenhum dado;
--   5) o cliente.cancelamento leva até onde a clínica chegou; o do teste que acabou espera a chave maria_teste_acabou (NAO);
--   6) rx_saida_avisos: um aviso só ao Jean. De quem apagou a conta, quem avisa é a Maria, e ela diz isso na resposta (jean_avisado = true, no
--      primeiro nível do JSON). Sem isso, ou com 5 minutos na fila, o 44 avisa pelo 02 (o e-mail, o aparelho e a Central). O teste que acabou não vai a ela: é sempre o 44;
--      O e-mail que passa na frente do evento tira dele o avisar_jean (um aviso só), a Maria não pergunta, e o passo fica com o Jean;
--   7) cadastro_voltou: a conta que volta (o teste estendido) anula a exclusão confirmada, e a próxima saída é nova;
--   8) quem já saiu muda de coluna agora, com o passo do Jean, sem pergunta da Maria, aviso nem mensagem.
-- NÃO muda: a relação, a etapa_codigo, o valor, a previsão, a receita, a taxa real das etapas e o prazo de apagar os dados.
-- Quem usa: o 04 (a Central), o 42, o 43 e o 44. Funções mudadas só no trecho (também a rx_maria_saida_lote e a rx_maria_saida_resultado): um SQL futuro parte da versão do banco.
-- rx_leitura: saida_codigo não é segredo (a palavra do que houve).
-- rx_leitura: codigo não é segredo (a mesma palavra, na saida_avisos).
-- Pode rodar de novo: sim. Apaga dado: não (a linha do lead já saía junto com a conta, no mesmo prazo).
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) quem saiu, quando e até onde chegou
CREATE OR REPLACE FUNCTION rx_clinica_ate_onde(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN btrim(COALESCE(c.data_golive, '')) <> '' THEN 'no_ar'
              WHEN btrim(COALESCE(c.instancia_evolution, '')) <> '' THEN 'whatsapp'
              WHEN btrim(COALESCE(c.onboarding_status, '')) = 'Concluido' THEN 'cadastro' ELSE 'conta' END;
$$;
COMMENT ON FUNCTION rx_clinica_ate_onde(cadastro) IS 'Até onde a clínica chegou: conta (só criou), cadastro (preencheu "Sobre a clínica"), whatsapp (começou a conectar) ou no_ar (sql/287, DEC-504).';

CREATE OR REPLACE FUNCTION rx_clinica_saida(c cadastro) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN s.codigo IS NULL THEN NULL ELSE jsonb_build_object('codigo', s.codigo, 'em', s.em, 'saiu_em', LEAST(s.saiu_em, now()), 'ate_onde', rx_clinica_ate_onde(c)) END
    FROM (SELECT (SELECT max(e.confirmado_em) FROM conta_exclusoes e WHERE e.cliente_id = c.cliente_id AND e.confirmado_em IS NOT NULL AND e.anulado_em IS NULL AND e.caso IN ('teste', 'sem_golive')) AS apagou,
                 rx_central_dia(c.trial_fim) AS fim, rx_central_dia(c.teste_encerrado_em) AS encerrou, rx_central_dia(c.cancelar_em) AS cancelou, btrim(COALESCE(c.status, '')) AS st) x
    CROSS JOIN LATERAL (SELECT
      CASE WHEN x.apagou IS NOT NULL THEN 'apagou_conta' WHEN x.st = 'Teste encerrado' THEN 'teste_acabou' WHEN x.st = 'Cancelado' OR x.cancelou <= rx_central_hoje() THEN 'cancelou' END AS codigo,
      CASE WHEN x.apagou IS NOT NULL THEN (x.apagou AT TIME ZONE 'America/Sao_Paulo')::date WHEN x.st = 'Teste encerrado' THEN COALESCE(x.fim, x.encerrou) ELSE COALESCE(x.cancelou, x.fim) END AS em,
      CASE WHEN x.apagou IS NOT NULL THEN x.apagou WHEN x.st = 'Teste encerrado' THEN COALESCE(GREATEST(x.fim + 1, x.encerrou), rx_central_hoje())::timestamp AT TIME ZONE 'America/Sao_Paulo'
           ELSE COALESCE(x.cancelou, x.fim, rx_central_hoje())::timestamp AT TIME ZONE 'America/Sao_Paulo' END AS saiu_em) s
   WHERE rx_clinica_nos_totais(c) AND NOT rx_clinica_ja_pagou(c) AND btrim(COALESCE(c.data_aceite, '')) <> '' AND x.st NOT IN ('Lead sem aceite', 'Excluir agora', 'Dados apagados')
     AND (x.st = 'Teste encerrado' OR rx_clinica_etapa_codigo(c) = 'perdido');
$$;
COMMENT ON FUNCTION rx_clinica_saida(cadastro) IS 'A clínica que saiu sem nunca ter pago (sql/287, DEC-504): {codigo: apagou_conta, teste_acabou ou cancelou; em: o dia; saiu_em: a hora; ate_onde}. Nula para quem está ativa, já pagou, é interna ou de teste, ou já teve os dados apagados. A única conta de "saiu do teste".';

CREATE OR REPLACE FUNCTION rx_saida_apagar_em(c cadastro) RETURNS date LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT max(e.apagar_em) FROM conta_exclusoes e WHERE e.cliente_id = c.cliente_id AND e.confirmado_em IS NOT NULL AND e.anulado_em IS NULL AND e.caso IN ('teste', 'sem_golive')),
                  CASE WHEN btrim(COALESCE(c.status, '')) = 'Teste encerrado' THEN rx_teste_ultimo_dia(c) + 15 ELSE rx_central_dia(c.cancelar_em) + 15 END);
$$;
COMMENT ON FUNCTION rx_saida_apagar_em(cadastro) IS 'A partir de que dia os dados da conta de quem saiu do teste são apagados, para a ficha do lead (sql/287, DEC-504). Só mostra: quem apaga são o 25 e o 31.';

-- Nossa clínica de teste, ou uma chamada "Clínica Teste", aparece mas não gera ação, aviso nem mensagem.
CREATE OR REPLACE FUNCTION rx_saida_avisa(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_clinica_nos_totais(c) AND NOT rx_texto_busca(concat_ws(' ', c.nome_exibicao, c._nome_fantasia, c.razao_social)) ~ '\mclinica (de )?teste\M';
$$;
COMMENT ON FUNCTION rx_saida_avisa(cadastro) IS 'Se a saída desta clínica gera ação da Maria e aviso ao Jean: nunca a interna, a de teste nem a "Clínica Teste" (sql/287, DEC-504).';

-- A saída sai do quadro de Clientes. Quem já pagou segue igual.
DO $patch$
DECLARE v_def text := pg_get_functiondef('rx_clinica_coluna(cadastro)'::regprocedure);
        v_velho text := 'btrim(COALESCE(c.data_aceite, '''')) = '''' THEN NULL'; v_novo text := 'btrim(COALESCE(c.data_aceite, '''')) = '''' OR rx_clinica_saida(c) IS NOT NULL THEN NULL   -- sql/287: saiu sem pagar, é lead';
BEGIN
  IF position('sql/287' IN v_def) = 0 THEN
    IF (length(v_def) - length(replace(v_def, v_velho, ''))) / length(v_velho) <> 1 THEN RAISE EXCEPTION 'sql/287: o trecho não apareceu uma vez na rx_clinica_coluna; nada foi mudado'; END IF;
    EXECUTE replace(v_def, v_velho, v_novo);
  END IF;
END $patch$;

-- A exclusão confirmada vale enquanto a conta está encerrada. A conta voltou (o "Estender o teste" da Central, por exemplo): ela é anulada, e a
-- saída seguinte é nova, com a data nova e o aviso dela. Só de quem nunca foi ao ar pagando (teste e sem_golive).
CREATE OR REPLACE FUNCTION rx_clinica_encerrada(p_status text, p_cancelar_em text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT btrim(COALESCE(p_status, '')) IN ('Teste encerrado', 'Cancelado', 'Excluir agora', 'Dados apagados') OR btrim(COALESCE(p_cancelar_em, '')) <> '';
$$;
COMMENT ON FUNCTION rx_clinica_encerrada(text, text) IS 'Se a conta está encerrada, ou com o encerramento marcado, pelo status e pelo cancelar_em (sql/287, DEC-504).';
CREATE OR REPLACE FUNCTION rx_cadastro_voltou() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  UPDATE conta_exclusoes e SET anulado_em = now() WHERE e.cliente_id = NEW.cliente_id AND e.confirmado_em IS NOT NULL AND e.anulado_em IS NULL AND e.caso IN ('teste', 'sem_golive');
  DELETE FROM saida_avisos a WHERE a.cliente_id = NEW.cliente_id;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_cadastro_voltou() IS 'A conta encerrada voltou: anula a exclusão confirmada do teste e esquece o aviso da saída de antes (sql/287, DEC-504).';
DROP TRIGGER IF EXISTS cadastro_voltou ON cadastro;
CREATE TRIGGER cadastro_voltou AFTER UPDATE ON cadastro FOR EACH ROW
  WHEN (rx_clinica_encerrada(OLD.status, OLD.cancelar_em) AND NOT rx_clinica_encerrada(NEW.status, NEW.cancelar_em)) EXECUTE FUNCTION rx_cadastro_voltou();
COMMENT ON COLUMN conta_exclusoes.anulado_em IS 'Anulado por um pedido novo, ou porque a conta voltou depois de confirmado (sql/287, DEC-504).';
-- As que já voltaram antes daqui.
UPDATE conta_exclusoes e SET anulado_em = now() FROM cadastro c WHERE c.cliente_id = e.cliente_id AND e.confirmado_em IS NOT NULL AND e.anulado_em IS NULL AND e.caso IN ('teste', 'sem_golive')
   AND NOT rx_clinica_encerrada(c.status, c.cancelar_em);

-- ============================================================ 2) o CRM
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS saida_codigo text;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS saida_ate text;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS saiu_em timestamptz;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS saida_vista_em timestamptz;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS saida_acao_id bigint;
COMMENT ON COLUMN crm_leads.saida_codigo IS 'Saiu do teste sem pagar: apagou_conta, teste_acabou ou cancelou; vazio fora disso. O último retrato da rx_clinica_saida (sql/287, DEC-504).';
COMMENT ON COLUMN crm_leads.saida_ate IS 'Até onde chegou antes de sair: conta, cadastro, whatsapp ou no_ar (sql/287, DEC-504).';
COMMENT ON COLUMN crm_leads.saiu_em IS 'Quando saiu do teste (sql/287, DEC-504).';
COMMENT ON COLUMN crm_leads.saida_vista_em IS 'Quando a rx_crm_saidas_novas tratou a saída, uma vez; vazio de novo se a conta volta (sql/287, DEC-504).';
COMMENT ON COLUMN crm_leads.saida_acao_id IS 'O número da ação que nasceu da saída (perguntar o que faltou): sai sozinha depois da pergunta ou da resposta (sql/287, DEC-504).';
COMMENT ON COLUMN crm_leads.coluna IS 'A coluna do quadro, em código. Leads: chegou, contatado, conversa, proposta, conta, saiu_teste (sql/287), perdido. Clientes: teste, implantacao, ativo, atraso, saiu (sql/285, DEC-496). Não é a etapa_codigo, que vale para a previsão.';
COMMENT ON TABLE crm_saidas IS 'Quantas pessoas saíram do CRM por dia, só o número, sem pessoa: parou (pediu para não chamar, sql/273, DEC-485) e teste_encerrado (saiu do teste e os dados da conta foram apagados, sql/287, DEC-504).';

CREATE OR REPLACE FUNCTION rx_crm_coluna_saida(p_saiu timestamptz, p_perda timestamptz, p_reaberto timestamptz, p_mao text, p_mao_em timestamptz, p_conversou timestamptz, p_proposta timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN p_perda >= p_saiu THEN 'perdido'
              WHEN GREATEST(p_mao_em, p_conversou, p_proposta) > p_saiu THEN rx_crm_coluna(CASE WHEN p_mao_em > p_saiu THEN p_mao END, p_mao_em, 'chegou', NULL,
                     CASE WHEN p_conversou > p_saiu THEN p_conversou END, CASE WHEN p_proposta > p_saiu THEN p_proposta END)
              WHEN now() > GREATEST(p_saiu, p_reaberto) + interval '30 days' THEN 'perdido'
              ELSE 'saiu_teste' END;
$$;
COMMENT ON FUNCTION rx_crm_coluna_saida(timestamptz, timestamptz, timestamptz, text, timestamptz, timestamptz, timestamptz) IS 'A coluna de quem saiu do teste sem pagar: saiu_teste; o que a pessoa ou o Jean fez depois da saída anda o cartão; perdido se foi marcado depois dela ou em 30 dias sem resposta (sql/287, DEC-504). O que aconteceu antes da saída não conta.';

DO $patch$
DECLARE
  t text[]; v_def text;
  trocas text[][] := ARRAY[
    ARRAY['rx_crm_pessoas(bigint)', 'THEN rx_clinica_coluna(q.c) END AS da_conta,', 'THEN rx_clinica_coluna(q.c) END AS da_conta, CASE WHEN (q.c).cliente_id IS NOT NULL THEN rx_clinica_saida(q.c) END AS saida,   -- sql/287
          '],
    ARRAY['rx_crm_pessoas(bigint)', 'SELECT x.*, CASE WHEN x.conta THEN COALESCE(rx_relacao(x.c), ''lead'')', 'SELECT x.*, (x.saida->>''saiu_em'')::timestamptz AS saiu, CASE WHEN x.conta THEN COALESCE(rx_relacao(x.c), ''lead'')'],
    -- quente na semana em que saiu, ou se voltou a conversar; morno até ir a Perdidos
    ARRAY['rx_crm_pessoas(bigint)', 'CASE WHEN z.etapa = ''perdido'' THEN ''frio'' WHEN', 'CASE WHEN z.saiu > now() - interval ''30 days'' AND NOT COALESCE(z.perda_em >= z.saiu, false) THEN CASE WHEN z.conversou > z.saiu OR (z.saiu > now() - interval ''7 days'' AND z.perda_em IS NULL) THEN ''quente'' ELSE ''morno'' END   -- sql/287
              WHEN z.etapa = ''perdido'' THEN ''frio'' WHEN'],
    ARRAY['rx_crm_pessoas(bigint)', 'CASE WHEN z.da_conta IS NOT NULL THEN z.da_conta WHEN', 'CASE WHEN z.da_conta IS NOT NULL THEN z.da_conta
              WHEN z.saiu IS NOT NULL THEN rx_crm_coluna_saida(z.saiu, z.perda_em, (z.l).reaberto_em, (z.l).coluna_mao, (z.l).coluna_mao_em, z.conversou, GREATEST((z.l).proposta_em, CASE WHEN z.conversou > z.saiu THEN (z.l).proposta_fato_em END))   -- sql/287
              WHEN'],
    ARRAY['rx_crm_pessoas(bigint)', 'CASE WHEN z.da_conta IS NULL THEN ''[]'' ELSE', 'CASE WHEN z.saida IS NOT NULL THEN jsonb_build_array((z.saida - ''saiu_em'') || CASE WHEN z.escreveu > z.saiu THEN ''{"perguntou": true}'' ELSE ''{}'' END::jsonb)   -- sql/287
              WHEN z.da_conta IS NULL THEN ''[]'' ELSE'],
    ARRAY['rx_crm_publicar(bigint,boolean)', 'cartao = v_cartao, ', 'cartao = v_cartao,
           saida_codigo = CASE WHEN k.cliente_id IS NOT NULL THEN x.s->>''codigo'' END, saida_ate = CASE WHEN k.cliente_id IS NOT NULL THEN x.s->>''ate_onde'' END, saiu_em = CASE WHEN k.cliente_id IS NOT NULL THEN (x.s->>''saiu_em'')::timestamptz END,   -- sql/287
          '],
    ARRAY['rx_crm_publicar(bigint,boolean)', 'THEN k.versao + 1 ELSE k.versao END
     WHERE k.id = p.id;', 'THEN k.versao + 1 ELSE k.versao END
      FROM (SELECT rx_clinica_saida(p.c) AS s) x WHERE k.id = p.id;'],
    -- o quadro
    ARRAY['rx_crm_quadro(jsonb)', '''conversa'', ''proposta'', ''conta'', ''teste'', ''implantacao'') THEN GREATEST', '''conversa'', ''proposta'', ''conta'', ''saiu_teste'', ''teste'', ''implantacao'') THEN GREATEST'],
    ARRAY['rx_crm_quadro(jsonb)', 't.coluna <> ''perdido'' AND t.parado >= 5', 't.coluna NOT IN (''perdido'', ''saiu_teste'') AND t.parado >= 5'],
    ARRAY['rx_crm_quadro(jsonb)', '''proposta'', ''conta''] ELSE', '''proposta'', ''conta'', ''saiu_teste''] ELSE'],
    ARRAY['rx_crm_quadro(jsonb)', 'jsonb_build_object(''codigo'', m.codigo, ''n'', m.n) ORDER BY m.n DESC, m.codigo), ''[]'') FROM (
         SELECT b.motivo_codigo AS codigo, count(*) AS n FROM b WHERE b.coluna = v_fora GROUP BY 1 UNION ALL SELECT ''parou'', v_saidas WHERE v_saidas > 0) m)',
          'jsonb_build_object(''codigo'', m.codigo, ''n'', m.n) ORDER BY m.n DESC, m.codigo), ''[]'') FROM (SELECT u.codigo, sum(u.n) AS n FROM (   -- sql/287: cada motivo com o seu
         SELECT b.motivo_codigo AS codigo, count(*) AS n FROM b WHERE b.coluna = v_fora GROUP BY 1 UNION ALL SELECT s.motivo, s.n FROM crm_saidas s WHERE v_quadro = ''leads'' AND s.dia > v_hoje - 365) u GROUP BY 1) m)'],
    ARRAY['rx_central_crm(text,text,jsonb,text,text)', '''proposta'', ''conta'', ''perdido'']', '''proposta'', ''conta'', ''saiu_teste'', ''perdido'']'],
    ARRAY['rx_central_crm(text,text,jsonb,text,text)', 'FROM (SELECT motivo_codigo AS k, count(*) AS n FROM x WHERE relacao = ''lead'' AND NOT aberto GROUP BY 1 UNION ALL SELECT ''parou'', n FROM s WHERE n > 0) m)',
          'FROM (SELECT u.k, sum(u.n) AS n FROM (SELECT motivo_codigo AS k, count(*) AS n FROM x WHERE relacao = ''lead'' AND NOT aberto GROUP BY 1 UNION ALL SELECT z.motivo, z.n FROM crm_saidas z WHERE z.dia > v_hoje - 365) u GROUP BY 1) m)'],
    ARRAY['rx_central_crm(text,text,jsonb,text,text)', '''conta'', ''teste'', ''implantacao'', ''ativo'', ''atraso'', ''saiu'') THEN ''A conta', '''conta'', ''saiu_teste'', ''teste'', ''implantacao'', ''ativo'', ''atraso'', ''saiu'') THEN ''A conta'],
    ARRAY['rx_central_crm(text,text,jsonb,text,text)', 'IF p.etapa_codigo <> ''perdido'' THEN RETURN', 'IF p.etapa_codigo <> ''perdido'' AND p.coluna <> ''perdido'' THEN RETURN'],
    ARRAY['rx_crm_precisa(crm_leads,text,text,timestamp with time zone)', 'WHEN l.dono = ''jean'' THEN COALESCE(l.jean_motivo,', 'WHEN l.dono = ''jean'' AND l.jean_motivo = ''saiu_do_teste'' THEN NULL   -- sql/287: é o passo dele, não uma urgência
    WHEN l.dono = ''jean'' THEN COALESCE(l.jean_motivo,'],
    ARRAY['rx_central_crm(text,text,jsonb,text,text)', '''apagar_em'', p.apagar_em,', '''apagar_em'', COALESCE(p.apagar_em, CASE WHEN l.saida_codigo IS NOT NULL AND NOT COALESCE(l.conversou_em > l.saiu_em, false) THEN rx_saida_apagar_em(p.c) END),'],
    -- a Lista conta igual ao Quadro: em Leads, aberto é o que não está em Perdidos; a previsão segue pela etapa
    ARRAY['rx_crm_lista()', 'p.apagar_em, p.relacao = ''lead'' AND p.etapa_codigo <> ''perdido'',', 'p.apagar_em, p.relacao = ''lead'' AND CASE WHEN p.quadro = ''leads'' THEN p.coluna ELSE p.etapa_codigo END <> ''perdido'',   -- sql/287'],
    ARRAY['rx_crm_receita()', 'FROM rx_crm_lista() x WHERE x.aberto)', 'FROM rx_crm_lista() x WHERE x.relacao = ''lead'' AND x.etapa_codigo <> ''perdido'')'],
    -- a agenda da Maria: a pergunta de quem saiu também
    ARRAY['rx_crm_agenda(text,jsonb)', 'x.relacao = ''lead'' AND x.etapa_codigo <> ''perdido''', 'x.relacao = ''lead'' AND (x.etapa_codigo <> ''perdido'' OR (x.coluna = ''saiu_teste'' AND x.saida_acao_id IS NOT NULL))'],
    -- a linha do tempo da ficha
    ARRAY['rx_crm_linha(bigint,text[],text)', 'AND k.marco IN (''conta'', ''whatsapp'', ''plano'', ''pago'')) t', 'AND k.marco IN (''conta'', ''whatsapp'', ''plano'', ''pago'')
      UNION ALL   -- sql/287: a saída do teste
      SELECT (v.s->>''saiu_em'')::timestamptz, CASE v.s->>''codigo'' WHEN ''apagou_conta'' THEN ''pessoa'' ELSE ''sistema'' END, v.s->>''codigo'', NULL, NULL, NULL, 0
        FROM (SELECT rx_clinica_saida(c) AS s FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1) v WHERE v.s IS NOT NULL) t'],
    ARRAY['rx_crm_sincronizar()', 'DELETE FROM crm_leads l WHERE l.cliente_id IS NOT NULL
     AND NOT EXISTS', 'PERFORM rx_crm_saida_prazo();   -- sql/287
  DELETE FROM crm_leads l WHERE l.cliente_id IS NOT NULL
     AND NOT EXISTS'],
    ARRAY['rx_crm_sincronizar()', 'PERFORM rx_crm_publicar(NULL);', 'PERFORM rx_crm_publicar(NULL);
  PERFORM rx_crm_saidas_novas();   -- sql/287'],
    ARRAY['rx_crm_limpar()', 'DELETE FROM crm_leads l WHERE l.cliente_id IS NOT NULL AND NOT EXISTS', 'PERFORM rx_crm_saida_prazo();   -- sql/287
  DELETE FROM crm_leads l WHERE l.cliente_id IS NOT NULL AND NOT EXISTS']];
BEGIN
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_def := pg_get_functiondef(t[1]::regprocedure);
    IF position(t[3] IN v_def) > 0 THEN CONTINUE; END IF;
    IF (length(v_def) - length(replace(v_def, t[2], ''))) / length(t[2]) <> 1 THEN RAISE EXCEPTION 'sql/287: o trecho não apareceu uma vez na %: %', t[1], left(t[2], 80); END IF;
    EXECUTE replace(v_def, t[2], t[3]);
  END LOOP;
END $patch$;

-- (cópia do sql/285; o trecho marcado) Só soma um campo.
CREATE OR REPLACE FUNCTION rx_crm_retrato(l crm_leads) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('lead', l.codigo, 'versao', l.versao, 'relacao', l.relacao, 'etapa_codigo', l.etapa_codigo, 'motivo_codigo', l.motivo_codigo,
    'temperatura', l.temperatura, 'dono', l.dono, 'acao_id', l.acao_id, 'acao', l.acao, 'acao_em', l.acao_em, 'teste_fim', l.teste_fim,
    'preco_combinado', l.preco_combinado, 'cliente_id', l.cliente_id,
    'quadro', l.quadro, 'coluna', l.coluna, 'precisa_jean', rx_crm_precisa(l, l.quadro, l.coluna, l.pessoa_em),   -- sql/285 (DEC-496)
    -- sql/287 (DEC-504): perguntar enquanto a saída nova não foi perguntada nem respondida (a saida_acao_id), mesmo que a Maria ponha outra ação no lugar.
    'saida', CASE WHEN l.saida_codigo IS NOT NULL THEN jsonb_build_object('codigo', l.saida_codigo, 'em', (l.saiu_em AT TIME ZONE 'America/Sao_Paulo')::date, 'ate_onde', l.saida_ate,
                    'perguntar', COALESCE(l.coluna = 'saiu_teste' AND l.dono = 'maria' AND l.saida_acao_id IS NOT NULL, false)) END);
$$;
COMMENT ON FUNCTION rx_crm_retrato(crm_leads) IS 'O retrato do lead que a Maria guarda, inteiro (sql/273, DEC-486): só códigos, datas e o preço que ela mesma mandou; nunca nome, contato, nota nem conversa. Desde o sql/285 (DEC-496), com quadro, coluna e precisa_jean; desde o sql/287 (DEC-504), com a saida do teste.';

-- ============================================================ 3) a saída nova: a ação da Maria, uma vez
CREATE OR REPLACE FUNCTION rx_saida_pode_perguntar(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_saida_avisa(c) AND upper(btrim(COALESCE(c.aceite_whatsapp, ''))) = 'SIM' AND NOT rx_maria_bloqueado(c.cliente_id, c.telefone)
     AND COALESCE(rx_maria_telefone(COALESCE(NULLIF(btrim(COALESCE(c.dono_whatsapp, '')), ''), c.telefone)), '') <> '';
$$;
COMMENT ON FUNCTION rx_saida_pode_perguntar(cadastro) IS 'Se a Maria pode perguntar o que faltou a quem saiu do teste: não é nossa, marcou a caixa do WhatsApp no cadastro (a mesma regra dela, DEC-610 de lá), não pediu para parar e tem telefone (sql/287, DEC-504).';

CREATE OR REPLACE FUNCTION rx_saida_dados(c cadastro, p_codigo text, p_em timestamptz) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('saida', p_codigo, 'saiu_em', to_char(p_em AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00', 'chegou_ate', rx_clinica_ate_onde(c),
    'criou_em', to_char(rx_lead_quando(c.data_aceite) AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00',
    'origem', COALESCE((SELECT l.origem FROM crm_leads l WHERE l.cliente_id = c.cliente_id ORDER BY l.id LIMIT 1), 'cadastro'), 'origem_detalhe', NULLIF(btrim(COALESCE(c.utm_source, '')), ''),
    'aceitou_whatsapp', CASE upper(btrim(COALESCE(c.aceite_whatsapp, ''))) WHEN 'SIM' THEN true WHEN 'NAO' THEN false END,
    'lead', (SELECT l.codigo FROM crm_leads l WHERE l.cliente_id = c.cliente_id ORDER BY l.id LIMIT 1),
    'avisar_jean', rx_saida_avisa(c), 'pode_perguntar', rx_saida_pode_perguntar(c));
$$;
COMMENT ON FUNCTION rx_saida_dados(cadastro, text, timestamptz) IS 'O que o cliente.cancelamento conta de quem saiu do teste sem pagar: só códigos e datas, nunca nome, telefone nem e-mail (sql/287, DEC-504).';

-- (cópia do sql/256; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_maria_gatilho_cancelamento() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE c cadastro; v_mais jsonb := '{}';
BEGIN
  IF NEW.confirmado_em IS NOT NULL AND OLD.confirmado_em IS NULL AND NEW.caso <> 'interna' THEN
    -- sql/287 (DEC-504): até onde chegou quem saiu sem pagar. Um erro aqui não segura a exclusão nem o aviso.
    BEGIN
      SELECT * INTO c FROM cadastro WHERE cliente_id = NEW.cliente_id ORDER BY row_number LIMIT 1;
      IF NEW.caso IN ('teste', 'sem_golive') AND NOT rx_clinica_ja_pagou(c) THEN
        -- Quem contratou, não foi ao ar e nunca pagou é lead como o do teste: em_teste verdadeiro também, senão a Maria o trata como cliente e não diz se avisa.
        v_mais := rx_saida_dados(c, 'apagou_conta', NEW.confirmado_em) || '{"em_teste": true}'; END IF;
    EXCEPTION WHEN others THEN RAISE WARNING 'rx_maria_gatilho_cancelamento: %', SQLSTATE; v_mais := '{}';
    END;
    -- O painel ainda não pergunta o motivo (pedir é mudança de tela, que passa antes pelo fluxo): vai vazio.
    PERFORM rx_maria_evento_cliente('cliente.cancelamento', NEW.cliente_id, NEW.id::text,
      jsonb_build_object('motivo_escolhido', NULL, 'em_teste', NEW.caso = 'teste') || v_mais);
  END IF;
  RETURN NULL;
END $$;

INSERT INTO central_config (chave, valor, descricao) VALUES ('maria_teste_acabou', 'NAO',
  'O teste que acabou sem contratar vai à Maria como cliente.cancelamento com a saida teste_acabou, e o retrato manda perguntar (SIM); ou só aparece na Central, sem a pergunta dela (NAO). Só ligar depois de a Maria ter o texto e o aviso desse caso (sql/287, DEC-504).')
ON CONFLICT (chave) DO NOTHING;

CREATE TABLE IF NOT EXISTS saida_avisos (
  cliente_id  text NOT NULL,
  codigo      text NOT NULL,                      -- apagou_conta ou teste_acabou
  em          date NOT NULL,                      -- o dia da saída
  por         text NOT NULL CHECK (por IN ('maria', 'email', 'antes')),   -- maria: ela respondeu jean_avisado = true; antes: já tinha saído no sql/287, sem aviso
  criado_em   timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (cliente_id, codigo, em)
);
COMMENT ON TABLE saida_avisos IS 'As saídas do teste de que o Jean já foi avisado, uma vez cada, e por onde (sql/287, DEC-504). Só códigos e datas; sai em 90 dias. Grava: rx_saida_avisos.';

CREATE OR REPLACE FUNCTION rx_saida_sem_maria(l crm_leads) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM saida_avisos a WHERE a.cliente_id = l.cliente_id AND a.codigo = l.saida_codigo AND a.codigo = 'apagou_conta' AND a.por = 'email' AND a.em = (l.saiu_em AT TIME ZONE 'America/Sao_Paulo')::date);
$$;
COMMENT ON FUNCTION rx_saida_sem_maria(crm_leads) IS 'Se o aviso desta conta apagada saiu por e-mail: a Maria não avisa nem pergunta, e o passo é do Jean (sql/287, DEC-504).';

CREATE OR REPLACE FUNCTION rx_crm_saidas_novas(p_novas boolean DEFAULT true) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE l crm_leads; c cadastro; v_pode boolean; n int := 0;
BEGIN
  -- A conta voltou (o teste estendido, a conta reativada): a próxima saída é nova, e a pergunta de antes não vale mais.
  FOR l IN SELECT * FROM crm_leads k WHERE k.saida_codigo IS NULL AND k.saida_vista_em IS NOT NULL LOOP
    UPDATE crm_leads k SET saida_vista_em = NULL WHERE k.id = l.id;
  END LOOP;
  FOR l IN SELECT * FROM crm_leads k WHERE k.saida_acao_id IS NOT NULL AND (k.saida_codigo IS NULL OR k.conversou_em > k.saiu_em OR k.escreveu_em > k.saiu_em) LOOP
    -- Perguntou, a pessoa respondeu ou voltou: a ação da saída acaba. A que o Jean ou a Maria pôs no lugar fica. O que o Jean moveu ou marcou
    -- não passa por aqui: a versão mudaria, e o "Desfazer" dele não valeria mais.
    UPDATE crm_leads k SET saida_acao_id = NULL, acao_id = CASE WHEN k.acao_id = k.saida_acao_id THEN NULL ELSE k.acao_id END, acao = CASE WHEN k.acao_id = k.saida_acao_id THEN NULL ELSE k.acao END,
           acao_em = CASE WHEN k.acao_id = k.saida_acao_id THEN NULL ELSE k.acao_em END, acao_parada_por = CASE WHEN k.acao_id = k.saida_acao_id THEN NULL ELSE k.acao_parada_por END WHERE k.id = l.id;
    IF l.acao_id = l.saida_acao_id THEN PERFORM rx_crm_publicar(l.id, true); END IF;
  END LOOP;
  -- O e-mail foi no lugar do aviso da Maria: ela não vai perguntar, e o passo passa ao Jean.
  FOR l IN SELECT * FROM crm_leads k WHERE k.saida_acao_id IS NOT NULL AND rx_saida_sem_maria(k) LOOP
    UPDATE crm_leads k SET saida_acao_id = NULL WHERE k.id = l.id;
    IF l.acao_id = l.saida_acao_id THEN
      UPDATE crm_leads k SET acao_id = nextval('crm_acao_seq'), acao = 'ligar', acao_nota = NULL, acao_parada_por = NULL, acao_adiada_em = NULL, dono = 'jean', jean_motivo = 'saiu_do_teste', jean_por = NULL WHERE k.id = l.id;
    END IF;
    PERFORM rx_crm_publicar(l.id, true);
  END LOOP;
  -- O passo do Jean acaba quando a pessoa volta a conversar ou volta ao teste: quem cuida é a Maria de novo.
  FOR l IN SELECT * FROM crm_leads k WHERE k.jean_motivo = 'saiu_do_teste' AND (k.saida_codigo IS NULL OR k.conversou_em > k.saiu_em) LOOP
    UPDATE crm_leads k SET dono = CASE WHEN k.so_jean THEN 'jean' ELSE 'maria' END, jean_motivo = NULL, acao_id = NULL, acao = NULL, acao_nota = NULL, acao_em = NULL WHERE k.id = l.id;
    PERFORM rx_crm_publicar(l.id, true);
  END LOOP;
  FOR l IN SELECT * FROM crm_leads k WHERE k.saida_codigo IS NOT NULL AND k.saida_vista_em IS NULL ORDER BY k.id FOR UPDATE LOOP
    SELECT * INTO c FROM cadastro x WHERE x.cliente_id = l.cliente_id ORDER BY x.row_number LIMIT 1;
    -- A Maria pergunta a quem apagou a conta, se pode. Com os outros, quem fala é o Jean (jean_motivo saiu_do_teste): tem dono e passo, e não
    -- entra em "Precisa de você". O que o Jean já tinha pegado para si fica. O que estava marcado para o teste acaba.
    v_pode := p_novas AND l.coluna = 'saiu_teste' AND (l.saida_codigo = 'apagou_conta' OR (l.saida_codigo = 'teste_acabou' AND rx_central_cfg('maria_teste_acabou') = 'SIM')) AND rx_saida_pode_perguntar(c) AND NOT rx_saida_sem_maria(l) AND NOT l.so_jean AND l.dono = 'maria' AND COALESCE(l.motivo, '') NOT IN ('nao_quis', 'preco', 'ja_tem_outro', 'falta_funcao', 'nao_e_o_publico');
    UPDATE crm_leads k SET saida_vista_em = now() WHERE k.id = l.id;
    IF l.coluna = 'saiu_teste' AND (l.dono = 'maria' OR l.acao IS NULL) THEN
      UPDATE crm_leads k SET acao_id = nextval('crm_acao_seq'), acao = CASE WHEN v_pode THEN 'voltar_a_falar' ELSE 'ligar' END, acao_nota = NULL,
             acao_em = rx_central_hoje() + (extract(hour FROM now() AT TIME ZONE 'America/Sao_Paulo') >= 18)::int, acao_parada_por = NULL, acao_adiada_em = NULL,
             dono = CASE WHEN v_pode THEN 'maria' ELSE 'jean' END, jean_motivo = CASE WHEN NOT v_pode THEN COALESCE(k.jean_motivo, 'saiu_do_teste') END, jean_por = CASE WHEN NOT v_pode THEN k.jean_por END WHERE k.id = l.id;
      IF v_pode THEN UPDATE crm_leads k SET saida_acao_id = k.acao_id WHERE k.id = l.id; END IF;
    END IF;
    PERFORM rx_crm_publicar(l.id, true);
    IF p_novas AND l.saida_codigo = 'teste_acabou' AND rx_central_cfg('maria_teste_acabou') = 'SIM' AND rx_saida_avisa(c) THEN
      PERFORM rx_maria_evento_cliente('cliente.cancelamento', l.cliente_id, 'teste_acabou-' || btrim(COALESCE(c.trial_fim, '')),
        jsonb_build_object('motivo_escolhido', NULL, 'em_teste', true) || rx_saida_dados(c, 'teste_acabou', l.saiu_em));
    END IF;
    n := n + 1;
  END LOOP;
  -- Nenhum cartão da coluna fica sem dono e passo (o reaberto de Perdidos, por exemplo): sem subir a versão, para o "Desfazer" do Jean valer.
  UPDATE crm_leads k SET dono = 'jean', jean_motivo = COALESCE(k.jean_motivo, 'saiu_do_teste'), acao_id = nextval('crm_acao_seq'), acao = 'ligar', acao_em = rx_central_hoje()
   WHERE k.coluna = 'saiu_teste' AND k.saida_vista_em IS NOT NULL AND k.acao IS NULL AND k.saida_acao_id IS NULL AND NOT COALESCE(k.escreveu_em > k.saiu_em, false);
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_crm_saidas_novas(boolean) IS 'Trata uma vez cada saída nova do teste: a Maria pergunta o que faltou na próxima janela dela (voltar_a_falar), se pode; de quem só deixou o teste acabar, só com a maria_teste_acabou em SIM; com os outros, o passo é do Jean (ligar, jean_motivo saiu_do_teste), fora do "Precisa de você"; e tira a ação depois da pergunta, da resposta ou da volta (sql/287, DEC-504). Quem usa: rx_crm_sincronizar.';

-- ============================================================ 4) o prazo dos dados
CREATE OR REPLACE FUNCTION rx_crm_saida_prazo() RETURNS integer LANGUAGE plpgsql AS $$
DECLARE l crm_leads; c cadastro; v_tel text; v_chave text; n int := 0;
BEGIN
  FOR l IN SELECT k.* FROM crm_leads k JOIN cadastro x ON x.cliente_id = k.cliente_id WHERE k.saida_codigo IS NOT NULL AND btrim(COALESCE(x.status, '')) = 'Dados apagados' ORDER BY k.id FOR UPDATE OF k LOOP
    SELECT * INTO c FROM cadastro x WHERE x.cliente_id = l.cliente_id ORDER BY x.row_number LIMIT 1;
    v_tel := COALESCE(l.telefone, rx_maria_telefone(COALESCE(NULLIF(btrim(COALESCE(c.dono_whatsapp, '')), ''), c.telefone)));
    v_chave := rx_lead_chave(v_tel, NULL);
    -- Pediu para apagar tudo agora (Política, seção 8): nunca vira contato.
    IF l.conversou_em > l.saiu_em AND NOT EXISTS (SELECT 1 FROM combinados_comerciais m WHERE m.cliente_id = l.cliente_id AND m.tipo = 'exclusao_a_pedido') AND NOT l.so_jean AND v_chave IS NOT NULL AND NOT rx_maria_bloqueado(l.cliente_id, v_tel) AND NOT EXISTS (SELECT 1 FROM crm_leads o WHERE o.chave = v_chave AND o.id <> l.id) THEN
      -- Voltou a conversar depois de sair: fica como contato da Maria, pelos 6 meses do último contato. Nada da conta vem junto.
      UPDATE crm_leads k SET cliente_id = NULL, chave = v_chave, da_maria = true, do_site = false, refs = '{}', telefone = v_tel, nome = COALESCE(k.nome, NULLIF(btrim(COALESCE(c.representante_nome, '')), '')),
             base_legal = 'pedido_do_titular', origem = CASE WHEN k.origem IN ('escreveu_primeiro', 'procurada', 'indicacao') THEN k.origem ELSE 'escreveu_primeiro' END,
             saida_codigo = NULL, saida_ate = NULL, saiu_em = NULL, saida_vista_em = NULL, saida_acao_id = NULL, desfazer = NULL WHERE k.id = l.id;
    ELSE
      INSERT INTO crm_saidas AS s (dia, motivo, n) VALUES (rx_central_hoje(), 'teste_encerrado', 1) ON CONFLICT (dia, motivo) DO UPDATE SET n = s.n + 1;
      DELETE FROM crm_leads k WHERE k.id = l.id;
    END IF;
    n := n + 1;
  END LOOP;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_crm_saida_prazo() IS 'Quando os dados da conta são apagados: quem voltou a conversar depois de sair fica como contato da Maria (6 meses do último contato), sem a conta; os outros, e quem pediu para apagar tudo, saem, e fica só a contagem em crm_saidas (sql/287, DEC-504). Quem usa: rx_crm_sincronizar e rx_crm_limpar.';

-- ============================================================ 5) o Jean avisado na hora
ALTER TABLE maria_saida ADD COLUMN IF NOT EXISTS jean_avisado boolean NOT NULL DEFAULT false;
COMMENT ON COLUMN maria_saida.jean_avisado IS 'A Maria respondeu jean_avisado = true: ela avisa o Jean (sql/287, DEC-504).';
ALTER TABLE maria_saida ADD COLUMN IF NOT EXISTS enviando_em timestamptz;
COMMENT ON COLUMN maria_saida.enviando_em IS 'Quando o 44 pegou o aviso para mandar; vazio de novo com o resultado. Enquanto está saindo, o conteúdo não muda (sql/287, DEC-504).';
DO $patch$
DECLARE
  t text[]; v_def text;
  trocas text[][] := ARRAY[
    ARRAY['rx_maria_saida_lote(integer)', 'SET proxima_em = now() + interval ''5 minutes''', 'SET enviando_em = now(), proxima_em = now() + interval ''5 minutes'''],
    ARRAY['rx_maria_saida_resultado(uuid,integer,boolean)', 'SET tentativas = v_t,', 'SET enviando_em = NULL, tentativas = v_t,']];
BEGIN
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_def := pg_get_functiondef(t[1]::regprocedure);
    IF position(t[3] IN v_def) > 0 THEN CONTINUE; END IF;
    IF (length(v_def) - length(replace(v_def, t[2], ''))) / length(t[2]) <> 1 THEN RAISE EXCEPTION 'sql/287: o trecho não apareceu uma vez na %: %', t[1], t[2]; END IF;
    EXECUTE replace(v_def, t[2], t[3]);
  END LOOP;
END $patch$;
CREATE OR REPLACE FUNCTION rx_maria_jean_avisado(p_evento uuid, p_avisou boolean) RETURNS boolean LANGUAGE sql AS $$
  UPDATE maria_saida SET jean_avisado = true WHERE evento_id = p_evento AND p_avisou AND NOT jean_avisado RETURNING true;
$$;
COMMENT ON FUNCTION rx_maria_jean_avisado(uuid, boolean) IS 'O 44 ("Gravar o resultado") guarda o jean_avisado da resposta da Maria (sql/287, DEC-504).';

CREATE OR REPLACE FUNCTION rx_saida_avisos() RETURNS TABLE (cliente_id text, texto text) LANGUAGE plpgsql AS $$
DECLARE c cadastro; s jsonb; m maria_saida; v_por text;
BEGIN
  DELETE FROM saida_avisos a WHERE a.criado_em < now() - interval '90 days';
  FOR c IN SELECT x.* FROM cadastro x WHERE btrim(COALESCE(x.status, '')) = 'Teste encerrado'
             OR EXISTS (SELECT 1 FROM conta_exclusoes e WHERE e.cliente_id = x.cliente_id AND e.confirmado_em > now() - interval '2 days') ORDER BY x.row_number LOOP
    s := rx_clinica_saida(c);
    CONTINUE WHEN s IS NULL OR s->>'codigo' NOT IN ('apagou_conta', 'teste_acabou') OR (s->>'saiu_em')::timestamptz < now() - interval '2 days' OR NOT rx_saida_avisa(c)
               OR EXISTS (SELECT 1 FROM saida_avisos a WHERE a.cliente_id = c.cliente_id AND a.codigo = s->>'codigo' AND a.em = (s->>'em')::date);
    SELECT * INTO m FROM maria_saida q WHERE q.tipo = 'cliente.cancelamento' AND q.ref_externa = c.cliente_id AND q.criado_em >= (s->>'saiu_em')::timestamptz - interval '1 minute'
       AND (q.ocorrencia LIKE 'teste\_acabou-%') = (s->>'codigo' = 'teste_acabou') ORDER BY q.criado_em DESC LIMIT 1 FOR UPDATE;   -- o 44 não pega este aviso enquanto se decide
    -- A Maria disse que avisa: nada sai daqui. Na fila há menos de 5 minutos: espera. Qualquer outra coisa (não disse, recusou, não há evento): o e-mail.
    CONTINUE WHEN NOT m.jean_avisado AND m.estado = 'pendente' AND m.criado_em > now() - interval '5 minutes';
    -- Está saindo agora: a resposta dela decide, na rodada seguinte. Sem resposta em 5 minutos, aquele envio morreu.
    CONTINUE WHEN NOT m.jean_avisado AND m.estado = 'pendente' AND m.enviando_em > now() - interval '5 minutes';
    v_por := CASE WHEN m.jean_avisado THEN 'maria' ELSE 'email' END;
    INSERT INTO saida_avisos (cliente_id, codigo, em, por) VALUES (c.cliente_id, s->>'codigo', (s->>'em')::date, v_por) ON CONFLICT DO NOTHING;
    CONTINUE WHEN NOT FOUND OR v_por = 'maria';
    -- O e-mail foi na frente: quando o evento chegar, a Maria não avisa de novo (nem pergunta).
    UPDATE maria_saida q SET corpo = jsonb_set(q.corpo, '{dados,avisar_jean}', 'false'::jsonb) WHERE q.evento_id = m.evento_id AND q.estado = 'pendente' AND q.corpo IS NOT NULL;
    cliente_id := c.cliente_id;
    texto := '👋 Saiu do teste: ' || rx_central_nome(c) || ' (' || c.cliente_id || ')' || E'\n\n'
      || CASE s->>'codigo' WHEN 'apagou_conta' THEN 'Apagou a conta em ' || to_char((s->>'saiu_em')::timestamptz AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI') ELSE 'O teste acabou em ' || to_char((s->>'em')::date, 'DD/MM') || ' sem contratar' END
      || COALESCE('. Criou a conta em ' || to_char(rx_lead_quando(c.data_aceite) AT TIME ZONE 'America/Sao_Paulo', 'DD/MM "às" HH24:MI'), '')
      || '. ' || CASE s->>'ate_onde' WHEN 'no_ar' THEN 'Chegou a ficar no ar' WHEN 'whatsapp' THEN 'Começou a conectar o WhatsApp' WHEN 'cadastro' THEN 'Preencheu o cadastro, sem conectar o WhatsApp' ELSE 'Só criou a conta' END
      || '.' || CASE s->>'codigo' WHEN 'apagou_conta' THEN E'\nA Maria não vai perguntar o motivo. Se quiser saber, fale você com a pessoa.' ELSE '' END
      || E'\nEstá na Central, em Leads, na coluna Saiu do teste.';
    RETURN NEXT;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_saida_avisos() IS 'O 44, a cada minuto: quem acabou de sair do teste e de que a Maria não disse que avisa o Jean (a resposta sem jean_avisado = true, o evento recusado ou há mais de 5 minutos na fila, ou sem evento, como no teste que acabou), para o aviso sair pelo 02 com e-mail; uma vez por saída (sql/287, DEC-504).';

-- ============================================================ 6) quem já saiu: muda de coluna, com o passo do Jean, sem pergunta, aviso nem mensagem
SELECT rx_crm_publicar(NULL);
SELECT rx_crm_saidas_novas(false) WHERE NOT EXISTS (SELECT 1 FROM saida_avisos);
INSERT INTO saida_avisos (cliente_id, codigo, em, por)
SELECT c.cliente_id, x.s->>'codigo', (x.s->>'em')::date, 'antes' FROM cadastro c CROSS JOIN LATERAL (SELECT rx_clinica_saida(c) AS s) x WHERE x.s->>'em' IS NOT NULL AND NOT EXISTS (SELECT 1 FROM saida_avisos)
ON CONFLICT DO NOTHING;
SET CONSTRAINTS crm_leads_mudou, crm_leads_entrou, crm_atividades_mudou IMMEDIATE;

SELECT rx_leitura_liberar();
