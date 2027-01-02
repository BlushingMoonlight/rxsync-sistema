-- =====================================================================================================================
-- sql/376 · A reserva da IA é outro modelo do Claude; a OpenAI sai da conversa (DEC-606; decisão do Jean de 01/01/2027).
-- O que é:
--   1) rx_ia_escolher (cópia da do sql/282): responde sempre o Claude, com o modelo de sempre ("modelo") e o da reserva
--      ("outro"): o Sonnet 5.6 tem o 5.5 de reserva, e o 5.5 tem o 5.6. As chaves ia_nova e ia_nova_todas continuam
--      valendo (qual dos dois vem primeiro); as ia_claude_interna e ia_claude_todas deixam de ser lidas;
--   2) rx_ia_falha_avisar aceita também o assunto 'outro' (os dois modelos falharam), um aviso por dia;
--   3) a marca do estado_workflows ('ia', 'reserva') passa a dizer "o Claude parou": sem crédito ou com a chave recusada.
--      As funções rx_ia_reserva_* são as mesmas e guardam o nome. O 08 tenta o Claude a cada mensagem, também com a marca;
--      ela só serve para o aviso sair uma vez e para o 09 avisar a volta;
--   4) os textos: o aviso "Acabou o crédito do Claude" ao Jean e as descrições das chaves em Mais › Ajustes da Central.
-- Quem usa: os workflows 08 (Perguntar à IA) e 09 (Voltar à IA), e o 02 (o texto do aviso).
-- Funções copiadas (um SQL futuro que mexer nela parte desta versão): rx_ia_escolher (sql/282), rx_ia_falha_avisar (sql/168).
-- Com o 08 de antes no ar (o minuto entre o SQL e o workflow): ele lê "provedor" e "modelo" como hoje e segue respondendo.
-- Pode rodar de novo: sim (CREATE OR REPLACE e UPDATE). Apaga dado: não; as duas chaves sem uso ficam, só por SQL.
-- Revert: aplicar de novo, num SQL novo, as duas funções do sql/282 e do sql/168, com o 08 de antes.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- ============================================================ 1) quem responde
-- {"provedor": "claude", "modelo", "outro", "esforco", "reserva": false} e, com a ia_nova, "nova": true. Nunca dá erro.
CREATE OR REPLACE FUNCTION rx_ia_escolher(p_cliente text, p_origem text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_nova boolean := rx_ia_nova(p_cliente, p_origem);   -- sql/282 (DEC-492): o modelo novo, pela chave
BEGIN
  -- O Sonnet nas três (conversa com ferramentas); o esforço baixo na conversa com o paciente e com o dono, o médio na
  -- Central (várias consultas antes de responder).
  RETURN jsonb_build_object('provedor', 'claude',
    'modelo', CASE WHEN v_nova THEN 'claude-sonnet-5-6' ELSE 'claude-sonnet-5-5' END,
    'outro', CASE WHEN v_nova THEN 'claude-sonnet-5-5' ELSE 'claude-sonnet-5-6' END,
    'esforco', CASE WHEN p_origem = '06' THEN 'medium' ELSE 'low' END, 'reserva', false)
    || CASE WHEN v_nova THEN '{"nova": true}'::jsonb ELSE '{}'::jsonb END;
EXCEPTION WHEN others THEN
  RETURN '{"provedor": "claude", "modelo": "claude-sonnet-5-5", "outro": "claude-sonnet-5-6", "esforco": "low", "reserva": false}'::jsonb;
END $$;
COMMENT ON FUNCTION rx_ia_escolher(text, text) IS 'Quem responde a chamada da IA (sql/376, DEC-606): sempre o Claude. "modelo": o Sonnet 5.5 ou, quando a rx_ia_nova deixa (as chaves ia_nova e ia_nova_todas), o Sonnet 5.6; "outro": o outro dos dois, que responde só a mensagem em que o primeiro falhou. Quem usa: workflow 08 ("Escolher o modelo").';

-- ============================================================ 2) um aviso por dia
CREATE OR REPLACE FUNCTION rx_ia_falha_avisar(p_assunto text) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_ok boolean;
BEGIN
  IF p_assunto NOT IN ('erro', 'recusa', 'openai', 'outro') THEN RETURN false; END IF;   -- sql/376: 'outro'
  INSERT INTO avisos_internos_dia (assunto, dia) VALUES ('ia_' || p_assunto, rx_central_hoje()) ON CONFLICT DO NOTHING RETURNING true INTO v_ok;
  RETURN COALESCE(v_ok, false);
END $$;
COMMENT ON FUNCTION rx_ia_falha_avisar(text) IS 'Um aviso por dia de cada assunto da falha da IA (sql/168, sql/376): erro (o Claude falhou e o outro modelo respondeu), recusa e outro (os dois modelos falharam). O assunto openai é do 08 de antes da DEC-606. Quem usa: workflow 08.';

-- ============================================================ 3) a marca "o Claude parou"
COMMENT ON FUNCTION rx_ia_reserva_ligada() IS 'O Claude parou (sem crédito ou com a chave recusada)? (sql/168; desde o sql/376, DEC-606, não há mais outra empresa de reserva) Quem usa: workflow 09.';
COMMENT ON FUNCTION rx_ia_reserva_ligar(text) IS 'Marca que o Claude parou; true só na troca, para o aviso sair uma vez (sql/168, sql/376). O motivo: credito ou chave. Quem usa: workflow 08.';
COMMENT ON FUNCTION rx_ia_reserva_desligar() IS 'Tira a marca de que o Claude parou; true só na troca (sql/168, sql/376). Quem usa: workflow 09.';

-- ============================================================ 4) os textos
-- O texto do aviso ao Jean muda dentro da rx_aviso_tipos que estiver no ar (a do sql/298 ou uma mais nova), sem copiar a lista.
DO $$
DECLARE
  v_antes text := '''Acabou o crédito do Claude'', ''Acabou o crédito da API do Claude, e as clínicas estão na reserva. Ponha crédito na conta da Anthropic.''';
  v_novo  text := '''O Claude parou de responder'', ''O crédito do Claude acabou ou a chave não vale, e a assistente das clínicas parou. Ponha crédito no Console do Claude; se houver saldo, confira a chave.''';
  v_def   text := pg_get_functiondef('rx_aviso_tipos()'::regprocedure);
BEGIN
  IF position(v_novo IN v_def) > 0 THEN RETURN; END IF;   -- já mudou
  IF position(v_antes IN v_def) = 0 THEN RAISE EXCEPTION 'sql/376: o texto do aviso ia_reserva não é o esperado na rx_aviso_tipos'; END IF;
  EXECUTE replace(v_def, v_antes, v_novo);
END $$;
UPDATE central_config SET so_por_sql = true,
  descricao = 'Sem efeito desde a DEC-606: a IA responde sempre pelo Claude. Fica só para desfazer a mudança'
 WHERE chave IN ('ia_claude_interna', 'ia_claude_todas');
UPDATE central_config SET descricao = 'IA nova: a clínica de teste e a IA da Central usam primeiro o Claude Sonnet 5.6. Desligada, todas usam primeiro o Sonnet 5.5; vale na mensagem seguinte'
 WHERE chave = 'ia_nova';
