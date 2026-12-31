-- RXSync: a integração com o Reservio passa a usar os serviços do Reservio (#220, DEC-173).
-- O que é:
--   1. integracoes_agenda: os serviços que a assistente pode oferecer (servicos_ia, cada um com o "quando usar" e se é de
--      convênio), a leitura inicial em partes (leitura_link e leitura_completa, R-06) e a confirmação de que a conta do
--      Reservio é só de teste (teste_confirmado_em, R-12). A escolha de "um serviço só" (servico_id) deixa de valer; os
--      serviços já escolhidos passam para a lista nova.
--   2. agendamentos: o profissional, o serviço, o início e o fim da reserva como estão no Reservio (R-03, R-07).
--   3. integracao_pendencias: o que a equipe precisa fazer à mão no Reservio porque a API dele não deixa (cancelar,
--      cancelar a reserva antiga de uma consulta remarcada, lançar, bloquear um horário), com quem fez e quando (R-05,
--      R-11). Aparece no painel; a resolvida sai depois de 30 dias.
--   4. O mesmo negócio do Reservio não fica ligado a duas clínicas da RXSync (gatilho rx_integracao_negocio_unico, R-12).
--      A clínica de teste (interna) que estiver ligada ao negócio de outra clínica é desligada aqui, e as consultas que
--      vieram do Reservio saem dela (o "Desconectar agora" da #220).
--   5. Funções: rx_reservio_estado e rx_reservio_info (o workflow 10 sabe se usa o Reservio e o que oferecer),
--      rx_integracao_pendencias e rx_integracao_pendencia_resolver (painel), rx_clinica_apagar (com as pendências) e
--      rx_painel_acao_nivel (as ações novas do painel no workflow 12).
-- Quem usa: workflows 10 (assistente), 12 (integração), 24 (painel, que chama o 12) e o painel.
-- Pode rodar de novo sem problema: ADD COLUMN / CREATE ... IF NOT EXISTS / CREATE OR REPLACE; o desligamento da clínica de
--   teste só pega quem ainda está ligado ao negócio de outra clínica.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_clinica_apagar (sql/047) e
--   rx_painel_acao_nivel (sql/077); o que mudou está marcado "sql/078".
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) integracoes_agenda

ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS servicos_ia jsonb NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS leitura_link text;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS leitura_completa boolean NOT NULL DEFAULT false;
ALTER TABLE integracoes_agenda ADD COLUMN IF NOT EXISTS teste_confirmado_em timestamptz;
COMMENT ON COLUMN integracoes_agenda.servicos_ia IS 'Serviços do Reservio que a assistente pode oferecer (DEC-173): [{id, quando_usar, convenio}]. O nome e a duração vêm de opcoes.servicos. Vazio = a assistente não marca pelo Reservio (avisa a equipe).';
COMMENT ON COLUMN integracoes_agenda.leitura_link IS 'Leitura inicial em partes (R-06, sql/078): a próxima página das reservas a ler na rodada seguinte; vazio = começar do início.';
COMMENT ON COLUMN integracoes_agenda.leitura_completa IS 'A leitura de todas as reservas já terminou (R-06, sql/078). Volta a false a cada 30 minutos quando o Reservio não aceita a ordem por atualização.';
COMMENT ON COLUMN integracoes_agenda.teste_confirmado_em IS 'Clínica de teste (interna): quando confirmou "esta conta do Reservio é só de teste" ao conectar (R-12, sql/078).';
COMMENT ON COLUMN integracoes_agenda.servico_id IS 'Até o sql/078: o serviço único que a assistente usava. Desde a DEC-173, só guarda o histórico; quem vale é servicos_ia.';
COMMENT ON COLUMN integracoes_agenda.status IS 'novo | ok | erro | token_recusado (sql/078, R-08: o Reservio recusou o token; nada mais é pedido a ele até conectar de novo) | desconectado';

-- Os serviços já escolhidos (um só, até aqui) passam para a lista nova, sem o "quando usar".
UPDATE integracoes_agenda i SET servicos_ia = jsonb_build_array(jsonb_build_object('id', i.servico_id, 'quando_usar', '', 'convenio', false))
WHERE COALESCE(i.servico_id, '') <> '' AND i.servicos_ia = '[]'::jsonb;

-- ============================================================ 2) agendamentos

ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_recurso_id text;
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_recurso_nome text;
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_servico_id text;
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_inicio timestamptz;
ALTER TABLE agendamentos ADD COLUMN IF NOT EXISTS externo_fim timestamptz;
COMMENT ON COLUMN agendamentos.externo_recurso_id IS 'Profissional da reserva no Reservio (R-07, sql/078). A consulta de um profissional não ocupa o horário de outro.';
COMMENT ON COLUMN agendamentos.externo_recurso_nome IS 'Nome do profissional no Reservio, para o painel e para a assistente dizer com quem é (sql/078).';
COMMENT ON COLUMN agendamentos.externo_servico_id IS 'Serviço da reserva no Reservio (sql/078).';
COMMENT ON COLUMN agendamentos.externo_inicio IS 'Início da reserva como está no Reservio (sql/078): se a mudança na RXSync for recusada lá, a consulta volta a este horário.';
COMMENT ON COLUMN agendamentos.externo_fim IS 'Fim da reserva como está no Reservio (sql/078).';

