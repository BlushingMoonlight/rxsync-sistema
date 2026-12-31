SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/285 · Leads e Clientes em quadro: em que coluna cada clínica está, o "Precisa de você" e a marca de versão (DEC-496).
-- O que é:
--   1) crm_leads: quadro e coluna (o último retrato), a coluna posta à mão, os fatos que faltavam (a Maria escreveu, a proposta foi) e
--      por que precisa do Jean; crm_marca: um número que muda na mesma transação de cada mudança; crm_passagem_antes: como estavam os
--      leads que passaram do Jean para a Maria neste arquivo;
--   2) rx_clinica_coluna, rx_clinica_selos e rx_crm_coluna: a única conta da coluna, usada pela rx_crm_pessoas. A relação, a etapa em
--      código, o valor, a previsão e a receita ficam como estavam; o retrato da Maria só soma quadro, coluna e precisa_jean;
--   3) rx_crm_receber: na carga, a pessoa nasce com a Maria, sem ação; aceita precisa_jean e mostrou, opcionais, e quatro fatos que
--      não são mensagem: resolvido, retorno_marcado, reuniao e interesse;
--   4) rx_central_crm: crm_quadro, crm_marca, crm_resolvi e o crm_mover com a coluna; as ações de antes continuam;
--   5) o Hoje e a lista e a ficha de Clientes com os campos novos;
--   6) quem estava com o Jean só pelo padrão da carga ("Decidir o próximo passo") passa à Maria, sem ação e sem data.
-- Nada aqui escreve a ninguém, marca retorno nem solta a prospecção: à Maria vai só o retrato, pela fila de sempre.
-- Depende do sql/276. Não mexe em nada do sql/284 (os Termos): um pode entrar antes ou depois do outro.
-- Quem usa: o 04 (a Central), o 42 (o que a Maria conta), o 44 (a rodada). Pode rodar de novo: sim. Apaga dado: não.
-- Para voltar a passagem do item 6: UPDATE crm_leads l SET dono = a.dono, acao_id = a.acao_id, acao = a.acao, acao_nota = a.acao_nota,
--   acao_em = a.acao_em FROM crm_passagem_antes a WHERE a.lead_id = l.id AND l.dono = 'maria' AND l.acao IS NULL; e, depois,
--   SELECT rx_crm_publicar(a.lead_id, true) FROM crm_passagem_antes a JOIN crm_leads l ON l.id = a.lead_id WHERE l.acao_id = a.acao_id;
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) as colunas e as tabelas
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS quadro text;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS coluna text;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS cartao text;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS coluna_mao text CHECK (coluna_mao IN ('chegou', 'contatado', 'conversa', 'proposta'));
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS coluna_mao_em timestamptz;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS escreveu_em timestamptz;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS proposta_fato_em timestamptz;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS jean_motivo text;
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS jean_por text CHECK (jean_por IN ('maria', 'jean'));
ALTER TABLE crm_leads ADD COLUMN IF NOT EXISTS jean_resolvido_em timestamptz;
COMMENT ON COLUMN crm_leads.quadro IS 'Em que quadro da Central aparece: leads ou clientes (dos 7 dias de teste em diante). O último retrato da rx_crm_pessoas (sql/285, DEC-496); não é a relação.';
COMMENT ON COLUMN crm_leads.coluna IS 'A coluna do quadro, em código. Leads: chegou, contatado, conversa, proposta, conta, perdido. Clientes: teste, implantacao, ativo, atraso, saiu (sql/285, DEC-496). Não é a etapa_codigo, que vale para a previsão.';
COMMENT ON COLUMN crm_leads.cartao IS 'O resumo (md5) do que o cartão mostra e não está na linha, só para saber se mudou (sql/285, DEC-496).';
COMMENT ON COLUMN crm_leads.coluna_mao IS 'A coluna para onde o Jean moveu o cartão: vale por cima dos fatos de antes dela (sql/285, DEC-496).';
COMMENT ON COLUMN crm_leads.coluna_mao_em IS 'Quando o Jean moveu: o fato de depois, mais adiante, anda o cartão de novo (sql/285, DEC-496).';
COMMENT ON COLUMN crm_leads.escreveu_em IS 'A última vez em que a Maria escreveu (sql/285, DEC-496).';
COMMENT ON COLUMN crm_leads.proposta_fato_em IS 'A última vez em que a Maria mandou o preço ou o link do teste, ou combinou um preço (sql/285, DEC-496). A proposta_em é a marcada pelo Jean, e só ela pesa na previsão.';
COMMENT ON COLUMN crm_leads.jean_motivo IS 'Por que precisa do Jean, em código (sql/285, DEC-496); vale com o dono jean.';
COMMENT ON COLUMN crm_leads.jean_por IS 'Quem pôs o dono jean: a maria, pelo que aconteceu, ou o jean, que pegou para si; o que ele pegou, só ele devolve (sql/285, DEC-496).';
COMMENT ON COLUMN crm_leads.jean_resolvido_em IS 'Quando o Jean tocou em "Resolvi" (sql/285, DEC-496).';

CREATE TABLE IF NOT EXISTS crm_marca (
  id    int PRIMARY KEY CHECK (id = 1),
  marca bigint NOT NULL                                  -- o número da transação da última mudança do CRM
);
INSERT INTO crm_marca VALUES (1, 0) ON CONFLICT DO NOTHING;
COMMENT ON TABLE crm_marca IS 'Uma linha: muda na mesma transação de cada mudança do CRM, para a tela aberta saber se precisa carregar de novo (sql/285, DEC-496). Compare só se é igual: o número pode voltar para trás. Grava: rx_crm_marcar.';

CREATE TABLE IF NOT EXISTS crm_passagem_antes (
  lead_id     bigint PRIMARY KEY REFERENCES crm_leads(id) ON DELETE CASCADE,
  dono        text NOT NULL,
  acao_id     bigint,
  acao        text,
  acao_nota   text,
  acao_em     date,
  passou_em   timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE crm_passagem_antes IS 'Como estavam os leads que o sql/285 passou do Jean para a Maria (DEC-496), para poder voltar; sai com o lead. Só códigos, a data e a nota fixa da carga.';

-- A marca, no fim da transação (o gatilho adiado): a linha dela fica presa só no instante de gravar, e nenhuma mudança se perde, porque o
-- número novo só aparece junto com a mudança. Uma sequência andaria antes, e a tela guardaria a marca nova com o quadro velho.
CREATE OR REPLACE FUNCTION rx_crm_marcar() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  UPDATE crm_marca SET marca = pg_current_xact_id()::text::bigint WHERE id = 1 AND marca <> pg_current_xact_id()::text::bigint;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_crm_marcar() IS 'Gatilho da crm_leads e da crm_atividades: grava na crm_marca o número da transação, uma vez por transação (sql/285, DEC-496).';
DROP TRIGGER IF EXISTS crm_leads_mudou ON crm_leads;
CREATE CONSTRAINT TRIGGER crm_leads_mudou AFTER UPDATE ON crm_leads DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (OLD.* IS DISTINCT FROM NEW.*) EXECUTE FUNCTION rx_crm_marcar();
DROP TRIGGER IF EXISTS crm_leads_entrou ON crm_leads;
CREATE CONSTRAINT TRIGGER crm_leads_entrou AFTER INSERT OR DELETE ON crm_leads DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION rx_crm_marcar();
DROP TRIGGER IF EXISTS crm_atividades_mudou ON crm_atividades;
CREATE CONSTRAINT TRIGGER crm_atividades_mudou AFTER INSERT OR DELETE ON crm_atividades DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION rx_crm_marcar();

CREATE OR REPLACE FUNCTION rx_crm_marca() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT to_char(rx_central_hoje(), 'YYYYMMDD') || '-' || marca FROM crm_marca WHERE id = 1;
$$;
COMMENT ON FUNCTION rx_crm_marca() IS 'A marca de versão do CRM, com o dia (os "há 3 dias" mudam à meia-noite sem ninguém gravar nada). sql/285, DEC-496.';

-- A sessão vale? Só olha: não renova o uso, não encerra (o rx_central_sessao faz as duas coisas).
CREATE OR REPLACE FUNCTION rx_central_sessao_ver(p_token text) RETURNS bigint LANGUAGE sql STABLE AS $$
  SELECT s.id FROM central_sessoes s WHERE COALESCE(p_token, '') ~ '^[0-9a-f]{64}$' AND s.token_hash = rx_central_sha(p_token)
     AND s.encerrada_em IS NULL AND now() <= s.expira_em AND now() <= s.ultimo_uso_em + interval '30 minutes';
$$;
COMMENT ON FUNCTION rx_central_sessao_ver(text) IS 'O número da sessão da Central se ela vale, sem contar como uso (sql/285, DEC-496): para o que a aba aberta pergunta sozinha. As regras são as da rx_central_sessao (sql/027).';

-- ============================================================ 2) a coluna, numa conta só
CREATE OR REPLACE FUNCTION rx_clinica_coluna(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN x.cod IS NULL OR NOT rx_clinica_nos_totais(c) OR x.situacao = 'Lead sem aceite' OR btrim(COALESCE(c.data_aceite, '')) = '' THEN NULL
    -- Terminou: só quem chegou a começar os 7 dias, a escolher o plano ou a pagar. A conta que nunca conectou é lead perdido.
    WHEN x.cod = 'perdido' THEN CASE WHEN x.comecou OR x.escolheu OR rx_clinica_ja_pagou(c) THEN 'saiu' END
    WHEN x.cliente AND (x.situacao = 'Suspenso' OR (x.situacao <> 'Congelado' AND rx_maria_data(c.inadimplencia_aviso) IS NOT NULL AND upper(btrim(COALESCE(c.pagamento_fora_asaas, ''))) <> 'SIM')) THEN 'atraso'
    WHEN x.cod = 'teste' THEN CASE WHEN x.comecou THEN 'teste' END
    WHEN x.cod = 'fechando' OR btrim(COALESCE(c.data_golive, '')) = '' THEN 'implantacao'
    ELSE 'ativo' END
    FROM (SELECT rx_clinica_etapa_codigo(c) AS cod, btrim(COALESCE(c.status, '')) AS situacao, rx_relacao(c) = 'cliente' AS cliente, rx_maria_data(c.trial_fim) IS NOT NULL AS comecou,
                 lower(btrim(COALESCE(c.modalidade, ''))) <> 'teste' OR btrim(COALESCE(c.trial_aviso, '')) ~ '^painel ' OR btrim(COALESCE(c.asaas_assinatura_id, '')) <> '' OR btrim(COALESCE(c.asaas_link, '')) <> '' AS escolheu) x;
$$;
COMMENT ON FUNCTION rx_clinica_coluna(cadastro) IS 'A coluna da clínica no quadro de Clientes: teste, implantacao, ativo, atraso ou saiu; nula para quem ainda é do quadro de Leads (a conta que não começou os 7 dias) e para a interna e a de teste (sql/285, DEC-496). Só pelos fatos: ninguém move à mão. Quem é cliente para a receita continua na rx_relacao.';

CREATE OR REPLACE FUNCTION rx_clinica_selos(c cadastro, p_coluna text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('codigo', s.codigo, 'em', s.em)) ORDER BY s.ordem) FILTER (WHERE s.vale), '[]') FROM (VALUES
    (1, 'suspensa', NULL::date, btrim(COALESCE(c.status, '')) = 'Suspenso'),
    (2, 'sai_em', rx_maria_data(c.cancelar_em), rx_maria_data(c.cancelar_em) IS NOT NULL),
    (3, 'congelada', rx_central_dia(c.congelado_ate), btrim(COALESCE(c.status, '')) = 'Congelado'),
    (4, 'pausada', NULL, rx_clinica_etapa_codigo(c) = 'pausada'),
    (5, 'teste_fim', rx_maria_data(c.trial_fim), p_coluna = 'teste' AND rx_maria_data(c.trial_fim) >= rx_central_hoje()),
    (6, 'teste_acabou', rx_maria_data(c.trial_fim), p_coluna = 'teste' AND rx_maria_data(c.trial_fim) < rx_central_hoje()),
    (7, 'falta_pagar', NULL, p_coluna = 'implantacao' AND COALESCE(rx_relacao(c), '') <> 'cliente'),
    (8, 'falta_conectar', NULL, p_coluna = 'implantacao' AND btrim(COALESCE(c.data_golive, '')) = '')) s(ordem, codigo, em, vale)
   WHERE p_coluna <> 'saiu';
$$;
COMMENT ON FUNCTION rx_clinica_selos(cadastro, text) IS 'Os selos do cartão em Clientes, em código e com a data; o texto é da tela (sql/285, DEC-496).';

-- A mão e o fato: sem a mão, vale o fato mais adiante. Com ela, vale a coluna da mão, e só o fato de depois dela, mais adiante, anda de novo.
CREATE OR REPLACE FUNCTION rx_crm_coluna(p_mao text, p_mao_em timestamptz, p_inicio text, p_escreveu timestamptz, p_conversou timestamptz, p_proposta timestamptz) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT o.cs[GREATEST(array_position(o.cs, COALESCE(p_mao, p_inicio)), CASE WHEN p_escreveu > d.em THEN 2 END, CASE WHEN p_conversou > d.em THEN 3 END, CASE WHEN p_proposta > d.em THEN 4 END)]
    FROM (SELECT ARRAY['chegou', 'contatado', 'conversa', 'proposta'] AS cs) o, (SELECT CASE WHEN p_mao IS NULL THEN '-infinity' ELSE COALESCE(p_mao_em, '-infinity') END::timestamptz AS em) d;
