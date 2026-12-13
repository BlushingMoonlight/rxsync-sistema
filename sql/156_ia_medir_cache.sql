SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

-- =====================================================================================================================
-- sql/156 · A medição do cache de prompt da OpenAI na IA da Central (workflow 06) e no mini teste do site (workflow 40)
-- (DEC-309; ADR 0017 do saas-standards, item 10).
-- O que é: só medição. O texto que o modelo recebe (as mensagens e as ferramentas) não muda; nada aqui muda o pedido à
-- OpenAI nem a resposta.
--   1) central_ia_pedidos ganha tokens_cache e tokens_cache_escrita: o consumo somado das rodadas de uma pergunta, lido de
--      usage.prompt_tokens_details.cached_tokens e .cache_write_tokens (o 06 já manda o usage inteiro ao banco);
--   2) rx_central_ia_passo() (refeita; a do sql/061) soma os dois números junto do tokens_entrada e do tokens_saida;
--   3) rx_central_ia_fim() (refeita; a do sql/061) grava os dois no central_registro.detalhe da pergunta
--      ("assistente_pergunta"), ao lado do tokens_entrada e do tokens_saida. O que volta à Central não muda;
--   4) mini_teste ganha tokens_entrada, tokens_cache e tokens_cache_escrita: o consumo somado das respostas do teste, que o
--      40 grava no "Salvar conversa". Só números; a linha continua sendo apagada em 90 dias, como hoje.
-- Nenhum dado pessoal: só contagens de tokens.
-- Quem usa: o workflow 06 (pela rx_central_ia_passo) e o 40 (no "Salvar conversa").
-- Pode rodar de novo: sim (ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE; nenhuma linha é criada aqui).
-- =====================================================================================================================

-- ============================================================ 1) as colunas novas

ALTER TABLE central_ia_pedidos ADD COLUMN IF NOT EXISTS tokens_cache int NOT NULL DEFAULT 0;
ALTER TABLE central_ia_pedidos ADD COLUMN IF NOT EXISTS tokens_cache_escrita int NOT NULL DEFAULT 0;
COMMENT ON COLUMN central_ia_pedidos.tokens_cache IS 'Tokens de entrada lidos do cache da OpenAI, somados nas rodadas (usage.prompt_tokens_details.cached_tokens; sql/156, DEC-309).';
COMMENT ON COLUMN central_ia_pedidos.tokens_cache_escrita IS 'Tokens de entrada gravados no cache da OpenAI, somados nas rodadas (usage.prompt_tokens_details.cache_write_tokens; sql/156, DEC-309).';

ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS tokens_entrada int NOT NULL DEFAULT 0;
ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS tokens_cache int NOT NULL DEFAULT 0;
ALTER TABLE mini_teste ADD COLUMN IF NOT EXISTS tokens_cache_escrita int NOT NULL DEFAULT 0;
COMMENT ON COLUMN mini_teste.tokens_entrada IS 'Tokens de entrada das respostas da IA neste teste, somados (usage.prompt_tokens; sql/156, DEC-309).';
COMMENT ON COLUMN mini_teste.tokens_cache IS 'Desses, os lidos do cache da OpenAI (usage.prompt_tokens_details.cached_tokens; sql/156, DEC-309).';
COMMENT ON COLUMN mini_teste.tokens_cache_escrita IS 'Desses, os gravados no cache da OpenAI (usage.prompt_tokens_details.cache_write_tokens; sql/156, DEC-309).';

-- ============================================================ 2) o fim de uma pergunta da Central

-- rx_central_ia_fim copiada do sql/061. Mudança (sql/156, DEC-309): o detalhe do registro ganha tokens_cache e
-- tokens_cache_escrita. O que volta à Central é o mesmo de antes.
CREATE OR REPLACE FUNCTION rx_central_ia_fim(p central_ia_pedidos, p_ok boolean, p_texto text, p_tipo_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  UPDATE central_registro SET detalhe = detalhe || jsonb_build_object('tokens_entrada', p.tokens_entrada, 'tokens_saida', p.tokens_saida,
      'tokens_cache', p.tokens_cache, 'tokens_cache_escrita', p.tokens_cache_escrita,
      'rodadas', p.rodada, 'propostas', cardinality(p.propostas), 'situacao', CASE WHEN p_ok THEN 'respondida' ELSE 'falhou' END)
      || CASE WHEN p_ok THEN '{}'::jsonb ELSE jsonb_build_object('erro_tipo', left(COALESCE(p_tipo_erro, ''), 60)) END
   WHERE id = p.registro_id;
  DELETE FROM central_ia_pedidos WHERE id = p.id;
  IF NOT p_ok THEN
    RETURN jsonb_build_object('fim', true, 'ok', false, 'erro_tipo', left(COALESCE(p_tipo_erro, 'desconhecido'), 60),
      'mensagem', 'O assistente não respondeu agora. Tente de novo em instantes.');
  END IF;
  RETURN jsonb_build_object('fim', true, 'ok', true, 'texto', left(rx_central_ia_mascarar(COALESCE(p_texto, '')), 4000),
    'tokens_entrada', p.tokens_entrada, 'tokens_saida', p.tokens_saida,
    'propostas', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', x.id, 'acao', x.acao, 'resumo', x.resumo, 'nivel', x.nivel, 'antes', x.antes,
                     'depois', x.depois, 'nome_nivel3', x.nome_nivel3, 'vence_em', x.vence_em) ORDER BY x.id), '[]')
                    FROM central_ia_propostas x WHERE x.id = ANY (p.propostas)));
