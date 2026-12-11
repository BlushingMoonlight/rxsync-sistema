-- Teste do sql/193 (DEC-351, conectou, o teste aberto fecha), num banco LOCAL com instalacao/, sql/historico/ e sql/
-- aplicados (o banco-modelo dos cenários serve). Tudo roda numa transação desfeita no fim.
-- Confere: rx_teste_fechar fecha só o teste aberto da clínica no ar (o inbox_id volta à caixa do WhatsApp); sem teste,
-- antes do go-live ou com a clínica que não existe, nada muda e não dá erro.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/23_conectou_fecha_o_teste_sql193_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.caixa(p_cli text) RETURNS text LANGUAGE sql AS $$
  SELECT inbox_id FROM cadastro WHERE cliente_id = p_cli ORDER BY row_number LIMIT 1 $$;

INSERT INTO cadastro (cliente_id, nome_exibicao, plano, status, ativo, data_golive, inbox_id, inbox_id_whatsapp, inbox_id_teste, instancia_evolution, token_autoedicao)
VALUES ('CLI-T193A', 'Clínica No Teste', 'Essencial', 'Ativo', 'SIM', '2026-12-01', '9932', '9931', '9932', 'cli-t193a', 'T193aabcdefghijkmnopqrstuvw'),
       ('CLI-T193B', 'Clínica Antes do Ar', 'Essencial', 'Em implantação', 'SIM', '', '9942', '', '9942', 'cli-t193b', 'T193babcdefghijkmnopqrstuvw');

SELECT pg_temp.ok(rx_teste_fechar('CLI-T193A') AND pg_temp.caixa('CLI-T193A') = '9931', 'no ar com o teste aberto: conectou, o teste fecha (a caixa do WhatsApp)');
SELECT pg_temp.ok(NOT rx_teste_fechar('CLI-T193A') AND pg_temp.caixa('CLI-T193A') = '9931', 'sem teste aberto: igual');
SELECT pg_temp.ok(NOT rx_teste_fechar('CLI-T193B') AND pg_temp.caixa('CLI-T193B') = '9942', 'antes do go-live: nada muda (o go-live grava a caixa do WhatsApp)');
SELECT pg_temp.ok(NOT rx_teste_fechar('NAO-EXISTE') AND NOT rx_teste_fechar(NULL), 'clínica que não existe: igual, sem erro');

ROLLBACK;