$$;
COMMENT ON FUNCTION rx_crm_coluna(text, timestamptz, text, timestamptz, timestamptz, timestamptz) IS 'A coluna de quem ainda não tem conta: a mão do Jean vale por cima do que aconteceu antes; o fato novo, mais adiante, anda; o fato nunca anda para trás (sql/285, DEC-496).';

-- Por que precisa do Jean, em código; vazio quando não precisa. O dono jean continua sendo o freio da iniciativa da Maria: isto é só o motivo.
CREATE OR REPLACE FUNCTION rx_crm_precisa(l crm_leads, p_quadro text, p_coluna text, p_pessoa_em timestamptz) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_coluna IN ('perdido', 'saiu') THEN NULL
    -- Quem pediu para a Maria não escrever e voltou pelo site: até o Jean resolver, e de novo se a pessoa voltar. No cliente, não é pendência.
    WHEN l.so_jean THEN CASE WHEN p_quadro = 'leads' AND NOT COALESCE(COALESCE(p_pessoa_em, '-infinity') <= l.jean_resolvido_em, false) THEN 'so_jean' END
    WHEN l.dono = 'jean' THEN COALESCE(l.jean_motivo, CASE WHEN l.jean_por = 'jean' THEN 'eu_quis' WHEN l.acao = 'voltar_a_falar' THEN 'retornos_acabaram' ELSE 'outro' END) END;
$$;
COMMENT ON FUNCTION rx_crm_precisa(crm_leads, text, text, timestamptz) IS 'O motivo do "Precisa de você", em código (sql/285, DEC-496): so_jean, eu_quis (o Jean pegou para si), retornos_acabaram, quer_fechar, os da escalada da Maria, ou outro. Quem usa: rx_crm_lista e rx_crm_retrato.';

-- (cópia do sql/276; os trechos marcados) O retorno ganhou colunas: a função e a lista saem e voltam no mesmo comando.
DROP FUNCTION IF EXISTS rx_crm_lista();
DROP FUNCTION IF EXISTS rx_crm_pessoas(bigint);
CREATE OR REPLACE FUNCTION rx_crm_pessoas(p_id bigint DEFAULT NULL)
 RETURNS TABLE (id bigint, l crm_leads, c cadastro, nome text, clinica text, telefone text, email text, origem_texto text, ultimo timestamptz, primeiro timestamptz,
                relacao text, etapa_codigo text, motivo_codigo text, perdido_em timestamptz, temperatura text, teste_fim date, conversou_em timestamptz,
                pessoa_em timestamptz, plano jsonb, valor numeric, apagar_em date, quadro text, coluna text, selos jsonb, valor_quadro numeric, escreveu_em timestamptz)
 LANGUAGE sql STABLE AS $$
  WITH s AS MATERIALIZED (SELECT * FROM rx_leads()),
  -- A que lead do site cada linha pertence, pelos códigos (uma vez só, sem comparar todos com todos).
  sl AS MATERIALIZED (SELECT DISTINCT ON (k.id) k.id, s.lead FROM (SELECT l.id, unnest(l.refs) AS r FROM crm_leads l WHERE p_id IS NULL OR l.id = p_id) k
                        JOIN (SELECT s.lead, s.ultimo, unnest(s.refs) AS r FROM s) s ON s.r = k.r ORDER BY k.id, s.ultimo DESC),
  -- (sql/276) O nome e o contato, só das fontes desta linha: as do mesmo e-mail com outro número são de outra pessoa.
  o AS MATERIALIZED (SELECT l.id, max(f.criado_em) AS ultimo, min(f.criado_em) AS primeiro, (array_agg(f.nome ORDER BY f.criado_em DESC) FILTER (WHERE f.nome IS NOT NULL))[1] AS nome,
                            (array_agg(f.clinica ORDER BY f.criado_em DESC) FILTER (WHERE f.clinica IS NOT NULL))[1] AS clinica, (array_agg(f.telefone ORDER BY f.criado_em DESC) FILTER (WHERE f.telefone IS NOT NULL))[1] AS telefone,
                            (array_agg(f.email ORDER BY f.criado_em DESC) FILTER (WHERE f.email IS NOT NULL))[1] AS email, (array_agg(f.origem ORDER BY f.criado_em DESC) FILTER (WHERE f.origem IS NOT NULL))[1] AS origem
                       FROM crm_leads l JOIN rx_leads_fontes() f ON rx_lead_fref(f.fonte, f.ref) = ANY (l.refs) WHERE p_id IS NULL OR l.id = p_id GROUP BY l.id),
  x AS MATERIALIZED (   -- sql/285: cada conta uma vez só
    SELECT l, q.c, (q.c).cliente_id IS NOT NULL AS conta, CASE WHEN (q.c).cliente_id IS NOT NULL THEN rx_clinica_etapa_codigo(q.c) END AS cod,
           CASE WHEN (q.c).cliente_id IS NOT NULL THEN rx_clinica_coluna(q.c) END AS da_conta, GREATEST(l.escreveu_em, m.escreveu) AS escreveu,   -- sql/285
           o.nome AS s_nome, o.clinica AS s_clinica, o.telefone AS s_telefone, o.email AS s_email, o.origem AS s_origem, o.primeiro AS s_primeiro,
           CASE WHEN s.estado = 'encerrado' THEN s.marca_em END AS s_perda, CASE s.motivo WHEN 'sem_retorno' THEN 'sem_resposta' ELSE s.motivo END AS s_motivo,
           GREATEST(l.pessoa_em, o.ultimo, rx_lead_quando((q.c).data_aceite), m.resp) AS novo,
           GREATEST(l.conversou_em, m.resp, CASE WHEN k.id IS NOT NULL THEN s.marca_em END) AS conversou, m.link,
           -- Quando a conta terminou: o que vier depois disso é novo.
           COALESCE((rx_central_dia((q.c).cancelar_em) + 1)::timestamp AT TIME ZONE 'America/Sao_Paulo', (rx_central_dia((q.c).trial_fim) + 16)::timestamp AT TIME ZONE 'America/Sao_Paulo', l.criado_em) AS fim_conta,
           (SELECT d.plano_interesse FROM pedidos_demonstracao d WHERE 'p-' || d.id = ANY (l.refs) ORDER BY d.criado_em DESC LIMIT 1) AS interesse
      FROM crm_leads l
      LEFT JOIN sl ON sl.id = l.id LEFT JOIN s ON s.lead = sl.lead LEFT JOIN o ON o.id = l.id
      LEFT JOIN LATERAL (SELECT d AS c FROM cadastro d WHERE d.cliente_id = COALESCE(l.cliente_id, (SELECT o.cliente_id FROM crm_leads o WHERE o.id = l.junto_de)) ORDER BY d.row_number LIMIT 1) q ON true
      -- A conversa contada pelo lead.atualizado (o 48, até a Maria passar a usar o crm.atividade) e a marca "Já respondi" do Jean.
      LEFT JOIN LATERAL (SELECT max(e.ocorrido_em) FILTER (WHERE e.situacao IN ('respondeu', 'pediu_link', 'virou_teste')) AS resp, bool_or(e.situacao = 'pediu_link') AS link,
                                max(e.ocorrido_em) FILTER (WHERE e.situacao = 'conversa_abriu') AS escreveu
                           FROM maria_lead_eventos e WHERE e.ref_externa = ANY (SELECT substr(r, 3) FROM unnest(l.refs) r)) m ON true
      LEFT JOIN leads_marcas k ON k.id = s.marca_id AND k.estado = 'conversa' AND k.por IS DISTINCT FROM 'maria'
     WHERE p_id IS NULL OR l.id = p_id
  ), y AS (
    SELECT x.*, CASE WHEN x.conta THEN COALESCE(rx_relacao(x.c), 'lead') ELSE 'lead' END AS relacao, p.em AS perda_em, p.motivo AS perda_motivo,
           x.conta AND x.cod = 'perdido' AND NOT COALESCE(GREATEST(x.novo, (x.l).reaberto_em) > x.fim_conta, false) AS conta_perdida
      FROM x
      -- O encerrado mais novo (o do CRM ou a marca de antes), só se nada novo da pessoa veio depois.
      LEFT JOIN LATERAL (SELECT v.em, v.motivo FROM (VALUES ((x.l).perdido_em, (x.l).motivo),
                             (x.s_perda, x.s_motivo)) v(em, motivo)
                          WHERE v.em IS NOT NULL AND v.em >= COALESCE(GREATEST(x.novo, (x.l).reaberto_em), '-infinity') ORDER BY v.em DESC LIMIT 1) p ON true
  ), z AS MATERIALIZED (
    SELECT y.*, CASE WHEN y.relacao = 'cliente' THEN y.cod
                     WHEN y.perda_em IS NOT NULL OR y.conta_perdida THEN 'perdido'
                     WHEN (y.conta AND y.cod = 'fechando') OR (y.l).proposta_em IS NOT NULL THEN 'fechando'
                     WHEN y.conta AND y.cod = 'teste' THEN 'teste'
                     WHEN y.conversou IS NOT NULL THEN 'conversa'
                     WHEN (y.l).veio_sozinha THEN 'chegou' ELSE 'procurado' END AS etapa,
           rx_crm_plano(y.l, y.c, y.interesse) AS plano
      FROM y
  )
  SELECT (z.l).id, z.l, z.c, COALESCE(z.s_nome, CASE WHEN (z.l).junto_de IS NULL THEN NULLIF(btrim((z.c).representante_nome), '') END, (z.l).nome),
         COALESCE(CASE WHEN z.conta THEN NULLIF(rx_central_nome(z.c), (z.c).cliente_id) END, z.s_clinica, (z.l).clinica),
         COALESCE(z.s_telefone, CASE WHEN (z.l).junto_de IS NULL THEN NULLIF(btrim((z.c).telefone), '') END, (z.l).telefone), COALESCE(z.s_email, CASE WHEN (z.l).junto_de IS NULL THEN NULLIF(lower(btrim((z.c).email)), '') END),
         z.s_origem, GREATEST(z.novo, (z.l).contato_em), LEAST(z.s_primeiro, (z.l).primeiro_em), z.relacao, z.etapa,
         CASE WHEN z.etapa = 'perdido' THEN COALESCE(z.perda_motivo, CASE WHEN lower(btrim(COALESCE((z.c).modalidade, ''))) = 'teste' THEN 'teste_encerrado' ELSE 'cancelou' END) END,
         CASE WHEN z.etapa = 'perdido' THEN COALESCE(z.perda_em, z.fim_conta) END,
         CASE WHEN z.etapa = 'perdido' THEN 'frio' WHEN (z.l).veio_sozinha OR z.etapa IN ('teste', 'fechando') OR z.relacao = 'cliente' OR (z.l).pediu_preco OR COALESCE(z.link, false) THEN 'quente'
              WHEN z.conversou IS NOT NULL THEN 'morno' ELSE 'frio' END,
         CASE WHEN z.relacao = 'lead' AND lower(btrim(COALESCE((z.c).modalidade, ''))) = 'teste' THEN rx_central_dia((z.c).trial_fim) END,
         z.conversou, z.novo, z.plano,
         CASE WHEN z.relacao = 'cliente' THEN NULL WHEN z.etapa = 'perdido' OR (z.l).junto_de IS NOT NULL THEN 0 ELSE (z.plano->>'valor')::numeric END,
         CASE WHEN (z.l).da_maria AND NOT z.conta AND cardinality((z.l).refs) = 0 THEN (((z.l).contato_em + interval '6 months') AT TIME ZONE 'America/Sao_Paulo')::date END,
         -- sql/285 (DEC-496): o quadro, a coluna, os selos e quanto o cartão soma. À parte da relação e da etapa: nada acima muda.
         CASE WHEN z.da_conta IS NOT NULL THEN 'clientes' ELSE 'leads' END,
         CASE WHEN z.da_conta IS NOT NULL THEN z.da_conta WHEN z.etapa = 'perdido' THEN 'perdido' WHEN z.conta AND z.cod IN ('teste', 'fechando') THEN 'conta'
              ELSE rx_crm_coluna((z.l).coluna_mao, (z.l).coluna_mao_em, CASE WHEN (z.l).origem = 'escreveu_primeiro' THEN 'conversa' WHEN (z.l).veio_sozinha THEN 'chegou' ELSE 'contatado' END,
                                 z.escreveu, z.conversou, GREATEST((z.l).proposta_em, (z.l).proposta_fato_em)) END,
         CASE WHEN z.da_conta IS NULL THEN '[]' ELSE rx_clinica_selos(z.c, z.da_conta) || CASE WHEN z.da_conta = 'saiu' AND z.etapa <> 'perdido' THEN '[{"codigo": "voltou"}]' ELSE '[]' END::jsonb END::jsonb,
         CASE WHEN (z.l).junto_de IS NOT NULL OR z.da_conta = 'saiu' THEN 0 WHEN z.relacao = 'cliente' THEN rx_receita_da_clinica(z.c) WHEN z.etapa = 'perdido' THEN 0 ELSE (z.plano->>'valor')::numeric END,
         z.escreveu
    FROM z
