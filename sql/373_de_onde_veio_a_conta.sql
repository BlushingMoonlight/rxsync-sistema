-- 373 - De onde veio quem criou a conta, na ficha do lead (DEC-618).
-- O que é: a fonte do lead (ChatGPT, Google...) vinha da rx_leads_fontes, que só lê o cadastro enquanto ele é "Lead sem aceite".
--   Criada a conta, a linha saía dela, e a ficha ficava sem "De onde veio", com a origem guardada no cadastro (utm_source).
--   rx_crm_item (cópia do sql/285, a versão em vigor): sem outra fonte, lê a do cadastro da própria conta, com as mesmas palavras
--   da rx_lead_origem_utm (sql/229). É lida na hora: vale também para as contas de antes, e nada é gravado.
-- Quem usa: a Central (Leads e Clientes). A Maria não recebe este campo por aqui.
-- Pode rodar de novo: sim. Apaga dado: não. Manda mensagem: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_crm_item(p jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('lead', p #> '{l,codigo}', 'versao', p #> '{l,versao}', 'cliente_id', p #> '{l,cliente_id}', 'nome', p->'nome', 'clinica', p->'clinica', 'telefone', p->'telefone', 'email', p->'email',
    'origem', p #> '{l,origem}', 'origem_detalhe', COALESCE(p #>> '{l,origem_detalhe}', p->>'origem_texto',
      -- sql/373 (DEC-618): a conta criada, pela origem do cadastro dela
      CASE WHEN btrim(concat(p #>> '{c,utm_source}', p #>> '{c,utm_medium}', p #>> '{c,utm_campaign}')) <> ''
           THEN rx_lead_origem_utm(NULL, p #>> '{c,utm_source}', p #>> '{c,utm_medium}', p #>> '{c,utm_campaign}') END), 'etapa_codigo', p->'etapa_codigo', 'motivo_codigo', p->'motivo_codigo',
    'perdido_em', p->'perdido_em', 'temperatura', p->'temperatura', 'dono', p #> '{l,dono}', 'acao_id', p #> '{l,acao_id}', 'acao', p #> '{l,acao}', 'acao_nota', p #> '{l,acao_nota}',
    'acao_em', p #> '{l,acao_em}', 'acao_vencida', COALESCE((p #>> '{l,acao_em}')::date < rx_central_hoje(), false), 'acao_parada_por', p #> '{l,acao_parada_por}',
    'tentativa', p #> '{l,tentativa}', 'tentativas_max', p #> '{l,tentativas_max}', 'teste_fim', p->'teste_fim', 'valor', p->'valor',
    'quadro', p->'quadro', 'coluna', p->'coluna', 'selos', p->'selos', 'precisa_jean', p->'precisa_jean')   -- sql/285
    || (SELECT jsonb_build_object('junto_de', max(o.codigo), 'junto_de_nome', max(COALESCE(o.nome, (SELECT COALESCE(q.nome, q.clinica) FROM rx_crm_pessoas(o.id) q))))
          FROM crm_leads o WHERE o.id = (p #>> '{l,junto_de}')::bigint);
$$;

SELECT rx_leitura_liberar();
