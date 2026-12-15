-- sql/218: o plano e a situação que a Central mostra (DEC-402).
-- O que é: o valor guardado no cadastro fica como está ("Gestao", sem acento; o status "Ativo" também da clínica em teste
--   depois de conectar; o plano vazio da conta do teste novo, DEC-283). Muda só o que é mostrado, numa regra só:
--   - rx_plano_nome(texto): o nome do plano com o acento ("Gestao" vira "Gestão"; o resto do nome fica igual);
--   - rx_central_plano(c): no teste grátis em curso (a rx_teste_em_curso, sql/209, DEC-392), "Teste (Gestão)", porque no
--     teste vale tudo do Gestão (DEC-166), qualquer que seja o plano escolhido; sem plano, "Sem plano"; fora isso, o
--     nome do plano com o acento;
--   - rx_central_situacao(c): no teste grátis em curso, "Em teste até dd/mm/aaaa" (o fim do teste; antes de ir ao ar,
--     quando o fim ainda não existe, só "Em teste"); fora isso, o status gravado.
--   As telas da Central passam a mandar, além do plano e do status gravados (que as ações continuam usando), o
--   plano_nome e a situacao_nome, e a Central mostra esses (o par no rxsync):
--   - rx_central_tela_clientes (a lista de Clientes e a busca) e rx_central_tela_cliente_ind (a ficha);
--   - rx_central_tela_uso (a lista de Uso) e rx_central_tela_dinheiro_ind (Financeiro: os pagantes e os testes);
--   - rx_indicacao_item (Indicações: a situação da clínica indicada);
--   - rx_central_ia_antes (o cartão da proposta do assistente da Central: a situação e o plano já vêm mostrados);
--   - rx_central_validar (a mensagem do recurso que não está liberado) e rx_central_cliente (o aviso à equipe da troca
--     de plano e do preço especial, e a mensagem do plano inválido), sem "Gestao".
-- Como: o mesmo do sql/216: cada função é lida do banco (pg_get_functiondef), o trecho de hoje é trocado pelo novo e ela
--   é recriada; se o trecho não estiver lá exatamente o número de vezes previsto, nada muda e o arquivo para com o erro.
-- Quem usa: o workflow 04 (as telas e as ações da Central) e o 06 (o assistente da Central).
-- Pode rodar de novo: sim; as funções novas são CREATE OR REPLACE, e a troca de cada função só acontece enquanto ela não
--   tem a regra nova (na segunda vez, é pulada). Apaga dado: não.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_plano_nome(p_plano text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(btrim(COALESCE(p_plano, '')), '^gest[aã]o', 'Gestão', 'i');
$$;
COMMENT ON FUNCTION rx_plano_nome(text) IS 'O nome do plano como é mostrado (sql/218, DEC-402): "Gestao", como está gravado, vira "Gestão"; o resto do nome fica igual. Só para mostrar: para saber o plano, a rx_plano.';

CREATE OR REPLACE FUNCTION rx_central_plano(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_teste_em_curso(c) THEN 'Teste (Gestão)'
              WHEN btrim(COALESCE(c.plano, '')) = '' THEN 'Sem plano'
              ELSE rx_plano_nome(c.plano) END;
$$;
COMMENT ON FUNCTION rx_central_plano(cadastro) IS 'O plano que a Central mostra (sql/218, DEC-402): no teste grátis em curso (rx_teste_em_curso), "Teste (Gestão)", porque no teste vale tudo do Gestão (DEC-166); sem plano, "Sem plano"; fora isso, rx_plano_nome.';

CREATE OR REPLACE FUNCTION rx_central_situacao(c cadastro) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN rx_teste_em_curso(c) THEN 'Em teste' || COALESCE(' até ' || to_char(rx_central_dia(c.trial_fim), 'DD/MM/YYYY'), '')
              ELSE NULLIF(btrim(COALESCE(c.status, '')), '') END;
$$;
COMMENT ON FUNCTION rx_central_situacao(cadastro) IS 'A situação que a Central mostra (sql/218, DEC-402): no teste grátis em curso (rx_teste_em_curso), "Em teste até dd/mm/aaaa" (só "Em teste" antes do fim existir), também quando o status gravado é "Ativo"; fora isso, o status gravado.';

DO $$
DECLARE
  -- a função, o trecho de hoje, o trecho novo e quantas vezes o trecho aparece
  t text[]; v_def text; v_n int;
  trocas text[][] := ARRAY[
    ARRAY['rx_central_tela_clientes()', '''plano'', btrim(c.plano), ''status'', btrim(c.status),',
          '''plano'', btrim(c.plano), ''status'', btrim(c.status), ''plano_nome'', rx_central_plano(c), ''situacao_nome'', rx_central_situacao(c),', '1'],
    ARRAY['rx_central_tela_cliente_ind(text)', '''plano'', btrim(c.plano), ''status'', btrim(c.status),',
          '''plano'', btrim(c.plano), ''status'', btrim(c.status), ''plano_nome'', rx_central_plano(c), ''situacao_nome'', rx_central_situacao(c),', '1'],
    ARRAY['rx_central_tela_uso()', 'rx_central_nome(c) AS nome FROM cadastro c',
          'rx_central_nome(c) AS nome, rx_central_plano(c) AS plano_nome FROM cadastro c', '1'],
    ARRAY['rx_central_tela_uso()', '''plano'', btrim(c.plano),', '''plano'', btrim(c.plano), ''plano_nome'', c.plano_nome,', '1'],
    ARRAY['rx_central_tela_dinheiro_ind()', 'rx_central_pagante(c) AS pagante', 'rx_central_pagante(c) AS pagante, rx_central_plano(c) AS plano_nome', '1'],
    ARRAY['rx_central_tela_dinheiro_ind()', '''plano'', btrim(plano),', '''plano'', btrim(plano), ''plano_nome'', plano_nome,', '2'],
    ARRAY['rx_indicacao_item(indicacoes)', '''status'', btrim(x.status),', '''status'', btrim(x.status), ''situacao_nome'', rx_central_situacao(x),', '1'],
    ARRAY['rx_central_ia_antes(text,jsonb)', '''situacao'', btrim(c.status), ''plano'', btrim(c.plano),',
          '''situacao'', rx_central_situacao(c), ''plano'', rx_central_plano(c),', '1'],
    ARRAY['rx_central_validar(text,text,cadastro,jsonb)', '(plano '' || btrim(c.plano) || '')',
          '('' || CASE WHEN rx_teste_em_curso(c) THEN ''no teste, vale o Gestão'' ELSE ''plano '' || lower(rx_central_plano(c)) END || '')', '1'],
    ARRAY['rx_central_cliente(text,jsonb,bigint,text,text)', '|| btrim(c.plano) || '' R$ '' || c.valor_mensal || '' → '' || v_plano || '' R$ ''',
          '|| rx_central_plano(c) || '' R$ '' || c.valor_mensal || '' → '' || rx_plano_nome(v_plano) || '' R$ ''', '1'],
    ARRAY['rx_central_cliente(text,jsonb,bigint,text,text)', 'Plano inválido (Essencial, Gestao ou Enterprise).',
          'Plano inválido (Essencial, Gestão ou Enterprise).', '1']];
BEGIN
  FOREACH t SLICE 1 IN ARRAY trocas LOOP
    v_def := pg_get_functiondef(t[1]::regprocedure);
    IF position(t[3] IN v_def) > 0 THEN CONTINUE; END IF;   -- já tem o trecho novo (rodou antes)
    v_n := (length(v_def) - length(replace(v_def, t[2], ''))) / length(t[2]);
    IF v_n <> t[4]::int THEN
      RAISE EXCEPTION 'sql/218: % tem o trecho % vezes (esperava %); nada foi mudado', t[1], v_n, t[4];
    END IF;
    EXECUTE replace(v_def, t[2], t[3]);
  END LOOP;
END $$;