$$;
COMMENT ON FUNCTION rx_crm_pessoas(bigint) IS 'Cada pessoa do CRM com o que vale agora: a relação, a etapa em código (perdido, fechando, teste, conversa, chegou ou procurado; do cliente, a da rx_clinica_etapa_codigo), a temperatura, o plano provável e o valor (sql/273, DEC-485; o contato só das fontes da própria linha, sql/276, DEC-487); e, à parte, o quadro, a coluna, os selos e quanto o cartão soma (sql/285, DEC-496). A única conta da etapa e da coluna: a Central, a Maria e a previsão leem daqui.';

-- (cópia do sql/273; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_crm_publicar(p_id bigint, p_mudou boolean DEFAULT false) RETURNS void LANGUAGE plpgsql AS $$
DECLARE p record; v_fim text; e text; v_novo boolean; v_cartao text;
BEGIN
  FOR p IN SELECT * FROM rx_crm_pessoas(p_id) LOOP
    v_novo := (p.l).etapa_codigo IS NULL;
    -- sql/285 (DEC-496): o que o cartão mostra e a linha não guarda (o nome da clínica, o valor, os selos), só para saber se mudou.
    v_cartao := md5(concat_ws('|', p.nome, p.clinica, p.valor_quadro, p.selos));
    IF NOT v_novo AND NOT p_mudou AND ((p.l).relacao, (p.l).etapa_codigo, (p.l).motivo_codigo, (p.l).temperatura, (p.l).teste_fim)
         IS NOT DISTINCT FROM (p.relacao, p.etapa_codigo, p.motivo_codigo, p.temperatura, p.teste_fim)
       AND ((p.l).conversou_em, (p.l).pessoa_em) IS NOT DISTINCT FROM (p.conversou_em, p.pessoa_em)
       AND ((p.l).quadro, (p.l).coluna, (p.l).cartao) IS NOT DISTINCT FROM (p.quadro, p.coluna, v_cartao) THEN CONTINUE; END IF;
    -- A taxa real: por onde a pessoa passou aberta, contada uma vez quando ganha ou perde; reabrir desfaz.
    v_fim := CASE WHEN p.relacao = 'cliente' THEN 'ganhou' WHEN p.etapa_codigo = 'perdido' THEN 'perdeu' END;
    IF NOT v_novo AND (p.l).junto_de IS NULL AND v_fim IS DISTINCT FROM (p.l).contado THEN
      FOREACH e IN ARRAY (p.l).etapas_vistas LOOP
        INSERT INTO crm_etapas_resultado AS r (mes, etapa, ganhou, perdeu) VALUES (date_trunc('month', rx_central_hoje())::date, e, 0, 0) ON CONFLICT DO NOTHING;
        UPDATE crm_etapas_resultado r SET ganhou = GREATEST(0, r.ganhou + (v_fim IS NOT DISTINCT FROM 'ganhou')::int - ((p.l).contado IS NOT DISTINCT FROM 'ganhou')::int),
               perdeu = GREATEST(0, r.perdeu + (v_fim IS NOT DISTINCT FROM 'perdeu')::int - ((p.l).contado IS NOT DISTINCT FROM 'perdeu')::int)
         WHERE r.mes = date_trunc('month', rx_central_hoje())::date AND r.etapa = e;
      END LOOP;
    END IF;
    UPDATE crm_leads k SET relacao = p.relacao, etapa_codigo = p.etapa_codigo, motivo_codigo = p.motivo_codigo, temperatura = p.temperatura, teste_fim = p.teste_fim,
           quadro = p.quadro, coluna = p.coluna, cartao = v_cartao,   -- o primeiro preenchimento não sobe a versão
           conversou_em = p.conversou_em, pessoa_em = p.pessoa_em, contato_em = GREATEST(k.contato_em, CASE WHEN p.pessoa_em IS NOT NULL THEN LEAST(p.pessoa_em, now()) END),   -- sql/285: sem a pessoa ter escrito, o LEAST virava 'agora'
           etapas_vistas = CASE WHEN v_fim IS NULL AND NOT p.etapa_codigo = ANY (k.etapas_vistas) THEN k.etapas_vistas || p.etapa_codigo ELSE k.etapas_vistas END,
           contado = CASE WHEN cardinality(k.etapas_vistas) > 0 OR v_fim IS NULL THEN v_fim END,
           versao = CASE WHEN NOT v_novo AND (p_mudou OR ((p.l).relacao, (p.l).etapa_codigo, (p.l).motivo_codigo, (p.l).temperatura, (p.l).teste_fim)
                                IS DISTINCT FROM (p.relacao, p.etapa_codigo, p.motivo_codigo, p.temperatura, p.teste_fim)
                                OR ((p.l).quadro IS NOT NULL AND ((p.l).quadro, (p.l).coluna) IS DISTINCT FROM (p.quadro, p.coluna))) THEN k.versao + 1 ELSE k.versao END
     WHERE k.id = p.id;
  END LOOP;
END $$;
COMMENT ON FUNCTION rx_crm_publicar(bigint, boolean) IS 'Refaz o retrato de um lead (ou de todos, com nulo) e sobe a versão do que mudou; conta a passagem pelas etapas para a taxa real (sql/273, DEC-485). A coluna que muda também sobe a versão, menos no primeiro preenchimento (sql/285, DEC-496).';

-- (cópia do sql/273; o trecho marcado) Só soma três campos: os de antes são os mesmos.
CREATE OR REPLACE FUNCTION rx_crm_retrato(l crm_leads) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('lead', l.codigo, 'versao', l.versao, 'relacao', l.relacao, 'etapa_codigo', l.etapa_codigo, 'motivo_codigo', l.motivo_codigo,
    'temperatura', l.temperatura, 'dono', l.dono, 'acao_id', l.acao_id, 'acao', l.acao, 'acao_em', l.acao_em, 'teste_fim', l.teste_fim,
    'preco_combinado', l.preco_combinado, 'cliente_id', l.cliente_id,
    'quadro', l.quadro, 'coluna', l.coluna, 'precisa_jean', rx_crm_precisa(l, l.quadro, l.coluna, l.pessoa_em));   -- sql/285 (DEC-496)
$$;
COMMENT ON FUNCTION rx_crm_retrato(crm_leads) IS 'O retrato do lead que a Maria guarda, inteiro (sql/273, DEC-486): só códigos, datas e o preço que ela mesma mandou; nunca nome, contato, nota nem conversa. Desde o sql/285 (DEC-496), com quadro, coluna e precisa_jean.';

-- (cópia do sql/275; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_crm_lista()
 RETURNS TABLE (id bigint, l crm_leads, c cadastro, nome text, clinica text, telefone text, email text, origem_texto text, ultimo timestamptz, primeiro timestamptz, relacao text,
                etapa_codigo text, motivo_codigo text, perdido_em timestamptz, temperatura text, teste_fim date, plano jsonb, valor numeric, apagar_em date, aberto boolean, espera boolean,
                quadro text, coluna text, selos jsonb, valor_quadro numeric, precisa_jean text)
 LANGUAGE sql STABLE AS $$
  SELECT p.id, p.l, p.c, p.nome, p.clinica, p.telefone, p.email, p.origem_texto, p.ultimo, p.primeiro, p.relacao, p.etapa_codigo, p.motivo_codigo, p.perdido_em, p.temperatura, p.teste_fim,
         p.plano, p.valor, p.apagar_em, p.relacao = 'lead' AND p.etapa_codigo <> 'perdido',
         -- sql/285 (DEC-496): espera o Jean só o que só ele resolve, e quem chegou há mais de 10 minutos sem a Maria ter escrito.
         j.precisa IS NOT NULL OR (p.relacao = 'lead' AND p.etapa_codigo = 'chegou' AND p.escreveu_em IS NULL AND p.ultimo < now() - interval '10 minutes' AND COALESCE((p.l).acao_em, rx_central_hoje()) <= rx_central_hoje()),
         p.quadro, p.coluna, p.selos, p.valor_quadro, j.precisa
    FROM rx_crm_pessoas() p
    CROSS JOIN LATERAL (SELECT rx_crm_precisa(p.l, p.quadro, p.coluna, p.pessoa_em) AS precisa) j;
$$;
COMMENT ON FUNCTION rx_crm_lista() IS 'As pessoas do CRM para a Central, com "aberto", "precisa_jean" (o motivo do "Precisa de você") e "espera": o que precisa dele e quem veio sozinho e ficou 10 minutos sem a Maria escrever (sql/275, DEC-485; sql/285, DEC-496).';
CREATE OR REPLACE FUNCTION rx_crm_item(p jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('lead', p #> '{l,codigo}', 'versao', p #> '{l,versao}', 'cliente_id', p #> '{l,cliente_id}', 'nome', p->'nome', 'clinica', p->'clinica', 'telefone', p->'telefone', 'email', p->'email',
    'origem', p #> '{l,origem}', 'origem_detalhe', COALESCE(p #>> '{l,origem_detalhe}', p->>'origem_texto'), 'etapa_codigo', p->'etapa_codigo', 'motivo_codigo', p->'motivo_codigo',
    'perdido_em', p->'perdido_em', 'temperatura', p->'temperatura', 'dono', p #> '{l,dono}', 'acao_id', p #> '{l,acao_id}', 'acao', p #> '{l,acao}', 'acao_nota', p #> '{l,acao_nota}',
    'acao_em', p #> '{l,acao_em}', 'acao_vencida', COALESCE((p #>> '{l,acao_em}')::date < rx_central_hoje(), false), 'acao_parada_por', p #> '{l,acao_parada_por}',
    'tentativa', p #> '{l,tentativa}', 'tentativas_max', p #> '{l,tentativas_max}', 'teste_fim', p->'teste_fim', 'valor', p->'valor',
    'quadro', p->'quadro', 'coluna', p->'coluna', 'selos', p->'selos', 'precisa_jean', p->'precisa_jean')   -- sql/285
    || (SELECT jsonb_build_object('junto_de', max(o.codigo), 'junto_de_nome', max(COALESCE(o.nome, (SELECT COALESCE(q.nome, q.clinica) FROM rx_crm_pessoas(o.id) q))))
          FROM crm_leads o WHERE o.id = (p #>> '{l,junto_de}')::bigint);
$$;

-- ============================================================ 3) o quadro
CREATE OR REPLACE FUNCTION rx_crm_quadro(d jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE v_quadro text := d->>'quadro'; v_so text := NULLIF(d->>'coluna', ''); v_desde int := CASE WHEN COALESCE(d->>'desde', '') ~ '^\d{1,6}$' THEN (d->>'desde')::int ELSE 0 END;
        v_busca text := NULLIF(replace(replace(rx_texto_busca(left(COALESCE(d->>'busca', ''), 80)), '%', ''), '_', ''), ''); v_dig text := regexp_replace(COALESCE(d->>'busca', ''), '\D', '', 'g');
        v_fora text := CASE d->>'quadro' WHEN 'leads' THEN 'perdido' ELSE 'saiu' END; v_hoje date := rx_central_hoje(); v_saidas int := 0; r jsonb;
BEGIN
  IF v_quadro = 'leads' THEN SELECT COALESCE(sum(n), 0) INTO v_saidas FROM crm_saidas WHERE dia > v_hoje - 365; END IF;
  WITH p AS MATERIALIZED (SELECT x.*, COALESCE((x.l).junto_de, x.id) AS grupo FROM rx_crm_lista() x),
  -- Uma clínica, um cartão: a segunda pessoa entra no cartão da primeira, com o que ela precisa e a última conversa.
  g AS (SELECT p.grupo, max(p.ultimo) AS ultimo, count(*) AS pessoas, (array_agg(p.precisa_jean ORDER BY p.id) FILTER (WHERE p.precisa_jean IS NOT NULL))[1] AS precisa,
               rx_texto_busca(string_agg(concat_ws(' ', p.clinica, p.nome, p.email, (p.l).codigo, (p.l).cliente_id), ' ')) AS texto, string_agg(regexp_replace(COALESCE(p.telefone, ''), '\D', '', 'g'), ' ') AS numeros FROM p GROUP BY p.grupo),
  u AS (SELECT DISTINCT ON (p.grupo) p.* FROM p ORDER BY p.grupo, p.coluna IN ('perdido', 'saiu'), (p.l).junto_de IS NOT NULL, p.id),
  t AS MATERIALIZED (SELECT u.*, g.precisa, g.pessoas, CASE WHEN u.coluna IN ('chegou', 'contatado', 'conversa', 'proposta', 'conta', 'teste', 'implantacao') THEN GREATEST(0, v_hoje - (g.ultimo AT TIME ZONE 'America/Sao_Paulo')::date) END AS parado,
          (v_busca IS NULL OR g.texto LIKE '%' || v_busca || '%' OR (length(v_dig) >= 4 AND g.numeros LIKE '%' || v_dig || '%')) AS achou
          FROM u JOIN g USING (grupo) WHERE u.quadro = v_quadro),
  b AS MATERIALIZED (SELECT t.*, COALESCE(t.quadro = 'leads' AND t.coluna <> 'perdido' AND t.parado >= 5 AND (t.l).acao_parada_por IS NULL AND ((t.l).acao_em IS NULL OR (t.l).acao_em < v_hoje), false) AS esfriando FROM t),
  f AS (SELECT b.*, row_number() OVER (PARTITION BY b.coluna ORDER BY CASE WHEN b.coluna = v_fora THEN b.perdido_em END DESC NULLS LAST, CASE WHEN b.precisa IS NOT NULL THEN 0 WHEN b.esfriando THEN 1 ELSE 2 END,
                 (b.l).acao_em NULLS LAST, b.id) AS o
          FROM b WHERE b.achou AND (d->>'precisa' IS DISTINCT FROM 'true' OR b.precisa IS NOT NULL) AND (d->>'esfriando' IS DISTINCT FROM 'true' OR b.esfriando)
           AND (b.coluna <> v_fora OR COALESCE(d->>'motivo', '') = '' OR b.motivo_codigo = d->>'motivo')),
  k AS (SELECT x.codigo, x.ordem, CASE WHEN v_so IS NOT NULL THEN v_desde ELSE 0 END AS de,
               CASE WHEN v_so IS NOT NULL THEN v_desde + 20 ELSE LEAST(500, GREATEST(20, CASE WHEN d #>> ARRAY['ate', x.codigo] ~ '^\d{1,4}$' THEN (d #>> ARRAY['ate', x.codigo])::int ELSE 0 END)) END AS ate
          FROM unnest(CASE WHEN v_so IS NOT NULL THEN ARRAY[v_so] WHEN v_quadro = 'leads' THEN ARRAY['chegou', 'contatado', 'conversa', 'proposta', 'conta'] ELSE ARRAY['teste', 'implantacao', 'ativo', 'atraso'] END) WITH ORDINALITY x(codigo, ordem)),
  cs AS (SELECT k.ordem, jsonb_build_object('codigo', k.codigo, 'total', count(f.id), 'valor', COALESCE(sum(f.valor_quadro), 0), 'mais', count(f.id) > k.ate,
           'cartoes', COALESCE(jsonb_agg(jsonb_build_object('lead', (f.l).codigo, 'cliente_id', COALESCE((f.l).cliente_id, (f.c).cliente_id), 'versao', (f.l).versao, 'quadro', f.quadro, 'coluna', f.coluna,
               'clinica', COALESCE(f.clinica, f.nome, f.telefone), 'pessoa', CASE WHEN f.clinica IS NOT NULL THEN f.nome END, 'pessoas', f.pessoas, 'especialidade', (f.l).especialidade, 'acao', (f.l).acao, 'acao_em', (f.l).acao_em,
               'acao_parada_por', (f.l).acao_parada_por, 'parado_dias', f.parado, 'esfriando', f.esfriando, 'valor', f.valor_quadro, 'precisa_jean', f.precisa, 'selos', f.selos)
               || CASE WHEN f.coluna = v_fora THEN jsonb_build_object('motivo_codigo', f.motivo_codigo, 'fora_em', (f.perdido_em AT TIME ZONE 'America/Sao_Paulo')::date) ELSE '{}' END ORDER BY f.o) FILTER (WHERE f.o > k.de AND f.o <= k.ate), '[]')) AS j
           FROM k LEFT JOIN f ON f.coluna = k.codigo GROUP BY k.codigo, k.ordem, k.ate)
  SELECT jsonb_build_object(
    'contagem', (SELECT jsonb_build_object('abertos', count(*) FILTER (WHERE b.coluna <> v_fora), 'precisa', count(b.precisa), 'esfriando', count(*) FILTER (WHERE b.esfriando),
                                           'fora', count(*) FILTER (WHERE b.coluna = v_fora) + v_saidas) FROM b),
    'valor', (SELECT COALESCE(sum(f.valor_quadro), 0) FROM f WHERE f.coluna <> v_fora),
    'colunas', (SELECT jsonb_agg(cs.j ORDER BY cs.ordem) FROM cs))
    || CASE WHEN v_so = v_fora THEN jsonb_build_object('motivos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('codigo', m.codigo, 'n', m.n) ORDER BY m.n DESC, m.codigo), '[]') FROM (
         SELECT b.motivo_codigo AS codigo, count(*) AS n FROM b WHERE b.coluna = v_fora GROUP BY 1 UNION ALL SELECT 'parou', v_saidas WHERE v_saidas > 0) m)) ELSE '{}' END INTO r;
  -- O que entra hoje é a conta do Financeiro, inteira, sem o filtro da tela.
  RETURN r || jsonb_build_object('valor_hoje', CASE WHEN v_quadro = 'clientes' THEN rx_receita_hoje() #> '{hoje,valor}' END);
END $$;
COMMENT ON FUNCTION rx_crm_quadro(jsonb) IS 'O quadro de Leads ou de Clientes numa chamada só (sql/285, DEC-496): as contagens, as somas e os primeiros 20 cartões de cada coluna; com "coluna" e "desde", os 20 seguintes de uma; com "ate", até quantos de cada; "perdido" e "saiu" só quando pedidos, com os motivos. Quem usa: rx_central_crm.';

-- ============================================================ 4) o que a Maria conta (42)
-- (cópia do sql/274; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_crm_receber(p_chave text, p_corpo jsonb) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_sha text; v_tipo text; v_ev uuid; v_em timestamptz; v_conteudo text; b crm_recebidos; l crm_leads; j crm_leads; d jsonb; pes jsonb; px jsonb; k text; v text;
  v_tel text; v_chave text; v_ref text; v_novo boolean := false; v_mudou boolean := false; v_velha boolean := false; v_procurada boolean; v_fora boolean; v_carga boolean; v_precisa text; v_mostrou boolean;
  v_campos constant text[] := ARRAY['versao', 'tipo', 'evento_id', 'ocorrido_em', 'lead', 'pessoa', 'dados'];
  v_acoes constant text[] := ARRAY['abrir', 'responder', 'retorno', 'mandar_link', 'ajudar_a_configurar', 'voltar_a_falar', 'conferir_pagamento', 'ligar', 'outra'];
  v_motivos constant text[] := ARRAY['nao', 'lgpd', 'interessado_quente', 'risco_de_bloqueio', 'desconto_ou_pagamento', 'preco', 'hostil', 'excecao', 'pergunta', 'retida', 'quer_fechar', 'retornos_acabaram', 'pediu_pessoa', 'outro'];
  v_hoje date := rx_central_hoje();
BEGIN
  SELECT valor INTO v_sha FROM config_segredos WHERE nome = 'maria_saida_chave_sha256';
  IF COALESCE(v_sha, '') !~ '^[0-9a-f]{64}$' OR COALESCE(rx_central_cfg('crm_maria'), '') <> 'SIM' THEN RETURN rx_crm_resposta(503, '{"erro": "desligado"}'); END IF;
  IF length(COALESCE(p_chave, '')) < 32 OR encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') <> v_sha THEN RETURN rx_crm_resposta(401, '{"erro": "chave"}'); END IF;
  -- Uma de cada vez, com a rodada do CRM: a conta do limite, o repetido e a versão ficam certos.
  PERFORM pg_advisory_xact_lock(hashtext('rx_crm'));
  IF (SELECT count(*) FROM crm_recebidos WHERE recebido_em > now() - interval '1 minute') >= 120 THEN RETURN rx_crm_resposta(429, '{"erro": "limite", "tente_depois_min": 1}'); END IF;

  -- O envelope
  IF p_corpo IS NULL OR jsonb_typeof(p_corpo) <> 'object' OR octet_length(p_corpo::text) > 4096 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "corpo"}'); END IF;
  k := rx_crm_campo_a_mais(p_corpo, v_campos);
  IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', left(k, 40))); END IF;
  IF jsonb_typeof(p_corpo->'tipo') IS DISTINCT FROM 'string' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "tipo"}'); END IF;
  v_tipo := p_corpo->>'tipo';
  IF v_tipo NOT IN ('crm.contato', 'crm.atividade', 'crm.adiada', 'crm.preco') THEN RETURN rx_crm_resposta(403, '{"erro": "tipo_nao_permitido"}'); END IF;
  IF p_corpo->'versao' IS DISTINCT FROM '1'::jsonb THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "versao"}'); END IF;
  IF COALESCE(p_corpo->>'evento_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "evento_id"}'); END IF;
  v_ev := (p_corpo->>'evento_id')::uuid;
  IF COALESCE(p_corpo->>'ocorrido_em', '') !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "ocorrido_em"}'); END IF;
  BEGIN v_em := (p_corpo->>'ocorrido_em')::timestamptz;
  EXCEPTION WHEN OTHERS THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "ocorrido_em"}'); END;
  IF v_em > now() + interval '10 minutes' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "ocorrido_em"}'); END IF;
  v_em := LEAST(v_em, clock_timestamp());
  d := p_corpo->'dados';
  IF jsonb_typeof(d) IS DISTINCT FROM 'object' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados"}'); END IF;

  -- O repetido
  v_conteudo := encode(sha256(convert_to(p_corpo::text, 'UTF8')), 'hex');
  SELECT * INTO b FROM crm_recebidos WHERE evento_id = v_ev;
  IF FOUND THEN
    IF b.conteudo <> v_conteudo THEN RETURN rx_crm_resposta(409, '{"erro": "evento_id_repetido"}'); END IF;
    SELECT * INTO l FROM crm_leads WHERE id = b.lead_id;
    IF NOT FOUND THEN RETURN rx_crm_resposta(410, '{"erro": "saiu"}'); END IF;
    RETURN rx_crm_resposta(200, jsonb_build_object('recebido', true, 'evento_id', v_ev, 'duplicado', true, 'lead', l.codigo, 'retrato', rx_crm_retrato(l)));
  END IF;

  IF v_tipo = 'crm.contato' THEN
    -- ---------------------------------------- a pessoa
    IF p_corpo ? 'lead' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "lead"}'); END IF;
    pes := p_corpo->'pessoa';
    IF jsonb_typeof(pes) IS DISTINCT FROM 'object' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "pessoa"}'); END IF;
    k := rx_crm_campo_a_mais(pes, ARRAY['telefone', 'nome', 'clinica', 'cidade', 'especialidade']);
    IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'pessoa.' || left(k, 40))); END IF;
    FOREACH k IN ARRAY ARRAY['nome', 'clinica', 'cidade', 'especialidade'] LOOP
      IF COALESCE(jsonb_typeof(pes->k), 'null') NOT IN ('null', 'string') OR length(pes->>k) > 120 THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'pessoa.' || k)); END IF;
    END LOOP;
    IF COALESCE(pes->>'telefone', '') !~ '^55\d{10,11}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "pessoa.telefone"}'); END IF;
    v_tel := pes->>'telefone';
    k := rx_crm_campo_a_mais(d, ARRAY['origem', 'origem_detalhe', 'base_legal', 'ref_externa', 'junto_de', 'carga']);
    IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || left(k, 40))); END IF;
    IF COALESCE(d->>'origem', '') NOT IN ('procurada', 'site', 'chat', 'cadastro', 'teste_ao_vivo', 'demonstracao', 'indicacao', 'escreveu_primeiro') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.origem"}'); END IF;
    IF COALESCE(d->>'base_legal', '') NOT IN ('legitimo_interesse', 'pedido_do_titular', 'consentimento', 'contrato') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.base_legal"}'); END IF;
    IF d->>'origem_detalhe' IS NOT NULL AND d->>'origem_detalhe' NOT IN ('google', 'instagram', 'site', 'indicacao', 'outro') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.origem_detalhe"}'); END IF;
    IF COALESCE(jsonb_typeof(d->'ref_externa'), 'null') NOT IN ('null', 'string') OR length(d->>'ref_externa') > 100 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.ref_externa"}'); END IF;
    IF COALESCE(jsonb_typeof(d->'carga'), 'null') NOT IN ('null', 'boolean') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.carga"}'); END IF;
    v_carga := COALESCE((d->>'carga')::boolean, false);
    IF d->>'junto_de' IS NOT NULL THEN
      SELECT * INTO j FROM crm_leads WHERE codigo = d->>'junto_de';
      IF NOT FOUND THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.junto_de"}'); END IF;
    END IF;
    v_ref := btrim(COALESCE(d->>'ref_externa', ''));
    IF rx_maria_bloqueado(NULLIF(v_ref, ''), v_tel) THEN RETURN rx_crm_resposta(410, '{"erro": "saiu"}'); END IF;
    v_chave := rx_lead_chave(v_tel, NULL);
    -- Quem ela procurou: só com a chave própria, que espera a Política v43. Quem já está aqui por conta própria segue valendo.
    v_procurada := d->>'origem' = 'procurada' OR d->>'base_legal' = 'legitimo_interesse';
    v_fora := v_procurada AND COALESCE(rx_central_cfg('crm_procurados'), '') <> 'SIM';
    PERFORM rx_crm_sincronizar();
    SELECT * INTO l FROM crm_leads x WHERE x.chave = v_chave OR (v_ref <> '' AND (x.cliente_id = v_ref OR v_ref = ANY (SELECT substr(r, 3) FROM unnest(x.refs) r)))
     ORDER BY (x.chave = v_chave) DESC, x.id LIMIT 1;
    IF NOT FOUND THEN
      IF v_fora THEN RETURN rx_crm_resposta(403, '{"erro": "procurados_desligado"}'); END IF;
      v_novo := true;
      INSERT INTO crm_leads (chave, da_maria, telefone, nome, clinica, cidade, especialidade, origem, origem_detalhe, base_legal, veio_sozinha, contato_em, primeiro_em)
      VALUES (v_chave, true, v_tel, NULLIF(btrim(pes->>'nome'), ''), NULLIF(btrim(pes->>'clinica'), ''), NULLIF(btrim(pes->>'cidade'), ''), NULLIF(btrim(pes->>'especialidade'), ''),
              d->>'origem', d->>'origem_detalhe', d->>'base_legal', NOT v_procurada, v_em, v_em)   -- sql/285: na carga também nasce com a Maria, sem ação e sem data
      RETURNING * INTO l;
    ELSIF NOT v_fora THEN
      UPDATE crm_leads x SET da_maria = true, telefone = COALESCE(x.telefone, v_tel), nome = COALESCE(x.nome, NULLIF(btrim(pes->>'nome'), '')), clinica = COALESCE(x.clinica, NULLIF(btrim(pes->>'clinica'), '')),
             cidade = COALESCE(x.cidade, NULLIF(btrim(pes->>'cidade'), '')), especialidade = COALESCE(x.especialidade, NULLIF(btrim(pes->>'especialidade'), '')),
             veio_sozinha = x.veio_sozinha OR NOT v_procurada, contato_em = GREATEST(x.contato_em, v_em), primeiro_em = LEAST(x.primeiro_em, v_em)
       WHERE x.id = l.id;
    END IF;
    IF j.id IS NOT NULL AND COALESCE(j.junto_de, j.id) <> l.id THEN
      UPDATE crm_leads x SET junto_de = COALESCE(j.junto_de, j.id) WHERE x.id = l.id;
      UPDATE crm_leads x SET junto_de = COALESCE(j.junto_de, j.id) WHERE x.junto_de = l.id;
    END IF;
  ELSE
    -- ---------------------------------------- o que aconteceu
    IF p_corpo ? 'pessoa' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "pessoa"}'); END IF;
    IF COALESCE(p_corpo->>'lead', '') !~ '^LEAD-\d{6,18}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "lead"}'); END IF;
    SELECT * INTO l FROM crm_leads WHERE codigo = p_corpo->>'lead' FOR UPDATE;
    IF rx_maria_bloqueado(p_corpo->>'lead', NULL) THEN RETURN rx_crm_resposta(410, '{"erro": "saiu"}'); END IF;
    IF l.id IS NULL THEN RETURN rx_crm_resposta(404, '{"erro": "lead_desconhecido"}'); END IF;

    IF v_tipo = 'crm.preco' THEN
      k := rx_crm_campo_a_mais(d, ARRAY['valor', 'plano', 'ciclo']);
      IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || left(k, 40))); END IF;
      IF NOT d ? 'valor' OR jsonb_typeof(d->'valor') NOT IN ('null', 'number') OR (d->>'valor')::numeric NOT BETWEEN 0.01 AND 100000 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.valor"}'); END IF;
      IF d->>'plano' IS NOT NULL AND d->>'plano' NOT IN ('essencial', 'gestao', 'enterprise') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.plano"}'); END IF;
      IF d->>'ciclo' IS NOT NULL AND d->>'ciclo' NOT IN ('mensal', 'anual') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.ciclo"}'); END IF;
      v_mudou := (l.preco_combinado, l.preco_plano, l.preco_ciclo) IS DISTINCT FROM ((d->>'valor')::numeric(12,2), CASE WHEN d->>'valor' IS NOT NULL THEN d->>'plano' END, CASE WHEN d->>'valor' IS NOT NULL THEN d->>'ciclo' END);
      UPDATE crm_leads SET preco_combinado = (d->>'valor')::numeric, preco_plano = CASE WHEN d->>'valor' IS NOT NULL THEN d->>'plano' END,
             preco_ciclo = CASE WHEN d->>'valor' IS NOT NULL THEN d->>'ciclo' END,
             proposta_fato_em = CASE WHEN d->>'valor' IS NOT NULL AND v_mudou THEN GREATEST(proposta_fato_em, v_em) ELSE proposta_fato_em END WHERE id = l.id;   -- sql/285

    ELSIF v_tipo = 'crm.adiada' THEN
      k := rx_crm_campo_a_mais(d, ARRAY['acao_id', 'motivo']);
      IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || left(k, 40))); END IF;
      IF COALESCE(d->>'acao_id', '') !~ '^\d{1,18}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.acao_id"}'); END IF;
      IF COALESCE(d->>'motivo', '') NOT IN ('prospeccao_pausada', 'fora_do_horario', 'recesso', 'limite_do_dia', 'segurada', 'parar_tudo', 'numero_da_assistente') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.motivo"}'); END IF;
      IF l.acao_id IS DISTINCT FROM (d->>'acao_id')::bigint THEN v_velha := true;
      ELSE UPDATE crm_leads SET acao_parada_por = d->>'motivo', acao_adiada_em = now() WHERE id = l.id; END IF;

    ELSE   -- crm.atividade
      k := rx_crm_campo_a_mais(d, ARRAY['quem', 'o_que', 'assunto', 'tentativa', 'tentativas_max', 'acao_feita', 'proxima', 'motivo', 'versao_lida', 'carga', 'precisa_jean', 'mostrou']);
      IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || left(k, 40))); END IF;
      IF COALESCE(d->>'quem', '') NOT IN ('maria', 'pessoa') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.quem"}'); END IF;
      v := COALESCE(d->>'o_que', '');
      IF v NOT IN ('escreveu', 'passou_ao_jean', 'fim_das_tentativas', 'respondeu', 'so_robo', 'sem_interesse', 'agora_nao', 'resolvido', 'retorno_marcado', 'reuniao', 'interesse')
         OR (d->>'quem' = 'maria') <> (v IN ('escreveu', 'passou_ao_jean', 'fim_das_tentativas', 'resolvido', 'retorno_marcado', 'reuniao')) THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.o_que"}'); END IF;
      IF d->>'assunto' IS NOT NULL AND d->>'assunto' NOT IN ('abertura', 'retorno', 'duvida', 'preco', 'link', 'teste', 'configuracao', 'fim_do_teste', 'outro') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.assunto"}'); END IF;
      IF d->>'motivo' IS NOT NULL AND (v <> 'sem_interesse' OR d->>'motivo' NOT IN ('nao_quis', 'preco', 'ja_tem_outro', 'falta_funcao', 'nao_e_o_publico')) THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.motivo"}'); END IF;
      FOREACH k IN ARRAY ARRAY['tentativa', 'tentativas_max', 'versao_lida'] LOOP
        IF COALESCE(jsonb_typeof(d->k), 'null') NOT IN ('null', 'number') OR COALESCE(d->>k, '0') !~ '^\d{1,8}$' THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.' || k)); END IF;
      END LOOP;
      IF COALESCE(jsonb_typeof(d->'acao_feita'), 'null') NOT IN ('null', 'number') OR COALESCE(d->>'acao_feita', '0') !~ '^\d{1,18}$' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.acao_feita"}'); END IF;
      IF COALESCE(jsonb_typeof(d->'carga'), 'null') NOT IN ('null', 'boolean') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.carga"}'); END IF;
      v_carga := COALESCE((d->>'carga')::boolean, false);
      px := NULLIF(d->'proxima', 'null'::jsonb);
      IF px IS NOT NULL THEN
        IF jsonb_typeof(px) <> 'object' THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.proxima"}'); END IF;
        k := rx_crm_campo_a_mais(px, ARRAY['acao', 'dono', 'em']);
        IF k IS NOT NULL THEN RETURN rx_crm_resposta(400, jsonb_build_object('erro', 'campo', 'campo', 'dados.proxima.' || left(k, 40))); END IF;
        IF NOT COALESCE(px->>'acao' = ANY (v_acoes), false) THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.proxima.acao"}'); END IF;
        IF COALESCE(px->>'dono', '') NOT IN ('maria', 'jean') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.proxima.dono"}'); END IF;
        IF COALESCE(px->>'em', '') !~ '^\d{4}-\d{2}-\d{2}$' OR rx_central_dia(px->>'em') IS NULL OR rx_central_dia(px->>'em') > v_hoje + 400 THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.proxima.em"}'); END IF;
      END IF;
      -- sql/285 (DEC-496): dois campos opcionais. precisa_jean: o motivo, ou "nao" quando já não precisa; mostrou: o que foi dentro da mensagem dela.
      IF COALESCE(jsonb_typeof(d->'precisa_jean'), 'null') NOT IN ('null', 'string') OR NOT COALESCE(d->>'precisa_jean' = ANY (v_motivos), true) THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.precisa_jean"}'); END IF;
      v_precisa := d->>'precisa_jean';
      IF COALESCE(jsonb_typeof(d->'mostrou'), 'null') NOT IN ('null', 'array') THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.mostrou"}'); END IF;
      IF jsonb_typeof(d->'mostrou') = 'array' AND (v <> 'escreveu' OR NOT d->'mostrou' <@ '["preco", "link"]' OR jsonb_array_length(d->'mostrou') > 2) THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.mostrou"}'); END IF;
      v_mostrou := v = 'escreveu' AND (COALESCE(d->>'assunto' IN ('preco', 'link'), false) OR COALESCE(jsonb_typeof(d->'mostrou') = 'array' AND jsonb_array_length(d->'mostrou') > 0, false));
      IF (px IS NOT NULL OR COALESCE(d->>'acao_feita', '') <> '') AND d->>'versao_lida' IS NULL THEN RETURN rx_crm_resposta(400, '{"erro": "campo", "campo": "dados.versao_lida"}'); END IF;

      -- sql/285: o "outra, com o Jean" da carga quer dizer "nada marcado": não vira trabalho do Jean.
      IF v_carga AND px->>'acao' = 'outra' AND px->>'dono' = 'jean' THEN px := NULL; END IF;

      -- O que aconteceu fica sempre.
      INSERT INTO crm_atividades (lead_id, evento_id, em, quem, o_que, assunto, motivo)
      VALUES (l.id, v_ev, v_em, d->>'quem', v, d->>'assunto', CASE WHEN v = 'sem_interesse' THEN COALESCE(d->>'motivo', 'nao_quis') END);
      -- sql/285: a volta do Jean, o dia do retorno, a reunião e o interesse não são mensagem: o 'parado há' não muda.
      UPDATE crm_leads x SET contato_em = CASE WHEN v IN ('resolvido', 'retorno_marcado', 'reuniao', 'interesse') THEN x.contato_em ELSE GREATEST(x.contato_em, v_em) END,
             pessoa_em = CASE WHEN v IN ('respondeu', 'sem_interesse', 'agora_nao') THEN GREATEST(x.pessoa_em, v_em) ELSE x.pessoa_em END,
             conversou_em = CASE WHEN v IN ('respondeu', 'sem_interesse', 'agora_nao') THEN GREATEST(x.conversou_em, v_em) ELSE x.conversou_em END,
             escreveu_em = CASE WHEN v = 'escreveu' THEN GREATEST(x.escreveu_em, v_em) ELSE x.escreveu_em END,
             proposta_fato_em = CASE WHEN v_mostrou THEN GREATEST(x.proposta_fato_em, v_em) ELSE x.proposta_fato_em END,
             pediu_preco = x.pediu_preco OR COALESCE(v = 'respondeu' AND d->>'assunto' IN ('preco', 'link'), false),
             tentativa = COALESCE((d->>'tentativa')::int, x.tentativa), tentativas_max = COALESCE((d->>'tentativas_max')::int, x.tentativas_max),
             -- O encerrado: o que a pessoa disse, ou o fim das tentativas com quem ainda não tem conta. Chegando fora de ordem, não muda nada.
             perdido_em = CASE WHEN (v = 'sem_interesse' OR (v = 'fim_das_tentativas' AND x.etapa_codigo IN ('procurado', 'chegou', 'conversa'))) AND v_em >= COALESCE(GREATEST(x.pessoa_em, x.perdido_em, x.reaberto_em), '-infinity') THEN v_em ELSE x.perdido_em END,
             motivo = CASE WHEN (v = 'sem_interesse' OR (v = 'fim_das_tentativas' AND x.etapa_codigo IN ('procurado', 'chegou', 'conversa'))) AND v_em >= COALESCE(GREATEST(x.pessoa_em, x.perdido_em, x.reaberto_em), '-infinity')
                           THEN CASE WHEN v = 'sem_interesse' THEN COALESCE(d->>'motivo', 'nao_quis') ELSE 'sem_resposta' END ELSE x.motivo END
       WHERE x.id = l.id;
      -- A próxima ação e o "Precisa de você": não valem por cima do que o Jean mudou depois do que ela leu, nem para quem só o Jean pode
      -- chamar. O que o Jean pegou para si, só ele devolve (sql/285).
      IF px IS NOT NULL OR v_precisa IS NOT NULL OR COALESCE(d->>'acao_feita', '') <> '' THEN
        v_velha := COALESCE((d->>'versao_lida')::int, 0) < l.versao_jean OR ((l.so_jean OR (l.dono = 'jean' AND l.jean_por = 'jean')) AND (px->>'dono' = 'maria' OR v_precisa = 'nao'));
        IF NOT v_velha AND (px IS NOT NULL OR l.acao_id = (d->>'acao_feita')::bigint) AND NOT (v_carga AND px IS NOT NULL AND (px->>'em')::date < v_hoje) THEN
          UPDATE crm_leads SET acao_id = CASE WHEN px IS NOT NULL THEN nextval('crm_acao_seq') END, acao = px->>'acao', acao_nota = NULL, acao_em = (px->>'em')::date,
                 dono = COALESCE(px->>'dono', dono), jean_motivo = CASE COALESCE(px->>'dono', dono) WHEN 'jean' THEN CASE WHEN px->>'acao' = 'voltar_a_falar' THEN 'retornos_acabaram' ELSE jean_motivo END END,
                 jean_por = CASE COALESCE(px->>'dono', dono) WHEN 'jean' THEN COALESCE(jean_por, 'maria') END, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
          v_mudou := true;
        END IF;
        IF NOT v_velha AND v_precisa = 'nao' THEN
          -- Já não precisa do Jean: volta a ser da Maria. A ação que era do Jean sai, e nenhuma nasce no lugar: ninguém é chamado por isto.
          UPDATE crm_leads SET dono = 'maria', jean_motivo = NULL, jean_por = NULL, acao_id = CASE WHEN dono = 'maria' THEN acao_id END, acao = CASE WHEN dono = 'maria' THEN acao END, acao_nota = CASE WHEN dono = 'maria' THEN acao_nota END,
                 acao_em = CASE WHEN dono = 'maria' THEN acao_em END, acao_parada_por = CASE WHEN dono = 'maria' THEN acao_parada_por END, acao_adiada_em = CASE WHEN dono = 'maria' THEN acao_adiada_em END WHERE id = l.id AND dono = 'jean';
          v_mudou := v_mudou OR FOUND;
        ELSIF NOT v_velha AND v_precisa IS NOT NULL THEN
          UPDATE crm_leads SET dono = 'jean', jean_motivo = v_precisa, jean_por = COALESCE(CASE WHEN dono = 'jean' THEN jean_por END, 'maria'),
                 acao_id = CASE WHEN dono = 'jean' AND acao IS NOT NULL THEN acao_id ELSE nextval('crm_acao_seq') END, acao = CASE WHEN dono = 'jean' AND acao IS NOT NULL THEN acao ELSE 'responder' END,
                 acao_em = CASE WHEN dono = 'jean' AND acao IS NOT NULL THEN acao_em ELSE v_hoje END, acao_nota = CASE WHEN dono = 'jean' THEN acao_nota END, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
          v_mudou := true;
        END IF;
      ELSIF v = 'passou_ao_jean' AND NOT (l.dono = 'jean' AND l.acao IS NOT NULL) THEN
        UPDATE crm_leads SET dono = 'jean', jean_por = COALESCE(CASE WHEN dono = 'jean' THEN jean_por END, 'maria'), acao_id = nextval('crm_acao_seq'), acao = 'responder', acao_nota = NULL, acao_em = v_hoje, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
        v_mudou := true;
      ELSIF (v IN ('sem_interesse', 'fim_das_tentativas', 'agora_nao') AND l.dono = 'maria' AND l.acao IS NOT NULL)
         -- sql/285: o não e o fim tiram também o que a Maria tinha passado ao Jean; o que ele pegou para si fica.
         OR (v IN ('sem_interesse', 'fim_das_tentativas') AND l.dono = 'jean' AND l.jean_por IS DISTINCT FROM 'jean' AND NOT l.so_jean) THEN
        UPDATE crm_leads SET dono = 'maria', jean_motivo = NULL, jean_por = NULL, acao_id = NULL, acao = NULL, acao_nota = NULL, acao_em = NULL, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
        v_mudou := true;
      END IF;
    END IF;
  END IF;

  INSERT INTO crm_recebidos (evento_id, conteudo, tipo, lead_id) VALUES (v_ev, v_conteudo, v_tipo, l.id);
  PERFORM rx_crm_publicar(l.id, v_mudou);
  UPDATE crm_leads SET versao_maria = versao WHERE id = l.id RETURNING * INTO l;   -- ela recebe este retrato agora
  IF v_velha THEN RETURN rx_crm_resposta(409, jsonb_build_object('erro', 'versao_velha', 'evento_id', v_ev, 'lead', l.codigo, 'retrato', rx_crm_retrato(l))); END IF;
  RETURN rx_crm_resposta(202, jsonb_build_object('recebido', true, 'evento_id', v_ev, 'duplicado', false, 'lead', l.codigo, 'retrato', rx_crm_retrato(l))
                              || CASE WHEN v_tipo = 'crm.contato' THEN jsonb_build_object('novo', v_novo) ELSE '{}' END);
