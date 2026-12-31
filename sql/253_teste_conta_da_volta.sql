SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/253 · O teste grátis que conta da volta da clínica, calculada pela agenda dela (DEC-451).
-- O que é: a clínica conecta antes de um recesso, com a assistente já atendendo, e os 7 dias grátis só contam do primeiro dia
--   em que ela atende depois de uma data marcada na Central. A volta não é uma data fixa: sai da agenda.
--   1) rx_agenda_dia_atende(clínica, dia): se ao menos um profissional atende no dia, pela mesma regra do horarios_livres do 10
--      (o modo médicos, a grade, o feriado e o bloqueio). Consulta marcada não fecha o dia; bloqueio que cobre a grade, sim;
--   2) rx_teste_volta_calcular: o primeiro dia de atendimento depois da data marcada, em até 60 dias;
--   3) rx_teste_volta_aplicar e rx_teste_volta_rodada (o 25, de hora em hora): recalculam até o dia chegar; chegou, trava. Só
--      anda para a frente. Sem nenhum dia aberto, a conta não começa (o fim fica sempre à frente) e a equipe é avisada uma vez;
--   4) antes do go-live, a volta fica só na marca: o trial_fim continua vazio, porque quem o lê (o painel, a Maria, a Central, a
--      cobrança) entende teste em curso. Quem o grava é o go-live (23), com o mais tarde entre a volta + 7
--      (rx_teste_fim_marcado) e hoje + 7; daí em diante, a rodada o leva junto com a volta, sem nunca diminuir;
--   5) rx_teste_espera_inicio: antes da volta, a retomada (o e-mail e o aviso à Maria) não cobra o WhatsApp;
--   6) rx_teste_volta_info: a volta para o painel (24), o 25 e a ficha da Central (rx_central_tela_cliente_ind, remendo);
--   7) rx_central_cliente, ação teste_estender (remendo sobre a versão valendo, no molde do sql/218): o campo volta_depois_de
--      marca a data, antes ou depois do go-live. Sem ele, tudo como antes.
-- Onde fica: estado_workflows, workflow 'teste_volta', chave = o código da clínica: {depois_de, volta, travada, sem_dia}. Só
--   datas. Sai quando a clínica deixa de estar em teste.
-- Quem usa: a Central (04, ficha da clínica, aba Cobrança, "Estender o teste"), o 23, o 25 e o 47.
-- Pode rodar de novo: sim. Apaga dado: não. Nenhuma clínica muda no Merge: a marca entra só pela Central.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) o dia em que a clínica atende
-- O fuso conferido usando-o, sem ler a pg_timezone_names (lenta: lê os arquivos de todos os fusos).
CREATE OR REPLACE FUNCTION rx_fuso_valido(p text) RETURNS text LANGUAGE plpgsql STABLE AS $$
BEGIN
  IF btrim(COALESCE(p, '')) = '' THEN RETURN 'America/Sao_Paulo'; END IF;
  PERFORM now() AT TIME ZONE btrim(p);
  RETURN btrim(p);
EXCEPTION WHEN OTHERS THEN RETURN 'America/Sao_Paulo';
END $$;
COMMENT ON FUNCTION rx_fuso_valido(text) IS 'O fuso, se o Postgres o aceita; vazio ou inválido = America/Sao_Paulo (sql/253, DEC-451).';

