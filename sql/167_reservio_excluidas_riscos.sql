SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/167 · Reservio: os riscos menores da consulta cancelada que a equipe excluiu (DEC-320, os riscos que ficaram do
-- #417, DEC-313 e sql/160; docs/incidentes/2026-12-07-reservio-agenda-parada.md).
-- Quem usa: o gatilho rx_agenda_excluida_guardar (antes de apagar uma consulta), o painel (rx_integracao_pendencias, a
-- lista "Precisa de você") e o workflow 03 (rx_limpeza_prazos, todo dia). O workflow 12 grava o nome e o horário novo.
-- Pode rodar de novo (ADD COLUMN IF NOT EXISTS, CREATE OR REPLACE; o UPDATE só mexe nas linhas ainda vazias).
-- O que é:
--   1) integracao_reservas_excluidas.cancelado_em nunca fica vazio. A consulta de uma linha antiga (sem a hora do
--      cancelamento, alterado_em vazio) excluída guardava cancelado_em vazio, e o 12 a lia como "cancelada no infinito":
--      toda reserva daquele início e telefone, também a marcada de novo pelo paciente depois da exclusão, ficava presa e
--      virava a tarefa "Cancele no Reservio". Agora, sem a hora do cancelamento, vale a hora da exclusão (ela é sempre
--      depois do cancelamento); as linhas vazias de hoje recebem a própria excluida_em;
--   2) integracao_pendencias.nome_paciente: a tarefa que fica sem a consulta (a consulta excluída, ou a reserva achada pelo
--      12 depois da exclusão) guarda o nome do paciente, para a equipe saber qual reserva cancelar no Reservio. Antes, o
--      aviso e o painel diziam só "consulta". O nome sai 1 dia depois de a tarefa ser resolvida (e a tarefa, em 30 dias);
--   3) rx_agenda_excluida_guardar (copiada do sql/160): a hora da exclusão no lugar da do cancelamento vazia, e o nome na
--      tarefa. Mudanças marcadas "sql/167";
--   4) rx_integracao_pendencias (copiada do sql/078): o nome da consulta ou, sem ela, o da tarefa. Mudança marcada "sql/167";
--   5) rx_integracao_limpar e rx_limpeza_prazos (copiada do sql/138): a limpeza do que a integração guarda passa ao
--      workflow 03, todo dia, de todas as clínicas (antes, só o 12 limpava, e só nas clínicas com a integração ativa, no ar
--      e com o token aceito: a clínica pausada guardava para sempre a chave do telefone). A guardada sem a reserva ligada
--      sai 2 dias depois do horário; a guardada pelo código (só códigos e horários) espera também 400 dias da exclusão,
--      porque a reserva pode ter sido remarcada no Reservio para mais à frente, fora da leitura pela data (60 dias), e o 12
--      não a veria antes de o horário antigo passar (o 12 também passa a guardar o horário novo quando a vê, DEC-320).
--      A guardada que ganha o código perde a chave do telefone (agora e, daqui em diante, pelo 12 ao ligar). A tarefa
--      "Cancele no Reservio" sem a consulta, aberta, com o horário passado há mais de 30 dias, sai como resolvida pelo
--      sistema (a reserva ficou no passado; sem isso, o nome ficaria enquanto a integração existisse).
-- Nada aqui guarda dado de paciente além do nome da tarefa (item 2), que a consulta excluída já tinha.
-- =====================================================================================================================

-- ============================================================ 1) a hora do cancelamento nunca vazia
UPDATE integracao_reservas_excluidas SET cancelado_em = excluida_em WHERE cancelado_em IS NULL;
-- A guardada que já ganhou o código (o 12 achou a reserva pelo início e telefone) não precisa mais da chave do telefone:
-- só a sem código casa por ela. Daqui em diante, o 12 a tira quando liga (DEC-320).
UPDATE integracao_reservas_excluidas SET tel_chave = NULL WHERE externo_id IS NOT NULL AND tel_chave IS NOT NULL;
ALTER TABLE integracao_reservas_excluidas ALTER COLUMN cancelado_em SET NOT NULL;
COMMENT ON COLUMN integracao_reservas_excluidas.cancelado_em IS 'Quando a consulta foi cancelada (alterado_em); sem ela (linha antiga ou importada), a hora da exclusão (sql/167, DEC-320). A reserva criada depois é consulta nova e entra.';
COMMENT ON TABLE integracao_reservas_excluidas IS 'Reservio (sql/160, DEC-313, N1): a reserva de uma consulta cancelada na RXSync que foi excluída antes de a reserva sair do Reservio. O 12 não a traz de volta como consulta nova e guarda o horário novo quando ela é remarcada lá (DEC-320). Sai quando a reserva volta cancelada de lá, quando a integração é apagada ou pelo 03 (rx_integracao_limpar, sql/167): a sem código 2 dias depois do horário; a com código 2 dias depois do horário e 400 dias depois da exclusão. Só códigos, horários e a chave do telefone.';