END $$;
COMMENT ON FUNCTION rx_crm_receber(text, jsonb) IS 'O que a Maria escreve no CRM (o workflow 42): confere a chave, os campos do contrato, o limite e o repetido; grava o fato e devolve o retrato (sql/274, DEC-486). Desde o sql/285 (DEC-496), a carga nasce com a Maria, sem ação, e o crm.atividade aceita precisa_jean, mostrou e os fatos resolvido, retorno_marcado, reuniao e interesse. Nunca o texto da conversa. Desligada sem SIM em crm_maria.';

-- ============================================================ 5) a Central
-- (cópia do sql/275; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_central_crm(p_acao text, p_sessao text, p_dados jsonb, p_ip text, p_nav text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d jsonb := COALESCE(p_dados, '{}'); v_sessao bigint; v_ip text := left(COALESCE(p_ip, ''), 80); v_nav text := rx_central_nav(p_nav); r jsonb; p record; l crm_leads; rg central_registro;
        v_desde int; v_busca text; v_dig text; v_id bigint; v_atv bigint; v_reg bigint; v_msg text; v_em date; v_antes jsonb; v_total int; v text;
        v_hoje date := rx_central_hoje();
BEGIN
  -- sql/285 (DEC-496): o que a aba aberta pergunta sozinha não conta como uso: a sessão parada continua saindo em 30 minutos.
  IF p_acao = 'crm_marca' OR (p_acao = 'crm_quadro' AND d->>'sozinha' = 'true') THEN v_sessao := rx_central_sessao_ver(p_sessao);
  ELSE v_sessao := rx_central_sessao(p_sessao); END IF;
  IF v_sessao IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'sair', true, 'mensagem', 'Sua sessão terminou. Entre de novo.')); END IF;
  IF COALESCE(rx_central_cfg('tela_leads_crm'), '') <> 'SIM' THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'desligada', true, 'chave', 'tela_leads_crm', 'mensagem', 'Esta tela está desligada.'));
  END IF;
  IF p_acao = 'crm_marca' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', jsonb_build_object('marca', rx_crm_marca()))); END IF;
  -- Os fatos primeiro: quem chegou, criou conta ou pagou desde a última vez já aparece na etapa certa.
  PERFORM rx_crm_sincronizar();

  -- ---------------------------------------- as leituras
  IF p_acao = 'receita' THEN
    PERFORM rx_receita_movimentar();
    r := rx_receita_hoje();
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r || jsonb_build_object('leads', rx_crm_receita(), 'mes', rx_receita_mes())));
  END IF;

  IF p_acao = 'crm_quadro' THEN
    IF COALESCE(d->>'quadro', '') NOT IN ('leads', 'clientes') OR NOT COALESCE(d->>'coluna' = ANY (CASE d->>'quadro' WHEN 'leads' THEN ARRAY['chegou', 'contatado', 'conversa', 'proposta', 'conta', 'perdido']
         ELSE ARRAY['teste', 'implantacao', 'ativo', 'atraso', 'saiu'] END), true) THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este quadro não existe.'));
    END IF;
    -- A marca antes dos cartões: o que mudar no meio aparece na pergunta seguinte. O que a linha de cima acertou já entra nela.
    SET CONSTRAINTS crm_leads_mudou, crm_leads_entrou, crm_atividades_mudou IMMEDIATE;
    v := rx_crm_marca();
    r := rx_crm_quadro(d);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', jsonb_build_object('marca', v) || r));
  END IF;

  IF p_acao = 'crm_leads' THEN
    v := CASE WHEN d->>'visao' IN ('funil', 'perdidos') THEN d->>'visao' ELSE 'fazer' END;
    v_desde := CASE WHEN COALESCE(d->>'desde', '') ~ '^\d{1,6}$' THEN (d->>'desde')::int ELSE 0 END;
    v_busca := NULLIF(rx_texto_busca(left(COALESCE(d->>'busca', ''), 80)), '');
    v_dig := NULLIF(regexp_replace(COALESCE(d->>'busca', ''), '\D', '', 'g'), '');
    WITH x AS MATERIALIZED (SELECT * FROM rx_crm_lista()),
    f AS (SELECT x.*, row_number() OVER (ORDER BY
            CASE WHEN v = 'perdidos' THEN extract(epoch FROM x.perdido_em) END DESC NULLS LAST,
            CASE WHEN v = 'fazer' THEN COALESCE((x.l).acao_em, v_hoje) END,
            array_position(ARRAY['quente', 'morno', 'frio'], x.temperatura), x.ultimo DESC, x.id) AS o
            FROM x WHERE CASE v WHEN 'fazer' THEN x.espera WHEN 'perdidos' THEN x.relacao = 'lead' AND NOT x.aberto ELSE x.aberto END
             AND (v = 'fazer' OR v_busca IS NULL OR rx_texto_busca(concat_ws(' ', x.nome, x.clinica, x.email, (x.l).codigo)) LIKE '%' || replace(replace(v_busca, '%', ''), '_', '') || '%'
                  OR (length(v_dig) >= 4 AND regexp_replace(COALESCE(x.telefone, ''), '\D', '', 'g') LIKE '%' || v_dig || '%'))
             AND (v <> 'funil' OR ((COALESCE(d->>'etapa', '') = '' OR x.etapa_codigo = d->>'etapa') AND (COALESCE(d->>'temperatura', '') = '' OR x.temperatura = d->>'temperatura')
                                   AND (COALESCE(d->>'dono', '') = '' OR (x.l).dono = d->>'dono')))),
    s AS (SELECT COALESCE(sum(n), 0) AS n FROM crm_saidas WHERE dia > v_hoje - 365)
    SELECT jsonb_build_object(
      'contagem', jsonb_build_object('fazer', (SELECT count(*) FROM x WHERE espera), 'funil', (SELECT count(*) FROM x WHERE aberto AND (x.l).junto_de IS NULL),
                                     'perdidos', (SELECT count(*) FROM x WHERE relacao = 'lead' AND NOT aberto) + (SELECT n FROM s)),
      'leads', COALESCE((SELECT jsonb_agg(rx_crm_item(to_jsonb(f)) ORDER BY f.o) FROM f WHERE f.o > v_desde AND f.o <= v_desde + 100), '[]'),
      'total', (SELECT count(*) FROM f), 'clinicas', (SELECT count(*) FROM f WHERE (f.l).junto_de IS NULL), 'desde', v_desde, 'mais', (SELECT count(*) FROM f) > v_desde + 100)
      || CASE v WHEN 'fazer' THEN jsonb_build_object('maria', (SELECT jsonb_build_object(
             'hoje', count(*) FILTER (WHERE (x.l).acao_parada_por IS NULL AND (x.l).acao_em <= v_hoje), 'depois', count(*) FILTER (WHERE (x.l).acao_parada_por IS NULL AND (x.l).acao_em > v_hoje),
             'paradas', count((x.l).acao_parada_por), 'parada_por', mode() WITHIN GROUP (ORDER BY (x.l).acao_parada_por)) FROM x WHERE aberto AND (x.l).dono = 'maria' AND (x.l).acao IS NOT NULL))
         WHEN 'perdidos' THEN jsonb_build_object('motivos', (SELECT COALESCE(jsonb_agg(jsonb_build_object('codigo', m.k, 'n', m.n) ORDER BY m.n DESC, m.k), '[]')
             FROM (SELECT motivo_codigo AS k, count(*) AS n FROM x WHERE relacao = 'lead' AND NOT aberto GROUP BY 1 UNION ALL SELECT 'parou', n FROM s WHERE n > 0) m))
         ELSE jsonb_build_object('etapas', rx_crm_receita()->'etapas') END
      INTO r;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  -- ---------------------------------------- o "Desfazer"
  IF p_acao = 'desfazer' THEN
    SELECT * INTO rg FROM central_registro WHERE id = CASE WHEN COALESCE(d->>'registro_id', '') ~ '^\d{1,18}$' THEN (d->>'registro_id')::bigint END AND evento = 'crm_mudou';
    SELECT * INTO l FROM crm_leads WHERE codigo = rg.detalhe->>'lead' FOR UPDATE;
    IF rg.id IS NULL OR rg.desfeito_em IS NOT NULL OR l.id IS NULL OR (l.desfazer->>'registro')::bigint IS DISTINCT FROM rg.id OR (l.desfazer->>'versao')::int <> l.versao THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead já mudou de novo: não dá mais para desfazer.'));
    END IF;
    UPDATE crm_leads k SET (dono, acao_id, acao, acao_nota, acao_em, acao_parada_por, acao_adiada_em, proposta_em, plano_provavel, ciclo_provavel, perdido_em, motivo, reaberto_em, conversou_em,
                            coluna_mao, coluna_mao_em, jean_motivo, jean_por, jean_resolvido_em, desfazer)
      = (SELECT a.dono, a.acao_id, a.acao, a.acao_nota, a.acao_em, a.acao_parada_por, a.acao_adiada_em, a.proposta_em, a.plano_provavel, a.ciclo_provavel, a.perdido_em, a.motivo, a.reaberto_em, a.conversou_em,
                a.coluna_mao, a.coluna_mao_em, a.jean_motivo, a.jean_por, a.jean_resolvido_em, NULL::jsonb
           FROM jsonb_populate_record(NULL::crm_leads, l.desfazer->'antes') a) WHERE k.id = l.id;
    DELETE FROM crm_atividades WHERE lead_id = l.id AND id = ANY (SELECT x::bigint FROM jsonb_array_elements_text(l.desfazer->'atividades') x);
    PERFORM rx_crm_publicar(l.id, true);
    UPDATE crm_leads SET versao_jean = versao WHERE id = l.id;
    UPDATE central_registro SET desfeito_em = now() WHERE id = rg.id;
    PERFORM rx_central_registrar('desfeito', jsonb_build_object('registro_id', rg.id, 'evento', rg.evento), v_ip, v_nav, v_sessao);
    PERFORM rx_crm_avisar_maria();
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'mensagem', 'Desfeito.'));
  END IF;

  -- ---------------------------------------- a pessoa: o LEAD-, a conta, ou o endereço antigo dos e-mails e avisos
  IF COALESCE(d->>'lead', '') ~ '^LEAD-\d{6,18}$' THEN SELECT k.id INTO v_id FROM crm_leads k WHERE k.codigo = d->>'lead';
  ELSIF COALESCE(d->>'lead', '') <> '' THEN
    SELECT k.id INTO v_id FROM crm_leads k WHERE k.refs && ARRAY(SELECT rx_lead_fref(f.fonte, f.ref) FROM rx_leads_fontes() f WHERE f.lead = rx_lead_resolver(btrim(d->>'lead'))) ORDER BY k.id LIMIT 1;
  ELSIF COALESCE(d->>'cliente_id', '') <> '' THEN SELECT k.id INTO v_id FROM crm_leads k WHERE k.cliente_id = d->>'cliente_id'; END IF;
  SELECT * INTO p FROM rx_crm_lista() x WHERE x.id = v_id;
  IF p.id IS NULL THEN
    IF p_acao = 'crm_lead' AND COALESCE(d->>'cliente_id', '') <> '' THEN   -- a interna e a de teste não estão no CRM
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', jsonb_build_object('cliente_id', d->>'cliente_id', 'relacao', (SELECT rx_relacao(c) FROM cadastro c WHERE c.cliente_id = d->>'cliente_id' LIMIT 1),
        'atividades', rx_crm_linha(NULL, '{}', d->>'cliente_id'))));
    END IF;
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Este lead não existe mais (os dados saem no prazo da Política, ou quando a pessoa pede).'));
  END IF;
  l := p.l;

  IF p_acao = 'crm_lead' THEN
    r := rx_crm_item(to_jsonb(p)) || jsonb_build_object('relacao', p.relacao, 'cidade', l.cidade, 'especialidade', l.especialidade, 'primeiro', p.primeiro, 'apagar_em', p.apagar_em, 'proposta_em', l.proposta_em,
      'plano', p.plano, 'so_jean', l.so_jean,
      -- sql/285: quem mais é da mesma clínica (um cartão só, com todos dentro da ficha)
      'junto', (SELECT COALESCE(jsonb_agg(jsonb_build_object('lead', (x.l).codigo, 'nome', x.nome, 'telefone', x.telefone, 'coluna', x.coluna, 'precisa_jean', x.precisa_jean) ORDER BY x.id), '[]') FROM rx_crm_lista() x
                 WHERE x.id <> l.id AND COALESCE((x.l).junto_de, x.id) = COALESCE(l.junto_de, l.id)),
      'atividades', rx_crm_linha(l.id, l.refs, l.cliente_id),
      'fontes_detalhe', (SELECT COALESCE(jsonb_agg(jsonb_build_object('fonte', f.fonte, 'ref', f.ref, 'criado_em', f.criado_em, 'nome', f.nome, 'clinica', f.clinica, 'telefone', f.telefone, 'email', f.email, 'origem', f.origem,
                                 'aceite_whatsapp', f.aceite_whatsapp, 'detalhe', f.detalhe || CASE WHEN f.fonte = 'teste' THEN jsonb_build_object('conversa', (SELECT m.historico FROM mini_teste m WHERE m.id::text = f.ref)) ELSE '{}' END)
                                 ORDER BY f.criado_em DESC), '[]') FROM rx_leads_fontes() f WHERE rx_lead_fref(f.fonte, f.ref) = ANY (l.refs)));
    PERFORM rx_central_registrar('viu_lead', jsonb_build_object('lead', l.codigo), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'dados', r));
  END IF;

  -- ---------------------------------------- o que o Jean muda
  IF p_acao NOT IN ('crm_acao', 'crm_dono', 'crm_mover', 'crm_plano', 'crm_nota', 'crm_reabrir', 'crm_perdido', 'crm_resolvi') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Ação inválida.')); END IF;
  IF p.relacao = 'cliente' AND p_acao NOT IN ('crm_nota', 'crm_resolvi') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'versao_velha', true, 'mensagem', 'Já é cliente: o que fazer fica na ficha da clínica.')); END IF;
  IF p_acao <> 'crm_nota' AND COALESCE(d->>'versao', '') <> l.versao::text THEN
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'versao_velha', true, 'mensagem', 'Este lead mudou enquanto a tela estava aberta. Confira e tente de novo.'));
  END IF;
  -- sql/285: "Resolvi" no cartão vale para quem, naquela clínica, precisa dele (a secretária está dentro do mesmo cartão).
  IF p_acao = 'crm_resolvi' THEN
    SELECT * INTO p FROM rx_crm_lista() x WHERE COALESCE((x.l).junto_de, x.id) = COALESCE(l.junto_de, l.id) AND x.precisa_jean IS NOT NULL ORDER BY (x.id = l.id) DESC, x.id LIMIT 1;
    IF p.id IS NULL THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'versao_velha', true, 'mensagem', 'Já estava resolvido.')); END IF;
    l := p.l;
  END IF;
  v_antes := to_jsonb(l) - 'desfazer';

  IF p_acao = 'crm_perdido' AND d->>'motivo' = 'parou' THEN
    r := rx_central_conferir_nivel('crm_perdido', d, 2);
    IF r IS NOT NULL THEN RETURN jsonb_build_object('resposta', r); END IF;
    PERFORM rx_crm_esquecer(l.id, 'pare', 'jean');
    PERFORM rx_central_registrar('crm_apagado', jsonb_build_object('lead', l.codigo), v_ip, v_nav, v_sessao);
    RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pode_desfazer', false, 'mensagem',
      CASE WHEN rx_central_cfg('crm_maria') = 'SIM' THEN 'Contato apagado.' ELSE 'Contato apagado aqui. A Maria ainda não está ligada ao CRM: peça a ela para não chamar mais esta pessoa.' END));
  END IF;

  IF p_acao = 'crm_acao' THEN
    v_em := rx_central_dia(d->>'em');
    IF COALESCE(d->>'acao', '') NOT IN ('abrir', 'responder', 'retorno', 'mandar_link', 'ajudar_a_configurar', 'voltar_a_falar', 'conferir_pagamento', 'ligar', 'outra') OR COALESCE(d->>'dono', '') NOT IN ('maria', 'jean')
       OR v_em IS NULL OR v_em < v_hoje OR v_em > v_hoje + 730 OR length(COALESCE(d->>'nota', '')) > 120 THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o que fazer, quem faz e um dia de hoje em diante.'));
    END IF;
    IF d->>'dono' = 'maria' AND l.so_jean THEN v_msg := 'so_jean'; END IF;
    IF v_msg IS NULL THEN
      IF COALESCE(d->>'acao_feita', '') <> '' AND l.acao_id::text = d->>'acao_feita' THEN INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'acao_feita') RETURNING id INTO v_atv;
      ELSE INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'acao_mudou') RETURNING id INTO v_atv; END IF;
      UPDATE crm_leads SET acao_id = nextval('crm_acao_seq'), acao = d->>'acao', acao_nota = NULLIF(btrim(COALESCE(d->>'nota', '')), ''), acao_em = v_em, dono = d->>'dono',
             jean_motivo = CASE WHEN d->>'dono' = 'jean' THEN 'eu_quis' END, jean_por = CASE WHEN d->>'dono' = 'jean' THEN 'jean' END, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
    END IF;
  ELSIF p_acao = 'crm_dono' THEN
    IF COALESCE(d->>'dono', '') NOT IN ('maria', 'jean') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha quem cuida.')); END IF;
    IF d->>'dono' = 'maria' AND l.so_jean THEN v_msg := 'so_jean';
    ELSE
      INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'dono_mudou') RETURNING id INTO v_atv;
      -- A mesma ação, com número novo: a Maria que já tinha lido a de antes não a faz por cima do Jean.
      UPDATE crm_leads SET dono = d->>'dono', jean_motivo = CASE WHEN d->>'dono' = 'jean' THEN 'eu_quis' END, jean_por = CASE WHEN d->>'dono' = 'jean' THEN 'jean' END, acao_id = CASE WHEN acao IS NOT NULL THEN nextval('crm_acao_seq') END, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
    END IF;
  ELSIF p_acao = 'crm_resolvi' THEN
    -- Volta à Maria sem ação e sem data: ela segue pelo que já tinha marcado, e nada é remarcado. Quem só o Jean pode chamar continua com ele.
    INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'resolveu') RETURNING id INTO v_atv;
    UPDATE crm_leads SET dono = CASE WHEN so_jean THEN 'jean' ELSE 'maria' END, jean_motivo = NULL, jean_por = NULL, jean_resolvido_em = clock_timestamp(), acao_id = NULL, acao = NULL, acao_nota = NULL, acao_em = NULL,
           acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
  ELSIF p_acao = 'crm_mover' AND d ? 'coluna' THEN
    -- sql/285: mover o cartão muda só a coluna. A etapa, a previsão e o que a Maria faz seguem pelos fatos.
    IF p.quadro = 'clientes' OR p.coluna = 'conta' OR COALESCE(d->>'coluna', '') NOT IN ('chegou', 'contatado', 'conversa', 'proposta') THEN
      v_msg := CASE WHEN p.quadro = 'clientes' OR p.coluna = 'conta' OR d->>'coluna' IN ('conta', 'teste', 'implantacao', 'ativo', 'atraso', 'saiu') THEN 'A conta, o teste e o pagamento andam sozinhos, pelo que acontece: aqui não dá para mover à mão.'
                    WHEN d->>'coluna' = 'perdido' THEN 'Para marcar como perdido, escolha o motivo.' ELSE 'Escolha a etapa.' END;
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', v_msg));
    END IF;
    IF p.coluna = 'perdido' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Está em Perdidos: reabra antes de mover.')); END IF;
    IF p.coluna = d->>'coluna' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', true, 'pode_desfazer', false, 'versao', l.versao, 'coluna', p.coluna)); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que, assunto) VALUES (l.id, 'jean', 'moveu', d->>'coluna') RETURNING id INTO v_atv;
    UPDATE crm_leads SET coluna_mao = d->>'coluna', coluna_mao_em = clock_timestamp() WHERE id = l.id;
  ELSIF p_acao = 'crm_mover' THEN
    IF COALESCE(d->>'etapa', '') NOT IN ('conversa', 'fechando') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o que aconteceu.')); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', CASE d->>'etapa' WHEN 'conversa' THEN 'conversou' ELSE 'proposta' END) RETURNING id INTO v_atv;
    UPDATE crm_leads SET proposta_em = CASE WHEN d->>'etapa' = 'fechando' THEN now() END, conversou_em = CASE WHEN d->>'etapa' = 'conversa' THEN now() ELSE conversou_em END, contato_em = now() WHERE id = l.id;
  ELSIF p_acao = 'crm_plano' THEN
    IF COALESCE(d->>'plano', '') NOT IN ('essencial', 'gestao', 'enterprise') OR COALESCE(d->>'ciclo', 'mensal') NOT IN ('mensal', 'anual') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o plano e o pagamento.')); END IF;
    -- O preço combinado tem uma fonte só, a Maria (crm.preco): a tela mostra, não grava.
    IF NULLIF(rx_central_valor(d->>'preco_combinado'), 0) IS DISTINCT FROM l.preco_combinado THEN
      RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'O preço combinado vem da Maria: diga a ela o valor, e ele aparece aqui. Deixe o campo como estava para mudar só o plano.'));
    END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'plano_mudou') RETURNING id INTO v_atv;
    UPDATE crm_leads SET plano_provavel = d->>'plano', ciclo_provavel = COALESCE(d->>'ciclo', 'mensal') WHERE id = l.id;
  ELSIF p_acao = 'crm_nota' THEN
    IF btrim(COALESCE(d->>'nota', '')) = '' OR length(d->>'nota') > 500 THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escreva a nota (até 500 letras).')); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que, texto) VALUES (l.id, 'jean', 'nota', btrim(d->>'nota')) RETURNING id INTO v_atv;
  ELSIF p_acao = 'crm_reabrir' THEN
    IF p.etapa_codigo <> 'perdido' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'versao_velha', true, 'mensagem', 'Este lead já está no funil.')); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que) VALUES (l.id, 'jean', 'reabriu') RETURNING id INTO v_atv;
    UPDATE crm_leads SET reaberto_em = GREATEST(clock_timestamp(), p.perdido_em + interval '1 millisecond', p.ultimo), perdido_em = NULL, motivo = NULL WHERE id = l.id;
  ELSE
    IF COALESCE(d->>'motivo', '') NOT IN ('nao_quis', 'sem_resposta', 'preco', 'ja_tem_outro', 'falta_funcao', 'nao_e_o_publico') THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Escolha o motivo.')); END IF;
    INSERT INTO crm_atividades (lead_id, quem, o_que, motivo) VALUES (l.id, 'jean', 'perdido', d->>'motivo') RETURNING id INTO v_atv;
    UPDATE crm_leads SET perdido_em = GREATEST(clock_timestamp(), p.ultimo, reaberto_em), motivo = d->>'motivo', acao_id = NULL, acao = NULL, acao_nota = NULL, acao_em = NULL, acao_parada_por = NULL, acao_adiada_em = NULL WHERE id = l.id;
  END IF;
  IF v_msg = 'so_jean' THEN RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Esta pessoa pediu para a Maria não escrever e voltou pelo site: só você pode falar com ela.')); END IF;

  PERFORM rx_crm_publicar(l.id, p_acao <> 'crm_nota');
  v_reg := rx_central_registrar('crm_mudou', jsonb_build_object('lead', l.codigo, 'acao', p_acao), v_ip, v_nav, v_sessao);
  UPDATE crm_leads k SET versao_jean = CASE WHEN p_acao = 'crm_nota' THEN k.versao_jean ELSE k.versao END,
         desfazer = jsonb_build_object('registro', v_reg, 'versao', k.versao, 'antes', v_antes, 'atividades', jsonb_build_array(v_atv)) WHERE k.id = l.id RETURNING * INTO l;
  PERFORM rx_crm_avisar_maria();
  IF p_acao = 'crm_mover' AND NOT d ? 'coluna' AND l.etapa_codigo <> d->>'etapa' THEN
    v_msg := 'Anotado. A etapa continua a mesma, porque a pessoa já tem conta.';
  END IF;
  RETURN jsonb_build_object('resposta', jsonb_strip_nulls(jsonb_build_object('ok', true, 'mensagem', v_msg, 'registro_id', v_reg, 'pode_desfazer', true, 'versao', l.versao, 'lead', l.codigo, 'quadro', l.quadro, 'coluna', l.coluna)));
