SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/201 · Arrastar para remarcar: os horários livres da semana inteira, sem o "LIMIT 400" do sql/200 (DEC-370).
-- O que é: pedido do Jean de 13/12/2026 (item 1). A rx_remarcacao_livres do sql/200 terminava com "LIMIT 400", com a
--   ideia de um teto de 400 horários. Conferido no banco: o LIMIT ficava depois do jsonb_agg, que devolve uma linha só, e
--   não cortava nada (uma grade das 06:00 às 23:00 nos 7 dias devolve os 469 horários da semana, o último dia inteiro).
--   Mesmo assim, o "até 400" do comentário dizia um corte que não existe e ficaria no caminho de quem mexesse na função.
--   Aqui a função é a mesma do sql/200, linha por linha, sem o LIMIT e sem teto: o máximo possível é 14 dias × 96
--   horários de 15 minutos = 1.344, que a resposta aguenta. O cenário 24_agenda_livres_grade_grande confere uma grade de
--   mais de 100 horas por semana com os livres até o último dia.
-- Quem usa: o workflow 24 (agenda_livres). Nada muda para quem já usa: a resposta é a mesma.
-- Pode rodar de novo: sim (CREATE OR REPLACE). Apaga dado: não.
-- =====================================================================================================================
SET client_min_messages = warning;

-- Os horários livres de uma consulta ------------------------------------------------------------------------------------
-- Os horários para onde a consulta pode ir, de 15 em 15 minutos (DEC-363, resposta 5), entre dois dias (até 14), com as
-- conferências do agenda_editar: cabe inteira na grade (a do médico dela no modo médicos, como o editar), não bate em
-- outra consulta (rx_ocupado, sem contar ela mesma) e ainda não passou; e, como pede o desenho, fora dos feriados da
-- clínica (com o func_feriados ligado; os dias em que ela marcou que atende contam). A mesma duração e o mesmo médico.
-- Com o Reservio conectado, os livres são os de lá: devolve {reservio: true} e o painel pede ao 12 (integracao_horarios),
-- como na Nova consulta. Devolve {ok, reservio, duracao_min, livres: [{inicio, fim}]}, todos os livres dos dias pedidos
-- (sem teto: no máximo 14 × 96 = 1.344), ou {ok: false, mensagem}.
CREATE OR REPLACE FUNCTION rx_remarcacao_livres(p_cliente text, p_agendamento bigint, p_de date, p_ate date)
RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE a record; v_tz text; v_modo boolean; v_feriados boolean; v_dur interval; v jsonb;
BEGIN
  SELECT CASE WHEN btrim(COALESCE(x.fuso_horario, '')) IN ('America/Sao_Paulo', 'America/Cuiaba', 'America/Manaus', 'America/Rio_Branco', 'America/Noronha')
              THEN btrim(x.fuso_horario) ELSE 'America/Sao_Paulo' END,
         upper(btrim(COALESCE(x.func_feriados, 'SIM'))) = 'SIM' INTO v_tz, v_feriados
    FROM cadastro x WHERE x.cliente_id = p_cliente ORDER BY x.row_number LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Clínica não encontrada.'); END IF;
  SELECT g.id, g.status, g.servico, g.inicio, g.fim, g.medico_id INTO a FROM agendamentos g WHERE g.cliente_id = p_cliente AND g.id = p_agendamento;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'mensagem', 'Consulta não encontrada.'); END IF;
  IF COALESCE(a.servico, '') = 'BLOQUEIO' OR a.status <> 'confirmado' OR a.inicio <= now() THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Só a consulta futura e confirmada muda de horário por aqui.');
  END IF;
  IF p_de IS NULL OR p_ate IS NULL OR p_ate < p_de OR p_ate - p_de > 13 THEN
    RETURN jsonb_build_object('ok', false, 'mensagem', 'Escolha até 14 dias.');
  END IF;
  IF rx_agenda_reservio_exige(p_cliente) THEN
    RETURN jsonb_build_object('ok', true, 'reservio', true, 'livres', '[]'::jsonb);
  END IF;
  v_modo := rx_modo_medicos(p_cliente);
  v_dur := GREATEST(a.fim - a.inicio, interval '15 minutes');
  SELECT COALESCE(jsonb_agg(jsonb_build_object('inicio', to_char(s.ini AT TIME ZONE v_tz, 'YYYY-MM-DD"T"HH24:MI:SS') || rx_remarcacao_deslocamento(s.ini, v_tz),
                                               'fim', to_char((s.ini + v_dur) AT TIME ZONE v_tz, 'YYYY-MM-DD"T"HH24:MI:SS') || rx_remarcacao_deslocamento(s.ini + v_dur, v_tz))
                            ORDER BY s.ini), '[]'::jsonb) INTO v
    FROM (SELECT ((d::date + make_interval(mins => m)) AT TIME ZONE v_tz) AS ini, d::date AS dia
            FROM generate_series(GREATEST(p_de, (now() AT TIME ZONE v_tz)::date), p_ate, interval '1 day') d,
                 generate_series(0, 1425, 15) m) s
   WHERE s.ini > now() AND s.ini <> a.inicio
     AND NOT (v_feriados AND feriado_nome(p_cliente, s.dia) IS NOT NULL)
     AND CASE WHEN v_modo AND a.medico_id IS NOT NULL THEN rx_na_grade(p_cliente, a.medico_id, s.ini, s.ini + v_dur, v_tz)
              ELSE rx_na_grade(p_cliente, NULL, s.ini, s.ini + v_dur, v_tz) END
     AND NOT rx_ocupado(p_cliente, a.medico_id, s.ini, s.ini + v_dur, a.id, v_modo);
  RETURN jsonb_build_object('ok', true, 'reservio', false, 'duracao_min', (EXTRACT(EPOCH FROM v_dur) / 60)::int, 'livres', v);
END $$;
COMMENT ON FUNCTION rx_remarcacao_livres(text, bigint, date, date) IS 'Arrastar para remarcar (sql/200 e sql/201, DEC-366 e DEC-370): os horários livres de uma consulta (de 15 em 15 minutos, a mesma duração e o mesmo médico), todos os dos dias pedidos (até 14, sem teto), com a grade, o conflito e os feriados; com o Reservio conectado, só diz reservio = true (os livres vêm do 12). Quem usa: workflow 24 (agenda_livres).';
