-- =====================================================================================================================
-- sql/245 · O arquivo que a assistente não leu, na segunda vez, e o aviso da falha em série da leitura (DEC-437).
-- O que é:
--   1) rx_arquivo_para_equipe (parte da do sql/128): a marca da conversa (24 horas) deixava em silêncio a pessoa e a equipe
--      no segundo arquivo ou áudio, mesmo com o "Precisa de você" já resolvido. Agora:
--        - sem chamado aberto, abre outro e a equipe é avisada;
--        - com o chamado aberto, a equipe não recebe aviso repetido;
--        - a pessoa recebe resposta de novo, menos nos arquivos em sequência (menos de 10 minutos da última resposta, com o
--          chamado aberto): uma resposta vale por todos;
--        - "aberto" passa a ser o das últimas 48 horas, o mesmo que o painel mostra (sql/146); um mais velho não aparece
--          para a equipe e não pode segurar o aviso;
--        - no erro do banco, a pessoa recebe a resposta (antes, silêncio).
--   2) rx_leitura_vigiar: conta as falhas seguidas da leitura (o áudio e o documento, cada um a sua conta, de todas as
--      clínicas juntas) e, na terceira, grava o aviso "leitura_falhou_seguidas" na Central (Pede ação), uma vez por dia e
--      por tipo. O acerto zera a conta.
-- Quem usa: o workflow 10 ("Arquivo para a equipe" e "Contar falhas da leitura").
-- Onde fica: estado_workflows ('10_arquivo', como antes; '10_leitura', com as chaves audio e documento) e
--   avisos_internos_dia (leitura_audio e leitura_documento). Só números: sem clínica, paciente nem texto.
-- Funções copiadas (um SQL futuro que mexer nela parte desta versão): rx_arquivo_para_equipe (sql/128).
-- Pode rodar de novo: sim. Apaga dado: não (só a marca vencida da conversa, como antes).
-- Revert: a rx_arquivo_para_equipe do sql/128, num SQL novo, e o revert do workflow 10.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) o arquivo para a equipe
CREATE OR REPLACE FUNCTION rx_arquivo_para_equipe(p_cliente text, p_conversa bigint, p_conta bigint, p_nome text,
  p_telefone text, p_teste boolean) RETURNS json LANGUAGE plpgsql AS $$
DECLARE
  v_cli text := btrim(COALESCE(p_cliente, '')); v_chave text; v_ultima timestamptz; v_aberto boolean;
  v_teste boolean := COALESCE(p_teste, false); v_responder boolean; v_chamado boolean := false;
BEGIN
  IF v_cli = '' OR p_conversa IS NULL THEN RETURN json_build_object('primeira', false, 'chamado', false); END IF;
  v_chave := v_cli || ':' || p_conversa::text;
  PERFORM pg_advisory_xact_lock(hashtext('10_arquivo:' || v_chave));   -- sql/245: um arquivo por vez na conversa
  DELETE FROM estado_workflows WHERE workflow = '10_arquivo' AND atualizado_em < now() - interval '24 hours';
  -- sql/245: a hora da última resposta a um arquivo nesta conversa (vazia = nenhuma em 24 horas).
  SELECT atualizado_em INTO v_ultima FROM estado_workflows WHERE workflow = '10_arquivo' AND chave = v_chave;
  -- A conversa já tem um "Precisa de você" aberto (um pedido de pessoa ou uma urgência): fica como está, com o motivo
  -- e a marca de urgência dele, e a equipe não recebe outro aviso. sql/245: o aberto é o das últimas 48 horas (sql/146).
  SELECT EXISTS (SELECT 1 FROM atendimento_chamados WHERE cliente_id = v_cli AND conversa_id = p_conversa
                   AND resolvido_em IS NULL AND atualizado_em > now() - interval '48 hours') INTO v_aberto;
  -- sql/245: responde, menos no arquivo em sequência (o chamado aberto, ou o teste, e a última resposta há menos de 10 min).
  v_responder := v_ultima IS NULL OR v_ultima <= now() - interval '10 minutes' OR NOT (v_aberto OR v_teste);
  IF v_responder THEN
    INSERT INTO estado_workflows (workflow, chave) VALUES ('10_arquivo', v_chave)
    ON CONFLICT (workflow, chave) DO UPDATE SET atualizado_em = now();
  END IF;
  IF NOT v_teste AND NOT v_aberto THEN
    v_chamado := rx_chamado_registrar(v_cli, p_conversa, p_conta, false, p_nome, p_telefone,
      'Mandou foto, PDF, áudio ou arquivo (um exame, talvez) para a equipe ver', true);
  END IF;
  RETURN json_build_object('primeira', v_responder, 'chamado', COALESCE(v_chamado, false));
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_arquivo_para_equipe: %', SQLERRM;
  RETURN json_build_object('primeira', true, 'chamado', false);   -- sql/245: na dúvida, a pessoa recebe a resposta