EXCEPTION WHEN others THEN
  PERFORM rx_central_registrar('erro_interno', jsonb_build_object('acao', p_acao, 'sqlstate', SQLSTATE), v_ip, v_nav, v_sessao);
  RETURN jsonb_build_object('resposta', jsonb_build_object('ok', false, 'mensagem', 'Não consegui completar (erro interno ' || SQLSTATE || ').'),
    'aviso_equipe', '⚠️ Central RXSync: erro interno na ação "' || p_acao || '" (código ' || SQLSTATE || ').');
END $$;
COMMENT ON FUNCTION rx_central_crm(text, text, jsonb, text, text) IS 'O CRM e a previsão na Central (sql/275, DEC-485): confere a sessão e a chave tela_leads_crm, acerta o CRM com os fatos e faz a ação. A escrita confere a versão e tem "Desfazer", menos o "Pediu para não chamar", que apaga (nível 2). Desde o sql/285 (DEC-496): crm_quadro, crm_resolvi, o crm_mover com a coluna, e a crm_marca, que só lê. Quem usa: o 04.';

-- (cópia do sql/275; o trecho marcado)
CREATE OR REPLACE FUNCTION rx_central_tela_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_set(b, '{pendencias}', COALESCE(b->'pendencias', '{}') || rx_central_tela_inicio_indicacoes()
           -- sql/275 (DEC-485): só com o CRM ligado. sql/285 (DEC-496): e quantas clínicas têm "Precisa de você" em cada quadro, a mesma conta do filtro.
           || CASE WHEN rx_central_cfg('tela_leads_crm') = 'SIM' THEN (SELECT jsonb_build_object('leads_esperam', count(*) FILTER (WHERE x.espera),
                'leads_precisam', count(DISTINCT COALESCE((x.l).junto_de, x.id)) FILTER (WHERE x.precisa_jean IS NOT NULL AND x.quadro = 'leads'),
                'clientes_precisam', count(DISTINCT COALESCE((x.l).junto_de, x.id)) FILTER (WHERE x.precisa_jean IS NOT NULL AND x.quadro = 'clientes')) FROM rx_crm_lista() x) ELSE '{}' END)
    FROM (SELECT rx_central_tela_inicio_ind() AS b) t