CREATE OR REPLACE FUNCTION rx_agenda_dia_atende(p_cliente text, p_dia date) RETURNS boolean LANGUAGE sql STABLE AS $$
  WITH c AS MATERIALIZED (
    SELECT rx_fuso_valido(k.fuso_horario) AS tz,
           upper(btrim(COALESCE(k.func_feriados, 'SIM'))) = 'SIM' AS feriados, rx_modo_medicos(p_cliente) AS modo,
           make_interval(mins => CASE WHEN btrim(k.duracao_padrao_min) ~ '^[1-9]\d{0,2}$' THEN btrim(k.duracao_padrao_min)::int ELSE 30 END) AS dur
      FROM cadastro k WHERE k.cliente_id = p_cliente LIMIT 1),
  faixas AS (
    SELECT NULL::bigint AS medico, g.hora_inicio, g.hora_fim FROM grade_horarios g, c
     WHERE NOT c.modo AND g.cliente_id = p_cliente AND g.dia_semana = EXTRACT(DOW FROM p_dia)::int
    UNION ALL
    SELECT g.medico_id, g.hora_inicio, g.hora_fim FROM grade_medicos g, c
     WHERE c.modo AND g.cliente_id = p_cliente AND g.dia_semana = EXTRACT(DOW FROM p_dia)::int AND rx_medico_agenda(p_cliente, g.medico_id))
  SELECT EXISTS (
    SELECT 1 FROM c CROSS JOIN faixas f
     CROSS JOIN LATERAL generate_series(p_dia + f.hora_inicio, p_dia + f.hora_fim - c.dur, interval '5 minutes') s
     WHERE (NOT c.feriados OR feriado_nome(p_cliente, p_dia) IS NULL)
       AND NOT EXISTS (SELECT 1 FROM agendamentos a
                        WHERE a.cliente_id = p_cliente AND a.status = 'confirmado' AND COALESCE(a.servico, '') = 'BLOQUEIO'
                          AND (a.medico_id IS NULL OR NOT c.modo OR a.medico_id = f.medico)
                          AND a.inicio < (s + c.dur) AT TIME ZONE c.tz AND a.fim > s AT TIME ZONE c.tz));
$$;
COMMENT ON FUNCTION rx_agenda_dia_atende(text, date) IS 'Se ao menos um profissional da clínica atende no dia: a grade (a dos médicos, no modo médicos), fora o feriado e com um horário livre de bloqueio. A mesma regra do horarios_livres do 10; consulta marcada não fecha o dia (sql/253, DEC-451).';

CREATE OR REPLACE FUNCTION rx_teste_volta_calcular(p_cliente text, p_depois date) RETURNS date LANGUAGE sql STABLE AS $$
  SELECT min(d)::date FROM generate_series(GREATEST(p_depois + 1, rx_central_hoje())::timestamp, GREATEST(p_depois + 1, rx_central_hoje())::timestamp + interval '60 days', interval '1 day') d
   WHERE rx_agenda_dia_atende(p_cliente, d::date);
$$;
COMMENT ON FUNCTION rx_teste_volta_calcular(text, date) IS 'O primeiro dia, de hoje em diante, em que a clínica atende depois da data, em até 60 dias; vazio sem nenhum (sql/253, DEC-451).';

