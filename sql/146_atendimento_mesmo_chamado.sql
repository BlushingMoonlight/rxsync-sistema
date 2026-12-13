-- RXSync: o detalhe novo vai para o mesmo pedido da equipe (DEC-307, o caso da CLI-904 de 07/12/2026).
-- O que é: quando a assistente das clínicas (workflow 10) já passou um assunto à equipe e a pessoa manda mais um detalhe,
--   a ferramenta acionar_equipe é chamada de novo. Antes, cada chamada mandava outro aviso no WhatsApp de avisos da
--   clínica e trocava o motivo do "Precisam de você" pelo último. Agora:
--   1) atendimento_chamados.equipe_avisada: true quando a equipe já recebeu, por este chamado, o aviso da acionar_equipe no
--      WhatsApp de avisos (o chamado aberto só pelo arquivo, DEC-272, não manda esse aviso: fica false, e o primeiro
--      pedido de uma pessoa nessa conversa ainda avisa);
--   2) rx_chamado_juntar (workflow 10, nó "Juntar ao chamado aberto", antes do aviso): se a conversa tem um chamado
--      aberto em que a equipe já foi avisada e que foi avisado ou atualizado na conversa de agora (nas últimas 12 horas,
--      a medida da DEC-307), junta o motivo novo ao motivo do chamado ("... Também: ..."), atualiza a hora dele e devolve
--      juntou = true; o 10 então não manda outro aviso, não grava outra nota e não abre outro item. A urgência nunca é
--      juntada: avisa a equipe sempre. Fora das 12 horas, avisa de novo. O ambiente de teste do painel nunca junta (nem
--      grava). Nunca dá erro;
--   3) rx_chamado_registrar (cópia do sql/067, com um parâmetro a mais, p_equipe, que tem padrão false): o motivo novo
--      se junta ao que já estava (antes, trocava; a urgência vem na frente), e p_equipe = true (o 10, depois do aviso
--      da acionar_equipe) marca equipe_avisada quando o aviso chegou. O 128 (rx_arquivo_para_equipe) continua chamando com 8 parâmetros.
--      O chamado aberto da conversa é o das últimas 48 horas pela última atualização (antes, pela criação), o mesmo do
--      painel; avisado_em guarda o último acionamento (a hora em que a assistente volta, no painel, segue dele);
--   4) rx_chamados_painel (cópia do sql/074): os abertos das últimas 48 horas pela última atualização (o detalhe
--      juntado não some de Hoje antes do tempo) e o volta_em pelo avisado_em;
--   5) as duas funções que gravam seguram a conversa (pg_advisory_xact_lock) para dois pedidos juntos não abrirem duas
--      linhas nem perderem um motivo.
-- Quem usa: workflow 10 (nós "Juntar ao chamado aberto" e "Registrar chamado no painel"); o 24 lê o motivo como antes
--   (rx_chamados_painel, sem mudança).
-- Pode rodar de novo: ADD COLUMN IF NOT EXISTS (a marcação dos chamados abertos só na primeira vez), DROP FUNCTION IF
--   EXISTS da versão de 8 parâmetros e CREATE OR REPLACE.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_chamado_registrar (sql/067) e
--   rx_chamados_painel (sql/074); só os trechos marcados "sql/146" mudam.
-- Revert: DROP FUNCTION rx_chamado_registrar(text, bigint, bigint, boolean, text, text, text, boolean, boolean) e rodar de
--   novo a do sql/067 e a rx_chamados_painel do sql/074; as colunas e a rx_chamado_juntar podem ficar (o 10 antigo não as
--   usa).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

-- ============================================================ 1) a coluna

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                  WHERE table_name = 'atendimento_chamados' AND column_name = 'equipe_avisada') THEN
    ALTER TABLE atendimento_chamados ADD COLUMN equipe_avisada boolean NOT NULL DEFAULT false; -- a equipe já recebeu o aviso da acionar_equipe
    -- Os chamados abertos de antes: o aviso que chegou conta como dado, menos o do arquivo (que não manda aviso).
    UPDATE atendimento_chamados SET equipe_avisada = aviso_enviado
     WHERE resolvido_em IS NULL AND motivo NOT LIKE 'Mandou foto, PDF ou arquivo%';
  END IF;