$$;

-- (cópias do sql/272; os trechos marcados)
CREATE OR REPLACE FUNCTION rx_central_tela_clientes()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  WITH mes AS (
    SELECT cliente_id, sum(recebidas + enviadas)::int AS n FROM uso_mensagens
     WHERE dia >= date_trunc('month', now() AT TIME ZONE 'America/Sao_Paulo')::date GROUP BY 1)
  SELECT jsonb_build_object('clientes', COALESCE(jsonb_agg(jsonb_build_object(
      'cliente_id', c.cliente_id, 'nome', rx_central_nome(c), 'plano', btrim(c.plano), 'status', btrim(c.status), 'plano_nome', rx_central_plano(c), 'situacao_nome', rx_central_situacao(c),
      'modalidade', lower(btrim(c.modalidade)), 'ativo', upper(btrim(c.ativo)) = 'SIM', 'interna', btrim(c.interna) = 'SIM',
      'aceite', rx_central_dia(c.data_aceite), 'go_live', rx_central_dia(c.data_golive), 'fim_teste', rx_central_dia(c.trial_fim),
      'onboarding', btrim(c.onboarding_status), 'mensagens_mes', COALESCE(m.n, 0),
      'franquia', COALESCE(NULLIF(regexp_replace(c.franquia_mensagens, '\D', '', 'g'), '')::int, 5000),
      'whatsapp', (SELECT w.estado FROM central_whatsapp w WHERE w.cliente_id = c.cliente_id),
      'relacao', rx_relacao(c),   -- sql/272 (DEC-483): cliente, lead ou nula (a interna e a de teste)
      -- sql/285 (DEC-496): em que quadro e em que coluna a clínica aparece
      'quadro', CASE WHEN rx_clinica_coluna(c) IS NOT NULL THEN 'clientes' WHEN rx_relacao(c) IS NOT NULL THEN 'leads' END,
      'coluna', COALESCE(rx_clinica_coluna(c), (SELECT l.coluna FROM crm_leads l WHERE l.cliente_id = c.cliente_id)),
      'cancelar_em', rx_central_dia(c.cancelar_em), 'congelado_ate', rx_central_dia(c.congelado_ate),
      'saiu', btrim(COALESCE(c.status, '')) IN ('Cancelado', 'Dados apagados', 'Excluir agora')
              OR COALESCE(rx_central_dia(c.cancelar_em) <= rx_central_hoje(), false))
      ORDER BY btrim(c.status) = 'Dados apagados', rx_central_nome(c)), '[]'))
  FROM cadastro c LEFT JOIN mes m USING (cliente_id);
