SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/199 · A leitura do orquestrador ganha o registro de cada consulta e o limite de 30 por hora (DEC-357).
-- O que é: pedido do Jean de 12/12/2026 (pendência 3 do #464). O workflow 07 passa cada ferramenta por um registro antes
--   de ler. Aqui, no banco:
--     1) a tabela leitura_registro: uma linha por consulta do orquestrador, com quando, qual ferramenta, a consulta ou o
--        parâmetro (as sequências de 8 ou mais dígitos, também com espaço, ponto, hífen, barra ou parênteses no meio, trocadas por ########), quantas linhas voltaram e se foi barrada
--        pelo limite. Nunca o resultado;
--     2) rx_leitura_registrar(ferramenta, consulta): grava a consulta e responde se pode ler. Dentro de uma hora, só 30
--        consultas passam, somando as ferramentas do 07; a 31a é gravada como barrada e a resposta diz que o limite da
--        hora acabou e quando abre a próxima vaga (a consulta barrada não conta no limite);
--     3) rx_leitura_registrar_linhas(id, linhas): grava quantas linhas voltaram (depois de ler);
--     4) rx_leitura_registro_limpar(): apaga o que passa de 30 dias (o workflow 03, todo dia).
--   Quem grava é o n8n, pela credencial "Postgres RXSync" (a que já grava); o rx_leitura continua sem gravar nada (as
--   funções valem com os direitos de quem chama, e ele não tem INSERT nem UPDATE).
-- Quem usa: o workflow 07 (rx_leitura_registrar e rx_leitura_registrar_linhas) e o workflow 03 (rx_leitura_registro_limpar).
-- Pode rodar de novo: sim (IF NOT EXISTS e CREATE OR REPLACE). Apaga dado: não (a limpeza é só das linhas com mais de 30 dias).
-- =====================================================================================================================
SET client_min_messages = warning;

-- 1) O registro --------------------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS leitura_registro (
  id         bigserial PRIMARY KEY,
  quando     timestamptz NOT NULL DEFAULT now(),
  ferramenta text        NOT NULL,
  consulta   text,
  linhas     int,
  barrada    boolean     NOT NULL DEFAULT false
);
COMMENT ON TABLE leitura_registro IS 'O registro da leitura do orquestrador (DEC-357, sql/199): uma linha por consulta feita pelo workflow 07, só o que foi pedido (a consulta ou o parâmetro, sem as sequências de 8 ou mais dígitos) e quantas linhas voltaram; nunca o resultado. Quem grava é o n8n; apagado em 30 dias (o 03).';
COMMENT ON COLUMN leitura_registro.id IS 'O número da consulta no registro.';
COMMENT ON COLUMN leitura_registro.quando IS 'A hora em que o orquestrador pediu a consulta.';
COMMENT ON COLUMN leitura_registro.ferramenta IS 'A ferramenta do 07: clinica, whatsapp, testes, falhas, leads, cadastros_parados, dicionario ou consultar.';
COMMENT ON COLUMN leitura_registro.consulta IS 'A consulta livre ou o parâmetro da ferramenta (o código da clínica, os dias, a tabela), com as sequências de 8 ou mais dígitos trocadas por ######## e até 2.000 letras; vazio nas ferramentas sem parâmetro.';
COMMENT ON COLUMN leitura_registro.linhas IS 'Quantas linhas voltaram (o resultado nunca é guardado); vazio enquanto a leitura não terminou, se a leitura falhou ou foi recusada, e nas barradas.';
COMMENT ON COLUMN leitura_registro.barrada IS 'Verdadeiro: o limite de 30 consultas por hora tinha acabado e a ferramenta respondeu isso sem ler; a barrada não conta no limite.';
CREATE INDEX IF NOT EXISTS leitura_registro_quando_idx ON leitura_registro (quando);

