SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/159 · Reservio: a consulta nova entra pela data da consulta, e a RXSync conta "Reservio hoje / RXSync hoje"
-- (DEC-312, o incidente de 08/12/2026 na CLI-904, que continuou depois do sql/158;
-- docs/incidentes/2026-12-07-reservio-agenda-parada.md).
-- Quem usa: o workflow 12 ("Integrações ativas" e "Sincronizar"). Pode rodar de novo (IF NOT EXISTS, CREATE OR REPLACE
-- e o item 4 só mexe no que ainda não foi mexido).
-- O que é:
--   1) integracoes_agenda ganha a leitura pela data da consulta (a lista de horários do Reservio, do mais longe para o
--      mais perto, de 60 dias à frente até hoje, de 10 em 10 minutos): janela_em, janela_link, janela_parcial,
--      janela_ignorar, janela_contagem e janela_aviso_em. O horário que a RXSync não tem tem a reserva buscada e trazida;
--      a contagem do dia fica gravada a cada leitura e vai à Central › Avisos na primeira vez, quando fica diferente
--      (no máximo a cada 6 horas) e quando volta a ficar igual (também depois de um erro);
--   2) integracoes_agenda.leitura_inicio_em: o começo da releitura de todas as reservas. Quando ela termina, o marco da
--      leitura pela criação volta a esse começo (antes ficava no começo da última rodada, e a reserva criada no meio da
--      releitura nunca era lida);
--   3) rx_agenda_ligar_reserva (copiada do sql/051): a reserva do Reservio só se liga a uma consulta confirmada da RXSync
--      (mesmo início e telefone). Antes, ligava-se a uma cancelada, e a consulta nova não entrava;
--   4) a correção de agora: a releitura que estiver no meio começa a contar do sql/158 (ou de 2 dias atrás), e o marco
--      das leituras já completas volta 1 dia (as reservas criadas no meio da releitura do sql/158 são lidas).
-- Nada aqui guarda dado de paciente: a contagem tem só números, e o "janela_ignorar" só os códigos dos horários.
-- =====================================================================================================================

-- ============================================================ 1) a leitura pela data da consulta
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS janela_em timestamptz;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS janela_link text;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS janela_parcial jsonb;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS janela_ignorar jsonb;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS janela_contagem jsonb;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS janela_aviso_em timestamptz;
COMMENT ON COLUMN integracoes_agenda.janela_em IS 'Quando começou a última leitura pela data da consulta (DEC-312, sql/159): a lista de horários do Reservio, de 60 dias à frente até hoje. Uma nova começa 10 minutos depois.';
COMMENT ON COLUMN integracoes_agenda.janela_link IS 'A próxima página da leitura pela data que ainda não terminou (a lista longa é lida em várias rodadas, 10 páginas por rodada). Vazio = terminou.';
COMMENT ON COLUMN integracoes_agenda.janela_parcial IS 'Os números de hoje da leitura pela data que ainda não terminou (só contagens e os números das consultas já casadas); vira janela_contagem no fim.';
COMMENT ON COLUMN integracoes_agenda.janela_ignorar IS 'Os códigos dos horários do Reservio cuja reserva estava cancelada ou não foi achada, e até quando (6 horas) a leitura pela data não busca de novo. Só códigos.';
COMMENT ON COLUMN integracoes_agenda.janela_contagem IS 'A última contagem do dia (DEC-312): {em, hoje, reservio_hoje, rxsync_hoje, igual, estado (igual | confira | diferente), casadas, trazidas, canceladas_la, cancelar_la, sem_reserva, filtro_ignorado, adiadas, fora, sobrando, paginas} ou {em, erro}. Só números. Lida pelo orquestrador e pelo aviso da Central.';
COMMENT ON COLUMN integracoes_agenda.janela_aviso_em IS 'Quando a contagem foi à Central › Avisos pela última vez (na primeira vez, quando fica diferente, no máximo a cada 6 horas, e quando volta a ficar igual; o erro, no máximo uma vez por dia).';

-- ============================================================ 2) o começo da releitura
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS leitura_inicio_em timestamptz;
COMMENT ON COLUMN integracoes_agenda.leitura_inicio_em IS 'O começo da releitura de todas as reservas (DEC-312, sql/159). No fim dela, o marco da leitura pela criação (cursor_em) volta a esse começo. Vazio = nenhuma releitura no meio.';

-- ============================================================ 3) ligar a reserva só a uma consulta confirmada
-- Copiada do sql/051. Mudança (marcada "sql/159"): só consulta confirmada.
CREATE OR REPLACE FUNCTION rx_agenda_ligar_reserva(p_cliente text, p_plataforma text, p_dados jsonb) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  IF COALESCE(p_cliente, '') = '' OR COALESCE(p_plataforma, '') = '' OR jsonb_typeof(p_dados) IS DISTINCT FROM 'array' THEN RETURN 0; END IF;
  WITH d AS (
    SELECT x.eid, x.tel, x.ini FROM jsonb_to_recordset(p_dados) AS x(eid text, tel text, ini timestamptz, cancelado boolean)
     WHERE COALESCE(x.eid, '') <> '' AND x.ini IS NOT NULL AND NOT COALESCE(x.cancelado, false) AND rx_tel_chave(x.tel) IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM agendamentos b WHERE b.cliente_id = p_cliente AND b.externo_plataforma = p_plataforma AND b.externo_id = x.eid)
  ), par AS (
    SELECT DISTINCT ON (a.id) a.id, d.eid FROM d JOIN agendamentos a ON a.cliente_id = p_cliente AND a.inicio = d.ini
       AND a.externo_id IS NULL AND a.externo_plataforma IS NULL AND COALESCE(a.servico, '') <> 'BLOQUEIO'
       AND a.status = 'confirmado'   -- sql/159: a cancelada não prende a reserva nova
       AND rx_tel_chave(a.telefone_paciente) = rx_tel_chave(d.tel)
     ORDER BY a.id, d.eid
  ), uma AS (SELECT DISTINCT ON (eid) id, eid FROM par ORDER BY eid, id)
  UPDATE agendamentos a SET externo_plataforma = p_plataforma, externo_id = u.eid, alterado_por = p_plataforma, alterado_em = clock_timestamp()
    FROM uma u WHERE a.id = u.id AND a.cliente_id = p_cliente;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_agenda_ligar_reserva(text, text, jsonb) IS 'Liga a reserva da plataforma à consulta confirmada da RXSync com o mesmo início e telefone, ainda sem código (sql/051; sql/159: só confirmada). Devolve quantas ligou.';

-- ============================================================ 4) a correção de agora (CLI-904 e toda clínica com o Reservio)
UPDATE integracoes_agenda SET leitura_inicio_em = COALESCE(reconferencia_desde, now() - interval '2 days'), atualizado_em = now()
 WHERE plataforma = 'reservio' AND ativo AND NOT COALESCE(leitura_completa, false) AND leitura_inicio_em IS NULL;
UPDATE integracoes_agenda SET cursor_em = LEAST(cursor_em, now() - interval '1 day'), atualizado_em = now()
 WHERE plataforma = 'reservio' AND ativo AND leitura_completa AND cursor_em IS NOT NULL AND janela_em IS NULL;