END $$;
ALTER TABLE atendimento_chamados ADD COLUMN IF NOT EXISTS avisado_em timestamptz; -- o último acionamento (sql/146)
UPDATE atendimento_chamados SET avisado_em = atualizado_em WHERE avisado_em IS NULL;
COMMENT ON COLUMN atendimento_chamados.avisado_em IS 'O último acionamento da equipe por este chamado (o aviso da acionar_equipe ou o arquivo; sql/146, DEC-307): o volta_em do painel conta dele. O detalhe juntado muda o atualizado_em, não este.';
COMMENT ON COLUMN atendimento_chamados.equipe_avisada IS 'true = a equipe já recebeu, por este chamado, o aviso da acionar_equipe no WhatsApp de avisos (sql/146, DEC-307): o detalhe novo da mesma conversa se junta a ele sem outro aviso. false = ainda não (o chamado aberto só pelo arquivo, ou o aviso que não chegou).';
COMMENT ON COLUMN atendimento_chamados.motivo IS 'O motivo em 1 ou 2 frases, o mesmo do aviso no WhatsApp de avisos (sem diagnóstico); os detalhes que a pessoa mandou depois se juntam com "Também:" (sql/146, DEC-307; até 600 letras).';

-- ============================================================ 2) gravar (cópia do sql/067; sql/146: p_equipe e o motivo juntado)

DROP FUNCTION IF EXISTS rx_chamado_registrar(text, bigint, bigint, boolean, text, text, text, boolean);

-- Workflow 10 (depois do aviso à equipe) e sql/128 (o arquivo): grava ou atualiza o chamado aberto da conversa. Nunca dá
-- erro (o atendimento do paciente não depende disso). Devolve true quando gravou.
CREATE OR REPLACE FUNCTION rx_chamado_registrar(p_cliente text, p_conversa bigint, p_conta bigint, p_urgente boolean,
  p_nome text, p_telefone text, p_motivo text, p_aviso boolean, p_equipe boolean DEFAULT false) RETURNS boolean
LANGUAGE plpgsql AS $$
DECLARE v_id bigint; v_cli text := btrim(COALESCE(p_cliente, '')); v_mot text := left(btrim(COALESCE(p_motivo, '')), 300);
BEGIN
  IF v_cli = '' OR NOT EXISTS (SELECT 1 FROM cadastro WHERE cliente_id = v_cli) THEN RETURN false; END IF;
  -- sql/146: um pedido por vez na mesma conversa
  IF p_conversa IS NOT NULL THEN PERFORM pg_advisory_xact_lock(hashtext(v_cli || ':' || p_conversa::text)); END IF;
  -- sql/146: o chamado aberto é o das últimas 48 horas pela última atualização (antes, pela criação), o mesmo do painel
  SELECT id INTO v_id FROM atendimento_chamados
   WHERE cliente_id = v_cli AND resolvido_em IS NULL AND p_conversa IS NOT NULL AND conversa_id = p_conversa
     AND atualizado_em > now() - interval '48 hours' ORDER BY id DESC LIMIT 1;
  IF v_id IS NOT NULL THEN
    UPDATE atendimento_chamados SET urgente = urgente OR COALESCE(p_urgente, false),
           -- sql/146: o motivo novo se junta ao que já estava (antes, trocava)
           motivo = CASE WHEN v_mot = '' OR strpos(lower(motivo), lower(v_mot)) > 0 THEN motivo
                         WHEN motivo = '' THEN v_mot
                         -- a urgência num chamado que não era urgente vem na frente
                         WHEN COALESCE(p_urgente, false) AND NOT urgente THEN left(v_mot || ' Também: ' || motivo, 600)
                         ELSE left(motivo || ' Também: ' || v_mot, 600) END,
           nome_paciente = COALESCE(NULLIF(left(btrim(COALESCE(p_nome, '')), 120), ''), nome_paciente),
           aviso_enviado = COALESCE(p_aviso, true), atualizado_em = now(), avisado_em = now(),
           -- sql/146: a equipe recebeu o aviso da acionar_equipe por este chamado
           equipe_avisada = equipe_avisada OR (COALESCE(p_equipe, false) AND COALESCE(p_aviso, true))
     WHERE id = v_id;
  ELSE
    INSERT INTO atendimento_chamados (cliente_id, conversa_id, conta_id, urgente, nome_paciente, telefone, motivo, aviso_enviado,
                                      equipe_avisada, avisado_em)
    VALUES (v_cli, p_conversa, COALESCE(p_conta, 1), COALESCE(p_urgente, false), left(btrim(COALESCE(p_nome, '')), 120),
            left(regexp_replace(COALESCE(p_telefone, ''), '\D', '', 'g'), 20), v_mot, COALESCE(p_aviso, true),
            COALESCE(p_equipe, false) AND COALESCE(p_aviso, true), now());
  END IF;
  RETURN true;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_chamado_registrar: %', SQLERRM;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_chamado_registrar(text, bigint, bigint, boolean, text, text, text, boolean, boolean) IS 'Workflow 10 e sql/128: grava ou atualiza o chamado aberto da conversa ("Precisam de você", sql/067); o motivo novo se junta ao antigo e p_equipe marca equipe_avisada (sql/146, DEC-307). Nunca dá erro.';