-- ============================================================ 2) o nome na tarefa sem a consulta
ALTER TABLE integracao_pendencias ADD COLUMN IF NOT EXISTS nome_paciente text;
COMMENT ON COLUMN integracao_pendencias.nome_paciente IS 'sql/167 (DEC-320): o nome do paciente, só na tarefa que ficou sem a consulta (a consulta cancelada que a equipe excluiu, ou a reserva dela achada pelo 12), para a equipe achar a reserva no Reservio. Com a consulta, o nome vem dela. Sai 1 dia depois de a tarefa ser resolvida (rx_integracao_limpar).';
COMMENT ON TABLE integracao_pendencias IS 'O que a equipe precisa fazer à mão no Reservio, porque a API não cancela, não muda nem bloqueia (DEC-173, R-05, R-11). O nome vem da consulta (agendamento_id); a tarefa sem a consulta (excluída) guarda o nome em nome_paciente (sql/167). O 12 avisa (WhatsApp de alertas da clínica ou, sem ele, aviso interno na Central › Avisos, sem dado de paciente) e o painel mostra até a equipe tocar em "Já fiz no Reservio" ou o Reservio mostrar a reserva cancelada. A resolvida sai depois de 30 dias (o 03, todo dia).';

-- ============================================================ 3) o gatilho antes de apagar uma consulta
-- Copiada do sql/160. Mudanças (marcadas "sql/167"): a hora da exclusão no lugar da do cancelamento vazia e o nome na
-- tarefa que fica sem a consulta.
CREATE OR REPLACE FUNCTION rx_agenda_excluida_guardar() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_plat text;
        v_quem text := CASE OLD.alterado_por WHEN 'painel' THEN 'equipe' WHEN 'assistente' THEN 'assistente_gestao' WHEN 'api' THEN 'api'
                                             WHEN 'ia' THEN 'paciente' WHEN 'paciente' THEN 'paciente' ELSE 'sistema' END;
        v_cancelado timestamptz := COALESCE(OLD.alterado_em, now());   -- sql/167: sem a hora do cancelamento, a da exclusão
        v_nome text := NULLIF(btrim(COALESCE(OLD.nome_paciente, '')), '');   -- sql/167
BEGIN
  -- o "Desconectar" do painel (o 12) marca a clínica antes de apagar as consultas que vieram de lá
  IF current_setting('rx.integracao_saindo', true) = OLD.cliente_id THEN RETURN OLD; END IF;
  IF OLD.status <> 'cancelado' OR OLD.externo_aviso IS NOT DISTINCT FROM 'cancel_plataforma' OR COALESCE(OLD.servico, '') = 'BLOQUEIO'
     OR COALESCE(OLD.externo_fim, OLD.fim, OLD.inicio) < now() - interval '1 day' THEN
    RETURN OLD;
  END IF;
  SELECT i.plataforma INTO v_plat FROM integracoes_agenda i
   WHERE i.cliente_id = OLD.cliente_id AND i.ativo AND (OLD.externo_plataforma IS NULL OR i.plataforma = OLD.externo_plataforma);
  IF v_plat IS NULL THEN RETURN OLD; END IF;
  IF OLD.externo_id IS NOT NULL THEN
    INSERT INTO integracao_reservas_excluidas (cliente_id, plataforma, externo_id, inicio, fim, cancelado_em, quem)
    VALUES (OLD.cliente_id, v_plat, OLD.externo_id, COALESCE(OLD.externo_inicio, OLD.inicio), COALESCE(OLD.externo_fim, OLD.fim), v_cancelado, v_quem)   -- sql/167
    ON CONFLICT DO NOTHING;
    -- a tarefa aberta fica, sem a consulta (o ON DELETE CASCADE do sql/078 não a leva), e com o nome (sql/167)
    UPDATE integracao_pendencias SET agendamento_id = NULL, nome_paciente = COALESCE(nome_paciente, v_nome)
     WHERE agendamento_id = OLD.id AND tipo IN ('cancelar', 'cancelar_antiga') AND resolvido_em IS NULL;
    INSERT INTO integracao_pendencias (cliente_id, plataforma, tipo, externo_id, inicio, fim, quem, nome_paciente)
    SELECT OLD.cliente_id, v_plat, 'cancelar', OLD.externo_id, COALESCE(OLD.externo_inicio, OLD.inicio), COALESCE(OLD.externo_fim, OLD.fim), v_quem, v_nome   -- sql/167: o nome
     -- nem a aberta nem a já resolvida (a equipe tocou "Já fiz no Reservio", ou o Reservio cancelou): a resolvida cai no
     -- CASCADE junto com a consulta, e uma nova mandaria "Cancele no Reservio" de novo ao WhatsApp da clínica
     WHERE NOT EXISTS (SELECT 1 FROM integracao_pendencias q WHERE q.cliente_id = OLD.cliente_id AND q.externo_id = OLD.externo_id
                         AND q.tipo IN ('cancelar', 'cancelar_antiga'))
    ON CONFLICT DO NOTHING;
  ELSIF rx_tel_chave(OLD.telefone_paciente) IS NOT NULL THEN
    -- sem a reserva ligada: o início e a chave do telefone; a leitura liga e abre a tarefa se achar a reserva lá (com o
    -- nome que o Reservio tem, sql/167)
    INSERT INTO integracao_reservas_excluidas (cliente_id, plataforma, inicio, fim, tel_chave, cancelado_em, quem)
    VALUES (OLD.cliente_id, v_plat, OLD.inicio, OLD.fim, rx_tel_chave(OLD.telefone_paciente), v_cancelado, v_quem);   -- sql/167
  END IF;
  RETURN OLD;