-- ============================================================ 3) o que a equipe faz à mão no Reservio

CREATE TABLE IF NOT EXISTS integracao_pendencias (
  id             bigserial PRIMARY KEY,
  cliente_id     text NOT NULL,
  plataforma     text NOT NULL DEFAULT 'reservio',
  tipo           text NOT NULL CHECK (tipo IN ('cancelar', 'cancelar_antiga', 'lancar', 'bloquear')),
  agendamento_id bigint REFERENCES agendamentos (id) ON DELETE CASCADE,
  externo_id     text,
  inicio         timestamptz,
  fim            timestamptz,
  quem           text NOT NULL DEFAULT 'sistema' CHECK (quem IN ('paciente', 'equipe', 'assistente_gestao', 'api', 'sistema')),
  criado_em      timestamptz NOT NULL DEFAULT now(),
  avisado_em     timestamptz,
  resolvido_em   timestamptz,
  resolvido_por  text CHECK (resolvido_por IS NULL OR resolvido_por IN ('equipe', 'reservio', 'desconectado'))
);
COMMENT ON TABLE integracao_pendencias IS 'O que a equipe precisa fazer à mão no Reservio, porque a API não cancela, não muda nem bloqueia (DEC-173, R-05, R-11). Sem dado do paciente: o nome vem da consulta (agendamento_id). O 12 avisa (WhatsApp de alertas ou Telegram, sem dado de paciente) e o painel mostra até a equipe tocar em "Já fiz no Reservio" ou o Reservio mostrar a reserva cancelada. A resolvida sai depois de 30 dias.';
COMMENT ON COLUMN integracao_pendencias.tipo IS 'cancelar (a consulta foi cancelada na RXSync) | cancelar_antiga (a consulta foi remarcada: a reserva antiga ficou no Reservio) | lancar (a consulta não entrou no Reservio) | bloquear (horário bloqueado na RXSync)';
COMMENT ON COLUMN integracao_pendencias.externo_id IS 'A reserva no Reservio que precisa ser cancelada (cancelar, cancelar_antiga). Vazio em lancar e bloquear.';
COMMENT ON COLUMN integracao_pendencias.inicio IS 'O horário da reserva no Reservio (para a equipe achar lá).';
COMMENT ON COLUMN integracao_pendencias.quem IS 'Quem fez a mudança na RXSync: paciente (pela assistente), equipe (painel), assistente_gestao, api ou sistema. O aviso usa isto, nunca "o paciente cancelou" quando não foi ele (R-05).';
COMMENT ON COLUMN integracao_pendencias.avisado_em IS 'Quando o 12 mandou o aviso (WhatsApp de alertas ou Telegram).';
COMMENT ON COLUMN integracao_pendencias.resolvido_por IS 'equipe ("Já fiz no Reservio" no painel) | reservio (a reserva voltou cancelada na sincronização) | desconectado (a integração foi desligada)';
CREATE INDEX IF NOT EXISTS integracao_pendencias_abertas ON integracao_pendencias (cliente_id) WHERE resolvido_em IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS integracao_pendencias_reserva_uk ON integracao_pendencias (cliente_id, tipo, externo_id)
  WHERE resolvido_em IS NULL AND externo_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS integracao_pendencias_consulta_uk ON integracao_pendencias (agendamento_id, tipo)
  WHERE resolvido_em IS NULL AND externo_id IS NULL;

-- ============================================================ 4) um negócio do Reservio, uma clínica (R-12)

