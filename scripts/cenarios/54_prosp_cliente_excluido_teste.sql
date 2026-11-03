-- Teste do sql/089 (pente fino da camada 2, o banco): a prospecção nunca aborda um número de cliente (Política, 3.1;
-- docs/mapa/marketing.md, "Clientes, quem pediu demonstração e órgãos públicos fora"), inclusive os "Números
-- autorizados" do assistente de gestão (cadastro.dono_whatsapp), que são uma lista separada por vírgula, ponto e vírgula
-- ou barra (a mesma leitura da rx_painel_campo_norm e da rx_chatwoot_contatos_filtrar). Antes do sql/089, a
-- rx_prosp_tel_excluido lia a lista inteira como um número só: com dois números ou mais, nenhum era reconhecido.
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

-- o lead abordado que virou cliente pelo segundo número autorizado é marcado (o follow-up para)
INSERT INTO prosp_campanhas (id, nome) VALUES ('CA-TESTE89', 'Campanha do teste 089');
INSERT INTO prosp_conjuntos (id, campanha_id, nome) VALUES ('CJ-TESTE89', 'CA-TESTE89', 'Conjunto do teste 089');
INSERT INTO prosp_leads (id, campanha_id, conjunto_id, telefone, enviada_em, proximo_envio_em)
VALUES ('PX-TESTE89', 'CA-TESTE89', 'CJ-TESTE89', '5511930000022', now() - interval '3 days', now() + interval '1 day');
SELECT rx_prosp_marcar_clientes();
SELECT pg_temp.ok((SELECT cliente_id = 'CLI-PROSP2' AND cadastrou_em IS NOT NULL AND proximo_envio_em IS NULL FROM prosp_leads WHERE id = 'PX-TESTE89'),
  'o lead do segundo número autorizado é marcado como da clínica e o follow-up para');

ROLLBACK;