END $$;

-- ============================================================ 4) o painel mostra o nome da tarefa sem a consulta
-- Copiada do sql/078. Mudança (marcada "sql/167"): o nome da consulta ou, sem ela, o guardado na tarefa.
CREATE OR REPLACE FUNCTION rx_integracao_pendencias(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', p.id, 'tipo', p.tipo, 'inicio', p.inicio, 'fim', p.fim, 'quem', p.quem,
           'criado_em', p.criado_em, 'consulta_id', a.id, 'nome', COALESCE(a.nome_paciente, p.nome_paciente),   -- sql/167
           'servico', a.servico, 'profissional', a.externo_recurso_nome) ORDER BY p.inicio NULLS LAST, p.id), '[]'::jsonb)
  FROM (SELECT * FROM integracao_pendencias WHERE cliente_id = p_cliente AND resolvido_em IS NULL ORDER BY inicio NULLS LAST, id LIMIT 100) p
  LEFT JOIN agendamentos a ON a.id = p.agendamento_id AND a.cliente_id = p.cliente_id;
$$;

-- ============================================================ 5) a limpeza todo dia, de todas as clínicas
CREATE OR REPLACE FUNCTION rx_integracao_limpar() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_excl int; v_pend int; v_nome int;
BEGIN
  -- A guardada sem a reserva ligada (com a chave do telefone): 2 dias depois do horário. A guardada pelo código: 2 dias
  -- depois do horário e 400 dias depois da exclusão (a reserva remarcada lá para mais à frente só aparece na leitura pela
  -- data 60 dias antes; o 12 atualiza o horário quando a vê).
  DELETE FROM integracao_reservas_excluidas
   WHERE COALESCE(fim, inicio) < now() - interval '2 days'
     AND (externo_id IS NULL OR excluida_em < now() - interval '400 days');
  GET DIAGNOSTICS v_excl = ROW_COUNT;
  -- A guardada com o código não guarda a chave do telefone (o 12 já a tira quando liga; aqui é a segunda chance).
  UPDATE integracao_reservas_excluidas SET tel_chave = NULL WHERE externo_id IS NOT NULL AND tel_chave IS NOT NULL;
  -- A tarefa "Cancele no Reservio" sem a consulta, aberta, cujo horário passou há mais de 30 dias: a reserva ficou no
  -- passado e nenhuma leitura a vê mais; sai como resolvida pelo sistema (e o nome sai pela regra abaixo).
  UPDATE integracao_pendencias SET resolvido_em = now(), resolvido_por = 'sistema'
   WHERE resolvido_em IS NULL AND agendamento_id IS NULL AND tipo IN ('cancelar', 'cancelar_antiga')
     AND COALESCE(fim, inicio) < now() - interval '30 days';
  -- As tarefas resolvidas há mais de 30 dias (o 12 e o "Já fiz no Reservio" também apagam, mas só da clínica que passa
  -- por eles).
  DELETE FROM integracao_pendencias WHERE resolvido_em < now() - interval '30 days';
  GET DIAGNOSTICS v_pend = ROW_COUNT;
  -- O nome da tarefa sem a consulta sai 1 dia depois de resolvida (o "Desfazer" do "Já fiz" vale por 10 minutos).
  UPDATE integracao_pendencias SET nome_paciente = NULL WHERE nome_paciente IS NOT NULL AND resolvido_em < now() - interval '1 day';
  GET DIAGNOSTICS v_nome = ROW_COUNT;
  RETURN jsonb_build_object('reservas_excluidas', v_excl, 'tarefas', v_pend, 'nomes', v_nome);