-- A clínica de teste (interna) ligada ao negócio de outra clínica é desligada: o token sai e as consultas futuras que
-- vieram do Reservio saem da agenda dela (como o "Desconectar" do painel).
WITH dup AS (
  SELECT t.cliente_id FROM integracoes_agenda t
  JOIN cadastro c ON c.cliente_id = t.cliente_id AND (upper(btrim(COALESCE(c.interna, ''))) = 'SIM' OR t.cliente_id = 'RX-TESTE-INTERNA')
  WHERE t.ativo AND t.token_cripto IS NOT NULL AND COALESCE(t.business_id, '') <> ''
    AND EXISTS (SELECT 1 FROM integracoes_agenda o WHERE o.cliente_id <> t.cliente_id AND o.plataforma = t.plataforma
                AND o.business_id = t.business_id AND o.ativo AND o.token_cripto IS NOT NULL)
), apaga AS (
  DELETE FROM agendamentos a USING dup WHERE a.cliente_id = dup.cliente_id AND a.origem_externa IS NOT NULL AND a.inicio > now()
  RETURNING 1
)
UPDATE integracoes_agenda i SET ativo = false, token_cripto = NULL, cursor_em = NULL, status = 'desconectado', atualizado_em = now()
FROM dup WHERE i.cliente_id = dup.cliente_id;

-- Daqui em diante, o banco recusa ligar um negócio que já está ligado (ativo, com token) a outra clínica. O 12 confere
-- antes e explica no painel; isto é a trava final.
CREATE OR REPLACE FUNCTION rx_integracao_negocio_unico() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.ativo AND NEW.token_cripto IS NOT NULL AND COALESCE(NEW.business_id, '') <> '' AND EXISTS (
       SELECT 1 FROM integracoes_agenda o WHERE o.cliente_id <> NEW.cliente_id AND o.plataforma = NEW.plataforma
          AND o.business_id = NEW.business_id AND o.ativo AND o.token_cripto IS NOT NULL) THEN
    RAISE EXCEPTION 'negocio_em_uso: este negócio do % já está ligado a outra clínica da RXSync', NEW.plataforma;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS integracao_negocio_unico ON integracoes_agenda;
CREATE TRIGGER integracao_negocio_unico BEFORE INSERT OR UPDATE OF ativo, token_cripto, business_id, plataforma ON integracoes_agenda
  FOR EACH ROW EXECUTE FUNCTION rx_integracao_negocio_unico();

-- ============================================================ 5) funções

-- Se a assistente marca pelo Reservio (DEC-173), decidido no banco, nunca pela IA:
--   desligado (sem Reservio: tudo como antes) | token_recusado (R-08: não marca; avisa a equipe) |
--   sem_servicos (nenhum serviço marcado: não marca; avisa a equipe) | pronto (horários e reservas pelo Reservio, na hora).
CREATE OR REPLACE FUNCTION rx_reservio_estado(p_cliente text) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT COALESCE((
    SELECT CASE WHEN i.status = 'token_recusado' THEN 'token_recusado'
                WHEN jsonb_typeof(i.servicos_ia) <> 'array' OR jsonb_array_length(i.servicos_ia) = 0 THEN 'sem_servicos'
                ELSE 'pronto' END
      FROM integracoes_agenda i JOIN cadastro c ON c.cliente_id = i.cliente_id
     WHERE i.cliente_id = p_cliente AND i.plataforma = 'reservio' AND i.ativo AND i.token_cripto IS NOT NULL
       AND COALESCE(i.business_id, '') <> '' AND upper(btrim(COALESCE(c.func_reservio, ''))) = 'SIM'
     ORDER BY c.row_number LIMIT 1), 'desligado');
$$;

-- O que a assistente precisa saber para escolher o serviço (DEC-173): os serviços marcados, com o nome e a duração do
-- Reservio, o "quando usar" da clínica e se é de convênio; e os profissionais (só o escolhido, se a clínica escolheu um).
CREATE OR REPLACE FUNCTION rx_reservio_info(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('estado', rx_reservio_estado(p_cliente),
    'servicos', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', s->>'id', 'nome', COALESCE(o->>'nome', 'Serviço'),
                   'duracao_min', NULLIF(o->>'duracao_min', '')::int, 'quando_usar', left(COALESCE(s->>'quando_usar', ''), 200),
                   'convenio', COALESCE((s->>'convenio')::boolean, false)) ORDER BY n)
                FROM integracoes_agenda i, jsonb_array_elements(i.servicos_ia) WITH ORDINALITY AS x(s, n)
                LEFT JOIN LATERAL (SELECT e FROM jsonb_array_elements(COALESCE(i.opcoes->'servicos', '[]'::jsonb)) e WHERE e->>'id' = s->>'id' LIMIT 1) so(o) ON true
               WHERE i.cliente_id = p_cliente), '[]'::jsonb),
    'profissionais', COALESCE((SELECT jsonb_agg(r->>'nome' ORDER BY r->>'nome')
                FROM integracoes_agenda i, jsonb_array_elements(COALESCE(i.opcoes->'recursos', '[]'::jsonb)) r
               WHERE i.cliente_id = p_cliente AND (COALESCE(i.recurso_id, '') = '' OR r->>'id' = i.recurso_id)), '[]'::jsonb));