-- ============================================================ 3) juntar o detalhe novo ao mesmo chamado

-- Workflow 10 (nó "Juntar ao chamado aberto", antes do aviso da acionar_equipe): a conversa já tem um chamado aberto em
-- que a equipe foi avisada, avisado ou atualizado nas últimas 12 horas (a conversa de agora, DEC-307)? Junta o motivo
-- novo, atualiza a hora e devolve {juntou: true}; o 10 não manda outro aviso. A urgência nunca é juntada (a equipe
-- precisa do aviso, sempre). Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_chamado_juntar(p_cliente text, p_conversa bigint, p_urgente boolean, p_motivo text,
  p_teste boolean) RETURNS json LANGUAGE plpgsql AS $$
DECLARE v_cli text := btrim(COALESCE(p_cliente, '')); v_mot text := left(btrim(COALESCE(p_motivo, '')), 300);
        v_id bigint;
BEGIN
  IF v_cli = '' OR p_conversa IS NULL OR COALESCE(p_teste, false) OR COALESCE(p_urgente, false) THEN
    RETURN json_build_object('juntou', false);
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext(v_cli || ':' || p_conversa::text));
  SELECT id INTO v_id FROM atendimento_chamados
   WHERE cliente_id = v_cli AND conversa_id = p_conversa AND resolvido_em IS NULL AND equipe_avisada
     AND atualizado_em > now() - interval '12 hours' ORDER BY id DESC LIMIT 1 FOR UPDATE;
  IF v_id IS NULL THEN RETURN json_build_object('juntou', false); END IF;
  UPDATE atendimento_chamados
     SET motivo = CASE WHEN v_mot = '' OR strpos(lower(motivo), lower(v_mot)) > 0 THEN motivo
                       WHEN motivo = '' THEN v_mot
                       ELSE left(motivo || ' Também: ' || v_mot, 600) END,
         atualizado_em = now()
   WHERE id = v_id;
  RETURN json_build_object('juntou', true, 'chamado', v_id);
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_chamado_juntar: %', SQLERRM;
  RETURN json_build_object('juntou', false);
END $$;
COMMENT ON FUNCTION rx_chamado_juntar(text, bigint, boolean, text, boolean) IS 'Workflow 10 (sql/146, DEC-307): o detalhe novo da conversa vai para o chamado aberto em que a equipe já foi avisada, sem outro aviso, se ele foi avisado ou atualizado nas últimas 12 horas; devolve {juntou}. A urgência nunca é juntada. Nunca dá erro.';

-- ============================================================ 4) o painel (cópia do sql/074; sql/146: 48 horas pela última atualização e volta_em pelo avisado_em)

-- Workflow 24 (agenda_chamados): os chamados abertos das últimas 48 horas, do mais urgente e mais antigo para o mais novo.
CREATE OR REPLACE FUNCTION rx_chamados_painel(p_cliente text) RETURNS json LANGUAGE sql STABLE AS $$
  SELECT COALESCE(json_agg(json_build_object('id', h.id, 'urgente', h.urgente, 'nome_paciente', h.nome_paciente, 'telefone', h.telefone,
           'motivo', h.motivo, 'aviso_enviado', h.aviso_enviado, 'criado_em', h.criado_em, 'atualizado_em', h.atualizado_em,
           -- sql/074: a hora em que a assistente volta a responder (vazio = ela não parou); sql/146: conta do último
           -- acionamento (avisado_em), não do detalhe juntado
           'volta_em', CASE WHEN NOT h.aviso_enviado THEN NULL
                            WHEN h.pausa IS NOT NULL THEN COALESCE(h.avisado_em, h.atualizado_em) + make_interval(mins => h.pausa)
                            WHEN h.urgente THEN COALESCE(h.avisado_em, h.atualizado_em) + interval '2 hours' END)
           ORDER BY h.urgente DESC, h.criado_em), '[]'::json)
    FROM (SELECT a.*, rx_pausa_minutos((SELECT c.pausa_humano_horas FROM cadastro c WHERE c.cliente_id = a.cliente_id LIMIT 1)) AS pausa
            FROM atendimento_chamados a WHERE a.cliente_id = btrim(COALESCE(p_cliente, '')) AND a.resolvido_em IS NULL
            -- sql/146: 48 horas pela última atualização (o detalhe juntado não some de Hoje antes do tempo)
            AND a.atualizado_em > now() - interval '48 hours' ORDER BY a.urgente DESC, a.criado_em LIMIT 20) h;
$$;