-- ============================================================ 2) o fim marcado, calculado na hora (o go-live)
CREATE OR REPLACE FUNCTION rx_teste_volta_info(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('volta', CASE WHEN x.travada THEN x.volta ELSE GREATEST(x.volta, COALESCE(x.calc, rx_central_hoje() + 1)) END,
                            'sem_dia', NOT x.travada AND x.calc IS NULL)
    FROM (SELECT COALESCE((e.valor ->> 'travada')::boolean, false) AS travada, (e.valor ->> 'volta')::date AS volta,
                 CASE WHEN COALESCE((e.valor ->> 'travada')::boolean, false) THEN NULL ELSE rx_teste_volta_calcular(p_cliente, (e.valor ->> 'depois_de')::date) END AS calc
            FROM estado_workflows e WHERE e.workflow = 'teste_volta' AND e.chave = p_cliente) x;
$$;
COMMENT ON FUNCTION rx_teste_volta_info(text) IS 'A volta da clínica marcada na Central, calculada agora: {volta, sem_dia}; sem_dia = a agenda não tem dia aberto e a data ainda não vale. Nulo sem a marca. Quem usa: o painel (24), o 25, a ficha da Central e a rx_teste_fim_marcado (sql/253, DEC-451).';

CREATE OR REPLACE FUNCTION rx_teste_fim_marcado(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT COALESCE((((rx_teste_volta_info(p_cliente)) ->> 'volta')::date + 7)::text, '');
$$;
COMMENT ON FUNCTION rx_teste_fim_marcado(text) IS 'O fim do teste da clínica marcada na Central para contar da volta (a volta calculada agora + 7); vazio sem a marca. Quem usa: o go-live do 23 (sql/253, DEC-451).';

-- ============================================================ 3) recalcular
CREATE OR REPLACE FUNCTION rx_teste_volta_aplicar(p_cliente text) RETURNS date LANGUAGE plpgsql AS $$
DECLARE c cadastro; v jsonb; v_calc date; v_volta date; v_antes date; v_fim date; v_nome text; hoje date := rx_central_hoje();
BEGIN
  SELECT * INTO c FROM cadastro WHERE cliente_id = p_cliente ORDER BY row_number LIMIT 1 FOR UPDATE;
  SELECT valor INTO v FROM estado_workflows WHERE workflow = 'teste_volta' AND chave = p_cliente FOR UPDATE;
  IF v IS NULL THEN RETURN NULL; END IF;
  v_antes := (v ->> 'volta')::date;
  IF (v ->> 'travada')::boolean OR btrim(c.status) NOT IN ('Em teste', 'Aguardando dados', 'Em implantação', 'Ativo') THEN RETURN v_antes; END IF;
  v_calc := rx_teste_volta_calcular(p_cliente, (v ->> 'depois_de')::date);
  v_volta := GREATEST(v_antes, COALESCE(v_calc, hoje + 1));
  v_fim := GREATEST(v_volta + 7, rx_central_dia(c.trial_fim));
  v_nome := COALESCE(NULLIF(btrim(c.nome_exibicao), ''), c.cliente_id) || ' (' || c.cliente_id || ')';
  UPDATE estado_workflows SET atualizado_em = now(),
         valor = v || jsonb_build_object('volta', v_volta, 'travada', v_calc IS NOT NULL AND v_volta <= hoje, 'sem_dia', v_calc IS NULL)
   WHERE workflow = 'teste_volta' AND chave = p_cliente;
  -- Antes do go-live, o trial_fim fica vazio: quem o grava é o 23.
  IF btrim(c.data_golive) <> '' AND v_fim IS DISTINCT FROM rx_central_dia(c.trial_fim) THEN
    PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', jsonb_build_object('cliente_id', p_cliente, 'trial_fim', v_fim::text));
  END IF;
  IF v_calc IS NULL AND NOT COALESCE((v ->> 'sem_dia')::boolean, false) THEN
    PERFORM rx_central_aviso_gravar('alertas', 'teste_volta_sem_dia', p_cliente, '⏳ O teste de ' || v_nome || ' não começa a contar: a agenda não tem nenhum dia de atendimento nos próximos 60 dias. '
      || 'Ele fica aberto até a agenda ter um dia; confira a grade, os feriados e os bloqueios com a clínica.');
  ELSIF v_calc IS NOT NULL AND v_antes IS NOT NULL AND v_volta > v_antes THEN
    PERFORM rx_central_aviso_gravar('clientes', 'teste_volta_andou', p_cliente, '⏳ A volta de ' || v_nome || ' passou de ' || to_char(v_antes, 'DD/MM/YYYY') || ' para ' || to_char(v_volta, 'DD/MM/YYYY')
      || ', pela agenda da clínica. Teste até ' || to_char(v_fim, 'DD/MM/YYYY') || '.'
      || CASE WHEN btrim(COALESCE(c.asaas_cobranca_em, '')) <> '' THEN ' A cobrança já existe: mude o vencimento dela na Central.' ELSE '' END);
  END IF;
  RETURN v_volta;
END $$;
COMMENT ON FUNCTION rx_teste_volta_aplicar(text) IS 'Recalcula a volta da clínica marcada e, depois do go-live, leva junto o fim do teste (a volta + 7). Só anda para a frente; no dia da volta, trava. Sem dia aberto, mantém o fim à frente e avisa a equipe uma vez (sql/253, DEC-451).';

CREATE OR REPLACE FUNCTION rx_teste_volta_rodada() RETURNS integer LANGUAGE plpgsql AS $$
DECLARE r record; n integer := 0;
BEGIN
  DELETE FROM estado_workflows e WHERE e.workflow = 'teste_volta'
     AND NOT EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = e.chave AND lower(btrim(COALESCE(c.modalidade, ''))) = 'teste'
                        AND btrim(COALESCE(c.status, '')) NOT IN ('Dados apagados', 'Cancelado'));
  FOR r IN SELECT e.chave FROM estado_workflows e WHERE e.workflow = 'teste_volta' AND NOT COALESCE((e.valor ->> 'travada')::boolean, false) ORDER BY 1 LOOP
    PERFORM rx_teste_volta_aplicar(r.chave); n := n + 1;
  END LOOP;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_teste_volta_rodada() IS 'O 25, de hora em hora, antes de ler os cadastros: recalcula a volta das clínicas marcadas que ainda não voltaram e tira a marca de quem não está mais em teste; devolve quantas recalculou (sql/253, DEC-451).';