$$;

-- O que a equipe precisa fazer no Reservio, para o painel (Hoje e a tela da integração): as pendências abertas, com a
-- consulta (nome, serviço) quando ela ainda existe. Só da clínica pedida.
CREATE OR REPLACE FUNCTION rx_integracao_pendencias(p_cliente text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', p.id, 'tipo', p.tipo, 'inicio', p.inicio, 'fim', p.fim, 'quem', p.quem,
           'criado_em', p.criado_em, 'consulta_id', a.id, 'nome', a.nome_paciente, 'servico', a.servico,
           'profissional', a.externo_recurso_nome) ORDER BY p.inicio NULLS LAST, p.id), '[]'::jsonb)
  FROM (SELECT * FROM integracao_pendencias WHERE cliente_id = p_cliente AND resolvido_em IS NULL ORDER BY inicio NULLS LAST, id LIMIT 100) p
  LEFT JOIN agendamentos a ON a.id = p.agendamento_id AND a.cliente_id = p.cliente_id;
$$;

-- "Já fiz no Reservio" (painel): resolve a pendência da clínica e apaga as resolvidas há mais de 30 dias.
CREATE OR REPLACE FUNCTION rx_integracao_pendencia_resolver(p_cliente text, p_id bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  UPDATE integracao_pendencias SET resolvido_em = now(), resolvido_por = 'equipe'
   WHERE cliente_id = p_cliente AND id = p_id AND resolvido_em IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  DELETE FROM integracao_pendencias WHERE cliente_id = p_cliente AND resolvido_em < now() - interval '30 days';
  RETURN jsonb_build_object('ok', n > 0, 'pendencias', rx_integracao_pendencias(p_cliente));
END $$;

-- Fim do teste e do contrato: a mesma do sql/047, mais as pendências da integração (sql/078).
CREATE OR REPLACE FUNCTION rx_clinica_apagar(p_cliente_id text) RETURNS json LANGUAGE plpgsql AS $$
DECLARE r jsonb := '{}'::jsonb; n int;
BEGIN
  IF COALESCE(btrim(p_cliente_id), '') = '' THEN RAISE EXCEPTION 'rx_clinica_apagar: cliente vazio'; END IF;
  -- Asaas da clínica (sql/038): a chave cifrada e os links das consultas. O registro do aceite (aceites_documentos)
  -- fica, como o aceites_registro: é prova do contrato.
  DELETE FROM importacoes_agenda     WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('importacoes_agenda', n);
  DELETE FROM pagamentos_consulta    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pagamentos', n);
  DELETE FROM integracoes_pagamento  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao_pagamento', n);
  DELETE FROM respostas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('respostas', n);
  DELETE FROM perguntas_preconsulta WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('perguntas', n);
  -- sql/078: as pendências da integração (as ligadas a uma consulta também sairiam com ela)
  DELETE FROM integracao_pendencias WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pendencias_integracao', n);
  DELETE FROM agendamentos          WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('agendamentos', n);
  DELETE FROM grade_horarios        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('grade', n);
  DELETE FROM fila_espera           WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('fila', n);
  DELETE FROM documentos_recebidos  WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('documentos', n);
  DELETE FROM uso_mensagens         WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('uso', n);
  DELETE FROM integracoes_agenda    WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('integracao', n);
  DELETE FROM feriados_config       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('feriados', n);
  DELETE FROM grade_medicos         WHERE cliente_id = p_cliente_id;
  DELETE FROM funcoes_medico        WHERE cliente_id = p_cliente_id;
  DELETE FROM tipos_consulta        WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('tipos', n);
  DELETE FROM medicos               WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('medicos', n);
  DELETE FROM relacionamento_envios WHERE cliente_id = p_cliente_id;
  DELETE FROM api_envios            WHERE cliente_id = p_cliente_id;
  DELETE FROM api_uso               WHERE cliente_id = p_cliente_id;
  DELETE FROM api_chaves            WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('chaves', n);
  DELETE FROM avisos_saida          WHERE cliente_id = p_cliente_id;
  DELETE FROM avisos_destinos       WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('avisos_destino', n);
  DELETE FROM clinica_ultimo_envio  WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes_juntados    WHERE cliente_id = p_cliente_id;
  -- pacientes_exclusoes fica (sql/047, DEC-105): é a prova de que o pedido do titular foi atendido, sem dado pessoal.
  DELETE FROM importacoes_pacientes WHERE cliente_id = p_cliente_id;
  DELETE FROM pacientes             WHERE cliente_id = p_cliente_id; GET DIAGNOSTICS n = ROW_COUNT; r := r || jsonb_build_object('pacientes', n);
  RETURN r::json;
END $$;

-- (cópia do sql/077; sql/078: as ações novas do painel no workflow 12, para todos: integracao_horarios (os horários livres
-- do Reservio na "Nova consulta") e integracao_pendencia_resolver ("Já fiz no Reservio"))
CREATE OR REPLACE FUNCTION rx_painel_acao_nivel(p_acao text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_acao = ANY (ARRAY[
      -- 24: a conta (abrir e salvar; o salvar tem a trava dos campos), a agenda, os pacientes e os resultados
      'abrir', 'salvar', 'reenviar', 'indicadores',
      'agenda_listar', 'agenda_criar', 'agenda_editar', 'agenda_cancelar', 'agenda_excluir', 'agenda_excluir_cancelados',
      'agenda_documentos', 'agenda_documento_excluir', 'agenda_fila', 'agenda_avaliacoes', 'agenda_visto', 'agenda_pago',
      'agenda_pagamento_enviar', 'agenda_importar', 'agenda_importacoes', 'agenda_importacao_desfazer', 'agenda_grade_listar',
      'agenda_grade_salvar', 'agenda_feriados_ver', 'agenda_feriados_salvar', 'agenda_medicos_listar', 'agenda_medico_salvar',
      'agenda_medico_ativo', 'agenda_tipo_salvar', 'agenda_tipo_ativo', 'agenda_grade_medico_salvar', 'agenda_medico_funcao',
      'agenda_preconsulta_listar', 'agenda_pergunta_salvar', 'agenda_pergunta_ativo',
      -- 24: desmarcar "vista" e desfazer o cancelamento (sql/066, S10 e S13)
      'agenda_visto_desfazer', 'agenda_cancelar_desfazer',
      -- 24: "Precisam de você" em Hoje (sql/067, S3)
      'agenda_chamados', 'agenda_chamado_resolver',
      -- 24: "Chegou" e "Faltou" numa consulta que já passou (sql/075, S4)
      'agenda_comparecimento',
      -- 24: as perguntas frequentes da assistente (sql/076, S2)
      'faq_listar', 'faq_salvar',
      -- 24: a conversa da consulta, só leitura (sql/077, S5)
      'agenda_conversa',
      'paciente_listar', 'paciente_ver', 'paciente_salvar', 'paciente_duplicados', 'paciente_juntar', 'paciente_excluir',
      'paciente_nao_contatar', 'paciente_importar', 'paciente_importacao_desfazer', 'paciente_importacoes',
      -- 12: integração da agenda (Reservio)
      'integracao_status', 'integracao_conectar', 'integracao_configurar', 'integracao_atualizar_opcoes',
      'integracao_sincronizar', 'integracao_desconectar',
      -- 12: os horários livres do Reservio e "Já fiz no Reservio" (sql/078, DEC-173)
      'integracao_horarios', 'integracao_pendencia_resolver',
      -- 23: situação do WhatsApp e o teste
      'conexao_status', 'conexao_testar', 'conexao_whatsapp',
      -- 32: situação do Asaas da clínica
      'asaas_situacao',
      -- 29: os Termos (a equipe só vê)
      'termos_estado',
      -- 13: recado aos pacientes pelo assistente do painel (sql/052, decisão do Jean de 20/10/2026)
      'assistente_recado',
      -- 29: pausar e retomar a assistente (sql/060, #183, DEC-136)
      'assistente_estado', 'assistente_pausar', 'assistente_retomar'
    ]) THEN 'todos'
    WHEN p_acao = ANY (ARRAY[
      -- 24: Conta › Plano e pagamento e o link de conexão do WhatsApp
      'assinatura_ver', 'assinatura_trocar_plano', 'assinatura_cancelar', 'assinatura_desistir', 'assinatura_pedido',
      'assinatura_pagar_teste', 'conexao_pedir',
      -- 23: o código para conectar o WhatsApp
      'conexao_qr',
      -- 29: Conta › Acessos recentes (sql/060, #184, DEC-136)
      'acessos_recentes',
      -- 32: conectar e desconectar o Asaas da clínica
      'asaas_conectar', 'asaas_desconectar',
      -- 29: Termos, equipe, exclusão da conta e "Baixar meus dados"
      'termos_aceitar', 'equipe_listar', 'equipe_convidar', 'equipe_remover', 'conta_exclusao_pedir', 'dados_exportar'
    ]) THEN 'dono'
    ELSE 'dono' END;
$$;