END $$;
COMMENT ON FUNCTION rx_arquivo_para_equipe(text, bigint, bigint, text, text, boolean) IS 'Workflow 10 (sql/128, DEC-272; sql/245, DEC-437): o arquivo ou o áudio que a assistente não leu; devolve {primeira, chamado}: primeira = a pessoa recebe a resposta (falso só no arquivo em sequência, a menos de 10 minutos da última resposta e com o chamado aberto), chamado = abriu agora o "Precisa de você" (o aviso à equipe). Nunca dá erro.';

-- ============================================================ 2) a falha em série da leitura
CREATE OR REPLACE FUNCTION rx_leitura_vigiar(p_tipo text, p_ok boolean) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  c_limite constant int := 3;   -- seguidas, sem nenhum acerto no meio (o motivo: DEC-437)
  v_n int; v_novo int;
BEGIN
  IF COALESCE(p_tipo, '') NOT IN ('audio', 'documento') THEN RETURN false; END IF;
  IF p_ok IS TRUE THEN
    DELETE FROM estado_workflows WHERE workflow = '10_leitura' AND chave = p_tipo;
    RETURN false;
  END IF;
  INSERT INTO estado_workflows AS e (workflow, chave, valor) VALUES ('10_leitura', p_tipo, '{"seguidas": 1}')
  ON CONFLICT (workflow, chave) DO UPDATE
    SET valor = jsonb_build_object('seguidas', COALESCE((e.valor->>'seguidas')::int, 0) + 1), atualizado_em = now()
  RETURNING (valor->>'seguidas')::int INTO v_n;
  IF v_n < c_limite THEN RETURN false; END IF;
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('leitura_' || p_tipo, rx_central_hoje())
  ON CONFLICT DO NOTHING RETURNING 1 INTO v_novo;
  IF v_novo IS NULL THEN RETURN false; END IF;   -- já avisou hoje
  PERFORM rx_central_aviso_gravar('alertas', 'leitura_falhou_seguidas', '',
    CASE p_tipo WHEN 'audio' THEN 'A transcrição dos áudios' ELSE 'A leitura de fotos e PDFs' END
    || ' dos pacientes falhou ' || v_n || ' vezes seguidas, sem nenhum acerto no meio. Os pacientes recebem uma resposta e as clínicas, '
    || 'o "Precisa de você", mas a assistente não sabe o que eles mandaram. Confira o crédito, a chave e o estado da OpenAI.', NULL);
  RETURN true;
EXCEPTION WHEN others THEN
  RAISE WARNING 'rx_leitura_vigiar: %', SQLERRM;
  RETURN false;
END $$;
COMMENT ON FUNCTION rx_leitura_vigiar(text, boolean) IS 'Workflow 10 (sql/245, DEC-437): conta as falhas seguidas da transcrição (audio) e da leitura de foto e PDF (documento), de todas as clínicas juntas; na terceira, grava o aviso leitura_falhou_seguidas na Central (Pede ação), uma vez por dia e por tipo. O acerto zera. Só números. Nunca dá erro.';
