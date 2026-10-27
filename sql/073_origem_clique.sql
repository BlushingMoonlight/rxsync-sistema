-- RXSync: a origem do clique no cadastro e os testes grátis por origem na Central (S15 da #203).
-- O que é:
--   1) cadastro.origem_clique: o botão do site que levou à contratação (o data-origem que o site já usa no Google
--      Analytics: topo, hero, menu_mobile, barra_mobile, mini_teste, como_funciona, final, calculadora, planos…). O site
--      manda o valor no endereço do contratar (?origem=) e o workflow 20 grava (só letras minúsculas, números e "_", até
--      30). Vazio para quem chegou ao contratar sem passar por um botão do site (link direto, prospecção, cadastro antigo).
--      Não é dado pessoal;
--   2) rx_central_tela_funil_completo (Análise › Crescimento, 90 dias): testes_por_origem_90d, os cadastros dos últimos
--      90 dias por origem do clique, com quantos estão em teste e quantos em contratação. Sem ferramenta nova: o Google
--      Analytics continua contando só quem aceita os cookies; esta conta vem do próprio cadastro.
-- Quem usa: workflow 20 (grava) e 04 (Central, funil_completo).
-- Pode rodar de novo sem problema: ADD COLUMN IF NOT EXISTS e CREATE OR REPLACE.
-- Funções copiadas (um SQL futuro que mexer nelas parte desta versão): rx_central_tela_funil_completo (sql/035); só o
--   trecho marcado "sql/073" entra.
-- Revert: rodar de novo a rx_central_tela_funil_completo do sql/035 (a coluna pode ficar).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
SET client_min_messages = warning;

ALTER TABLE cadastro ADD COLUMN IF NOT EXISTS origem_clique text NOT NULL DEFAULT '';   -- o botão do site que levou à contratação (S15)
COMMENT ON COLUMN cadastro.origem_clique IS 'O botão do site que levou à contratação (data-origem: topo, hero, mini_teste, planos…), gravado pelo workflow 20 (sql/073, S15). Vazio: sem botão do site.';

-- Análise › Crescimento (90 dias).
-- (cópia do sql/035; sql/073: testes_por_origem_90d, S15)
CREATE OR REPLACE FUNCTION rx_central_tela_funil_completo() RETURNS jsonb LANGUAGE sql STABLE AS $$
  WITH c AS (SELECT c.*, rx_central_nome(c) AS nome FROM cadastro c WHERE COALESCE(btrim(c.interna), '') <> 'SIM')
  SELECT jsonb_build_object(
    'funil_90d', rx_central_funil_dias(90),
    'mini_teste_por_origem_90d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'testes', n, 'com_consulta', a) ORDER BY n DESC), '[]') FROM (
       SELECT COALESCE(NULLIF(left(regexp_replace(COALESCE(origem, ''), '^https?://', ''), 60), ''), '(sem origem)') AS o,
              count(*) AS n, count(*) FILTER (WHERE agendamento IS NOT NULL) AS a
         FROM mini_teste WHERE criado_em > now() - interval '90 days' GROUP BY 1 ORDER BY 2 DESC LIMIT 20) t),
    'mini_teste_por_especialidade_90d', (SELECT COALESCE(jsonb_object_agg(especialidade, n), '{}') FROM (
       SELECT especialidade, count(*) AS n FROM mini_teste WHERE criado_em > now() - interval '90 days' GROUP BY 1) t),
    'cadastros_por_origem', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'cadastros', n) ORDER BY n DESC), '[]') FROM (
       SELECT rx_central_origem_grupo(_origem) AS o, count(*) AS n FROM c GROUP BY 1) t),   -- sql/035: "Prospecção" numa linha só
    -- sql/073 (S15 da #203): os cadastros dos últimos 90 dias pela origem do clique no site (o data-origem do botão:
    -- topo, hero, mini_teste, planos…); "teste" e "contratação" pela modalidade de hoje (quem converte vira contratação).
    'testes_por_origem_90d', (SELECT COALESCE(jsonb_agg(jsonb_build_object('origem', o, 'testes', t, 'contratacoes', k) ORDER BY t DESC, k DESC), '[]') FROM (
       SELECT COALESCE(NULLIF(btrim(origem_clique), ''), '(sem origem)') AS o,
              count(*) FILTER (WHERE lower(btrim(modalidade)) = 'teste') AS t, count(*) FILTER (WHERE lower(btrim(modalidade)) = 'contratado') AS k
         FROM c WHERE rx_central_dia(data_aceite) > rx_central_hoje() - 90 GROUP BY 1 ORDER BY 2 DESC LIMIT 20) t),
    'testes_que_viraram_contrato', (SELECT count(*) FROM c WHERE lower(btrim(modalidade)) = 'contratado' AND btrim(trial_fim) <> ''),
    'testes_encerrados_sem_contrato', (SELECT count(*) FROM c WHERE lower(btrim(modalidade)) = 'teste' AND btrim(status) IN ('Teste encerrado', 'Dados apagados')),
    'dias_ate_go_live_media', (SELECT round(avg(rx_central_dia(data_golive) - rx_central_dia(data_aceite)), 1) FROM c
                                WHERE rx_central_dia(data_golive) IS NOT NULL AND rx_central_dia(data_aceite) IS NOT NULL),
    'cadastros_parados', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'status', btrim(status),
                            'aceite', rx_central_dia(data_aceite), 'dias', rx_central_hoje() - rx_central_dia(data_aceite)) ORDER BY rx_central_dia(data_aceite)), '[]')
                            FROM c WHERE btrim(data_golive) = '' AND btrim(status) IN ('Pago', 'Aguardando dados', 'Em implantação', 'Aceite registrado')
                              AND rx_central_dia(data_aceite) < rx_central_hoje() - 14),
    'onboarding_vencido', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cliente_id', cliente_id, 'nome', nome, 'venceu', rx_central_dia(onboarding_expira))), '[]')
                             FROM c WHERE btrim(status) = 'Aguardando dados' AND rx_central_dia(onboarding_expira) < rx_central_hoje()));
$$;