-- ============================================================ 4) antes da volta, a retomada espera
CREATE OR REPLACE FUNCTION rx_teste_espera_inicio(c cadastro) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' AND btrim(COALESCE(c.data_golive, '')) = ''
     AND COALESCE((rx_teste_volta_info(c.cliente_id) ->> 'volta')::date > rx_central_hoje(), false);
$$;
COMMENT ON FUNCTION rx_teste_espera_inicio(cadastro) IS 'A clínica em teste que ainda não foi ao ar, com o teste marcado na Central para contar da volta e a volta ainda por vir: a retomada não cobra o WhatsApp dela (sql/253, DEC-451).';

DO $patch$
DECLARE
  -- a função, o trecho de hoje e o trecho novo (uma vez em cada função)
  t text[]; v_def text;
  trocas text[][] := ARRAY[
    ARRAY['rx_retomada_lote(integer)',
          'AND btrim(COALESCE(c.data_golive, '''')) = ''''
       AND lower(btrim(COALESCE(c.email, '''')))',
          'AND btrim(COALESCE(c.data_golive, '''')) = '''' AND NOT rx_teste_espera_inicio(c)   -- sql/253 (DEC-451)
       AND lower(btrim(COALESCE(c.email, '''')))'],
    ARRAY['rx_retomada_maria_conectar()',
          'AND btrim(COALESCE(c.data_golive, '''')) = ''''
       AND EXISTS',
          'AND btrim(COALESCE(c.data_golive, '''')) = '''' AND NOT rx_teste_espera_inicio(c)   -- sql/253 (DEC-451)
       AND EXISTS'],
    ARRAY['rx_central_tela_cliente_ind(text)', '''fim_teste'', rx_central_dia(c.trial_fim),',
          '''fim_teste'', rx_central_dia(c.trial_fim), ''teste_volta'', rx_teste_volta_info(c.cliente_id),']];
BEGIN
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_def := pg_get_functiondef(t[1]::regprocedure);
    IF position(t[3] IN v_def) > 0 THEN CONTINUE; END IF;
    IF (length(v_def) - length(replace(v_def, t[2], ''))) / length(t[2]) <> 1 THEN
      RAISE EXCEPTION 'sql/253: o trecho não apareceu uma vez na %; nada foi mudado', t[1];
    END IF;
    EXECUTE replace(v_def, t[2], t[3]);
  END LOOP;
END $patch$;

-- ============================================================ 5) a marca na Central
DO $patch$
DECLARE
  v_fn regprocedure := 'rx_central_cliente(text,jsonb,bigint,text,text)'::regprocedure;
  v_def text := pg_get_functiondef(v_fn);
  v_velho text := $velho$    IF lower(btrim(c.modalidade)) <> 'teste' THEN RAISE EXCEPTION 'A clínica não está em teste.'; END IF;
    IF btrim(c.status) NOT IN ('Ativo', 'Teste encerrado')$velho$;
  v_novo text := $novo$    IF lower(btrim(c.modalidade)) <> 'teste' THEN RAISE EXCEPTION 'A clínica não está em teste.'; END IF;
    -- sql/253 (DEC-451): o teste conta do primeiro dia de atendimento depois desta data, pela agenda da clínica.
    IF btrim(COALESCE(d ->> 'volta_depois_de', '')) <> '' THEN
      v_dia := CASE WHEN btrim(d ->> 'volta_depois_de') ~ '^\d{4}-\d{2}-\d{2}$' THEN rx_central_dia(d ->> 'volta_depois_de') END;
      IF v_dia IS NULL OR v_dia NOT BETWEEN hoje AND hoje + 30 THEN RAISE EXCEPTION 'A data da volta: de hoje a 30 dias.'; END IF;
      IF length(v_motivo) < 5 THEN RAISE EXCEPTION 'Escreva o motivo (5 letras ou mais).'; END IF;
      IF btrim(c.status) NOT IN ('Em teste', 'Aguardando dados', 'Em implantação', 'Ativo') THEN RAISE EXCEPTION 'A clínica está %: não dá para contar o teste da volta.', btrim(c.status); END IF;
      IF btrim(c.asaas_cobranca_em) <> '' THEN RAISE EXCEPTION 'A cobrança do fim do teste já existe: estenda em dias, que o vencimento vai junto.'; END IF;
      antes := jsonb_build_object('trial_fim', c.trial_fim);
      INSERT INTO estado_workflows (workflow, chave, valor) VALUES ('teste_volta', c.cliente_id, jsonb_build_object('depois_de', v_dia, 'travada', false))
      ON CONFLICT (workflow, chave) DO UPDATE SET valor = EXCLUDED.valor, atualizado_em = now();
      -- Antes do go-live, a data fica só na marca (marcar de novo troca); depois dele, o teste nunca encurta. O aviso do fim volta a valer.
      linha := jsonb_build_object('cliente_id', c.cliente_id, 'atualizado_em', agora_txt, 'expurgo_aviso', '')
            || CASE WHEN btrim(c.trial_aviso) !~ '^painel ' THEN jsonb_build_object('trial_aviso', '') ELSE '{}' END;
      PERFORM rx_tabela_atualizar('cadastro', 'cliente_id', linha);
      v_dia := rx_teste_volta_aplicar(c.cliente_id);
      SELECT CASE WHEN btrim(data_golive) = '' THEN (v_dia + 7)::text ELSE trial_fim END INTO v_valor FROM cadastro WHERE cliente_id = c.cliente_id;
      SELECT CASE WHEN (valor ->> 'sem_dia')::boolean THEN 'A agenda não tem dia de atendimento depois dessa data: o teste não começa a contar até ter.'
                  ELSE 'O teste conta de ' || to_char(v_dia, 'DD/MM/YYYY') || ', o primeiro dia de atendimento, até ' || to_char(v_valor::date, 'DD/MM/YYYY') || '. Se a agenda mudar antes, a data acompanha.' END
        INTO v_txt FROM estado_workflows WHERE workflow = 'teste_volta' AND chave = c.cliente_id;
      INSERT INTO combinados_comerciais (cliente_id, tipo, detalhe, motivo, combinado, sessao_id)
      VALUES (c.cliente_id, 'volta_teste', jsonb_build_object('depois_de', d ->> 'volta_depois_de', 'volta', v_dia, 'antes', c.trial_fim, 'depois', v_valor), left(v_motivo, 300), left(v_combinado, 500), p_sessao);
      v_id := rx_central_registrar('teste_volta_marcada', jsonb_build_object('cliente_id', c.cliente_id, 'antes', antes, 'depois', jsonb_build_object('fim_previsto', v_valor, 'volta', v_dia)), p_ip, p_nav, p_sessao);
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'registro_id', v_id, 'mensagem', v_txt),
        'aviso_equipe', '⏳ Central RXSync: ' || v_nome || ' (' || c.cliente_id || '). ' || v_txt);
    END IF;
    IF btrim(c.status) NOT IN ('Ativo', 'Teste encerrado')$novo$;
BEGIN
  IF position('sql/253 (DEC-451)' IN v_def) = 0 THEN
    IF (length(v_def) - length(replace(v_def, v_velho, ''))) / length(v_velho) <> 1 THEN
      RAISE EXCEPTION 'sql/253: o trecho do teste_estender não apareceu uma vez na rx_central_cliente; nada foi mudado';
    END IF;
    EXECUTE replace(v_def, v_velho, v_novo);
  END IF;
END $patch$;
COMMENT ON FUNCTION rx_central_cliente(text, jsonb, bigint, text, text) IS 'As ações da Central na ficha da clínica (workflow 04). Desde o sql/209 (DEC-392), "Liberar um recurso" vale também no teste grátis em curso, qualquer que seja o plano escolhido: a liberação passa a valer sozinha quando a clínica fica num plano sem o recurso. Desde o sql/253 (DEC-451), "Estender o teste" aceita a data (volta_depois_de) depois da qual o primeiro dia de atendimento da agenda começa a contar os 7 dias.';