$$;
COMMENT ON FUNCTION rx_central_tela_clientes() IS 'A lista de clínicas da Central, com a relação de cada uma (cliente, lead ou nula) desde o sql/272 (DEC-483) e o quadro e a coluna desde o sql/285 (DEC-496).';
CREATE OR REPLACE FUNCTION rx_central_tela_cliente(p_cliente text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $$
  SELECT CASE WHEN jsonb_typeof(b->'cliente') = 'object'
           THEN jsonb_set(b, '{cliente}', (b->'cliente') || jsonb_build_object('indicacao', rx_indicacao_da_clinica(p_cliente),
                    'relacao', (SELECT rx_relacao(c) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1),   -- sql/272 (DEC-483)
                    'quadro', (SELECT CASE WHEN rx_clinica_coluna(c) IS NOT NULL THEN 'clientes' WHEN rx_relacao(c) IS NOT NULL THEN 'leads' END FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1),   -- sql/285 (DEC-496)
                    'coluna', (SELECT COALESCE(rx_clinica_coluna(c), (SELECT l.coluna FROM crm_leads l WHERE l.cliente_id = c.cliente_id)) FROM cadastro c WHERE c.cliente_id = p_cliente ORDER BY c.row_number LIMIT 1))
                  -- sql/232 (DEC-422): o lead repetido, para o diálogo do "Excluir a clínica".
                  || CASE WHEN rx_central_lead_repetido(p_cliente) IS NULL THEN '{}'::jsonb
                          ELSE jsonb_build_object('lead_repetido', rx_central_lead_repetido(p_cliente)) END)
           ELSE b END
    FROM (SELECT rx_central_tela_cliente_ind(p_cliente) AS b) t
$$;

-- ============================================================ 6) quem já existe
-- Os fatos que já estavam guardados.
UPDATE crm_leads l SET escreveu_em = GREATEST(l.escreveu_em, a.escreveu), proposta_fato_em = GREATEST(l.proposta_fato_em, a.proposta)
  FROM (SELECT x.lead_id, max(x.em) AS escreveu, max(x.em) FILTER (WHERE x.assunto IN ('preco', 'link')) AS proposta FROM crm_atividades x WHERE x.quem = 'maria' AND x.o_que = 'escreveu' GROUP BY 1) a
 WHERE a.lead_id = l.id AND (l.escreveu_em, l.proposta_fato_em) IS DISTINCT FROM (GREATEST(l.escreveu_em, a.escreveu), GREATEST(l.proposta_fato_em, a.proposta));