-- 2) Registrar e dar a vaga --------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION rx_leitura_registrar(p_ferramenta text, p_consulta text DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_f text := lower(btrim(COALESCE(p_ferramenta, '')));
  -- 8 ou mais dígitos no total viram ########, também com espaço, ponto, hífen, barra ou parênteses no meio
  -- (123.456.789-01, (48) 99000-1234, 48 99000 1234, 12.345.678/0001-90).
  v_q text := left(regexp_replace(COALESCE(p_consulta, ''), '\(?\d(?:[[:space:].\-/()]*\d){7,}', '########', 'g'), 2000);
  v_n int; v_liberta timestamptz; v_id bigint;
  c_limite constant int := 30;
BEGIN
  IF v_f NOT IN ('clinica', 'whatsapp', 'testes', 'falhas', 'leads', 'cadastros_parados', 'dicionario', 'consultar') THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'ferramenta desconhecida');
  END IF;
  -- Uma consulta de cada vez passa por aqui: duas ao mesmo tempo não furam o limite.
  PERFORM pg_advisory_xact_lock(hashtext('rx_leitura_registrar'));
  SELECT count(*), min(quando) + interval '1 hour' INTO v_n, v_liberta
    FROM leitura_registro WHERE quando > now() - interval '1 hour' AND NOT barrada;
  IF v_n >= c_limite THEN
    INSERT INTO leitura_registro (ferramenta, consulta, barrada) VALUES (v_f, NULLIF(v_q, ''), true);
    RETURN jsonb_build_object('ok', false,
      'erro', format('o limite da hora acabou: %s consultas por hora, somando todas as ferramentas. Nada foi lido. A próxima vaga abre às %s (horário de Brasília); espere até lá.',
                     c_limite, to_char(v_liberta AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI')));
  END IF;
  INSERT INTO leitura_registro (ferramenta, consulta) VALUES (v_f, NULLIF(v_q, '')) RETURNING id INTO v_id;
  RETURN jsonb_build_object('ok', true, 'id', v_id);
END $$;
COMMENT ON FUNCTION rx_leitura_registrar(text, text) IS 'A leitura do orquestrador (sql/199, DEC-357): o nó "Registrar a consulta" do 07. Grava a consulta (sem as sequências de 8 ou mais dígitos) e responde {ok, id}; passadas 30 consultas na última hora, somando as ferramentas, grava a barrada e responde {ok: false, erro} sem dar a vaga. Chamada pelo n8n (credencial que grava); o rx_leitura não consegue gravar por ela.';

CREATE OR REPLACE FUNCTION rx_leitura_registrar_linhas(p_id bigint, p_linhas int) RETURNS void LANGUAGE sql AS $$
  UPDATE leitura_registro SET linhas = CASE WHEN p_linhas IS NULL THEN NULL ELSE greatest(0, p_linhas) END WHERE id = p_id AND NOT barrada;
$$;
COMMENT ON FUNCTION rx_leitura_registrar_linhas(bigint, int) IS 'A leitura do orquestrador (sql/199, DEC-357): o nó "Registrar as linhas" do 07 grava quantas linhas voltaram da consulta já registrada (vazio quando a leitura falhou). Só o número, nunca o resultado.';

-- 3) A limpeza dos 30 dias ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION rx_leitura_registro_limpar() RETURNS int LANGUAGE plpgsql AS $$
DECLARE n int;
BEGIN
  DELETE FROM leitura_registro WHERE quando < now() - interval '30 days';
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
COMMENT ON FUNCTION rx_leitura_registro_limpar() IS 'A leitura do orquestrador (sql/199, DEC-357): apaga o registro das consultas com mais de 30 dias; o workflow 03 chama todo dia (nó "Apagar registro da leitura do orquestrador").';

-- 4) Ninguém de fora executa: só o dono (o usuário do n8n, que aplica o SQL) e, se existir, o rxsync_n8n. O rx_leitura (como
--    todo usuário) poderia chamá-las pelo PUBLIC; sem o EXECUTE ele não grava nem por função.
REVOKE EXECUTE ON FUNCTION rx_leitura_registrar(text, text) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION rx_leitura_registrar_linhas(bigint, int) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION rx_leitura_registro_limpar() FROM PUBLIC;
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rxsync_n8n') THEN
    GRANT EXECUTE ON FUNCTION rx_leitura_registrar(text, text), rx_leitura_registrar_linhas(bigint, int), rx_leitura_registro_limpar() TO rxsync_n8n;
  END IF;
END $$;

-- 5) A tabela nova entra na leitura (só SELECT; o registro da própria leitura não tem segredo)
SELECT rx_leitura_liberar();
