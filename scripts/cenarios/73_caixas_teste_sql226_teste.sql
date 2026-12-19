-- Teste do sql/226 (DEC-411): as caixas de teste que não existem mais no Chatwoot saem do cadastro.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim; as clínicas são inventadas (só os códigos são os do arquivo).
-- Confere: o 40 da CLI-914 e o 42 da CLI-904 saem; a caixa do WhatsApp delas fica; outro número no mesmo campo fica; as
-- canceladas e a clínica em implantação sem caixa não mudam; rodar de novo não muda nada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/73_caixas_teste_sql226_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;

DELETE FROM cadastro WHERE cliente_id IN ('CLI-904', 'CLI-914', 'CLI-915', 'CLI-916', 'CLI-000', 'CLI-T226');
INSERT INTO cadastro (cliente_id, nome_exibicao, status, ativo, inbox_id, inbox_id_whatsapp, inbox_id_teste) VALUES
  ('CLI-904', 'Clínica A', 'Ativo', 'SIM', '16', '16', '42'),
  ('CLI-914', 'Clínica B', 'Teste encerrado', 'NAO', '39', '39', '40'),
  ('CLI-915', 'Clínica C', 'Em implantação', 'NAO', '', '', ''),
  ('CLI-916', 'Clínica D', 'Cancelado', 'NAO', '41', '41', ''),
  ('CLI-000', 'Clínica E', 'Cancelado', 'NAO', '1', '', ''),
  ('CLI-T226', 'Clínica F', 'Ativo', 'SIM', '43', '43', '42');

\i sql/226_caixas_de_teste_que_sairam.sql

SELECT pg_temp.ok((SELECT inbox_id_teste = '' AND inbox_id = '16' AND inbox_id_whatsapp = '16' FROM cadastro WHERE cliente_id = 'CLI-904'),
  'CLI-904: sai o 42, fica a caixa do WhatsApp');
SELECT pg_temp.ok((SELECT inbox_id_teste = '' AND inbox_id = '39' AND inbox_id_whatsapp = '39' FROM cadastro WHERE cliente_id = 'CLI-914'),
  'CLI-914: sai o 40, fica a caixa do WhatsApp');
SELECT pg_temp.ok((SELECT inbox_id = '' AND inbox_id_whatsapp = '' AND inbox_id_teste = '' FROM cadastro WHERE cliente_id = 'CLI-915'),
  'CLI-915: nada é gravado antes do go-live');
SELECT pg_temp.ok((SELECT inbox_id = '41' AND inbox_id_whatsapp = '41' FROM cadastro WHERE cliente_id = 'CLI-916'), 'a cancelada CLI-916 fica');
SELECT pg_temp.ok((SELECT inbox_id = '1' FROM cadastro WHERE cliente_id = 'CLI-000'), 'a CLI-000 fica');
SELECT pg_temp.ok((SELECT inbox_id_teste = '42' FROM cadastro WHERE cliente_id = 'CLI-T226'), 'o mesmo número em outra clínica fica');

-- outro número no campo (uma caixa de teste nova, criada depois): não muda
UPDATE cadastro SET inbox_id_teste = '50' WHERE cliente_id = 'CLI-914';
\i sql/226_caixas_de_teste_que_sairam.sql
SELECT pg_temp.ok((SELECT inbox_id_teste = '50' FROM cadastro WHERE cliente_id = 'CLI-914'), 'rodar de novo não apaga uma caixa de teste nova');
ROLLBACK;
