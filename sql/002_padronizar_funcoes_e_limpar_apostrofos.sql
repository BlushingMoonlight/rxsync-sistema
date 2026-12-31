-- Padronização: as funções de gravação ganham nomes sem "planilha" (rx_tabela_atualizar e rx_tabela_inserir).
-- As antigas (rx_planilha_*) continuam existindo até todos os workflows usarem as novas; saem num SQL futuro.
-- Também tira o apóstrofo que o Google Sheets exigia na frente de CPF, CNPJ, telefone e número do WhatsApp
-- (cadastros feitos depois da migração para o Postgres ficaram com ele).

-- Converte um valor JSON em texto do jeito que a planilha guardaria (nulo vira vazio).
CREATE OR REPLACE FUNCTION rx_texto(v jsonb) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN v IS NULL OR jsonb_typeof(v) = 'null' THEN ''
              WHEN jsonb_typeof(v) = 'string' THEN v #>> '{}'
              ELSE v::text END
$$;

-- Atualiza as linhas em que <chave> = dados-><chave>. Só mexe nas colunas que vierem em "dados" e existirem na tabela;
-- o resto do objeto é ignorado. Devolve quantas linhas mudaram.
CREATE OR REPLACE FUNCTION rx_tabela_atualizar(tabela text, chave text, dados jsonb) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE sets text; valor text; n integer;
BEGIN
  IF tabela NOT IN ('cadastro', 'faq', 'nichos') THEN RAISE EXCEPTION 'tabela não permitida: %', tabela; END IF;
  IF dados IS NULL OR jsonb_typeof(dados) <> 'object' THEN RETURN 0; END IF;
  valor := rx_texto(dados -> chave);
  IF valor = '' THEN RETURN 0; END IF;
  SELECT string_agg(format('%I = %L', e.k, rx_texto(e.v)), ', ') INTO sets
    FROM jsonb_each(dados) e(k, v)
   WHERE e.k <> chave AND e.k <> 'row_number'
     AND e.k IN (SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = tabela);
  IF sets IS NULL THEN RETURN 0; END IF;
  EXECUTE format('UPDATE %I SET %s WHERE %I = %L', tabela, sets, chave, valor);
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;

-- Acrescenta uma linha. No cadastro, se o cliente_id já existir, atualiza a linha dele.
CREATE OR REPLACE FUNCTION rx_tabela_inserir(tabela text, dados jsonb) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE nomes text; valores text; sets text;
BEGIN
  IF tabela NOT IN ('cadastro', 'faq', 'nichos') THEN RAISE EXCEPTION 'tabela não permitida: %', tabela; END IF;
  IF dados IS NULL OR jsonb_typeof(dados) <> 'object' THEN RETURN 0; END IF;
  SELECT string_agg(format('%I', e.k), ', '), string_agg(format('%L', rx_texto(e.v)), ', '),
         string_agg(format('%I = EXCLUDED.%I', e.k, e.k), ', ') FILTER (WHERE e.k <> 'cliente_id')
    INTO nomes, valores, sets
    FROM jsonb_each(dados) e(k, v)
   WHERE e.k <> 'row_number'
     AND e.k IN (SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = tabela);
  IF nomes IS NULL THEN RETURN 0; END IF;
  IF tabela = 'cadastro' THEN
    IF rx_texto(dados -> 'cliente_id') = '' THEN RETURN 0; END IF;
    EXECUTE format('INSERT INTO cadastro (%s) VALUES (%s) ON CONFLICT (cliente_id) DO %s', nomes, valores,
                   CASE WHEN sets IS NULL THEN 'NOTHING' ELSE 'UPDATE SET ' || sets END);
  ELSE
    EXECUTE format('INSERT INTO %I (%s) VALUES (%s)', tabela, nomes, valores);
  END IF;
  RETURN 1;
END $$;

UPDATE cadastro SET representante_cpf = substr(representante_cpf, 2) WHERE representante_cpf LIKE '''%';
UPDATE cadastro SET cnpj = substr(cnpj, 2) WHERE cnpj LIKE '''%';
UPDATE cadastro SET telefone = substr(telefone, 2) WHERE telefone LIKE '''%';
UPDATE cadastro SET numero_whatsapp = substr(numero_whatsapp, 2) WHERE numero_whatsapp LIKE '''%';
