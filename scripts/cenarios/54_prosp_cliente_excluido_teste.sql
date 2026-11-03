-- Teste do sql/089 (pente fino da camada 2, o banco): a prospecção nunca aborda um número de cliente nem de quem pediu
-- demonstração (Política, 3.1; docs/mapa/marketing.md, "Clientes, quem pediu demonstração e órgãos públicos fora"):
-- 1) os "Números autorizados" do assistente de gestão (cadastro.dono_whatsapp) são uma lista separada por vírgula, ponto e
--    vírgula ou barra; antes do sql/089, a lista inteira era lida como um número só, e com dois ou mais nenhum era
--    reconhecido;
-- 2) o telefone fixo: desde o sql/085, o lead de fixo nasce como 55 + DDD + 8 dígitos; antes do sql/089, o fixo do
--    cadastro (ou do pedido de demonstração) não era reconhecido nesse formato.
-- Num banco LOCAL com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve). Tudo roda numa
-- transação desfeita no fim. Os números são de teste.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/54_prosp_cliente_excluido_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;

INSERT INTO cadastro (cliente_id, nome_exibicao, telefone, dono_whatsapp) VALUES
  ('CLI-PROSP1', 'Clínica com um número autorizado', '11930000001', '11930000011'),
  ('CLI-PROSP2', 'Clínica com dois números autorizados', '11930000002', '11930000021,11930000022'),
  ('CLI-PROSP3', 'Clínica com a lista em outro formato', '11930000003', '5511930000031; 11930000032 / 11930000033');

SELECT pg_temp.ok(rx_prosp_tel_excluido('5511930000001') = 'cliente', 'o telefone do cadastro é cliente');
SELECT pg_temp.ok(rx_prosp_tel_excluido('5511930000011') = 'cliente', 'um número autorizado só: cliente');
SELECT pg_temp.ok(rx_prosp_tel_excluido('5511930000021') = 'cliente', 'dois números autorizados: o primeiro é cliente');
SELECT pg_temp.ok(rx_prosp_tel_excluido('5511930000022') = 'cliente', 'dois números autorizados: o segundo é cliente');
SELECT pg_temp.ok(rx_prosp_tel_excluido('5511930000031') = 'cliente' AND rx_prosp_tel_excluido('5511930000032') = 'cliente'
                  AND rx_prosp_tel_excluido('5511930000033') = 'cliente', 'lista com ponto e vírgula, barra, espaços e o 55: todos são cliente');
SELECT pg_temp.ok(rx_prosp_tel_excluido('5511930000099') IS NULL, 'um número que não é de cliente segue liberado');
SELECT pg_temp.ok(rx_prosp_tel_excluido('') = 'invalido', 'vazio continua inválido');

-- o telefone fixo (o lead de fixo nasce como 55 + DDD + 8 dígitos, sql/085)
INSERT INTO cadastro (cliente_id, nome_exibicao, telefone, numero_reserva) VALUES ('CLI-PROSP4', 'Clínica com telefone fixo', '1133334444', '(41) 3222-1111');
INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone) VALUES ('Teste', 'Consultório que pediu demonstração', 'pedido@exemplo.com', '2133335555');
SELECT pg_temp.ok(rx_prosp_tel_excluido('551133334444') = 'cliente', 'o fixo do cadastro é cliente');
SELECT pg_temp.ok(rx_prosp_tel_excluido('554132221111') = 'cliente', 'o fixo da recepção, escrito com parênteses e traço, é cliente');
SELECT pg_temp.ok(rx_prosp_tel_excluido('552133335555') = 'demonstracao', 'o fixo de quem pediu demonstração fica de fora');
SELECT pg_temp.ok(rx_prosp_tel_excluido('551133339999') IS NULL, 'um fixo que não é de cliente segue liberado');

-- o lead abordado que virou cliente pelo segundo número autorizado é marcado (o follow-up para)
INSERT INTO prosp_campanhas (id, nome) VALUES ('CA-TESTE89', 'Campanha do teste 089');
INSERT INTO prosp_conjuntos (id, campanha_id, nome) VALUES ('CJ-TESTE89', 'CA-TESTE89', 'Conjunto do teste 089');
INSERT INTO prosp_leads (id, campanha_id, conjunto_id, telefone, enviada_em, proximo_envio_em)
VALUES ('PX-TESTE89', 'CA-TESTE89', 'CJ-TESTE89', '5511930000022', now() - interval '3 days', now() + interval '1 day');
INSERT INTO prosp_leads (id, campanha_id, conjunto_id, telefone, origem_telefone, enviada_em, proximo_envio_em)
VALUES ('PX-TESTE90', 'CA-TESTE89', 'CJ-TESTE89', '551133334444', 'fixo', now() - interval '3 days', now() + interval '1 day');
SELECT rx_prosp_marcar_clientes();
SELECT pg_temp.ok((SELECT cliente_id = 'CLI-PROSP2' AND cadastrou_em IS NOT NULL AND proximo_envio_em IS NULL FROM prosp_leads WHERE id = 'PX-TESTE89'),
  'o lead do segundo número autorizado é marcado como da clínica e o follow-up para');
SELECT pg_temp.ok((SELECT cliente_id = 'CLI-PROSP4' AND cadastrou_em IS NOT NULL AND proximo_envio_em IS NULL FROM prosp_leads WHERE id = 'PX-TESTE90'),
  'o lead do fixo da clínica é marcado como da clínica e o follow-up para');

ROLLBACK;