UPDATE crm_leads SET proposta_fato_em = contato_em WHERE preco_combinado IS NOT NULL AND proposta_fato_em IS NULL;
-- O último contato de verdade: até aqui, quem nunca escreveu ganhava a hora de cada mudança (o LEAST com vazio), e o prazo de 6 meses andava
-- junto. Volta ao último fato guardado; só para trás, e só em quem tem fato.
UPDATE crm_leads l SET contato_em = GREATEST(a.em, l.pessoa_em, l.conversou_em, l.primeiro_em)
  FROM (SELECT x.lead_id, max(x.em) AS em FROM crm_atividades x WHERE x.o_que IN ('escreveu', 'respondeu', 'so_robo', 'sem_interesse', 'agora_nao', 'passou_ao_jean', 'fim_das_tentativas', 'conversou', 'proposta') GROUP BY 1) a
 WHERE a.lead_id = l.id AND l.contato_em > GREATEST(a.em, l.pessoa_em, l.conversou_em, l.primeiro_em);
-- O padrão da carga ("outra", com o Jean) nunca foi trabalho dele: passa à Maria, sem ação e sem data. O que o Jean tocou não entra, nem
-- quem só ele pode chamar, nem o que a Maria passou por um motivo (outra ação, ou o precisa_jean).
DO $$
DECLARE v_ids bigint[];
BEGIN
  WITH q AS (
    INSERT INTO crm_passagem_antes (lead_id, dono, acao_id, acao, acao_nota, acao_em)
    SELECT l.id, l.dono, l.acao_id, l.acao, l.acao_nota, l.acao_em FROM crm_leads l
     WHERE l.dono = 'jean' AND l.acao = 'outra' AND l.versao_jean = 0 AND NOT l.so_jean AND l.jean_por IS NULL AND l.jean_motivo IS NULL
    ON CONFLICT (lead_id) DO NOTHING RETURNING lead_id)
  SELECT COALESCE(array_agg(lead_id), '{}') INTO v_ids FROM q;
  UPDATE crm_leads l SET dono = 'maria', acao_id = NULL, acao = NULL, acao_nota = NULL, acao_em = NULL, acao_parada_por = NULL, acao_adiada_em = NULL WHERE l.id = ANY (v_ids);
  PERFORM rx_crm_publicar(x, true) FROM unnest(v_ids) x;   -- a versão sobe: a Maria fica sabendo pela fila de sempre, na próxima rodada
END $$;
-- Os outros que estão com o Jean: quem pôs, para saber quem pode tirar.
UPDATE crm_leads SET jean_por = CASE WHEN versao_jean > 0 THEN 'jean' ELSE 'maria' END WHERE dono = 'jean' AND jean_por IS NULL AND NOT so_jean;
-- O quadro e a coluna de todos, sem subir a versão de ninguém.
SELECT rx_crm_publicar(NULL);
SET CONSTRAINTS crm_leads_mudou, crm_leads_entrou, crm_atividades_mudou IMMEDIATE;

SELECT rx_leitura_liberar();