END $$;
COMMENT ON FUNCTION rx_integracao_limpar() IS 'sql/167 (DEC-320): o que a integração de agenda guarda, limpo todo dia pelo 03 (rx_limpeza_prazos), de todas as clínicas: as reservas das canceladas excluídas (a sem código 2 dias depois do horário; a com código, sem a chave do telefone, também 400 dias depois da exclusão), a tarefa sem a consulta com o horário passado há mais de 30 dias (resolvida pelo sistema), as tarefas resolvidas há mais de 30 dias e o nome da tarefa resolvida há mais de 1 dia.';

-- Copiada do sql/138. Mudança (marcada "sql/167"): a limpeza da integração de agenda.
CREATE OR REPLACE FUNCTION rx_limpeza_prazos() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v_hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date; n int; v_mini int; v_cad int; v_cham int; v_parado int; v_marcas int; v_chat int; v_chat_txt int;
        v_integ jsonb;   -- sql/167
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
  -- sql/121 (DEC-259): o cadastro parado há 12 meses.
  v_parado := rx_cadastro_parado_doze_meses();
  -- sql/067 (S3): os chamados de "Precisam de você" saem 30 dias depois, e na hora em que a clínica fica com os dados apagados.
  DELETE FROM atendimento_chamados h WHERE h.criado_em < now() - interval '30 days'
     OR EXISTS (SELECT 1 FROM cadastro c WHERE c.cliente_id = h.cliente_id AND btrim(COALESCE(c.status, '')) = 'Dados apagados');
  GET DIAGNOSTICS v_cham = ROW_COUNT;
  -- sql/125 (DEC-266, Q-CM-4): o pedido do chat da Maria. A dúvida e o nome saem quando a Maria recebe (a
  -- rx_maria_saida_resultado já limpa na hora; aqui é a segunda chance) ou, na reserva, 30 dias depois; a linha inteira
  -- (o telefone com a prova da caixa) sai em 6 meses.
  UPDATE chat_pedidos SET duvida = NULL, nome = NULL
   WHERE (duvida IS NOT NULL OR nome IS NOT NULL) AND (entregue_em IS NOT NULL OR criado_em < now() - interval '30 days');
  GET DIAGNOSTICS v_chat_txt = ROW_COUNT;
  DELETE FROM chat_pedidos WHERE criado_em < now() - interval '6 months';
  GET DIAGNOSTICS v_chat = ROW_COUNT;
  -- sql/124 (DEC-264): as marcas dos leads, depois do mini teste e do cadastro parado (o lead que saiu leva as marcas).
  v_marcas := rx_leads_marcas_limpar();
  -- sql/138 (DEC-285): o pedido do código de criar a conta sai 90 dias depois de criado (a rx_conta_pedir também limpa,
  -- mas só quando chega um pedido novo).
  PERFORM rx_conta_limpar();
  -- sql/167 (DEC-320): o que a integração de agenda guarda, de todas as clínicas (antes, só o 12 limpava, e só nas
  -- clínicas com a integração ativa).
  v_integ := rx_integracao_limpar();
  RETURN jsonb_build_object('pacientes_exclusoes', n, 'mini_teste', v_mini, 'cadastro_5_anos', v_cad, 'cadastro_parado_12_meses', v_parado, 'chamados', v_cham,
                            'leads_marcas', v_marcas, 'chat_textos', v_chat_txt, 'chat_pedidos', v_chat, 'integracao_agenda', v_integ);
END $$;
COMMENT ON FUNCTION rx_limpeza_prazos() IS 'Prazos do sistema que o workflow 03 apaga todo dia: exclusões do titular (5 anos), pedidos de envio das conversas (12 meses), mini teste (90 dias), cadastro 5 anos depois do fim, cadastro parado há 12 meses (sql/121), chamados de "Precisam de você" (30 dias) as marcas dos leads (12 meses ou sem o lead, sql/124) e o pedido do chat da Maria (a dúvida e o nome quando entregues ou em 30 dias, a linha em 6 meses, sql/125), o pedido do código de criar a conta (90 dias, sql/138) e o que a integração de agenda guarda (rx_integracao_limpar, sql/167). sql/059, 062, 065, 067, 107, 121, 124, 125, 138 e 167.';