END $$;
COMMENT ON FUNCTION rx_central_ia_fim(central_ia_pedidos, boolean, text, text) IS 'Fim de uma pergunta da IA da Central (workflow 06): soma o consumo no registro, sem a resposta, apaga o pedido e devolve o que vai à página (sql/061; o consumo do cache no sql/156, DEC-309).';

-- ============================================================ 3) uma rodada da IA da Central

-- rx_central_ia_passo copiada do sql/061. Mudança (sql/156, DEC-309): soma também o cached_tokens e o cache_write_tokens
-- do usage. As mensagens, as ferramentas e o próximo pedido (rx_central_ia_pegar) não mudam.
CREATE OR REPLACE FUNCTION rx_central_ia_passo(p_id bigint, p_resposta jsonb, p_erro text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE p central_ia_pedidos; m jsonb := p_resposta -> 'message'; t jsonb; v_args jsonb; v_res jsonb; v_txt text; n int := 0;
BEGIN
  SELECT * INTO p FROM central_ia_pedidos WHERE id = p_id FOR UPDATE;
  IF p.id IS NULL OR p.criado_em < now() - interval '10 minutes' THEN
    RETURN jsonb_build_object('fim', true, 'ok', false, 'vencido', true, 'mensagem', 'A pergunta venceu. Tente de novo.');
  END IF;
  UPDATE central_ia_pedidos SET tokens_entrada = tokens_entrada + COALESCE((p_resposta #>> '{usage,prompt_tokens}')::int, 0),
         tokens_saida = tokens_saida + COALESCE((p_resposta #>> '{usage,completion_tokens}')::int, 0),
         tokens_cache = tokens_cache + COALESCE((p_resposta #>> '{usage,prompt_tokens_details,cached_tokens}')::int, 0),
         tokens_cache_escrita = tokens_cache_escrita + COALESCE((p_resposta #>> '{usage,prompt_tokens_details,cache_write_tokens}')::int, 0)
   WHERE id = p.id RETURNING * INTO p;
  IF COALESCE(p_erro, '') <> '' OR jsonb_typeof(m) <> 'object' THEN
    RETURN rx_central_ia_fim(p, false, NULL, COALESCE(NULLIF(p_erro, ''), 'openai sem resposta'));
  END IF;
  IF jsonb_typeof(m->'tool_calls') = 'array' AND jsonb_array_length(m->'tool_calls') > 0 AND p.rodada < 4 THEN
    p.mensagens := p.mensagens || jsonb_build_array(jsonb_build_object('role', 'assistant', 'content', COALESCE(m->>'content', ''), 'tool_calls',
      (SELECT jsonb_agg(x) FROM (SELECT x FROM jsonb_array_elements(m->'tool_calls') x LIMIT 6) s)));
    FOR t IN SELECT x FROM jsonb_array_elements(m->'tool_calls') x LIMIT 6 LOOP
      n := n + 1;
      BEGIN v_args := (t #>> '{function,arguments}')::jsonb; EXCEPTION WHEN others THEN v_args := '{}'; END;
      IF jsonb_typeof(v_args) <> 'object' THEN v_args := '{}'; END IF;
      v_res := CASE t #>> '{function,name}'
        WHEN 'ler' THEN rx_central_ia_ler(p.sessao_id, v_args->>'tela', v_args - 'tela')
        WHEN 'propor' THEN rx_central_ia_propor(p.id, v_args->>'acao', CASE WHEN jsonb_typeof(v_args->'dados') = 'object' THEN v_args->'dados' ELSE '{}' END, v_args->>'resumo')
        ELSE jsonb_build_object('ok', false, 'mensagem', 'Ferramenta desconhecida.') END;
      v_txt := v_res::text;
      IF length(v_txt) > 12000 THEN v_txt := left(v_txt, 12000) || ' … (resultado cortado: peça uma tela mais específica)'; END IF;
      p.mensagens := p.mensagens || jsonb_build_array(jsonb_build_object('role', 'tool', 'tool_call_id', COALESCE(t->>'id', 'x' || n), 'content', v_txt));
    END LOOP;
    UPDATE central_ia_pedidos SET mensagens = p.mensagens, rodada = rodada + 1 WHERE id = p.id;
    RETURN jsonb_build_object('fim', false, 'pedido', rx_central_ia_pegar(p.id));
  END IF;
  IF btrim(COALESCE(m->>'content', '')) = '' THEN RETURN rx_central_ia_fim(p, false, NULL, 'openai resposta vazia'); END IF;
  RETURN rx_central_ia_fim(p, true, m->>'content', NULL);
END $$;
COMMENT ON FUNCTION rx_central_ia_passo(bigint, jsonb, text) IS 'Uma rodada da IA da Central (workflow 06): soma o consumo (com o do cache desde o sql/156, DEC-309), roda as ferramentas pedidas e devolve o próximo pedido, ou termina (sql/061).';
